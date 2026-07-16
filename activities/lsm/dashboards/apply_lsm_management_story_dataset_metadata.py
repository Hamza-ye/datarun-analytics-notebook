"""Apply checked Superset metadata to the LSM management-story datasets.

Run inside the Superset application container after MCP creates the three exact
virtual datasets. The caller supplies the saved IDs; this script does not
discover assets or alter charts, dashboards, filters, or layout.

Required environment variable:

LSM_MANAGEMENT_STORY_DATASET_IDS='{
  "lsm_campaign_pulse_workday": 1,
  "lsm_field_risk_response_workday": 2,
  "lsm_field_intervention_category_workday": 3
}'
"""

import json
import os

from superset.app import create_app


DATABASE_ID = 1
EXPECTED_DATASETS = {
    "lsm_campaign_pulse_workday": {
        "description": (
            "July 2026 aggregate-safe campaign progress, field reporting, and "
            "supervision coverage pulse by workday and the existing field-team "
            "scope. Future configured days are excluded only after preserving "
            "all denominator rows."
        ),
        "grain": "existing field-progress row with reporting-coverage context",
        "datetime_columns": {
            "workday_date",
            "latest_field_source_date",
            "latest_field_submission_created_date",
            "latest_field_finished_entry_time",
            "latest_supervision_source_date",
            "latest_supervision_submission_created_date",
            "latest_supervision_finished_entry_time",
            "latest_progress_reporting_time",
        },
        "metrics": {
            "snapshot_progress_ratio": (
                "SUM(cumulative_snapshot_target_count)::numeric / NULLIF(SUM(go_live_target_count), 0)",
                "Cumulative distinct snapshot targets divided by the stable go-live denominator in one workday bucket.",
                ".2%",
            ),
            "cumulative_snapshot_targets": (
                "SUM(cumulative_snapshot_target_count)",
                "Cumulative distinct go-live snapshot targets reached through the displayed workday.",
                "",
            ),
            "go_live_snapshot_targets": (
                "SUM(go_live_target_count)",
                "Stable go-live snapshot target denominator in one workday bucket.",
                "",
            ),
            "daily_targets_worked": (
                "SUM(daily_distinct_target_count)",
                "Distinct targets worked during the displayed workday.",
                "",
            ),
            "configured_field_teams": (
                "COUNT(DISTINCT CASE WHEN configured_current_team_flag THEN field_team_uid END)",
                "Current configured field teams in the displayed workday and filter scope.",
                "",
            ),
            "field_teams_reporting": (
                "COUNT(DISTINCT CASE WHEN field_reporting_team_flag THEN field_team_uid END)",
                "Field teams with direct production reporting in the displayed workday.",
                "",
            ),
            "field_reporting_coverage_ratio": (
                "COUNT(DISTINCT CASE WHEN field_reporting_team_flag THEN field_team_uid END)::numeric / NULLIF(COUNT(DISTINCT CASE WHEN configured_current_team_flag THEN field_team_uid END), 0)",
                "Field teams reporting divided by current configured field teams; reporting visibility, not a performance grade.",
                ".2%",
            ),
            "teams_with_supervisor_report": (
                "COUNT(DISTINCT CASE WHEN supervisor_reported_team_flag THEN field_team_uid END)",
                "Field teams covered by a supervision report in the displayed workday.",
                "",
            ),
            "supervision_reporting_coverage_ratio": (
                "COUNT(DISTINCT CASE WHEN supervisor_reported_team_flag THEN field_team_uid END)::numeric / NULLIF(COUNT(DISTINCT CASE WHEN configured_current_team_flag THEN field_team_uid END), 0)",
                "Teams covered by a supervision report divided by current configured field teams; reporting visibility, not a grade.",
                ".2%",
            ),
            "hours_since_latest_progress_report": (
                "EXTRACT(EPOCH FROM (CURRENT_TIMESTAMP::timestamp - MAX(latest_progress_reporting_time))) / 3600.0",
                "Elapsed hours since the latest direct-field or supervision submission in the displayed scope, using database current time without reinterpreting the stored timestamp.",
                ".1f",
            ),
        },
    },
    "lsm_field_risk_response_workday": {
        "description": (
            "July 2026 observed field risk and response by workday, supervisor, "
            "field team, target, geography, and breeding-source type. "
            "Positivity inputs and Temphos millilitres versus growth-regulator "
            "grams remain separate."
        ),
        "grain": (
            "workday, supervisor, field team, target, geography, and "
            "breeding-source type"
        ),
        "datetime_columns": {
            "workday_date",
            "latest_source_date",
            "latest_submission_created_date",
            "latest_start_entry_time",
            "latest_finished_entry_time",
        },
        "metrics": {
            "inspected_details": (
                "SUM(inspected_detail_count)",
                "Observed breeding-source detail events in the displayed scope.",
                "",
            ),
            "reported_breeding_habitats": (
                "SUM(reported_breeding_habitat_count)",
                "Source-reported breeding habitat count; distinct from inspected detail events.",
                "",
            ),
            "larval_positive_details": (
                "SUM(larval_positive_detail_count)",
                "Details with recorded larval presence.",
                "",
            ),
            "larval_positivity_ratio": (
                "SUM(larval_positive_detail_count)::numeric / NULLIF(SUM(larval_presence_answered_detail_count), 0)",
                "Larval-positive details divided by details with an applicable answered presence value.",
                ".2%",
            ),
            "response_reported_details": (
                "SUM(response_reported_detail_count)",
                "Details reporting an intervention category or a positive field-applied product quantity.",
                "",
            ),
            "field_response_coverage_ratio": (
                "SUM(response_reported_detail_count)::numeric / NULLIF(SUM(inspected_detail_count), 0)",
                "Details with a reported field response divided by inspected details; an operational coverage measure, not epidemiological impact.",
                ".2%",
            ),
            "positive_with_response_details": (
                "SUM(positive_with_response_detail_count)",
                "Larval-positive details with a reported intervention or positive product application.",
                "",
            ),
            "positive_response_coverage_ratio": (
                "SUM(positive_with_response_detail_count)::numeric / NULLIF(SUM(larval_positive_detail_count), 0)",
                "Larval-positive details with a reported response divided by larval-positive details.",
                ".2%",
            ),
            "temphos_applied_details": (
                "SUM(temphos_applied_detail_count)",
                "Details reporting a positive Temphos application quantity.",
                "",
            ),
            "reported_temphos_ml": (
                "SUM(reported_temphos_ml)",
                "Field-applied Temphos quantity in millilitres.",
                ".2f",
            ),
            "growth_regulator_applied_details": (
                "SUM(growth_regulator_applied_detail_count)",
                "Details reporting a positive growth-regulator application quantity.",
                "",
            ),
            "reported_growth_regulator_grams": (
                "SUM(reported_growth_regulator_grams)",
                "Field-applied growth-regulator quantity in grams.",
                ".2f",
            ),
        },
    },
    "lsm_field_intervention_category_workday": {
        "description": (
            "July 2026 distinct field intervention-category counts by workday, "
            "supervisor, field team, target, geography, and breeding-source "
            "type. Direct habitat, positivity-denominator, and product-quantity "
            "measures are intentionally absent."
        ),
        "grain": (
            "field-risk row and resolved intervention category"
        ),
        "datetime_columns": {"workday_date"},
        "metrics": {
            "intervention_details": (
                "SUM(intervention_detail_count)",
                "Distinct field details reporting the intervention category; one detail may report multiple categories.",
                "",
            ),
            "larval_positive_intervention_details": (
                "SUM(larval_positive_intervention_detail_count)",
                "Larval-positive field details reporting the intervention category.",
                "",
            ),
        },
    },
}


ACRONYMS = {"id": "ID", "json": "JSON", "ml": "mL", "uid": "UID"}


def label_for(name):
    return " ".join(
        ACRONYMS.get(part, part.capitalize()) for part in name.split("_")
    )


def description_for(name, grain):
    exact = {
        "workday_date": (
            "Operational calendar date derived from activity start date and "
            "the team-selected workday order; not an Airbyte, event, or tall "
            "transformation timestamp."
        ),
        "operational_supervisor_person_filter_label": (
            "Management-readable current operational-supervisor label with "
            "occupant first names and a stable team-code disambiguator."
        ),
        "field_team_person_filter_label": (
            "Management-readable current field-team label with occupant first "
            "names and a stable team-code disambiguator."
        ),
        "intervention_category_counts_json": (
            "Stored distinct-detail intervention-category counts used only to "
            "feed the thin category companion; not a measure to sum."
        ),
        "reported_temphos_ml": (
            "Field-applied Temphos quantity in millilitres at the declared grain."
        ),
        "reported_growth_regulator_grams": (
            "Field-applied growth-regulator quantity in grams at the declared grain."
        ),
        "intervention_raw_values": (
            "Observed submitted intervention labels retained as trace context "
            "after resolution to the stable category code."
        ),
    }
    if name in exact:
        return exact[name]
    plain = name.replace("_", " ")
    if name.startswith("latest_"):
        return f"Latest operational {plain[7:]} at {grain} grain."
    if name.endswith("_uid"):
        return f"Stable DataRun UID for {plain[:-4]} at {grain} grain."
    if name.endswith("_code"):
        return f"Source or resolved code for {plain[:-5]} at {grain} grain."
    if name.endswith("_name"):
        return f"Readable name for {plain[:-5]} at {grain} grain."
    if name.endswith("_count"):
        return f"Count of {plain[:-6]} at {grain} grain."
    if name.endswith("_status"):
        return f"Visible status for {plain[:-7]} at {grain} grain."
    if name.endswith("_key"):
        return f"Stable technical key for {plain[:-4]} at {grain} grain."
    if name.endswith("_date") or name.endswith("_time"):
        return f"Operational {plain} at {grain} grain."
    return f"LSM operational {plain} carried at {grain} grain."


def parse_dataset_ids():
    raw = os.environ.get("LSM_MANAGEMENT_STORY_DATASET_IDS")
    if not raw:
        raise SystemExit("Set LSM_MANAGEMENT_STORY_DATASET_IDS before running")
    try:
        values = {name: int(value) for name, value in json.loads(raw).items()}
    except (TypeError, ValueError, json.JSONDecodeError) as exc:
        raise SystemExit(f"Invalid dataset ID map: {exc}") from exc
    if set(values) != set(EXPECTED_DATASETS):
        raise SystemExit(
            "Dataset ID map must contain exactly "
            f"{sorted(EXPECTED_DATASETS)}"
        )
    if len(set(values.values())) != len(values) or any(value <= 0 for value in values.values()):
        raise SystemExit("Dataset IDs must be distinct positive integers")
    return values


DATASET_IDS = parse_dataset_ids()
app = create_app()

with app.app_context():
    from superset import db
    from superset.connectors.sqla.models import SqlaTable, SqlMetric

    for dataset_name, spec in EXPECTED_DATASETS.items():
        dataset = db.session.get(SqlaTable, DATASET_IDS[dataset_name])
        if dataset is None:
            raise SystemExit(f"Dataset {DATASET_IDS[dataset_name]} not found")
        if (
            dataset.table_name != dataset_name
            or dataset.database_id != DATABASE_ID
            or dataset.schema != "lsm_work"
        ):
            raise SystemExit(
                f"Unexpected dataset boundary for {DATASET_IDS[dataset_name]}: "
                f"{dataset.table_name}|{dataset.database_id}|{dataset.schema}"
            )

        if not dataset.columns:
            dataset.fetch_metadata()
        dataset.description = spec["description"]
        dataset.main_dttm_col = "workday_date"

        for column in dataset.columns:
            column.description = description_for(column.column_name, spec["grain"])
            if hasattr(column, "verbose_name"):
                column.verbose_name = label_for(column.column_name)
            column.is_dttm = column.column_name in spec["datetime_columns"]

        existing = {metric.metric_name: metric for metric in dataset.metrics}
        for metric_name, (expression, description, d3format) in spec["metrics"].items():
            metric = existing.get(metric_name)
            if metric is None:
                metric = SqlMetric(metric_name=metric_name, table_id=dataset.id)
                db.session.add(metric)
            metric.expression = expression
            metric.description = description
            metric.d3format = d3format
            if hasattr(metric, "verbose_name"):
                metric.verbose_name = label_for(metric_name)

        db.session.flush()
        missing_descriptions = [
            column.column_name for column in dataset.columns if not column.description
        ]
        if missing_descriptions:
            raise SystemExit(
                f"Missing column descriptions for {dataset_name}: "
                f"{missing_descriptions}"
            )
        print(
            f"{dataset.id}|{dataset.table_name}|columns={len(dataset.columns)}|"
            f"missing_col_desc=0|managed_metrics={len(spec['metrics'])}"
        )

    db.session.commit()
