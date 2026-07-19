-- Profile which current field dashboard metrics can use the checked facts.
--
-- Read-only evidence only. This script does not refresh or change any serving
-- object or Superset asset.

\set ON_ERROR_STOP on
\pset pager off
\pset null 'NULL'
\timing on

BEGIN TRANSACTION ISOLATION LEVEL REPEATABLE READ READ ONLY;
SET LOCAL statement_timeout = '5min';

\echo 'LSM28-01 exact field-risk equivalence at the current serving grain'
WITH fact AS (
    SELECT
        workday_option_uid,
        operational_supervisor_team_uid,
        field_team_uid,
        target_org_unit_uid,
        governorate_uid,
        district_uid,
        subdistrict_uid,
        breeding_source_type_option_uid,
        count(*) AS inspected_detail_count,
        count(reported_breeding_source_count)
            AS reported_habitat_answered_detail_count,
        sum(reported_breeding_source_count)
            AS reported_breeding_habitat_count,
        count(larval_presence_flag)
            AS larval_presence_answered_detail_count,
        count(*) FILTER (WHERE larval_presence_flag)
            AS larval_positive_detail_count,
        count(*) FILTER (WHERE intervention_type_item_count > 0)
            AS intervention_selected_detail_count,
        count(*) FILTER (
            WHERE intervention_type_item_count > 0
               OR COALESCE(temphos_ml, 0) > 0
               OR COALESCE(growth_regulator_grams, 0) > 0
        ) AS intervention_recorded_detail_count,
        count(*) FILTER (
            WHERE larval_presence_flag
              AND (
                  intervention_type_item_count > 0
                  OR COALESCE(temphos_ml, 0) > 0
                  OR COALESCE(growth_regulator_grams, 0) > 0
              )
        ) AS positive_with_intervention_detail_count,
        count(*) FILTER (WHERE COALESCE(temphos_ml, 0) > 0)
            AS temphos_applied_detail_count,
        sum(temphos_ml) AS reported_temphos_ml,
        count(*) FILTER (
            WHERE COALESCE(growth_regulator_grams, 0) > 0
        ) AS growth_regulator_applied_detail_count,
        sum(growth_regulator_grams) AS reported_growth_regulator_grams,
        count(DISTINCT submission_uid) AS production_submission_count,
        max(source_date) AS latest_source_date,
        max(submission_created_date) AS latest_submission_created_date,
        max(start_entry_time) AS latest_start_entry_time,
        max(finished_entry_time) AS latest_finished_entry_time
    FROM lsm_work.lsm_field_event_fact
    WHERE production_classification = 'production'
      AND event_role = 'breeding_source_inspection'
    GROUP BY
        workday_option_uid,
        operational_supervisor_team_uid,
        field_team_uid,
        target_org_unit_uid,
        governorate_uid,
        district_uid,
        subdistrict_uid,
        breeding_source_type_option_uid
),
comparison AS (
    SELECT
        old.field_risk_response_key,
        fact.workday_option_uid AS fact_workday_option_uid
    FROM lsm_work.lsm_field_risk_response_workday old
    FULL JOIN fact
        ON concat_ws(
            '|',
            COALESCE(fact.workday_option_uid, '<NULL>'),
            COALESCE(fact.operational_supervisor_team_uid, '<NULL>'),
            COALESCE(fact.field_team_uid, '<NULL>'),
            COALESCE(fact.target_org_unit_uid, '<NULL>'),
            COALESCE(fact.governorate_uid, '<NULL>'),
            COALESCE(fact.district_uid, '<NULL>'),
            COALESCE(fact.subdistrict_uid, '<NULL>'),
            COALESCE(fact.breeding_source_type_option_uid, '<NULL>')
        ) = concat_ws(
            '|',
            COALESCE(old.workday_option_uid, '<NULL>'),
            COALESCE(old.operational_supervisor_team_uid, '<NULL>'),
            COALESCE(old.field_team_uid, '<NULL>'),
            COALESCE(old.target_org_unit_uid, '<NULL>'),
            COALESCE(old.governorate_uid, '<NULL>'),
            COALESCE(old.district_uid, '<NULL>'),
            COALESCE(old.subdistrict_uid, '<NULL>'),
            COALESCE(old.breeding_source_type_option_uid, '<NULL>')
        )
    WHERE old.field_risk_response_key IS NULL
       OR fact.workday_option_uid IS NULL
       OR fact.inspected_detail_count
            IS DISTINCT FROM old.inspected_detail_count
       OR fact.reported_habitat_answered_detail_count
            IS DISTINCT FROM old.reported_habitat_answered_detail_count
       OR fact.reported_breeding_habitat_count
            IS DISTINCT FROM old.reported_breeding_habitat_count
       OR fact.larval_presence_answered_detail_count
            IS DISTINCT FROM old.larval_presence_answered_detail_count
       OR fact.larval_positive_detail_count
            IS DISTINCT FROM old.larval_positive_detail_count
       OR fact.intervention_selected_detail_count
            IS DISTINCT FROM old.intervention_selected_detail_count
       OR fact.intervention_recorded_detail_count
            IS DISTINCT FROM old.intervention_recorded_detail_count
       OR fact.positive_with_intervention_detail_count
            IS DISTINCT FROM old.positive_with_intervention_detail_count
       OR fact.temphos_applied_detail_count
            IS DISTINCT FROM old.temphos_applied_detail_count
       OR fact.reported_temphos_ml
            IS DISTINCT FROM old.reported_temphos_ml
       OR fact.growth_regulator_applied_detail_count
            IS DISTINCT FROM old.growth_regulator_applied_detail_count
       OR fact.reported_growth_regulator_grams
            IS DISTINCT FROM old.reported_growth_regulator_grams
       OR fact.production_submission_count
            IS DISTINCT FROM old.production_submission_count
       OR fact.latest_source_date IS DISTINCT FROM old.latest_source_date
       OR fact.latest_submission_created_date
            IS DISTINCT FROM old.latest_submission_created_date
       OR fact.latest_start_entry_time
            IS DISTINCT FROM old.latest_start_entry_time
       OR fact.latest_finished_entry_time
            IS DISTINCT FROM old.latest_finished_entry_time
)
SELECT count(*) AS field_risk_group_mismatches
FROM comparison;

\echo 'LSM28-02 relation rows and disk footprint'
SELECT
    relation.relname AS relation_name,
    relation.reltuples::bigint AS estimated_rows,
    pg_total_relation_size(relation.oid) AS total_bytes
FROM pg_catalog.pg_class relation
JOIN pg_catalog.pg_namespace namespace
    ON namespace.oid = relation.relnamespace
WHERE namespace.nspname = 'lsm_work'
  AND relation.relname IN (
      'lsm_field_event_fact',
      'lsm_field_intervention_selection',
      'lsm_village_workday_status',
      'lsm_field_risk_response_workday'
  )
ORDER BY relation.relname;

\echo 'LSM28-03 direct field-fact risk metric query plan'
EXPLAIN (ANALYZE, BUFFERS, TIMING OFF)
SELECT
    breeding_source_type_code,
    count(*) AS breeding_source_inspections,
    count(larval_presence_flag) AS larval_result_inspections,
    count(*) FILTER (WHERE larval_presence_flag)
        AS larval_positive_inspections,
    count(*) FILTER (
        WHERE intervention_type_item_count > 0
           OR COALESCE(temphos_ml, 0) > 0
           OR COALESCE(growth_regulator_grams, 0) > 0
    ) AS intervention_recorded_inspections,
    sum(temphos_ml) AS reported_temphos_ml,
    sum(growth_regulator_grams) AS reported_growth_regulator_grams
FROM lsm_work.lsm_field_event_fact
WHERE production_classification = 'production'
  AND event_role = 'breeding_source_inspection'
GROUP BY breeding_source_type_code;

\echo 'LSM28-04 intervention-selection metric query plan'
EXPLAIN (ANALYZE, BUFFERS, TIMING OFF)
SELECT
    workday_date,
    intervention_type_code,
    intervention_type_name_en,
    intervention_type_name_ar,
    sum(selected_inspection_count) AS selected_inspections
FROM lsm_work.lsm_field_intervention_selection
GROUP BY
    workday_date,
    intervention_type_code,
    intervention_type_name_en,
    intervention_type_name_ar;

\echo 'LSM28-05 complete target/workday metric query plan'
EXPLAIN (ANALYZE, BUFFERS, TIMING OFF)
SELECT
    workday_date,
    count(DISTINCT target_org_unit_uid) FILTER (
        WHERE assignment_daily_reported_flag = 1
    ) AS daily_locations_reached,
    count(DISTINCT target_org_unit_uid) FILTER (
        WHERE target_cumulative_reached_flag = 1
    ) AS cumulative_locations_reached,
    count(DISTINCT field_team_uid) FILTER (
        WHERE submission_count > 0
    ) AS field_teams_reporting,
    count(DISTINCT field_team_uid) AS configured_field_teams
FROM lsm_work.lsm_village_workday_status
WHERE campaign_start_target_list_key IS NOT NULL
GROUP BY workday_date;

ROLLBACK;
\timing off
