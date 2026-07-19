\set ON_ERROR_STOP on
\pset null 'NULL'
\timing on

BEGIN;
SET LOCAL statement_timeout = '5min';
SET LOCAL lock_timeout = '5s';

\echo 'Step 19E: compare the existing campaign pulse with the target/workday owner'

CREATE TEMP VIEW lsm31_old_team_workday AS
SELECT
    pulse.workday_option_uid,
    pulse.workday_date,
    pulse.operational_supervisor_team_uid,
    pulse.field_team_uid,
    pulse.governorate_uid,
    pulse.district_uid,
    sum(pulse.go_live_target_count)::bigint
        AS campaign_start_locations,
    sum(pulse.daily_distinct_target_count)::bigint
        AS daily_locations_reached,
    sum(pulse.cumulative_snapshot_target_count)::bigint
        AS campaign_locations_reached,
    count(DISTINCT pulse.field_team_uid) FILTER (
        WHERE pulse.configured_current_team_flag
    )::bigint AS configured_field_teams,
    count(DISTINCT pulse.field_team_uid) FILTER (
        WHERE pulse.field_reporting_team_flag
    )::bigint AS field_teams_reporting
FROM lsm_work.lsm_campaign_pulse_workday_dashboard pulse
GROUP BY
    pulse.workday_option_uid,
    pulse.workday_date,
    pulse.operational_supervisor_team_uid,
    pulse.field_team_uid,
    pulse.governorate_uid,
    pulse.district_uid;

CREATE TEMP VIEW lsm31_new_team_workday AS
SELECT
    target.workday_option_uid,
    target.workday_date,
    target.operational_supervisor_team_uid,
    target.field_team_uid,
    target.governorate_uid,
    target.district_uid,
    count(DISTINCT target.target_org_unit_uid) FILTER (
        WHERE target.campaign_start_target_list_key IS NOT NULL
    )::bigint AS campaign_start_locations,
    count(DISTINCT target.target_org_unit_uid) FILTER (
        WHERE target.assignment_daily_reported_flag = 1
    )::bigint AS daily_locations_reached,
    count(DISTINCT target.target_org_unit_uid) FILTER (
        WHERE target.campaign_start_target_list_key IS NOT NULL
          AND target.target_cumulative_reached_flag = 1
    )::bigint AS campaign_locations_reached,
    count(DISTINCT target.field_team_uid) FILTER (
        WHERE target.current_target_list_key IS NOT NULL
    )::bigint AS configured_field_teams,
    count(DISTINCT target.field_team_uid) FILTER (
        WHERE target.current_target_list_key IS NOT NULL
          AND target.submission_count > 0
    )::bigint AS field_teams_reporting
FROM lsm_work.lsm_village_workday_status target
GROUP BY
    target.workday_option_uid,
    target.workday_date,
    target.operational_supervisor_team_uid,
    target.field_team_uid,
    target.governorate_uid,
    target.district_uid;

DO $$
DECLARE
    mismatch_count bigint;
BEGIN
    SELECT count(*)
    INTO mismatch_count
    FROM lsm31_old_team_workday old
    FULL JOIN lsm31_new_team_workday new
        USING (
            workday_option_uid,
            workday_date,
            operational_supervisor_team_uid,
            field_team_uid,
            governorate_uid,
            district_uid
        )
    WHERE old.campaign_start_locations
              IS DISTINCT FROM new.campaign_start_locations
       OR old.configured_field_teams
              IS DISTINCT FROM new.configured_field_teams
       OR COALESCE(new.daily_locations_reached, 0)
              < COALESCE(old.daily_locations_reached, 0)
       OR COALESCE(new.campaign_locations_reached, 0)
              < COALESCE(old.campaign_locations_reached, 0)
       OR COALESCE(new.field_teams_reporting, 0)
              < COALESCE(old.field_teams_reporting, 0);

    IF mismatch_count <> 0 THEN
        RAISE EXCEPTION
            'target rebase preservation mismatch count: %',
            mismatch_count;
    END IF;
END
$$;

SELECT
    'target_progress_old_values_preserved' AS check_name,
    count(*) AS mismatch_count
FROM lsm31_old_team_workday old
FULL JOIN lsm31_new_team_workday new
    USING (
        workday_option_uid,
        workday_date,
        operational_supervisor_team_uid,
        field_team_uid,
        governorate_uid,
        district_uid
    )
WHERE old.campaign_start_locations
          IS DISTINCT FROM new.campaign_start_locations
   OR old.configured_field_teams
          IS DISTINCT FROM new.configured_field_teams
   OR COALESCE(new.daily_locations_reached, 0)
          < COALESCE(old.daily_locations_reached, 0)
   OR COALESCE(new.campaign_locations_reached, 0)
          < COALESCE(old.campaign_locations_reached, 0)
   OR COALESCE(new.field_teams_reporting, 0)
          < COALESCE(old.field_teams_reporting, 0);

\echo 'Step 19E: target population, planned day, zero state, and ratio safety'

DO $$
DECLARE
    mismatch_count bigint;
BEGIN
    SELECT count(*)
    INTO mismatch_count
    FROM (
        SELECT
            target.assignment_uid,
            target.field_team_uid,
            target.target_org_unit_uid,
            count(*) AS workday_rows,
            count(*) FILTER (
                WHERE target.is_planned_workday
            ) AS planned_rows,
            count(DISTINCT target.planned_workday_order)
                AS planned_orders,
            count(DISTINCT target.planned_workday_date)
                AS planned_dates
        FROM lsm_work.lsm_village_workday_status target
        WHERE target.target_membership_status
              <> 'reported_outside_target_scope'
        GROUP BY
            target.assignment_uid,
            target.field_team_uid,
            target.target_org_unit_uid
        HAVING count(*) <> 6
            OR count(*) FILTER (
                WHERE target.is_planned_workday
            ) <> 1
            OR count(DISTINCT target.planned_workday_order) <> 1
            OR count(DISTINCT target.planned_workday_date) <> 1
    ) invalid_target;

    IF mismatch_count <> 0 THEN
        RAISE EXCEPTION
            'target/workday or planned-day population mismatch count: %',
            mismatch_count;
    END IF;

    SELECT count(*)
    INTO mismatch_count
    FROM lsm_work.lsm_village_workday_status target
    WHERE target.planned_workday_order NOT BETWEEN 1 AND 6
       OR target.planned_workday_date IS DISTINCT FROM
          (
              DATE '2026-07-15'
              + target.planned_workday_order::integer - 1
          )
       OR target.is_planned_workday IS DISTINCT FROM
          (
              target.workday_sort_order =
              target.planned_workday_order
          );

    IF mismatch_count <> 0 THEN
        RAISE EXCEPTION
            'planned workday semantic mismatch count: %',
            mismatch_count;
    END IF;

    SELECT count(*)
    INTO mismatch_count
    FROM lsm_work.lsm_village_workday_status target
    WHERE target.campaign_observed_workday_flag IS DISTINCT FROM (
        EXISTS (
            SELECT 1
            FROM lsm_work.lsm_village_workday_status peer
            WHERE peer.workday_option_uid = target.workday_option_uid
              AND peer.submission_count > 0
        )
    );

    IF mismatch_count <> 0 THEN
        RAISE EXCEPTION
            'campaign observed-workday mismatch count: %',
            mismatch_count;
    END IF;

    SELECT count(*)
    INTO mismatch_count
    FROM lsm_work.lsm_village_workday_status target
    WHERE target.submission_count = 0
      AND (
          target.reporting_status <> 'not_reported'
          OR target.assignment_daily_reported_flag <> 0
          OR target.breeding_source_inspection_count <> 0
          OR target.reported_breeding_source_count <> 0
          OR target.larval_answered_inspection_count <> 0
          OR target.larval_positive_inspection_count <> 0
          OR target.intervention_recorded_inspection_count <> 0
          OR target.positive_with_intervention_inspection_count <> 0
          OR target.temphos_applied_inspection_count <> 0
          OR target.reported_temphos_ml <> 0
          OR target.growth_regulator_applied_inspection_count <> 0
          OR target.reported_growth_regulator_grams <> 0
      );

    IF mismatch_count <> 0 THEN
        RAISE EXCEPTION
            'zero-report target contains observed measures: %',
            mismatch_count;
    END IF;

    SELECT count(*)
    INTO mismatch_count
    FROM lsm_work.lsm_village_workday_status target
    WHERE target.larval_positive_inspection_count
              > target.larval_answered_inspection_count
       OR target.positive_with_intervention_inspection_count
              > target.larval_positive_inspection_count
       OR target.intervention_recorded_inspection_count
              > target.breeding_source_inspection_count
       OR target.reported_temphos_ml < 0
       OR target.reported_growth_regulator_grams < 0;

    IF mismatch_count <> 0 THEN
        RAISE EXCEPTION
            'target additive measure or ratio-input mismatch count: %',
            mismatch_count;
    END IF;
END
$$;

SELECT
    count(*) AS target_workday_rows,
    count(DISTINCT assignment_uid) AS target_assignments,
    count(*) FILTER (
        WHERE reporting_status = 'not_reported'
    ) AS unreported_target_workdays,
    count(*) FILTER (
        WHERE is_planned_workday
    ) AS planned_target_rows,
    count(*) FILTER (
        WHERE is_planned_workday
          AND submission_count > 0
    ) AS planned_target_rows_reported,
    max(latest_submission_created_date)
        AS latest_field_submission_time
FROM lsm_work.lsm_village_workday_status;

\echo 'Step 19E: compact plans use only the materialized target owner'

EXPLAIN (ANALYZE, BUFFERS, TIMING OFF)
SELECT
    workday_date,
    count(DISTINCT target_org_unit_uid) FILTER (
        WHERE assignment_daily_reported_flag = 1
    ) AS daily_locations_reached,
    count(DISTINCT target_org_unit_uid) FILTER (
        WHERE campaign_start_target_list_key IS NOT NULL
          AND target_cumulative_reached_flag = 1
    )::numeric
    / NULLIF(
        count(DISTINCT target_org_unit_uid) FILTER (
            WHERE campaign_start_target_list_key IS NOT NULL
        ),
        0
    ) AS campaign_locations_reached_ratio
FROM lsm_work.lsm_village_workday_status
GROUP BY workday_date
ORDER BY workday_date;

EXPLAIN (ANALYZE, BUFFERS, TIMING OFF)
SELECT
    planned_workday_name,
    workday_name,
    count(DISTINCT target_org_unit_uid) FILTER (
        WHERE assignment_daily_reported_flag = 1
    ) AS reported_locations
FROM lsm_work.lsm_village_workday_status
GROUP BY
    planned_workday_order,
    planned_workday_name,
    workday_sort_order,
    workday_name
ORDER BY
    planned_workday_order,
    workday_sort_order;

EXPLAIN (ANALYZE, BUFFERS, TIMING OFF)
SELECT
    operational_supervisor_person_filter_label,
    field_team_person_filter_label,
    target_org_unit_name,
    planned_workday_name,
    workday_name,
    reporting_status_label,
    sum(submission_count) AS field_team_reports,
    sum(breeding_source_inspection_count)
        AS breeding_source_inspections,
    sum(larval_positive_inspection_count)
        AS larval_positive_inspections,
    sum(intervention_recorded_inspection_count)
        AS inspections_with_intervention
FROM lsm_work.lsm_village_workday_status
GROUP BY
    operational_supervisor_person_filter_label,
    field_team_person_filter_label,
    target_org_unit_name,
    planned_workday_name,
    workday_name,
    reporting_status_label
ORDER BY
    field_team_person_filter_label,
    target_org_unit_name,
    workday_name
LIMIT 1000;

ROLLBACK;
\timing off
