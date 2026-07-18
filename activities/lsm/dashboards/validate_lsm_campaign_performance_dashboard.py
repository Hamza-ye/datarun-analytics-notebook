"""Validate the draft July 2026 LSM campaign-performance dashboard.

Run inside the Superset application container. The validator is read-only. It
checks the one-time asset boundary, chart meanings, layout, native filters,
draft state, and isolation from dashboard 194. Set
``LSM_CAMPAIGN_PERFORMANCE_VALIDATE_QUERIES=1`` to execute the sixteen saved
chart queries sequentially through Superset's own chart-data command.
"""

import hashlib
import json
import os
import time

from superset.app import create_app


DASHBOARD_TITLE = "LSM July 2026 - Campaign Performance"
DASHBOARD_SLUG = "lsm-july-2026-campaign-performance"
PROTECTED_DASHBOARD_ID = 194
VALIDATE_QUERIES = (
    os.environ.get("LSM_CAMPAIGN_PERFORMANCE_VALIDATE_QUERIES") == "1"
)

CHARTS = {
    "CP01": (
        "Campaign Locations Reached (%)",
        "gauge_chart",
        201,
    ),
    "CP02": ("Campaign Locations Reached", "big_number", 201),
    "CP03": ("Campaign Locations Remaining", "big_number", 201),
    "CP04": ("Field Team Reporting Coverage", "big_number", 201),
    "CP05": (
        "Daily Locations Reached And Campaign Progress",
        "mixed_timeseries",
        201,
    ),
    "CP06": (
        "Target Reporting Status By Workday",
        "echarts_timeseries_bar",
        201,
    ),
    "RS01": (
        "Supervisor Progress And Team Reporting",
        "echarts_timeseries_bar",
        201,
    ),
    "RS02": (
        "Team Progress In Selected Scope",
        "echarts_timeseries_bar",
        201,
    ),
    "RS03": (
        "Governorate Campaign Progress",
        "echarts_timeseries_bar",
        201,
    ),
    "RS04": (
        "District Campaign Progress",
        "echarts_timeseries_bar",
        201,
    ),
    "RS05": ("Planned And Actual Workdays", "heatmap_v2", 201),
    "RS06": (
        "Target Reporting And Field Results",
        "table",
        201,
    ),
    "RA01": (
        "Breeding Source Risk And Intervention",
        "bubble_v2",
        200,
    ),
    "RA02": (
        "Breeding Sources By Length And Width",
        "heatmap_v2",
        200,
    ),
    "RA03": (
        "Intervention Types By Workday",
        "heatmap_v2",
        202,
    ),
    "RA04": (
        "Field-Applied Larvicide By Workday",
        "mixed_timeseries",
        200,
    ),
}

TABS = {
    "TAB-lsm-cp-campaign-brief": (
        "Campaign Brief",
        {"CP01", "CP02", "CP03", "CP04", "CP05", "CP06"},
    ),
    "TAB-lsm-cp-responsibility": (
        "Responsibility",
        {"RS01", "RS02", "RS03", "RS04", "RS05", "RS06"},
    ),
    "TAB-lsm-cp-risk-action": (
        "Risk And Action",
        {"RA01", "RA02", "RA03", "RA04"},
    ),
}

FILTERS = [
    (
        "Workday",
        "workday_date",
        [],
    ),
    (
        "Operational Supervisor",
        "operational_supervisor_person_filter_label",
        [],
    ),
    (
        "Team",
        "field_team_person_filter_label",
        ["NATIVE_FILTER-LSM-CP-supervisor"],
    ),
    (
        "Governorate",
        "governorate_name",
        [],
    ),
    (
        "District",
        "district_name",
        ["NATIVE_FILTER-LSM-CP-governorate"],
    ),
]

EXPECTED_PARAMETERS = {
    "CP01": {
        "metric": "campaign_locations_reached_ratio",
        "min_val": 0,
        "max_val": 1,
        "number_format": ".1%",
    },
    "CP02": {
        "metric": "campaign_locations_reached",
        "aggregation": "LAST_VALUE",
    },
    "CP03": {
        "metric": "campaign_locations_remaining",
        "aggregation": "LAST_VALUE",
    },
    "CP04": {
        "metric": "field_reporting_coverage_ratio",
        "aggregation": "LAST_VALUE",
    },
    "CP05": {
        "x_axis": "workday_date",
        "metrics": ["daily_locations_reached"],
        "metrics_b": ["campaign_locations_reached_ratio"],
        "seriesType": "bar",
        "seriesTypeB": "line",
        "yAxisIndexB": 1,
    },
    "CP06": {
        "x_axis": "workday_date",
        "groupby": ["reporting_status_label"],
        "metrics": ["campaign_start_locations"],
        "stack": "Stack",
    },
    "RS01": {
        "x_axis": "operational_supervisor_person_filter_label",
        "metrics": [
            "campaign_locations_reached_ratio",
            "field_reporting_coverage_ratio",
        ],
        "orientation": "horizontal",
    },
    "RS02": {
        "x_axis": "field_team_person_filter_label",
        "metrics": ["campaign_locations_reached_ratio"],
        "orientation": "horizontal",
        "row_limit": 15,
        "order_desc": False,
    },
    "RS03": {
        "x_axis": "governorate_name",
        "metrics": ["campaign_locations_reached_ratio"],
        "orientation": "horizontal",
    },
    "RS04": {
        "x_axis": "district_name",
        "metrics": ["campaign_locations_reached_ratio"],
        "orientation": "horizontal",
        "row_limit": 25,
        "order_desc": False,
    },
    "RS05": {
        "x_axis": "workday_name",
        "groupby": "planned_workday_name",
        "metric": "Daily Locations Reached",
        "emit_filter": False,
    },
    "RA01": {
        "entity": "breeding_source_type_name",
        "x": "larval_positivity_ratio",
        "y": "positive_source_intervention_coverage_ratio",
        "size": "breeding_source_inspections",
        "xAxisFormat": ".1%",
        "y_axis_format": ".1%",
        "emit_filter": False,
    },
    "RA02": {
        "x_axis": "width_band_axis_label",
        "groupby": "length_band_axis_label",
        "metric": "size_applicable_inspections",
        "emit_filter": False,
    },
    "RA03": {
        "x_axis": "workday_name",
        "groupby": "intervention_type_display_name",
        "metric": "intervention_type_selections",
        "emit_filter": False,
    },
    "RA04": {
        "x_axis": "workday_date",
        "metrics": ["reported_temphos_ml"],
        "metrics_b": ["reported_growth_regulator_grams"],
        "seriesType": "bar",
        "seriesTypeB": "line",
        "yAxisIndexB": 1,
    },
}

TABLE_GROUPBY = [
    "operational_supervisor_person_filter_label",
    "field_team_person_filter_label",
    "governorate_name",
    "district_name",
    "target_org_unit_name",
    "planned_workday_name",
    "workday_name",
    "reporting_status_label",
]

TABLE_METRICS = [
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
]


def digest(value):
    return hashlib.sha256((value or "").encode()).hexdigest()


def descendants(layout, component_id):
    result = []
    pending = list(layout[component_id].get("children", []))
    while pending:
        child_id = pending.pop()
        result.append(child_id)
        pending.extend(layout.get(child_id, {}).get("children", []))
    return result


def chart_ids_under(layout, tab_id):
    return {
        int(layout[component_id]["meta"]["chartId"])
        for component_id in descendants(layout, tab_id)
        if layout.get(component_id, {}).get("type") == "CHART"
    }


def simple_filters(params):
    return {
        (
            item.get("subject"),
            item.get("operator"),
            json.dumps(item.get("comparator"), sort_keys=True),
        )
        for item in params.get("adhoc_filters", [])
        if item.get("operator") != "TEMPORAL_RANGE"
    }


def validate_queries(app, charts, admin):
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

        dashboards = (
            db.session.query(Dashboard)
            .filter(
                (Dashboard.slug == DASHBOARD_SLUG)
                | (Dashboard.dashboard_title == DASHBOARD_TITLE)
            )
            .order_by(Dashboard.id)
            .all()
        )
        if len(dashboards) != 1:
            raise SystemExit(
                f"Expected one campaign-performance dashboard: "
                f"{[item.id for item in dashboards]}"
            )
        dashboard = dashboards[0]
        if dashboard.published:
            raise SystemExit("Campaign-performance dashboard is published")
        if dashboard.css:
            raise SystemExit("Campaign-performance dashboard has custom CSS")
        owner_names = {
            owner.username for owner in dashboard.owners
        }
        if not {"admin", "adel"}.issubset(owner_names):
            raise SystemExit(
                f"Dashboard owners changed: {sorted(owner_names)}"
            )

        charts = {}
        for code, (display_title, viz_type, dataset_id) in CHARTS.items():
            stored_title = f"{code} · {display_title}"
            matches = (
                db.session.query(Slice)
                .filter(Slice.slice_name == stored_title)
                .order_by(Slice.id)
                .all()
            )
            if len(matches) != 1:
                raise SystemExit(
                    f"Expected one chart {stored_title}: "
                    f"{[item.id for item in matches]}"
                )
            chart = matches[0]
            observed = (
                chart.datasource_id,
                chart.datasource_type,
                chart.viz_type,
            )
            expected = (dataset_id, "table", viz_type)
            if observed != expected:
                raise SystemExit(
                    f"Chart boundary changed for {code}: {observed!r}"
                )
            chart_owners = {
                owner.username for owner in chart.owners
            }
            if not {"admin", "adel"}.issubset(chart_owners):
                raise SystemExit(
                    f"Chart owners changed for {code}: "
                    f"{sorted(chart_owners)}"
                )
            if not chart.query_context:
                raise SystemExit(f"Chart query context missing for {code}")
            params = json.loads(chart.params or "{}")
            context = json.loads(chart.query_context or "{}")
            if params.get("datasource") != f"{dataset_id}__table":
                raise SystemExit(f"Chart datasource changed for {code}")
            if context.get("datasource") != {
                "id": dataset_id,
                "type": "table",
            }:
                raise SystemExit(
                    f"Query-context datasource changed for {code}"
                )
            for key, value in EXPECTED_PARAMETERS.get(code, {}).items():
                if params.get(key) != value:
                    raise SystemExit(
                        f"Chart parameter changed for {code}: "
                        f"{key}={params.get(key)!r}"
                    )
            charts[code] = chart

        dashboard_chart_ids = {
            chart.id for chart in dashboard.slices
        }
        expected_chart_ids = {
            chart.id for chart in charts.values()
        }
        if dashboard_chart_ids != expected_chart_ids:
            raise SystemExit("Dashboard chart inventory changed")

        target_table = charts["RS06"]
        table_params = json.loads(target_table.params)
        table_context = json.loads(target_table.query_context)
        if (
            table_params.get("groupby") != TABLE_GROUPBY
            or table_params.get("metrics") != TABLE_METRICS
            or table_params.get("server_pagination") is not True
            or table_params.get("server_page_length") != 100
            or table_params.get("row_limit", 0) < 53826
            or len(table_context.get("queries", [])) != 2
            or table_context["queries"][0].get("row_limit") != 100
            or not table_context["queries"][1].get("is_rowcount")
        ):
            raise SystemExit("Target table pagination/export boundary changed")

        event_filters = {
            (
                "production_classification",
                "==",
                json.dumps("production"),
            ),
            (
                "event_role",
                "==",
                json.dumps("breeding_source_inspection"),
            ),
        }
        for code in ("RA01", "RA02", "RA04"):
            params = json.loads(charts[code].params)
            if not event_filters.issubset(simple_filters(params)):
                raise SystemExit(
                    f"Production inspection boundary missing for {code}"
                )
        size_filters = simple_filters(json.loads(charts["RA02"].params))
        if (
            "breeding_source_type_code",
            "NOT IN",
            json.dumps(
                ["Household_water_storage_containers", "tires"]
            ),
        ) not in size_filters:
            raise SystemExit("Size non-applicable source exclusion changed")

        layout = json.loads(dashboard.position_json or "{}")
        markdown = [
            component
            for component in layout.values()
            if isinstance(component, dict)
            and component.get("type") == "MARKDOWN"
        ]
        if markdown:
            raise SystemExit("Dashboard contains prohibited Markdown")
        tabs = [
            component
            for component in layout.values()
            if isinstance(component, dict)
            and component.get("type") == "TABS"
        ]
        expected_tab_order = list(TABS)
        if (
            len(tabs) != 1
            or tabs[0].get("children") != expected_tab_order
            or layout.get("GRID_ID", {}).get("children")
            != [tabs[0].get("id")]
        ):
            raise SystemExit("Deferred-tab layout changed")
        by_id = {chart.id: code for code, chart in charts.items()}
        for tab_id, (tab_title, codes) in TABS.items():
            tab = layout.get(tab_id)
            if tab is None or tab.get("meta", {}).get("text") != tab_title:
                raise SystemExit(f"Dashboard tab changed: {tab_id}")
            installed_codes = {
                by_id[chart_id]
                for chart_id in chart_ids_under(layout, tab_id)
            }
            if installed_codes != codes:
                raise SystemExit(
                    f"Dashboard tab chart mismatch: {tab_id}"
                )

        chart_components = {
            int(component["meta"]["chartId"]): component
            for component in layout.values()
            if isinstance(component, dict)
            and component.get("type") == "CHART"
        }
        if set(chart_components) != expected_chart_ids:
            raise SystemExit("Layout chart inventory changed")
        for code, chart in charts.items():
            component = chart_components[chart.id]
            if (
                component.get("meta", {}).get("sliceName")
                != CHARTS[code][0]
            ):
                raise SystemExit(
                    f"Clean display title changed for {code}"
                )
        if chart_components[charts["RS06"].id]["meta"].get("width") != 12:
            raise SystemExit("Target table is not full width")

        metadata = json.loads(dashboard.json_metadata or "{}")
        if (
            metadata.get("filter_bar_orientation") != "HORIZONTAL"
            or metadata.get("refresh_frequency") != 0
            or not metadata.get("cross_filters_enabled")
        ):
            raise SystemExit("Dashboard interaction policy changed")
        native_filters = metadata.get(
            "native_filter_configuration",
            [],
        )
        if [item.get("name") for item in native_filters] != [
            item[0] for item in FILTERS
        ]:
            raise SystemExit("Native filter order changed")
        all_dataset_targets = {200, 201, 202}
        all_tab_ids = set(TABS)
        for native_filter, (name, column, parents) in zip(
            native_filters,
            FILTERS,
        ):
            targets = {
                (
                    int(target["datasetId"]),
                    target["column"]["name"],
                )
                for target in native_filter.get("targets", [])
            }
            expected_targets = {
                (dataset_id, column)
                for dataset_id in all_dataset_targets
            }
            if targets != expected_targets:
                raise SystemExit(
                    f"Native filter targets changed: {name}"
                )
            if native_filter.get("cascadeParentIds", []) != parents:
                raise SystemExit(
                    f"Native filter cascade changed: {name}"
                )
            if (
                set(native_filter.get("chartsInScope", []))
                != expected_chart_ids
                or set(native_filter.get("tabsInScope", []))
                != all_tab_ids
            ):
                raise SystemExit(
                    f"Native filter scope changed: {name}"
                )
            if native_filter.get("defaultDataMask", {}).get(
                "filterState"
            ):
                raise SystemExit(
                    f"Native filter has a hidden default: {name}"
                )

        protected = db.session.get(Dashboard, PROTECTED_DASHBOARD_ID)
        if protected is None:
            raise SystemExit("Protected dashboard 194 is missing")
        protected_chart_ids = {
            chart.id for chart in protected.slices
        }
        if protected_chart_ids & expected_chart_ids:
            raise SystemExit(
                "New charts were attached to protected dashboard 194"
            )
        protected_digest = hashlib.sha256(
            json.dumps(
                {
                    "position": digest(protected.position_json or ""),
                    "metadata": digest(protected.json_metadata or ""),
                    "slices": sorted(protected_chart_ids),
                },
                sort_keys=True,
            ).encode()
        ).hexdigest()

        if VALIDATE_QUERIES:
            admin = security_manager.find_user(username="admin")
            if admin is None:
                raise SystemExit("Admin user is missing")
            validate_queries(app, charts, admin)

        print(
            f"PASS|dashboard={dashboard.id}|charts={len(charts)}|"
            f"published={dashboard.published}|tabs={len(TABS)}|"
            f"filters={len(FILTERS)}|protected_digest={protected_digest}"
        )
        for code, chart in sorted(charts.items()):
            print(
                f"chart|{code}|{chart.id}|{chart.viz_type}|"
                f"dataset={chart.datasource_id}"
            )


if __name__ == "__main__":
    main()
