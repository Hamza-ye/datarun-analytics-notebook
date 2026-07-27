"""Build and validate saved query contexts for dengue dashboard charts.

The dashboard creator deliberately saves ordinary Superset form data first.
This bounded follow-up adds the query contexts needed by deck.gl charts,
read-only MCP data retrieval, and reproducible server-side validation.

The default execution validates generated contexts without writing. Apply with:

DENGUE_CHART_QUERY_CONTEXT_APPLY=1
"""

import json
import os
from copy import deepcopy
from datetime import datetime

from flask import g
from superset.app import create_app


APPLY = os.environ.get("DENGUE_CHART_QUERY_CONTEXT_APPLY") == "1"
DASHBOARD_ID = 202
EXPECTED_CHART_IDS = {
    782,
    783,
    784,
    785,
    786,
    787,
    788,
    789,
    790,
    791,
    792,
    793,
    794,
    795,
    796,
    797,
    798,
    799,
}


def metric_label(metric):
    return metric if isinstance(metric, str) else metric["label"]


def query_filter(item):
    result = {
        "col": item["subject"],
        "op": item["operator"],
    }
    if "comparator" in item:
        result["val"] = item["comparator"]
    return result


def split_filters(params):
    simple_filters = [
        query_filter(item)
        for item in params.get("adhoc_filters", [])
        if item.get("expressionType") == "SIMPLE"
        and item.get("operator") != "TEMPORAL_RANGE"
    ]
    sql_filters = [
        item["sqlExpression"]
        for item in params.get("adhoc_filters", [])
        if item.get("expressionType") == "SQL"
        and item.get("sqlExpression")
    ]
    return simple_filters, sql_filters


def axis_column(name):
    return {
        "columnType": "BASE_AXIS",
        "expressionType": "SQL",
        "isColumnReference": True,
        "label": name,
        "sqlExpression": name,
    }


def base_query(params, columns, metrics, row_limit=None):
    simple_filters, sql_filters = split_filters(params)
    query = {
        "filters": simple_filters,
        "extras": {
            "having": "",
            "where": " AND ".join(sql_filters),
        },
        "applied_time_extras": {},
        "columns": columns,
        "metrics": metrics,
        "annotation_layers": [],
        "series_limit": 0,
        "group_others_when_limit_reached": False,
        "order_desc": True,
        "url_params": {},
        "custom_params": {},
        "custom_form_data": {},
        "row_offset": 0,
        "post_processing": [],
        "time_offsets": [],
        "is_timeseries": False,
    }
    if row_limit is not None:
        query["row_limit"] = row_limit
    return query


def pivot_steps(index, columns, metrics):
    return [
        {
            "operation": "pivot",
            "options": {
                "aggregates": {
                    metric_label(metric): {"operator": "mean"}
                    for metric in metrics
                },
                "columns": columns,
                "drop_missing_columns": True,
                "index": index,
            },
        },
        {"operation": "flatten"},
    ]


def big_number_queries(params):
    query = base_query(
        params,
        [],
        [params["metric"]],
        params.get("row_limit", 10000),
    )
    return [query]


def bar_queries(params):
    x_axis = params["x_axis"]
    metrics = params["metrics"]
    groupby = params.get("groupby") or []
    query = base_query(
        params,
        [axis_column(x_axis), *groupby],
        metrics,
        params.get("row_limit", 10000),
    )
    query["orderby"] = [
        [metric_label(metrics[0]), params.get("order_desc", True)]
    ]
    query["series_columns"] = groupby
    query["post_processing"] = pivot_steps([x_axis], groupby, metrics)
    return [query]


def aggregate_table_queries(params):
    metrics = params.get("metrics") or []
    initial = base_query(
        params,
        list(params.get("groupby") or []),
        metrics,
        params.get("server_page_length", 100),
    )
    initial["orderby"] = [
        [metric_label(metrics[0]), params.get("order_desc", True)]
    ]

    rowcount = base_query(
        params,
        list(params.get("groupby") or []),
        metrics,
        params.get("row_limit", 1000),
    )
    rowcount["is_rowcount"] = True
    return [initial, rowcount]


def raw_table_queries(params):
    query = base_query(
        params,
        list(params.get("all_columns") or []),
        [],
        params.get("server_page_length", 100),
    )
    return [query]


def map_queries(params):
    spatial = params["spatial"]
    columns = [spatial["lonCol"], spatial["latCol"]]
    columns.extend(params.get("tooltip_contents", []))
    columns.append(params["dimension"])
    query = base_query(
        params,
        list(dict.fromkeys(columns)),
        [params["point_radius_fixed"]["value"]],
        params.get("row_limit", 20000),
    )
    query["orderby"] = [
        [params["point_radius_fixed"]["value"], False]
    ]
    return [query]


def chart_queries(params):
    viz_type = params["viz_type"]
    if viz_type == "big_number_total":
        return big_number_queries(params)
    if viz_type == "echarts_timeseries_bar":
        return bar_queries(params)
    if viz_type == "table":
        if params.get("query_mode") == "raw":
            return raw_table_queries(params)
        return aggregate_table_queries(params)
    if viz_type == "deck_scatter":
        return map_queries(params)
    raise SystemExit(f"Unsupported dengue chart type {viz_type}")


def query_context(chart, params):
    form_data = deepcopy(params)
    form_data.update(
        {
            "force": False,
            "result_format": "json",
            "result_type": "full",
            "slice_id": chart.id,
        }
    )
    return {
        "datasource": {
            "id": chart.datasource_id,
            "type": chart.datasource_type,
        },
        "force": False,
        "queries": chart_queries(params),
        "form_data": form_data,
        "result_format": "json",
        "result_type": "full",
    }


def validate_context(schema, command_class, raw_context, chart_id):
    context = schema().load(raw_context)
    command = command_class(context)
    command.validate()
    result = command.run()
    errors = [
        query.get("error")
        for query in result.get("queries", [])
        if query.get("error")
    ]
    if errors:
        raise SystemExit(f"Chart {chart_id} query failed: {errors}")
    return [
        len(query.get("data") or [])
        for query in result.get("queries", [])
    ]


app = create_app()

with app.app_context():
    from superset import security_manager
    from superset.charts.schemas import ChartDataQueryContextSchema
    from superset.commands.chart.data.get_data_command import ChartDataCommand
    from superset.extensions import db
    from superset.models.dashboard import Dashboard

    dashboard = db.session.get(Dashboard, DASHBOARD_ID)
    if dashboard is None:
        raise SystemExit(f"Dashboard {DASHBOARD_ID} not found")
    charts = {chart.id: chart for chart in dashboard.slices}
    if set(charts) != EXPECTED_CHART_IDS:
        raise SystemExit(
            f"Dashboard chart boundary changed: {sorted(charts)}"
        )
    admin = security_manager.find_user(username="admin")
    if admin is None:
        raise SystemExit("Required owner admin does not exist")

    contexts = {
        chart_id: query_context(chart, json.loads(chart.params))
        for chart_id, chart in charts.items()
    }
    row_counts = {}
    with app.test_request_context():
        g.user = admin
        for chart_id in sorted(charts):
            row_counts[chart_id] = validate_context(
                ChartDataQueryContextSchema,
                ChartDataCommand,
                contexts[chart_id],
                chart_id,
            )
            print(
                f"query_ok|chart={chart_id}|"
                f"rows={row_counts[chart_id]}"
            )

    if not APPLY:
        db.session.rollback()
        print(
            f"dry_run_ok|dashboard={DASHBOARD_ID}|"
            f"charts={len(charts)}"
        )
        raise SystemExit(0)

    for chart_id, chart in charts.items():
        chart.query_context = json.dumps(
            contexts[chart_id],
            ensure_ascii=False,
            sort_keys=True,
        )
        chart.changed_on = datetime.utcnow()
    db.session.commit()
    print(
        f"applied|dashboard={DASHBOARD_ID}|"
        f"charts={len(charts)}"
    )
