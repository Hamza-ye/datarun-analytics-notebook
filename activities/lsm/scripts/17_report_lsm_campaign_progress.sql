-- Compact management progress readout from the checked LSM serving surfaces.

\set ON_ERROR_STOP on
\pset pager off
\pset null 'NULL'

\echo 'LSM17-01 production submissions and reporting teams by selected workday'
SELECT
    workday_date,
    operational_role,
    sum(production_submission_count) AS production_submissions,
    count(DISTINCT reporting_team_uid) FILTER (
        WHERE reporting_status = 'observed'
    ) AS observed_reporting_teams,
    count(DISTINCT reporting_team_uid) FILTER (
        WHERE configured_current_team_flag
    ) AS configured_reporting_teams,
    max(latest_submission_created_date) AS latest_submission_created_date
FROM lsm_work.lsm_submission_status_workday_dashboard
WHERE workday_date <= current_date
GROUP BY workday_date, operational_role
ORDER BY workday_date, operational_role;

\echo 'LSM17-02 direct field progress by selected workday'
SELECT
    workday_date,
    sum(production_submission_count) AS production_submissions,
    sum(daily_distinct_target_count) AS daily_targets_worked,
    sum(cumulative_snapshot_target_count) AS cumulative_snapshot_targets,
    sum(go_live_target_count) AS go_live_snapshot_targets,
    round(
        100 * sum(cumulative_snapshot_target_count)::numeric
        / NULLIF(sum(go_live_target_count), 0),
        2
    ) AS cumulative_snapshot_progress_percent,
    sum(cumulative_live_target_count) AS cumulative_live_targets,
    sum(live_target_count) AS current_live_targets,
    round(
        100 * sum(cumulative_live_target_count)::numeric
        / NULLIF(sum(live_target_count), 0),
        2
    ) AS cumulative_live_progress_percent,
    max(latest_submission_created_date) AS latest_submission_created_date
FROM lsm_work.lsm_field_progress_workday_dashboard
WHERE workday_date <= current_date
GROUP BY workday_date
ORDER BY workday_date;

\echo 'LSM17-03 supervision reporting coverage by selected workday'
SELECT
    workday_date,
    count(DISTINCT field_team_uid) FILTER (
        WHERE current_managed_team_flag
    ) AS expected_managed_teams,
    count(DISTINCT field_team_uid) FILTER (
        WHERE current_managed_team_flag
          AND observation_status = 'observed'
    ) AS reported_managed_teams,
    count(DISTINCT field_team_uid) FILTER (
        WHERE current_managed_team_flag
          AND observation_status <> 'observed'
    ) AS not_yet_reported_managed_teams,
    max(latest_report_submission_created_date)
        AS latest_report_submission_created_date
FROM lsm_work.lsm_supervision_progress_workday_dashboard
WHERE workday_date <= current_date
GROUP BY workday_date
ORDER BY workday_date;

\echo 'LSM17-04 reported larvicide quantities by workday/product/unit/movement'
SELECT
    workday_date,
    larvicide_name,
    submitted_unit_name,
    base_unit_code,
    movement_name,
    sum(reported_single_field_native_quantity)
        AS reported_native_quantity,
    sum(reported_single_field_normalized_quantity)
        AS reported_normalized_quantity,
    max(latest_submission_created_date) AS latest_submission_created_date
FROM lsm_work.lsm_larvicide_reported_workday_dashboard
WHERE workday_date <= current_date
  AND reported_single_field_native_quantity IS NOT NULL
GROUP BY
    workday_date,
    larvicide_name,
    submitted_unit_name,
    base_unit_code,
    movement_name
ORDER BY
    workday_date,
    larvicide_name,
    submitted_unit_name,
    movement_name;

\echo 'LSM17-05 entomology observation context'
SELECT
    entomology_phase,
    entomology_form_role,
    sum(visit_count) AS visits,
    sum(total_detail_count) AS details,
    sum(habitats_explored_count) AS habitats_explored,
    sum(habitats_positive_count) AS habitats_positive,
    max(latest_submission_created_date) AS latest_submission_created_date
FROM lsm_work.lsm_entomology_observation_summary_dashboard
GROUP BY entomology_phase, entomology_form_role
ORDER BY entomology_phase, entomology_form_role;
