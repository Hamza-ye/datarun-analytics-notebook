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
RED, GREEN, AMBER = 'F8D7D7', 'D7F2D7', 'FDECC8'  # light tints of the status colours; the TRUE/FALSE text stays

# Columns per sheet, by name. Headers and header notes come from itn_column_text (inputs/itn_column_descriptions.csv);
# a column the sheet computes itself takes its texts from the sheet's own entries below (local, counts, sums).
LOCALITY_COLUMNS = ['phase', 'district', 'subdistrict', 'locality_code', 'locality_name', 'team_code',
                    'team_user_names', 'supervisor_team', 'planned_day', 'expected_end_day', 'start_date', 'expected_end_date',
                    'coverage_state', 'status', 'last_workday', 'last_report_at', 'households', 'planned_nets',
                    'nets_given', 'remaining_nets', 'planned_people', 'people_reached', 'late_start', 'overrunning',
                    'left_behind', 'finished', 'flag_nets_outside_band', 'flag_people_per_net', 'flag_done_empty']
TEAM_COLUMNS = ['phase', 'district', 'supervisor_team', 'team_code', 'team_user_names', 'days_left', 'workdays', 'pace_people',
                'past_pace_people', 'pace_source', 'pace_against_past', 'remaining_people', 'days_needed_people',
                'days_needed_nets', 'days_needed_households', 'spare_days', 'short_people', 'short_nets',
                'short_households', 'planned_nets', 'nets_given', 'planned_people', 'people_reached']
TEAM_DAY_COLUMNS = ['supervisor_team', 'team_code', 'workday', 'households', 'nets', 'people']
CANDIDATE_FLAGS = ['flag_entry_repeated', 'flag_card_tier2', 'flag_name_tier3', 'flag_new_name_listed',
                   'flag_family_split', 'flag_nonsense_name']
CANDIDATE_COLUMNS = ['district', 'locality_name', 'locality_code', 'team_code', 'workday', 'household_name',
                     'to_check', 'check_reasons', 'card_number', 'list_status', 'population', 'nets', 'flag_entry_repeated', 'flag_card_tier2',
                     'flag_name_and_counts', 'flag_name_tier3', 'flag_new_name_listed', 'flag_family_split',
                     'flag_family_split_son_new', 'flag_nonsense_name', 'card_group', 'name_group', 'family_group',
                     'entry_uid', 'submission_uid']
# Listed households not served in a village reported done: without record, or with a similar new name to compare
LIST_COLUMNS = ['district', 'locality_name', 'locality_code', 'team_code', 'team_user_names', 'household_name',
                'without_record', 'similar_new_name', 'similar_kind', 'entry_uid']
DISTRICT_COLUMNS = ['phase', 'governorate', 'district', 'shares', 'done', 'in_progress', 'no_report', 'finished',
                    'late_start', 'overrunning', 'left_behind', 'planned_nets', 'nets_given', 'remaining_nets',
                    'planned_people', 'people_reached', 'households', 'listed_households']
SUPERVISOR_COLUMNS = ['phase', 'supervisor_team', 'supervisor_user_names', 'warehouse', 'teams', 'teams_short', 'spare_days', 'short_days',
                      'remaining_people']
PAIR_COLUMNS = ['district', 'locality_name', 'locality_code', 'team_code_a', 'team_code_b', 'household_name_a',
                'household_name_b', 'card_a', 'card_b', 'people_a', 'people_b', 'nets_a', 'nets_b', 'agreement',
                'score', 'likely_duplicate', 'possible_duplicate', 'side', 'pair_key']
AS_OF_COLUMNS = ['newest_upload_yemen', 'refreshed_yemen']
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
}
SUPERVISOR_TEXTS = {
    'teams': ('الفرق', 'Field teams of the supervisor with a plan share.', 'فرق المشرف الميدانية التي لها حصة في الخطة.'),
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


def queries(kind, schema, officer):
    """The workbook's queries: name, sheet, M code, prefill SQL, columns, conditional formats."""
    who = f'[officer_code] = {m_text(officer)}' if officer else 'true'
    sql_who = f"officer_code = '{officer}'" if officer else 'true'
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
    if kind == 'overview':
        district_aggs = [('shares', 'Table.RowCount(_)', 'Int64.Type')] + [
            (n, f'List.Count(List.Select([coverage_state], each _ = {m_text(s)}))', 'Int64.Type')
            for n, s in (('done', 'done'), ('in_progress', 'in progress'), ('no_report', 'no report'))] + [
            (n, f'List.Count(List.Select([{n}], each _ = true))', 'Int64.Type')
            for n in ('finished', 'late_start', 'overrunning', 'left_behind')] + [
            (n, f'List.Sum([{n}])', 'type nullable number')
            for n in ('planned_nets', 'nets_given', 'remaining_nets', 'planned_people', 'people_reached', 'households',
                      'listed_households')]
        supervisor_aggs = [('teams', 'Table.RowCount(_)', 'Int64.Type'),
                           ('teams_short', 'List.Count(List.Select([short_people], each _ = true))', 'Int64.Type'),
                           ('spare_days', 'List.Sum(List.Transform([spare_days], each if _ = null then 0 else '
                                          'List.Max({_, 0})))', 'type number'),
                           ('short_days', 'List.Sum(List.Transform([spare_days], each if _ = null then 0 else '
                                          'List.Min({_, 0})))', 'type number'),
                           ('remaining_people', 'List.Sum([remaining_people])', 'type nullable number')]
        return [as_of, {
            'name': 'itn_districts', 'sheet': 'المديريات', 'columns': DISTRICT_COLUMNS,
            'relation': 'itn_locality_progress', 'local': DISTRICT_TEXTS,
            'counts': {'finished': ('finished', 'منتهية'), 'late_start': ('late_start', 'لم تبدأ في موعدها'),
                       'overrunning': ('overrunning', 'تجاوزت نهايتها'), 'left_behind': ('left_behind', 'تُركت قبل إكمالها')},
            'sums': {'planned_nets', 'nets_given', 'remaining_nets', 'planned_people', 'people_reached', 'households',
                     'listed_households'},
            'lead': ("Shares of the district where:", 'حصص المديرية التي فيها:', "Total over the district's shares.",
                     'المجموع لحصص المديرية.'),
            'm': 'let\n' + source(schema, 'itn_locality_progress_v') +
                 '    Grouped = Table.Group(Navigation, {"phase", "governorate", "district"}, {' +
                 ', '.join(f'{{{m_text(n)}, each {e}, {t}}}' for n, e, t in district_aggs) + '}),\n'
                 '    Sorted = Table.Sort(Grouped, {{"phase", Order.Ascending}, {"governorate", Order.Ascending}, '
                 '{"district", Order.Ascending}})\nin\n    Sorted',
            'sql': f"""SELECT phase, governorate, district, count(*), count(*) FILTER (WHERE coverage_state = 'done'),
                count(*) FILTER (WHERE coverage_state = 'in progress'), count(*) FILTER (WHERE coverage_state = 'no report'),
                count(*) FILTER (WHERE finished), count(*) FILTER (WHERE late_start), count(*) FILTER (WHERE overrunning),
                count(*) FILTER (WHERE left_behind), sum(planned_nets), sum(nets_given), sum(remaining_nets),
                sum(planned_people), sum(people_reached), sum(households), sum(listed_households)
                FROM "{schema}".itn_locality_progress GROUP BY 1, 2, 3 ORDER BY 1, 2, 3""",
            'formats': [('late_start', 'number', RED), ('overrunning', 'number', RED)],
        }, {
            'name': 'itn_supervisors', 'sheet': 'المشرفون', 'columns': SUPERVISOR_COLUMNS,
            'relation': 'itn_team_progress', 'local': SUPERVISOR_TEXTS,
            'counts': {'teams_short': ('short_people', 'فرق لن تكمل')}, 'sums': {'remaining_people'},
            'lead': ("Teams of the supervisor where:", 'فرق المشرف التي فيها:', "Total over the supervisor's teams.",
                     'المجموع لفرق المشرف.'),
            'm': 'let\n' + source(schema, 'itn_team_progress_v') +
                 '    Grouped = Table.Group(Navigation, {"phase", "supervisor_team", "supervisor_user_names", "warehouse"}, {' +
                 ', '.join(f'{{{m_text(n)}, each {e}, {t}}}' for n, e, t in supervisor_aggs) + '}),\n'
                 '    Sorted = Table.Sort(Grouped, {{"short_days", Order.Ascending}, {"supervisor_team", Order.Ascending}})'
                 '\nin\n    Sorted',
            'sql': f"""SELECT phase, supervisor_team, supervisor_user_names, warehouse, count(*), count(*) FILTER (WHERE short_people),
                coalesce(sum(greatest(spare_days, 0)), 0), coalesce(sum(least(spare_days, 0)), 0), sum(remaining_people)
                FROM "{schema}".itn_team_progress GROUP BY 1, 2, 3, 4 ORDER BY 8, 2""",
            'formats': [('teams_short', 'number', RED)],
        }]
    candidate_test = ' or '.join(f'[{f}] = true' for f in ['to_check'] + CANDIDATE_FLAGS)
    return [as_of, {
        'name': 'itn_localities', 'sheet': 'القرى', 'columns': LOCALITY_COLUMNS, 'relation': 'itn_locality_progress',
        'm': 'let\n' + source(schema, 'itn_locality_progress_v') +
             f'    Officer = Table.SelectRows(Navigation, each {who}),\n'
             f'    Columns = Table.SelectColumns(Officer, {m_list(LOCALITY_COLUMNS)}),\n'
             '    Sorted = Table.Sort(Columns, {{"phase", Order.Ascending}, {"planned_day", Order.Ascending}, '
             '{"team_code", Order.Ascending}})\nin\n    Sorted',
        'sql': f"""SELECT {', '.join(LOCALITY_COLUMNS)} FROM "{schema}".itn_locality_progress
            WHERE {sql_who} ORDER BY phase, planned_day, team_code""",
        'formats': [('late_start', 'row', RED), ('overrunning', 'row', RED), ('left_behind', 'row', RED),
                    ('finished', 'cell', GREEN)],
    }, {
        'name': 'itn_teams', 'sheet': 'توقع الفرق', 'columns': TEAM_COLUMNS, 'relation': 'itn_team_progress',
        'm': 'let\n' + source(schema, 'itn_team_progress_v') +
             f'    Officer = Table.SelectRows(Navigation, each {who}),\n'
             f'    Columns = Table.SelectColumns(Officer, {m_list(TEAM_COLUMNS)}),\n'
             '    Sorted = Table.Sort(Columns, {{"spare_days", Order.Ascending}})\nin\n    Sorted',
        'sql': f"""SELECT {', '.join(TEAM_COLUMNS)} FROM "{schema}".itn_team_progress
            WHERE {sql_who} ORDER BY spare_days NULLS LAST""",
        'formats': [('short_people', 'row', RED), ('short_nets', 'cell', AMBER), ('short_households', 'cell', AMBER)],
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
        'relation': 'itn_household_fact',
        'm': 'let\n' + source(schema, 'itn_household_fact_v') +
             f'    Candidates = Table.SelectRows(Navigation, each {who} and [before_start] = false and '
             f'({candidate_test})),\n'
             f'    Columns = Table.SelectColumns(Candidates, {m_list(CANDIDATE_COLUMNS)}),\n'
             '    Sorted = Table.Sort(Columns, {{"to_check", Order.Descending}, {"card_group", Order.Ascending}, '
             '{"name_group", Order.Ascending}, '
             '{"family_group", Order.Ascending}})\nin\n    Sorted',
        'sql': f"""SELECT {', '.join(CANDIDATE_COLUMNS)} FROM "{schema}".itn_household_fact
            WHERE {sql_who} AND NOT before_start AND ({' OR '.join(['to_check'] + CANDIDATE_FLAGS)})
            ORDER BY to_check DESC, card_group, name_group, family_group""",
        'formats': [('to_check', 'row', AMBER)] + [(f, 'cell', AMBER)
                                                   for f in CANDIDATE_FLAGS + ['flag_family_split_son_new']],
    }, {
        'name': 'itn_list_missed', 'sheet': 'من القائمة بلا سجل', 'columns': LIST_COLUMNS,
        'relation': 'itn_list_entry',
        'm': 'let\n' + source(schema, 'itn_list_entry_v') +
             f'    Missed = Table.SelectRows(Navigation, each {who} and [village_done] = true and [served] = false),\n'
             f'    Columns = Table.SelectColumns(Missed, {m_list(LIST_COLUMNS)}),\n'
             '    Sorted = Table.Sort(Columns, {{"locality_code", Order.Ascending}, {"without_record", Order.Descending}, '
             '{"household_name", Order.Ascending}})\nin\n    Sorted',
        'sql': f"""SELECT {', '.join(LIST_COLUMNS)} FROM "{schema}".itn_list_entry
            WHERE {sql_who} AND village_done AND NOT served ORDER BY locality_code, without_record DESC, household_name""",
        'formats': [('without_record', 'row', AMBER)],
    }, {
        'name': 'itn_pairs', 'sheet': 'أزواج للمراجعة', 'columns': PAIR_COLUMNS, 'relation': 'itn_household_pair',
        'm': 'let\n' + source(schema, 'itn_household_pair_v') +
             f'    Pairs = Table.SelectRows(Navigation, each {who} and ([likely_duplicate] = true or '
             '[possible_duplicate] = true)),\n'
             f'    Columns = Table.SelectColumns(Pairs, {m_list(PAIR_COLUMNS)}),\n'
             '    Sorted = Table.Sort(Columns, {{"score", Order.Descending}})\nin\n    Sorted',
        'sql': f"""SELECT {', '.join(PAIR_COLUMNS)} FROM "{schema}".itn_household_pair
            WHERE {sql_who} AND (likely_duplicate OR possible_duplicate) ORDER BY score DESC""",
        'formats': [('likely_duplicate', 'row', RED), ('possible_duplicate', 'row', AMBER)],
    }]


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


def base_workbook(kind, officer, schema, qs, data):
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
            title = ('حملة توزيع الناموسيات 2026: متابعة ' + (f'مسؤول المتابعة {officer}' if officer else 'غرفة العمليات')
                     + (' — بيانات مراجعة من حملات سابقة' if schema != 'itn_work' else ''))
            lines = [title,
                     'ITN 2026 operation room workbook' + (f' · officer {officer}' if officer else ' · overview'),
                     'التحديث تلقائي عند فتح الملف وكل 10 دقائق. أول مرة: اختر قاعدة البيانات واكتب اسم المستخدم '
                     'وكلمة المرور (للقراءة فقط) إذا طلبها Excel.',
                     'Data > Refresh All refreshes now. The first time, Excel asks for the database user and password '
                     '(read-only); it keeps them on this computer, not in the file.',
                     'الخلايا الملونة: أحمر = متأخر أو لن يكمل، أخضر = منتهية، برتقالي = حالة تحتاج مراجعة (ليست خطأ).',
                     f'Built {datetime.now(timezone.utc):%Y-%m-%d %H:%M} UTC from {schema}; tables refill on refresh.']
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
        rows = data[q['name']] or [[None] * len(cols)]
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
        for col, scope, colour in q['formats']:  # keyed on the flag columns' values, never on formulas in cells
            k = names.index(col) + 1
            letter = get_column_letter(k)
            test = f'${letter}{row0 + 1}=TRUE' if scope != 'number' else f'${letter}{row0 + 1}>0'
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


def workbook(kind, officer, schema, out_dir):
    """Write one workbook; return its path."""
    try:
        import openpyxl  # noqa: F401
    except ImportError:
        raise SystemExit('workbook needs openpyxl: pip install openpyxl')
    now = datetime.now(timezone.utc).replace(microsecond=0, tzinfo=None)
    qs = queries(kind, schema, officer)
    texts = column_texts(schema)
    for q in qs:
        resolve(q, texts)
    data = {q['name']: prefill(q, schema) for q in qs}
    for q in qs:
        q['rows'] = data[q['name']]
    xlsx = wire(base_workbook(kind, officer, schema, qs, data), qs, now)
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
