"""Apply checked metadata to the seven LSM Superset virtual datasets.

Run inside the Superset application container after MCP creates the datasets.
The caller must provide exact saved IDs; the script never discovers or guesses
an asset by name.

Required environment variables:

LSM_SUPERSET_DATABASE_ID=<confirmed datarun_meta database ID>
LSM_SUPERSET_DATASET_IDS='{"lsm_submission_status_workday": 1, ...}'
"""

import json
import os

from superset.app import create_app


DATASETS = {
    "lsm_submission_status_workday": {
        "description": (
            "July 2026 LSM form/team/workday readiness and production reporting "
            "status. Configured zero rows remain visible and do not imply "
            "lateness or poor performance."
        ),
        "grain": "form, reporting team, operational supervisor, and selected workday",
        "main_dttm_col": "workday_date",
        "datetime_columns": {
            "workday_date",
            "latest_source_date",
            "latest_submission_created_date",
            "latest_start_entry_time",
            "latest_finished_entry_time",
        },
        "calculated_columns": {
            "reporting_form_name": (
                "CASE operational_role "
                "WHEN 'field_work' THEN 'Field Team Report' "
                "WHEN 'supervision' THEN 'Supervisor Report' "
                "WHEN 'larvicide_movement' THEN 'Larvicide Movement Report' "
                "ELSE operational_role END",
                "Management-readable reporting form derived from the stable operational role.",
                "Reporting Form",
            ),
        },
        "metrics": [
            (
                "configured_reporting_teams",
                "COUNT(DISTINCT CASE WHEN configured_current_team_flag THEN reporting_team_uid END)",
                "Configured reporting teams in the displayed workday/form context.",
                "",
            ),
            (
                "observed_reporting_teams",
                "COUNT(DISTINCT CASE WHEN reporting_status = 'observed' THEN reporting_team_uid END)",
                "Reporting teams with production observations in the displayed workday/form context.",
                "",
            ),
            (
                "production_submissions",
                "SUM(production_submission_count)",
                "Production submissions at the displayed form/team/workday grain.",
                "",
            ),
            (
                "reported_targets",
                "SUM(distinct_reported_target_count)",
                "Distinct targets reported in the displayed workday groups; do not sum across workdays as cumulative progress.",
                "",
            ),
            (
                "not_yet_observed_team_workdays",
                "COUNT(*) FILTER (WHERE reporting_status = 'not_yet_observed')",
                "Configured team/workday rows with no production observation; this is not a lateness label.",
                "",
            ),
            (
                "submission_warning_rows",
                "COUNT(*) FILTER (WHERE metric_quality_status <> 'valid')",
                "Submission-status rows carrying visible diagnostic context.",
                "",
            ),
        ],
    },
    "lsm_field_progress_workday": {
        "description": (
            "July 2026 field-team LSM progress by team, target geography, and "
            "selected workday. Campaign Start and Current Target Lists "
            "remain separate."
        ),
        "grain": "field team, target governorate, target district, and selected workday",
        "main_dttm_col": "workday_date",
        "datetime_columns": {
            "workday_date",
            "latest_source_date",
            "latest_submission_created_date",
            "latest_start_entry_time",
            "latest_finished_entry_time",
        },
        "metrics": [
            (
                "campaign_locations_reached_ratio",
                "SUM(cumulative_snapshot_target_count)::numeric / NULLIF(SUM(go_live_target_count), 0)",
                "Campaign-start locations reached divided by the stable Campaign Start Target List. Group or filter to one workday.",
                ".2%",
            ),
            (
                "current_target_locations_reached_ratio",
                "SUM(cumulative_live_target_count)::numeric / NULLIF(SUM(live_target_count), 0)",
                "Current target-list locations reached divided by the Current Target List. Group or filter to one workday.",
                ".2%",
            ),
            (
                "daily_locations_reached",
                "SUM(daily_distinct_target_count)",
                "Distinct target locations with field work in the displayed workday groups.",
                "",
            ),
            (
                "field_team_reports",
                "SUM(production_submission_count)",
                "Accepted field-team work-form submissions.",
                "",
            ),
            (
                "breeding_source_inspections",
                "SUM(breeding_source_detail_count)",
                "Breeding-source inspection records, distinct from the habitat total entered by the team.",
                "",
            ),
            (
                "reported_breeding_habitats",
                "SUM(reported_breeding_habitat_count)",
                "Source-reported breeding habitat count from field-team forms.",
                "",
            ),
            (
                "field_larval_positivity_ratio",
                "SUM(larval_positive_detail_count)::numeric / NULLIF(SUM(larval_presence_answered_detail_count), 0)",
                "Larval-positive inspections divided by inspections with an applicable recorded result.",
                ".2%",
            ),
            (
                "field_reported_temphos_ml",
                "SUM(reported_temphos_ml)",
                "Temphos quantity reported in field work, in millilitres.",
                ".2f",
            ),
            (
                "field_reported_growth_regulator_grams",
                "SUM(reported_growth_regulator_grams)",
                "Growth-regulator quantity reported in field work, in grams.",
                ".2f",
            ),
        ],
    },
    "lsm_supervision_progress_workday": {
        "description": (
            "July 2026 supervisor/selected-field-team/workday reporting and "
            "field-team reconciliation. Supervisor-reported, derived, and field-team progress "
            "remain separate and are not blended into a score."
        ),
        "grain": "operational supervisor, selected field team, and selected workday",
        "main_dttm_col": "workday_date",
        "datetime_columns": {
            "workday_date",
            "latest_report_source_date",
            "latest_report_submission_created_date",
            "latest_report_finished_entry_time",
            "latest_direct_source_date",
            "latest_direct_submission_created_date",
        },
        "metrics": [
            (
                "expected_managed_teams",
                "COUNT(DISTINCT CASE WHEN current_managed_team_flag THEN field_team_uid END)",
                "Current managed field teams; group by operational supervisor and workday.",
                "",
            ),
            (
                "reported_managed_teams",
                "COUNT(DISTINCT CASE WHEN current_managed_team_flag AND observation_status = 'observed' THEN field_team_uid END)",
                "Current managed field teams with a selected latest supervision report; group by supervisor and workday.",
                "",
            ),
            (
                "missing_managed_teams",
                "GREATEST(COUNT(DISTINCT CASE WHEN current_managed_team_flag THEN field_team_uid END) - COUNT(DISTINCT CASE WHEN current_managed_team_flag AND observation_status = 'observed' THEN field_team_uid END), 0)",
                "Expected current managed teams minus teams with a report; this is reporting visibility, not a performance grade.",
                "",
            ),
            (
                "field_team_campaign_locations_reached_ratio",
                "SUM(direct_cumulative_snapshot_target_count)::numeric / NULLIF(SUM(direct_go_live_target_count), 0)",
                "Campaign-start locations reached according to field-team forms. Group or filter to one workday.",
                ".2%",
            ),
            (
                "field_team_campaign_start_locations",
                "SUM(direct_go_live_target_count)",
                "Campaign Start Target List locations for the displayed field-team or supervisor scope.",
                "",
            ),
            (
                "field_team_campaign_locations_reached",
                "SUM(direct_cumulative_snapshot_target_count)",
                "Campaign-start locations reached according to field-team forms.",
                "",
            ),
            (
                "field_team_campaign_locations_remaining",
                "GREATEST(SUM(direct_go_live_target_count) - SUM(direct_cumulative_snapshot_target_count), 0)",
                "Campaign-start locations not yet reached; not a behind-target grade.",
                "",
            ),
            (
                "temporarily_managed_sources",
                "SUM(temporarily_managed_habitats)",
                "Supervisor-reported breeding sources managed temporarily during the workday.",
                "",
            ),
            (
                "permanently_managed_sources",
                "SUM(permanently_managed_habitats)",
                "Supervisor-reported breeding sources managed permanently during the workday.",
                "",
            ),
            (
                "initiative_managed_sources",
                "SUM(initiatively_managed_habitats)",
                "Supervisor-reported breeding sources managed through community initiatives during the workday.",
                "",
            ),
            (
                "local_authority_managed_sources",
                "SUM(local_authorities_managed_habitats)",
                "Supervisor-reported breeding sources managed through local authorities during the workday.",
                "",
            ),
            (
                "tires_collected",
                "SUM(total_tires_collected)",
                "Supervisor-reported tires collected during the workday.",
                "",
            ),
            (
                "field_teams_reporting_community_support",
                "COUNT(DISTINCT CASE WHEN COALESCE(community_initiative_teams, 0) > 0 OR COALESCE(community_initiative_team_members, 0) > 0 THEN field_team_uid END)",
                "Field teams whose supervisor report records supporting community teams or participants.",
                "",
            ),
            (
                "supporting_community_teams",
                "SUM(community_initiative_teams)",
                "Supervisor-reported community teams supporting field work during the workday.",
                "",
            ),
            (
                "community_participants",
                "SUM(community_initiative_team_members)",
                "Supervisor-reported participants in supporting community teams during the workday.",
                "",
            ),
        ],
    },
    "lsm_larvicide_reported_workday": {
        "description": (
            "July 2026 reported larvicide movement quantities by supervisor, "
            "applicable selected team, workday, product, native unit, base "
            "unit, and movement. Opening/closing are supervisor-level and "
            "legitimately omit selected team. This is not an inventory balance "
            "or custody ledger."
        ),
        "grain": "supervisor, applicable selected field team, workday, product, native unit, base unit, and movement",
        "main_dttm_col": "workday_date",
        "datetime_columns": {
            "workday_date",
            "latest_source_date",
            "latest_submission_created_date",
            "latest_finished_entry_time",
        },
        "metrics": [
            (
                "movement_records",
                "SUM(movement_detail_count)",
                "Reported larvicide movement records.",
                "",
            ),
            (
                "native_reported_quantity",
                "SUM(reported_single_field_native_quantity)",
                "Reported applicable quantity in the submitted native unit; group by product, native unit, and movement.",
                ".2f",
            ),
            (
                "normalized_reported_quantity",
                "SUM(reported_single_field_normalized_quantity)",
                "Accepted product-specific base-unit quantity; never combine grams and millilitres.",
                ".2f",
            ),
            (
                "larvicide_diagnostic_rows",
                "SUM(missing_applicable_quantity_row_count + nonapplicable_quantity_row_count + negative_quantity_row_count + journal_candidate_delta_row_count)",
                "Visible field-applicability and consistency diagnostics; not inventory variance.",
                "",
            ),
        ],
    },
    "lsm_entomology_observation_summary": {
        "description": (
            "July 2026 indoor/outdoor entomology observations with explicit "
            "phase and compatible surveillance context. It does not claim "
            "causal campaign effect."
        ),
        "grain": "phase, form, surveillance context, station, target, supervisor, and submitting team",
        "main_dttm_col": "latest_source_date",
        "datetime_columns": {
            "first_source_date",
            "latest_source_date",
            "latest_submission_created_date",
            "latest_finished_entry_time",
        },
        "metrics": [
            (
                "entomology_visits",
                "SUM(visit_count)",
                "Entomology visits in compatible phase and collection context.",
                "",
            ),
            (
                "habitat_positivity_ratio",
                "SUM(habitats_positive_count) / NULLIF(SUM(habitats_explored_count), 0)",
                "Positive indoor habitats divided by explored habitats in compatible groups.",
                ".2%",
            ),
            (
                "entomology_larval_positivity_ratio",
                "SUM(larval_positive_detail_count)::numeric / NULLIF(SUM(larval_presence_answered_detail_count), 0)",
                "Larval-positive outdoor details divided by answered applicable details.",
                ".2%",
            ),
            (
                "adult_positivity_ratio",
                "SUM(adult_positive_visit_count)::numeric / NULLIF(SUM(adult_presence_answered_visit_count), 0)",
                "Adult-positive indoor visits divided by visits with an answered adult-presence value.",
                ".2%",
            ),
            (
                "adult_mosquitoes_collected",
                "SUM(adult_mosquitoes_collected)",
                "Adult mosquitoes collected in the displayed compatible method/mode context.",
                "",
            ),
        ],
    },
    "lsm_data_quality_issue": {
        "description": (
            "Open July 2026 LSM data-quality issues at issue-code plus affected "
            "lineage grain. Warnings remain visible and do not exclude metric "
            "rows or become a performance score."
        ),
        "grain": "issue code and affected lineage key",
        "main_dttm_col": "source_date",
        "datetime_columns": {
            "source_date",
            "submission_created_date",
            "workday_date",
        },
        "metrics": [
            (
                "open_issue_rows",
                "COUNT(*)",
                "Open issue-code and affected-lineage rows.",
                "",
            ),
            (
                "affected_submissions",
                "COUNT(DISTINCT submission_uid)",
                "Submissions affected by visible issue rows.",
                "",
            ),
            (
                "affected_details",
                "COUNT(DISTINCT detail_event_id)",
                "Detail events affected by visible issue rows.",
                "",
            ),
        ],
    },
    "lsm_field_intervention_workday": {
        "description": (
            "Exploded intervention-category companion over the checked field "
            "progress surface. Empty before applicable field production values "
            "is a valid state."
        ),
        "grain": "field progress row and intervention category",
        "main_dttm_col": "workday_date",
        "datetime_columns": {"workday_date"},
        "metrics": [
            (
                "intervention_details",
                "SUM(intervention_detail_count)",
                "Field details reporting the intervention category; one detail may contribute to multiple categories.",
                "",
            )
        ],
    },
}


COLUMN_OVERRIDES = {
    "activity_uid": "Fixed DataRun activity UID for the July 2026 LSM activity.",
    "template_uid": "DataRun template UID owning the displayed row.",
    "workday_option_uid": "Option UID selected by the team for the operational workday.",
    "workday_code": "Code of the team-selected operational workday.",
    "workday_name": "Display label of the team-selected operational workday.",
    "workday_sort_order": "Metadata sort order of the selected operational workday.",
    "workday_date": "Operational calendar date derived from the activity start date plus the selected workday order; not a submission, Airbyte, event, or tall timestamp.",
    "go_live_target_count": "Stable insert-once go-live snapshot target denominator at this row grain.",
    "live_target_count": "Current live target count at rebuild time at this row grain.",
    "cumulative_snapshot_target_count": "Distinct snapshot targets observed up to and including this workday.",
    "cumulative_live_target_count": "Distinct current-live targets observed up to and including this workday.",
    "cumulative_snapshot_progress_ratio": "Cumulative snapshot targets divided by the stable go-live denominator for this row.",
    "source_reported_performance_ratio": "Cumulative performance ratio reported directly by the supervisor form.",
    "derived_reported_covered_ratio": "Covered divided by covered plus remaining using supervisor-reported components.",
    "direct_cumulative_snapshot_progress_percent": "Direct-field snapshot progress multiplied by 100; not the supervisor-reported ratio.",
    "reported_single_field_native_quantity": "Applicable reported larvicide quantity in the submitted native unit.",
    "reported_single_field_normalized_quantity": "Applicable reported larvicide quantity converted to the accepted product-specific base unit.",
    "base_unit_code": "Accepted product-specific normalized unit code; grams and millilitres are never combined.",
    "unit_multiplier": "Multiplier from the submitted product/unit combination to its accepted base unit.",
    "product_unit_status": "Whether the product and native-unit combination has an accepted normalization mapping.",
    "selected_team_management_status": "Selected-team reachability when Team is applicable; opening/closing use selected_team_not_applicable_for_movement.",
    "entomology_phase": "Explicit entomology phase such as pre-campaign; it is not a causal effect label.",
    "issue_severity": "Visible issue severity: warning or unresolved; not a performance grade.",
    "issue_status": "Current issue state; operational surfaces currently emit open issues.",
    "issue_detail": "Plain-language explanation of the detected issue.",
    "lineage_key": "Stable affected lineage identifier at the declared lineage type.",
    "operational_supervisor_occupant_first_names": "Ordered current occupant first names for the operational supervisor team; multiple occupants are delimiter-joined without selecting a primary person.",
    "operational_supervisor_occupant_logins": "Ordered current occupant logins for the operational supervisor team; retained in the dataset for identification and reconciliation.",
    "operational_supervisor_occupant_user_uids": "Ordered stable app-user UIDs for current operational supervisor team occupants.",
    "operational_supervisor_person_filter_label": "Management-readable operational supervisor filter label with occupant first names first and a stable team-code disambiguator.",
    "reporting_team_occupant_first_names": "Ordered current occupant first names for the reporting team.",
    "reporting_team_occupant_logins": "Ordered current occupant logins for the reporting team; retained in the dataset.",
    "reporting_team_occupant_user_uids": "Ordered stable app-user UIDs for current reporting-team occupants.",
    "reporting_team_person_filter_label": "Management-readable reporting-team filter label with occupant first names first and a stable team-code disambiguator.",
    "field_team_occupant_first_names": "Ordered current occupant first names for the field team.",
    "field_team_occupant_logins": "Ordered current occupant logins for the field team; retained in the dataset.",
    "field_team_occupant_user_uids": "Ordered stable app-user UIDs for current field-team occupants.",
    "field_team_person_filter_label": "Management-readable field-team filter label with occupant first names first and a stable team-code disambiguator.",
    "submitting_team_occupant_first_names": "Ordered current occupant first names for the submitting team.",
    "submitting_team_occupant_logins": "Ordered current occupant logins for the submitting team; retained in the dataset.",
    "submitting_team_occupant_user_uids": "Ordered stable app-user UIDs for current submitting-team occupants.",
    "submitting_team_person_filter_label": "Management-readable submitting-team filter label with occupant first names first and a stable team-code disambiguator.",
    "selected_team_occupant_first_names": "Ordered current occupant first names for the selected team when that role applies.",
    "selected_team_occupant_logins": "Ordered current occupant logins for the selected team; retained in the dataset.",
    "selected_team_occupant_user_uids": "Ordered stable app-user UIDs for current selected-team occupants.",
    "selected_team_person_filter_label": "Management-readable selected-team label with occupant first names first and a stable team-code disambiguator.",
}


LABEL_ACRONYMS = {
    "id": "ID",
    "json": "JSON",
    "lsm": "LSM",
    "ml": "mL",
    "uid": "UID",
}

LABEL_OVERRIDES = {
    "go_live_target_count": "Campaign Start Locations",
    "live_target_count": "Current Target List Locations",
    "daily_distinct_target_count": "Daily Locations Reached",
    "daily_snapshot_target_count": "Daily Campaign-Start Locations Reached",
    "daily_live_target_count": "Daily Current-List Locations Reached",
    "cumulative_snapshot_target_count": "Campaign Locations Reached",
    "cumulative_live_target_count": "Current-List Locations Reached",
    "direct_go_live_target_count": "Campaign Start Locations",
    "direct_live_target_count": "Current Target List Locations",
    "direct_cumulative_snapshot_target_count": "Campaign Locations Reached",
    "direct_cumulative_live_target_count": "Current-List Locations Reached",
    "direct_cumulative_snapshot_progress_percent": (
        "Campaign Locations Reached (%)"
    ),
    "direct_production_submission_count": "Field Team Reports",
    "direct_breeding_source_detail_count": "Breeding-Source Inspections",
    "latest_direct_source_date": "Latest Field Team Source Date",
    "latest_direct_submission_created_date": "Latest Field Team Report",
    "breeding_source_detail_count": "Breeding-Source Inspections",
    "larval_presence_answered_detail_count": "Inspections With Larval Result",
    "larval_positive_detail_count": "Larval-Positive Inspections",
    "indoor_lsm_detail_count": "Indoor LSM Inspections",
    "sample_collected_detail_count": "Inspections With Sample Collected",
    "movement_detail_count": "Movement Records",
    "report_detail_count": "Team Report Entries",
    "latest_report_submission_created_date": "Latest Supervisor Report",
    "habitat_detail_count": "Habitat Observations",
    "adult_classification_detail_count": "Adult Mosquito Observations",
    "total_detail_count": "Entomology Observations",
    "species_observation_detail_count": "Species Observations",
    "issue_detail": "Issue Description",
    "detail_event_id": "Affected Source Record ID",
    "campaign_locations_reached_ratio": "Campaign Locations Reached (%)",
    "current_target_locations_reached_ratio": (
        "Current Target List Locations Reached (%)"
    ),
    "field_team_campaign_locations_reached_ratio": (
        "Campaign Locations Reached (%)"
    ),
    "field_larval_positivity_ratio": "Larval Positivity (%)",
    "temporarily_managed_habitats": "Temporarily Managed Sources",
    "permanently_managed_habitats": "Permanently Managed Sources",
    "habitats_requiring_heavy_equipment": "Sources Requiring Heavy Equipment",
    "initiatively_managed_habitats": "Sources Managed Through Initiatives",
    "local_authorities_managed_habitats": (
        "Sources Managed Through Local Authorities"
    ),
    "total_tires_collected": "Tires Collected",
    "community_initiative_teams": "Supporting Community Teams",
    "community_initiative_team_members": "Community Participants",
    "official_initiative_parties_json": "Official/Community Supporting Parties",
}


def humanize(name):
    return name.replace("_", " ")


def label_for(name):
    if name in LABEL_OVERRIDES:
        return LABEL_OVERRIDES[name]
    return " ".join(
        LABEL_ACRONYMS.get(part, part.capitalize()) for part in name.split("_")
    )


def description_for(name, grain):
    if name in COLUMN_OVERRIDES:
        return COLUMN_OVERRIDES[name]
    if name.endswith("_key"):
        return f"Stable technical key for {humanize(name[:-4])} at {grain} grain."
    if name.endswith("_uid"):
        return f"DataRun unique identifier for {humanize(name[:-4])} at {grain} grain."
    if name.endswith("_code"):
        return f"Source or resolved code for {humanize(name[:-5])} at {grain} grain."
    if name.endswith("_name"):
        return f"Display name for {humanize(name[:-5])} at {grain} grain."
    if name.endswith("_seconds"):
        return f"Observed {humanize(name[:-8])} in seconds at {grain} grain."
    if name.endswith("_grams") or "_grams_" in name:
        return f"{humanize(name)} in grams at {grain} grain."
    if name.endswith("_ml") or "_ml_" in name:
        return f"{humanize(name)} in millilitres at {grain} grain."
    if name.endswith("_quantity"):
        return f"{humanize(name)} at {grain} grain; interpret only with its product and unit columns."
    if name.endswith("_ratio"):
        return f"Ratio for {humanize(name[:-6])} at {grain} grain; aggregate from its numerator and denominator."
    if name.endswith("_percent"):
        return f"Percentage for {humanize(name[:-8])} at {grain} grain; stored on a 0-100 scale."
    if name.endswith("_count"):
        return f"Count of {humanize(name[:-6])} at {grain} grain."
    if name.endswith("_flag"):
        return f"Boolean flag for {humanize(name[:-5])} at {grain} grain."
    if name.endswith("_status"):
        return f"Visible status for {humanize(name[:-7])} at {grain} grain."
    if name.endswith("_json"):
        return f"JSON representation of {humanize(name[:-5])} at {grain} grain; not a measure to sum."
    if name.endswith("_date") or name.endswith("_time") or "_date_" in name:
        return f"Operational {humanize(name)} at {grain} grain; not Airbyte or event/tall transformation time."
    if name.startswith("go_live_"):
        return f"Stable go-live snapshot {humanize(name[8:])} at {grain} grain."
    if name.startswith("live_"):
        return f"Current live-scope {humanize(name[5:])} at {grain} grain."
    if name.startswith("daily_"):
        return f"Selected-workday {humanize(name[6:])} at {grain} grain."
    if name.startswith("cumulative_"):
        return f"Cumulative-through-workday {humanize(name[11:])} at {grain} grain."
    if name.startswith("reported_"):
        return f"Source-reported {humanize(name[9:])} at {grain} grain."
    if name.startswith("direct_"):
        return f"Direct-field {humanize(name[7:])} at {grain} grain."
    if name.startswith("latest_") or name.startswith("first_"):
        return f"Operational {humanize(name)} at {grain} grain."
    return f"LSM operational field {humanize(name)} carried at {grain} grain."


def parse_required_ids():
    raw_database_id = os.environ.get("LSM_SUPERSET_DATABASE_ID")
    raw_dataset_ids = os.environ.get("LSM_SUPERSET_DATASET_IDS")
    if not raw_database_id or not raw_dataset_ids:
        raise SystemExit(
            "Set LSM_SUPERSET_DATABASE_ID and LSM_SUPERSET_DATASET_IDS before running"
        )
    try:
        database_id = int(raw_database_id)
        dataset_ids = json.loads(raw_dataset_ids)
    except (TypeError, ValueError, json.JSONDecodeError) as exc:
        raise SystemExit(f"Invalid dataset/database ID input: {exc}") from exc
    if set(dataset_ids) != set(DATASETS):
        missing = sorted(set(DATASETS) - set(dataset_ids))
        extra = sorted(set(dataset_ids) - set(DATASETS))
        raise SystemExit(f"Dataset ID map mismatch; missing={missing}, extra={extra}")
    normalized = {name: int(dataset_id) for name, dataset_id in dataset_ids.items()}
    if any(dataset_id <= 0 for dataset_id in normalized.values()):
        raise SystemExit("Every dataset ID must be a positive integer")
    if len(set(normalized.values())) != len(normalized):
        raise SystemExit("Dataset IDs must be unique")
    return database_id, normalized


def set_if_present(obj, attr, value):
    if hasattr(obj, attr):
        setattr(obj, attr, value)


DATABASE_ID, DATASET_IDS = parse_required_ids()
app = create_app()

with app.app_context():
    from superset import db
    from superset.connectors.sqla.models import SqlaTable, SqlMetric, TableColumn

    for dataset_name, spec in DATASETS.items():
        dataset_id = DATASET_IDS[dataset_name]
        dataset = db.session.get(SqlaTable, dataset_id)
        if dataset is None:
            raise SystemExit(f"Dataset {dataset_id} not found")
        if dataset.table_name != dataset_name:
            raise SystemExit(
                f"Dataset {dataset_id} is {dataset.table_name}, expected {dataset_name}"
            )
        if dataset.database_id != DATABASE_ID:
            raise SystemExit(
                f"Dataset {dataset_id} database is {dataset.database_id}, expected {DATABASE_ID}"
            )
        if dataset.schema != "lsm_work":
            raise SystemExit(
                f"Dataset {dataset_id} schema is {dataset.schema}, expected lsm_work"
            )

        # Creation already captured the checked physical columns. Avoid
        # re-executing complex virtual SQL merely to rediscover an unchanged
        # column list; only recover metadata when the saved dataset has none.
        if not dataset.columns:
            dataset.fetch_metadata()
        dataset.description = spec["description"]
        dataset.main_dttm_col = spec["main_dttm_col"]

        missing_descriptions = []
        missing_labels = []
        existing_columns = {
            column.column_name: column for column in dataset.columns
        }
        calculated_columns = spec.get("calculated_columns", {})
        for column_name, (
            expression,
            description,
            verbose_name,
        ) in calculated_columns.items():
            column = existing_columns.get(column_name)
            if column is None:
                column = TableColumn(
                    column_name=column_name,
                    type="VARCHAR",
                    table=dataset,
                )
                db.session.add(column)
            column.expression = expression
            column.description = description
            set_if_present(column, "verbose_name", verbose_name)
            column.groupby = True
            column.filterable = True
            column.is_dttm = False

        for column in dataset.columns:
            if column.column_name not in calculated_columns:
                column.description = description_for(
                    column.column_name, spec["grain"]
                )
                set_if_present(
                    column, "verbose_name", label_for(column.column_name)
                )
                column.is_dttm = (
                    column.column_name in spec["datetime_columns"]
                )
            if not column.description:
                missing_descriptions.append(column.column_name)
            if hasattr(column, "verbose_name") and not column.verbose_name:
                missing_labels.append(column.column_name)

        expected_metric_names = {metric[0] for metric in spec["metrics"]}
        existing_metrics = {metric.metric_name: metric for metric in dataset.metrics}
        for metric_name, expression, description, d3format in spec["metrics"]:
            metric = existing_metrics.get(metric_name)
            if metric is None:
                metric = SqlMetric(metric_name=metric_name, table_id=dataset.id)
                db.session.add(metric)
            metric.expression = expression
            metric.description = description
            metric.d3format = d3format
            set_if_present(metric, "verbose_name", label_for(metric_name))

        db.session.flush()
        print(
            f"{dataset.id}|{dataset.table_name}|columns={len(dataset.columns)}|"
            f"missing_col_desc={len(missing_descriptions)}|"
            f"missing_col_label={len(missing_labels)}|"
            f"managed_metrics={len(expected_metric_names)}"
        )
        if missing_descriptions or missing_labels:
            raise SystemExit(
                f"Incomplete metadata for {dataset_name}: "
                f"descriptions={missing_descriptions}, labels={missing_labels}"
            )

    db.session.commit()
