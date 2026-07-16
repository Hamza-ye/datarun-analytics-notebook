"""Validate the saved July 2026 LSM Superset datasets, charts, and dashboard."""

import json
import os

from sqlalchemy import text
from superset.app import create_app


DASHBOARD_TITLE = "LSM July 2026 - Daily Operations"
DASHBOARD_SLUG = "lsm-july-2026-daily-operations"

EXPECTED_DATASETS = {
    "lsm_submission_status_workday": {
        "id": 185,
        "main_dttm_col": "workday_date",
        "metrics": {
            "configured_reporting_teams",
            "observed_reporting_teams",
            "production_submissions",
            "reported_targets",
            "not_yet_observed_team_workdays",
            "submission_warning_rows",
        },
        "identity_columns": {
            "operational_supervisor_occupant_first_names",
            "operational_supervisor_occupant_logins",
            "operational_supervisor_person_filter_label",
            "reporting_team_occupant_first_names",
            "reporting_team_occupant_logins",
            "reporting_team_person_filter_label",
            "field_team_occupant_first_names",
            "field_team_occupant_logins",
            "field_team_person_filter_label",
        },
    },
    "lsm_field_progress_workday": {
        "id": 186,
        "main_dttm_col": "workday_date",
        "metrics": {
            "snapshot_progress_ratio",
            "live_progress_ratio",
            "daily_targets_worked",
            "field_production_submissions",
            "breeding_source_details",
            "reported_breeding_habitats",
            "field_larval_positivity_ratio",
            "field_reported_temphos_ml",
            "field_reported_growth_regulator_grams",
        },
        "identity_columns": {
            "template_code",
            "operational_supervisor_occupant_first_names",
            "operational_supervisor_occupant_logins",
            "operational_supervisor_person_filter_label",
            "field_team_occupant_first_names",
            "field_team_occupant_logins",
            "field_team_person_filter_label",
        },
    },
    "lsm_supervision_progress_workday": {
        "id": 187,
        "main_dttm_col": "workday_date",
        "metrics": {
            "expected_managed_teams",
            "reported_managed_teams",
            "missing_managed_teams",
            "direct_snapshot_progress_ratio",
        },
        "identity_columns": {
            "template_code",
            "operational_supervisor_occupant_first_names",
            "operational_supervisor_occupant_logins",
            "operational_supervisor_person_filter_label",
            "field_team_occupant_first_names",
            "field_team_occupant_logins",
            "field_team_person_filter_label",
        },
    },
    "lsm_larvicide_reported_workday": {
        "id": 188,
        "main_dttm_col": "workday_date",
        "metrics": {
            "movement_details",
            "native_reported_quantity",
            "normalized_reported_quantity",
            "larvicide_diagnostic_rows",
        },
        "identity_columns": {
            "template_code",
            "operational_supervisor_occupant_first_names",
            "operational_supervisor_occupant_logins",
            "operational_supervisor_person_filter_label",
            "field_team_occupant_first_names",
            "field_team_occupant_logins",
            "field_team_person_filter_label",
        },
    },
    "lsm_field_intervention_workday": {
        "id": 189,
        "main_dttm_col": "workday_date",
        "metrics": {"intervention_details"},
        "identity_columns": {
            "template_code",
            "operational_supervisor_person_filter_label",
            "field_team_occupant_first_names",
            "field_team_occupant_logins",
            "field_team_person_filter_label",
        },
    },
    "lsm_data_quality_issue": {
        "id": 190,
        "main_dttm_col": "source_date",
        "metrics": {"open_issue_rows", "affected_submissions", "affected_details"},
        "identity_columns": {
            "template_code",
            "operational_supervisor_occupant_first_names",
            "operational_supervisor_occupant_logins",
            "operational_supervisor_person_filter_label",
            "submitting_team_occupant_first_names",
            "submitting_team_occupant_logins",
            "submitting_team_person_filter_label",
            "selected_team_occupant_first_names",
            "selected_team_occupant_logins",
            "selected_team_person_filter_label",
            "workday_date",
        },
    },
    "lsm_entomology_observation_summary": {
        "id": 191,
        "main_dttm_col": "latest_source_date",
        "metrics": {
            "entomology_visits",
            "habitat_positivity_ratio",
            "entomology_larval_positivity_ratio",
            "adult_positivity_ratio",
            "adult_mosquitoes_collected",
        },
        "identity_columns": {
            "operational_supervisor_occupant_first_names",
            "operational_supervisor_occupant_logins",
            "operational_supervisor_person_filter_label",
            "submitting_team_occupant_first_names",
            "submitting_team_occupant_logins",
            "submitting_team_person_filter_label",
        },
    },
}

EXPECTED_CHARTS = {
    "Operational Freshness By Form And Team": (610, "table", 185),
    "Configured And Observed Team-Workdays": (611, "echarts_timeseries_bar", 185),
    "Production Submissions By Form And Workday": (612, "echarts_timeseries_bar", 185),
    "Readiness And Reporting Matrix": (613, "table", 185),
    "Snapshot And Live Cumulative Progress": (614, "echarts_timeseries_line", 186),
    "Daily Targets Worked": (615, "echarts_timeseries_bar", 186),
    "Field Team Progress Review": (616, "table", 186),
    "Field Workload And Reported Outputs": (617, "mixed_timeseries", 186),
    "Intervention Mix": (618, "echarts_timeseries_bar", 189),
    "Form Entry Duration And Time Issues": (619, "table", 186),
    "Supervisor Reporting Coverage": (620, "echarts_timeseries_bar", 187),
    "Supervisor And Direct Progress Comparison": (621, "table", 187),
    "Supervisor Report Ratio Difference": (622, "table", 187),
    "Team Progress For Management Feedback": (623, "table", 187),
    "Reported Management Outputs": (624, "table", 187),
    "Larvicide Reported Quantities": (625, "table", 188),
    "Larvicide Movement Reporting Context": (626, "table", 188),
    "Larvicide Reporting Diagnostics": (627, "table", 188),
    "Entomology Visits And Detail Activity": (628, "echarts_timeseries_bar", 191),
    "Entomology Positivity Measures": (629, "echarts_timeseries_bar", 191),
    "Entomology Observation Summary": (630, "table", 191),
    "Collected Adults And Habitat Observations": (631, "echarts_timeseries_bar", 191),
    "Open Data Quality Issues": (632, "echarts_timeseries_bar", 190),
    "Data Quality Drill-Through": (633, "table", 190),
}

EXPECTED_FILTERS = {
    "Workday",
    "Governorate",
    "District",
    "Operational Supervisor",
    "Team",
}

EXPECTED_FILTER_TARGETS = {
    "Workday": {
        (185, "workday_date"),
        (186, "workday_date"),
        (187, "workday_date"),
        (188, "workday_date"),
        (189, "workday_date"),
        (190, "workday_date"),
    },
    "Governorate": {
        (186, "governorate_name"),
        (189, "governorate_name"),
        (191, "governorate_name"),
    },
    "District": {
        (186, "district_name"),
        (189, "district_name"),
        (191, "district_name"),
    },
    "Operational Supervisor": {
        (185, "operational_supervisor_person_filter_label"),
        (186, "operational_supervisor_person_filter_label"),
        (187, "operational_supervisor_person_filter_label"),
        (188, "operational_supervisor_person_filter_label"),
        (189, "operational_supervisor_person_filter_label"),
        (190, "operational_supervisor_person_filter_label"),
        (191, "operational_supervisor_person_filter_label"),
    },
    "Team": {
        (185, "field_team_person_filter_label"),
        (186, "field_team_person_filter_label"),
        (187, "field_team_person_filter_label"),
        (188, "field_team_person_filter_label"),
        (189, "field_team_person_filter_label"),
    },
}

EXPECTED_CASCADE_PARENTS = {
    "District": {"NATIVE_FILTER-LSM-governorate"},
    "Team": {"NATIVE_FILTER-LSM-supervisor"},
}

EXPECTED_TABS = {
    "TAB-lsm-freshness": {
        "title": "Freshness And Readiness",
        "chart_ids": {610, 611, 613},
    },
    "TAB-lsm-daily-operations": {
        "title": "Daily Observed Operations",
        "chart_ids": {612, 615, 626, 628},
    },
    "TAB-lsm-field-progress": {
        "title": "Field Progress And Pace",
        "chart_ids": {614, 617, 618, 619},
    },
    "TAB-lsm-supervision": {
        "title": "Supervision And Direct-Field Reconciliation",
        "chart_ids": {620, 621, 622, 624},
    },
    "TAB-lsm-larvicide": {
        "title": (
            "Larvicide Reporting — reported quantities, not inventory balance"
        ),
        "chart_ids": {625, 627},
    },
    "TAB-lsm-entomology": {
        "title": "Entomology",
        "chart_ids": {629, 630, 631},
    },
    "TAB-lsm-feedback": {
        "title": "Team And Supervisor Progress For Feedback",
        "chart_ids": {616, 623},
    },
    "TAB-lsm-quality": {
        "title": "Data Quality And Lineage",
        "chart_ids": {632, 633},
    },
}

EXPECTED_TAB_ORDER = list(EXPECTED_TABS)

VALIDATE_LIVE_COUNTS = os.environ.get("LSM_VALIDATE_LIVE_COUNTS") == "1"


def dataset_row_count(dataset):
    sql = dataset.sql or f'SELECT * FROM "{dataset.schema}"."{dataset.table_name}"'
    with dataset.database.get_sqla_engine() as engine:
        with engine.connect() as connection:
            return connection.execute(
                text(f"SELECT count(*) FROM ({sql}) lsm_dataset")
            ).scalar_one()


def owner_names(asset):
    return {owner.username for owner in asset.owners}


app = create_app()

with app.app_context():
    from superset.extensions import db
    from superset.connectors.sqla.models import SqlaTable
    from superset.models.dashboard import Dashboard
    from superset.models.slice import Slice

    dashboard = (
        db.session.query(Dashboard)
        .filter(Dashboard.dashboard_title == DASHBOARD_TITLE)
        .one_or_none()
    )
    if dashboard is None:
        raise SystemExit("missing LSM dashboard")
    if dashboard.id != 194 or dashboard.slug != DASHBOARD_SLUG:
        raise SystemExit(
            f"unexpected dashboard identity: {dashboard.id}|{dashboard.slug}"
        )
    if dashboard.published:
        raise SystemExit("dashboard must remain unpublished for user review")
    if owner_names(dashboard) != {"admin"}:
        raise SystemExit(f"dashboard owner mismatch: {owner_names(dashboard)}")

    dashboard_titles = {chart.slice_name for chart in dashboard.slices}
    if dashboard_titles != set(EXPECTED_CHARTS):
        raise SystemExit(
            f"dashboard chart mismatch: missing={set(EXPECTED_CHARTS)-dashboard_titles} "
            f"extra={dashboard_titles-set(EXPECTED_CHARTS)}"
        )

    for table_name, expected in EXPECTED_DATASETS.items():
        dataset = db.session.get(SqlaTable, expected["id"])
        if dataset is None:
            raise SystemExit(f"missing dataset ID {expected['id']}")
        if (
            dataset.table_name != table_name
            or dataset.schema != "lsm_work"
            or dataset.database_id != 1
        ):
            raise SystemExit(f"dataset identity mismatch: {dataset.id}")
        if dataset.main_dttm_col != expected["main_dttm_col"]:
            raise SystemExit(
                f"main datetime mismatch for {table_name}: {dataset.main_dttm_col}"
            )
        if owner_names(dataset) != {"admin"}:
            raise SystemExit(f"dataset owner mismatch: {table_name}")
        column_names = {column.column_name for column in dataset.columns}
        missing_identity_columns = expected["identity_columns"] - column_names
        if missing_identity_columns:
            raise SystemExit(
                f"missing management identity columns for {table_name}: "
                f"{missing_identity_columns}"
            )
        missing_descriptions = [
            column.column_name for column in dataset.columns if not column.description
        ]
        missing_labels = [
            column.column_name
            for column in dataset.columns
            if hasattr(column, "verbose_name") and not column.verbose_name
        ]
        if missing_descriptions or missing_labels:
            raise SystemExit(
                f"incomplete dataset metadata for {table_name}: "
                f"descriptions={missing_descriptions}, labels={missing_labels}"
            )
        metric_names = {metric.metric_name for metric in dataset.metrics}
        if not expected["metrics"].issubset(metric_names):
            raise SystemExit(
                f"missing metrics for {table_name}: {expected['metrics']-metric_names}"
            )
        rows = dataset_row_count(dataset) if VALIDATE_LIVE_COUNTS else "not_requested"
        if (
            VALIDATE_LIVE_COUNTS
            and table_name != "lsm_field_intervention_workday"
            and rows == 0
        ):
            raise SystemExit(f"unexpected empty checked dataset: {table_name}")
        print(
            f"dataset_id={dataset.id}|name={table_name}|rows={rows}|"
            f"columns={len(dataset.columns)}|managed_metrics={len(expected['metrics'])}|"
            f"owners={','.join(sorted(owner_names(dataset)))}"
        )

    chart_ids = set()
    for title, (expected_id, expected_viz, expected_dataset_id) in EXPECTED_CHARTS.items():
        chart = db.session.get(Slice, expected_id)
        if chart is None or chart.slice_name != title:
            raise SystemExit(f"missing or renamed chart: {expected_id}|{title}")
        if chart.viz_type != expected_viz or chart.datasource_id != expected_dataset_id:
            raise SystemExit(
                f"chart type/dataset mismatch: {title}|{chart.viz_type}|{chart.datasource_id}"
            )
        if owner_names(chart) != {"admin"}:
            raise SystemExit(f"chart owner mismatch: {title}")
        params = json.loads(chart.params or "{}")
        if params.get("datasource") != f"{expected_dataset_id}__table":
            raise SystemExit(f"chart datasource parameter mismatch: {title}")
        serialized = json.dumps(params).lower()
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
            raise SystemExit(f"technical time leaked into chart: {title}")
        if not params.get("emit_filter"):
            raise SystemExit(f"chart does not emit cross-filters: {title}")
        chart_ids.add(chart.id)
        print(
            f"chart_id={chart.id}|viz_type={chart.viz_type}|"
            f"dataset_id={chart.datasource_id}|owners=admin|title={title}"
        )

    r02 = json.loads(db.session.get(Slice, 611).params)
    if r02.get("metrics") != [
        "observed_reporting_teams",
        "not_yet_observed_team_workdays",
    ] or r02.get("stack") != "Stack":
        raise SystemExit("R02 is not the accepted observed/not-yet stacked chart")

    f01 = json.loads(db.session.get(Slice, 614).params)
    if f01.get("metrics") != ["snapshot_progress_ratio", "live_progress_ratio"]:
        raise SystemExit("F01 does not preserve snapshot/live progress")

    f04 = json.loads(db.session.get(Slice, 617).params)
    if (
        f04.get("x_axis") != "workday_date"
        or f04.get("seriesType") != "bar"
        or f04.get("seriesTypeB") != "line"
        or not f04.get("metrics")
        or not f04.get("metrics_b")
    ):
        raise SystemExit("F04 is not the accepted native mixed presentation")

    l01 = json.loads(db.session.get(Slice, 625).params)
    if l01.get("metrics") != [
        "native_reported_quantity",
        "normalized_reported_quantity",
    ]:
        raise SystemExit("L01 does not preserve native/normalized quantities")

    e02 = json.loads(db.session.get(Slice, 629).params)
    if e02.get("metrics") != [
        "habitat_positivity_ratio",
        "entomology_larval_positivity_ratio",
        "adult_positivity_ratio",
    ]:
        raise SystemExit("E02 positivity measures changed")

    position = json.loads(dashboard.position_json or "{}")
    chart_components = [
        item
        for item in position.values()
        if isinstance(item, dict) and item.get("type") == "CHART"
    ]
    component_chart_ids = [item.get("meta", {}).get("chartId") for item in chart_components]
    if len(component_chart_ids) != 24 or set(component_chart_ids) != chart_ids:
        raise SystemExit("dashboard layout does not contain each chart exactly once")

    markdown_components = [
        item
        for item in position.values()
        if isinstance(item, dict) and item.get("type") == "MARKDOWN"
    ]
    if markdown_components:
        raise SystemExit("dashboard contains prohibited manual/note markdown")

    tabs_components = [
        item
        for item in position.values()
        if isinstance(item, dict) and item.get("type") == "TABS"
    ]
    if len(tabs_components) != 1:
        raise SystemExit("dashboard must contain exactly one native tabs component")
    tabs_component = tabs_components[0]
    if tabs_component.get("children") != EXPECTED_TAB_ORDER:
        raise SystemExit("dashboard tab order changed")
    if position.get("GRID_ID", {}).get("children") != [tabs_component["id"]]:
        raise SystemExit("dashboard grid must contain only the native tabs component")

    chart_tab = {}
    for tab_id, expected_tab in EXPECTED_TABS.items():
        tab = position.get(tab_id)
        if tab is None or tab.get("type") != "TAB":
            raise SystemExit(f"missing dashboard tab: {tab_id}")
        if tab.get("meta", {}).get("text") != expected_tab["title"]:
            raise SystemExit(f"dashboard tab title changed: {tab_id}")
        tab_chart_ids = {
            item.get("meta", {}).get("chartId")
            for item in chart_components
            if tab_id in item.get("parents", [])
        }
        if tab_chart_ids != expected_tab["chart_ids"]:
            raise SystemExit(
                f"dashboard tab chart mismatch: {tab_id}|{tab_chart_ids}"
            )
        for chart_id in tab_chart_ids:
            chart_tab[chart_id] = tab_id

    if set(chart_tab) != chart_ids:
        raise SystemExit("one or more charts are outside the deferred tabs")

    metadata = json.loads(dashboard.json_metadata or "{}")
    if not metadata.get("cross_filters_enabled"):
        raise SystemExit("dashboard cross-filtering is disabled")
    filters = metadata.get("native_filter_configuration", [])
    filter_names = {item.get("name") for item in filters}
    if filter_names != EXPECTED_FILTERS:
        raise SystemExit(
            f"native filter mismatch: missing={EXPECTED_FILTERS-filter_names} "
            f"extra={filter_names-EXPECTED_FILTERS}"
        )
    if any(item.get("filterType") == "filter_time" for item in filters):
        raise SystemExit("unsafe dashboard-wide source-date filter was automated")
    if any(item.get("defaultDataMask", {}).get("filterState") for item in filters):
        raise SystemExit("native filter defaults hide current scope")
    filter_by_name = {item.get("name"): item for item in filters}
    for filter_name, expected_targets in EXPECTED_FILTER_TARGETS.items():
        item = filter_by_name[filter_name]
        installed_targets = {
            (
                int(target.get("datasetId")),
                target.get("column", {}).get("name"),
            )
            for target in item.get("targets", [])
        }
        if installed_targets != expected_targets:
            raise SystemExit(
                f"native filter target mismatch: {filter_name}|"
                f"installed={installed_targets}|expected={expected_targets}"
            )
        expected_parents = EXPECTED_CASCADE_PARENTS.get(filter_name, set())
        if set(item.get("cascadeParentIds", [])) != expected_parents:
            raise SystemExit(
                f"native filter cascade mismatch: {filter_name}"
            )
    for item in filters:
        expected_tabs_in_scope = {
            chart_tab[chart_id]
            for chart_id in item.get("chartsInScope", [])
        }
        if set(item.get("tabsInScope", [])) != expected_tabs_in_scope:
            raise SystemExit(
                f"native filter tab scope mismatch: {item.get('name')}"
            )

    chart_configuration = metadata.get("chart_configuration", {})
    if set(chart_configuration) != {str(chart_id) for chart_id in chart_ids}:
        raise SystemExit("dashboard cross-filter chart coverage is incomplete")
    if any(
        item.get("crossFilters", {}).get("scope") != "global"
        for item in chart_configuration.values()
    ):
        raise SystemExit("one or more chart cross-filter scopes are not global")

    print(
        f"dashboard_id={dashboard.id}|slug={dashboard.slug}|charts=24|"
        f"filters={len(filters)}|owners=admin|published={dashboard.published}"
    )
    print(
        "validation_status=ok|live_counts="
        f"{'checked' if VALIDATE_LIVE_COUNTS else 'not_requested'}"
    )
