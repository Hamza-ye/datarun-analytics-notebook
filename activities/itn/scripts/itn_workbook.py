"""Live Excel workbooks for the operation room (roadmap B8), written by `itn.py workbook`.

Each sheet is an Excel table filled by its own Power Query query against PostgreSQL (`PostgreSQL.Database`), the
connection type the operation room's earlier workbooks used with Access files:
- filters run in the database (query folding);
- the queries refresh on open and every 10 minutes;
- credentials are asked once by Excel and kept in the user's data source settings, never in the file.
The file is written on Linux to the structure real Excel uses (copied from the Mar 2024 monitoring workbook): one
DataMashup package holding every query, a connection per query, and a query table per Excel table. Each table is
pre-filled with the rows the query returns now, so the file reads before its first refresh. Headers are Arabic, with
a note on each saying what the column means (from inputs/itn_column_descriptions.csv); sheets read right to left, and
conditional formatting keys on the flag columns.

Two kinds:
- `--officer CODE`: one officer's villages, team forecast, team by day and household candidates. Until officers are
  set, a supervisor code works, since teams without an officer keep their supervisor's code.
- `--overview`: every district and supervisor, for the operation room's head.

Saved outside the repository, since the candidates sheet holds household names: on the external drive
(itns-2026-outputs/workbooks), else in ~/itn_outputs/workbooks. Requires openpyxl.

The report links (itn_links.py) serve the public kind, from `build(..., public=True)`: the same sheets for a district,
warehouse, supervisor or team, filled when built, without live queries (so no database address) and without the
sheets that hold household names (roadmap, Personal data).
"""
import base64
import io
import re
import struct
import uuid
import zipfile
from datetime import datetime, timezone
from pathlib import Path

import itn

SERVER = '192.168.1.210:5432'  # the analytics server, reached over WireGuard (roadmap B8.0)
DATABASE = 'datarun_meta'
REFRESH_MINUTES = 10
RED, AMBER = 'F8D7D7', 'FDECC8'  # light tints of the status colours, behind the numbers
# What a workbook covers: link parameter -> (column every relation it reads carries, Arabic and English label)
SCOPES = {'officer': ('officer_code', 'مسؤول المتابعة', 'officer'), 'district': ('district', 'المديرية', 'district'),
          'warehouse': ('warehouse', 'المخزن', 'warehouse'), 'supervisor': ('supervisor_team', 'المشرف', 'supervisor'),
          'team': ('team_code', 'الفريق', 'team')}

# Columns per sheet, by name. Headers and header notes come from itn_column_text (inputs/itn_column_descriptions.csv);
# a column the sheet computes itself takes its texts from the sheet's own entries below (local, counts, sums).
LOCALITY_COLUMNS = ['phase', 'district', 'locality_name', 'locality_code', 'team_code', 'team_user_names',
                    'planned_day', 'coverage_state', 'days_reported', 'last_workday', 'attention', 'households',
                    'nets_given', 'nets_of_plan', 'people_reached', 'people_of_plan', 'people_per_net',
                    'listed_served_of_list', 'households_short', 'households_listed', 'households_new',
                    'new_of_households', 'households_to_check', 'family_split_households', 'likely_pairs',
                    'possible_pairs', 'remaining_nets', 'team_reached_of_plan',
                    'team_expected_of_plan', 'planned_nets', 'planned_people', 'listed_households']
# One row per report, as the past coverage summaries kept them: a village repeats while work goes on
REPORT_COLUMNS = ['district', 'locality_name', 'locality_code', 'team_code', 'team_user_names', 'planned_day',
                  'workday', 'report_no', 'coverage_state', 'completion_percentage', 'report_households',
                  'report_people', 'report_nets', 'so_far_households', 'so_far_nets', 'so_far_nets_of_plan',
                  'received_at']
TEAM_COLUMNS = ['phase', 'district', 'supervisor_team', 'team_code', 'team_user_names', 'shares', 'shares_finished',
                'reached_of_plan', 'expected_of_plan', 'days_left', 'days_needed_people', 'spare_days',
                'remaining_people', 'households', 'households_new', 'new_of_households', 'listed_served_of_list',
                'households_to_check', 'to_check_of_households', 'family_split_households', 'likely_pairs',
                'possible_pairs', 'planned_people', 'people_reached', 'planned_nets', 'nets_given']
TEAM_DAY_COLUMNS = ['supervisor_team', 'team_code', 'workday', 'households', 'nets', 'people']
CANDIDATE_COLUMNS = ['district', 'locality_name', 'locality_code', 'team_code', 'workday', 'household_name',
                     'check_reasons', 'other_checks', 'card_number', 'list_status', 'population', 'nets', 'card_group',
                     'name_group', 'family_group', 'entry_uid', 'submission_uid']
# Listed households not served in a village reported done: without record, or with a similar new name to compare
LIST_COLUMNS = ['district', 'locality_name', 'locality_code', 'team_code', 'team_user_names', 'household_name',
                'similar_new_name', 'similar_kind', 'entry_uid']
DISTRICT_COLUMNS = ['phase', 'governorate', 'district', 'shares', 'done', 'done_of_shares', 'attention',
                    'planned_nets', 'nets_given', 'nets_of_plan', 'planned_people', 'people_reached', 'people_of_plan',
                    'listed_households', 'listed_served', 'listed_served_of_list', 'households_short', 'households',
                    'households_new', 'new_of_households', 'households_to_check', 'family_split_households',
                    'likely_pairs', 'remaining_nets']
SUPERVISOR_COLUMNS = ['phase', 'supervisor_team', 'supervisor_user_names', 'warehouse', 'teams', 'teams_behind',
                      'planned_people', 'people_reached', 'reached_of_plan', 'spare_days', 'short_days',
                      'remaining_people']
# One row per supervisor's pile in a warehouse: nets still to give against the stock held
PILE_COLUMNS = ['phase', 'district', 'warehouse', 'warehouse_name', 'supervisor_team', 'supervisor_user_names', 'teams',
                'planned_nets', 'nets_given', 'nets_to_give', 'warehouse_stock', 'warehouse_stock_day', 'team_stock',
                'stock_held', 'stock_after_need', 'stock_source']
PAIR_COLUMNS = ['district', 'locality_name', 'locality_code', 'team_code_a', 'team_code_b', 'household_name_a',
                'household_name_b', 'card_a', 'card_b', 'people_a', 'people_b', 'nets_a', 'nets_b', 'agreement',
                'score', 'side', 'pair_key']
AS_OF_COLUMNS = ['newest_upload_yemen', 'refreshed_yemen']
PERCENT_COLUMNS = {'nets_of_plan', 'people_of_plan', 'listed_served_of_list', 'team_reached_of_plan',
                   'team_expected_of_plan', 'so_far_nets_of_plan', 'reached_of_plan', 'expected_of_plan',
                   'done_of_shares', 'new_of_households', 'to_check_of_households'}
TEXT_COLUMNS = {'locality_code', 'team_code', 'supervisor_team', 'officer_code', 'warehouse', 'card_number',
                'card_a', 'card_b', 'team_code_a', 'team_code_b', 'pair_key',
                'entry_uid', 'submission_uid', 'card_group', 'name_group', 'family_group'}  # codes stay text

# Texts of the columns sheets compute: (Arabic header, English note, Arabic note).
AS_OF_TEXTS = {
    'newest_upload_yemen': ('أحدث بلاغ (توقيت اليمن)', 'Arrival time of the newest upload, in Yemen time.',
                            'وقت وصول أحدث بلاغ بتوقيت اليمن.'),
    'refreshed_yemen': ('آخر تحديث للبيانات (توقيت اليمن)', 'When the analytics were last refreshed, in Yemen time.',
                        'وقت آخر تحديث للبيانات بتوقيت اليمن.'),
}
TEAM_DAY_TEXTS = {
    'households': ('المنازل', 'Household rows the team recorded on that workday; training and tests left out.',
                   'صفوف المنازل التي سجلها الفريق في يوم العمل ذلك، دون التدريب والاختبار.'),
    'nets': ('الناموسيات', 'Nets the team gave on that workday.', 'الناموسيات التي وزعها الفريق في يوم العمل ذلك.'),
    'people': ('الأفراد', 'People in those household rows.', 'الأفراد في صفوف المنازل تلك.'),
}
DISTRICT_TEXTS = {
    'shares': ('القرى', "Route shares of the district: a village, or one team's part of a split village.",
               'حصص خط السير في المديرية: قرية، أو جزء فريق من قرية مقسمة.'),
    'done': ('منجزة', 'Shares whose current status is DONE.', 'الحصص التي حالتها الحالية منجزة.'),
    'in_progress': ('قيد التنفيذ', 'Shares whose current status is IN_PROGRESS.',
                    'الحصص التي حالتها الحالية قيد التنفيذ.'),
    'no_report': ('لا بلاغ', 'Shares with no counted visit yet.', 'الحصص التي لم تُحتسب لها أي زيارة بعد.'),
    'done_of_shares': ('المنجز من القرى', 'Shares done ÷ shares.', 'الحصص المنجزة ÷ الحصص.'),
    'nets_of_plan': ('الناموسيات من الخطة', "Nets given ÷ planned nets, over the district's shares.",
                     'الناموسيات الموزعة ÷ المخططة، على حصص المديرية.'),
    'people_of_plan': ('الأفراد من الخطة', "People reached ÷ planned people, over the district's shares.",
                       'الأفراد الذين وُصل إليهم ÷ المخططون، على حصص المديرية.'),
    'listed_served_of_list': ('المستلم من القائمة', 'Listed households served ÷ listed households.',
                              'منازل القائمة المستلمة ÷ منازل القائمة.'),
    'new_of_households': ('الجديدة من المنازل', "Households registered new ÷ households recorded, over the district.",
                          'المنازل المسجلة جديدة ÷ المنازل المسجلة، على المديرية.'),
}
SUPERVISOR_TEXTS = {
    'teams': ('الفرق', 'Field teams of the supervisor with a plan share.', 'فرق المشرف الميدانية التي لها حصة في الخطة.'),
    'reached_of_plan': ('ما أُنجز من الخطة', "People reached ÷ planned people, over the supervisor's teams.",
                        'الأفراد الذين وُصل إليهم ÷ المخططون، على فرق المشرف.'),
    'spare_days': ('أيام فائضة', "Days the supervisor's teams can spare, the sum of their positive spare days.",
                   'الأيام الفائضة لدى فرق المشرف، مجموع أيامها الموجبة.'),
    'short_days': ('أيام ناقصة', "Days the supervisor's teams are short, the sum of their negative spare days.",
                   'الأيام الناقصة لدى فرق المشرف، مجموع أيامها السالبة.'),
}


def column_texts(schema):
    """{relation: {column: (label_ar, description)}} from itn_column_text, the one home of column texts."""
    out = {}
    rows = itn.psql(f'SELECT relation, column_name, label_ar, description_en, description_ar '
                    f'FROM "{schema}".itn_column_text;', 'public', schema, tuples=True, readonly=True)
    for line in rows.splitlines():
        if line:
            relation, column, label, en, ar = line.split('\t')
            out.setdefault(relation, {})[column] = (label, f'{en}\n{ar}')
    return out


def resolve(q, texts):
    """Set the query's headers and header notes: its own texts first, then counts and totals of a relation column
    (a lead before that column's description), then the relation's column texts."""
    relation = texts.get(q.get('relation'), {})
    columns, notes = [], []
    for name in q['columns']:
        if name in q.get('local', {}):
            label, en, ar = q['local'][name]
            note = f'{en}\n{ar}'
        elif name in q.get('counts', {}):
            source_column, label = q['counts'][name]
            en, ar = relation[source_column][1].split('\n', 1)
            note = f'{q["lead"][0]} {en}\n{q["lead"][1]} {ar}'
        elif name in q.get('sums', ()):
            label, text = relation[name]
            en, ar = text.split('\n', 1)
            note = f'{q["lead"][2]} {en}\n{q["lead"][3]} {ar}'
        else:
            label, note = relation[name]
        columns.append((name, label))
        notes.append(note)
    q['columns'], q['notes'] = columns, notes


def m_text(value):
    return '"' + str(value).replace('"', '""') + '"'


def m_list(names):
    return '{' + ', '.join(m_text(n) for n in names) + '}'


def source(schema, relation):
    return (f'    Source = PostgreSQL.Database({m_text(SERVER)}, {m_text(DATABASE)}),\n'
            f'    Navigation = Source{{[Schema = {m_text(schema)}, Item = {m_text(relation)}]}}[Data],\n')


def queries(schema, scope=None, public=False):
    """The workbook's queries: name, sheet, M code, prefill SQL, columns, conditional formats. Without a scope, the
    overview; with one, (parameter, value) as in SCOPES, the sheets of that officer, district, warehouse, supervisor or
    team. Public leaves out the sheets that hold household names (marked 'names')."""
    if scope:
        column, value = SCOPES[scope[0]][0], scope[1]
        who, sql_who = f'[{column}] = {m_text(value)}', f"{column} = '" + value.replace("'", "''") + "'"
    else:
        who = sql_who = 'true'
    as_of = {
        'name': 'itn_as_of', 'sheet': 'اقرأني', 'columns': AS_OF_COLUMNS, 'local': AS_OF_TEXTS, 'start_row': 10,
        'm': 'let\n' + source(schema, 'itn_refresh_log') +
             '    Good = Table.SelectRows(Navigation, each [outcome] = "succeeded" or [outcome] = "no_change"),\n'
             '    Sorted = Table.Sort(Good, {{"run_id", Order.Descending}}),\n'
             '    Latest = Table.FirstN(Sorted, 1),\n'
             '    Upload = Table.AddColumn(Latest, "newest_upload_yemen", each if [newest_source_at] = null then null '
             'else [newest_source_at] + #duration(0, 3, 0, 0), type nullable datetime),\n'
             '    Refreshed = Table.AddColumn(Upload, "refreshed_yemen", each DateTimeZone.RemoveZone('
             'DateTimeZone.SwitchZone([finished_at], 3)), type nullable datetime),\n'
             f'    Columns = Table.SelectColumns(Refreshed, {m_list(AS_OF_COLUMNS)})\nin\n    Columns',
        'sql': f"""SELECT newest_source_at + interval '3 hours', (finished_at AT TIME ZONE 'Asia/Aden')
            FROM "{schema}".itn_refresh_log WHERE outcome IN ('succeeded', 'no_change') ORDER BY run_id DESC LIMIT 1""",
        'formats': [],
    }
    par = parameters(schema)
    far = (f'AND(ISNUMBER({{c}}), OR({{c}}<{par["plan_extreme_low"]}, {{c}}>{par["plan_extreme_high"]}))')
    if not scope:
        ratio = lambda n, d: f'each if [{d}] = null or [{d}] = 0 then null else [{n}] / [{d}], type nullable number'
        district_aggs = [('shares', 'Table.RowCount(_)', 'Int64.Type'),
                         ('done', 'List.Count(List.Select([coverage_state], each _ = "done"))', 'Int64.Type'),
                         ('attention', 'List.Count(List.Select([attention], each _ <> null))', 'Int64.Type')] + [
            (n, f'List.Sum([{n}])', 'type nullable number')
            for n in ('planned_nets', 'nets_given', 'planned_people', 'people_reached', 'listed_households',
                      'listed_served', 'households_short', 'households', 'households_new', 'households_to_check',
                      'family_split_households', 'likely_pairs', 'remaining_nets')]
        supervisor_aggs = [('teams', 'Table.RowCount(_)', 'Int64.Type'),
                           ('teams_behind', 'List.Count(List.Select([behind], each _ = true))', 'Int64.Type'),
                           ('planned_people', 'List.Sum([planned_people])', 'type nullable number'),
                           ('people_reached', 'List.Sum([people_reached])', 'type nullable number'),
                           ('spare_days', 'List.Sum(List.Transform([spare_days], each if _ = null then 0 else '
                                          'List.Max({_, 0})))', 'type number'),
                           ('short_days', 'List.Sum(List.Transform([spare_days], each if _ = null then 0 else '
                                          'List.Min({_, 0})))', 'type number'),
                           ('remaining_people', 'List.Sum([remaining_people])', 'type nullable number')]
        return [as_of, {
            'name': 'itn_districts', 'sheet': 'المديريات', 'columns': DISTRICT_COLUMNS,
            'relation': 'itn_locality_progress', 'local': DISTRICT_TEXTS,
            'counts': {'attention': ('attention', 'تحتاج متابعة')},
            'sums': {'planned_nets', 'nets_given', 'remaining_nets', 'planned_people', 'people_reached',
                     'listed_households', 'listed_served', 'households_short', 'households', 'households_new',
                     'households_to_check', 'family_split_households', 'likely_pairs'},
            'lead': ("Shares of the district where:", 'حصص المديرية التي فيها:', "Total over the district's shares.",
                     'المجموع لحصص المديرية.'),
            'm': 'let\n' + source(schema, 'itn_locality_progress_v') +
                 '    Grouped = Table.Group(Navigation, {"phase", "governorate", "district"}, {' +
                 ', '.join(f'{{{m_text(n)}, each {e}, {t}}}' for n, e, t in district_aggs) + '}),\n'
                 f'    R1 = Table.AddColumn(Grouped, "done_of_shares", {ratio("done", "shares")}),\n'
                 f'    R2 = Table.AddColumn(R1, "nets_of_plan", {ratio("nets_given", "planned_nets")}),\n'
                 f'    R3 = Table.AddColumn(R2, "people_of_plan", {ratio("people_reached", "planned_people")}),\n'
                 f'    R4 = Table.AddColumn(R3, "listed_served_of_list", {ratio("listed_served", "listed_households")}),\n'
                 f'    R5 = Table.AddColumn(R4, "new_of_households", {ratio("households_new", "households")}),\n'
                 f'    Columns = Table.SelectColumns(R5, {m_list(DISTRICT_COLUMNS)}),\n'
                 '    Sorted = Table.Sort(Columns, {{"phase", Order.Ascending}, {"governorate", Order.Ascending}, '
                 '{"district", Order.Ascending}})\nin\n    Sorted',
            'sql': f"""SELECT phase, governorate, district, count(*), count(*) FILTER (WHERE coverage_state = 'done'),
                round(count(*) FILTER (WHERE coverage_state = 'done')::numeric / count(*), 3),
                count(attention), sum(planned_nets), sum(nets_given),
                round(sum(nets_given) / nullif(sum(planned_nets), 0), 3), sum(planned_people), sum(people_reached),
                round(sum(people_reached) / nullif(sum(planned_people), 0), 3), sum(listed_households),
                sum(listed_served), round(sum(listed_served)::numeric / nullif(sum(listed_households), 0), 3),
                sum(households_short), sum(households), sum(households_new),
                round(sum(households_new)::numeric / nullif(sum(households), 0), 3), sum(households_to_check),
                sum(family_split_households), sum(likely_pairs), sum(remaining_nets)
                FROM "{schema}".itn_locality_progress GROUP BY 1, 2, 3 ORDER BY 1, 2, 3""",
            'formats': [('attention', 'cell', AMBER, '{attention}>0'), ('households_short', 'cell', AMBER, '{households_short}>0')],
        }, {
            'name': 'itn_supervisors', 'sheet': 'المشرفون', 'columns': SUPERVISOR_COLUMNS,
            'relation': 'itn_team_progress', 'local': SUPERVISOR_TEXTS,
            'counts': {'teams_behind': ('behind', 'فرق متأخرة')}, 'sums': {'remaining_people', 'planned_people',
                                                                         'people_reached'},
            'lead': ("Teams of the supervisor where:", 'فرق المشرف التي فيها:', "Total over the supervisor's teams.",
                     'المجموع لفرق المشرف.'),
            'm': 'let\n' + source(schema, 'itn_team_progress_v') +
                 '    Grouped = Table.Group(Navigation, {"phase", "supervisor_team", "supervisor_user_names", "warehouse"}, {' +
                 ', '.join(f'{{{m_text(n)}, each {e}, {t}}}' for n, e, t in supervisor_aggs) + '}),\n'
                 f'    R1 = Table.AddColumn(Grouped, "reached_of_plan", {ratio("people_reached", "planned_people")}),\n'
                 f'    Columns = Table.SelectColumns(R1, {m_list(SUPERVISOR_COLUMNS)}),\n'
                 '    Sorted = Table.Sort(Columns, {{"short_days", Order.Ascending}, {"supervisor_team", Order.Ascending}})'
                 '\nin\n    Sorted',
            'sql': f"""SELECT phase, supervisor_team, supervisor_user_names, warehouse, count(*), count(*) FILTER (WHERE behind),
                sum(planned_people), sum(people_reached), round(sum(people_reached) / nullif(sum(planned_people), 0), 3),
                coalesce(sum(greatest(spare_days, 0)), 0), coalesce(sum(least(spare_days, 0)), 0), sum(remaining_people)
                FROM "{schema}".itn_team_progress GROUP BY 1, 2, 3, 4 ORDER BY 11, 2""",
            'formats': [('teams_behind', 'cell', RED, '{teams_behind}>0')],
        }, {
            'name': 'itn_piles', 'sheet': 'المخازن', 'columns': PILE_COLUMNS, 'relation': 'itn_stock_pile',
            'm': 'let\n' + source(schema, 'itn_stock_pile_v') +
                 f'    Officer = Table.SelectRows(Navigation, each {who}),\n'
                 f'    Columns = Table.SelectColumns(Officer, {m_list(PILE_COLUMNS)}),\n'
                 '    Sorted = Table.Sort(Columns, {{"stock_after_need", Order.Ascending}})\nin\n    Sorted',
            'sql': f"""SELECT {', '.join(PILE_COLUMNS)} FROM "{schema}".itn_stock_pile
                WHERE {sql_who} ORDER BY stock_after_need NULLS LAST""",
            'formats': [('stock_after_need', 'row', RED, 'AND(ISNUMBER({stock_after_need}), {stock_after_need}<0)')],
        }]
    behind = f'AND(ISNUMBER({{c}}), {{c}}<{{expected}}-{par["team_behind_points"]})'
    qs = [as_of, {
        'name': 'itn_localities', 'sheet': 'القرى', 'columns': LOCALITY_COLUMNS, 'relation': 'itn_locality_progress',
        'm': 'let\n' + source(schema, 'itn_locality_progress_v') +
             f'    Officer = Table.SelectRows(Navigation, each {who}),\n'
             f'    Columns = Table.SelectColumns(Officer, {m_list(LOCALITY_COLUMNS)}),\n'
             '    Sorted = Table.Sort(Columns, {{"phase", Order.Ascending}, {"planned_day", Order.Ascending}, '
             '{"team_code", Order.Ascending}})\nin\n    Sorted',
        'sql': f"""SELECT {', '.join(LOCALITY_COLUMNS)} FROM "{schema}".itn_locality_progress
            WHERE {sql_who} ORDER BY phase, planned_day, team_code""",
        'formats': [('attention', 'row', AMBER, 'LEN({attention})>0'),
                    ('nets_of_plan', 'cell', AMBER, far.replace('{c}', '{nets_of_plan}')),
                    ('people_of_plan', 'cell', AMBER, far.replace('{c}', '{people_of_plan}')),
                    ('households_short', 'cell', AMBER, '{households_short}>0'),
                    ('team_reached_of_plan', 'cell', RED, behind.replace('{c}', '{team_reached_of_plan}')
                     .replace('{expected}', '{team_expected_of_plan}'))],
    }, {
        'name': 'itn_reports', 'sheet': 'تقارير القرى', 'columns': REPORT_COLUMNS, 'relation': 'itn_visit_fact',
        'm': 'let\n' + source(schema, 'itn_visit_fact_v') +
             f'    Officer = Table.SelectRows(Navigation, each {who} and [before_start] = false),\n'
             f'    Columns = Table.SelectColumns(Officer, {m_list(REPORT_COLUMNS)}),\n'
             '    Sorted = Table.Sort(Columns, {{"locality_code", Order.Ascending}, {"report_no", Order.Ascending}})'
             '\nin\n    Sorted',
        'sql': f"""SELECT {', '.join(REPORT_COLUMNS)} FROM "{schema}".itn_visit_fact
            WHERE {sql_who} AND NOT before_start ORDER BY locality_code, report_no""",
        'formats': [('so_far_nets_of_plan', 'cell', AMBER, far.replace('{c}', '{so_far_nets_of_plan}'))],
    }, {
        'name': 'itn_teams', 'sheet': 'توقع الفرق', 'columns': TEAM_COLUMNS, 'relation': 'itn_team_progress',
        'm': 'let\n' + source(schema, 'itn_team_progress_v') +
             f'    Officer = Table.SelectRows(Navigation, each {who}),\n'
             f'    Columns = Table.SelectColumns(Officer, {m_list(TEAM_COLUMNS)}),\n'
             '    Sorted = Table.Sort(Columns, {{"spare_days", Order.Ascending}})\nin\n    Sorted',
        'sql': f"""SELECT {', '.join(TEAM_COLUMNS)} FROM "{schema}".itn_team_progress
            WHERE {sql_who} ORDER BY spare_days NULLS LAST""",
        'formats': [('reached_of_plan', 'cell', RED, behind.replace('{c}', '{reached_of_plan}')
                     .replace('{expected}', '{expected_of_plan}'))],  # spare days stay a plain number (itn025)
    }, {
        'name': 'itn_piles', 'sheet': 'المخازن', 'columns': PILE_COLUMNS, 'relation': 'itn_stock_pile',
        'm': 'let\n' + source(schema, 'itn_stock_pile_v') +
             f'    Officer = Table.SelectRows(Navigation, each {who}),\n'
             f'    Columns = Table.SelectColumns(Officer, {m_list(PILE_COLUMNS)}),\n'
             '    Sorted = Table.Sort(Columns, {{"stock_after_need", Order.Ascending}})\nin\n    Sorted',
        'sql': f"""SELECT {', '.join(PILE_COLUMNS)} FROM "{schema}".itn_stock_pile
            WHERE {sql_who} ORDER BY stock_after_need NULLS LAST""",
        'formats': [('stock_after_need', 'row', RED, 'AND(ISNUMBER({stock_after_need}), {stock_after_need}<0)')],
        }, {
        'name': 'itn_team_day', 'sheet': 'الفرق يومياً', 'columns': TEAM_DAY_COLUMNS,
        'relation': 'itn_household_fact', 'local': TEAM_DAY_TEXTS,
        'm': 'let\n' + source(schema, 'itn_household_fact_v') +
             f'    Counted = Table.SelectRows(Navigation, each {who} and [before_start] = false),\n'
             '    Grouped = Table.Group(Counted, {"supervisor_team", "team_code", "workday"}, '
             '{{"households", each Table.RowCount(_), Int64.Type}, {"nets", each List.Sum([nets]), type nullable number}, '
             '{"people", each List.Sum([population]), type nullable number}}),\n'
             '    Sorted = Table.Sort(Grouped, {{"team_code", Order.Ascending}, {"workday", Order.Ascending}})'
             '\nin\n    Sorted',
        'sql': f"""SELECT supervisor_team, team_code, workday, count(*), sum(nets), sum(population)
            FROM "{schema}".itn_household_fact WHERE {sql_who} AND NOT before_start GROUP BY 1, 2, 3 ORDER BY 2, 3""",
        'formats': [],
    }, {
        'name': 'itn_candidates', 'sheet': 'حالات المنازل', 'columns': CANDIDATE_COLUMNS,
        'relation': 'itn_household_fact', 'names': True,
        'm': 'let\n' + source(schema, 'itn_household_fact_v') +
             f'    Candidates = Table.SelectRows(Navigation, each {who} and [before_start] = false and '
             '([to_check] = true or [other_checks] <> null)),\n'
             '    Ordered = Table.Sort(Candidates, {{"to_check", Order.Descending}, {"card_group", Order.Ascending}, '
             '{"name_group", Order.Ascending}, {"family_group", Order.Ascending}}),\n'
             f'    Columns = Table.SelectColumns(Ordered, {m_list(CANDIDATE_COLUMNS)})\nin\n    Columns',
        'sql': f"""SELECT {', '.join(CANDIDATE_COLUMNS)} FROM "{schema}".itn_household_fact
            WHERE {sql_who} AND NOT before_start AND (to_check OR other_checks IS NOT NULL)
            ORDER BY to_check DESC, card_group, name_group, family_group""",
        'formats': [('check_reasons', 'row', AMBER, 'LEN({check_reasons})>0')],
    }, {
        'name': 'itn_list_missed', 'sheet': 'من القائمة بلا سجل', 'columns': LIST_COLUMNS,
        'relation': 'itn_list_entry', 'names': True,
        'm': 'let\n' + source(schema, 'itn_list_entry_v') +
             f'    Missed = Table.SelectRows(Navigation, each {who} and [village_done] = true and [served] = false),\n'
             '    Ordered = Table.Sort(Missed, {{"locality_code", Order.Ascending}, {"without_record", Order.Descending}, '
             '{"household_name", Order.Ascending}}),\n'
             f'    Columns = Table.SelectColumns(Ordered, {m_list(LIST_COLUMNS)})\nin\n    Columns',
        'sql': f"""SELECT {', '.join(LIST_COLUMNS)} FROM "{schema}".itn_list_entry
            WHERE {sql_who} AND village_done AND NOT served ORDER BY locality_code, without_record DESC, household_name""",
        'formats': [('similar_kind', 'row', AMBER, 'LEN({similar_kind})=0')],  # no similar name: without record
    }, {
        'name': 'itn_pairs', 'sheet': 'أزواج للمراجعة', 'columns': PAIR_COLUMNS, 'relation': 'itn_household_pair',
        'names': True,
        'm': 'let\n' + source(schema, 'itn_household_pair_v') +
             f'    Pairs = Table.SelectRows(Navigation, each {who} and ([likely_duplicate] = true or '
             '[possible_duplicate] = true)),\n'
             f'    Columns = Table.SelectColumns(Pairs, {m_list(PAIR_COLUMNS)}),\n'
             '    Sorted = Table.Sort(Columns, {{"score", Order.Descending}})\nin\n    Sorted',
        'sql': f"""SELECT {', '.join(PAIR_COLUMNS)} FROM "{schema}".itn_household_pair
            WHERE {sql_who} AND (likely_duplicate OR possible_duplicate) ORDER BY score DESC""",
        'formats': [('score', 'row', RED, f'{{score}}>={par["dup_score_likely"]}'),
                    ('score', 'row', AMBER, f'AND({{score}}<{par["dup_score_likely"]}, {{score}}>={par["dup_score_possible"]})')],
    }]
    team_scope = scope and scope[0] == 'team'  # a pile is a supervisor's in a warehouse: it has no team
    return [q for q in qs if not (public and q.get('names')) and not (team_scope and q.get('relation') == 'itn_stock_pile')]

def parameters(schema):
    """The thresholds the colours use, from itn_parameter (inputs/itn_parameter.csv), so a rule has one home."""
    out = itn.psql("SELECT parameter, value FROM \"%s\".itn_parameter WHERE phase = 0 AND day = 0 AND scope = '';" % schema,
                   'public', schema, tuples=True, readonly=True)
    return dict(line.split('\t') for line in out.splitlines() if line)


def prefill(q, schema):
    """The rows the query returns now, typed for Excel."""
    out = itn.psql(q['sql'] + ';', 'public', schema, tuples=True, readonly=True)
    rows, names = [], [c for c, _ in q['columns']]
    for line in out.splitlines():
        if not line:
            continue
        row = []
        for name, value in zip(names, line.split('\t')):
            if value == '':
                row.append(None)
            elif name in TEXT_COLUMNS:
                row.append(value)
            elif value in ('t', 'f'):
                row.append(value == 't')
            elif re.fullmatch(r'-?\d+', value):
                row.append(int(value))
            elif re.fullmatch(r'-?\d+\.\d+', value):
                row.append(float(value))
            elif re.fullmatch(r'\d{4}-\d{2}-\d{2}( \d{2}:\d{2}:\d{2}(\.\d+)?)?([+-]\d{2})?', value):
                row.append(datetime.fromisoformat(value[:19]) if len(value) > 10 else datetime.fromisoformat(value))
            else:
                row.append(value)
        rows.append(row)
    return rows


def base_workbook(schema, scope, public, qs):
    from openpyxl import Workbook
    from openpyxl.comments import Comment
    from openpyxl.formatting.rule import FormulaRule
    from openpyxl.styles import Alignment, Font, PatternFill
    from openpyxl.utils import get_column_letter
    from openpyxl.worksheet.table import Table, TableStyleInfo
    wb = Workbook()
    wb.remove(wb.active)
    for q in qs:
        ws = wb[q['sheet']] if q['sheet'] in wb.sheetnames else wb.create_sheet(q['sheet'])
        ws.sheet_view.rightToLeft = True
        row0 = q.get('start_row', 1)
        if q['name'] == 'itn_as_of':
            who_ar, who_en = ((f'{SCOPES[scope[0]][1]} {scope[1]}', f'{SCOPES[scope[0]][2]} {scope[1]}') if scope
                              else ('غرفة العمليات', 'overview'))
            title = ('حملة توزيع الناموسيات 2026: متابعة ' + who_ar
                     + (' — بيانات مراجعة من حملات سابقة' if schema != 'itn_work' else ''))
            how = (['نسخة ثابتة من البيانات كما كانت عند آخر تحديث أدناه؛ افتح الرابط مرة أخرى لبيانات أحدث. '
                    'لا يحتوي الملف أسماء المنازل.',
                    'A snapshot as of the refresh below; open the link again for newer data. Household names are not '
                    'in this file.'] if public else
                   ['التحديث تلقائي عند فتح الملف وكل 10 دقائق. أول مرة: اختر قاعدة البيانات واكتب اسم المستخدم '
                    'وكلمة المرور (للقراءة فقط) إذا طلبها Excel.',
                    'Data > Refresh All refreshes now. The first time, Excel asks for the database user and password '
                    '(read-only); it keeps them on this computer, not in the file.'])
            built = f'Built {datetime.now(timezone.utc):%Y-%m-%d %H:%M} UTC from {schema}'
            lines = [title, f'ITN 2026 operation room workbook · {who_en}'] + how + [
                'الخلايا الملونة: أحمر = متأخر أو لن يكمل، برتقالي = حالة تحتاج مراجعة (ليست خطأ).',
                built + ('.' if public else '; tables refill on refresh.')]
            for i, text in enumerate(lines, start=1):
                ws.cell(row=i, column=1, value=text).font = Font(bold=(i == 1), size=14 if i == 1 else 11)
            ws.column_dimensions['A'].width = 34
            ws.column_dimensions['B'].width = 34
        cols = q['columns']
        for j, ((_, header), note) in enumerate(zip(cols, q['notes']), start=1):
            c = ws.cell(row=row0, column=j, value=header)
            c.font = Font(bold=True)
            c.alignment = Alignment(wrap_text=True, vertical='top')
            c.comment = Comment(note, 'ITN')  # hover help: what the column means
            c.comment.width, c.comment.height = 320, 140
            if q['name'] != 'itn_as_of':
                ws.column_dimensions[get_column_letter(j)].width = max(10, min(28, len(header) + 4))
        rows = q['rows'] or [[None] * len(cols)]
        for i, r in enumerate(rows, start=row0 + 1):
            for j, v in enumerate(r, start=1):
                cell = ws.cell(row=i, column=j, value=v)
                if isinstance(v, datetime):
                    cell.number_format = 'yyyy-mm-dd hh:mm'
        last = get_column_letter(len(cols))
        ref = f'A{row0}:{last}{row0 + len(rows)}'
        table = Table(displayName=f'tbl_{q["name"][4:]}', ref=ref)
        table.tableStyleInfo = TableStyleInfo(name='TableStyleMedium2', showRowStripes=True)
        ws.add_table(table)
        q['ref'], q['table'] = ref, table.displayName
        if q['name'] != 'itn_as_of':
            ws.freeze_panes = ws.cell(row=row0 + 1, column=1)
        names = [c for c, _ in cols]
        for j, name in enumerate(names, start=1):  # ratios read as percentages, people per net with two decimals
            fmt = '0%' if name in PERCENT_COLUMNS else '0.00' if name == 'people_per_net' else None
            if fmt:  # as far as the colour rules reach, so rows a refresh adds keep it
                for i in range(row0 + 1, 5001):
                    ws.cell(row=i, column=j).number_format = fmt
        for col, scope, colour, rule in q['formats']:  # rules on the sheet's own values, never formulas in cells
            letter = get_column_letter(names.index(col) + 1)
            test = re.sub(r'\{(\w+)\}', lambda m: f'${get_column_letter(names.index(m.group(1)) + 1)}{row0 + 1}', rule)
            target = f'A{row0 + 1}:{last}5000' if scope == 'row' else f'{letter}{row0 + 1}:{letter}5000'
            ws.conditional_formatting.add(target, FormulaRule(formula=[test], fill=PatternFill('solid', fgColor=colour)))
    buf = io.BytesIO()
    wb.save(buf)
    return buf.getvalue()


def data_mashup(qs, now):
    """The DataMashup part: every query in one package, as MS-QDEFF and the Mar 2024 workbook lay it out."""
    bom = b'\xef\xbb\xbf'
    section = 'section Section1;\r\n' + ''.join(f'\r\nshared {q["name"]} = {q["m"]};\r\n' for q in qs)
    package = io.BytesIO()
    with zipfile.ZipFile(package, 'w', zipfile.ZIP_DEFLATED) as z:
        z.writestr('Config/Package.xml', bom + (
            '<?xml version="1.0" encoding="utf-8"?><Package xmlns:xsd="http://www.w3.org/2001/XMLSchema" '
            'xmlns:xsi="http://www.w3.org/2001/XMLSchema-instance"><Version>2.126.227.0</Version>'
            '<MinVersion>2.21.0.0</MinVersion><Culture>en-US</Culture></Package>').encode())
        z.writestr('[Content_Types].xml', bom + (
            '<?xml version="1.0" encoding="utf-8"?><Types xmlns="http://schemas.openxmlformats.org/package/2006/'
            'content-types"><Default Extension="xml" ContentType="text/xml" /><Default Extension="m" '
            'ContentType="application/x-ms-m" /></Types>').encode())
        z.writestr('Formulas/Section1.m', section.encode())
    package = package.getvalue()
    permissions = bom + (
        '<?xml version="1.0" encoding="utf-8"?><PermissionList xmlns:xsd="http://www.w3.org/2001/XMLSchema" '
        'xmlns:xsi="http://www.w3.org/2001/XMLSchema-instance"><CanEvaluateFuturePackages>false'
        '</CanEvaluateFuturePackages><FirewallEnabled>true</FirewallEnabled></PermissionList>').encode()
    items = ['<Item><ItemLocation><ItemType>AllFormulas</ItemType><ItemPath /></ItemLocation><StableEntries />'
             '</Item>']
    for q in qs:
        names = ','.join(f'&quot;{c}&quot;' for c, _ in q['columns'])
        entries = [('IsPrivate', 'l0'), ('FillEnabled', 'l1'), ('FillObjectType', 'sTable'),
                   ('FillToDataModelEnabled', 'l0'), ('NavigationStepName', 'sNavigation'),
                   ('ResultType', 'sTable'), ('NameUpdatedAfterFill', 'l0'), ('FillTarget', f's{q["table"]}'),
                   ('BufferNextRefresh', 'l1'), ('FilledCompleteResultToWorksheet', 'l1'),
                   ('AddedToDataModel', 'l0'), ('FillCount', f'l{len(q["rows"])}'), ('FillErrorCode', 'sUnknown'),
                   ('FillErrorCount', 'l0'), ('FillLastUpdated', f'd{now:%Y-%m-%dT%H:%M:%S}.0000000Z'),
                   ('FillColumnNames', f's[{names}]'), ('FillStatus', 'sComplete'),
                   ('QueryID', f's{uuid.uuid4()}')]
        items.append(f'<Item><ItemLocation><ItemType>Formula</ItemType><ItemPath>Section1/{q["name"]}</ItemPath>'
                     '</ItemLocation><StableEntries>' +
                     ''.join(f'<Entry Type="{t}" Value="{v}" />' for t, v in entries) + '</StableEntries></Item>')
    metadata_xml = bom + ('<?xml version="1.0" encoding="utf-8"?><LocalPackageMetadataFile '
                          'xmlns:xsd="http://www.w3.org/2001/XMLSchema" xmlns:xsi="http://www.w3.org/2001/XMLSchema-'
                          'instance"><Items>' + ''.join(items) + '</Items></LocalPackageMetadataFile>').encode()
    empty_zip = b'PK\x05\x06' + b'\x00' * 18
    metadata = struct.pack('<II', 0, len(metadata_xml)) + metadata_xml + struct.pack('<I', len(empty_zip)) + empty_zip
    blob = (struct.pack('<II', 0, len(package)) + package + struct.pack('<I', len(permissions)) + permissions +
            struct.pack('<I', len(metadata)) + metadata + struct.pack('<I', 0))  # no permission bindings
    text = ('<?xml version="1.0" encoding="utf-16"?><DataMashup xmlns="http://schemas.microsoft.com/DataMashup">'
            + base64.b64encode(blob).decode('ascii') + '</DataMashup>')
    return b'\xff\xfe' + text.encode('utf-16-le')


def wire(xlsx, qs, now):
    """Add the DataMashup, connections and query tables that Excel's Power Query uses to the openpyxl file."""
    src = zipfile.ZipFile(io.BytesIO(xlsx))
    parts = {n: src.read(n) for n in src.namelist()}
    main = 'http://schemas.openxmlformats.org/spreadsheetml/2006/main'
    rel_ns = 'http://schemas.openxmlformats.org/officeDocument/2006/relationships'
    sheets = re.findall(r'<sheet [^>]*name="([^"]+)"', parts['xl/workbook.xml'].decode('utf-8'))
    connections, defined = [], []
    table_parts = {re.search(r'displayName="([^"]+)"', parts[n].decode('utf-8')).group(1): n
                   for n in parts if re.fullmatch(r'xl/tables/table\d+\.xml', n)}
    for i, q in enumerate(qs, start=1):
        connections.append(
            f'<connection id="{i}" keepAlive="1" interval="{REFRESH_MINUTES}" name="Query - {q["name"]}" '
            f'description="Connection to the \'{q["name"]}\' query in the workbook." type="5" refreshedVersion="8" '
            f'background="1" refreshOnLoad="1" saveData="1"><dbPr connection="Provider=Microsoft.Mashup.OleDb.1;'
            f'Data Source=$Workbook$;Location={q["name"]};Extended Properties=&quot;&quot;" '
            f'command="SELECT * FROM [{q["name"]}]"/></connection>')
        n = len(q['columns'])
        fields = ''.join(f'<queryTableField id="{k}" name="{c}" tableColumnId="{k}"/>'
                         for k, (c, _) in enumerate(q['columns'], start=1))
        parts[f'xl/queryTables/queryTable{i}.xml'] = (
            f'<?xml version="1.0" encoding="UTF-8" standalone="yes"?>\n<queryTable xmlns="{main}" '
            f'name="ExternalData_{i}" connectionId="{i}" autoFormatId="16" applyNumberFormats="0" '
            f'applyBorderFormats="0" applyFontFormats="0" applyPatternFormats="0" applyAlignmentFormats="0" '
            f'applyWidthHeightFormats="0"><queryTableRefresh nextId="{n + 1}"><queryTableFields count="{n}">'
            f'{fields}</queryTableFields></queryTableRefresh></queryTable>').encode()
        tpart = table_parts[q['table']]
        x = parts[tpart].decode('utf-8')
        x = re.sub(r'<table ', '<table tableType="queryTable" ', x, count=1)
        x = re.sub(r'<tableColumn id="(\d+)" ', lambda m: f'<tableColumn id="{m.group(1)}" uniqueName="{m.group(1)}" '
                   f'queryTableFieldId="{m.group(1)}" ', x)
        parts[tpart] = x.encode()
        parts[tpart.replace('xl/tables/', 'xl/tables/_rels/') + '.rels'] = (
            '<?xml version="1.0" encoding="UTF-8" standalone="yes"?>\n<Relationships xmlns="http://schemas.'
            'openxmlformats.org/package/2006/relationships"><Relationship Id="rId1" Type="'
            f'{rel_ns}/queryTable" Target="../queryTables/queryTable{i}.xml"/></Relationships>').encode()
        sheet = sheets.index(q['sheet'])
        a, b = q['ref'].split(':')
        col_a, row_a = re.match(r'([A-Z]+)(\d+)', a).groups()
        col_b, row_b = re.match(r'([A-Z]+)(\d+)', b).groups()
        defined.append(f'<definedName name="ExternalData_{i}" localSheetId="{sheet}" hidden="1">'
                       f"'{q['sheet']}'!${col_a}${row_a}:${col_b}${row_b}</definedName>")
    parts['xl/connections.xml'] = (f'<?xml version="1.0" encoding="UTF-8" standalone="yes"?>\n<connections '
                                   f'xmlns="{main}">' + ''.join(connections) + '</connections>').encode()
    parts['customXml/item1.xml'] = data_mashup(qs, now)
    parts['customXml/itemProps1.xml'] = (
        '<?xml version="1.0" encoding="UTF-8" standalone="no"?>\n<ds:datastoreItem ds:itemID="{'
        f'{str(uuid.uuid4()).upper()}' '}" xmlns:ds="http://schemas.openxmlformats.org/officeDocument/2006/'
        'customXml"><ds:schemaRefs><ds:schemaRef ds:uri="http://schemas.microsoft.com/DataMashup"/></ds:schemaRefs>'
        '</ds:datastoreItem>').encode()
    parts['customXml/_rels/item1.xml.rels'] = (
        '<?xml version="1.0" encoding="UTF-8" standalone="yes"?>\n<Relationships xmlns="http://schemas.'
        'openxmlformats.org/package/2006/relationships"><Relationship Id="rId1" Type="'
        f'{rel_ns}/customXmlProps" Target="itemProps1.xml"/></Relationships>').encode()
    rels = parts['xl/_rels/workbook.xml.rels'].decode('utf-8')
    rels = rels.replace('</Relationships>',
                        f'<Relationship Id="rId900" Type="{rel_ns}/connections" Target="connections.xml"/>'
                        f'<Relationship Id="rId901" Type="{rel_ns}/customXml" Target="../customXml/item1.xml"/>'
                        '</Relationships>')
    parts['xl/_rels/workbook.xml.rels'] = rels.encode()
    wb = parts['xl/workbook.xml'].decode('utf-8')
    names = ''.join(defined)
    wb = (wb.replace('</definedNames>', names + '</definedNames>') if '</definedNames>' in wb
          else wb.replace('</sheets>', '</sheets><definedNames>' + names + '</definedNames>'))
    parts['xl/workbook.xml'] = wb.encode()
    ct = parts['[Content_Types].xml'].decode('utf-8')
    overrides = ('<Override PartName="/xl/connections.xml" ContentType="application/vnd.openxmlformats-'
                 'officedocument.spreadsheetml.connections+xml"/>'
                 '<Override PartName="/customXml/itemProps1.xml" ContentType="application/vnd.openxmlformats-'
                 'officedocument.customXmlProperties+xml"/>' +
                 ''.join(f'<Override PartName="/xl/queryTables/queryTable{i}.xml" ContentType="application/'
                         f'vnd.openxmlformats-officedocument.spreadsheetml.queryTable+xml"/>'
                         for i in range(1, len(qs) + 1)))
    parts['[Content_Types].xml'] = ct.replace('</Types>', overrides + '</Types>').encode()
    out = io.BytesIO()
    with zipfile.ZipFile(out, 'w', zipfile.ZIP_DEFLATED) as z:
        z.writestr('[Content_Types].xml', parts.pop('[Content_Types].xml'))
        for name, data in parts.items():
            z.writestr(name, data)
    return out.getvalue()


def build(schema, scope=None, public=False):
    """One workbook as bytes, with its queries and their rows. Live, it carries the queries Excel refreshes; public,
    it is a snapshot without them and without the sheets that hold household names."""
    try:
        import openpyxl  # noqa: F401
    except ImportError:
        raise SystemExit('workbook needs openpyxl: pip install openpyxl')
    now = datetime.now(timezone.utc).replace(microsecond=0, tzinfo=None)
    qs = queries(schema, scope, public)
    texts = column_texts(schema)
    for q in qs:
        resolve(q, texts)
        q['rows'] = prefill(q, schema)
    xlsx = base_workbook(schema, scope, public, qs)
    return (xlsx if public else wire(xlsx, qs, now)), qs


def workbook(officer, schema, out_dir):
    """Write one live workbook, an officer's or (without one) the overview; return its path."""
    xlsx, qs = build(schema, ('officer', officer) if officer else None)
    out_dir = Path(out_dir) if out_dir else ((itn.DRIVE / 'itns-2026-outputs' / 'workbooks') if itn.DRIVE.exists()
                                             else (Path.home() / 'itn_outputs' / 'workbooks'))
    out_dir.mkdir(parents=True, exist_ok=True)
    label = f'officer_{officer}' if officer else 'overview'
    path = out_dir / f'itn_{label}{"" if schema == "itn_work" else "_" + schema}.xlsx'
    path.write_bytes(xlsx)
    path.with_suffix('.m').write_text(  # the queries as text, to paste into Power Query if Excel rejects the file
        'section Section1;\r\n' + ''.join(f'\r\nshared {q["name"]} = {q["m"]};\r\n' for q in qs), encoding='utf-8')
    print(f'{path}: {len(qs)} queries; ' + ', '.join(f'{q["sheet"]} {len(q["rows"])} rows' for q in qs))
    return path
