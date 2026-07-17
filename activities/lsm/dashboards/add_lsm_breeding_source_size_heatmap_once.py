"""Add the bounded LSM breeding-source size heatmap exactly once.

Default execution is read-only inspection. Set ``LSM_SIZE_HEATMAP_APPLY=1`` to
create one virtual dataset, one native heatmap, and append one row to the
existing breeding-source tab. The apply path reads and patches the current live
dashboard state; it is not a full-dashboard desired-state replayer.
"""

import hashlib
import json
import os
from copy import deepcopy
from datetime import datetime

from superset.app import create_app


DATABASE_ID = 1
SCHEMA = "lsm_work"
DATASET_NAME = "lsm_breeding_source_size_detail"
DATASET_SQL = (
    "SELECT * FROM "
    "lsm_work.lsm_breeding_source_size_detail_dashboard"
)
CHART_TITLE = "Breeding Sources By Length And Width"
CHART_CODE = "FR11"
CHART_TYPE = "heatmap_v2"
DASHBOARD_ID = 194
DASHBOARD_TITLE = "LSM July 2026 - Daily Operations"
TARGET_TAB_ID = "TAB-lsm-field-risk-response"
TARGET_TAB_TITLE = "Breeding Sources And Field Interventions"
ROW_ID = "ROW-lsm-breeding-source-size"
COLUMN_ID = f"{ROW_ID}-COLUMN-1"
APPLY = os.environ.get("LSM_SIZE_HEATMAP_APPLY") == "1"

EXPECTED_FILTER_ORDER = [
    "Governorate",
    "District",
    "Operational Supervisor",
    "Team",
    "Workday",
]
FILTER_COLUMNS = {
    "Governorate": "governorate_name",
    "District": "district_name",
    "Operational Supervisor": (
        "operational_supervisor_person_filter_label"
    ),
    "Team": "field_team_person_filter_label",
    "Workday": "workday_date",
}

COLUMN_METADATA = {
    "breeding_source_size_detail_key": (
        "Breeding-Source Inspection Key",
        "Stable key for one size-applicable production breeding-source inspection.",
    ),
    "workday_date": (
        "Workday",
        "Campaign workday date derived from the selected workday and activity start date.",
    ),
    "governorate_name": (
        "Governorate",
        "Governorate of the submitted target location.",
    ),
    "district_name": (
        "District",
        "District of the submitted target location.",
    ),
    "operational_supervisor_person_filter_label": (
        "Operational Supervisor",
        "Current operational supervisor display label used by the shared dashboard filter.",
    ),
    "field_team_person_filter_label": (
        "Team",
        "Submitting field-team display label used by the shared dashboard filter.",
    ),
    "length_band_code": (
        "Length Band Code",
        "Source option code for the submitted breeding-source length band.",
    ),
    "length_band_name": (
        "Length Band",
        "Readable submitted breeding-source length band; not an exact measurement.",
    ),
    "length_band_axis_label": (
        "Length Band",
        "Operationally ordered length-band label used by the size heatmap.",
    ),
    "width_band_code": (
        "Width Band Code",
        "Source option code for the submitted breeding-source width band.",
    ),
    "width_band_name": (
        "Width Band",
        "Readable submitted breeding-source width band; not an exact measurement.",
    ),
    "width_band_axis_label": (
        "Width Band",
        "Operationally ordered width-band label used by the size heatmap.",
    ),
    "depth_band_code": (
        "Depth Band Code",
        "Source option code for the submitted breeding-source depth band.",
    ),
    "depth_band_name": (
        "Depth Band",
        "Readable submitted breeding-source depth band; not an exact measurement.",
    ),
    "inspected_detail_count": (
        "Breeding-Source Inspection",
        "Additive value of one for this production breeding-source inspection.",
    ),
    "size_band_status": (
        "Size Band Status",
        "Whether the applicable length, width, and depth bands resolved completely.",
    ),
    "metric_quality_status": (
        "Metric Quality Status",
        "Serving-row quality status; warnings remain diagnostic and do not redefine the inspection.",
    ),
}


def digest(value):
    return hashlib.sha256((value or "").encode()).hexdigest()


def orientation_values(value, path=""):
    found = {}
    if isinstance(value, dict):
        for key, item in value.items():
            child_path = f"{path}.{key}" if path else key
            if "orientation" in key.lower():
                found[child_path] = item
            found.update(orientation_values(item, child_path))
    elif isinstance(value, list):
        for index, item in enumerate(value):
            found.update(orientation_values(item, f"{path}[{index}]"))
    return found


def descendants(layout, component_id):
    found = []
    pending = list(layout[component_id].get("children", []))
    while pending:
        child_id = pending.pop()
        found.append(child_id)
        pending.extend(layout.get(child_id, {}).get("children", []))
    return found


def chart_ids(layout):
    return {
        int(component["meta"]["chartId"])
        for component in layout.values()
        if isinstance(component, dict)
        and component.get("type") == "CHART"
    }


def chart_ids_under(layout, component_id):
    return {
        int(layout[item_id]["meta"]["chartId"])
        for item_id in descendants(layout, component_id)
        if layout.get(item_id, {}).get("type") == "CHART"
    }


def label_for(column_name):
    if column_name in COLUMN_METADATA:
        return COLUMN_METADATA[column_name][0]
    acronyms = {"id": "ID", "json": "JSON", "ml": "mL", "uid": "UID"}
    return " ".join(
        acronyms.get(part, part.capitalize())
        for part in column_name.split("_")
    )


def describe(column_name):
    if column_name in COLUMN_METADATA:
        return COLUMN_METADATA[column_name][1]
    return (
        f"{label_for(column_name)} at one size-applicable production "
        "breeding-source inspection grain."
    )


def axis_column(name):
    return {
        "columnType": "BASE_AXIS",
        "sqlExpression": name,
        "label": name,
        "expressionType": "SQL",
        "isColumnReference": True,
    }


def heatmap_params(dataset_id):
    return {
        "datasource": f"{dataset_id}__table",
        "viz_type": CHART_TYPE,
        "adhoc_filters": [],
        "row_limit": 10000,
        "emit_filter": False,
        "x_axis": "width_band_axis_label",
        "groupby": "length_band_axis_label",
        "metric": "breeding_source_inspections",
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


def query_context(chart, params):
    metric = params["metric"]
    query = {
        "filters": [],
        "extras": {"having": "", "where": ""},
        "applied_time_extras": {},
        "columns": [
            axis_column(params["x_axis"]),
            params["groupby"],
        ],
        "metrics": [metric],
        "annotation_layers": [],
        "series_limit": 0,
        "group_others_when_limit_reached": False,
        "order_desc": True,
        "url_params": {},
        "custom_params": {},
        "custom_form_data": {},
        "row_limit": params["row_limit"],
        "orderby": [[params["groupby"], False]],
        "post_processing": [
            {"operation": "rank", "options": {"metric": metric}}
        ],
    }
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
        "queries": [query],
        "form_data": form_data,
        "result_format": "json",
        "result_type": "full",
    }


def append_chart(layout, chart):
    if any(item in layout for item in (ROW_ID, COLUMN_ID, f"CHART-{chart.id}")):
        raise SystemExit("Size-heatmap layout component already exists")
    tab = layout[TARGET_TAB_ID]
    tab_path = [*tab.get("parents", []), TARGET_TAB_ID]
    chart_component_id = f"CHART-{chart.id}"
    layout[chart_component_id] = {
        "children": [],
        "id": chart_component_id,
        "meta": {
            "chartId": chart.id,
            "height": 48,
            "sliceName": chart.slice_name,
            "uuid": str(chart.uuid),
            "width": 12,
        },
        "parents": [*tab_path, ROW_ID, COLUMN_ID],
        "type": "CHART",
    }
    layout[COLUMN_ID] = {
        "children": [chart_component_id],
        "id": COLUMN_ID,
        "meta": {
            "background": "BACKGROUND_TRANSPARENT",
            "width": 12,
        },
        "parents": [*tab_path, ROW_ID],
        "type": "COLUMN",
    }
    layout[ROW_ID] = {
        "children": [COLUMN_ID],
        "id": ROW_ID,
        "meta": {"background": "BACKGROUND_TRANSPARENT"},
        "parents": tab_path,
        "type": "ROW",
    }
    tab["children"] = [*tab.get("children", []), ROW_ID]


app = create_app()

with app.app_context():
    from superset import db, security_manager
    from superset.connectors.sqla.models import (
        SqlaTable,
        SqlMetric,
    )
    from superset.models.dashboard import Dashboard
    from superset.models.slice import Slice

    admin = security_manager.find_user(username="admin")
    dashboard = db.session.get(Dashboard, DASHBOARD_ID)
    if admin is None:
        raise SystemExit("Superset admin user is missing")
    if dashboard is None or dashboard.dashboard_title != DASHBOARD_TITLE:
        raise SystemExit("Target LSM dashboard boundary changed")

    before_position_json = dashboard.position_json
    before_metadata_json = dashboard.json_metadata
    before_layout = json.loads(before_position_json or "{}")
    before_metadata = json.loads(before_metadata_json or "{}")
    before_chart_ids = chart_ids(before_layout)
    before_slice_ids = {chart.id for chart in dashboard.slices}
    before_old_chart_state = {
        existing.id: (
            existing.params,
            existing.query_context,
            existing.slice_name,
            existing.viz_type,
            existing.datasource_id,
        )
        for existing in dashboard.slices
    }
    if before_chart_ids != before_slice_ids:
        raise SystemExit("Dashboard slice/layout inventory differs")
    expected_chart_counts = {38} if APPLY else {38, 39}
    if len(before_chart_ids) not in expected_chart_counts:
        raise SystemExit(
            "Unexpected dashboard chart count: "
            f"{len(before_chart_ids)} not in {sorted(expected_chart_counts)}"
        )
    if TARGET_TAB_ID not in before_layout:
        raise SystemExit("Breeding-source dashboard tab is missing")
    if (
        before_layout[TARGET_TAB_ID].get("meta", {}).get("text")
        != TARGET_TAB_TITLE
    ):
        raise SystemExit("Breeding-source dashboard tab title changed")
    before_target_tab_chart_ids = chart_ids_under(
        before_layout, TARGET_TAB_ID
    )

    filters = before_metadata.get("native_filter_configuration", [])
    if [item.get("name") for item in filters] != EXPECTED_FILTER_ORDER:
        raise SystemExit("Native-filter inventory or order changed")
    orientation = orientation_values(before_metadata)

    dataset_matches = (
        db.session.query(SqlaTable)
        .filter(
            SqlaTable.database_id == DATABASE_ID,
            SqlaTable.schema == SCHEMA,
            SqlaTable.table_name == DATASET_NAME,
        )
        .order_by(SqlaTable.id)
        .all()
    )
    chart_matches = (
        db.session.query(Slice)
        .filter(Slice.slice_name == CHART_TITLE)
        .order_by(Slice.id)
        .all()
    )

    if not APPLY:
        filter_targets = {
            item["name"]: sorted(
                (
                    int(target["datasetId"]),
                    target["column"]["name"],
                )
                for target in item.get("targets", [])
            )
            for item in filters
        }
        filter_scope_counts = {
            item["name"]: {
                "charts": sorted(item.get("chartsInScope", [])),
                "tabs": sorted(item.get("tabsInScope", [])),
            }
            for item in filters
        }
        db.session.rollback()
        print(
            "inspect_ok|"
            f"dashboard={dashboard.id}|charts={len(before_chart_ids)}|"
            f"target_tab_charts={len(before_target_tab_chart_ids)}|"
            f"filters={len(filters)}|"
            f"orientation={json.dumps(orientation, sort_keys=True)}|"
            f"filter_targets={json.dumps(filter_targets, sort_keys=True)}|"
            f"filter_scopes={json.dumps(filter_scope_counts, sort_keys=True)}|"
            f"dataset_matches={[item.id for item in dataset_matches]}|"
            f"chart_matches={[item.id for item in chart_matches]}|"
            f"position_sha256={digest(before_position_json)}|"
            f"metadata_sha256={digest(before_metadata_json)}"
        )
        raise SystemExit(0)

    if dataset_matches or chart_matches:
        raise SystemExit(
            "Size dataset/chart already exists; refusing one-time replay"
        )

    dataset = SqlaTable(
        database_id=DATABASE_ID,
        schema=SCHEMA,
        table_name=DATASET_NAME,
        created_by_fk=admin.id,
        changed_by_fk=admin.id,
    )
    dataset.sql = DATASET_SQL
    dataset.description = (
        "One production breeding-source inspection with categorical length, "
        "width, and depth for source types where those questions apply. "
        "It does not calculate area, volume, estimated size, or a large-source "
        "classification."
    )
    dataset.is_sqllab_view = False
    dataset.owners = [admin]
    db.session.add(dataset)
    db.session.flush()
    dataset.fetch_metadata()
    dataset.main_dttm_col = "workday_date"

    required_columns = {
        "workday_date",
        "governorate_name",
        "district_name",
        "operational_supervisor_person_filter_label",
        "field_team_person_filter_label",
        "length_band_axis_label",
        "width_band_axis_label",
        "inspected_detail_count",
    }
    observed_columns = {item.column_name for item in dataset.columns}
    if not required_columns <= observed_columns:
        raise SystemExit(
            "Size dataset metadata is incomplete: "
            f"{sorted(required_columns - observed_columns)}"
        )
    for column in dataset.columns:
        column.verbose_name = label_for(column.column_name)
        column.description = describe(column.column_name)
        column.is_dttm = column.column_name == "workday_date"

    metric = SqlMetric(
        metric_name="breeding_source_inspections",
        table_id=dataset.id,
    )
    metric.expression = "SUM(inspected_detail_count)"
    metric.description = (
        "Size-applicable production breeding-source inspection records "
        "in the displayed scope."
    )
    metric.d3format = ""
    db.session.add(metric)
    db.session.flush()

    chart = Slice(
        slice_name=CHART_TITLE,
        datasource_id=dataset.id,
        datasource_type="table",
        datasource_name=dataset.table_name,
        viz_type=CHART_TYPE,
        params="{}",
        description=(
            f"{CHART_CODE}. Production breeding-source inspections by "
            "submitted categorical length and width bands; no area or "
            "large-source classification."
        ),
        created_by_fk=admin.id,
        changed_by_fk=admin.id,
    )
    chart.owners = [admin]
    db.session.add(chart)
    db.session.flush()
    params = heatmap_params(dataset.id)
    params["slice_id"] = chart.id
    chart.params = json.dumps(params, sort_keys=True)
    chart.query_context = json.dumps(
        query_context(chart, params), sort_keys=True
    )
    chart.changed_on = datetime.utcnow()

    layout = deepcopy(before_layout)
    append_chart(layout, chart)
    metadata = deepcopy(before_metadata)
    metadata_filters = metadata["native_filter_configuration"]
    for native_filter in metadata_filters:
        filter_name = native_filter["name"]
        column_name = FILTER_COLUMNS[filter_name]
        if any(
            int(target["datasetId"]) == dataset.id
            for target in native_filter.get("targets", [])
        ):
            raise SystemExit(
                f"New dataset already targets filter {filter_name}"
            )
        native_filter["targets"] = [
            *native_filter.get("targets", []),
            {
                "datasetId": dataset.id,
                "column": {"name": column_name},
            },
        ]
        native_filter["chartsInScope"] = sorted(
            {
                *native_filter.get("chartsInScope", []),
                chart.id,
            }
        )
        native_filter["tabsInScope"] = sorted(
            {
                *native_filter.get("tabsInScope", []),
                TARGET_TAB_ID,
            }
        )

    if orientation_values(metadata) != orientation:
        raise SystemExit("Filter-panel orientation changed during patch")
    if metadata.get("chart_configuration") != before_metadata.get(
        "chart_configuration"
    ):
        raise SystemExit("Existing cross-filter configuration changed")

    dashboard.position_json = json.dumps(layout, sort_keys=True)
    dashboard.json_metadata = json.dumps(metadata, sort_keys=True)
    dashboard.slices = [*dashboard.slices, chart]
    dashboard.changed_by_fk = admin.id
    dashboard.changed_on = datetime.utcnow()
    db.session.flush()

    after_old_chart_state = {
        existing.id: (
            existing.params,
            existing.query_context,
            existing.slice_name,
            existing.viz_type,
            existing.datasource_id,
        )
        for existing in dashboard.slices
        if existing.id in before_slice_ids
    }
    if after_old_chart_state != before_old_chart_state:
        raise SystemExit("An existing chart changed during size patch")
    if chart_ids(layout) != {*before_chart_ids, chart.id}:
        raise SystemExit("Dashboard chart inventory did not grow by one")
    if chart_ids_under(layout, TARGET_TAB_ID) != {
        *before_target_tab_chart_ids,
        chart.id,
    }:
        raise SystemExit("Size chart was not isolated to the target tab")

    db.session.commit()
    print(
        "applied|"
        f"dataset={dataset.id}|chart={chart.id}|dashboard={dashboard.id}|"
        f"charts={len(before_chart_ids) + 1}|filters=5|"
        f"orientation={json.dumps(orientation, sort_keys=True)}|"
        f"position_before_sha256={digest(before_position_json)}|"
        f"metadata_before_sha256={digest(before_metadata_json)}"
    )
