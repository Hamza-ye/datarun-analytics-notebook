"""Create two unattached bilingual large-source screening companions once.

The script creates only LM04 and LM05 over virtual dataset 205. It does not
attach charts or change a dashboard, native filter, layout, publication state,
dataset, map, or existing chart. The default execution is a transactional dry
run. Apply once with:

LSM_GEOSPATIAL_SCREENING_COMPANIONS_APPLY=1
"""

import hashlib
import json
import os
from copy import deepcopy
from datetime import datetime

from flask import g
from sqlalchemy import text
from superset.app import create_app


APPLY = (
    os.environ.get("LSM_GEOSPATIAL_SCREENING_COMPANIONS_APPLY") == "1"
)

DATASET_ID = 205
DATASET_NAME = "lsm_field_observation_location_map"

CATEGORY_EN = "large_source_screening_category"
CATEGORY_AR = "large_source_screening_category_ar"
RULE_EN = "large_source_screening_rule_en"
RULE_AR = "large_source_screening_rule_ar"
INSPECTION_METRIC = "mapped_size_applicable_inspections"
LOCATION_METRIC = "mapped_target_locations_observed"
FILTER_SAMPLE_CATEGORY = "No large dimension"
MAP_CHART_IDS = (728, 729)

CHARTS = {
    "LM04": {
        "title": "Potential Large-Source Screening Guide And Counts",
        "viz_type": "table",
        "description": (
            "Bilingual explanation of the mutually exclusive potential "
            "large-source screening categories with mapped inspection and "
            "distinct target-location counts. Categories support operational "
            "review and do not confirm an equipment requirement."
        ),
    },
    "LM05": {
        "title": "Potential Large-Source Inspection Share",
        "viz_type": "pie",
        "description": (
            "Share of mapped size-applicable inspections in each mutually "
            "exclusive potential large-source screening category. Location "
            "counts remain in LM04 because a location may contain inspections "
            "from more than one category."
        ),
    },
}


def digest(value):
    if isinstance(value, str):
        encoded = value.encode()
    else:
        encoded = json.dumps(
            value, default=str, sort_keys=True
        ).encode()
    return hashlib.sha256(encoded).hexdigest()


def dashboard_state(dashboards):
    return {
        dashboard.id: digest(
            {
                "title": dashboard.dashboard_title,
                "slug": dashboard.slug,
                "published": dashboard.published,
                "description": dashboard.description,
                "css": dashboard.css,
                "position_json": dashboard.position_json,
                "json_metadata": dashboard.json_metadata,
                "owners": sorted(
                    owner.username for owner in dashboard.owners
                ),
                "chart_ids": sorted(
                    chart.id for chart in dashboard.slices
                ),
            }
        )
        for dashboard in dashboards
    }


def category_filter():
    return {
        "clause": "WHERE",
        "comparator": None,
        "datasourceWarning": False,
        "expressionType": "SIMPLE",
        "filterOptionName": "filter_large_source_screening_not_null",
        "fromFormData": True,
        "isExtra": False,
        "isNew": False,
        "operator": "IS NOT NULL",
        "sqlExpression": None,
        "subject": CATEGORY_EN,
    }


def common_params(dataset_id, viz_type):
    return {
        "adhoc_filters": [category_filter()],
        "datasource": f"{dataset_id}__table",
        "emit_filter": True,
        "extra_form_data": {},
        "row_limit": 10,
        "time_range": "No filter",
        "viz_type": viz_type,
    }


def table_params(dataset_id):
    params = common_params(dataset_id, "table")
    params.update(
        {
            "allow_rearrange_columns": True,
            "groupby": [
                CATEGORY_EN,
                CATEGORY_AR,
                RULE_EN,
                RULE_AR,
            ],
            "include_search": False,
            "metrics": [
                INSPECTION_METRIC,
                LOCATION_METRIC,
            ],
            "order_desc": True,
            "query_mode": "aggregate",
            "server_pagination": False,
            "show_cell_bars": False,
            "show_totals": False,
        }
    )
    return params


def pie_params(dataset_id):
    params = common_params(dataset_id, "pie")
    params.update(
        {
            "color_scheme": "supersetColors",
            "donut": True,
            "groupby": [CATEGORY_EN],
            "innerRadius": 55,
            "label_line": True,
            "label_type": "key_value_percent",
            "labels_outside": True,
            "legendOrientation": "top",
            "metric": INSPECTION_METRIC,
            "number_format": "SMART_NUMBER",
            "outerRadius": 80,
            "roseType": None,
            "show_labels": True,
            "show_labels_threshold": 0,
            "show_legend": False,
            "show_total": True,
            "sort_by_metric": True,
            "threshold_for_other": 0,
        }
    )
    return params


def query_filters(params):
    filters = []
    sql_filters = []
    for item in params.get("adhoc_filters", []):
        if item.get("expressionType") == "SQL":
            expression = item.get("sqlExpression")
            if expression:
                sql_filters.append(expression)
            continue
        query_filter = {
            "col": item["subject"],
            "op": item["operator"],
        }
        if item.get("comparator") is not None:
            query_filter["val"] = item["comparator"]
        filters.append(query_filter)
    return filters, " AND ".join(sql_filters)


def base_query(params, columns, metrics):
    filters, where = query_filters(params)
    return {
        "filters": filters,
        "extras": {"having": "", "where": where},
        "applied_time_extras": {},
        "columns": columns,
        "metrics": metrics,
        "annotation_layers": [],
        "series_limit": 0,
        "group_others_when_limit_reached": False,
        "order_desc": True,
        "orderby": [[metrics[0], False]],
        "url_params": {},
        "custom_params": {},
        "custom_form_data": {},
        "row_limit": params["row_limit"],
        "row_offset": 0,
        "post_processing": [],
        "time_offsets": [],
        "is_timeseries": False,
    }


def chart_queries(params):
    if params["viz_type"] == "table":
        return [
            base_query(
                params,
                list(params["groupby"]),
                list(params["metrics"]),
            )
        ]
    if params["viz_type"] == "pie":
        query = base_query(
            params,
            list(params["groupby"]),
            [params["metric"]],
        )
        query["post_processing"] = [
            {
                "operation": "contribution",
                "options": {
                    "columns": [params["metric"]],
                    "rename_columns": [
                        f"{params['metric']}__contribution"
                    ],
                },
            }
        ]
        return [query]
    raise SystemExit(f"Unsupported chart type {params['viz_type']!r}")


def query_context(chart_id, params):
    form_data = deepcopy(params)
    form_data.update(
        {
            "force": False,
            "result_format": "json",
            "result_type": "full",
            "slice_id": chart_id,
        }
    )
    return {
        "datasource": {"id": DATASET_ID, "type": "table"},
        "force": False,
        "queries": chart_queries(params),
        "form_data": form_data,
        "result_format": "json",
        "result_type": "full",
    }


def run_context(schema, command_class, raw_context, code):
    loaded = schema().load(raw_context)
    command = command_class(loaded)
    command.validate()
    result = command.run()
    errors = [
        query.get("error")
        for query in result.get("queries", [])
        if query.get("error")
    ]
    if errors:
        raise SystemExit(f"{code} saved query failed: {errors}")
    return [
        query.get("data") or []
        for query in result.get("queries", [])
    ]


def context_with_filters(raw_context, filters):
    context = deepcopy(raw_context)
    for query in context.get("queries", []):
        query["filters"] = [
            *query.get("filters", []),
            *deepcopy(filters),
        ]
    return context


def validate_filter_reception(
    schema,
    command_class,
    companion_contexts,
    map_contexts,
    sample_workday,
):
    category_filter_query = {
        "col": CATEGORY_EN,
        "op": "==",
        "val": FILTER_SAMPLE_CATEGORY,
    }
    companion_rows = {}
    for code, context in companion_contexts.items():
        data = run_context(
            schema,
            command_class,
            context_with_filters(
                context, [category_filter_query]
            ),
            f"{code}-category-filter",
        )
        if len(data) != 1 or len(data[0]) != 1:
            raise SystemExit(
                f"{code} category filter did not return one row"
            )
        companion_rows[code] = len(data[0])

    map_filters = [
        category_filter_query,
        {
            "col": "workday_name",
            "op": "==",
            "val": sample_workday,
        },
    ]
    map_rows = {}
    for chart_id, context in map_contexts.items():
        data = run_context(
            schema,
            command_class,
            context_with_filters(context, map_filters),
            f"map-{chart_id}-filter",
        )
        if len(data) != 1 or not data[0]:
            raise SystemExit(
                f"Map {chart_id} did not receive category/Workday filters"
            )
        map_rows[chart_id] = len(data[0])
    return companion_rows, map_rows


def validate_results(table_data, pie_data, complete_count):
    if len(table_data) != 1 or len(pie_data) != 1:
        raise SystemExit("Expected one query result per companion chart")
    table_rows = table_data[0]
    pie_rows = pie_data[0]
    if len(table_rows) != 4 or len(pie_rows) != 4:
        raise SystemExit(
            "Expected four screening rows: "
            f"table={len(table_rows)}|pie={len(pie_rows)}"
        )

    table_counts = {}
    location_counts = {}
    for row in table_rows:
        required_text = (CATEGORY_EN, CATEGORY_AR, RULE_EN, RULE_AR)
        if any(not row.get(column) for column in required_text):
            raise SystemExit(f"Incomplete bilingual glossary row: {row}")
        table_counts[row[CATEGORY_EN]] = int(
            row[INSPECTION_METRIC]
        )
        location_counts[row[CATEGORY_EN]] = int(
            row[LOCATION_METRIC]
        )
    pie_counts = {
        row[CATEGORY_EN]: int(row[INSPECTION_METRIC])
        for row in pie_rows
    }
    if table_counts != pie_counts:
        raise SystemExit(
            f"Table/pie category counts disagree: {table_counts}|{pie_counts}"
        )
    if sum(table_counts.values()) != complete_count:
        raise SystemExit(
            "Screening counts do not conserve mapped size-applicable "
            f"inspections: {table_counts}|complete={complete_count}"
        )
    return table_counts, location_counts


app = create_app()

with app.app_context():
    from superset import security_manager
    from superset.charts.schemas import ChartDataQueryContextSchema
    from superset.commands.chart.data.get_data_command import ChartDataCommand
    from superset.connectors.sqla.models import SqlaTable
    from superset.extensions import db
    from superset.models.dashboard import Dashboard
    from superset.models.slice import Slice

    admin = security_manager.find_user(username="admin")
    adel = security_manager.find_user(username="adel")
    owners = [admin] + ([adel] if adel is not None else [])
    dataset = db.session.get(SqlaTable, DATASET_ID)
    if admin is None or dataset is None:
        raise SystemExit("Required Superset boundary is missing")
    if (
        dataset.table_name != DATASET_NAME
        or not dataset.sql
        or not dataset.is_sqllab_view
    ):
        raise SystemExit("Dataset 205 boundary changed")

    columns = {
        column.column_name: column for column in dataset.columns
    }
    metrics = {
        metric.metric_name: metric for metric in dataset.metrics
    }
    required_columns = {
        CATEGORY_EN,
        CATEGORY_AR,
        RULE_EN,
        RULE_AR,
        "workday_name",
        "workday_date",
        "governorate_name",
        "district_name",
        "operational_supervisor_person_filter_label",
        "field_team_person_filter_label",
        "target_org_unit_name",
        "breeding_source_type_name",
    }
    if required_columns - set(columns):
        raise SystemExit(
            "Dataset 205 columns incomplete: "
            f"{sorted(required_columns - set(columns))}"
        )
    if {INSPECTION_METRIC, LOCATION_METRIC} - set(metrics):
        raise SystemExit("Dataset 205 metrics incomplete")
    for name in (CATEGORY_EN, CATEGORY_AR):
        if not columns[name].groupby or not columns[name].filterable:
            raise SystemExit(f"{name} is not a filterable dimension")
    for name in (RULE_EN, RULE_AR):
        if not columns[name].groupby or columns[name].filterable:
            raise SystemExit(f"{name} glossary metadata is incorrect")
    common_filter_columns = {
        "workday_name",
        "workday_date",
        "governorate_name",
        "district_name",
        "operational_supervisor_person_filter_label",
        "field_team_person_filter_label",
        "target_org_unit_name",
        "breeding_source_type_name",
    }
    for name in common_filter_columns:
        if not columns[name].groupby or not columns[name].filterable:
            raise SystemExit(f"{name} is not a filterable dimension")

    map_charts = {
        chart.id: chart
        for chart in db.session.query(Slice)
        .filter(Slice.id.in_(MAP_CHART_IDS))
        .order_by(Slice.id)
        .all()
    }
    if set(map_charts) != set(MAP_CHART_IDS):
        raise SystemExit("Required LM02/LM03 map boundary is missing")
    for chart_id, chart in map_charts.items():
        params = json.loads(chart.params or "{}")
        if (
            chart.datasource_id != DATASET_ID
            or chart.datasource_type != "table"
            or params.get("emit_filter") is not False
            or not chart.query_context
        ):
            raise SystemExit(f"Map {chart_id} filter boundary changed")
    map_contexts = {
        chart_id: json.loads(chart.query_context)
        for chart_id, chart in map_charts.items()
    }

    expected_titles = {
        f"{code} · {spec['title']}"
        for code, spec in CHARTS.items()
    }
    existing = (
        db.session.query(Slice)
        .filter(Slice.slice_name.in_(expected_titles))
        .order_by(Slice.id)
        .all()
    )
    if existing and (
        len(existing) != len(CHARTS)
        or {chart.slice_name for chart in existing} != expected_titles
    ):
        raise SystemExit(
            "Partial screening-companion boundary exists: "
            f"{[(chart.id, chart.slice_name) for chart in existing]}"
        )

    params_by_code = {
        "LM04": table_params(DATASET_ID),
        "LM05": pie_params(DATASET_ID),
    }
    complete_sql = text(
        "SELECT count(DISTINCT field_event_key) "
        f"FROM ({dataset.sql}) AS mapped "
        "WHERE breeding_source_length_sort_order IS NOT NULL "
        "AND breeding_source_width_sort_order IS NOT NULL "
        "AND breeding_source_depth_sort_order IS NOT NULL"
    )
    sample_workday_sql = text(
        "SELECT workday_name "
        f"FROM ({dataset.sql}) AS mapped "
        "WHERE breeding_source_length_sort_order IS NOT NULL "
        "AND breeding_source_width_sort_order IS NOT NULL "
        "AND breeding_source_depth_sort_order IS NOT NULL "
        "AND breeding_source_length_sort_order <> 3 "
        "AND breeding_source_width_sort_order <> 3 "
        "AND breeding_source_depth_sort_order <> 3 "
        "AND workday_name IS NOT NULL "
        "GROUP BY workday_name "
        "ORDER BY min(workday_sort_order) LIMIT 1"
    )
    with dataset.database.get_sqla_engine() as engine:
        with engine.connect() as connection:
            complete_count = connection.execute(
                complete_sql
            ).scalar_one()
            sample_workday = connection.execute(
                sample_workday_sql
            ).scalar_one()

    dashboards = db.session.query(Dashboard).order_by(
        Dashboard.id
    ).all()
    before = dashboard_state(dashboards)

    if existing:
        by_title = {
            chart.slice_name: chart for chart in existing
        }
        contexts = {}
        for code, spec in CHARTS.items():
            chart = by_title[f"{code} · {spec['title']}"]
            if (
                chart.datasource_id != DATASET_ID
                or chart.datasource_type != "table"
                or chart.viz_type != spec["viz_type"]
                or chart.dashboards
            ):
                raise SystemExit(f"Existing {code} boundary changed")
            params = json.loads(chart.params or "{}")
            if (
                params.get("emit_filter") is not True
                or params.get("adhoc_filters") != [category_filter()]
            ):
                raise SystemExit(f"Existing {code} filter behavior changed")
            contexts[code] = json.loads(chart.query_context or "{}")
        with app.test_request_context():
            g.user = admin
            table_data = run_context(
                ChartDataQueryContextSchema,
                ChartDataCommand,
                contexts["LM04"],
                "LM04",
            )
            pie_data = run_context(
                ChartDataQueryContextSchema,
                ChartDataCommand,
                contexts["LM05"],
                "LM05",
            )
        counts, location_counts = validate_results(
            table_data, pie_data, complete_count
        )
        with app.test_request_context():
            g.user = admin
            companion_filter_rows, map_filter_rows = (
                validate_filter_reception(
                    ChartDataQueryContextSchema,
                    ChartDataCommand,
                    contexts,
                    map_contexts,
                    sample_workday,
                )
            )
        if dashboard_state(dashboards) != before:
            raise SystemExit("A dashboard changed during replay validation")
        db.session.rollback()
        print(
            "already_created|"
            f"charts={','.join(str(chart.id) for chart in existing)}|"
            f"counts={json.dumps(counts, sort_keys=True)}|"
            f"locations={json.dumps(location_counts, sort_keys=True)}|"
            f"complete={complete_count}|attached=false|"
            f"filter_sample={sample_workday}|"
            f"companion_filter_rows={json.dumps(companion_filter_rows)}|"
            f"map_filter_rows={json.dumps(map_filter_rows)}|"
            "dashboards_unchanged=true"
        )
        raise SystemExit(0)

    dry_contexts = {
        code: query_context(0, params)
        for code, params in params_by_code.items()
    }
    with app.test_request_context():
        g.user = admin
        table_data = run_context(
            ChartDataQueryContextSchema,
            ChartDataCommand,
            dry_contexts["LM04"],
            "LM04",
        )
        pie_data = run_context(
            ChartDataQueryContextSchema,
            ChartDataCommand,
            dry_contexts["LM05"],
            "LM05",
        )
    counts, location_counts = validate_results(
        table_data, pie_data, complete_count
    )
    companion_filter_rows, map_filter_rows = validate_filter_reception(
        ChartDataQueryContextSchema,
        ChartDataCommand,
        dry_contexts,
        map_contexts,
        sample_workday,
    )

    if not APPLY:
        db.session.rollback()
        print(
            "dry_run_ok|charts=2|"
            f"counts={json.dumps(counts, sort_keys=True)}|"
            f"locations={json.dumps(location_counts, sort_keys=True)}|"
            f"complete={complete_count}|attached=false|"
            f"filter_sample={sample_workday}|"
            f"companion_filter_rows={json.dumps(companion_filter_rows)}|"
            f"map_filter_rows={json.dumps(map_filter_rows)}|"
            "dashboards_unchanged=true"
        )
        raise SystemExit(0)

    created = {}
    for code, spec in CHARTS.items():
        params = params_by_code[code]
        chart = Slice(
            slice_name=f"{code} · {spec['title']}",
            datasource_id=DATASET_ID,
            datasource_type="table",
            datasource_name=DATASET_NAME,
            viz_type=spec["viz_type"],
            params="{}",
            description=f"{code}. {spec['description']}",
            created_by_fk=admin.id,
            changed_by_fk=admin.id,
        )
        chart.owners = owners
        db.session.add(chart)
        db.session.flush()
        params["slice_id"] = chart.id
        chart.params = json.dumps(
            params, ensure_ascii=False, sort_keys=True
        )
        chart.query_context = json.dumps(
            query_context(chart.id, params),
            ensure_ascii=False,
            sort_keys=True,
        )
        chart.changed_on = datetime.utcnow()
        created[code] = chart

    db.session.flush()
    if dashboard_state(dashboards) != before:
        raise SystemExit("A dashboard changed during chart creation")
    db.session.commit()

    with app.test_request_context():
        g.user = admin
        table_data = run_context(
            ChartDataQueryContextSchema,
            ChartDataCommand,
            json.loads(created["LM04"].query_context),
            "LM04",
        )
        pie_data = run_context(
            ChartDataQueryContextSchema,
            ChartDataCommand,
            json.loads(created["LM05"].query_context),
            "LM05",
        )
    counts, location_counts = validate_results(
        table_data, pie_data, complete_count
    )
    created_contexts = {
        code: json.loads(chart.query_context)
        for code, chart in created.items()
    }
    companion_filter_rows, map_filter_rows = validate_filter_reception(
        ChartDataQueryContextSchema,
        ChartDataCommand,
        created_contexts,
        map_contexts,
        sample_workday,
    )
    print(
        "created|"
        f"LM04={created['LM04'].id}|LM05={created['LM05'].id}|"
        f"counts={json.dumps(counts, sort_keys=True)}|"
        f"locations={json.dumps(location_counts, sort_keys=True)}|"
        f"complete={complete_count}|attached=false|"
        f"filter_sample={sample_workday}|"
        f"companion_filter_rows={json.dumps(companion_filter_rows)}|"
        f"map_filter_rows={json.dumps(map_filter_rows)}|"
        "dashboards_unchanged=true"
    )
