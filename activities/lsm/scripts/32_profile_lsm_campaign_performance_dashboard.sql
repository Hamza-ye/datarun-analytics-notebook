-- Read-only acceptance profile for the selected Campaign Performance dashboard.
--
-- This checks only the measures and category cardinalities used by the new
-- dashboard. It does not refresh, create, or change a database object.

\pset null 'NULL'
\pset format unaligned
\pset fieldsep '|'
\timing on

SET statement_timeout = '60s';
SET lock_timeout = '5s';
SET transaction_read_only = on;

\echo CAMPAIGN_BY_OBSERVED_WORKDAY
SELECT
    workday_date,
    count(DISTINCT target_org_unit_uid) FILTER (
        WHERE campaign_start_target_list_key IS NOT NULL
    ) AS campaign_start_locations,
    count(DISTINCT target_org_unit_uid) FILTER (
        WHERE campaign_start_target_list_key IS NOT NULL
          AND target_cumulative_reached_flag = 1
    ) AS campaign_locations_reached,
    count(DISTINCT target_org_unit_uid) FILTER (
        WHERE campaign_start_target_list_key IS NOT NULL
    ) - count(DISTINCT target_org_unit_uid) FILTER (
        WHERE campaign_start_target_list_key IS NOT NULL
          AND target_cumulative_reached_flag = 1
    ) AS campaign_locations_remaining,
    round(
        100 * count(DISTINCT target_org_unit_uid) FILTER (
            WHERE campaign_start_target_list_key IS NOT NULL
              AND target_cumulative_reached_flag = 1
        )::numeric / NULLIF(count(DISTINCT target_org_unit_uid) FILTER (
            WHERE campaign_start_target_list_key IS NOT NULL
        ), 0),
        2
    ) AS campaign_locations_reached_pct,
    count(DISTINCT target_org_unit_uid) FILTER (
        WHERE assignment_daily_reported_flag = 1
    ) AS daily_locations_reached,
    count(DISTINCT field_team_uid) FILTER (
        WHERE current_target_list_key IS NOT NULL
          AND submission_count > 0
    ) AS field_teams_reporting,
    count(DISTINCT field_team_uid) FILTER (
        WHERE current_target_list_key IS NOT NULL
    ) AS configured_field_teams
FROM lsm_work.lsm_village_workday_status
WHERE campaign_observed_workday_flag
GROUP BY workday_date
ORDER BY workday_date;

\echo REPORTING_STATUS_BY_OBSERVED_WORKDAY
SELECT
    workday_date,
    reporting_status,
    count(*) FILTER (
        WHERE campaign_start_target_list_key IS NOT NULL
    ) AS target_workdays
FROM lsm_work.lsm_village_workday_status
WHERE campaign_observed_workday_flag
GROUP BY workday_date, reporting_status
ORDER BY workday_date, reporting_status;

\echo RESPONSIBILITY_AND_GEOGRAPHY_CARDINALITY
WITH population AS (
    SELECT
        operational_supervisor_team_uid,
        field_team_uid,
        governorate_uid,
        district_uid
    FROM lsm_work.lsm_village_workday_status
    WHERE current_target_list_key IS NOT NULL
),
team_group AS (
    SELECT
        operational_supervisor_team_uid,
        count(DISTINCT field_team_uid) AS team_count
    FROM population
    GROUP BY operational_supervisor_team_uid
),
district_group AS (
    SELECT
        governorate_uid,
        count(DISTINCT district_uid) AS district_count
    FROM population
    GROUP BY governorate_uid
)
SELECT
    count(DISTINCT operational_supervisor_team_uid) AS supervisors,
    count(DISTINCT field_team_uid) AS field_teams,
    count(DISTINCT governorate_uid) AS governorates,
    count(DISTINCT district_uid) AS districts,
    (SELECT max(team_count) FROM team_group) AS max_teams_per_supervisor,
    (SELECT max(district_count) FROM district_group)
        AS max_districts_per_governorate
FROM population;

\echo SUPERVISOR_PROGRESS
SELECT
    operational_supervisor_person_filter_label AS supervisor,
    count(DISTINCT target_org_unit_uid) FILTER (
        WHERE campaign_start_target_list_key IS NOT NULL
    ) AS campaign_start_locations,
    count(DISTINCT target_org_unit_uid) FILTER (
        WHERE campaign_start_target_list_key IS NOT NULL
          AND target_cumulative_reached_flag = 1
    ) AS locations_reached,
    round(
        100 * count(DISTINCT target_org_unit_uid) FILTER (
            WHERE campaign_start_target_list_key IS NOT NULL
              AND target_cumulative_reached_flag = 1
        )::numeric / NULLIF(count(DISTINCT target_org_unit_uid) FILTER (
            WHERE campaign_start_target_list_key IS NOT NULL
        ), 0),
        2
    ) AS reached_pct,
    count(DISTINCT field_team_uid) FILTER (
        WHERE current_target_list_key IS NOT NULL
          AND submission_count > 0
    ) AS reporting_teams,
    count(DISTINCT field_team_uid) FILTER (
        WHERE current_target_list_key IS NOT NULL
    ) AS configured_teams
FROM lsm_work.lsm_village_workday_status
GROUP BY operational_supervisor_person_filter_label
ORDER BY reached_pct, supervisor;

\echo PLANNED_ACTUAL_REACHED_CELLS
SELECT
    planned_workday_name,
    workday_name,
    count(DISTINCT target_org_unit_uid) FILTER (
        WHERE assignment_daily_reported_flag = 1
    ) AS locations_reached
FROM lsm_work.lsm_village_workday_status
WHERE campaign_observed_workday_flag
GROUP BY planned_workday_order, planned_workday_name, workday_sort_order,
         workday_name
HAVING count(DISTINCT target_org_unit_uid) FILTER (
    WHERE assignment_daily_reported_flag = 1
) > 0
ORDER BY planned_workday_order, workday_sort_order;

\echo TARGET_TABLE_POPULATION
SELECT
    count(*) AS target_workday_rows,
    count(*) FILTER (WHERE submission_count = 0) AS unreported_rows,
    count(*) FILTER (WHERE submission_count > 0) AS reported_rows,
    count(DISTINCT assignment_uid) AS assignments,
    count(DISTINCT target_org_unit_uid) AS target_locations,
    count(DISTINCT field_team_uid) AS field_teams
FROM lsm_work.lsm_village_workday_status;

\echo SOURCE_RISK_AND_ACTION
SELECT
    breeding_source_type_name,
    count(*) AS inspections,
    count(larval_presence_flag) AS inspections_with_larval_result,
    count(*) FILTER (WHERE larval_presence_flag) AS positive_inspections,
    round(
        100 * count(*) FILTER (WHERE larval_presence_flag)::numeric
            / NULLIF(count(larval_presence_flag), 0),
        2
    ) AS positivity_pct,
    count(*) FILTER (
        WHERE larval_presence_flag
          AND (
              intervention_type_item_count > 0
              OR COALESCE(temphos_ml, 0) > 0
              OR COALESCE(growth_regulator_grams, 0) > 0
          )
    ) AS positive_with_intervention,
    round(
        100 * count(*) FILTER (
            WHERE larval_presence_flag
              AND (
                  intervention_type_item_count > 0
                  OR COALESCE(temphos_ml, 0) > 0
                  OR COALESCE(growth_regulator_grams, 0) > 0
              )
        )::numeric / NULLIF(count(*) FILTER (
            WHERE larval_presence_flag
        ), 0),
        2
    ) AS positive_intervention_pct
FROM lsm_work.lsm_field_event_fact
WHERE production_classification = 'production'
  AND event_role = 'breeding_source_inspection'
GROUP BY breeding_source_type_name
ORDER BY inspections DESC, breeding_source_type_name;

\echo SIZE_HEATMAP_CELLS
SELECT
    breeding_source_length_name,
    breeding_source_width_name,
    count(*) AS inspections
FROM lsm_work.lsm_field_event_fact
WHERE production_classification = 'production'
  AND event_role = 'breeding_source_inspection'
  AND breeding_source_type_code NOT IN (
      'Household_water_storage_containers',
      'tires'
  )
  AND breeding_source_length_sort_order IS NOT NULL
  AND breeding_source_width_sort_order IS NOT NULL
  AND breeding_source_depth_sort_order IS NOT NULL
GROUP BY
    breeding_source_length_sort_order,
    breeding_source_length_name,
    breeding_source_width_sort_order,
    breeding_source_width_name
ORDER BY
    breeding_source_length_sort_order,
    breeding_source_width_sort_order;

\echo INTERVENTION_TYPE_BY_WORKDAY
SELECT
    workday_date,
    intervention_type_code,
    intervention_type_name_en,
    intervention_type_name_ar,
    sum(selected_inspection_count) AS selected_inspections
FROM lsm_work.lsm_field_intervention_selection
GROUP BY
    workday_date,
    intervention_type_sort_order,
    intervention_type_code,
    intervention_type_name_en,
    intervention_type_name_ar
ORDER BY workday_date, intervention_type_sort_order;

\echo FIELD_PRODUCT_BY_WORKDAY
SELECT
    workday_date,
    COALESCE(sum(temphos_ml), 0) AS temphos_ml,
    COALESCE(sum(growth_regulator_grams), 0) AS growth_regulator_grams
FROM lsm_work.lsm_field_event_fact
WHERE production_classification = 'production'
  AND event_role = 'breeding_source_inspection'
GROUP BY workday_date
ORDER BY workday_date;
