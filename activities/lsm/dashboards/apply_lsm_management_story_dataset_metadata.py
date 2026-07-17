"""Apply checked Superset metadata to the LSM management-story datasets.

Run inside the Superset application container after MCP creates the four exact
virtual datasets. The caller supplies the saved IDs; this script does not
discover assets or alter charts, dashboards, filters, or layout.

Required environment variable:

LSM_MANAGEMENT_STORY_DATASET_IDS='{
  "lsm_campaign_pulse_workday": 1,
  "lsm_field_risk_response_workday": 2,
  "lsm_field_intervention_category_workday": 3,
  "lsm_breeding_source_size_detail": 4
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
            "campaign_locations_reached_ratio": (
                "SUM(cumulative_snapshot_target_count)::numeric / NULLIF(SUM(go_live_target_count), 0)",
                "Campaign-start locations reached divided by the stable Campaign Start Target List in one workday bucket.",
                ".2%",
            ),
            "campaign_locations_reached": (
                "SUM(cumulative_snapshot_target_count)",
                "Campaign-start locations with accepted field work through the displayed workday.",
                "",
            ),
            "campaign_start_locations": (
                "SUM(go_live_target_count)",
                "Stable Campaign Start Target List location count in one workday bucket.",
                "",
            ),
            "campaign_locations_remaining": (
                "GREATEST(SUM(go_live_target_count) - SUM(cumulative_snapshot_target_count), 0)",
                "Campaign-start locations not yet reached through the displayed workday; not a behind-target grade.",
                "",
            ),
            "daily_locations_reached": (
                "SUM(daily_distinct_target_count)",
                "Distinct target locations with accepted field work during the displayed workday.",
                "",
            ),
            "Daily Locations Reached": (
                "SUM(daily_distinct_target_count)",
                "Presentation alias required by the native team/workday heatmap; calculation matches daily_locations_reached.",
                "",
            ),
            "configured_field_teams": (
                "COUNT(DISTINCT CASE WHEN configured_current_team_flag THEN field_team_uid END)",
                "Current configured field teams in the displayed workday and filter scope.",
                "",
            ),
            "field_teams_reporting": (
                "COUNT(DISTINCT CASE WHEN field_reporting_team_flag THEN field_team_uid END)",
                "Field teams with accepted field-work reporting in the displayed workday.",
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
            "July 2026 observed breeding-source risk and field intervention by workday, supervisor, "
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
            "breeding_source_inspections": (
                "SUM(inspected_detail_count)",
                "Observed breeding-source inspection records in the displayed scope.",
                "",
            ),
            "reported_breeding_habitats": (
                "SUM(reported_breeding_habitat_count)",
                "Source-reported breeding habitat count; distinct from inspection records.",
                "",
            ),
            "larval_result_inspections": (
                "SUM(larval_presence_answered_detail_count)",
                "Breeding-source inspections with an applicable recorded larval-presence result.",
                "",
            ),
            "larval_positive_inspections": (
                "SUM(larval_positive_detail_count)",
                "Breeding-source inspections with recorded larval presence.",
                "",
            ),
            "Larval-Positive Inspections": (
                "SUM(larval_positive_detail_count)",
                "Presentation alias required by the native supervisor/source heatmap; calculation matches larval_positive_inspections.",
                "",
            ),
            "larval_positivity_ratio": (
                "SUM(larval_positive_detail_count)::numeric / NULLIF(SUM(larval_presence_answered_detail_count), 0)",
                "Larval-positive inspections divided by inspections with an applicable recorded larval-presence result.",
                ".2%",
            ),
            "intervention_recorded_inspections": (
                "SUM(intervention_recorded_detail_count)",
                "Breeding-source inspections with a selected intervention type or a positive field-applied product quantity.",
                "",
            ),
            "inspection_intervention_coverage_ratio": (
                "SUM(intervention_recorded_detail_count)::numeric / NULLIF(SUM(inspected_detail_count), 0)",
                "Inspections with a recorded intervention divided by all inspected breeding-source records; operational coverage, not epidemiological impact.",
                ".2%",
            ),
            "positive_inspections_with_intervention": (
                "SUM(positive_with_intervention_detail_count)",
                "Larval-positive inspections with a selected intervention type or positive product application.",
                "",
            ),
            "positive_source_intervention_coverage_ratio": (
                "SUM(positive_with_intervention_detail_count)::numeric / NULLIF(SUM(larval_positive_detail_count), 0)",
                "Larval-positive inspections with an intervention divided by all larval-positive inspections.",
                ".2%",
            ),
            "temphos_applied_inspections": (
                "SUM(temphos_applied_detail_count)",
                "Breeding-source inspections reporting a positive Temphos application quantity.",
                "",
            ),
            "reported_temphos_ml": (
                "SUM(reported_temphos_ml)",
                "Field-applied Temphos quantity in millilitres.",
                ".2f",
            ),
            "growth_regulator_applied_inspections": (
                "SUM(growth_regulator_applied_detail_count)",
                "Breeding-source inspections reporting a positive growth-regulator application quantity.",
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
            "type. Habitat, positivity-denominator, and product-quantity "
            "measures are intentionally absent."
        ),
        "grain": (
            "field-risk row and resolved intervention type"
        ),
        "datetime_columns": {"workday_date"},
        "metrics": {
            "intervention_type_inspections": (
                "SUM(intervention_detail_count)",
                "Distinct breeding-source inspections reporting the intervention type; one inspection may report multiple types.",
                "",
            ),
            "larval_positive_intervention_type_inspections": (
                "SUM(larval_positive_intervention_detail_count)",
                "Larval-positive breeding-source inspections reporting the intervention type.",
                "",
            ),
        },
    },
    "lsm_breeding_source_size_detail": {
        "description": (
            "One production breeding-source inspection with categorical "
            "length, width, and depth for source types where those questions "
            "apply. It does not calculate area, volume, estimated size, or a "
            "large-source classification."
        ),
        "grain": (
            "one size-applicable production breeding-source inspection"
        ),
        "datetime_columns": {"workday_date"},
        "metrics": {
            "breeding_source_inspections": (
                "SUM(inspected_detail_count)",
                "Size-applicable production breeding-source inspection records in the displayed scope.",
                "",
            ),
        },
    },
}


ACRONYMS = {"id": "ID", "json": "JSON", "ml": "mL", "uid": "UID"}

VERBOSE_NAMES = {
    "go_live_target_count": "Campaign Start Locations",
    "cumulative_snapshot_target_count": "Campaign Locations Reached",
    "daily_distinct_target_count": "Daily Locations Reached",
    "inspected_detail_count": "Breeding-Source Inspections",
    "larval_presence_answered_detail_count": "Inspections With Larval Result",
    "larval_positive_detail_count": "Larval-Positive Inspections",
    "intervention_selected_detail_count": "Inspections With Intervention Type Selected",
    "intervention_recorded_detail_count": "Inspections With Intervention",
    "positive_with_intervention_detail_count": "Positive Inspections With Intervention",
    "temphos_applied_detail_count": "Temphos-Applied Inspections",
    "growth_regulator_applied_detail_count": "Growth-Regulator-Applied Inspections",
    "intervention_category_code": "Intervention Type Code",
    "intervention_category_option_uid": "Intervention Type Option UID",
    "intervention_category_name": "Source Intervention Type Name",
    "intervention_type_display_name": "Intervention Type",
    "intervention_category_status": "Intervention Type Status",
    "intervention_raw_values": "Source Intervention Values",
    "intervention_detail_count": "Inspections With Intervention Type",
    "larval_positive_intervention_detail_count": (
        "Larval-Positive Inspections With Intervention Type"
    ),
    "length_band_code": "Length Band Code",
    "length_band_name": "Length Band",
    "length_band_axis_label": "Length Band",
    "width_band_code": "Width Band Code",
    "width_band_name": "Width Band",
    "width_band_axis_label": "Width Band",
    "depth_band_code": "Depth Band Code",
    "depth_band_name": "Depth Band",
}


def label_for(name):
    if name in VERBOSE_NAMES:
        return VERBOSE_NAMES[name]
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
            "Stored distinct-inspection intervention-type counts used only to "
            "feed the thin type companion; not a measure to sum."
        ),
        "reported_temphos_ml": (
            "Field-applied Temphos quantity in millilitres at the declared grain."
        ),
        "reported_growth_regulator_grams": (
            "Field-applied growth-regulator quantity in grams at the declared grain."
        ),
        "intervention_raw_values": (
            "Observed submitted intervention labels retained as trace context "
            "after resolution to the stable intervention-type code."
        ),
        "length_band_axis_label": (
            "Operationally ordered categorical length-band label used by the "
            "size heatmap; not an exact measurement."
        ),
        "width_band_axis_label": (
            "Operationally ordered categorical width-band label used by the "
            "size heatmap; not an exact measurement."
        ),
        "depth_band_name": (
            "Readable submitted categorical breeding-source depth band; not "
            "an exact measurement."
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

        metadata_result = dataset.fetch_metadata()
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
            f"added={len(metadata_result.added)}|"
            f"removed={len(metadata_result.removed)}|"
            f"modified={len(metadata_result.modified)}|"
            f"missing_col_desc=0|managed_metrics={len(spec['metrics'])}"
        )

    db.session.commit()
