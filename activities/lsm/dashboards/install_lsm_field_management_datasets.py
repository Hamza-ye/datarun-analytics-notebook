"""Curate the three LSM field-management Superset virtual datasets.

Run inside the Superset application container. The script is idempotent and
touches only the existing dataset IDs 200–202. Each dataset SQL remains a
minimal SELECT * from its materialized database owner. It does not
create or update charts, dashboards, native filters, layout, or saved queries.

Required environment variable:

LSM_SUPERSET_DATABASE_ID=<confirmed datarun_meta database ID>
"""

import os
from datetime import datetime

from superset.app import create_app


SCHEMA = "lsm_work"

ROOT_PRODUCTION = (
    "production_classification = 'production' "
    "AND event_role = 'submission_root'"
)
INSPECTION_PRODUCTION = (
    "production_classification = 'production' "
    "AND event_role = 'breeding_source_inspection'"
)
INTERVENTION_RECORDED = (
    "(intervention_type_item_count > 0 "
    "OR COALESCE(temphos_ml, 0) > 0 "
    "OR COALESCE(growth_regulator_grams, 0) > 0)"
)


def metric(expression, description, d3format=""):
    return {
        "expression": expression,
        "description": description,
        "d3format": d3format,
    }


DATASETS = {
    "lsm_field_event_fact": {
        "dataset_id": 200,
        "description": (
            "Exact active July 2026 field-form event fact. One row is one "
            "submission root or one breeding-source inspection. Submitted "
            "typed values, target context, operational times, responsibility, "
            "and source identity are retained before management aggregation."
        ),
        "grain": "active field submission and event",
        "main_dttm_col": "workday_date",
        "datetime_columns": {
            "activity_start_date",
            "activity_end_date",
            "submission_created_date",
            "submission_last_modified_date",
            "start_entry_time",
            "finished_entry_time",
            "source_date",
            "workday_date",
            "planned_workday_date",
        },
        "dimension_columns": {
            "event_role",
            "production_classification",
            "workday_option_uid",
            "workday_code",
            "workday_name",
            "workday_date",
            "planned_workday_name",
            "planned_workday_date",
            "recorded_creator_first_name",
            "recorded_creator_login",
            "recorded_assignment_uid",
            "operational_supervisor_person_filter_label",
            "field_team_person_filter_label",
            "target_org_unit_uid",
            "target_org_unit_code",
            "target_org_unit_name",
            "governorate_name",
            "district_name",
            "subdistrict_name",
            "target_membership_status",
            "breeding_source_presence_flag",
            "breeding_source_type_code",
            "breeding_source_type_name",
            "breeding_source_type_name_ar",
            "breeding_source_length_name",
            "breeding_source_width_name",
            "breeding_source_depth_name",
            "larval_presence_flag",
            "indoor_lsm_flag",
            "larval_sample_collected_flag",
        },
        "calculated_columns": {
            "length_band_axis_label": {
                "expression": (
                    "CASE breeding_source_length_code "
                    "WHEN 'less than_one_meter' THEN '1 · Under 1 m' "
                    "WHEN 'less_than_one_meter' THEN '1 · Under 1 m' "
                    "WHEN 'one_to_ten_meters' THEN '2 · 1–10 m' "
                    "WHEN 'greater_than_ten_meters' THEN '3 · Over 10 m' "
                    "END"
                ),
                "description": (
                    "Operationally ordered categorical length-band label for "
                    "the native size heatmap; not an exact measurement."
                ),
                "verbose_name": "Length Band",
            },
            "width_band_axis_label": {
                "expression": (
                    "CASE breeding_source_width_code "
                    "WHEN 'less_than_one_meter' THEN '1 · Under 1 m' "
                    "WHEN 'one_to_ten_meters' THEN '2 · 1–10 m' "
                    "WHEN 'greater_than_ten_meters' THEN '3 · Over 10 m' "
                    "END"
                ),
                "description": (
                    "Operationally ordered categorical width-band label for "
                    "the native size heatmap; not an exact measurement."
                ),
                "verbose_name": "Width Band",
            },
        },
        "metrics": {
            "field_submissions": metric(
                f"COUNT(DISTINCT submission_uid) FILTER (WHERE {ROOT_PRODUCTION})",
                "Accepted production field-team work-form submissions.",
            ),
            "field_teams_reporting": metric(
                f"COUNT(DISTINCT field_team_uid) FILTER (WHERE {ROOT_PRODUCTION})",
                "Field teams with an accepted production field-work submission.",
            ),
            "reported_target_locations": metric(
                f"COUNT(DISTINCT target_org_unit_uid) FILTER (WHERE {ROOT_PRODUCTION})",
                "Distinct target locations with accepted production field work; non-additive across grouped responsibility scopes.",
            ),
            "sources_present_without_inspection_submissions": metric(
                "SUM(sources_present_without_inspection_flag) FILTER "
                f"(WHERE {ROOT_PRODUCTION})",
                "Production submissions answering that sources are present but containing no breeding-source inspection row.",
            ),
            "latest_field_submission_time": metric(
                f"MAX(submission_created_date) FILTER (WHERE {ROOT_PRODUCTION})",
                "Latest production field submission creation time in the displayed scope.",
            ),
            "latest_field_form_start_time": metric(
                f"MAX(start_entry_time) FILTER (WHERE {ROOT_PRODUCTION})",
                "Latest production field form start time in the displayed scope.",
            ),
            "latest_field_form_finish_time": metric(
                f"MAX(finished_entry_time) FILTER (WHERE {ROOT_PRODUCTION})",
                "Latest production field form finish time in the displayed scope.",
            ),
            "breeding_source_inspections": metric(
                f"COUNT(*) FILTER (WHERE {INSPECTION_PRODUCTION})",
                "Production breeding-source inspection records.",
            ),
            "reported_breeding_sources": metric(
                "COALESCE(SUM(reported_breeding_source_count) "
                f"FILTER (WHERE {INSPECTION_PRODUCTION}), 0)",
                "Breeding-source count entered in production inspection records.",
            ),
            "indoor_lsm_inspections": metric(
                f"COUNT(*) FILTER (WHERE {INSPECTION_PRODUCTION} AND indoor_lsm_flag)",
                "Production inspections marked as indoor larval-source management.",
            ),
            "sample_collected_inspections": metric(
                f"COUNT(*) FILTER (WHERE {INSPECTION_PRODUCTION} AND larval_sample_collected_flag)",
                "Production inspections where a larval sample was recorded as collected.",
            ),
            "larval_result_inspections": metric(
                f"COUNT(larval_presence_flag) FILTER (WHERE {INSPECTION_PRODUCTION})",
                "Production inspections with an applicable recorded larval-presence result.",
            ),
            "larval_positive_inspections": metric(
                f"COUNT(*) FILTER (WHERE {INSPECTION_PRODUCTION} AND larval_presence_flag)",
                "Production inspections with recorded larval presence.",
            ),
            "Larval-Positive Inspections": metric(
                f"COUNT(*) FILTER (WHERE {INSPECTION_PRODUCTION} AND larval_presence_flag)",
                "Readable saved-metric alias required by the native supervisor/source heatmap; calculation matches larval_positive_inspections.",
            ),
            "larval_positivity_ratio": metric(
                "COUNT(*) FILTER (WHERE "
                f"{INSPECTION_PRODUCTION} AND larval_presence_flag)::numeric "
                "/ NULLIF(COUNT(larval_presence_flag) FILTER "
                f"(WHERE {INSPECTION_PRODUCTION}), 0)",
                "Larval-positive inspections divided by inspections with an applicable recorded larval result.",
                ".2%",
            ),
            "intervention_type_selected_inspections": metric(
                "COUNT(*) FILTER (WHERE "
                f"{INSPECTION_PRODUCTION} AND intervention_type_item_count > 0)",
                "Production inspections with at least one selected intervention type.",
            ),
            "intervention_recorded_inspections": metric(
                f"COUNT(*) FILTER (WHERE {INSPECTION_PRODUCTION} AND {INTERVENTION_RECORDED})",
                "Production inspections with a selected intervention type or a positive field-applied product quantity.",
            ),
            "inspection_intervention_coverage_ratio": metric(
                "COUNT(*) FILTER (WHERE "
                f"{INSPECTION_PRODUCTION} AND {INTERVENTION_RECORDED})::numeric "
                f"/ NULLIF(COUNT(*) FILTER (WHERE {INSPECTION_PRODUCTION}), 0)",
                "Inspections recording an intervention divided by all production breeding-source inspections.",
                ".2%",
            ),
            "positive_inspections_with_intervention": metric(
                "COUNT(*) FILTER (WHERE "
                f"{INSPECTION_PRODUCTION} AND larval_presence_flag "
                f"AND {INTERVENTION_RECORDED})",
                "Larval-positive production inspections with a recorded intervention.",
            ),
            "positive_source_intervention_coverage_ratio": metric(
                "COUNT(*) FILTER (WHERE "
                f"{INSPECTION_PRODUCTION} AND larval_presence_flag "
                f"AND {INTERVENTION_RECORDED})::numeric "
                "/ NULLIF(COUNT(*) FILTER (WHERE "
                f"{INSPECTION_PRODUCTION} AND larval_presence_flag), 0)",
                "Larval-positive inspections with an intervention divided by all larval-positive inspections.",
                ".2%",
            ),
            "temphos_applied_inspections": metric(
                f"COUNT(*) FILTER (WHERE {INSPECTION_PRODUCTION} AND COALESCE(temphos_ml, 0) > 0)",
                "Production inspections reporting a positive Temphos application quantity.",
            ),
            "reported_temphos_ml": metric(
                f"COALESCE(SUM(temphos_ml) FILTER (WHERE {INSPECTION_PRODUCTION}), 0)",
                "Field-applied Temphos quantity in millilitres.",
                ".2f",
            ),
            "growth_regulator_applied_inspections": metric(
                "COUNT(*) FILTER (WHERE "
                f"{INSPECTION_PRODUCTION} "
                "AND COALESCE(growth_regulator_grams, 0) > 0)",
                "Production inspections reporting a positive growth-regulator application quantity.",
            ),
            "reported_growth_regulator_grams": metric(
                "COALESCE(SUM(growth_regulator_grams) FILTER "
                f"(WHERE {INSPECTION_PRODUCTION}), 0)",
                "Field-applied growth-regulator quantity in grams.",
                ".2f",
            ),
            "other_parties_participation_inspections": metric(
                "COUNT(*) FILTER (WHERE "
                f"{INSPECTION_PRODUCTION} AND other_parties_participated_flag)",
                "Production inspections recording participation by other parties.",
            ),
            "size_applicable_inspections": metric(
                "COUNT(*) FILTER (WHERE "
                f"{INSPECTION_PRODUCTION} "
                "AND breeding_source_type_code NOT IN "
                "('Household_water_storage_containers', 'tires') "
                "AND breeding_source_length_sort_order IS NOT NULL "
                "AND breeding_source_width_sort_order IS NOT NULL "
                "AND breeding_source_depth_sort_order IS NOT NULL)",
                "Production inspections with complete applicable categorical length, width, and depth bands.",
            ),
        },
    },
    "lsm_village_workday_status": {
        "dataset_id": 201,
        "description": (
            "Complete July 2026 assignment and Workday management/export "
            "surface. One row is one field assignment and configured Workday; "
            "the assignment determines its team and target location. Includes "
            "current unreported responsibility, reporting status, planned and "
            "actual day, assignment reporting, unique-location reach, report "
            "times, and the minimal additive field-output rollup sourced from "
            "the exact event fact."
        ),
        "grain": "field assignment and configured Workday",
        "main_dttm_col": "workday_date",
        "datetime_columns": {
            "workday_date",
            "planned_workday_date",
            "first_source_date",
            "latest_source_date",
            "first_submission_created_date",
            "latest_submission_created_date",
            "latest_form_start_time",
            "latest_form_finish_time",
        },
        "dimension_columns": {
            "assignment_uid",
            "field_team_uid",
            "field_team_code",
            "field_team_person_filter_label",
            "target_org_unit_uid",
            "target_org_unit_code",
            "target_org_unit_name",
            "workday_option_uid",
            "workday_code",
            "workday_name",
            "workday_date",
            "planned_workday_name",
            "planned_workday_date",
            "is_planned_workday",
            "campaign_observed_workday_flag",
            "operational_supervisor_team_uid",
            "operational_supervisor_person_filter_label",
            "governorate_name",
            "district_name",
            "subdistrict_name",
            "reporting_status",
            "reporting_status_label",
            "target_membership_status",
            "target_membership_label",
            "latest_submitter_first_name",
            "latest_submitter_login",
        },
        "metrics": {
            "campaign_start_locations": metric(
                "COUNT(DISTINCT target_org_unit_uid) FILTER "
                "(WHERE campaign_start_target_list_key IS NOT NULL)",
                "Distinct target locations in the fixed Campaign Start Target List; non-additive across grouped responsibility scopes.",
            ),
            "current_target_locations": metric(
                "COUNT(DISTINCT target_org_unit_uid) FILTER "
                "(WHERE current_target_list_key IS NOT NULL)",
                "Distinct target locations in the Current Target List; non-additive across grouped responsibility scopes.",
            ),
            "campaign_locations_reached": metric(
                "COUNT(DISTINCT target_org_unit_uid) FILTER "
                "(WHERE campaign_start_target_list_key IS NOT NULL "
                "AND target_cumulative_reached_flag = 1)",
                "Distinct Campaign Start target locations reached through the displayed Workday, deduplicated across assignments.",
            ),
            "current_target_locations_reached": metric(
                "COUNT(DISTINCT target_org_unit_uid) FILTER "
                "(WHERE current_target_list_key IS NOT NULL "
                "AND target_cumulative_reached_flag = 1)",
                "Distinct Current Target List locations reached through the displayed Workday, deduplicated across assignments.",
            ),
            "campaign_locations_remaining": metric(
                "GREATEST("
                "COUNT(DISTINCT target_org_unit_uid) FILTER "
                "(WHERE campaign_start_target_list_key IS NOT NULL) - "
                "COUNT(DISTINCT target_org_unit_uid) FILTER "
                "(WHERE campaign_start_target_list_key IS NOT NULL "
                "AND target_cumulative_reached_flag = 1), 0)",
                "Campaign-start locations not yet reached through the displayed workday; not a behind-target grade.",
            ),
            "current_target_locations_remaining": metric(
                "GREATEST("
                "COUNT(DISTINCT target_org_unit_uid) FILTER "
                "(WHERE current_target_list_key IS NOT NULL) - "
                "COUNT(DISTINCT target_org_unit_uid) FILTER "
                "(WHERE current_target_list_key IS NOT NULL "
                "AND target_cumulative_reached_flag = 1), 0)",
                "Current-list locations not yet reached through the displayed workday.",
            ),
            "campaign_locations_reached_ratio": metric(
                "COUNT(DISTINCT target_org_unit_uid) FILTER "
                "(WHERE campaign_start_target_list_key IS NOT NULL "
                "AND target_cumulative_reached_flag = 1)::numeric / "
                "NULLIF(COUNT(DISTINCT target_org_unit_uid) FILTER "
                "(WHERE campaign_start_target_list_key IS NOT NULL), 0)",
                "Distinct Campaign Start locations reached divided by distinct Campaign Start locations in the displayed scope.",
                ".2%",
            ),
            "current_target_locations_reached_ratio": metric(
                "COUNT(DISTINCT target_org_unit_uid) FILTER "
                "(WHERE current_target_list_key IS NOT NULL "
                "AND target_cumulative_reached_flag = 1)::numeric / "
                "NULLIF(COUNT(DISTINCT target_org_unit_uid) FILTER "
                "(WHERE current_target_list_key IS NOT NULL), 0)",
                "Distinct Current Target List locations reached divided by distinct current locations in the displayed scope.",
                ".2%",
            ),
            "daily_locations_reached": metric(
                "COUNT(DISTINCT target_org_unit_uid) FILTER "
                "(WHERE assignment_daily_reported_flag = 1)",
                "Distinct target locations with accepted reporting in the displayed Workday; deduplicated across assignments.",
            ),
            "Daily Locations Reached": metric(
                "COUNT(DISTINCT target_org_unit_uid) FILTER "
                "(WHERE assignment_daily_reported_flag = 1)",
                "Presentation alias for native target/workday heatmaps; calculation matches daily_locations_reached.",
            ),
            "current_assignments": metric(
                "COUNT(DISTINCT assignment_uid) FILTER "
                "(WHERE current_target_list_key IS NOT NULL)",
                "Distinct current field assignments in the displayed scope; this is a responsibility count, not a unique-location count.",
            ),
            "assignments_reporting": metric(
                "COUNT(DISTINCT assignment_uid) FILTER "
                "(WHERE current_target_list_key IS NOT NULL "
                "AND assignment_daily_reported_flag = 1)",
                "Distinct current assignments with accepted reporting in the displayed Workday or Workday selection.",
            ),
            "assignment_reporting_coverage_ratio": metric(
                "COUNT(DISTINCT assignment_uid) FILTER "
                "(WHERE current_target_list_key IS NOT NULL "
                "AND assignment_daily_reported_flag = 1)::numeric / "
                "NULLIF(COUNT(DISTINCT assignment_uid) FILTER "
                "(WHERE current_target_list_key IS NOT NULL), 0)",
                "Reporting current assignments divided by current assignments in the displayed Workday or Workday selection.",
                ".2%",
            ),
            "configured_field_teams": metric(
                "COUNT(DISTINCT field_team_uid) FILTER "
                "(WHERE current_target_list_key IS NOT NULL)",
                "Current configured field teams in the displayed scope.",
            ),
            "field_teams_reporting": metric(
                "COUNT(DISTINCT field_team_uid) FILTER "
                "(WHERE current_target_list_key IS NOT NULL AND submission_count > 0)",
                "Current configured field teams with accepted field reporting in the displayed scope.",
            ),
            "field_reporting_coverage_ratio": metric(
                "COUNT(DISTINCT field_team_uid) FILTER "
                "(WHERE current_target_list_key IS NOT NULL "
                "AND submission_count > 0)::numeric / "
                "NULLIF(COUNT(DISTINCT field_team_uid) FILTER "
                "(WHERE current_target_list_key IS NOT NULL), 0)",
                "Current configured field teams reporting divided by current configured field teams.",
                ".2%",
            ),
            "field_submissions": metric(
                "SUM(submission_count)",
                "Accepted production field-team work-form submissions.",
            ),
            "assignment_workdays_reported": metric(
                "COUNT(*) FILTER (WHERE submission_count > 0)",
                "Assignment/Workday rows with at least one accepted field report.",
            ),
            "assignment_workdays_not_reported": metric(
                "COUNT(*) FILTER (WHERE reporting_status = 'not_reported')",
                "Assignment/Workday rows with no accepted field report; this is not a lateness grade.",
            ),
            "assignments_planned_for_workday": metric(
                "COUNT(DISTINCT assignment_uid) FILTER (WHERE is_planned_workday)",
                "Distinct assignments planned for the displayed Workday.",
            ),
            "planned_assignments_reported": metric(
                "COUNT(DISTINCT assignment_uid) FILTER "
                "(WHERE is_planned_workday AND submission_count > 0)",
                "Distinct assignments reported on their planned Workday.",
            ),
            "planned_assignment_reporting_ratio": metric(
                "COUNT(DISTINCT assignment_uid) FILTER "
                "(WHERE is_planned_workday AND submission_count > 0)::numeric / "
                "NULLIF(COUNT(DISTINCT assignment_uid) FILTER "
                "(WHERE is_planned_workday), 0)",
                "Assignments reported on their planned Workday divided by assignments planned for that Workday; descriptive only.",
                ".2%",
            ),
            "assignment_workday_rows": metric(
                "COUNT(*)",
                "Assignment/Workday rows in the displayed scope. Use only when this exact periodic-fact row count is intended.",
            ),
            "breeding_source_inspections": metric(
                "SUM(breeding_source_inspection_count)",
                "Breeding-source inspections reported for the target/workday.",
            ),
            "reported_breeding_sources": metric(
                "SUM(reported_breeding_source_count)",
                "Breeding-source count entered for the target/workday.",
            ),
            "larval_result_inspections": metric(
                "SUM(larval_answered_inspection_count)",
                "Inspections with an applicable recorded larval-presence result.",
            ),
            "larval_positive_inspections": metric(
                "SUM(larval_positive_inspection_count)",
                "Inspections with recorded larval presence.",
            ),
            "larval_positivity_ratio": metric(
                "SUM(larval_positive_inspection_count)::numeric / "
                "NULLIF(SUM(larval_answered_inspection_count), 0)",
                "Larval-positive inspections divided by inspections with an applicable recorded larval result.",
                ".2%",
            ),
            "intervention_recorded_inspections": metric(
                "SUM(intervention_recorded_inspection_count)",
                "Inspections with a selected intervention type or positive field-applied product quantity.",
            ),
            "inspection_intervention_coverage_ratio": metric(
                "SUM(intervention_recorded_inspection_count)::numeric / "
                "NULLIF(SUM(breeding_source_inspection_count), 0)",
                "Inspections recording an intervention divided by all breeding-source inspections.",
                ".2%",
            ),
            "positive_inspections_with_intervention": metric(
                "SUM(positive_with_intervention_inspection_count)",
                "Larval-positive inspections with a recorded intervention.",
            ),
            "positive_source_intervention_coverage_ratio": metric(
                "SUM(positive_with_intervention_inspection_count)::numeric / "
                "NULLIF(SUM(larval_positive_inspection_count), 0)",
                "Larval-positive inspections with an intervention divided by all larval-positive inspections.",
                ".2%",
            ),
            "temphos_applied_inspections": metric(
                "SUM(temphos_applied_inspection_count)",
                "Inspections reporting a positive Temphos application quantity.",
            ),
            "reported_temphos_ml": metric(
                "SUM(reported_temphos_ml)",
                "Field-applied Temphos quantity in millilitres.",
                ".2f",
            ),
            "growth_regulator_applied_inspections": metric(
                "SUM(growth_regulator_applied_inspection_count)",
                "Inspections reporting a positive growth-regulator application quantity.",
            ),
            "reported_growth_regulator_grams": metric(
                "SUM(reported_growth_regulator_grams)",
                "Field-applied growth-regulator quantity in grams.",
                ".2f",
            ),
            "latest_field_submission_time": metric(
                "MAX(latest_submission_created_date)",
                "Latest production field submission creation time in the displayed target scope.",
            ),
            "latest_field_form_start_time": metric(
                "MAX(latest_form_start_time)",
                "Latest production field form start time in the displayed target scope.",
            ),
            "latest_field_form_finish_time": metric(
                "MAX(latest_form_finish_time)",
                "Latest production field form finish time in the displayed target scope.",
            ),
        },
    },
    "lsm_field_intervention_selection": {
        "dataset_id": 202,
        "description": (
            "July 2026 multi-select intervention bridge. One row is one "
            "production breeding-source inspection and one selected "
            "intervention option, with English and Arabic labels and the "
            "common field-management dimensions. Inspection outputs and "
            "product quantities are intentionally absent."
        ),
        "grain": "production field inspection and selected intervention option",
        "main_dttm_col": "workday_date",
        "datetime_columns": {
            "workday_date",
            "planned_workday_date",
        },
        "dimension_columns": {
            "workday_option_uid",
            "workday_code",
            "workday_name",
            "workday_date",
            "planned_workday_name",
            "planned_workday_date",
            "recorded_assignment_uid",
            "operational_supervisor_person_filter_label",
            "field_team_person_filter_label",
            "target_org_unit_uid",
            "target_org_unit_code",
            "target_org_unit_name",
            "governorate_name",
            "district_name",
            "subdistrict_name",
            "breeding_source_type_code",
            "breeding_source_type_name",
            "breeding_source_type_name_ar",
            "intervention_type_code",
            "intervention_type_name_en",
            "intervention_type_name_ar",
        },
        "calculated_columns": {
            "intervention_type_display_name": {
                "expression": (
                    "CASE intervention_type_code "
                    "WHEN 'temporary' THEN "
                    "'Temporary Source Management (Drainage)' "
                    "WHEN 'permanent' THEN "
                    "'Permanent Source Management (Filling/Removal)' "
                    "WHEN 'larviciding' THEN 'Larvicide Application' "
                    "ELSE intervention_type_name_en END"
                ),
                "description": (
                    "Operational English intervention label derived from the "
                    "stable submitted option code; raw English and Arabic "
                    "option values remain available."
                ),
                "verbose_name": "Intervention Type",
            },
        },
        "metrics": {
            "intervention_type_selections": metric(
                "SUM(selected_inspection_count)",
                "Selected inspection/intervention pairs; one inspection may select multiple intervention types.",
            ),
            "inspections_with_selected_intervention": metric(
                "COUNT(DISTINCT field_event_key)",
                "Distinct production inspections with at least one selected intervention type.",
            ),
        },
    },
}


LABEL_ACRONYMS = {
    "id": "ID",
    "json": "JSON",
    "lsm": "LSM",
    "ml": "mL",
    "uid": "UID",
}

LABEL_OVERRIDES = {
    "workday_name": "Workday",
    "workday_date": "Workday Date",
    "campaign_observed_workday_flag": "Observed Workday",
    "planned_workday_name": "Planned Workday",
    "planned_workday_date": "Planned Workday Date",
    "governorate_name": "Governorate",
    "district_name": "District",
    "subdistrict_name": "Subdistrict",
    "operational_supervisor_person_filter_label": "Operational Supervisor",
    "field_team_person_filter_label": "Team",
    "target_org_unit_name": "Target Location",
    "reporting_status_label": "Reporting Status",
    "target_membership_label": "Target List Status",
    "breeding_source_type_name": "Breeding Source Type",
    "breeding_source_type_name_ar": "Breeding Source Type (Arabic)",
    "breeding_source_length_name": "Length Band",
    "breeding_source_width_name": "Width Band",
    "breeding_source_depth_name": "Depth Band",
    "length_band_axis_label": "Length Band",
    "width_band_axis_label": "Width Band",
    "intervention_type_name_en": "Intervention Type (English)",
    "intervention_type_name_ar": "Intervention Type (Arabic)",
    "intervention_type_display_name": "Intervention Type",
    "field_submissions": "Field Team Reports",
    "field_teams_reporting": "Field Teams Reporting",
    "reported_target_locations": "Locations Reported",
    "campaign_start_locations": "Campaign Start Locations",
    "current_target_locations": "Current Target List Locations",
    "campaign_locations_reached": "Campaign Locations Reached",
    "current_target_locations_reached": "Current Target List Locations Reached",
    "campaign_locations_remaining": "Campaign Locations Remaining",
    "current_target_locations_remaining": "Current Target List Locations Remaining",
    "campaign_locations_reached_ratio": "Campaign Locations Reached (%)",
    "current_target_locations_reached_ratio": "Current Target List Locations Reached (%)",
    "daily_locations_reached": "Daily Locations Reached",
    "current_assignments": "Current Assignments",
    "assignments_reporting": "Assignments Reporting",
    "assignment_reporting_coverage_ratio": "Assignment Reporting Coverage (%)",
    "assignment_workdays_reported": "Assignment Workdays Reported",
    "assignment_workdays_not_reported": "Assignment Workdays Not Reported",
    "assignments_planned_for_workday": "Assignments Planned For Workday",
    "planned_assignments_reported": "Planned Assignments Reported",
    "planned_assignment_reporting_ratio": "Planned Assignments Reported (%)",
    "assignment_workday_rows": "Assignment Workday Rows",
    "configured_field_teams": "Configured Field Teams",
    "field_reporting_coverage_ratio": "Field Team Reporting Coverage (%)",
    "breeding_source_inspections": "Breeding-Source Inspections",
    "reported_breeding_sources": "Reported Breeding Sources",
    "indoor_lsm_inspections": "Indoor LSM Inspections",
    "sample_collected_inspections": "Inspections With Sample Collected",
    "larval_result_inspections": "Inspections With Larval Result",
    "larval_positive_inspections": "Larval-Positive Inspections",
    "larval_positivity_ratio": "Larval Positivity (%)",
    "intervention_recorded_inspections": "Inspections With Intervention",
    "inspection_intervention_coverage_ratio": "Inspection Intervention Coverage (%)",
    "positive_inspections_with_intervention": "Positive Inspections With Intervention",
    "positive_source_intervention_coverage_ratio": "Positive Sources With Intervention (%)",
    "temphos_applied_inspections": "Temphos-Applied Inspections",
    "reported_temphos_ml": "Field-Applied Temphos (mL)",
    "growth_regulator_applied_inspections": "Growth-Regulator-Applied Inspections",
    "reported_growth_regulator_grams": "Field-Applied Growth Regulator (g)",
    "latest_field_submission_time": "Latest Field Team Report Time",
    "latest_field_form_start_time": "Latest Field Form Start Time",
    "latest_field_form_finish_time": "Latest Field Form Finish Time",
    "intervention_type_selections": "Inspections",
    "inspections_with_selected_intervention": "Inspections With Intervention Type",
}

COLUMN_DESCRIPTIONS = {
    "activity_uid": "Fixed DataRun activity UID for the July 2026 LSM activity.",
    "template_uid": "DataRun template UID owning the submitted field record.",
    "event_role": "Exact row role: submission root or breeding-source inspection.",
    "production_classification": "Accepted classification separating production field evidence from confirmed training records.",
    "submission_created_date": "Operational submission creation time used for reporting freshness.",
    "submission_last_modified_date": "Source submission modification time retained for lineage; not the reporting-freshness clock.",
    "start_entry_time": "Time the team started entering the field form.",
    "finished_entry_time": "Time the team finished entering the field form.",
    "source_date": "Date or time selected in the submitted field form where applicable.",
    "workday_name": "Campaign workday selected by the field team in the submitted form.",
    "workday_date": "Operational date derived from the activity start date and selected Workday order.",
    "campaign_observed_workday_flag": "Whether the Workday has any accepted production field-team report in the current materialization; used only to select the latest observed campaign day without removing zero-report targets.",
    "planned_workday_name": "Campaign workday planned on the target assignment.",
    "planned_workday_date": "Planned calendar date derived from the activity start date and assignment day order.",
    "is_planned_workday": "Whether this assignment/Workday row is the day planned on the assignment.",
    "field_team_person_filter_label": "Management-readable field-team label with current occupant first names and stable team code.",
    "operational_supervisor_person_filter_label": "Management-readable operational-supervisor label with current occupant first names and stable team code.",
    "target_org_unit_name": "Readable target location recorded or assigned for field work.",
    "target_membership_status": "Stable code describing Campaign Start and Current Target List membership.",
    "target_membership_label": "Readable Campaign Start and Current Target List membership.",
    "reporting_status": "Stable assignment/Workday reporting-status code derived from all accepted repeated reports.",
    "reporting_status_label": "Readable assignment/Workday reporting status.",
    "breeding_source_presence_flag": "Mandatory submission-root answer indicating whether breeding sources were present; repeated as submission context on inspection rows.",
    "sources_present_without_inspection_flag": "One only on a submission root that reports sources present but has no breeding-source inspection row; zero otherwise.",
    "breeding_source_type_name": "Readable submitted breeding-source type.",
    "breeding_source_type_name_ar": "Arabic label for the submitted breeding-source type from current option metadata.",
    "breeding_source_length_name": "Readable submitted categorical length band; not an exact measurement.",
    "breeding_source_width_name": "Readable submitted categorical width band; not an exact measurement.",
    "breeding_source_depth_name": "Readable submitted categorical depth band; not an exact measurement.",
    "reported_breeding_source_count": "Breeding-source count entered for the inspection or assignment/Workday.",
    "larval_presence_flag": "Submitted inspection result indicating whether larvae were present.",
    "intervention_type_raw_json": "Exact submitted multi-select intervention value retained for technical drill context.",
    "intervention_type_name_en": "Checked English label for the selected intervention option.",
    "intervention_type_name_ar": "Checked Arabic label for the selected intervention option.",
    "temphos_ml": "Field-applied Temphos quantity in millilitres for the exact inspection.",
    "reported_temphos_ml": "Field-applied Temphos quantity in millilitres for the assignment/Workday.",
    "growth_regulator_grams": "Field-applied growth-regulator quantity in grams for the exact inspection.",
    "reported_growth_regulator_grams": "Field-applied growth-regulator quantity in grams for the assignment/Workday.",
    "submission_count": "Accepted production field submissions for the assignment/Workday.",
    "breeding_source_inspection_count": "Production breeding-source inspections for the assignment/Workday.",
    "assignment_daily_reported_flag": "One when this assignment has accepted field reporting on this Workday; otherwise zero.",
    "assignment_cumulative_reported_flag": "One when this assignment has accepted field reporting by this Workday; otherwise zero.",
    "target_cumulative_reached_flag": "One when this target location has accepted reporting through any assignment by this Workday; use only with a distinct target UID count, never as a sum.",
    "selected_inspection_count": "Additive value of one for this inspection and selected intervention option.",
}


def label_for(name):
    if name in LABEL_OVERRIDES:
        return LABEL_OVERRIDES[name]
    return " ".join(
        LABEL_ACRONYMS.get(part, part.capitalize())
        for part in name.split("_")
    )


def description_for(name, grain):
    if name in COLUMN_DESCRIPTIONS:
        return COLUMN_DESCRIPTIONS[name]
    plain = name.replace("_", " ")
    if name.endswith("_canonical_element_id"):
        return f"Canonical element identity resolving {plain[:-21]} from the submitted template version."
    if name.endswith("_key"):
        return f"Stable technical key for {plain[:-4]} at {grain} grain."
    if name.endswith("_uid"):
        return f"Stable DataRun UID for {plain[:-4]} at {grain} grain."
    if name.endswith("_code"):
        return f"Source or resolved code for {plain[:-5]} at {grain} grain."
    if name.endswith("_name"):
        return f"Readable name for {plain[:-5]} at {grain} grain."
    if name.endswith("_count"):
        return f"Additive count of {plain[:-6]} at {grain} grain."
    if name.endswith("_flag"):
        return f"Submitted or derived boolean for {plain[:-5]} at {grain} grain."
    if name.endswith("_status"):
        return f"Stable status for {plain[:-7]} at {grain} grain."
    if name.endswith("_json"):
        return f"JSON representation of {plain[:-5]} at {grain} grain; not a measure to sum."
    if name.endswith("_date") or name.endswith("_time"):
        return f"Operational {plain} at {grain} grain; not Airbyte extraction or event/tall transformation time."
    if name.endswith("_grams"):
        return f"{plain} in grams at {grain} grain."
    if name.endswith("_ml"):
        return f"{plain} in millilitres at {grain} grain."
    if name.endswith("_order") or name.endswith("_index"):
        return f"Stable ordering value for {plain} at {grain} grain."
    return f"LSM field {plain} retained at {grain} grain."


def require_database_id():
    raw_value = os.environ.get("LSM_SUPERSET_DATABASE_ID")
    if not raw_value:
        raise RuntimeError("LSM_SUPERSET_DATABASE_ID is required")
    database_id = int(raw_value)
    if database_id <= 0:
        raise RuntimeError("LSM_SUPERSET_DATABASE_ID must be positive")
    return database_id


def set_if_present(obj, attribute, value):
    if hasattr(obj, attribute):
        setattr(obj, attribute, value)


def main():
    database_id = require_database_id()
    app = create_app()

    with app.app_context():
        from superset import security_manager
        from superset.connectors.sqla.models import (
            SqlaTable,
            SqlMetric,
            TableColumn,
        )
        from superset.extensions import db
        from superset.models.core import Database

        database = db.session.get(Database, database_id)
        if database is None:
            raise RuntimeError(f"Superset database ID {database_id} not found")
        if database.database_name != "datarun_meta":
            raise RuntimeError(
                f"database ID {database_id} is {database.database_name!r}, "
                "expected 'datarun_meta'"
            )

        admin = security_manager.find_user(username="admin")
        if admin is None:
            raise RuntimeError("Superset admin user not found")

        saved = {}
        for dataset_name, spec in DATASETS.items():
            matches = (
                db.session.query(SqlaTable)
                .filter(
                    SqlaTable.database_id == database_id,
                    SqlaTable.schema == SCHEMA,
                    SqlaTable.table_name == dataset_name,
                )
                .order_by(SqlaTable.id)
                .all()
            )
            if len(matches) > 1:
                raise RuntimeError(
                    f"duplicate datasets for {SCHEMA}.{dataset_name}: "
                    f"{[dataset.id for dataset in matches]}"
                )

            if not matches:
                raise RuntimeError(
                    f"expected existing dataset {spec['dataset_id']} "
                    f"for {SCHEMA}.{dataset_name}"
                )
            dataset = matches[0]
            if dataset.id != spec["dataset_id"]:
                raise RuntimeError(
                    f"{SCHEMA}.{dataset_name} has dataset ID {dataset.id}; "
                    f"expected {spec['dataset_id']}"
                )

            dataset.sql = f"SELECT * FROM {SCHEMA}.{dataset_name}"
            dataset.is_sqllab_view = True
            dataset.description = spec["description"]
            dataset.main_dttm_col = spec["main_dttm_col"]
            dataset.changed_by_fk = admin.id
            dataset.changed_on = datetime.utcnow()
            if hasattr(dataset, "owners"):
                dataset.owners = [admin]

            metadata_result = dataset.fetch_metadata()
            column_names = {column.column_name for column in dataset.columns}
            missing_datetime = spec["datetime_columns"] - column_names
            if missing_datetime:
                raise RuntimeError(
                    f"{dataset_name} missing datetime columns: "
                    f"{sorted(missing_datetime)}"
                )

            existing_columns = {
                column.column_name: column for column in dataset.columns
            }
            for column_name, column_spec in spec.get(
                "calculated_columns", {}
            ).items():
                column = existing_columns.get(column_name)
                if column is None:
                    column = TableColumn(
                        column_name=column_name,
                        type="VARCHAR",
                        table=dataset,
                    )
                    db.session.add(column)
                column.expression = column_spec["expression"]
                column.description = column_spec["description"]
                set_if_present(
                    column,
                    "verbose_name",
                    column_spec["verbose_name"],
                )
                column.groupby = True
                column.filterable = True
                column.is_dttm = False

            missing_descriptions = []
            missing_labels = []
            for column in dataset.columns:
                if column.column_name not in spec.get(
                    "calculated_columns", {}
                ):
                    column.description = description_for(
                        column.column_name, spec["grain"]
                    )
                    set_if_present(
                        column, "verbose_name", label_for(column.column_name)
                    )
                    column.is_dttm = (
                        column.column_name in spec["datetime_columns"]
                    )
                is_dimension = (
                    column.column_name in spec["dimension_columns"]
                    or column.column_name in spec.get(
                        "calculated_columns", {}
                    )
                )
                column.groupby = is_dimension
                column.filterable = is_dimension
                if not column.description:
                    missing_descriptions.append(column.column_name)
                if (
                    hasattr(column, "verbose_name")
                    and not column.verbose_name
                ):
                    missing_labels.append(column.column_name)

            existing_metrics = {
                item.metric_name: item for item in dataset.metrics
            }
            for metric_name, item in existing_metrics.items():
                if metric_name not in spec["metrics"]:
                    db.session.delete(item)
            for metric_name, metric_spec in spec["metrics"].items():
                item = existing_metrics.get(metric_name)
                if item is None:
                    item = SqlMetric(
                        metric_name=metric_name,
                        table_id=dataset.id,
                    )
                    db.session.add(item)
                item.expression = metric_spec["expression"]
                item.description = metric_spec["description"]
                item.d3format = metric_spec["d3format"]
                set_if_present(item, "verbose_name", label_for(metric_name))

            db.session.flush()
            if missing_descriptions or missing_labels:
                raise RuntimeError(
                    f"incomplete metadata for {dataset_name}: "
                    f"descriptions={missing_descriptions}, "
                    f"labels={missing_labels}"
                )
            saved[dataset_name] = dataset.id
            print(
                f"dataset={dataset_name}|id={dataset.id}|"
                "action=updated|virtual=true|"
                f"sql={dataset.sql}|columns={len(dataset.columns)}|"
                f"managed_metrics={len(spec['metrics'])}|"
                f"metadata_added={len(metadata_result.added)}|"
                f"metadata_removed={len(metadata_result.removed)}|"
                f"metadata_modified={len(metadata_result.modified)}|"
                "missing_col_desc=0|missing_col_label=0|owner=admin"
            )

        if set(saved) != set(DATASETS):
            raise RuntimeError("saved dataset map is incomplete")
        db.session.commit()
        print(
            "dataset_ids="
            + ",".join(
                f"{name}:{saved[name]}" for name in sorted(saved)
            )
        )


if __name__ == "__main__":
    main()
