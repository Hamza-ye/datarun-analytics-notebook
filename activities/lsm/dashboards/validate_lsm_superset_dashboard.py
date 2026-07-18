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
            "reporting_form_name",
        },
    ),
    "lsm_field_progress_workday": (
        186,
        "workday_date",
        {"campaign_locations_reached_ratio", "daily_locations_reached"},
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
            "field_team_campaign_locations_reached_ratio",
            "field_team_campaign_start_locations",
            "field_team_campaign_locations_reached",
            "field_team_campaign_locations_remaining",
            "temporarily_managed_sources",
            "permanently_managed_sources",
            "initiative_managed_sources",
            "local_authority_managed_sources",
            "field_teams_reporting_community_support",
            "supporting_community_teams",
            "community_participants",
            "tires_collected",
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
            "breeding_source_inspections",
            "larval_result_inspections",
            "larval_positive_inspections",
            "larval_positivity_ratio",
            "intervention_recorded_inspections",
            "positive_inspections_with_intervention",
            "positive_source_intervention_coverage_ratio",
            "temphos_applied_inspections",
            "growth_regulator_applied_inspections",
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
        {
            "intervention_type_inspections",
            "larval_positive_intervention_type_inspections",
        },
        {
            "operational_supervisor_person_filter_label",
            "field_team_person_filter_label",
            "governorate_name",
            "district_name",
            "intervention_type_display_name",
        },
    ),
    "lsm_campaign_pulse_workday": (
        194,
        "workday_date",
        {
            "campaign_locations_reached_ratio",
            "campaign_start_locations",
            "campaign_locations_reached",
            "campaign_locations_remaining",
            "daily_locations_reached",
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
    "lsm_breeding_source_size_detail": (
        195,
        "workday_date",
        {"breeding_source_inspections"},
        {
            "operational_supervisor_person_filter_label",
            "field_team_person_filter_label",
            "governorate_name",
            "district_name",
            "length_band_axis_label",
            "width_band_axis_label",
        },
    ),
    "lsm_field_event_fact": (
        200,
        "workday_date",
        {
            "breeding_source_inspections",
            "reported_breeding_sources",
            "larval_result_inspections",
            "larval_positive_inspections",
            "larval_positivity_ratio",
            "intervention_recorded_inspections",
            "positive_inspections_with_intervention",
            "positive_source_intervention_coverage_ratio",
            "temphos_applied_inspections",
            "growth_regulator_applied_inspections",
        },
        {
            "operational_supervisor_person_filter_label",
            "field_team_person_filter_label",
            "governorate_name",
            "district_name",
            "breeding_source_type_name",
            "length_band_axis_label",
            "width_band_axis_label",
        },
    ),
    "lsm_village_workday_status": (
        201,
        "workday_date",
        {
            "campaign_start_locations",
            "campaign_locations_reached",
            "campaign_locations_remaining",
            "campaign_locations_reached_ratio",
            "daily_locations_reached",
        },
        {
            "campaign_observed_workday_flag",
            "operational_supervisor_person_filter_label",
            "field_team_person_filter_label",
            "governorate_name",
            "district_name",
            "target_org_unit_name",
        },
    ),
    "lsm_field_intervention_selection": (
        202,
        "workday_date",
        {"intervention_type_selections"},
        {
            "operational_supervisor_person_filter_label",
            "field_team_person_filter_label",
            "governorate_name",
            "district_name",
            "intervention_type_display_name",
        },
    ),
}

EXPECTED_CHARTS = {
    "O01": (635, "Campaign Locations Reached (%)", "big_number", 201),
    "O02": (636, "Campaign Locations Reached", "big_number", 201),
    "O03": (637, "Latest Workday Locations Reached", "big_number", 201),
    "O04": (638, "Field Team Reporting Coverage", "big_number", 201),
    "O05": (639, "Teams Covered By Supervisor Reports", "big_number", 194),
    "O06": (640, "Hours Since Latest Progress Report", "big_number", 194),
    "O07": (641, "Daily Locations Reached And Campaign Progress", "mixed_timeseries", 201),
    "O08": (664, "Campaign Start Locations", "big_number", 201),
    "O09": (665, "Campaign Locations Remaining", "big_number", 201),
    "O10": (666, "Latest Operational Report Time", "table", 194),
    "S02": (621, "Supervisor Report And Field Team Progress", "table", 187),
    "S06": (667, "Supervisor-Reported Breeding-Source Management", "echarts_timeseries_bar", 187),
    "S07": (668, "Community Support Reported By Supervisor", "echarts_timeseries_bar", 187),
    "S08": (669, "Tires Collected By Supervisor", "echarts_timeseries_bar", 187),
    "T01": (642, "Locations Reached By Team And Workday", "heatmap_v2", 201),
    "F04": (617, "Field Workload And Reported Outputs", "mixed_timeseries", 200),
    "S04": (623, "Team Progress For Management Feedback", "table", 187),
    "FR01": (643, "Breeding Sources Inspected", "echarts_timeseries_bar", 200),
    "FR02": (644, "Positivity By Breeding Source", "echarts_timeseries_bar", 200),
    "FR03": (645, "Positive Sources With Intervention (%)", "echarts_timeseries_bar", 200),
    "FR04": (646, "Positive Sources By Supervisor And Type", "heatmap_v2", 200),
    "FR05": (647, "Intervention Types By Workday", "echarts_timeseries_bar", 202),
    "FR06": (648, "Field-Applied Temphos (mL)", "echarts_timeseries_bar", 200),
    "FR07": (649, "Field-Applied Growth Regulator (g)", "echarts_timeseries_bar", 200),
    "FR08": (661, "Larval Positivity Counts By Breeding Source", "echarts_timeseries_bar", 200),
    "FR09": (662, "Intervention Counts By Breeding Source", "echarts_timeseries_bar", 200),
    "FR10": (663, "Product-Applied Inspections By Workday", "echarts_timeseries_bar", 200),
    "FR11": (670, "Breeding Sources By Length And Width", "heatmap_v2", 200),
    "E01": (628, "Entomology Visits And Observations", "echarts_timeseries_bar", 191),
    "E02": (629, "Entomology Positivity Measures", "echarts_timeseries_bar", 191),
    "E04": (631, "Collected Adults And Habitat Observations", "echarts_timeseries_bar", 191),
    "E03": (630, "Entomology Observation Summary", "table", 191),
    "L04": (650, "Reported Supply Movements - Grams", "echarts_timeseries_bar", 188),
    "L05": (651, "Reported Supply Movements - mL", "echarts_timeseries_bar", 188),
    "L02": (626, "Larvicide Movement Reporting Context", "table", 188),
    "Q01": (632, "Open Data Quality Issues", "echarts_timeseries_bar", 190),
    "Q02": (633, "Data Quality Drill-Through", "table", 190),
    "RAW01": (673, "مصادر التوالد الكبيرة", "table", 196),
    "TP02": (677, "Target Reporting Status By Workday", "echarts_timeseries_bar", 201),
    "TP03": (678, "Planned And Actual Workdays", "heatmap_v2", 201),
    "TP04": (679, "Target Reporting And Field Results", "table", 201),
}

# Headline cards and compact drill/lineage tables receive compatible filters
# without pretending every cell is a navigation control. Visuals with a
# selectable dimension plus the two principal supervisor/team tables must emit
# cross-filters.
EMIT_FILTER_REQUIRED_CHART_IDS = {
    617,
    621,
    623,
    628,
    629,
    631,
    632,
    641,
    643,
    644,
    645,
    647,
    648,
    649,
    650,
    651,
    661,
    662,
    663,
    667,
    668,
    669,
    677,
    678,
    679,
}

# Superset's dashboard editor persists Big Number and native heatmap charts as
# native-filter receivers without dashboard cross-filter emitter entries.
# Their shared dimensions remain filterable; supported bars, mixed charts, and
# tables retain explicit global cross-filter emission.
RECEIVE_ONLY_CROSS_FILTER_CHART_IDS = {
    635,
    636,
    637,
    638,
    639,
    640,
    642,
    646,
    664,
    665,
    670,
}

EXPECTED_TABS = {
    "TAB-lsm-campaign-overview": (
        "Campaign Overview",
        {635, 636, 637, 638, 639, 640, 641, 664, 665, 666},
    ),
    "TAB-lsm-supervisor-progress": (
        "Supervisor Progress",
        {621, 667, 668, 669},
    ),
    "TAB-lsm-team-progress": (
        "Team Progress",
        {642, 617, 623, 677, 678, 679},
    ),
    "TAB-lsm-field-risk-response": (
        "Breeding Sources And Field Interventions",
        {643, 644, 645, 646, 647, 648, 649, 661, 662, 663, 670},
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
    "TAB-IfyW7-eM8kpFiGC_N098H": (
        "Raw Data",
        {673},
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
        (191, "governorate_name"),
        (194, "governorate_name"),
        (200, "governorate_name"),
        (201, "governorate_name"),
        (202, "governorate_name"),
    },
    "District": {
        (191, "district_name"),
        (194, "district_name"),
        (200, "district_name"),
        (201, "district_name"),
        (202, "district_name"),
    },
    "Operational Supervisor": {
        (185, "operational_supervisor_person_filter_label"),
        (200, "operational_supervisor_person_filter_label"),
        (201, "operational_supervisor_person_filter_label"),
        (202, "operational_supervisor_person_filter_label"),
    },
    "Team": {
        (185, "field_team_person_filter_label"),
        (187, "field_team_person_filter_label"),
        (188, "field_team_person_filter_label"),
        (194, "field_team_person_filter_label"),
        (200, "field_team_person_filter_label"),
        (201, "field_team_person_filter_label"),
        (202, "field_team_person_filter_label"),
    },
    "Workday": {
        (185, "workday_date"),
        (187, "workday_date"),
        (188, "workday_date"),
        (190, "workday_date"),
        (194, "workday_date"),
        (200, "workday_date"),
        (201, "workday_date"),
        (202, "workday_date"),
    },
}
EXPECTED_CASCADE_PARENTS = {
    "District": {"NATIVE_FILTER-LSM-governorate"},
    "Operational Supervisor": {"NATIVE_FILTER-LSM-governorate"},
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


SAVED_METRIC_LABELS = {
    "campaign_locations_reached": "Campaign Locations Reached",
    "campaign_locations_reached_ratio": "Campaign Locations Reached (%)",
    "campaign_locations_remaining": "Campaign Locations Remaining",
    "campaign_start_locations": "Campaign Start Locations",
    "daily_locations_reached": "Daily Locations Reached",
    "field_reporting_coverage_ratio": "Field Team Reporting Coverage (%)",
    "breeding_source_inspections": "Breeding-Source Inspections",
    "growth_regulator_applied_inspections": (
        "Growth-Regulator-Applied Inspections"
    ),
    "indoor_lsm_inspections": "Indoor LSM Inspections",
    "intervention_recorded_inspections": "Inspections With Intervention",
    "intervention_type_selections": "Inspections",
    "larval_positive_inspections": "Larval-Positive Inspections",
    "larval_result_inspections": "Inspections With Larval Result",
    "positive_inspections_with_intervention": (
        "Positive Inspections With Intervention"
    ),
    "reported_breeding_sources": "Reported Breeding Sources",
    "sample_collected_inspections": "Inspections With Sample Collected",
    "temphos_applied_inspections": "Temphos-Applied Inspections",
}


def metric_label(metric):
    if isinstance(metric, str):
        return SAVED_METRIC_LABELS.get(metric, metric)
    return metric.get("label")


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
        or owner_names(dashboard) != {"adel", "admin"}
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
        expected_owners = {"adel"} if chart_id == 673 else {"admin"}
        if owner_names(chart) != expected_owners:
            raise SystemExit(f"chart owner mismatch: {chart_id}")
        params = json.loads(chart.params or "{}")
        serialized = json.dumps(params).lower()
        visible_metric_labels = [
            metric_label(metric)
            for key in ("metric", "metrics", "metrics_b")
            for metric in (
                params.get(key, [])
                if isinstance(params.get(key, []), list)
                else [params.get(key)]
            )
            if metric is not None
        ]
        visible_text = " | ".join(
            [chart.slice_name, *visible_metric_labels]
        ).lower()
        if any(
            forbidden in visible_text
            for forbidden in (
                "go-live",
                "snapshot",
                "direct field",
                "direct-field",
                "habitat details",
                "adult classification details",
                "response reported",
                "positive with response",
            )
        ):
            raise SystemExit(
                f"technical vocabulary leaked into chart presentation: {chart_id}"
            )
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
    if [metric_label(metric) for metric in r02.get("metrics", [])] != [
        "Configured Reporting Teams",
        "Reporting Teams",
    ] or r02.get("groupby") != ["reporting_form_name"] or r02.get(
        "stack"
    ) is not None:
        raise SystemExit("R02 form/workday reporting semantics changed")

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

    for chart_id in (*range(635, 641), 664, 665):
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
        or [
            metric_label(metric)
            for metric in overview_context["queries"][0].get("metrics", [])
        ]
        != ["Daily Locations Reached"]
        or [
            metric_label(metric)
            for metric in overview_context["queries"][1].get("metrics", [])
        ]
        != ["Campaign Locations Reached (%)"]
    ):
        raise SystemExit("overview mixed chart does not preserve both axes")

    for chart_id, expected_x_axis, expected_groupby, expected_metric in (
        (
            642,
            "workday_date",
            "field_team_person_filter_label",
            "Daily Locations Reached",
        ),
        (
            646,
            "breeding_source_type_name",
            "operational_supervisor_person_filter_label",
            "Larval-Positive Inspections",
        ),
        (
            670,
            "width_band_axis_label",
            "length_band_axis_label",
            "breeding_source_inspections",
        ),
        (
            678,
            "workday_name",
            "planned_workday_name",
            "Daily Locations Reached",
        ),
    ):
        params = json.loads(db.session.get(Slice, chart_id).params)
        if (
            params.get("viz_type") != "heatmap_v2"
            or params.get("x_axis") != expected_x_axis
            or params.get("groupby") != expected_groupby
            or params.get("metric") != expected_metric
        ):
            raise SystemExit(f"native heatmap presentation changed: {chart_id}")

    intervention = json.loads(db.session.get(Slice, 647).params)
    if (
        intervention.get("stack") is not None
        or intervention.get("groupby") != ["intervention_type_display_name"]
        or [
            metric_label(metric) for metric in intervention.get("metrics", [])
        ]
        != ["Inspections"]
    ):
        raise SystemExit("multi-select intervention types changed or were stacked")

    target_status = json.loads(db.session.get(Slice, 677).params)
    if (
        target_status.get("stack") != "Stack"
        or target_status.get("groupby") != ["reporting_status_label"]
        or target_status.get("metrics") != ["campaign_start_locations"]
    ):
        raise SystemExit("target reporting-status presentation changed")

    target_table = json.loads(db.session.get(Slice, 679).params)
    if target_table.get("groupby") != [
        "operational_supervisor_person_filter_label",
        "field_team_person_filter_label",
        "target_org_unit_name",
        "planned_workday_name",
        "workday_name",
        "reporting_status_label",
    ] or target_table.get("metrics") != [
        "field_submissions",
        "reported_breeding_sources",
        "breeding_source_inspections",
        "larval_positive_inspections",
        "larval_positivity_ratio",
        "intervention_recorded_inspections",
    ]:
        raise SystemExit("target reporting/results table changed")

    team_table = json.loads(db.session.get(Slice, 623).params)
    team_metric_labels = {
        metric_label(metric) for metric in team_table.get("metrics", [])
    }
    for required_metric in (
        "Campaign Start Locations",
        "Campaign Locations Reached",
        "Campaign Locations Remaining",
        "Campaign Locations Reached (%)",
    ):
        if required_metric not in team_metric_labels:
            raise SystemExit(
                f"team table omits required progress metric: {required_metric}"
            )

    exact_time = json.loads(db.session.get(Slice, 666).params)
    exact_time_labels = {
        metric.get("label")
        for metric in exact_time.get("metrics", [])
        if isinstance(metric, dict)
    }
    if exact_time_labels != {
        "Latest Field Team Report",
        "Latest Supervisor Report",
        "Latest Operational Report",
    }:
        raise SystemExit("exact operational reporting-time table changed")

    expected_multi_metrics = {
        661: {"Inspections With Larval Result", "Larval-Positive Inspections"},
        662: {
            "Breeding-Source Inspections",
            "Inspections With Intervention",
            "Larval-Positive Inspections",
            "Positive Inspections With Intervention",
        },
        663: {
            "Temphos-Applied Inspections",
            "Growth-Regulator-Applied Inspections",
        },
        667: {
            "Temporary Management (Drainage)",
            "Permanent Management (Filling/Removal)",
            "Managed Through Community Initiatives",
            "Managed Through Local Authorities",
        },
        668: {
            "Field Teams Reporting Community Support",
            "Supporting Community Teams",
            "Community Participants",
        },
        669: {"Tires Collected"},
    }
    for chart_id, expected_metrics in expected_multi_metrics.items():
        params = json.loads(db.session.get(Slice, chart_id).params)
        if {
            metric_label(metric) for metric in params.get("metrics", [])
        } != expected_metrics:
            raise SystemExit(f"management measure set changed: {chart_id}")

    for chart_id, label in (
        (648, "Temphos Applied (mL)"),
        (649, "Growth Regulator Applied (g)"),
    ):
        params = json.loads(db.session.get(Slice, chart_id).params)
        if [
            metric_label(metric) for metric in params.get("metrics", [])
        ] != [label]:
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
    if (
        len(component_chart_ids) != 41
        or set(component_chart_ids) != expected_chart_ids
    ):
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

    for principal_table_id in (621, 623, 679):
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
    if metadata.get("filter_bar_orientation") != "HORIZONTAL":
        raise SystemExit("horizontal native-filter orientation changed")
    filters = metadata.get("native_filter_configuration", [])
    if [item.get("name") for item in filters] != EXPECTED_FILTER_ORDER:
        raise SystemExit("native filter order changed")
    filter_by_name = {item["name"]: item for item in filters}
    scope_errors = []
    for filter_name, expected_targets in EXPECTED_FILTER_TARGETS.items():
        item = filter_by_name[filter_name]
        targets = {
            (int(target["datasetId"]), target["column"]["name"])
            for target in item.get("targets", [])
        }
        if targets != expected_targets:
            raise SystemExit(
                f"native filter targets changed: {filter_name}|"
                f"missing={sorted(expected_targets - targets)}|"
                f"unexpected={sorted(targets - expected_targets)}"
            )
        if set(item.get("cascadeParentIds", [])) != EXPECTED_CASCADE_PARENTS.get(
            filter_name, set()
        ):
            raise SystemExit(f"native filter cascade changed: {filter_name}")
        expected_scope = {
            chart_id for chart_id, _, _, _ in EXPECTED_CHARTS.values()
        }
        actual_scope = set(item.get("chartsInScope", []))
        if actual_scope != expected_scope:
            scope_errors.append(
                f"native filter chart scope changed: {filter_name}|"
                f"missing={sorted(expected_scope - actual_scope)}|"
                f"unexpected={sorted(actual_scope - expected_scope)}"
            )
        expected_tab_scope = set(EXPECTED_TABS)
        actual_tab_scope = set(item.get("tabsInScope", []))
        if actual_tab_scope != expected_tab_scope:
            scope_errors.append(
                f"native filter tab scope changed: {filter_name}|"
                f"missing={sorted(expected_tab_scope - actual_tab_scope)}|"
                f"unexpected={sorted(actual_tab_scope - expected_tab_scope)}"
            )
        if item.get("defaultDataMask", {}).get("filterState"):
            raise SystemExit(f"native filter has a hidden default: {filter_name}")

    if scope_errors:
        raise SystemExit("\n".join(scope_errors))

    chart_configuration = metadata.get("chart_configuration", {})
    expected_configuration_ids = {
        str(chart_id)
        for chart_id in expected_chart_ids - RECEIVE_ONLY_CROSS_FILTER_CHART_IDS
    }
    actual_configuration_ids = set(chart_configuration)
    if actual_configuration_ids != expected_configuration_ids:
        raise SystemExit(
            "cross-filter chart coverage changed|"
            f"missing={sorted(expected_configuration_ids - actual_configuration_ids)}|"
            f"unexpected={sorted(actual_configuration_ids - expected_configuration_ids)}"
        )
    if any(
        item.get("crossFilters", {}).get("scope") != "global"
        for item in chart_configuration.values()
    ):
        raise SystemExit("one or more cross-filter scopes are not global")

    print(
        f"dashboard_id={dashboard.id}|tabs=8|active_charts=41|"
        f"layout_charts=41|filters=5|"
        f"owners=adel,admin|published={dashboard.published}|refresh_frequency=0"
    )
    print(
        "validation_status=ok|live_counts="
        f"{'checked' if VALIDATE_LIVE_COUNTS else 'not_requested'}"
    )
