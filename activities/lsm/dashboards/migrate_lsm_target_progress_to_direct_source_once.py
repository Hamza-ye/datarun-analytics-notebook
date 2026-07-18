"""Move LSM target progress to its single checked target/workday dataset.

The migration is deliberately bounded:

* eight existing target/progress charts move from dataset 194 to physical
  dataset 201 without changing their presentation;
* three management charts are appended to the existing Team Progress tab;
* dataset 201 is added to the five existing native-filter targets;
* all existing layout components, chart settings, owners, horizontal filter
  orientation, scopes, defaults, and the manual Raw Data tab are preserved.

The script is a dry run unless ``LSM_TARGET_PROGRESS_REBASE_APPLY=1`` is set.
Exact live fingerprints are preconditions; this is not a dashboard replayer.
"""

import hashlib
import json
import os
from copy import deepcopy
from datetime import datetime

from superset.app import create_app


DATABASE_ID = 1
SCHEMA = "lsm_work"
DATASET_ID = 201
DATASET_NAME = "lsm_village_workday_status"
DASHBOARD_ID = 194
DASHBOARD_TITLE = "LSM July 2026 - Daily Operations"
DASHBOARD_SLUG = "lsm-july-2026-daily-operations"
TARGET_TAB_ID = "TAB-lsm-team-progress"
TARGET_TAB_TITLE = "Team Progress"
APPLY = os.environ.get("LSM_TARGET_PROGRESS_REBASE_APPLY") == "1"

EXPECTED_POSITION_SHA256 = (
    "f44c4713dced9289a81dc31db29ed5e281fe21fa8a323b0a25b0e1bbad870ee1"
)
EXPECTED_METADATA_SHA256 = (
    "fdb001ce56b7c8f5523b402814b969b536fe91a02ff0619763f3c037ffec8617"
)

CHARTS = {
    635: {
        "title": "Campaign Locations Reached (%)",
        "viz_type": "big_number",
        "metric_key": "metric",
        "metric": "campaign_locations_reached_ratio",
        "params_sha256": "46d0cc5a11b6000900c7de4080a8cf20358c7c9ed40bcc3c4d395ac89924029c",
        "query_context_sha256": "726792ebdff9fcb8af6f4e4e66b9f762222cdceace5baaa0575bb19f1d0ff0f1",
    },
    636: {
        "title": "Campaign Locations Reached",
        "viz_type": "big_number",
        "metric_key": "metric",
        "metric": "campaign_locations_reached",
        "params_sha256": "e7678364e5255cebeba2284b7dd6a39f9474b2a7610a4421574a43b5581dce24",
        "query_context_sha256": "c2923bf40ee8ebc7ae04d56aaf1eeb6eaff554893ca831ce13623eb0d0c21763",
    },
    637: {
        "title": "Latest Workday Locations Reached",
        "viz_type": "big_number",
        "metric_key": "metric",
        "metric": "daily_locations_reached",
        "params_sha256": "e6c72cddc52aad7439b240ba7528096435e40922cdb8310ba740506752c27066",
        "query_context_sha256": "fbb1ab9b12121d43c07769407e1881973ae5ae5cfb399d77691d64343b00ccf3",
    },
    638: {
        "title": "Field Team Reporting Coverage",
        "viz_type": "big_number",
        "metric_key": "metric",
        "metric": "field_reporting_coverage_ratio",
        "params_sha256": "b04f486959cb80471adce1baf83e395d6a3467868684408206946b6a1767e469",
        "query_context_sha256": "4fdf38605f2e0a2fdf1c0a12c6aa029369f4ae8a00bfe12a3bba925ba778b21b",
    },
    641: {
        "title": "Daily Locations Reached And Campaign Progress",
        "viz_type": "mixed_timeseries",
        "metric_key": "mixed",
        "metrics": ["daily_locations_reached"],
        "metrics_b": ["campaign_locations_reached_ratio"],
        "params_sha256": "8e91812bfb9b33845869fedc2797f4f9028bebaab4d4976a9e509ee02f91c916",
        "query_context_sha256": "b5976d31a07c0f7266dd506ed9217562cfe688b1ec2cecd47b6575e4406c6c50",
    },
    642: {
        "title": "Locations Reached By Team And Workday",
        "viz_type": "heatmap_v2",
        "metric_key": "metric",
        "metric": "Daily Locations Reached",
        "params_sha256": "4a57ff059f3b854ab6d233546050be8cac990b2c6c0ff3cfbc85af3b00c62755",
        "query_context_sha256": "1ddf61814a8adcee3cf88b38df74f8527923a98742d09d7200351e2d1aee0046",
    },
    664: {
        "title": "Campaign Start Locations",
        "viz_type": "big_number",
        "metric_key": "metric",
        "metric": "campaign_start_locations",
        "params_sha256": "0059dd6fcb5d8bccf8818aefc6e92e419d9c89dce2f5d3cd1b7a3a0bc156acf4",
        "query_context_sha256": "5426bc3ea013b26ce37857c016848e6fdad9a1fd6673f871aad8e6615319fe41",
    },
    665: {
        "title": "Campaign Locations Remaining",
        "viz_type": "big_number",
        "metric_key": "metric",
        "metric": "campaign_locations_remaining",
        "params_sha256": "e2a4229ee155cdd4ecba87f8c2c29c315ce66e607d7027cb594f5e6dbe0b1e47",
        "query_context_sha256": "a6a1d3134b4f8467c3337b6ab301a45372d897bd177ccbcea4167471f055ed27",
    },
}

NEW_CHARTS = {
    "TP02": {
        "title": "Target Reporting Status By Workday",
        "viz_type": "echarts_timeseries_bar",
        "description": (
            "Target locations by accepted reporting status and Workday. "
            "Unreported targets remain visible; this is not a pace grade."
        ),
        "height": 40,
    },
    "TP03": {
        "title": "Planned And Actual Workdays",
        "viz_type": "heatmap_v2",
        "description": (
            "Locations with accepted field reporting by assignment-planned "
            "Workday and team-selected actual Workday; descriptive only."
        ),
        "height": 48,
    },
    "TP04": {
        "title": "Target Reporting And Field Results",
        "viz_type": "table",
        "description": (
            "Target/workday drill and export with zero-report status, planned "
            "and actual Workdays, and field results."
        ),
        "height": 64,
    },
}

EXPECTED_FILTER_TARGETS = {
    "Governorate": {
        (191, "governorate_name"),
        (194, "governorate_name"),
        (200, "governorate_name"),
        (202, "governorate_name"),
    },
    "District": {
        (191, "district_name"),
        (194, "district_name"),
        (200, "district_name"),
        (202, "district_name"),
    },
    "Operational Supervisor": {
        (185, "operational_supervisor_person_filter_label"),
        (200, "operational_supervisor_person_filter_label"),
        (202, "operational_supervisor_person_filter_label"),
    },
    "Team": {
        (185, "field_team_person_filter_label"),
        (187, "field_team_person_filter_label"),
        (188, "field_team_person_filter_label"),
        (194, "field_team_person_filter_label"),
        (200, "field_team_person_filter_label"),
        (202, "field_team_person_filter_label"),
    },
    "Workday": {
        (185, "workday_date"),
        (187, "workday_date"),
        (188, "workday_date"),
        (190, "workday_date"),
        (194, "workday_date"),
        (200, "workday_date"),
        (202, "workday_date"),
    },
}

FILTER_COLUMN = {
    "Governorate": "governorate_name",
    "District": "district_name",
    "Operational Supervisor": (
        "operational_supervisor_person_filter_label"
    ),
    "Team": "field_team_person_filter_label",
    "Workday": "workday_date",
}


def digest(value):
    return hashlib.sha256((value or "").encode()).hexdigest()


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
    query["orderby"] = [[metric_label(metrics[0]), False]]
    query["post_processing"] = pivot_steps([x_axis], groupby, metrics)
    query["series_columns"] = groupby
    query["time_offsets"] = []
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
        params.get("row_limit", 500),
    )
    query["post_processing"] = []
    query["time_offsets"] = []
    return query


def chart_queries(params):
    if params["viz_type"] == "big_number":
        return [big_number_query(params)]
    if params["viz_type"] == "mixed_timeseries":
        return [
            timeseries_query(params),
            timeseries_query(
                params,
                metrics_key="metrics_b",
                groupby_key="groupby_b",
                filters_key="adhoc_filters_b",
            ),
        ]
    if params["viz_type"] == "heatmap_v2":
        return [heatmap_query(params)]
    if params["viz_type"] == "echarts_timeseries_bar":
        return [timeseries_query(params)]
    if params["viz_type"] == "table":
        return [table_query(params)]
    raise SystemExit(f"Unsupported chart type {params['viz_type']}")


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


def migrated_params(spec, old_params):
    result = deepcopy(old_params)
    result["datasource"] = f"{DATASET_ID}__table"
    if spec["metric_key"] == "mixed":
        result["metrics"] = spec["metrics"]
        result["metrics_b"] = spec["metrics_b"]
    else:
        result[spec["metric_key"]] = spec["metric"]
    return result


def require_presentation_preserved(spec, old_params, new_params):
    allowed = {"datasource", "metric", "metrics", "metrics_b"}
    if {
        key: value
        for key, value in old_params.items()
        if key not in allowed
    } != {
        key: value
        for key, value in new_params.items()
        if key not in allowed
    }:
        raise SystemExit(
            f"Chart {spec['title']} presentation changed unexpectedly"
        )


def new_chart_params(code):
    if code == "TP02":
        return {
            "datasource": f"{DATASET_ID}__table",
            "viz_type": "echarts_timeseries_bar",
            "adhoc_filters": [temporal_filter("workday_date")],
            "emit_filter": True,
            "x_axis": "workday_date",
            "granularity_sqla": "workday_date",
            "time_grain_sqla": "P1D",
            "x_axis_time_format": "smart_date",
            "groupby": ["reporting_status_label"],
            "metrics": ["campaign_start_locations"],
            "orientation": "vertical",
            "show_legend": True,
            "legendOrientation": "top",
            "stack": "Stack",
            "truncate_metric": True,
            "y_axis_format": "SMART_NUMBER",
            "row_limit": 10000,
        }
    if code == "TP03":
        return {
            "datasource": f"{DATASET_ID}__table",
            "viz_type": "heatmap_v2",
            "adhoc_filters": [],
            "emit_filter": True,
            "x_axis": "workday_name",
            "groupby": "planned_workday_name",
            "metric": "Daily Locations Reached",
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
            "row_limit": 10000,
        }
    if code == "TP04":
        return {
            "datasource": f"{DATASET_ID}__table",
            "viz_type": "table",
            "adhoc_filters": [temporal_filter("workday_date")],
            "allow_rearrange_columns": True,
            "emit_filter": True,
            "groupby": [
                "operational_supervisor_person_filter_label",
                "field_team_person_filter_label",
                "target_org_unit_name",
                "planned_workday_name",
                "workday_name",
                "reporting_status_label",
            ],
            "include_search": True,
            "metrics": [
                "field_submissions",
                "reported_breeding_sources",
                "breeding_source_inspections",
                "larval_positive_inspections",
                "larval_positivity_ratio",
                "intervention_recorded_inspections",
            ],
            "order_desc": True,
            "query_mode": "aggregate",
            "row_limit": 5000,
            "server_pagination": False,
            "show_cell_bars": False,
            "show_totals": False,
            "table_timestamp_format": "%Y-%m-%d %H:%M:%S",
        }
    raise SystemExit(f"Unknown new chart code {code}")


def target_pairs(native_filter):
    return {
        (int(target["datasetId"]), target["column"]["name"])
        for target in native_filter.get("targets", [])
    }


def patch_metadata(metadata, new_chart_ids):
    result = deepcopy(metadata)
    filters = result.get("native_filter_configuration", [])
    by_name = {item.get("name"): item for item in filters}
    if set(by_name) != set(EXPECTED_FILTER_TARGETS):
        raise SystemExit("Native filter inventory changed")

    for name, expected in EXPECTED_FILTER_TARGETS.items():
        native_filter = by_name[name]
        if target_pairs(native_filter) != expected:
            raise SystemExit(f"Native filter targets changed: {name}")
        before_preserved = (
            deepcopy(native_filter.get("tabsInScope", [])),
            deepcopy(native_filter.get("cascadeParentIds", [])),
            deepcopy(native_filter.get("defaultDataMask", {})),
        )
        prototype = deepcopy(native_filter["targets"][0])
        target = deepcopy(prototype)
        target["datasetId"] = DATASET_ID
        target.setdefault("column", {})["name"] = FILTER_COLUMN[name]
        native_filter["targets"] = [
            *native_filter.get("targets", []),
            target,
        ]
        native_filter["chartsInScope"] = sorted(
            {
                *native_filter.get("chartsInScope", []),
                *new_chart_ids,
            }
        )
        after_preserved = (
            native_filter.get("tabsInScope", []),
            native_filter.get("cascadeParentIds", []),
            native_filter.get("defaultDataMask", {}),
        )
        if before_preserved != after_preserved:
            raise SystemExit(f"Native filter semantics changed: {name}")

    configuration = result.setdefault("chart_configuration", {})
    for chart_id in new_chart_ids:
        if str(chart_id) in configuration:
            raise SystemExit(
                f"New chart {chart_id} already has dashboard configuration"
            )
        configuration[str(chart_id)] = {
            "id": chart_id,
            "crossFilters": {"scope": "global"},
        }
    return result


def append_chart_row(layout, chart, code, height):
    row_id = f"ROW-lsm-target-progress-{code.lower()}"
    column_id = f"{row_id}-COLUMN-1"
    chart_id = f"CHART-{chart.id}"
    if any(item in layout for item in (row_id, column_id, chart_id)):
        raise SystemExit(f"Layout component already exists for {code}")
    tab = layout[TARGET_TAB_ID]
    tab_path = [*tab.get("parents", []), TARGET_TAB_ID]
    layout[chart_id] = {
        "children": [],
        "id": chart_id,
        "meta": {
            "chartId": chart.id,
            "height": height,
            "sliceName": chart.slice_name,
            "uuid": str(chart.uuid),
            "width": 12,
        },
        "parents": [*tab_path, row_id, column_id],
        "type": "CHART",
    }
    layout[column_id] = {
        "children": [chart_id],
        "id": column_id,
        "meta": {
            "background": "BACKGROUND_TRANSPARENT",
            "width": 12,
        },
        "parents": [*tab_path, row_id],
        "type": "COLUMN",
    }
    layout[row_id] = {
        "children": [column_id],
        "id": row_id,
        "meta": {"background": "BACKGROUND_TRANSPARENT"},
        "parents": tab_path,
        "type": "ROW",
    }
    tab["children"] = [*tab.get("children", []), row_id]


def layout_chart_ids(layout):
    return {
        int(component["meta"]["chartId"])
        for component in layout.values()
        if isinstance(component, dict)
        and component.get("type") == "CHART"
    }


app = create_app()

with app.app_context():
    from superset import security_manager
    from superset.connectors.sqla.models import SqlaTable
    from superset.extensions import db
    from superset.models.dashboard import Dashboard
    from superset.models.slice import Slice

    admin = security_manager.find_user(username="admin")
    dashboard = db.session.get(Dashboard, DASHBOARD_ID)
    dataset = db.session.get(SqlaTable, DATASET_ID)
    if admin is None or dashboard is None or dataset is None:
        raise SystemExit("Required Superset boundary is missing")
    if (
        dashboard.dashboard_title != DASHBOARD_TITLE
        or dashboard.slug != DASHBOARD_SLUG
    ):
        raise SystemExit("Dashboard identity changed")
    if digest(dashboard.position_json) != EXPECTED_POSITION_SHA256:
        raise SystemExit("Dashboard layout changed; refusing migration")
    if digest(dashboard.json_metadata) != EXPECTED_METADATA_SHA256:
        raise SystemExit("Dashboard metadata changed; refusing migration")
    if (
        dataset.database_id,
        dataset.schema,
        dataset.table_name,
        bool(dataset.sql and dataset.sql.strip()),
    ) != (DATABASE_ID, SCHEMA, DATASET_NAME, False):
        raise SystemExit("Target dataset boundary changed")

    required_metrics = {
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
        "latest_field_submission_time",
        "reported_breeding_sources",
    }
    observed_metrics = {
        metric.metric_name for metric in dataset.metrics
    }
    if not required_metrics.issubset(observed_metrics):
        raise SystemExit(
            "Target dataset is missing metrics: "
            f"{sorted(required_metrics - observed_metrics)}"
        )
    required_columns = {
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
    }
    observed_columns = {
        column.column_name for column in dataset.columns
    }
    if not required_columns.issubset(observed_columns):
        raise SystemExit(
            "Target dataset is missing columns: "
            f"{sorted(required_columns - observed_columns)}"
        )

    if TARGET_TAB_ID not in json.loads(dashboard.position_json):
        raise SystemExit("Team Progress tab is missing")
    if (
        json.loads(dashboard.position_json)[TARGET_TAB_ID]
        .get("meta", {})
        .get("text")
        != TARGET_TAB_TITLE
    ):
        raise SystemExit("Team Progress tab title changed")

    before_slice_ids = {chart.id for chart in dashboard.slices}
    before_chart_state = {
        chart.id: (
            chart.slice_name,
            chart.datasource_id,
            chart.datasource_type,
            chart.viz_type,
            chart.params,
            chart.query_context,
            chart.description,
            tuple(sorted(owner.username for owner in chart.owners)),
        )
        for chart in dashboard.slices
    }
    before_layout = json.loads(dashboard.position_json)
    if layout_chart_ids(before_layout) != before_slice_ids:
        raise SystemExit("Dashboard slice/layout inventory differs")
    if len(before_slice_ids) != 38:
        raise SystemExit("Dashboard chart inventory changed")

    for title in (item["title"] for item in NEW_CHARTS.values()):
        if db.session.query(Slice).filter(Slice.slice_name == title).count():
            raise SystemExit(
                f"New chart title already exists: {title}"
            )

    for chart_id, spec in CHARTS.items():
        chart = db.session.get(Slice, chart_id)
        if chart is None:
            raise SystemExit(f"Chart {chart_id} is missing")
        observed = (
            chart.slice_name,
            chart.datasource_id,
            chart.datasource_type,
            chart.viz_type,
        )
        expected = (
            spec["title"],
            194,
            "table",
            spec["viz_type"],
        )
        if observed != expected:
            raise SystemExit(
                f"Chart {chart_id} boundary changed: {observed!r}"
            )
        if digest(chart.params) != spec["params_sha256"]:
            raise SystemExit(f"Chart {chart_id} params changed")
        if (
            digest(chart.query_context)
            != spec["query_context_sha256"]
        ):
            raise SystemExit(f"Chart {chart_id} query context changed")
        old_params = json.loads(chart.params)
        new_params = migrated_params(spec, old_params)
        require_presentation_preserved(spec, old_params, new_params)
        chart.datasource_id = DATASET_ID
        chart.datasource_name = DATASET_NAME
        chart.params = json.dumps(new_params, sort_keys=True)
        chart.query_context = json.dumps(
            query_context(chart, new_params),
            sort_keys=True,
        )
        chart.changed_by_fk = admin.id
        chart.changed_on = datetime.utcnow()

    new_charts = {}
    for code, spec in NEW_CHARTS.items():
        chart = Slice(
            slice_name=spec["title"],
            datasource_id=DATASET_ID,
            datasource_type="table",
            datasource_name=DATASET_NAME,
            viz_type=spec["viz_type"],
            params="{}",
            description=f"{code}. {spec['description']}",
            created_by_fk=admin.id,
            changed_by_fk=admin.id,
        )
        chart.owners = [admin]
        db.session.add(chart)
        db.session.flush()
        params = new_chart_params(code)
        params["slice_id"] = chart.id
        chart.params = json.dumps(params, sort_keys=True)
        chart.query_context = json.dumps(
            query_context(chart, params),
            sort_keys=True,
        )
        chart.changed_on = datetime.utcnow()
        new_charts[code] = chart

    layout = deepcopy(before_layout)
    old_target_tab_children = deepcopy(
        layout[TARGET_TAB_ID].get("children", [])
    )
    for code, chart in new_charts.items():
        append_chart_row(
            layout,
            chart,
            code,
            NEW_CHARTS[code]["height"],
        )
    if (
        layout[TARGET_TAB_ID].get("children", [])[
            : len(old_target_tab_children)
        ]
        != old_target_tab_children
    ):
        raise SystemExit("Existing Team Progress layout order changed")

    metadata = patch_metadata(
        json.loads(dashboard.json_metadata),
        {chart.id for chart in new_charts.values()},
    )
    dashboard.position_json = json.dumps(layout, sort_keys=True)
    dashboard.json_metadata = json.dumps(metadata, sort_keys=True)
    dashboard.slices = [
        *dashboard.slices,
        *new_charts.values(),
    ]
    dashboard.changed_by_fk = admin.id
    dashboard.changed_on = datetime.utcnow()
    db.session.flush()

    allowed_existing_changes = set(CHARTS)
    for chart in dashboard.slices:
        if chart.id not in before_chart_state:
            continue
        current = (
            chart.slice_name,
            chart.datasource_id,
            chart.datasource_type,
            chart.viz_type,
            chart.params,
            chart.query_context,
            chart.description,
            tuple(sorted(owner.username for owner in chart.owners)),
        )
        if (
            chart.id not in allowed_existing_changes
            and current != before_chart_state[chart.id]
        ):
            raise SystemExit(
                f"Unrelated existing chart {chart.id} changed"
            )

    expected_after_ids = {
        *before_slice_ids,
        *(chart.id for chart in new_charts.values()),
    }
    if layout_chart_ids(layout) != expected_after_ids:
        raise SystemExit("Dashboard layout chart inventory is incomplete")

    if not APPLY:
        created = {
            code: chart.id for code, chart in new_charts.items()
        }
        db.session.rollback()
        print(
            "dry_run_ok|dashboard=194|rebased_charts=8|"
            f"new_charts={json.dumps(created, sort_keys=True)}|"
            "dataset=201|layout=append_only|"
            "filter_orientation_and_existing_scope=preserved"
        )
        raise SystemExit(0)

    db.session.commit()
    print(
        "migrated|dashboard=194|rebased_charts=8|"
        f"new_charts={json.dumps({code: chart.id for code, chart in new_charts.items()}, sort_keys=True)}|"
        "dataset=201|layout=append_only|"
        "filter_orientation_and_existing_scope=preserved"
    )
