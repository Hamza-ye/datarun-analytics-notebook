"""Keep the ITN 2026 data sources in Superset current; build a first dashboard draft from them when asked.

By default it writes only the six datasets: their columns' labels and descriptions, and the metrics defined here.
Metrics and calculated columns that someone added in Superset are kept. Dashboards and charts belong to whoever edits
them in Superset (superset-lab/START_HERE.md), so they are never touched.

`--layout` also creates the first draft's charts and dashboard, and refuses if that dashboard exists. `--layout
--overwrite` replaces an existing draft's charts and layout, losing every edit made in Superset; it leaves the
published state as it is.

Runs inside the Superset app context, as the other activities' dashboard scripts do:
    ssh nmcp@k8s-api.lab "kubectl -n superset exec -i deploy/superset -- python -" \\
        < activities/itn/dashboards/apply_itn_operations_dashboard.py
Options go after `python -`. `--review` works on the review copy instead: the itn_review schema, whose data shows phase 1
halfway through (`itn.py review-data`), with its own datasets, charts and slug.
Specification: activities/itn/dashboards/README.md. Datasets are the itn_work relations themselves, so filters and
Drill to Detail reach the rows; every metric lives once, on its dataset. Column labels and the descriptions shown when
hovering a header come from itn_column_text (inputs/itn_column_descriptions.csv, published by `itn.py build` or
`load-inputs`), so rerun this after those change. Check it afterwards with validate_itn_operations_dashboard.py.
"""
import json
import sys
from datetime import datetime

from superset.app import create_app

REVIEW = '--review' in sys.argv[1:]
LAYOUT = '--layout' in sys.argv[1:]
OVERWRITE = '--overwrite' in sys.argv[1:]
DATABASE_ID = 1  # datarun_meta
SCHEMA = 'itn_review' if REVIEW else 'itn_work'
DASHBOARD_TITLE = 'ITN 2026 — Operations room / غرفة العمليات' + (' — REVIEW DATA / بيانات تجريبية' if REVIEW else '')
DASHBOARD_SLUG = 'itn-2026-operations' + ('-review' if REVIEW else '')
CHART_SUFFIX = ' [review data]' if REVIEW else ''
CACHE_SECONDS = 600  # no longer than the refresh interval (contract, Physical surface and refresh)

COUNTED = 'NOT before_start'  # training uploads and declared tests are left out by default


def count_if(condition):
    return f'SUM(CASE WHEN {condition} THEN 1 ELSE 0 END)'


def ratio(numerator, denominator):
    return f'{numerator}::numeric / NULLIF({denominator}, 0)'


class FromColumn:
    """A metric description made of a short lead and the description of the column it counts, so a rule and its
    thresholds are written once, in inputs/itn_column_descriptions.csv and inputs/itn_parameter.csv."""
    def __init__(self, column, en, ar):
        self.column, self.en, self.ar = column, en, ar


COUNT_OF = ('Count of:', 'عدد الحالات:')  # the lead of a metric that counts a flag column

# Metrics: (name, SQL expression, (English, Arabic) or FromColumn). Column labels and descriptions are not here:
# they come from itn_column_text (inputs/itn_column_descriptions.csv).
DATASETS = {
    'progress': {
        'table_name': 'itn_locality_progress',
        'main_dttm_col': None,
        'description': 'ITN 2026 progress, one row per route share: plan, quantities given, current status, lateness, '
                       'remaining need, nets and people expected by day, village checks. Training uploads and declared '
                       'tests are left out. Contract: activities/itn/ITN_OPERATIONAL_ANALYTICS_CONTRACT.md.',
        'metrics': [
            ('shares', 'COUNT(*)', ("Route shares: a village, or one team's part of a split village.",
                                    'حصص خط السير: قرية، أو جزء فريق من قرية مقسمة.')),
            ('shares_done', count_if("coverage_state = 'done'"), ('Shares whose current status is DONE.',
                                                                  'الحصص التي حالتها الحالية منجزة.')),
            ('shares_finished', count_if('finished'), ('Shares finished: done, not targeted, or merged.',
                                                       'الحصص المنتهية: منجزة أو لم تُستهدف أو مدمجة.')),
            ('share_done', ratio(count_if("coverage_state = 'done'"), 'COUNT(*)'), ('Done shares ÷ shares.',
                                                                                    'الحصص المنجزة ÷ الحصص.')),
            ('shares_in_progress', count_if("coverage_state = 'in progress'"),
             ('Shares whose current status is IN_PROGRESS.', 'الحصص التي حالتها الحالية قيد التنفيذ.')),
            ('shares_no_report', count_if("coverage_state = 'no report'"),
             ('Shares with no counted visit yet.', 'الحصص التي لم تُحتسب لها أي زيارة بعد.')),
            ('late_start', count_if('late_start'), FromColumn('late_start', *COUNT_OF)),
            ('shares_uploads_not_open', count_if('NOT uploads_open'),
             ('Shares whose area DataRun does not accept uploads from yet (go-live rule); no lateness counts there.',
              'الحصص التي لا يقبل داتا رن بلاغات منطقتها بعد (قاعدة بدء الاستقبال)؛ ولا يُحتسب فيها تأخر.')),
            ('overrunning', count_if('overrunning'), FromColumn('overrunning', *COUNT_OF)),
            ('left_behind', count_if('left_behind'), FromColumn('left_behind', *COUNT_OF)),
            ('villages_attention', count_if('attention IS NOT NULL'), FromColumn('attention', *COUNT_OF)),
            ('planned_nets', 'SUM(planned_nets)', ('Planned nets of the shares (route plan).',
                                                   'الناموسيات المخططة للحصص (خطة خط السير).')),
            ('nets_given', 'SUM(nets_given)', ("Nets given on the shares, from their counted household rows.",
                                               'الناموسيات الموزعة في الحصص من صفوف المنازل المحتسبة.')),
            ('nets_vs_plan', ratio('SUM(nets_given)', 'SUM(planned_nets)'), ('Nets given ÷ planned nets.',
                                                                             'الناموسيات الموزعة ÷ المخططة.')),
            ('planned_people', 'SUM(planned_people)', ('Planned people of the shares.', 'الأفراد المخططون للحصص.')),
            ('people_reached', 'SUM(people_reached)', ("People in the shares' counted household rows.",
                                                       'الأفراد في صفوف المنازل المحتسبة للحصص.')),
            ('people_vs_plan', ratio('SUM(people_reached)', 'SUM(planned_people)'),
             ('People reached ÷ planned people.', 'الأفراد ÷ الأفراد المخططون.')),
            ('households', 'SUM(households)', ('Household rows counted on the shares.',
                                               'صفوف المنازل المحتسبة للحصص.')),
            ('listed_households', 'SUM(listed_households)', ('Households on the pre-campaign lists.',
                                                             'المنازل في القوائم المسبقة.')),
            ('households_vs_list', ratio('SUM(households)', 'SUM(listed_households)'),
             ('Households ÷ listed households. New households count too, so it can reach 100% while listed '
              'households were missed: see listed served.',
              'المنازل ÷ منازل القوائم. تُحسب المنازل الجديدة أيضاً، فقد يبلغ 100% مع أن منازل من القائمة فاتت: انظر '
              'المستلمة من القائمة.')),
            ('listed_served', 'SUM(listed_served)', FromColumn('listed_served', 'Sum of:', 'مجموع:')),
            ('listed_served_share', ratio('SUM(listed_served)', 'SUM(listed_households)'),
             ('Listed households served ÷ listed households.', 'منازل القائمة المستلمة ÷ منازل القائمة.')),
            ('households_short', 'SUM(households_short)', FromColumn('households_short', 'Sum of:', 'مجموع:')),
            ('remaining_nets', 'SUM(remaining_nets)', ('Planned minus given nets, over shares not finished.',
                                                       'الناموسيات المخططة ناقص الموزعة في الحصص غير المنتهية.')),
        ] + [(f'expected_nets_day_{d}', f'SUM(expected_nets_d{d})',
              FromColumn(f'expected_nets_d{d}', 'Total:', 'المجموع:')) for d in range(1, 7)] + [
            ('villages_outside_band', count_if('flag_nets_outside_band'),
             FromColumn('flag_nets_outside_band', *COUNT_OF)),
            ('villages_people_per_net', count_if('flag_people_per_net'),
             FromColumn('flag_people_per_net', *COUNT_OF)),
            ('villages_done_empty', count_if('flag_done_empty'), FromColumn('flag_done_empty', *COUNT_OF)),
        ],
    },
    'visits': {
        'table_name': 'itn_visit_fact',
        'main_dttm_col': 'received_at',
        'description': 'ITN 2026 visits: one row per active distribution submission; team columns are the submitting '
                       'team, place and plan labels come from the locality\'s share.',
        'metrics': [
            ('visits', 'COUNT(*)', ('Distribution submissions: one per visit to a village.',
                                    'بلاغات التوزيع: بلاغ لكل زيارة لقرية.')),
            ('late_reports', count_if('late_hours > 24'),
             ('Visits received more than 24 hours after the form was finished.',
              'زيارات وصلت بعد أكثر من 24 ساعة من إنهاء الاستمارة.')),
            ('different_day', count_if('different_day'), FromColumn('different_day', *COUNT_OF)),
            ('training_and_tests', count_if('before_start'), FromColumn('before_start', *COUNT_OF)),
            ('clock_warnings', count_if('clock_warning'), FromColumn('clock_warning', *COUNT_OF)),
        ],
    },
    'households': {
        'table_name': 'itn_household_fact',
        'main_dttm_col': None,
        'description': 'ITN 2026 households: one row per household row still in its submission, with plausibility and '
                       'candidate flags and their group keys. Identifiers are used only within ITNS2026.',
        'metrics': [
            ('household_rows', 'COUNT(*)', ('Household rows.', 'صفوف المنازل.')),
            ('nets', 'SUM(nets)', ('Nets given.', 'الناموسيات الموزعة.')),
            ('people', 'SUM(population)', ('People in the household rows.', 'الأفراد في صفوف المنازل.')),
            ('people_per_net', ratio('SUM(population)', 'SUM(nets)'), ('People ÷ nets.', 'الأفراد ÷ الناموسيات.')),
            ('under5_share', ratio('SUM(coalesce(children_male, 0) + coalesce(children_female, 0))', 'SUM(population)'),
             ('Children under five ÷ people (children as recorded).', 'الأطفال دون الخامسة ÷ الأفراد (كما سُجلوا).')),
            ('pregnant_share', ratio('SUM(pregnant_women)', 'SUM(population)'),
             ('Pregnant women ÷ people.', 'الحوامل ÷ الأفراد.')),
            ('female_share', ratio('SUM(female_population)', 'SUM(population)'), ('Females ÷ people.',
                                                                                  'الإناث ÷ الأفراد.')),
            ('new_household_share', ratio(count_if("list_status = 'new'"), 'COUNT(*)'),
             ('New households ÷ household rows.', 'المنازل الجديدة ÷ صفوف المنازل.')),
            ('households_to_check', count_if('to_check'), FromColumn('to_check', *COUNT_OF)),
            ('nets_above_rule', 'SUM(nets_above_rule)', FromColumn('nets_above_rule', 'Sum of:', 'مجموع:')),
            ('nets_below_rule', 'SUM(nets_below_rule)', FromColumn('nets_below_rule', 'Sum of:', 'مجموع:')),
        ],  # one count per flag column is added from the table's columns (rows_<flag>)
    },
    'list': {
        'table_name': 'itn_list_entry',
        'main_dttm_col': None,
        'description': 'ITN 2026 listed households: one row per household on a campaign village\'s pre-campaign list, '
                       'served or not, with a similar new name if one was recorded, and "without record" when the '
                       'village is done and neither exists (itn024).',
        'metrics': [
            ('listed', 'COUNT(*)', ('Households on the pre-campaign lists.', 'المنازل في القوائم المسبقة.')),
            ('listed_served', count_if('served'), FromColumn('served', *COUNT_OF)),
            ('listed_without_record', count_if('without_record'), FromColumn('without_record', *COUNT_OF)),
            ('listed_similar_new', count_if('similar_new_row_id IS NOT NULL'),
             FromColumn('similar_new_row_id', *COUNT_OF)),
            ('served_share', ratio(count_if('served'), 'COUNT(*)'),
             ('Listed households served ÷ listed households.', 'منازل القائمة المستلمة ÷ منازل القائمة.')),
            ('without_record_share_done', ratio(count_if('without_record'), count_if('village_done')),
             ('In villages reported done: listed households without record ÷ listed households.',
              'في القرى المُبلغ بإنجازها: منازل القائمة بلا سجل ÷ منازل القائمة.')),
        ],
    },
    'piles': {
        'table_name': 'itn_stock_pile',
        'main_dttm_col': None,
        'description': 'ITN 2026 warehouse piles: one row per supervisor\'s pile in a warehouse, with the planned nets '
                       'its teams still have to give against the stock it holds (itn025).',
        'metrics': [
            ('piles', 'COUNT(*)', ('Warehouse piles.', 'أرصدة المخازن.')),
            ('piles_short', count_if('stock_after_need < 0'), FromColumn('stock_after_need', *COUNT_OF)),
            ('nets_to_give', 'SUM(nets_to_give)', FromColumn('nets_to_give', 'Sum of:', 'مجموع:')),
            ('stock_held', 'SUM(stock_held)', FromColumn('stock_held', 'Sum of:', 'مجموع:')),
        ],
    },
    'teams': {
        'table_name': 'itn_team_progress',
        'main_dttm_col': None,
        'description': 'ITN 2026 team progress and forecast, one row per field team with a plan share: pace so far, days '
                       'left in the phase, days the remaining plan needs at that pace (or at the district\'s past pace '
                       'before the team has one), and spare or short days.',
        'metrics': [
            ('teams', 'COUNT(*)', ('Field teams with a plan share.', 'الفرق الميدانية التي لها حصة في الخطة.')),
            ('teams_short', count_if('short_people'), FromColumn('short_people', *COUNT_OF)),
            ('teams_behind', count_if('behind'), FromColumn('behind', *COUNT_OF)),
            ('teams_short_nets', count_if('short_nets'), FromColumn('short_nets', *COUNT_OF)),
            ('spare_days', 'SUM(GREATEST(spare_days, 0))',
             ('Days teams can spare, the sum of positive spare days: room to cover others.',
              'الأيام الفائضة لدى الفرق، مجموع الأيام الموجبة: متسع لتغطية غيرها.')),
            ('short_days', 'SUM(LEAST(spare_days, 0))', ('Days teams are short, the sum of negative spare days.',
                                                         'الأيام الناقصة لدى الفرق، مجموع الأيام السالبة.')),
            ('remaining_people', 'SUM(remaining_people)',
             ('Planned people not yet reached, over unfinished shares.',
              'الأفراد المخططون الذين لم يُوصل إليهم بعد في الحصص غير المنتهية.')),
            ('team_pace_people', ratio('SUM(people_reached)', 'SUM(workdays)'),
             ('People reached ÷ team workdays so far.', 'الأفراد ÷ أيام عمل الفرق حتى الآن.')),
        ],
    },
    'pairs': {
        'table_name': 'itn_household_pair',
        'main_dttm_col': None,
        'description': 'ITN 2026 candidate duplicate pairs: two counted household rows in one locality sharing a card, a '
                       'list entry or a name within two letters, with their agreement and a score calibrated on the '
                       'reviewed past campaigns. Candidates for follow-up, not proof (contract, Household checks).',
        'metrics': [
            ('pairs', 'COUNT(DISTINCT pair_key)', ('Candidate pairs of household rows in one village, each counted once.',
                                                   'أزواج صفوف المنازل المرشحة في القرية الواحدة، يُعد كل زوج مرة واحدة.')),
            ('likely_pairs', 'COUNT(DISTINCT CASE WHEN likely_duplicate THEN pair_key END)',
             FromColumn('likely_duplicate', *COUNT_OF)),
            ('possible_pairs', 'COUNT(DISTINCT CASE WHEN possible_duplicate THEN pair_key END)',
             FromColumn('possible_duplicate', *COUNT_OF)),
        ],
    },
    'refresh': {
        'table_name': 'itn_refresh_log',
        'main_dttm_col': 'finished_at',
        'description': 'One row per ITN refresh run: outcome, newest submission time (UTC), source sync time, checks.',
        'metrics': [('runs', 'COUNT(*)', ('Refresh runs.', 'دورات التحديث.'))],
    },
}

# Shared native filters: identical column names on the operational datasets (contract, Shared filter names). Their
# names and descriptions come from the progress dataset's column texts.
FILTERS = ['phase', 'governorate', 'district', 'warehouse', 'supervisor_team', 'team_code', 'planned_day',
           'officer_code']

INTRO = """**ITN 2026 operations room — draft for review / مسودة للمراجعة.**
Progress per route share, quantities against plan, team pace and household checks, from `itn_work` (refreshed every
10 minutes). Training uploads and declared tests are left out. Rules: the ITN analytics contract.
التقدم لكل حصة من خط السير، والكميات مقارنة بالخطة، ووتيرة الفرق، وفحوصات المنازل."""
if REVIEW:
    INTRO = """**REVIEW COPY: past campaigns replayed on the 2026 route, not 2026 uploads / نسخة للمراجعة: بيانات حملات سابقة على خط سير 2026.**
Household records of Mar 2024, Dec 2023 and 2021-22 (rows the past review removed included), each village reported by
its 2026 team from its 2026 planned day; phase 1 on its fourth day. Villages without a past record show no report.
Built by `itn.py review-data` into `itn_review`, frozen at that time.
سجلات المنازل من حملات مارس 2024 وديسمبر 2023 و2021-2022، كل قرية يرفعها فريق 2026 من يومها المخطط."""


def humanize(name):
    return name.replace('_', ' ').capitalize()


def bilingual(en, ar):
    return f'{en}\n{ar}'  # the English line, then the Arabic line, as the column descriptions are shown


def column_texts(database):
    """{relation: {column: texts}} from itn_column_text: the one home of column labels and descriptions."""
    from sqlalchemy import text
    with database.get_sqla_engine() as engine:
        with engine.connect() as conn:
            rows = conn.execute(text(
                'SELECT relation, column_name, label_en, label_ar, description_en, description_ar, description '
                f'FROM "{SCHEMA}".itn_column_text')).mappings().all()
    out = {}
    for r in rows:
        out.setdefault(r['relation'], {})[r['column_name']] = dict(r)
    return out


def metric_description(about, texts):
    if isinstance(about, FromColumn):
        t = texts[about.column]
        return bilingual(f'{about.en} {t["description_en"]}', f'{about.ar} {t["description_ar"]}')
    return bilingual(*about)


def sql_filter(expression):
    return {'clause': 'WHERE', 'comparator': None, 'datasourceWarning': False, 'expressionType': 'SQL',
            'isExtra': False, 'isNew': False, 'operator': None, 'sqlExpression': expression, 'subject': None}


def base(dataset, viz_type, filters=()):
    return {'datasource': f'{dataset.id}__table', 'viz_type': viz_type,
            'adhoc_filters': [sql_filter(f) for f in filters]}


def big_number(dataset, metric, filters=(), number_format='SMART_NUMBER'):
    p = base(dataset, 'big_number_total', filters)
    p.update({'metric': metric, 'header_font_size': 0.34, 'subheader_font_size': 0.12, 'y_axis_format': number_format})
    return p


def bar(dataset, x_axis, metrics, groupby=(), filters=()):
    p = base(dataset, 'echarts_timeseries_bar', filters)
    p.update({'x_axis': x_axis, 'metrics': list(metrics), 'groupby': list(groupby), 'emit_filter': True,
              'row_limit': 10000, 'show_legend': True, 'stack': 'Stack' if groupby else None,
              'orientation': 'vertical', 'y_axis_format': 'SMART_NUMBER'})
    return p


def table_aggregate(dataset, groupby, metrics, filters=(), row_limit=500):
    p = base(dataset, 'table', filters)
    p.update({'query_mode': 'aggregate', 'groupby': list(groupby), 'metrics': list(metrics), 'all_columns': [],
              'order_desc': True, 'row_limit': row_limit, 'include_search': True, 'server_pagination': False,
              'show_cell_bars': True, 'allow_rearrange_columns': True, 'timeseries_limit_metric': metrics[0]})
    return p


def table_raw(dataset, columns, order_by, filters=(), row_limit=1000, ascending=False):
    p = base(dataset, 'table', filters)
    p.update({'query_mode': 'raw', 'all_columns': list(columns), 'groupby': [], 'metrics': [],
              'order_by_cols': [json.dumps([c, ascending]) for c in order_by], 'row_limit': row_limit,
              'include_search': True, 'server_pagination': False, 'allow_rearrange_columns': True})
    return p


def upsert_dataset(db, key, spec, admin_id, texts):
    from superset.connectors.sqla.models import SqlaTable, SqlMetric
    ds = (db.session.query(SqlaTable)
          .filter(SqlaTable.database_id == DATABASE_ID, SqlaTable.schema == SCHEMA,
                  SqlaTable.table_name == spec['table_name'])
          .order_by(SqlaTable.id).first())
    if ds is None:
        ds = SqlaTable(database_id=DATABASE_ID, schema=SCHEMA, table_name=spec['table_name'],
                       created_by_fk=admin_id, changed_by_fk=admin_id)
        db.session.add(ds)
        db.session.flush()
    ds.description = spec['description']
    ds.main_dttm_col = spec['main_dttm_col']
    ds.cache_timeout = CACHE_SECONDS
    ds.is_sqllab_view = False
    ds.changed_by_fk = admin_id
    ds.changed_on = datetime.utcnow()
    before = {m.metric_name for m in ds.metrics}
    ds.fetch_metadata()  # also adds Superset's default metric, 'count', which is removed below unless it was there
    metrics = [(name, expression, about, humanize(name)) for name, expression, about in spec['metrics']]
    for col in ds.columns:
        if col.expression:  # a calculated column someone added in Superset
            continue
        col.is_dttm = col.column_name in ('received_at', 'finished_at', 'entered_at', 'started_at', 'last_report_at')
        t = texts.get(col.column_name)  # a column without texts keeps no description; the validator reports it
        col.verbose_name = t['label_en'] if t else humanize(col.column_name)
        col.description = t['description'] if t else None
        if key == 'households' and col.column_name.startswith('flag_'):
            metrics.append((col.column_name.replace('flag_', 'rows_', 1), count_if(col.column_name),
                            FromColumn(col.column_name, *COUNT_OF),
                            f'Rows: {t["label_en"]}' if t else humanize(col.column_name)))
    wanted = {m[0] for m in metrics}
    existing = {m.metric_name: m for m in ds.metrics}
    for name in set(existing) - wanted - before:
        db.session.delete(existing[name])
    added = sorted(before - wanted)
    if added:
        print(f'kept in {spec["table_name"]}, not defined here: {", ".join(added)}')
    for name, expression, about, verbose_name in metrics:
        m = existing.get(name)
        if m is None:
            m = SqlMetric(metric_name=name, table_id=ds.id, expression=expression)
            db.session.add(m)
        m.expression = expression
        m.description = metric_description(about, texts)
        m.metric_type = 'EXPRESSION'
        m.d3format = '.1%' if any(w in name for w in ('share', 'vs_', 'ratio')) else ''
        m.verbose_name = verbose_name
    db.session.flush()
    return ds


def upsert_chart(db, title, ds, params, admin_id, description):
    from superset.models.slice import Slice
    title += CHART_SUFFIX
    chart = db.session.query(Slice).filter(Slice.slice_name == title).order_by(Slice.id).first()
    if chart is None:
        chart = Slice(slice_name=title, viz_type=params['viz_type'], datasource_id=ds.id, datasource_type='table',
                      datasource_name=ds.table_name, created_by_fk=admin_id, changed_by_fk=admin_id)
        db.session.add(chart)
        db.session.flush()
    chart.viz_type = params['viz_type']
    chart.datasource_id = ds.id
    chart.datasource_type = 'table'
    chart.datasource_name = ds.table_name
    chart.params = json.dumps(params, sort_keys=True)
    chart.query_context = None
    chart.description = description
    chart.cache_timeout = CACHE_SECONDS
    chart.changed_by_fk = admin_id
    chart.changed_on = datetime.utcnow()
    return chart


def component_chart(chart, row_id, col_id, width, height):
    return {'children': [], 'id': f'CHART-{chart.id}', 'type': 'CHART',
            'meta': {'chartId': chart.id, 'height': height, 'sliceName': chart.slice_name, 'uuid': str(chart.uuid),
                     'width': width},
            'parents': ['ROOT_ID', 'GRID_ID', row_id, col_id]}


def layout(rows, charts):
    grid_children, out = [], {
        'DASHBOARD_VERSION_KEY': 'v2',
        'HEADER_ID': {'children': [], 'id': 'HEADER_ID', 'meta': {'text': DASHBOARD_TITLE}, 'type': 'HEADER'},
        'ROOT_ID': {'children': ['GRID_ID'], 'id': 'ROOT_ID', 'type': 'ROOT'},
        'MARKDOWN-intro': {'children': [], 'id': 'MARKDOWN-intro', 'type': 'MARKDOWN',
                           'meta': {'code': INTRO, 'height': 16, 'width': 12},
                           'parents': ['ROOT_ID', 'GRID_ID', 'ROW-intro']},
        'ROW-intro': {'children': ['MARKDOWN-intro'], 'id': 'ROW-intro', 'type': 'ROW',
                      'meta': {'background': 'BACKGROUND_TRANSPARENT'}, 'parents': ['ROOT_ID', 'GRID_ID']},
    }
    grid_children.append('ROW-intro')
    for r, row in enumerate(rows):
        if isinstance(row, str):  # a section header
            hid = f'HEADER-{r}'
            out[hid] = {'children': [], 'id': hid, 'type': 'HEADER', 'parents': ['ROOT_ID', 'GRID_ID'],
                        'meta': {'background': 'BACKGROUND_TRANSPARENT', 'headerSize': 'MEDIUM_HEADER', 'text': row}}
            grid_children.append(hid)
            continue
        row_id, col_ids = f'ROW-{r}', []
        for c, (key, width, height) in enumerate(row):
            col_id = f'{row_id}-COLUMN-{c}'
            chart = charts[key]
            out[f'CHART-{chart.id}'] = component_chart(chart, row_id, col_id, width, height)
            out[col_id] = {'children': [f'CHART-{chart.id}'], 'id': col_id, 'type': 'COLUMN',
                           'meta': {'background': 'BACKGROUND_TRANSPARENT', 'width': width},
                           'parents': ['ROOT_ID', 'GRID_ID', row_id]}
            col_ids.append(col_id)
        out[row_id] = {'children': col_ids, 'id': row_id, 'type': 'ROW',
                       'meta': {'background': 'BACKGROUND_TRANSPARENT'}, 'parents': ['ROOT_ID', 'GRID_ID']}
        grid_children.append(row_id)
    out['GRID_ID'] = {'children': grid_children, 'id': 'GRID_ID', 'parents': ['ROOT_ID'], 'type': 'GRID'}
    return out


def metadata(charts, datasets, texts):
    ids = [c.id for c in charts.values()]
    filters = []
    for column in FILTERS:
        t = texts['itn_locality_progress'][column]
        keys = ['progress', 'visits', 'households'] + (['teams'] if column != 'planned_day' else []) + \
            (['pairs'] if column in ('phase', 'district', 'warehouse', 'supervisor_team', 'officer_code') else [])
        targets = [{'datasetId': datasets[k].id, 'column': {'name': column}} for k in keys]
        filters.append({
            'id': f'NATIVE_FILTER-{column}', 'type': 'NATIVE_FILTER', 'name': f'{t["label_en"]} / {t["label_ar"]}',
            'filterType': 'filter_select', 'description': t['description'], 'targets': targets,
            'scope': {'rootPath': ['ROOT_ID'], 'excluded': []},
            'controlValues': {'enableEmptyFilter': False, 'defaultToFirstItem': False, 'creatable': False,
                              'multiSelect': True, 'searchAllOptions': True, 'inverseSelection': False},
            'defaultDataMask': {'extraFormData': {}, 'filterState': {}, 'ownState': {}},
            'cascadeParentIds': [], 'sortMetric': None, 'chartsInScope': ids, 'tabsInScope': []})
    return {'filter_scopes': {}, 'expanded_slices': {}, 'refresh_frequency': 600, 'timed_refresh_immune_slices': [],
            'color_scheme': 'supersetColors', 'label_colors': {}, 'shared_label_colors': {}, 'color_scheme_domain': [],
            'cross_filters_enabled': True, 'native_filter_configuration': filters,
            'global_chart_configuration': {'scope': {'rootPath': ['ROOT_ID'], 'excluded': []}, 'chartsInScope': ids},
            'chart_configuration': {str(i): {'id': i, 'crossFilters': {'scope': 'global',
                                                                       'chartsInScope': [j for j in ids if j != i]}}
                                    for i in ids}}


app = create_app()
with app.app_context():
    from superset import db, security_manager
    from superset.models.dashboard import Dashboard

    from superset.models.core import Database

    admin = security_manager.find_user(username='admin')
    admin_id = admin.id if admin else None
    texts = column_texts(db.session.query(Database).filter_by(id=DATABASE_ID).one())
    ds = {key: upsert_dataset(db, key, spec, admin_id, texts.get(spec['table_name'], {}))
          for key, spec in DATASETS.items()}
    if not LAYOUT:
        db.session.commit()
        for key, d in ds.items():
            print(f'dataset_{key}_id={d.id}|table={d.table_name}|metrics={len(d.metrics)}')
        print('ITN data sources updated; no dashboard or chart touched.')
        raise SystemExit(0)
    dash = db.session.query(Dashboard).filter(Dashboard.slug == DASHBOARD_SLUG).first()
    if dash is not None and not OVERWRITE:
        db.session.rollback()
        raise SystemExit(f'dashboard {dash.id} exists (last changed {dash.changed_on:%Y-%m-%d}); nothing written. '
                         'Edit it in Superset, or add --overwrite to replace its charts and layout.')
    p, v, h, r, t = ds['progress'], ds['visits'], ds['households'], ds['refresh'], ds['teams']
    candidate_flags = ['rows_entry_repeated', 'rows_card_tier2', 'rows_name_and_counts', 'rows_name_tier3',
                       'rows_new_name_listed',
                       'rows_family_split', 'rows_family_split_son_new', 'rows_nonsense_name', 'rows_identical',
                       'rows_nets_rule', 'rows_large']
    specs = {
        'as_of': ('ITN — As of / آخر تحديث', r,
                  table_raw(r, ['finished_at', 'outcome', 'newest_source_at', 'source_synced_at', 'message'], ['run_id'],
                            row_limit=5),
                  'Latest refresh runs: newest submission time (UTC) and when the refresh finished.'),
        'go_live': ('ITN — Uploads open / بدء استقبال البيانات', p,
                    table_aggregate(p, ['phase', 'go_live_at', 'uploads_open'], ['shares'], row_limit=50),
                    'Go-live per phase as DataRun applies it (UTC): until uploads open, no share counts as late.'),
        'kpi_done': ('ITN — Share done / نسبة المنجز', p, big_number(p, 'share_done', number_format='.1%'),
                     'Done shares ÷ shares.'),
        'kpi_overrunning': ('ITN — Overrunning / متأخرة عن نهايتها', p, big_number(p, 'overrunning'),
                            'Shares past their expected end and not finished.'),
        'kpi_late_start': ('ITN — Late start / لم تبدأ في موعدها', p, big_number(p, 'late_start'),
                           'Shares past their start day with no report.'),
        'kpi_nets': ('ITN — Nets against plan / الناموسيات مقابل الخطة', p,
                     big_number(p, 'nets_vs_plan', number_format='.1%'), 'Nets given ÷ planned nets.'),
        'coverage': ('ITN — Coverage by district / التغطية حسب المديرية', p,
                     bar(p, 'district', ['shares'], groupby=['coverage_state']),
                     'Shares by current state, per district.'),
        'behind_plan': ('ITN — Behind plan / المتأخرة عن الخطة', p,
                        table_raw(p, ['phase', 'district', 'locality_name', 'locality_code', 'team_code',
                                      'supervisor_team', 'officer_code', 'planned_day', 'expected_end_day',
                                      'start_date', 'expected_end_date', 'coverage_state', 'last_workday',
                                      'last_report_at', 'remaining_nets', 'late_start',
                                      'overrunning', 'left_behind'],
                                  ['remaining_nets'], filters=['late_start OR overrunning OR left_behind']),
                        'The officer\'s working list: shares late to start, overrunning, or left behind.'),
        'quantities': ('ITN — Quantities against plan / الكميات مقابل الخطة', p,
                       table_aggregate(p, ['phase', 'district'],
                                       ['planned_nets', 'nets_given', 'nets_vs_plan', 'people_vs_plan',
                                        'households_vs_list', 'remaining_nets', 'villages_outside_band']),
                       'Plan against given per district. Hover a header for what it counts and the band in force.'),
        'expected_by_day': ('ITN — Nets expected by day / الناموسيات المتوقعة يومياً', p,
                            table_aggregate(p, ['phase'], [f'expected_nets_day_{d}' for d in range(1, 7)]),
                            'Planned nets spread over each share\'s days, cumulative by day.'),
        'given_by_day': ('ITN — Nets given by workday / الناموسيات الموزعة حسب اليوم', h,
                         bar(h, 'workday', ['nets'], groupby=['phase'], filters=[COUNTED]),
                         'Nets in household rows by reported workday.'),
        'kpi_teams_short': ('ITN — Teams short of days / فرق لن تكمل في الأيام المتبقية', t, big_number(t, 'teams_short'),
                            'Teams whose remaining planned people need more days than are left, at their pace so far.'),
        'forecast_supervisor': ('ITN — Forecast by supervisor / التوقع حسب المشرف', t,
                                table_aggregate(t, ['phase', 'supervisor_team', 'warehouse'],
                                                ['teams', 'teams_short', 'spare_days', 'short_days',
                                                 'remaining_people', 'team_pace_people'], row_limit=1000),
                                'Spare and short days per supervisor: where teams that finish early can cover others.'),
        'forecast_teams': ('ITN — Forecast by team / التوقع حسب الفريق', t,
                           table_raw(t, ['phase', 'district', 'supervisor_team', 'team_code', 'officer_code',
                                         'days_left', 'workdays', 'pace_people', 'past_pace_people', 'pace_source',
                                         'pace_against_past', 'remaining_people', 'days_needed_people',
                                         'days_needed_nets', 'days_needed_households', 'spare_days', 'short_people',
                                         'short_nets', 'short_households'],
                                     ['spare_days'], row_limit=2000, ascending=True),
                           'Each team: pace so far against past pace, days its remaining plan needs, spare or short days.'),
        'team_pace': ('ITN — Team pace / وتيرة الفرق', h,
                      table_aggregate(h, ['supervisor_team', 'team_code', 'workday'], ['household_rows', 'nets', 'people'],
                                      filters=[COUNTED], row_limit=2000),
                      'Households, nets and people per team per workday.'),
        'checks': ('ITN — Household checks / فحوصات المنازل', h,
                   table_aggregate(h, ['district', 'team_code'], candidate_flags, filters=[COUNTED], row_limit=2000),
                   'Candidate and plausibility counts per team; open the detail table to see the rows.'),
        'kpi_likely_pairs': ('ITN — Likely duplicate pairs / أزواج محتملة التكرار', ds['pairs'],
                             big_number(ds['pairs'], 'likely_pairs'),
                             'Pairs of household rows scored as likely one household recorded twice.'),
        'pairs_detail': ('ITN — Duplicate pairs to check / أزواج للمراجعة', ds['pairs'],
                         table_raw(ds['pairs'], ['district', 'locality_name', 'team_code_a', 'team_code_b',
                                                 'household_name_a', 'household_name_b', 'card_a', 'card_b',
                                                 'people_a', 'people_b', 'nets_a', 'nets_b', 'agreement', 'score',
                                                 'likely_duplicate', 'side', 'pair_key'],
                                   ['score'], filters=['likely_duplicate OR possible_duplicate'], row_limit=5000),
                         'Each pair side by side, highest score first: what agrees, and the combined score.'),
        'checks_detail': ('ITN — Household candidates detail / تفاصيل الحالات', h,
                          table_raw(h, ['district', 'locality_name', 'team_code', 'workday', 'household_name',
                                        'card_number', 'list_status', 'population', 'nets', 'flag_entry_repeated',
                                        'flag_card_tier2', 'flag_name_tier3', 'flag_new_name_listed',
                                        'flag_name_and_counts', 'flag_family_split', 'flag_family_split_son_new', 'flag_nonsense_name',
                                        'card_group', 'name_group',
                                        'family_group', 'entry_uid', 'submission_uid'],
                                    ['card_group'],
                                    filters=[COUNTED, 'flag_entry_repeated OR flag_card_tier2 OR flag_name_tier3 OR '
                                             'flag_new_name_listed OR flag_family_split OR flag_nonsense_name'],
                                    row_limit=5000),
                          'Household rows raising a candidate flag, with their group keys, for follow-up.'),
    }
    charts = {key: upsert_chart(db, title, dset, params, admin_id, desc)
              for key, (title, dset, params, desc) in specs.items()}
    rows = [
        [('as_of', 8, 18), ('go_live', 4, 18)],
        [('kpi_done', 3, 20), ('kpi_overrunning', 3, 20), ('kpi_late_start', 3, 20), ('kpi_nets', 3, 20)],
        'Coverage and plan / التغطية والخطة',
        [('coverage', 7, 50), ('quantities', 5, 50)],
        [('behind_plan', 12, 60)],
        'Pace / الوتيرة',
        [('expected_by_day', 6, 30), ('given_by_day', 6, 30)],
        [('kpi_teams_short', 3, 50), ('forecast_supervisor', 9, 50)],
        [('forecast_teams', 12, 60)],
        [('team_pace', 12, 50)],
        'Household checks / فحوصات المنازل',
        [('checks', 12, 50)],
        [('kpi_likely_pairs', 3, 50), ('pairs_detail', 9, 50)],
        [('checks_detail', 12, 60)],
    ]
    if dash is None:
        dash = Dashboard(dashboard_title=DASHBOARD_TITLE, slug=DASHBOARD_SLUG, published=False,
                         created_by_fk=admin_id, changed_by_fk=admin_id)
        db.session.add(dash)
        db.session.flush()
    dash.dashboard_title = DASHBOARD_TITLE
    dash.description = ('Review copy of the ITN 2026 operations room dashboard on generated data (itn_review).'
                        if REVIEW else
                        'First draft of the ITN 2026 operations room dashboard (roadmap B7).')
    dash.position_json = json.dumps(layout(rows, charts))
    dash.json_metadata = json.dumps(metadata(charts, ds, texts))
    dash.slices = list(charts.values())
    dash.changed_by_fk = admin_id
    dash.changed_on = datetime.utcnow()
    db.session.commit()

    print('ITN_OPERATIONS_DASHBOARD_DRAFT')
    print(f'dashboard_id={dash.id}|slug={dash.slug}|published={dash.published}')
    for key, d in ds.items():
        print(f'dataset_{key}_id={d.id}|table={d.table_name}|metrics={len(d.metrics)}')
    for key, c in charts.items():
        print(f'chart_{key}_id={c.id}')
