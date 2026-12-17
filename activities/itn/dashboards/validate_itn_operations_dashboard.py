"""Validate the ITN 2026 data sources in Superset, and the first dashboard draft when asked. Read-only.

    ssh nmcp@k8s-api.lab "kubectl -n superset exec -i deploy/superset -- python -" \\
        < activities/itn/dashboards/validate_itn_operations_dashboard.py

Checks: the six datasets exist on itn_work with a 10-minute cache; every saved metric runs, those added in Superset
included; every column carries the label and description now in itn_column_text (a difference means the apply script
must be rerun). It lists the dashboards that use the datasets, whoever made them, without judging them.

Options go after `python -`: `--review` checks the review copy on itn_review instead; `--layout` also checks that the
first draft is as the apply script built it, which stops being true once someone edits it in Superset.
"""
import json
import sys

from sqlalchemy import text
from superset.app import create_app

REVIEW = '--review' in sys.argv[1:]
LAYOUT = '--layout' in sys.argv[1:]
SCHEMA = 'itn_review' if REVIEW else 'itn_work'
SLUG = 'itn-2026-operations' + ('-review' if REVIEW else '')
TABLES = {'itn_locality_progress', 'itn_visit_fact', 'itn_household_fact', 'itn_team_progress', 'itn_household_pair',
          'itn_refresh_log', 'itn_list_entry', 'itn_stock_pile'}
FILTER_COLUMNS = ['phase', 'governorate', 'district', 'warehouse', 'supervisor_team', 'team_code', 'planned_day',
                  'officer_code']

app = create_app()
with app.app_context():
    from superset import db
    from superset.connectors.sqla.models import SqlaTable
    from superset.models.dashboard import Dashboard

    problems = []

    datasets = {d.table_name: d for d in db.session.query(SqlaTable)
                .filter(SqlaTable.schema == SCHEMA, SqlaTable.table_name.in_(TABLES))}
    for table in TABLES - set(datasets):
        problems.append(f'missing dataset {SCHEMA}.{table}')
    metric_count = 0
    for name, d in datasets.items():
        if d.cache_timeout != 600:
            problems.append(f'{name}: cache timeout {d.cache_timeout}, expected 600')
        with d.database.get_sqla_engine() as engine:
            with engine.connect() as conn:
                rows = conn.execute(text(f'SELECT count(*) FROM "{SCHEMA}"."{name}"')).scalar()
                texts = {r['column_name']: r for r in conn.execute(text(
                    f'SELECT column_name, label_en, description FROM "{SCHEMA}".itn_column_text WHERE relation = :r'),
                    {'r': name}).mappings()}
                stale = [c.column_name for c in d.columns if c.column_name not in texts
                         or (c.verbose_name, c.description) != (texts[c.column_name]['label_en'],
                                                                texts[c.column_name]['description'])]
                if stale:
                    problems.append(f'{name}: {len(stale)} columns without their current label and description '
                                    f'(rerun the apply script): {", ".join(stale[:8])}')
                undescribed = [m.metric_name for m in d.metrics if not (m.description or '').strip()]
                if undescribed:
                    print(f'note: {name} has metrics without a description: {", ".join(undescribed)}')
                for m in d.metrics:
                    metric_count += 1
                    try:
                        conn.execute(text(f'SELECT {m.expression} FROM "{SCHEMA}"."{name}"')).fetchall()
                    except Exception as error:  # report every failing metric, not only the first
                        problems.append(f'{name}.{m.metric_name} fails: {str(error).splitlines()[0]}')
        print(f'dataset {name}: id {d.id}, {rows} rows, {len(d.metrics)} metrics')

    ids = {d.id for d in datasets.values()}
    print(f'metrics run: {metric_count}')
    for d in db.session.query(Dashboard).order_by(Dashboard.id):
        ours = sum(chart.datasource_id in ids for chart in d.slices)
        if ours:
            print(f'used by dashboard {d.id} ({"published" if d.published else "draft"}): {ours} charts')

    if LAYOUT:
        dash = db.session.query(Dashboard).filter(Dashboard.slug == SLUG).first()
        if dash is None:
            raise SystemExit('missing ITN operations dashboard draft')
        for chart in dash.slices:
            if chart.datasource_id not in ids:
                problems.append(f'chart {chart.slice_name} points outside the ITN datasets')
            try:
                json.loads(chart.params)
            except ValueError:
                problems.append(f'chart {chart.slice_name} has unreadable params')
        print(f'charts attached: {len(dash.slices)}')

        meta = json.loads(dash.json_metadata or '{}')
        filters = meta.get('native_filter_configuration', [])
        names = [f['targets'][0]['column']['name'] for f in filters if f.get('targets')]
        if names != FILTER_COLUMNS:
            problems.append(f'native filters {names} != {FILTER_COLUMNS}')
        for f in filters:
            if len(f.get('targets', [])) < 3:
                problems.append(f"filter {f['name']} does not target the operational datasets")
            if not (f.get('description') or '').strip():
                problems.append(f"filter {f['name']} has no description")

    for p in problems:
        print(f'PROBLEM {p}')
    print('ITN data sources valid.' if not problems else f'{len(problems)} problem(s).')
    raise SystemExit(1 if problems else 0)
