-- Validate the first field/supervision/larvicide production sync after the
-- foundation, authority, and metric builds and checks have passed.
--
-- This script is safe before the first operational production row arrives. In
-- that state it reports pending_no_operational_production and still checks the
-- zero-state and baseline interfaces. It does not manufacture a pass for the
-- later Superset reconciliation, which is recorded in lsm004 provenance only
-- after the owner recognizes the first production sync.

\pset null 'NULL'

BEGIN;

CREATE TEMPORARY TABLE lsm_first_production_check_result (
    check_name text PRIMARY KEY,
    blocking_flag boolean NOT NULL,
    issue_count bigint NOT NULL,
    check_detail text NOT NULL
) ON COMMIT DROP;

CREATE TEMPORARY TABLE first_sync_observed_submission ON COMMIT DROP AS
SELECT * FROM lsm_work.lsm_observed_submission;

CREATE TEMPORARY TABLE first_sync_field_authority ON COMMIT DROP AS
SELECT * FROM lsm_work.lsm_field_authority_projection;

CREATE TEMPORARY TABLE first_sync_supervision_authority ON COMMIT DROP AS
SELECT * FROM lsm_work.lsm_supervision_authority_projection;

CREATE TEMPORARY TABLE first_sync_larvicide_authority ON COMMIT DROP AS
SELECT * FROM lsm_work.lsm_larvicide_authority_projection;

CREATE TEMPORARY TABLE first_sync_submission_status ON COMMIT DROP AS
SELECT * FROM lsm_work.lsm_submission_status_workday;

CREATE TEMPORARY TABLE first_sync_field_progress ON COMMIT DROP AS
SELECT * FROM lsm_work.lsm_field_progress_workday;

CREATE TEMPORARY TABLE first_sync_supervision_progress ON COMMIT DROP AS
SELECT * FROM lsm_work.lsm_supervision_progress_workday;

CREATE TEMPORARY TABLE first_sync_larvicide_reported ON COMMIT DROP AS
SELECT * FROM lsm_work.lsm_larvicide_reported_workday;

CREATE TEMPORARY TABLE first_sync_entomology_summary ON COMMIT DROP AS
SELECT * FROM lsm_work.lsm_entomology_observation_summary;

CREATE TEMPORARY TABLE first_sync_quality_issue ON COMMIT DROP AS
SELECT * FROM lsm_work.lsm_data_quality_issue;

WITH operational_production AS (
    SELECT *
    FROM first_sync_observed_submission
    WHERE production_classification = 'production'
      AND operational_role IN (
          'field_work', 'supervision', 'larvicide_movement'
      )
),
check_result AS (
    SELECT
        'pending_no_operational_production'::text AS check_name,
        false AS blocking_flag,
        CASE WHEN count(*) = 0 THEN 1 ELSE 0 END::bigint AS issue_count,
        'one means field/supervision/larvicide production has not arrived; zero-state work remains valid'::text
            AS check_detail
    FROM operational_production

    UNION ALL
    SELECT
        'production_classification_boundary_mismatch', true, count(*),
        'form role and operational date agree with the confirmed date-level production rule'
    FROM first_sync_observed_submission
    WHERE operational_role IN (
              'field_work', 'supervision', 'larvicide_movement'
          )
      AND production_classification IS DISTINCT FROM CASE
              WHEN operational_role IN ('field_work', 'supervision')
                  THEN CASE
                      WHEN COALESCE(
                               source_date::date,
                               submission_created_date::date
                           ) >= activity_start_date::date
                          THEN 'production'
                      ELSE 'training_test'
                  END
              WHEN operational_role = 'larvicide_movement'
                  THEN CASE
                      WHEN larvicide_movement_code_count = 0
                          THEN 'unclassified_missing_movement'
                      WHEN larvicide_warehouse_balance_movement_code_count > 0
                          THEN 'production'
                      WHEN workday_option_uid IS NOT NULL
                       AND COALESCE(
                               source_date::date,
                               submission_created_date::date
                           ) >= activity_start_date::date
                          THEN 'production'
                      ELSE 'training_test'
                  END
              ELSE 'training_test'
          END

    UNION ALL
    SELECT
        'larvicide_detail_classification_boundary_mismatch', true, count(*),
        'warehouse balances are official while field-team movements start on the activity calendar date'
    FROM first_sync_larvicide_authority
    WHERE production_classification IS DISTINCT FROM CASE
        WHEN lower(movement_code) IN ('opening', 'closing')
            THEN 'production'
        WHEN workday_option_uid IS NOT NULL
         AND COALESCE(
                 source_date::date,
                 submission_created_date::date
             ) >= (
                 SELECT activity.start_date::date
                 FROM public.activity activity
                 WHERE activity.uid = 'GipTtuKF85W'
             ) THEN 'production'
        ELSE 'training_test'
    END

    UNION ALL
    SELECT
        'production_workday_missing', true, count(*),
        'every operational production submission resolves its selected workday'
    FROM operational_production
    WHERE workday_option_uid IS NULL OR workday_code IS NULL

    UNION ALL
    SELECT
        'production_source_date_missing', true, count(*),
        'every operational production submission retains its selected business date'
    FROM operational_production
    WHERE operational_role IN ('field_work', 'supervision')
      AND source_date IS NULL

    UNION ALL
    SELECT
        'production_recorded_context_missing', true, count(*),
        'every operational production submission retains recorded assignment, team, and target lineage'
    FROM operational_production
    WHERE recorded_assignment_uid IS NULL
       OR recorded_team_uid IS NULL
       OR recorded_target_org_unit_uid IS NULL

    UNION ALL
    SELECT
        'production_root_or_scope_unresolved', true, count(*),
        'every operational production submission has one active root and accepted activity/template eligibility'
    FROM operational_production
    WHERE root_integrity_status <> 'valid'
       OR activity_template_scope_key IS NULL
       OR activity_template_scope_quality_status = 'unresolved'

    UNION ALL
    SELECT
        'submission_status_production_count_mismatch', true,
        abs(
            (SELECT count(*) FROM operational_production)
            - (
                SELECT COALESCE(sum(production_submission_count), 0)
                FROM first_sync_submission_status
                WHERE operational_role IN (
                    'field_work', 'supervision', 'larvicide_movement'
                )
            )
        )::bigint,
        'form/team/workday production submission counts reconcile to observed submissions'

    UNION ALL
    SELECT
        'field_metric_submission_count_mismatch', true,
        abs(
            (
                SELECT count(*) FROM operational_production
                WHERE operational_role = 'field_work'
            )
            - (
                SELECT COALESCE(sum(production_submission_count), 0)
                FROM first_sync_field_progress
            )
        )::bigint,
        'field metric production submissions reconcile to observed field submissions'

    UNION ALL
    SELECT
        'field_metric_detail_count_mismatch', true,
        abs(
            (
                SELECT count(*)
                FROM first_sync_field_authority
                WHERE production_classification = 'production'
            )
            - (
                SELECT COALESCE(sum(breeding_source_detail_count), 0)
                FROM first_sync_field_progress
            )
        )::bigint,
        'field metric detail count reconciles to production field authority rows'

    UNION ALL
    SELECT
        'supervision_metric_detail_count_mismatch', true,
        abs(
            (
                SELECT count(*)
                FROM first_sync_supervision_authority
                WHERE production_classification = 'production'
            )
            - (
                SELECT COALESCE(sum(report_detail_count), 0)
                FROM first_sync_supervision_progress
            )
        )::bigint,
        'supervision metric detail counts reconcile to production supervision authority rows'

    UNION ALL
    SELECT
        'larvicide_metric_detail_count_mismatch', true,
        abs(
            (
                SELECT count(*)
                FROM first_sync_larvicide_authority
                WHERE production_classification = 'production'
            )
            - (
                SELECT COALESCE(sum(movement_detail_count), 0)
                FROM first_sync_larvicide_reported
            )
        )::bigint,
        'larvicide metric detail counts reconcile to production movement authority rows'

    UNION ALL
    SELECT
        'entomology_visit_count_mismatch', true,
        abs(
            (
                SELECT count(*)
                FROM first_sync_observed_submission
                WHERE production_classification = 'production'
                  AND operational_role IN (
                      'indoor_entomology', 'outdoor_entomology'
                  )
            )
            - (
                SELECT COALESCE(sum(visit_count), 0)
                FROM first_sync_entomology_summary
            )
        )::bigint,
        'entomology baseline/current production visits reconcile without closing the baseline UID set'

    UNION ALL
    SELECT
        'metric_zero_state_disappeared', true, count(*),
        'configured operational interfaces remain visible even before a role reports production'
    FROM (
        VALUES
            (
                'field_progress',
                (SELECT count(*) FROM first_sync_field_progress)
            ),
            (
                'supervision_progress',
                (SELECT count(*) FROM first_sync_supervision_progress)
            ),
            (
                'larvicide_reported',
                (SELECT count(*) FROM first_sync_larvicide_reported)
            )
    ) AS surface(surface_name, row_count)
    WHERE row_count = 0

    UNION ALL
    SELECT
        'production_noncurrent_template_rows', false, count(*),
        'older-version production rows stay visible with warnings and current fields still own live metrics'
    FROM operational_production
    WHERE NOT current_template_version_flag

    UNION ALL
    SELECT
        'production_visible_quality_issues', false, count(*),
        'warnings and unresolved issues affecting operational production remain visible for review'
    FROM first_sync_quality_issue issue
    WHERE issue.submission_uid IN (
        SELECT submission_uid FROM operational_production
    )
)
INSERT INTO lsm_first_production_check_result (
    check_name,
    blocking_flag,
    issue_count,
    check_detail
)
SELECT check_name, blocking_flag, issue_count, check_detail
FROM check_result;

\echo '1) First-production standing'
SELECT
    CASE
        WHEN count(*) FILTER (
                 WHERE production_classification = 'production'
                   AND operational_role IN (
                       'field_work', 'supervision', 'larvicide_movement'
                   )
             ) = 0 THEN 'pending_no_operational_production'
        ELSE 'operational_production_present'
    END AS first_production_status,
    count(*) FILTER (
        WHERE production_classification = 'production'
          AND operational_role = 'field_work'
    ) AS field_production_submissions,
    count(*) FILTER (
        WHERE production_classification = 'production'
          AND operational_role = 'supervision'
    ) AS supervision_production_submissions,
    count(*) FILTER (
        WHERE production_classification = 'production'
          AND operational_role = 'larvicide_movement'
    ) AS larvicide_production_submissions,
    count(*) FILTER (
        WHERE production_classification = 'production'
          AND operational_role IN (
              'indoor_entomology', 'outdoor_entomology'
          )
    ) AS entomology_production_submissions
FROM first_sync_observed_submission;

\echo '2) Blocking invariants and visible first-sync information'
SELECT
    check_name,
    CASE WHEN blocking_flag THEN 'blocking' ELSE 'information' END AS class,
    issue_count,
    check_detail
FROM lsm_first_production_check_result
ORDER BY blocking_flag DESC, check_name;

\echo '3) Operational production by role and selected workday'
SELECT
    operational_role,
    workday_code,
    count(*) AS production_submissions,
    count(DISTINCT recorded_team_uid) AS reporting_teams,
    count(DISTINCT recorded_target_org_unit_uid) AS reported_targets,
    max(source_date) AS latest_source_date,
    max(submission_created_date) AS latest_submission_created_date,
    max(finished_entry_time) AS latest_finished_entry_time
FROM first_sync_observed_submission
WHERE production_classification = 'production'
  AND operational_role IN (
      'field_work', 'supervision', 'larvicide_movement'
  )
GROUP BY operational_role, workday_code
ORDER BY operational_role, workday_code;

\echo '4) Visible issue distribution'
SELECT issue_family, issue_code, issue_severity, count(*) AS issue_count
FROM first_sync_quality_issue
GROUP BY issue_family, issue_code, issue_severity
ORDER BY issue_family, issue_code, issue_severity;

DO $check$
DECLARE
    blocking_issue_count bigint;
    blocking_summary text;
BEGIN
    SELECT
        COALESCE(sum(issue_count), 0),
        string_agg(
            check_name || '=' || issue_count::text,
            ', ' ORDER BY check_name
        ) FILTER (WHERE issue_count > 0)
    INTO blocking_issue_count, blocking_summary
    FROM lsm_first_production_check_result
    WHERE blocking_flag;

    IF blocking_issue_count > 0 THEN
        RAISE EXCEPTION
            'LSM first-production checks failed (% issues): %',
            blocking_issue_count,
            blocking_summary;
    END IF;
END
$check$;

ROLLBACK;
