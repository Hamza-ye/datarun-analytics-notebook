"""Replace the live LSM dashboard composition with the accepted seven tabs.

This is a bounded one-time dashboard migration. It requires the exact old
24-chart/eight-tab composition and the exact target chart identities. It does
not change chart definitions, datasets, SQL, CSS, or dashboard publication.
After success the old-composition precondition is false, so the script cannot
replay over later UI polishing.
"""

import json
from copy import deepcopy
from datetime import datetime

from superset.app import create_app


DASHBOARD_ID = 194
DASHBOARD_TITLE = "LSM July 2026 - Daily Operations"
DASHBOARD_SLUG = "lsm-july-2026-daily-operations"

EXPECTED_OLD_CHART_IDS = set(range(610, 634))
EXPECTED_OLD_TAB_TITLES = {
    "Freshness And Readiness",
    "Daily Observed Operations",
    "Field Progress And Pace",
    "Supervision And Direct-Field Reconciliation",
    "Larvicide Reporting — reported quantities, not inventory balance",
    "Entomology",
    "Team And Supervisor Progress For Feedback",
    "Data Quality And Lineage",
}

CHARTS = {
    "O01": (635, "Campaign Snapshot Target Progress", 194, "big_number"),
    "O02": (636, "Snapshot Targets Reached", 194, "big_number"),
    "O03": (637, "Latest Workday Targets Worked", 194, "big_number"),
    "O04": (638, "Field Team Reporting Coverage", 194, "big_number"),
    "O05": (639, "Teams Covered By Supervisor Reports", 194, "big_number"),
    "O06": (640, "Hours Since Latest Progress Report", 194, "big_number"),
    "O07": (641, "Daily Output And Cumulative Progress", 194, "mixed_timeseries"),
    "R02": (611, "Configured And Observed Team-Workdays", 185, "echarts_timeseries_bar"),
    "S01": (620, "Supervisor Reporting Coverage", 187, "echarts_timeseries_bar"),
    "S02": (621, "Supervisor And Direct Progress Comparison", 187, "table"),
    "T01": (642, "Team Workday Output Heatmap", 194, "heatmap_v2"),
    "F04": (617, "Field Workload And Reported Outputs", 186, "mixed_timeseries"),
    "S04": (623, "Team Progress For Management Feedback", 187, "table"),
    "FR01": (643, "Breeding Sources Inspected", 192, "echarts_timeseries_bar"),
    "FR02": (644, "Positivity By Breeding Source", 192, "echarts_timeseries_bar"),
    "FR03": (645, "Positive Source Response Coverage", 192, "echarts_timeseries_bar"),
    "FR04": (646, "Positive Sources By Supervisor And Type", 192, "heatmap_v2"),
    "FR05": (647, "Intervention Categories By Workday", 193, "echarts_timeseries_bar"),
    "FR06": (648, "Field-Applied Temphos (mL)", 192, "echarts_timeseries_bar"),
    "FR07": (649, "Field-Applied Growth Regulator (g)", 192, "echarts_timeseries_bar"),
    "E01": (628, "Entomology Visits And Detail Activity", 191, "echarts_timeseries_bar"),
    "E02": (629, "Entomology Positivity Measures", 191, "echarts_timeseries_bar"),
    "E04": (631, "Collected Adults And Habitat Observations", 191, "echarts_timeseries_bar"),
    "E03": (630, "Entomology Observation Summary", 191, "table"),
    "L04": (650, "Reported Supply Movements - Grams", 188, "echarts_timeseries_bar"),
    "L05": (651, "Reported Supply Movements - mL", 188, "echarts_timeseries_bar"),
    "L02": (626, "Larvicide Movement Reporting Context", 188, "table"),
    "Q01": (632, "Open Data Quality Issues", 190, "echarts_timeseries_bar"),
    "Q02": (633, "Data Quality Drill-Through", 190, "table"),
}

# Each row is (chart codes, height). A one-chart row is always full width.
SECTIONS = [
    (
        "campaign-overview",
        "Campaign Overview",
        [
            (("O01", "O02", "O03"), 22),
            (("O04", "O05", "O06"), 22),
            (("O07",), 48),
            (("R02",), 44),
        ],
    ),
    (
        "supervisor-progress",
        "Supervisor Progress",
        [(("S01",), 46), (("S02",), 62)],
    ),
    (
        "team-progress",
        "Team Progress",
        [(("T01",), 64), (("F04",), 48), (("S04",), 64)],
    ),
    (
        "field-risk-response",
        "Field Risk And Larvicide Response",
        [
            (("FR01", "FR02"), 48),
            (("FR03", "FR04"), 56),
            (("FR05",), 48),
            (("FR06", "FR07"), 46),
        ],
    ),
    (
        "entomology-signals",
        "Entomology Signals",
        [(("E01", "E02"), 48), (("E04",), 46), (("E03",), 62)],
    ),
    (
        "supply-movements",
        "Larvicide Supply And Movements",
        [(("L04", "L05"), 48), (("L02",), 62)],
    ),
    (
        "quality-lineage",
        "Data Quality And Lineage",
        [(("Q01",), 46), (("Q02",), 66)],
    ),
]

TABS_ID = "TABS-lsm-management-story"
ROOT_PARENTS = ["ROOT_ID", "GRID_ID"]


def tab_id(section_key):
    return f"TAB-lsm-{section_key}"


TAB_ID_BY_CODE = {
    code: tab_id(section_key)
    for section_key, _, rows in SECTIONS
    for codes, _ in rows
    for code in codes
}


def build_layout(charts):
    tab_ids = [tab_id(key) for key, _, _ in SECTIONS]
    layout = {
        "DASHBOARD_VERSION_KEY": "v2",
        "HEADER_ID": {
            "children": [],
            "id": "HEADER_ID",
            "meta": {"text": DASHBOARD_TITLE},
            "type": "HEADER",
        },
        "ROOT_ID": {"children": ["GRID_ID"], "id": "ROOT_ID", "type": "ROOT"},
        "GRID_ID": {
            "children": [TABS_ID],
            "id": "GRID_ID",
            "parents": ["ROOT_ID"],
            "type": "GRID",
        },
        TABS_ID: {
            "children": tab_ids,
            "id": TABS_ID,
            "meta": {},
            "parents": ROOT_PARENTS,
            "type": "TABS",
        },
    }

    row_number = 0
    for section_key, section_title, rows in SECTIONS:
        current_tab_id = tab_id(section_key)
        tab_children = []
        tab_parent_path = [*ROOT_PARENTS, TABS_ID, current_tab_id]
        for codes, height in rows:
            row_number += 1
            row_id = f"ROW-lsm-management-{row_number}"
            width = 12 if len(codes) == 1 else 6 if len(codes) == 2 else 4
            columns = []
            for index, code in enumerate(codes, start=1):
                chart = charts[code]
                column_id = f"{row_id}-COLUMN-{index}"
                component_id = f"CHART-{chart.id}"
                layout[component_id] = {
                    "children": [],
                    "id": component_id,
                    "meta": {
                        "chartId": chart.id,
                        "height": height,
                        "sliceName": chart.slice_name,
                        "uuid": str(chart.uuid),
                        "width": width,
                    },
                    "parents": [*tab_parent_path, row_id, column_id],
                    "type": "CHART",
                }
                layout[column_id] = {
                    "children": [component_id],
                    "id": column_id,
                    "meta": {
                        "background": "BACKGROUND_TRANSPARENT",
                        "width": width,
                    },
                    "parents": [*tab_parent_path, row_id],
                    "type": "COLUMN",
                }
                columns.append(column_id)
            layout[row_id] = {
                "children": columns,
                "id": row_id,
                "meta": {"background": "BACKGROUND_TRANSPARENT"},
                "parents": tab_parent_path,
                "type": "ROW",
            }
            tab_children.append(row_id)
        layout[current_tab_id] = {
            "children": tab_children,
            "id": current_tab_id,
            "meta": {
                "defaultText": "Tab title",
                "placeholder": "Tab title",
                "text": section_title,
            },
            "parents": [*ROOT_PARENTS, TABS_ID],
            "type": "TAB",
        }
    return layout


FILTER_TARGETS = {
    "governorate": [
        (186, "governorate_name"),
        (191, "governorate_name"),
        (192, "governorate_name"),
        (193, "governorate_name"),
        (194, "governorate_name"),
    ],
    "district": [
        (186, "district_name"),
        (191, "district_name"),
        (192, "district_name"),
        (193, "district_name"),
        (194, "district_name"),
    ],
    "supervisor": [
        (185, "operational_supervisor_person_filter_label"),
        (186, "operational_supervisor_person_filter_label"),
        (187, "operational_supervisor_person_filter_label"),
        (188, "operational_supervisor_person_filter_label"),
        (190, "operational_supervisor_person_filter_label"),
        (191, "operational_supervisor_person_filter_label"),
        (192, "operational_supervisor_person_filter_label"),
        (193, "operational_supervisor_person_filter_label"),
        (194, "operational_supervisor_person_filter_label"),
    ],
    "team": [
        (185, "field_team_person_filter_label"),
        (186, "field_team_person_filter_label"),
        (187, "field_team_person_filter_label"),
        (188, "field_team_person_filter_label"),
        (192, "field_team_person_filter_label"),
        (193, "field_team_person_filter_label"),
        (194, "field_team_person_filter_label"),
    ],
    "workday": [
        (185, "workday_date"),
        (186, "workday_date"),
        (187, "workday_date"),
        (188, "workday_date"),
        (190, "workday_date"),
        (192, "workday_date"),
        (193, "workday_date"),
        (194, "workday_date"),
    ],
}

FILTERS = [
    ("governorate", "Governorate", []),
    ("district", "District", ["NATIVE_FILTER-LSM-governorate"]),
    ("supervisor", "Operational Supervisor", []),
    ("team", "Team", ["NATIVE_FILTER-LSM-supervisor"]),
    ("workday", "Workday", []),
]


def native_filter(filter_key, filter_name, parent_ids, charts):
    targets = FILTER_TARGETS[filter_key]
    dataset_ids = {dataset_id for dataset_id, _ in targets}
    in_scope_codes = [
        code for code, chart in charts.items() if chart.datasource_id in dataset_ids
    ]
    in_scope_ids = sorted(charts[code].id for code in in_scope_codes)
    tabs_in_scope = sorted({TAB_ID_BY_CODE[code] for code in in_scope_codes})
    return {
        "id": f"NATIVE_FILTER-LSM-{filter_key}",
        "type": "NATIVE_FILTER",
        "name": filter_name,
        "filterType": "filter_select",
        "description": f"LSM operational filter: {filter_name}.",
        "targets": [
            {"datasetId": dataset_id, "column": {"name": column_name}}
            for dataset_id, column_name in targets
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
        "cascadeParentIds": parent_ids,
        "sortMetric": None,
        "chartsInScope": in_scope_ids,
        "tabsInScope": tabs_in_scope,
    }


def target_metadata(existing, charts):
    metadata = deepcopy(existing)
    existing_chart_configuration = existing.get("chart_configuration", {})
    chart_configuration = {}
    for chart in charts.values():
        config = deepcopy(existing_chart_configuration.get(str(chart.id), {}))
        config["id"] = chart.id
        config["crossFilters"] = {"scope": "global"}
        chart_configuration[str(chart.id)] = config
    metadata.update(
        {
            "chart_configuration": chart_configuration,
            "cross_filters_enabled": True,
            "default_filters": existing.get("default_filters", "{}"),
            "expanded_slices": {},
            "native_filter_configuration": [
                native_filter(key, name, parents, charts)
                for key, name, parents in FILTERS
            ],
            "refresh_frequency": 0,
            "timed_refresh_immune_slices": [],
        }
    )
    return metadata


app = create_app()

with app.app_context():
    from superset import db, security_manager
    from superset.models.dashboard import Dashboard
    from superset.models.slice import Slice

    admin = security_manager.find_user(username="admin")
    dashboard = db.session.get(Dashboard, DASHBOARD_ID)
    if admin is None or dashboard is None:
        raise SystemExit("Required Superset admin/dashboard boundary not found")
    if (
        dashboard.dashboard_title != DASHBOARD_TITLE
        or dashboard.slug != DASHBOARD_SLUG
    ):
        raise SystemExit("Dashboard identity changed before layout migration")
    if {chart.id for chart in dashboard.slices} != EXPECTED_OLD_CHART_IDS:
        raise SystemExit("Dashboard chart inventory changed; refusing layout replay")

    old_layout = json.loads(dashboard.position_json or "{}")
    old_tab_titles = {
        component.get("meta", {}).get("text")
        for component in old_layout.values()
        if isinstance(component, dict) and component.get("type") == "TAB"
    }
    if old_tab_titles != EXPECTED_OLD_TAB_TITLES:
        raise SystemExit(
            f"Dashboard tab composition changed: {sorted(old_tab_titles)}"
        )

    charts = {}
    for code, (chart_id, title, dataset_id, viz_type) in CHARTS.items():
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
        charts[code] = chart

    old_metadata = json.loads(dashboard.json_metadata or "{}")
    old_filters = old_metadata.get("native_filter_configuration", [])
    if {item.get("id") for item in old_filters} != {
        "NATIVE_FILTER-LSM-workday",
        "NATIVE_FILTER-LSM-governorate",
        "NATIVE_FILTER-LSM-district",
        "NATIVE_FILTER-LSM-supervisor",
        "NATIVE_FILTER-LSM-team",
    }:
        raise SystemExit("Dashboard native-filter boundary changed")

    dashboard.position_json = json.dumps(build_layout(charts), sort_keys=True)
    dashboard.json_metadata = json.dumps(
        target_metadata(old_metadata, charts), sort_keys=True
    )
    dashboard.slices = list(charts.values())
    dashboard.owners = [admin]
    dashboard.changed_by_fk = admin.id
    dashboard.changed_on = datetime.utcnow()
    db.session.commit()

    print(
        f"migrated|dashboard={dashboard.id}|tabs={len(SECTIONS)}|"
        f"charts={len(charts)}|filters={len(FILTERS)}|owner={admin.username}"
    )
