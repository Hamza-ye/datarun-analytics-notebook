"""Repair LSM native-filter scopes expanded by a dashboard layout save once.

Superset's layout editor may save every chart/tab in scope for each native
filter. The dataset/column targets remain correct, but Workday, Team, and
geography must not claim charts that lack those operational dimensions. This
bounded repair changes only ``chartsInScope`` and ``tabsInScope``. It preserves
the live position JSON, including user layout heights, every chart, filter
target/cascade, owner, publication state, and refresh policy.

The exact all-chart/all-tab state on the four affected filters is the replay
guard. After success the script refuses a later dashboard state.
"""

import json
import os
from datetime import datetime

from superset.app import create_app


DASHBOARD_ID = 194
DASHBOARD_TITLE = "LSM July 2026 - Daily Operations"
DRY_RUN = os.environ.get("LSM_FILTER_SCOPE_REPAIR_DRY_RUN") == "1"

EXPECTED_CHART_IDS = {
    611,
    617,
    620,
    621,
    623,
    626,
    *range(628, 634),
    *range(635, 652),
    *range(661, 670),
}
EXPECTED_TAB_IDS = {
    "TAB-lsm-campaign-overview",
    "TAB-lsm-supervisor-progress",
    "TAB-lsm-team-progress",
    "TAB-lsm-field-risk-response",
    "TAB-lsm-entomology-signals",
    "TAB-lsm-supply-movements",
    "TAB-lsm-quality-lineage",
}
EXPECTED_FILTER_ORDER = [
    "Governorate",
    "District",
    "Operational Supervisor",
    "Team",
    "Workday",
]
EXPECTED_TARGETS = {
    "Governorate": {
        (186, "governorate_name"),
        (191, "governorate_name"),
        (192, "governorate_name"),
        (193, "governorate_name"),
        (194, "governorate_name"),
    },
    "District": {
        (186, "district_name"),
        (191, "district_name"),
        (192, "district_name"),
        (193, "district_name"),
        (194, "district_name"),
    },
    "Operational Supervisor": {
        (185, "operational_supervisor_person_filter_label"),
        (186, "operational_supervisor_person_filter_label"),
        (187, "operational_supervisor_person_filter_label"),
        (188, "operational_supervisor_person_filter_label"),
        (190, "operational_supervisor_person_filter_label"),
        (191, "operational_supervisor_person_filter_label"),
        (192, "operational_supervisor_person_filter_label"),
        (193, "operational_supervisor_person_filter_label"),
        (194, "operational_supervisor_person_filter_label"),
    },
    "Team": {
        (185, "field_team_person_filter_label"),
        (186, "field_team_person_filter_label"),
        (187, "field_team_person_filter_label"),
        (188, "field_team_person_filter_label"),
        (192, "field_team_person_filter_label"),
        (193, "field_team_person_filter_label"),
        (194, "field_team_person_filter_label"),
    },
    "Workday": {
        (185, "workday_date"),
        (186, "workday_date"),
        (187, "workday_date"),
        (188, "workday_date"),
        (190, "workday_date"),
        (192, "workday_date"),
        (193, "workday_date"),
        (194, "workday_date"),
    },
}
AFFECTED_FILTERS = {"Governorate", "District", "Team", "Workday"}


def chart_tab_map(position):
    result = {}
    for component in position.values():
        if not isinstance(component, dict) or component.get("type") != "CHART":
            continue
        chart_id = component.get("meta", {}).get("chartId")
        tab_ids = [
            parent
            for parent in component.get("parents", [])
            if isinstance(parent, str) and parent.startswith("TAB-")
        ]
        if chart_id is None or len(tab_ids) != 1:
            raise SystemExit("Every chart must belong to exactly one tab")
        result[int(chart_id)] = tab_ids[0]
    return result


def chart_height(position, chart_id):
    chart_component_id = next(
        component_id
        for component_id, item in position.items()
        if isinstance(item, dict)
        and item.get("type") == "CHART"
        and item.get("meta", {}).get("chartId") == chart_id
    )
    height = position[chart_component_id].get("meta", {}).get("height")
    if height is None:
        raise SystemExit(f"Chart {chart_id} has no saved height")
    return height


app = create_app()

with app.app_context():
    from superset import db, security_manager
    from superset.models.dashboard import Dashboard

    dashboard = db.session.get(Dashboard, DASHBOARD_ID)
    admin = security_manager.find_user(username="admin")
    if dashboard is None or dashboard.dashboard_title != DASHBOARD_TITLE:
        raise SystemExit("Target LSM dashboard boundary changed")
    if admin is None:
        raise SystemExit("Superset admin user is missing")

    before_position_json = dashboard.position_json
    position = json.loads(before_position_json or "{}")
    tab_by_chart = chart_tab_map(position)
    if set(tab_by_chart) != EXPECTED_CHART_IDS:
        raise SystemExit("Target chart inventory changed")
    if set(tab_by_chart.values()) != EXPECTED_TAB_IDS:
        raise SystemExit("Target tab inventory changed")
    o10_height = chart_height(position, 666)

    before_chart_state = {
        chart.id: (
            chart.params,
            chart.query_context,
            chart.slice_name,
            chart.viz_type,
            chart.datasource_id,
        )
        for chart in dashboard.slices
    }
    dataset_by_chart = {
        chart.id: chart.datasource_id for chart in dashboard.slices
    }

    metadata = json.loads(dashboard.json_metadata or "{}")
    filters = metadata.get("native_filter_configuration", [])
    if [item.get("name") for item in filters] != EXPECTED_FILTER_ORDER:
        raise SystemExit("Native-filter inventory or order changed")

    for native_filter in filters:
        filter_name = native_filter["name"]
        targets = {
            (int(target["datasetId"]), target["column"]["name"])
            for target in native_filter.get("targets", [])
        }
        if targets != EXPECTED_TARGETS[filter_name]:
            raise SystemExit(f"Native-filter targets changed: {filter_name}")

        if filter_name in AFFECTED_FILTERS:
            if set(native_filter.get("chartsInScope", [])) != EXPECTED_CHART_IDS:
                raise SystemExit(
                    f"All-chart replay guard is absent: {filter_name}"
                )
            if set(native_filter.get("tabsInScope", [])) != EXPECTED_TAB_IDS:
                raise SystemExit(
                    f"All-tab replay guard is absent: {filter_name}"
                )

        target_dataset_ids = {dataset_id for dataset_id, _ in targets}
        chart_ids = sorted(
            chart_id
            for chart_id, dataset_id in dataset_by_chart.items()
            if dataset_id in target_dataset_ids
        )
        native_filter["chartsInScope"] = chart_ids
        native_filter["tabsInScope"] = sorted(
            {tab_by_chart[chart_id] for chart_id in chart_ids}
        )

    dashboard.json_metadata = json.dumps(metadata)
    dashboard.changed_by_fk = admin.id
    dashboard.changed_on = datetime.utcnow()
    db.session.flush()

    if dashboard.position_json != before_position_json:
        raise SystemExit("Filter-scope repair changed dashboard layout")
    after_chart_state = {
        chart.id: (
            chart.params,
            chart.query_context,
            chart.slice_name,
            chart.viz_type,
            chart.datasource_id,
        )
        for chart in dashboard.slices
    }
    if after_chart_state != before_chart_state:
        raise SystemExit("Filter-scope repair changed one or more charts")

    if DRY_RUN:
        db.session.rollback()
        print(
            "dry_run_ok|filters=5|layout_preserved=true|"
            f"o10_row_height={o10_height}"
        )
        raise SystemExit(0)

    db.session.commit()
    print(
        "repaired|filters=5|layout_preserved=true|charts_preserved=true|"
        f"o10_row_height={o10_height}"
    )
