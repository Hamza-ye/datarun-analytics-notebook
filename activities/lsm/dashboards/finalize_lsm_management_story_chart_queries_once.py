"""Persist native Superset query contexts for the new LSM charts once.

The chart-only migration creates app-context assets without a frontend-built
``query_context``. Superset MCP then falls back to a generic aggregate query,
which cannot validate Big Number LAST_VALUE behavior, both mixed-chart axes,
or fixed unit filters. This bounded finalizer encodes the native Superset 6.1
query shapes observed on the same instance and refuses any chart whose ID,
title, dataset, visualization type, or empty-query-context precondition changed.

It does not attach charts, alter the dashboard, or change dataset semantics.
"""

import json
from copy import deepcopy
from datetime import datetime

from superset.app import create_app


EXPECTED = {
    621: ("Supervisor And Direct Progress Comparison", 187, "table"),
    635: ("Campaign Snapshot Target Progress", 194, "big_number"),
    636: ("Snapshot Targets Reached", 194, "big_number"),
    637: ("Latest Workday Targets Worked", 194, "big_number"),
    638: ("Field Team Reporting Coverage", 194, "big_number"),
    639: ("Teams Covered By Supervisor Reports", 194, "big_number"),
    640: ("Hours Since Latest Progress Report", 194, "big_number"),
    641: ("Daily Output And Cumulative Progress", 194, "mixed_timeseries"),
    642: ("Team Workday Output Heatmap", 194, "heatmap_v2"),
    643: ("Breeding Sources Inspected", 192, "echarts_timeseries_bar"),
    644: ("Positivity By Breeding Source", 192, "echarts_timeseries_bar"),
    645: ("Positive Source Response Coverage", 192, "echarts_timeseries_bar"),
    646: ("Positive Sources By Supervisor And Type", 192, "heatmap_v2"),
    647: ("Intervention Categories By Workday", 193, "echarts_timeseries_bar"),
    648: ("Field-Applied Temphos (mL)", 192, "echarts_timeseries_bar"),
    649: (
        "Field-Applied Growth Regulator (g)",
        192,
        "echarts_timeseries_bar",
    ),
    650: ("Reported Supply Movements - Grams", 188, "echarts_timeseries_bar"),
    651: ("Reported Supply Movements - mL", 188, "echarts_timeseries_bar"),
}

BIG_NUMBER_IDS = set(range(635, 641))


def metric_label(metric):
    return metric if isinstance(metric, str) else metric["label"]


def query_filter(item):
    result = {"col": item["subject"], "op": item["operator"]}
    if "comparator" in item:
        result["val"] = item["comparator"]
    return result


def query_filters(params, key="adhoc_filters"):
    return [query_filter(item) for item in params.get(key, [])]


def axis_column(name, time_grain=None):
    result = {
        "columnType": "BASE_AXIS",
        "sqlExpression": name,
        "label": name,
        "expressionType": "SQL",
        "isColumnReference": True,
    }
    if time_grain:
        result["timeGrain"] = time_grain
    return result


def base_query(filters, columns, metrics, row_limit=None):
    query = {
        "filters": filters,
        "extras": {"having": "", "where": ""},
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
    }
    if row_limit is not None:
        query["row_limit"] = row_limit
    return query


def pivot_steps(index, columns, metrics):
    return [
        {
            "operation": "pivot",
            "options": {
                "index": index,
                "columns": columns,
                "aggregates": {
                    metric_label(metric): {"operator": "mean"}
                    for metric in metrics
                },
                "drop_missing_columns": True,
            },
        },
        {"operation": "flatten"},
    ]


def timeseries_query(params, metrics_key="metrics", groupby_key="groupby", filters_key="adhoc_filters"):
    x_axis = params["x_axis"]
    time_grain = params.get("time_grain_sqla")
    metrics = params[metrics_key]
    groupby = params.get(groupby_key) or []
    query = base_query(
        query_filters(params, filters_key),
        [axis_column(x_axis, time_grain), *groupby],
        metrics,
        params.get("row_limit", 10000),
    )
    if time_grain:
        query["extras"]["time_grain_sqla"] = time_grain
    query["series_columns"] = groupby
    query["time_offsets"] = []
    query["post_processing"] = pivot_steps([x_axis], groupby, metrics)
    query["orderby"] = [[metric_label(metrics[0]), False]]
    return query


def big_number_query(params):
    x_axis = params["x_axis"]
    metric = params["metric"]
    time_grain = params["time_grain_sqla"]
    query = base_query(
        query_filters(params),
        [axis_column(x_axis, time_grain)],
        [metric],
    )
    query["extras"]["time_grain_sqla"] = time_grain
    query["post_processing"] = pivot_steps([x_axis], [], [metric])
    return query


def heatmap_query(params):
    query = base_query(
        query_filters(params),
        [axis_column(params["x_axis"]), params["groupby"]],
        [params["metric"]],
        params.get("row_limit", 10000),
    )
    query["orderby"] = [[params["groupby"], False]]
    query["post_processing"] = [
        {"operation": "rank", "options": {"metric": params["metric"]}}
    ]
    return query


def table_query(params):
    metrics = params.get("metrics") or []
    query = base_query(
        query_filters(params),
        list(params.get("groupby") or []),
        metrics,
        params.get("row_limit", 1000),
    )
    query["orderby"] = [[params["timeseries_limit_metric"], False]]
    query["post_processing"] = []
    query["time_offsets"] = []
    return query


def chart_queries(params):
    viz_type = params["viz_type"]
    if viz_type == "big_number":
        return [big_number_query(params)]
    if viz_type == "mixed_timeseries":
        return [
            timeseries_query(params),
            timeseries_query(
                params,
                metrics_key="metrics_b",
                groupby_key="groupby_b",
                filters_key="adhoc_filters_b",
            ),
        ]
    if viz_type == "heatmap_v2":
        return [heatmap_query(params)]
    if viz_type == "echarts_timeseries_bar":
        return [timeseries_query(params)]
    if viz_type == "table":
        return [table_query(params)]
    raise SystemExit(f"Unsupported chart type {viz_type}")


def query_context(chart, params):
    form_data = deepcopy(params)
    form_data.update(
        {
            "slice_id": chart.id,
            "force": False,
            "result_format": "json",
            "result_type": "full",
        }
    )
    return {
        "datasource": {"id": chart.datasource_id, "type": "table"},
        "force": False,
        "queries": chart_queries(params),
        "form_data": form_data,
        "result_format": "json",
        "result_type": "full",
    }


def correct_big_number_params(params):
    if (
        params.get("granularity_sqla") != "workday_date"
        or params.get("show_trend_line") is not True
        or params.get("time_grain_sqla") != "P1D"
        or params.get("aggregation") is not None
    ):
        raise SystemExit("Big Number pre-finalization parameters changed")
    params.pop("granularity_sqla")
    subheader = params.pop("subheader", None)
    subheader_size = params.pop("subheader_font_size", None)
    params.update(
        {
            "x_axis": "workday_date",
            "aggregation": "LAST_VALUE",
            "subtitle": subheader,
            "subtitle_font_size": subheader_size,
            "show_metric_name": False,
            "show_timestamp": False,
            "show_x_axis": False,
            "show_y_axis": False,
        }
    )
    temporal_exists = any(
        item.get("operator") == "TEMPORAL_RANGE"
        and item.get("subject") == "workday_date"
        for item in params.get("adhoc_filters", [])
    )
    if temporal_exists:
        raise SystemExit("Unexpected pre-existing Big Number temporal filter")
    params["adhoc_filters"].append(
        {
            "clause": "WHERE",
            "comparator": "No filter",
            "datasourceWarning": False,
            "expressionType": "SIMPLE",
            "isExtra": False,
            "isNew": False,
            "operator": "TEMPORAL_RANGE",
            "sqlExpression": None,
            "subject": "workday_date",
        }
    )
    return params


app = create_app()

with app.app_context():
    from superset import db, security_manager
    from superset.models.slice import Slice

    admin = security_manager.find_user(username="admin")
    if admin is None:
        raise SystemExit("Superset admin user not found")

    charts = {}
    for chart_id, (title, dataset_id, viz_type) in EXPECTED.items():
        chart = db.session.get(Slice, chart_id)
        if chart is None:
            raise SystemExit(f"Chart {chart_id} does not exist")
        observed = (
            chart.slice_name,
            chart.datasource_id,
            chart.datasource_type,
            chart.viz_type,
        )
        expected = (title, dataset_id, "table", viz_type)
        if observed != expected:
            raise SystemExit(
                f"Chart {chart_id} boundary changed: {observed!r} != {expected!r}"
            )
        if chart.query_context is not None:
            raise SystemExit(
                f"Chart {chart_id} already has query_context; refusing replay"
            )
        charts[chart_id] = chart

    for chart_id, chart in charts.items():
        params = json.loads(chart.params or "{}")
        if chart_id in BIG_NUMBER_IDS:
            params = correct_big_number_params(params)
            chart.params = json.dumps(params, sort_keys=True)
        chart.query_context = json.dumps(query_context(chart, params), sort_keys=True)
        chart.changed_by_fk = admin.id
        chart.changed_on = datetime.utcnow()

    db.session.commit()
    for chart_id, chart in charts.items():
        print(f"finalized|{chart_id}|{chart.slice_name}|{chart.viz_type}")
