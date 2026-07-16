"""Validate the accepted July 2026 LSM Superset management dashboard."""

import json
import os

from sqlalchemy import text
from superset.app import create_app


DASHBOARD_ID = 194
DASHBOARD_TITLE = "LSM July 2026 - Daily Operations"
DASHBOARD_SLUG = "lsm-july-2026-daily-operations"
VALIDATE_LIVE_COUNTS = os.environ.get("LSM_VALIDATE_LIVE_COUNTS") == "1"

EXPECTED_DATASETS = {
    "lsm_submission_status_workday": (
        185,
        "workday_date",
        {
            "configured_reporting_teams",
            "observed_reporting_teams",
            "not_yet_observed_team_workdays",
        },
        {
            "operational_supervisor_person_filter_label",
            "field_team_person_filter_label",
        },
    ),
    "lsm_field_progress_workday": (
        186,
        "workday_date",
        {"snapshot_progress_ratio", "daily_targets_worked"},
        {
            "operational_supervisor_person_filter_label",
            "field_team_person_filter_label",
            "governorate_name",
            "district_name",
        },
    ),
    "lsm_supervision_progress_workday": (
        187,
        "workday_date",
        {
            "expected_managed_teams",
            "reported_managed_teams",
            "missing_managed_teams",
            "direct_snapshot_progress_ratio",
        },
        {
            "operational_supervisor_person_filter_label",
            "field_team_person_filter_label",
        },
    ),
    "lsm_larvicide_reported_workday": (
        188,
        "workday_date",
        {"normalized_reported_quantity"},
        {
            "operational_supervisor_person_filter_label",
            "field_team_person_filter_label",
            "base_unit_code",
        },
    ),
    "lsm_data_quality_issue": (
        190,
        "source_date",
        {"open_issue_rows", "affected_submissions", "affected_details"},
        {"operational_supervisor_person_filter_label", "workday_date"},
    ),
    "lsm_entomology_observation_summary": (
        191,
        "latest_source_date",
        {
            "entomology_visits",
            "habitat_positivity_ratio",
            "entomology_larval_positivity_ratio",
            "adult_positivity_ratio",
        },
        {
            "operational_supervisor_person_filter_label",
            "governorate_name",
            "district_name",
        },
    ),
    "lsm_field_risk_response_workday": (
        192,
        "workday_date",
        {
            "inspected_details",
            "larval_positivity_ratio",
            "positive_response_coverage_ratio",
            "reported_temphos_ml",
            "reported_growth_regulator_grams",
        },
        {
            "operational_supervisor_person_filter_label",
            "field_team_person_filter_label",
            "governorate_name",
            "district_name",
            "breeding_source_type_name",
        },
    ),
    "lsm_field_intervention_category_workday": (
        193,
        "workday_date",
        {"intervention_details", "larval_positive_intervention_details"},
        {
            "operational_supervisor_person_filter_label",
            "field_team_person_filter_label",
            "governorate_name",
            "district_name",
            "intervention_category_name",
        },
    ),
    "lsm_campaign_pulse_workday": (
        194,
        "workday_date",
        {
            "snapshot_progress_ratio",
            "cumulative_snapshot_targets",
            "daily_targets_worked",
            "field_reporting_coverage_ratio",
            "supervision_reporting_coverage_ratio",
            "hours_since_latest_progress_report",
        },
        {
            "operational_supervisor_person_filter_label",
            "field_team_person_filter_label",
            "governorate_name",
            "district_name",
            "campaign_observed_workday_flag",
        },
    ),
}

EXPECTED_CHARTS = {
    "O01": (635, "Campaign Snapshot Target Progress", "big_number", 194),
    "O02": (636, "Snapshot Targets Reached", "big_number", 194),
    "O03": (637, "Latest Workday Targets Worked", "big_number", 194),
    "O04": (638, "Field Team Reporting Coverage", "big_number", 194),
    "O05": (639, "Teams Covered By Supervisor Reports", "big_number", 194),
    "O06": (640, "Hours Since Latest Progress Report", "big_number", 194),
    "O07": (641, "Daily Output And Cumulative Progress", "mixed_timeseries", 194),
    "R02": (611, "Configured And Observed Team-Workdays", "echarts_timeseries_bar", 185),
    "S01": (620, "Supervisor Reporting Coverage", "echarts_timeseries_bar", 187),
    "S02": (621, "Supervisor And Direct Progress Comparison", "table", 187),
    "T01": (642, "Team Workday Output Heatmap", "heatmap_v2", 194),
    "F04": (617, "Field Workload And Reported Outputs", "mixed_timeseries", 186),
    "S04": (623, "Team Progress For Management Feedback", "table", 187),
    "FR01": (643, "Breeding Sources Inspected", "echarts_timeseries_bar", 192),
    "FR02": (644, "Positivity By Breeding Source", "echarts_timeseries_bar", 192),
    "FR03": (645, "Positive Source Response Coverage", "echarts_timeseries_bar", 192),
    "FR04": (646, "Positive Sources By Supervisor And Type", "heatmap_v2", 192),
    "FR05": (647, "Intervention Categories By Workday", "echarts_timeseries_bar", 193),
    "FR06": (648, "Field-Applied Temphos (mL)", "echarts_timeseries_bar", 192),
    "FR07": (649, "Field-Applied Growth Regulator (g)", "echarts_timeseries_bar", 192),
    "E01": (628, "Entomology Visits And Detail Activity", "echarts_timeseries_bar", 191),
    "E02": (629, "Entomology Positivity Measures", "echarts_timeseries_bar", 191),
    "E04": (631, "Collected Adults And Habitat Observations", "echarts_timeseries_bar", 191),
    "E03": (630, "Entomology Observation Summary", "table", 191),
    "L04": (650, "Reported Supply Movements - Grams", "echarts_timeseries_bar", 188),
    "L05": (651, "Reported Supply Movements - mL", "echarts_timeseries_bar", 188),
    "L02": (626, "Larvicide Movement Reporting Context", "table", 188),
    "Q01": (632, "Open Data Quality Issues", "echarts_timeseries_bar", 190),
    "Q02": (633, "Data Quality Drill-Through", "table", 190),
}

# Headline cards and compact drill/lineage tables receive compatible filters
# without pretending every cell is a navigation control. Visuals with a
# selectable dimension plus the two principal supervisor/team tables must emit
# cross-filters.
EMIT_FILTER_REQUIRED_CHART_IDS = {
    611,
    617,
    620,
    621,
    623,
    628,
    629,
    631,
    632,
    *range(641, 652),
}

EXPECTED_TABS = {
    "TAB-lsm-campaign-overview": (
        "Campaign Overview",
        {635, 636, 637, 638, 639, 640, 641, 611},
    ),
    "TAB-lsm-supervisor-progress": ("Supervisor Progress", {620, 621}),
    "TAB-lsm-team-progress": ("Team Progress", {642, 617, 623}),
    "TAB-lsm-field-risk-response": (
        "Field Risk And Larvicide Response",
        {643, 644, 645, 646, 647, 648, 649},
    ),
    "TAB-lsm-entomology-signals": (
        "Entomology Signals",
        {628, 629, 630, 631},
    ),
    "TAB-lsm-supply-movements": (
        "Larvicide Supply And Movements",
        {650, 651, 626},
    ),
    "TAB-lsm-quality-lineage": (
        "Data Quality And Lineage",
        {632, 633},
    ),
}
EXPECTED_TAB_ORDER = list(EXPECTED_TABS)

EXPECTED_FILTER_ORDER = [
    "Governorate",
    "District",
    "Operational Supervisor",
    "Team",
    "Workday",
]
EXPECTED_FILTER_TARGETS = {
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
EXPECTED_CASCADE_PARENTS = {
    "District": {"NATIVE_FILTER-LSM-governorate"},
    "Team": {"NATIVE_FILTER-LSM-supervisor"},
}

EXPECTED_QUALITY_DRILL_COLUMNS = [
    "issue_family",
    "issue_code",
    "issue_severity",
    "issue_detail",
    "operational_role",
    "template_uid",
    "workday_code",
    "source_date",
    "production_classification",
    "entomology_phase",
    "operational_supervisor_occupant_first_names",
    "submitting_team_occupant_first_names",
    "selected_team_occupant_first_names",
    "target_org_unit_uid",
    "submission_uid",
    "detail_event_id",
    "lineage_type",
    "lineage_key",
    "issue_value_text",
    "issue_value_number",
    "submission_created_date",
]


def dataset_row_count(dataset):
    sql = dataset.sql or f'SELECT * FROM "{dataset.schema}"."{dataset.table_name}"'
    with dataset.database.get_sqla_engine() as engine:
        with engine.connect() as connection:
            return connection.execute(
                text(f"SELECT count(*) FROM ({sql}) lsm_dataset")
            ).scalar_one()


def owner_names(asset):
    return {owner.username for owner in asset.owners}


def query_filter_pairs(query):
    return {
        (item.get("col"), item.get("op"), item.get("val"))
        for item in query.get("filters", [])
    }


app = create_app()

with app.app_context():
    from superset import db
    from superset.connectors.sqla.models import SqlaTable
    from superset.models.dashboard import Dashboard
    from superset.models.slice import Slice

    dashboard = db.session.get(Dashboard, DASHBOARD_ID)
    if dashboard is None:
        raise SystemExit("missing LSM dashboard")
    if (
        dashboard.dashboard_title != DASHBOARD_TITLE
        or dashboard.slug != DASHBOARD_SLUG
        or not dashboard.published
        or owner_names(dashboard) != {"admin"}
    ):
        raise SystemExit("dashboard identity/publication/ownership mismatch")

    for table_name, (
        dataset_id,
        main_dttm_col,
        expected_metrics,
        expected_columns,
    ) in EXPECTED_DATASETS.items():
        dataset = db.session.get(SqlaTable, dataset_id)
        if dataset is None:
            raise SystemExit(f"missing dataset {dataset_id}")
        if (
            dataset.table_name,
            dataset.schema,
            dataset.database_id,
            dataset.main_dttm_col,
        ) != (table_name, "lsm_work", 1, main_dttm_col):
            raise SystemExit(f"dataset boundary mismatch: {dataset_id}")
        if owner_names(dataset) != {"admin"}:
            raise SystemExit(f"dataset owner mismatch: {table_name}")
        column_names = {column.column_name for column in dataset.columns}
        if not expected_columns.issubset(column_names):
            raise SystemExit(
                f"missing columns for {table_name}: {expected_columns-column_names}"
            )
        if any(not column.description for column in dataset.columns):
            raise SystemExit(f"missing column description: {table_name}")
        if any(
            hasattr(column, "verbose_name") and not column.verbose_name
            for column in dataset.columns
        ):
            raise SystemExit(f"missing verbose column label: {table_name}")
        metric_names = {metric.metric_name for metric in dataset.metrics}
        if not expected_metrics.issubset(metric_names):
            raise SystemExit(
                f"missing metrics for {table_name}: {expected_metrics-metric_names}"
            )
        rows = dataset_row_count(dataset) if VALIDATE_LIVE_COUNTS else "not_requested"
        if VALIDATE_LIVE_COUNTS and rows == 0:
            raise SystemExit(f"unexpected empty target dataset: {table_name}")
        print(
            f"dataset_id={dataset_id}|name={table_name}|rows={rows}|"
            f"columns={len(dataset.columns)}|owners=admin"
        )

    charts = {}
    expected_chart_ids = set()
    for code, (chart_id, title, viz_type, dataset_id) in EXPECTED_CHARTS.items():
        chart = db.session.get(Slice, chart_id)
        if chart is None:
            raise SystemExit(f"missing chart {chart_id}")
        if (
            chart.slice_name,
            chart.viz_type,
            chart.datasource_id,
            chart.datasource_type,
        ) != (title, viz_type, dataset_id, "table"):
            raise SystemExit(f"chart boundary mismatch: {chart_id}|{title}")
        if owner_names(chart) != {"admin"}:
            raise SystemExit(f"chart owner mismatch: {chart_id}")
        params = json.loads(chart.params or "{}")
        serialized = json.dumps(params).lower()
        if params.get("datasource") != f"{dataset_id}__table":
            raise SystemExit(f"chart datasource parameter mismatch: {chart_id}")
        if any(
            forbidden in serialized
            for forbidden in (
                "_airbyte",
                "event_created_at",
                "event_updated_at",
                "tall_created_at",
                "tall_updated_at",
            )
        ):
            raise SystemExit(f"technical time leaked into chart {chart_id}")
        if chart_id in EMIT_FILTER_REQUIRED_CHART_IDS and not params.get(
            "emit_filter"
        ):
            raise SystemExit(f"chart does not emit cross-filters: {chart_id}")
        charts[code] = chart
        expected_chart_ids.add(chart_id)

    if {chart.id for chart in dashboard.slices} != expected_chart_ids:
        raise SystemExit("dashboard chart relationship does not match target")

    r02 = json.loads(db.session.get(Slice, 611).params)
    if r02.get("metrics") != [
        "observed_reporting_teams",
        "not_yet_observed_team_workdays",
    ] or r02.get("stack") != "Stack":
        raise SystemExit("R02 observed/not-yet reporting semantics changed")

    f04 = json.loads(db.session.get(Slice, 617).params)
    if (
        f04.get("x_axis") != "workday_date"
        or f04.get("seriesType") != "bar"
        or f04.get("seriesTypeB") != "line"
        or not f04.get("metrics")
        or not f04.get("metrics_b")
    ):
        raise SystemExit("F04 mixed field-output presentation changed")

    e02 = json.loads(db.session.get(Slice, 629).params)
    if e02.get("metrics") != [
        "habitat_positivity_ratio",
        "entomology_larval_positivity_ratio",
        "adult_positivity_ratio",
    ]:
        raise SystemExit("E02 positivity measures changed")

    for chart_id in range(635, 641):
        chart = db.session.get(Slice, chart_id)
        params = json.loads(chart.params)
        context = json.loads(chart.query_context or "{}")
        if (
            params.get("x_axis") != "workday_date"
            or params.get("aggregation") != "LAST_VALUE"
            or params.get("show_trend_line") is not True
            or params.get("time_grain_sqla") != "P1D"
            or len(context.get("queries", [])) != 1
        ):
            raise SystemExit(f"Big Number temporal behavior changed: {chart_id}")
        filters = query_filter_pairs(context["queries"][0])
        if (
            "campaign_observed_workday_flag",
            "==",
            True,
        ) not in filters or (
            "workday_date",
            "TEMPORAL_RANGE",
            "No filter",
        ) not in filters:
            raise SystemExit(f"Big Number scope changed: {chart_id}")

    overview_mixed = db.session.get(Slice, 641)
    overview_context = json.loads(overview_mixed.query_context or "{}")
    if (
        len(overview_context.get("queries", [])) != 2
        or overview_context["queries"][0].get("metrics")
        != ["daily_targets_worked"]
        or overview_context["queries"][1].get("metrics")
        != ["snapshot_progress_ratio"]
    ):
        raise SystemExit("overview mixed chart does not preserve both axes")

    for chart_id, expected_groupby in (
        (642, "field_team_person_filter_label"),
        (646, "operational_supervisor_person_filter_label"),
    ):
        params = json.loads(db.session.get(Slice, chart_id).params)
        if params.get("viz_type") != "heatmap_v2" or params.get("groupby") != expected_groupby:
            raise SystemExit(f"native heatmap presentation changed: {chart_id}")

    intervention = json.loads(db.session.get(Slice, 647).params)
    if intervention.get("stack") is not None:
        raise SystemExit("multi-select intervention categories were stacked")

    for chart_id, metric in (
        (648, "reported_temphos_ml"),
        (649, "reported_growth_regulator_grams"),
    ):
        params = json.loads(db.session.get(Slice, chart_id).params)
        if params.get("metrics") != [metric]:
            raise SystemExit(f"field product quantity changed: {chart_id}")

    for chart_id, unit in ((650, "gram"), (651, "ml")):
        chart = db.session.get(Slice, chart_id)
        params = json.loads(chart.params)
        context = json.loads(chart.query_context or "{}")
        if params.get("metrics") != ["normalized_reported_quantity"]:
            raise SystemExit(f"supply quantity metric changed: {chart_id}")
        filters = query_filter_pairs(context["queries"][0])
        if ("base_unit_code", "==", unit) not in filters:
            raise SystemExit(f"supply unit filter changed: {chart_id}")

    quality_drill = db.session.get(Slice, 633)
    quality_params = json.loads(quality_drill.params or "{}")
    quality_context = json.loads(quality_drill.query_context or "{}")
    quality_queries = quality_context.get("queries", [])
    if (
        quality_params.get("query_mode") != "raw"
        or quality_params.get("all_columns") != EXPECTED_QUALITY_DRILL_COLUMNS
        or quality_params.get("metrics")
        or quality_params.get("groupby")
        or len(quality_queries) != 1
        or quality_queries[0].get("columns") != EXPECTED_QUALITY_DRILL_COLUMNS
        or quality_queries[0].get("metrics")
        or quality_queries[0].get("groupby")
    ):
        raise SystemExit("quality drill raw-table query changed: 633")

    position = json.loads(dashboard.position_json or "{}")
    markdown = [
        item
        for item in position.values()
        if isinstance(item, dict) and item.get("type") == "MARKDOWN"
    ]
    if markdown:
        raise SystemExit("dashboard contains prohibited markdown")
    chart_components = [
        item
        for item in position.values()
        if isinstance(item, dict) and item.get("type") == "CHART"
    ]
    component_chart_ids = [item.get("meta", {}).get("chartId") for item in chart_components]
    if len(component_chart_ids) != 29 or set(component_chart_ids) != expected_chart_ids:
        raise SystemExit("layout does not contain every target chart exactly once")

    tabs = [
        item
        for item in position.values()
        if isinstance(item, dict) and item.get("type") == "TABS"
    ]
    if len(tabs) != 1 or tabs[0].get("children") != EXPECTED_TAB_ORDER:
        raise SystemExit("dashboard tab order changed")
    if position.get("GRID_ID", {}).get("children") != [tabs[0]["id"]]:
        raise SystemExit("dashboard grid contains content outside deferred tabs")

    chart_tab = {}
    for tab_id, (tab_title, tab_chart_ids) in EXPECTED_TABS.items():
        tab = position.get(tab_id)
        if tab is None or tab.get("meta", {}).get("text") != tab_title:
            raise SystemExit(f"dashboard tab changed: {tab_id}")
        installed_ids = {
            item.get("meta", {}).get("chartId")
            for item in chart_components
            if tab_id in item.get("parents", [])
        }
        if installed_ids != tab_chart_ids:
            raise SystemExit(f"dashboard tab chart mismatch: {tab_id}")
        for chart_id in installed_ids:
            chart_tab[chart_id] = tab_id

    for principal_table_id in (621, 623):
        component = next(
            item
            for item in chart_components
            if item.get("meta", {}).get("chartId") == principal_table_id
        )
        if component.get("meta", {}).get("width") != 12:
            raise SystemExit(f"principal table is not full width: {principal_table_id}")

    metadata = json.loads(dashboard.json_metadata or "{}")
    if not metadata.get("cross_filters_enabled") or metadata.get("refresh_frequency") != 0:
        raise SystemExit("cross-filter/manual-refresh policy changed")
    filters = metadata.get("native_filter_configuration", [])
    if [item.get("name") for item in filters] != EXPECTED_FILTER_ORDER:
        raise SystemExit("native filter order changed")
    filter_by_name = {item["name"]: item for item in filters}
    dataset_by_chart_id = {
        chart_id: dataset_id
        for chart_id, _, _, dataset_id in EXPECTED_CHARTS.values()
    }
    for filter_name, expected_targets in EXPECTED_FILTER_TARGETS.items():
        item = filter_by_name[filter_name]
        targets = {
            (int(target["datasetId"]), target["column"]["name"])
            for target in item.get("targets", [])
        }
        if targets != expected_targets:
            raise SystemExit(f"native filter targets changed: {filter_name}")
        if set(item.get("cascadeParentIds", [])) != EXPECTED_CASCADE_PARENTS.get(
            filter_name, set()
        ):
            raise SystemExit(f"native filter cascade changed: {filter_name}")
        target_dataset_ids = {dataset_id for dataset_id, _ in expected_targets}
        expected_scope = {
            chart_id
            for chart_id, dataset_id in dataset_by_chart_id.items()
            if dataset_id in target_dataset_ids
        }
        if set(item.get("chartsInScope", [])) != expected_scope:
            raise SystemExit(f"native filter chart scope changed: {filter_name}")
        if set(item.get("tabsInScope", [])) != {
            chart_tab[chart_id] for chart_id in expected_scope
        }:
            raise SystemExit(f"native filter tab scope changed: {filter_name}")
        if item.get("defaultDataMask", {}).get("filterState"):
            raise SystemExit(f"native filter has a hidden default: {filter_name}")

    chart_configuration = metadata.get("chart_configuration", {})
    if set(chart_configuration) != {str(chart_id) for chart_id in expected_chart_ids}:
        raise SystemExit("cross-filter chart coverage is incomplete")
    if any(
        item.get("crossFilters", {}).get("scope") != "global"
        for item in chart_configuration.values()
    ):
        raise SystemExit("one or more cross-filter scopes are not global")

    print(
        f"dashboard_id={dashboard.id}|tabs=7|charts=29|filters=5|"
        f"owners=admin|published={dashboard.published}|refresh_frequency=0"
    )
    print(
        "validation_status=ok|live_counts="
        f"{'checked' if VALIDATE_LIVE_COUNTS else 'not_requested'}"
    )
