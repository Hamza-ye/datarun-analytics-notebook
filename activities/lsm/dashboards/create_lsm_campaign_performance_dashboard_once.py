"""Create the selected July 2026 LSM campaign-performance dashboard once.

The script creates one new unpublished dashboard and sixteen new charts over
the existing physical Superset datasets 200--202. It does not create SQL,
datasets, calculated columns, or metrics. It does not update an existing
dashboard or chart, and it fingerprints dashboard 194 before and after the
new objects are composed so the established live dashboard is not touched.

The default execution is a transactional dry run. Apply exactly once with:

LSM_CAMPAIGN_PERFORMANCE_CREATE_APPLY=1
"""

import hashlib
import json
import os
from copy import deepcopy
from datetime import datetime

from superset.app import create_app


DATABASE_ID = 1
SCHEMA = "lsm_work"
DASHBOARD_TITLE = "LSM July 2026 - Campaign Performance"
DASHBOARD_SLUG = "lsm-july-2026-campaign-performance"
PROTECTED_DASHBOARD_ID = 194
APPLY = os.environ.get("LSM_CAMPAIGN_PERFORMANCE_CREATE_APPLY") == "1"
VALIDATE_QUERIES = (
    os.environ.get("LSM_CAMPAIGN_PERFORMANCE_VALIDATE_QUERIES") == "1"
)

DATASETS = {
    "event": (200, "lsm_field_event_fact"),
    "target": (201, "lsm_village_workday_status"),
    "intervention": (202, "lsm_field_intervention_selection"),
}

COMMON_FILTER_COLUMNS = {
    "workday": ("Workday", "workday_date", []),
    "supervisor": (
        "Operational Supervisor",
        "operational_supervisor_person_filter_label",
        [],
    ),
    "team": (
        "Team",
        "field_team_person_filter_label",
        ["NATIVE_FILTER-LSM-CP-supervisor"],
    ),
    "governorate": ("Governorate", "governorate_name", []),
    "district": (
        "District",
        "district_name",
        ["NATIVE_FILTER-LSM-CP-governorate"],
    ),
}

TAB_SPECS = [
    (
        "campaign-brief",
        "Campaign Brief",
        [
            (("CP01", "CP02", "CP03", "CP04"), 24),
            (("CP05",), 44),
            (("CP06",), 44),
        ],
    ),
    (
        "responsibility",
        "Responsibility",
        [
            (("RS01", "RS03"), 44),
            (("RS02", "RS04"), 52),
            (("RS05",), 46),
            (("RS06",), 70),
        ],
    ),
    (
        "risk-action",
        "Risk And Action",
        [
            (("RA01", "RA02"), 50),
            (("RA03",), 44),
            (("RA04",), 44),
        ],
    ),
]

TAB_ID_BY_CODE = {
    code: f"TAB-lsm-cp-{tab_key}"
    for tab_key, _title, rows in TAB_SPECS
    for codes, _height in rows
    for code in codes
}


def temporal_filter(column):
    return {
        "clause": "WHERE",
        "comparator": "No filter",
        "datasourceWarning": False,
        "expressionType": "SIMPLE",
        "isExtra": False,
        "isNew": False,
        "operator": "TEMPORAL_RANGE",
        "sqlExpression": None,
        "subject": column,
    }


def simple_filter(column, comparator, operator="=="):
    return {
        "clause": "WHERE",
        "comparator": comparator,
        "datasourceWarning": False,
        "expressionType": "SIMPLE",
        "filterOptionName": (
            f"filter_{column}_{str(comparator).lower().replace(' ', '_')}"
        ),
        "fromFormData": True,
        "isExtra": False,
        "isNew": False,
        "operator": operator,
        "sqlExpression": None,
        "subject": column,
    }


def base_params(dataset, viz_type, *, fixed_filters=None, temporal=False):
    filters = [
        simple_filter(column, comparator, operator)
        for column, comparator, operator in (fixed_filters or [])
    ]
    if temporal:
        filters.insert(0, temporal_filter("workday_date"))
    return {
        "datasource": f"{dataset.id}__table",
        "viz_type": viz_type,
        "adhoc_filters": filters,
        "row_limit": 10000,
    }


def gauge(dataset, metric):
    params = base_params(
        dataset,
        "gauge_chart",
        fixed_filters=[
            ("campaign_observed_workday_flag", True, "=="),
        ],
    )
    params.update(
        {
            "groupby": [],
            "metric": metric,
            "min_val": 0,
            "max_val": 1,
            "number_format": ".1%",
            "start_angle": 210,
            "end_angle": -30,
            "show_progress": True,
            "show_pointer": False,
            "show_axis_tick": False,
            "show_split_line": False,
            "split_number": 5,
            "round_cap": True,
            "overlap": True,
            "color_scheme": "supersetColors",
            "intervals": "",
            "interval_color_indices": "",
            "font_size": 15,
            "row_limit": 10,
        }
    )
    return params


def big_number(dataset, metric, subtitle, number_format="SMART_NUMBER"):
    params = base_params(
        dataset,
        "big_number",
        fixed_filters=[
            ("campaign_observed_workday_flag", True, "=="),
        ],
        temporal=True,
    )
    params.update(
        {
            "metric": metric,
            "subtitle": subtitle,
            "y_axis_format": number_format,
            "x_axis": "workday_date",
            "aggregation": "LAST_VALUE",
            "show_trend_line": True,
            "start_y_axis_at_zero": True,
            "time_grain_sqla": "P1D",
            "header_font_size": 0.34,
            "subtitle_font_size": 0.12,
            "show_metric_name": False,
            "show_timestamp": False,
            "show_x_axis": False,
            "show_y_axis": False,
        }
    )
    return params


def mixed_chart(
    dataset,
    metrics,
    metrics_b,
    *,
    fixed_filters=None,
    primary_format="SMART_NUMBER",
    secondary_format="SMART_NUMBER",
    primary_type="bar",
    secondary_type="line",
    label_colors=None,
):
    params = base_params(
        dataset,
        "mixed_timeseries",
        fixed_filters=fixed_filters,
        temporal=True,
    )
    params.update(
        {
            "emit_filter": True,
            "x_axis": "workday_date",
            "granularity_sqla": "workday_date",
            "time_grain_sqla": "P1D",
            "metrics": metrics,
            "groupby": [],
            "metrics_b": metrics_b,
            "groupby_b": [],
            "adhoc_filters_b": deepcopy(params["adhoc_filters"]),
            "row_limit_b": 10000,
            "seriesType": primary_type,
            "seriesTypeB": secondary_type,
            "yAxisIndexB": 1,
            "show_legend": True,
            "legendType": "scroll",
            "legendOrientation": "top",
            "x_axis_time_format": "smart_date",
            "rich_tooltip": True,
            "showTooltipTotal": False,
            "y_axis_format": primary_format,
            "y_axis_format_secondary": secondary_format,
            "y_axis_bounds": [None, None],
            "y_axis_bounds_secondary": [None, None],
            "zoomable": False,
        }
    )
    if label_colors:
        params["label_colors"] = json.dumps(label_colors, sort_keys=True)
    return params


def bar_chart(
    dataset,
    x_axis,
    metrics,
    *,
    groupby=None,
    fixed_filters=None,
    temporal=False,
    horizontal=False,
    stacked=False,
    number_format="SMART_NUMBER",
    row_limit=10000,
    order_desc=True,
    label_colors=None,
):
    params = base_params(
        dataset,
        "echarts_timeseries_bar",
        fixed_filters=fixed_filters,
        temporal=temporal,
    )
    params.update(
        {
            "emit_filter": True,
            "x_axis": x_axis,
            "groupby": groupby or [],
            "metrics": metrics,
            "orientation": "horizontal" if horizontal else "vertical",
            "show_legend": len(metrics) > 1 or bool(groupby),
            "legendOrientation": "top",
            "stack": "Stack" if stacked else None,
            "truncate_metric": True,
            "y_axis_format": number_format,
            "row_limit": row_limit,
            "order_desc": order_desc,
            "rich_tooltip": True,
            "showTooltipTotal": False,
            "zoomable": False,
        }
    )
    if temporal:
        params.update(
            {
                "granularity_sqla": x_axis,
                "time_grain_sqla": "P1D",
                "x_axis_time_format": "smart_date",
            }
        )
    if label_colors:
        params["label_colors"] = json.dumps(label_colors, sort_keys=True)
    return params


def heatmap(
    dataset,
    x_axis,
    y_axis,
    metric,
    *,
    fixed_filters=None,
):
    params = base_params(
        dataset,
        "heatmap_v2",
        fixed_filters=fixed_filters,
    )
    params.update(
        {
            "emit_filter": False,
            "x_axis": x_axis,
            "groupby": y_axis,
            "metric": metric,
            "normalize_across": "heatmap",
            "linear_color_scheme": "superset_seq_1",
            "legend_type": "continuous",
            "show_legend": True,
            "show_percentage": False,
            "show_values": True,
            "sort_x_axis": "alpha_asc",
            "sort_y_axis": "alpha_asc",
            "xscale_interval": -1,
            "yscale_interval": -1,
            "bottom_margin": "auto",
            "left_margin": "auto",
            "value_bounds": [None, None],
        }
    )
    return params


def bubble_chart(dataset):
    params = base_params(
        dataset,
        "bubble_v2",
        fixed_filters=[
            ("production_classification", "production", "=="),
            ("event_role", "breeding_source_inspection", "=="),
        ],
    )
    params.update(
        {
            "emit_filter": False,
            "entity": "breeding_source_type_name",
            "series": "production_classification",
            "x": "larval_positivity_ratio",
            "y": "positive_source_intervention_coverage_ratio",
            "size": "breeding_source_inspections",
            "xAxisFormat": ".1%",
            "y_axis_format": ".1%",
            "x_axis_bounds": [0, 1],
            "y_axis_bounds": [0, 1],
            "truncateXAxis": True,
            "truncateYAxis": True,
            "tooltipSizeFormat": "SMART_NUMBER",
            "max_bubble_size": "50",
            "opacity": 0.68,
            "show_legend": False,
            "legendOrientation": "top",
            "color_scheme": "supersetColors",
            "row_limit": 100,
        }
    )
    return params


def aggregate_table(dataset):
    params = base_params(dataset, "table", temporal=True)
    params.update(
        {
            "allow_rearrange_columns": True,
            "emit_filter": True,
            "groupby": [
                "operational_supervisor_person_filter_label",
                "field_team_person_filter_label",
                "governorate_name",
                "district_name",
                "target_org_unit_name",
                "planned_workday_name",
                "workday_name",
                "reporting_status_label",
            ],
            "include_search": True,
            "metrics": [
                "campaign_start_locations",
                "campaign_locations_reached",
                "campaign_locations_remaining",
                "campaign_locations_reached_ratio",
                "field_submissions",
                "reported_breeding_sources",
                "breeding_source_inspections",
                "larval_result_inspections",
                "larval_positive_inspections",
                "larval_positivity_ratio",
                "intervention_recorded_inspections",
                "positive_inspections_with_intervention",
                "positive_source_intervention_coverage_ratio",
                "reported_temphos_ml",
                "reported_growth_regulator_grams",
            ],
            "order_desc": True,
            "query_mode": "aggregate",
            "row_limit": 60000,
            "server_pagination": True,
            "server_page_length": 100,
            "show_cell_bars": False,
            "show_totals": False,
            "table_timestamp_format": "%Y-%m-%d %H:%M:%S",
        }
    )
    return params


def chart_specs(datasets):
    target = datasets["target"]
    event = datasets["event"]
    intervention = datasets["intervention"]
    inspection_filters = [
        ("production_classification", "production", "=="),
        ("event_role", "breeding_source_inspection", "=="),
    ]
    status_colors = {
        "Not Reported": "#A33A3A",
        "Reported — No Breeding Sources": "#6B778D",
        "Reported — Sources With Inspections": "#2F6B5F",
        "Reported — Sources Without Inspection Details": "#C28A2E",
        "Multiple Reports — Mixed Source Answers": "#7D5BA6",
        "Reported — Source Presence Not Recorded": "#8C6D5A",
    }
    product_colors = {
        "reported_temphos_ml": "#2F6B5F",
        "reported_growth_regulator_grams": "#8C6D5A",
    }
    return {
        "CP01": (
            "Campaign Locations Reached (%)",
            target,
            "gauge_chart",
            gauge(target, "campaign_locations_reached_ratio"),
            "Distinct Campaign Start locations reached as a share of the fixed Campaign Start Target List.",
        ),
        "CP02": (
            "Campaign Locations Reached",
            target,
            "big_number",
            big_number(
                target,
                "campaign_locations_reached",
                "Distinct Campaign Start locations reached",
            ),
            "Cumulative distinct Campaign Start locations with accepted field-team reporting.",
        ),
        "CP03": (
            "Campaign Locations Remaining",
            target,
            "big_number",
            big_number(
                target,
                "campaign_locations_remaining",
                "Campaign Start locations not yet reached",
            ),
            "Campaign Start locations not yet reached; not a pace grade.",
        ),
        "CP04": (
            "Field Team Reporting Coverage",
            target,
            "big_number",
            big_number(
                target,
                "field_reporting_coverage_ratio",
                "Reporting field teams / configured field teams",
                ".1%",
            ),
            "Field-team reporting coverage for the latest displayed Workday.",
        ),
        "CP05": (
            "Daily Locations Reached And Campaign Progress",
            target,
            "mixed_timeseries",
            mixed_chart(
                target,
                ["daily_locations_reached"],
                ["campaign_locations_reached_ratio"],
                fixed_filters=[
                    ("campaign_observed_workday_flag", True, "=="),
                ],
                secondary_format=".1%",
            ),
            "Daily distinct locations and cumulative Campaign Start progress on separate axes.",
        ),
        "CP06": (
            "Target Reporting Status By Workday",
            target,
            "echarts_timeseries_bar",
            bar_chart(
                target,
                "workday_date",
                ["campaign_start_locations"],
                groupby=["reporting_status_label"],
                fixed_filters=[
                    ("campaign_observed_workday_flag", True, "=="),
                ],
                temporal=True,
                stacked=True,
                label_colors=status_colors,
            ),
            "Absolute Campaign Start target counts by mutually exclusive reporting status and observed Workday.",
        ),
        "RS01": (
            "Supervisor Progress And Team Reporting",
            target,
            "echarts_timeseries_bar",
            bar_chart(
                target,
                "operational_supervisor_person_filter_label",
                [
                    "campaign_locations_reached_ratio",
                    "field_reporting_coverage_ratio",
                ],
                horizontal=True,
                number_format=".1%",
                row_limit=100,
            ),
            "Campaign reach and field-team reporting coverage by Operational Supervisor.",
        ),
        "RS02": (
            "Team Progress In Selected Scope",
            target,
            "echarts_timeseries_bar",
            bar_chart(
                target,
                "field_team_person_filter_label",
                ["campaign_locations_reached_ratio"],
                horizontal=True,
                number_format=".1%",
                row_limit=15,
                order_desc=False,
            ),
            "Lowest campaign reach percentages by Team before parent selection; all Teams fit within one selected Supervisor.",
        ),
        "RS03": (
            "Governorate Campaign Progress",
            target,
            "echarts_timeseries_bar",
            bar_chart(
                target,
                "governorate_name",
                ["campaign_locations_reached_ratio"],
                horizontal=True,
                number_format=".1%",
                row_limit=100,
            ),
            "Campaign reach percentage by Governorate; target counts remain available in the target table.",
        ),
        "RS04": (
            "District Campaign Progress",
            target,
            "echarts_timeseries_bar",
            bar_chart(
                target,
                "district_name",
                ["campaign_locations_reached_ratio"],
                horizontal=True,
                number_format=".1%",
                row_limit=25,
                order_desc=False,
            ),
            "Lowest campaign reach percentages by District before parent selection; all Districts fit within one selected Governorate.",
        ),
        "RS05": (
            "Planned And Actual Workdays",
            target,
            "heatmap_v2",
            heatmap(
                target,
                "workday_name",
                "planned_workday_name",
                "Daily Locations Reached",
            ),
            "Locations reached by assignment-planned Workday and team-selected actual Workday; descriptive only.",
        ),
        "RS06": (
            "Target Reporting And Field Results",
            target,
            "table",
            aggregate_table(target),
            "Full target/workday verification and filtered export with zero-report targets and field results.",
        ),
        "RA01": (
            "Breeding Source Risk And Intervention",
            event,
            "bubble_v2",
            bubble_chart(event),
            "Breeding-source types positioned by larval positivity and positive-source intervention coverage; size is inspection count.",
        ),
        "RA02": (
            "Breeding Sources By Length And Width",
            event,
            "heatmap_v2",
            heatmap(
                event,
                "width_band_axis_label",
                "length_band_axis_label",
                "size_applicable_inspections",
                fixed_filters=[
                    *inspection_filters,
                    (
                        "breeding_source_type_code",
                        [
                            "Household_water_storage_containers",
                            "tires",
                        ],
                        "NOT IN",
                    ),
                ],
            ),
            "Size-applicable inspection counts by submitted categorical length and width; no calculated area or volume.",
        ),
        "RA03": (
            "Intervention Types By Workday",
            intervention,
            "heatmap_v2",
            heatmap(
                intervention,
                "workday_name",
                "intervention_type_display_name",
                "intervention_type_selections",
            ),
            "Selected inspection/intervention pairs by Workday; intervention types are non-exclusive.",
        ),
        "RA04": (
            "Field-Applied Larvicide By Workday",
            event,
            "mixed_timeseries",
            mixed_chart(
                event,
                ["reported_temphos_ml"],
                ["reported_growth_regulator_grams"],
                fixed_filters=inspection_filters,
                primary_format=",.2f",
                secondary_format=",.2f",
                label_colors=product_colors,
            ),
            "Field-applied Temphos in millilitres and growth regulator in grams on separate axes.",
        ),
    }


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
        "expressionType": "SQL",
        "isColumnReference": True,
        "label": name,
        "sqlExpression": name,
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


def timeseries_query(
    params,
    metrics_key="metrics",
    groupby_key="groupby",
    filters_key="adhoc_filters",
):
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
    query["order_desc"] = params.get("order_desc", True)
    query["orderby"] = [
        [metric_label(metrics[0]), params.get("order_desc", True)]
    ]
    query["series_columns"] = groupby
    query["time_offsets"] = []
    query["post_processing"] = pivot_steps([x_axis], groupby, metrics)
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


def gauge_query(params):
    query = base_query(
        query_filters(params),
        list(params.get("groupby") or []),
        [params["metric"]],
        params.get("row_limit", 10),
    )
    query["post_processing"] = []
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


def bubble_query(params):
    columns = [params["entity"]]
    if params.get("series"):
        columns.append(params["series"])
    query = base_query(
        query_filters(params),
        columns,
        [params["x"], params["y"], params["size"]],
        params.get("row_limit", 100),
    )
    query["orderby"] = [[params["size"], True]]
    query["post_processing"] = []
    return query


def table_queries(params):
    metrics = params.get("metrics") or []
    initial = base_query(
        query_filters(params),
        list(params.get("groupby") or []),
        metrics,
        params.get("server_page_length", 100),
    )
    initial["row_offset"] = 0
    initial["post_processing"] = []
    initial["time_offsets"] = []

    rowcount = base_query(
        query_filters(params),
        list(params.get("groupby") or []),
        metrics,
        params.get("row_limit", 60000),
    )
    rowcount["row_offset"] = 0
    rowcount["is_rowcount"] = True
    rowcount["post_processing"] = []
    rowcount["time_offsets"] = []
    return [initial, rowcount]


def chart_queries(params):
    viz_type = params["viz_type"]
    if viz_type == "gauge_chart":
        return [gauge_query(params)]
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
    if viz_type == "echarts_timeseries_bar":
        return [timeseries_query(params)]
    if viz_type == "heatmap_v2":
        return [heatmap_query(params)]
    if viz_type == "bubble_v2":
        return [bubble_query(params)]
    if viz_type == "table":
        return table_queries(params)
    raise SystemExit(f"Unsupported chart type {viz_type}")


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
        "datasource": {"id": chart.datasource_id, "type": "table"},
        "force": False,
        "queries": chart_queries(params),
        "form_data": form_data,
        "result_format": "json",
        "result_type": "full",
    }


ROOT_GRID_PARENTS = ["ROOT_ID", "GRID_ID"]
TABS_COMPONENT_ID = "TABS-lsm-campaign-performance"


def chart_component(
    chart,
    display_title,
    row_id,
    column_id,
    parent_path,
    width,
    height,
):
    return {
        "children": [],
        "id": f"CHART-{chart.id}",
        "meta": {
            "chartId": chart.id,
            "height": height,
            "sliceName": display_title,
            "uuid": str(chart.uuid),
            "width": width,
        },
        "parents": [*parent_path, row_id, column_id],
        "type": "CHART",
    }


def row_component(row_id, child_ids, parent_path):
    return {
        "children": child_ids,
        "id": row_id,
        "meta": {"background": "BACKGROUND_TRANSPARENT"},
        "parents": parent_path,
        "type": "ROW",
    }


def column_component(column_id, row_id, chart_id, width, parent_path):
    return {
        "children": [chart_id],
        "id": column_id,
        "meta": {
            "background": "BACKGROUND_TRANSPARENT",
            "width": width,
        },
        "parents": [*parent_path, row_id],
        "type": "COLUMN",
    }


def tab_component(tab_id, text, child_ids):
    return {
        "children": child_ids,
        "id": tab_id,
        "meta": {
            "defaultText": "Tab title",
            "placeholder": "Tab title",
            "text": text,
        },
        "parents": ["ROOT_ID", "GRID_ID", TABS_COMPONENT_ID],
        "type": "TAB",
    }


def dashboard_layout(charts):
    tab_ids = [f"TAB-lsm-cp-{key}" for key, _title, _rows in TAB_SPECS]
    layout = {
        "DASHBOARD_VERSION_KEY": "v2",
        "HEADER_ID": {
            "children": [],
            "id": "HEADER_ID",
            "meta": {"text": DASHBOARD_TITLE},
            "type": "HEADER",
        },
        "ROOT_ID": {
            "children": ["GRID_ID"],
            "id": "ROOT_ID",
            "type": "ROOT",
        },
        "GRID_ID": {
            "children": [TABS_COMPONENT_ID],
            "id": "GRID_ID",
            "parents": ["ROOT_ID"],
            "type": "GRID",
        },
        TABS_COMPONENT_ID: {
            "children": tab_ids,
            "id": TABS_COMPONENT_ID,
            "meta": {},
            "parents": ROOT_GRID_PARENTS,
            "type": "TABS",
        },
    }

    row_number = 0
    for tab_key, tab_title, rows in TAB_SPECS:
        tab_id = f"TAB-lsm-cp-{tab_key}"
        parent_path = [
            *ROOT_GRID_PARENTS,
            TABS_COMPONENT_ID,
            tab_id,
        ]
        tab_children = []
        for codes, height in rows:
            row_number += 1
            row_id = f"ROW-lsm-cp-{row_number:02d}"
            width = 12 // len(codes)
            column_ids = []
            for index, code in enumerate(codes, start=1):
                column_id = f"{row_id}-COLUMN-{index}"
                chart_id = f"CHART-{charts[code].id}"
                layout[chart_id] = chart_component(
                    charts[code],
                    charts[code].slice_name.split(" · ", 1)[1],
                    row_id,
                    column_id,
                    parent_path,
                    width,
                    height,
                )
                layout[column_id] = column_component(
                    column_id,
                    row_id,
                    chart_id,
                    width,
                    parent_path,
                )
                column_ids.append(column_id)
            layout[row_id] = row_component(
                row_id,
                column_ids,
                parent_path,
            )
            tab_children.append(row_id)
        layout[tab_id] = tab_component(tab_id, tab_title, tab_children)
    return layout


def native_filter(filter_key, name, column_name, charts, datasets, parents):
    chart_ids = sorted(chart.id for chart in charts.values())
    tab_ids = sorted({TAB_ID_BY_CODE[code] for code in charts})
    return {
        "id": f"NATIVE_FILTER-LSM-CP-{filter_key}",
        "type": "NATIVE_FILTER",
        "name": name,
        "filterType": "filter_select",
        "description": f"LSM campaign-performance filter: {name}.",
        "targets": [
            {
                "datasetId": dataset.id,
                "column": {"name": column_name},
            }
            for dataset in datasets.values()
        ],
        "scope": {"rootPath": ["ROOT_ID"], "excluded": []},
        "controlValues": {
            "enableEmptyFilter": False,
            "defaultToFirstItem": False,
            "creatable": False,
            "multiSelect": True,
            "searchAllOptions": True,
            "inverseSelection": False,
        },
        "defaultDataMask": {
            "extraFormData": {},
            "filterState": {},
            "ownState": {},
        },
        "cascadeParentIds": parents,
        "sortMetric": None,
        "chartsInScope": chart_ids,
        "tabsInScope": tab_ids,
    }


def dashboard_metadata(charts, datasets):
    filters = [
        native_filter(
            filter_key,
            name,
            column_name,
            charts,
            datasets,
            parents,
        )
        for filter_key, (name, column_name, parents)
        in COMMON_FILTER_COLUMNS.items()
    ]
    return {
        "chart_configuration": {
            str(chart.id): {
                "id": chart.id,
                "crossFilters": {"scope": "global"},
            }
            for chart in charts.values()
        },
        "cross_filters_enabled": True,
        "default_filters": "{}",
        "expanded_slices": {},
        "filter_bar_orientation": "HORIZONTAL",
        "native_filter_configuration": filters,
        "refresh_frequency": 0,
        "timed_refresh_immune_slices": [],
    }


def load_dataset(db, dataset_id, expected_name):
    from superset.connectors.sqla.models import SqlaTable

    dataset = db.session.get(SqlaTable, dataset_id)
    if dataset is None:
        raise SystemExit(f"Dataset {dataset_id} does not exist")
    observed = (
        dataset.database_id,
        dataset.schema,
        dataset.table_name,
        bool(dataset.sql and dataset.sql.strip()),
    )
    expected = (DATABASE_ID, SCHEMA, expected_name, False)
    if observed != expected:
        raise SystemExit(
            f"Dataset {dataset_id} boundary changed: {observed!r} != {expected!r}"
        )
    return dataset


def require_dataset_fields(datasets):
    required = {
        "event": (
            {
                "breeding_source_type_name",
                "breeding_source_type_code",
                "event_role",
                "production_classification",
                "workday_date",
                "width_band_axis_label",
                "length_band_axis_label",
            },
            {
                "breeding_source_inspections",
                "larval_positivity_ratio",
                "positive_source_intervention_coverage_ratio",
                "reported_temphos_ml",
                "reported_growth_regulator_grams",
                "size_applicable_inspections",
            },
        ),
        "target": (
            {
                "campaign_observed_workday_flag",
                "district_name",
                "field_team_person_filter_label",
                "governorate_name",
                "operational_supervisor_person_filter_label",
                "planned_workday_name",
                "reporting_status_label",
                "target_org_unit_name",
                "workday_date",
                "workday_name",
            },
            {
                "Daily Locations Reached",
                "breeding_source_inspections",
                "campaign_locations_reached",
                "campaign_locations_reached_ratio",
                "campaign_locations_remaining",
                "campaign_start_locations",
                "daily_locations_reached",
                "field_reporting_coverage_ratio",
                "field_submissions",
                "intervention_recorded_inspections",
                "larval_positive_inspections",
                "larval_positivity_ratio",
                "larval_result_inspections",
                "positive_inspections_with_intervention",
                "positive_source_intervention_coverage_ratio",
                "reported_breeding_sources",
                "reported_growth_regulator_grams",
                "reported_temphos_ml",
            },
        ),
        "intervention": (
            {
                "intervention_type_display_name",
                "workday_name",
            },
            {"intervention_type_selections"},
        ),
    }
    common_columns = {
        "district_name",
        "field_team_person_filter_label",
        "governorate_name",
        "operational_supervisor_person_filter_label",
        "workday_date",
    }
    for key, (columns, metrics) in required.items():
        dataset = datasets[key]
        observed_columns = {
            column.column_name for column in dataset.columns
        }
        observed_metrics = {
            metric.metric_name for metric in dataset.metrics
        }
        missing_columns = sorted(
            (columns | common_columns) - observed_columns
        )
        missing_metrics = sorted(metrics - observed_metrics)
        if missing_columns or missing_metrics:
            raise SystemExit(
                f"Dataset {dataset.id} metadata incomplete: "
                f"columns={missing_columns}|metrics={missing_metrics}"
            )


def digest(value):
    if isinstance(value, str):
        encoded = value.encode()
    else:
        encoded = json.dumps(value, sort_keys=True, default=str).encode()
    return hashlib.sha256(encoded).hexdigest()


def dashboard_state(dashboard):
    return {
        "identity": (
            dashboard.id,
            dashboard.dashboard_title,
            dashboard.slug,
            dashboard.published,
            dashboard.description,
            dashboard.css,
            tuple(sorted(owner.username for owner in dashboard.owners)),
        ),
        "position": digest(dashboard.position_json or ""),
        "metadata": digest(dashboard.json_metadata or ""),
        "slice_ids": tuple(sorted(chart.id for chart in dashboard.slices)),
        "slices": {
            chart.id: (
                chart.slice_name,
                chart.datasource_id,
                chart.datasource_type,
                chart.viz_type,
                digest(chart.params or ""),
                digest(chart.query_context or ""),
                chart.description,
                tuple(sorted(owner.username for owner in chart.owners)),
            )
            for chart in dashboard.slices
        },
    }


def create_chart(db, owners, code, spec):
    from superset.models.slice import Slice

    admin = next(owner for owner in owners if owner.username == "admin")
    display_title, dataset, viz_type, params, description = spec
    stored_title = f"{code} · {display_title}"
    chart = Slice(
        slice_name=stored_title,
        datasource_id=dataset.id,
        datasource_type="table",
        datasource_name=dataset.table_name,
        viz_type=viz_type,
        params="{}",
        description=f"{code}. {description}",
        created_by_fk=admin.id,
        changed_by_fk=admin.id,
    )
    chart.owners = owners
    db.session.add(chart)
    db.session.flush()
    params["slice_id"] = chart.id
    chart.params = json.dumps(params, sort_keys=True)
    chart.query_context = json.dumps(
        query_context(chart, params),
        sort_keys=True,
    )
    chart.changed_on = datetime.utcnow()
    return chart


def validate_chart_queries(app, charts, admin):
    """Execute each stored query context once through Superset's server path."""

    import time

    from flask import g
    from superset.charts.schemas import ChartDataQueryContextSchema
    from superset.commands.chart.data.get_data_command import ChartDataCommand

    with app.test_request_context():
        g.user = admin
        for code, chart in sorted(charts.items()):
            started = time.monotonic()
            context = ChartDataQueryContextSchema().load(
                json.loads(chart.query_context)
            )
            command = ChartDataCommand(context)
            command.validate()
            result = command.run()
            queries = result.get("queries", [])
            errors = [
                query.get("error")
                for query in queries
                if query.get("error")
            ]
            if errors:
                raise SystemExit(
                    f"Saved query failed for {code}: {errors}"
                )
            elapsed_ms = round((time.monotonic() - started) * 1000)
            print(
                f"query_ok|{code}|queries={len(queries)}|"
                f"elapsed_ms={elapsed_ms}"
            )


def main():
    app = create_app()
    with app.app_context():
        from superset import security_manager
        from superset.extensions import db
        from superset.models.dashboard import Dashboard
        from superset.models.slice import Slice

        existing_dashboards = (
            db.session.query(Dashboard)
            .filter(
                (Dashboard.slug == DASHBOARD_SLUG)
                | (Dashboard.dashboard_title == DASHBOARD_TITLE)
            )
            .order_by(Dashboard.id)
            .all()
        )
        if existing_dashboards:
            raise SystemExit(
                "Campaign-performance dashboard already exists; "
                f"refusing replay: {[item.id for item in existing_dashboards]}"
            )

        admin = security_manager.find_user(username="admin")
        adel = security_manager.find_user(username="adel")
        if admin is None:
            raise SystemExit("Required owner admin does not exist")
        owners = [admin]
        if adel is not None:
            owners.append(adel)

        protected = db.session.get(Dashboard, PROTECTED_DASHBOARD_ID)
        if protected is None:
            raise SystemExit("Protected dashboard 194 does not exist")
        before_protected = dashboard_state(protected)

        datasets = {
            key: load_dataset(db, dataset_id, dataset_name)
            for key, (dataset_id, dataset_name) in DATASETS.items()
        }
        require_dataset_fields(datasets)
        specs = chart_specs(datasets)

        titles = [
            f"{code} · {spec[0]}"
            for code, spec in specs.items()
        ]
        existing_titles = (
            db.session.query(Slice.id, Slice.slice_name)
            .filter(Slice.slice_name.in_(titles))
            .order_by(Slice.id)
            .all()
        )
        if existing_titles:
            raise SystemExit(
                "Stable chart title already exists; refusing replay: "
                f"{existing_titles}"
            )

        charts = {
            code: create_chart(db, owners, code, specs[code])
            for code in sorted(specs)
        }
        dashboard = Dashboard(
            dashboard_title=DASHBOARD_TITLE,
            slug=DASHBOARD_SLUG,
            published=False,
            description=(
                "Draft July 2026 LSM campaign-performance dashboard over "
                "field-team target, inspection, and intervention evidence."
            ),
            css="",
            created_by_fk=admin.id,
            changed_by_fk=admin.id,
        )
        dashboard.owners = owners
        db.session.add(dashboard)
        db.session.flush()
        dashboard.slices = [charts[code] for code in sorted(charts)]
        dashboard.position_json = json.dumps(
            dashboard_layout(charts),
            sort_keys=True,
        )
        dashboard.json_metadata = json.dumps(
            dashboard_metadata(charts, datasets),
            sort_keys=True,
        )
        dashboard.changed_on = datetime.utcnow()
        db.session.flush()

        after_protected = dashboard_state(protected)
        if after_protected != before_protected:
            raise SystemExit(
                "Protected dashboard 194 changed in the creation transaction"
            )

        if VALIDATE_QUERIES:
            validate_chart_queries(app, charts, admin)

        if not APPLY:
            created = [
                (
                    code,
                    chart.id,
                    chart.viz_type,
                    chart.datasource_id,
                    chart.slice_name,
                )
                for code, chart in sorted(charts.items())
            ]
            dashboard_id = dashboard.id
            owner_names = ",".join(
                sorted(owner.username for owner in owners)
            )
            db.session.rollback()
            print(
                f"dry_run_ok|dashboard={dashboard_id}|charts={len(created)}|"
                f"owners={owner_names}|protected=unchanged"
            )
            for code, chart_id, viz_type, dataset_id, title in created:
                print(
                    f"would_create|{code}|{chart_id}|{viz_type}|"
                    f"dataset={dataset_id}|{title}"
                )
            return

        db.session.commit()
        print(
            f"created|dashboard={dashboard.id}|slug={dashboard.slug}|"
            f"charts={len(charts)}|published={dashboard.published}|"
            f"owners={','.join(sorted(owner.username for owner in owners))}|"
            "protected=unchanged"
        )
        for code, chart in sorted(charts.items()):
            print(
                f"created_chart|{code}|{chart.id}|{chart.viz_type}|"
                f"dataset={chart.datasource_id}|{chart.slice_name}"
            )


if __name__ == "__main__":
    main()
