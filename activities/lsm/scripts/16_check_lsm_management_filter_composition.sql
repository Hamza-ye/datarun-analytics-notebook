-- Check row preservation and readable identity completeness for the LSM
-- management filter composition.

\set ON_ERROR_STOP on
\pset pager off

BEGIN;
SET TRANSACTION ISOLATION LEVEL REPEATABLE READ;
SET LOCAL statement_timeout = '2min';

DO $check$
DECLARE
    mismatch_count bigint;
BEGIN
    SELECT count(*) INTO mismatch_count
    FROM (
        SELECT
            (SELECT count(*) FROM lsm_work.lsm_submission_status_workday)
                AS base_rows,
            (SELECT count(*) FROM lsm_work.lsm_submission_status_workday_dashboard)
                AS dashboard_rows
        UNION ALL
        SELECT
            (SELECT count(*) FROM lsm_work.lsm_field_progress_workday),
            (SELECT count(*) FROM lsm_work.lsm_field_progress_workday_dashboard)
        UNION ALL
        SELECT
            (SELECT count(*) FROM lsm_work.lsm_supervision_progress_workday),
            (SELECT count(*) FROM lsm_work.lsm_supervision_progress_workday_dashboard)
        UNION ALL
        SELECT
            (SELECT count(*) FROM lsm_work.lsm_larvicide_reported_workday),
            (SELECT count(*) FROM lsm_work.lsm_larvicide_reported_workday_dashboard)
        UNION ALL
        SELECT
            (SELECT count(*) FROM lsm_work.lsm_entomology_observation_summary),
            (SELECT count(*) FROM lsm_work.lsm_entomology_observation_summary_dashboard)
        UNION ALL
        SELECT
            (SELECT count(*) FROM lsm_work.lsm_data_quality_issue),
            (SELECT count(*) FROM lsm_work.lsm_data_quality_issue_dashboard)
    ) comparison
    WHERE base_rows <> dashboard_rows;

    IF mismatch_count <> 0 THEN
        RAISE EXCEPTION 'management composition changed serving row counts';
    END IF;

    SELECT count(*) INTO mismatch_count
    FROM (
        SELECT team_uid
        FROM lsm_work.lsm_team_identity_rollup
        GROUP BY team_uid
        HAVING count(*) <> 1
    ) duplicate;

    IF mismatch_count <> 0 THEN
        RAISE EXCEPTION 'team identity rollup is not one row per team';
    END IF;

    SELECT count(*) INTO mismatch_count
    FROM (
        SELECT
            operational_supervisor_team_uid AS team_uid,
            operational_supervisor_person_filter_label AS filter_label
        FROM lsm_work.lsm_submission_status_workday_dashboard
        UNION ALL
        SELECT
            reporting_team_uid,
            reporting_team_person_filter_label
        FROM lsm_work.lsm_submission_status_workday_dashboard
        UNION ALL
        SELECT field_team_uid, field_team_person_filter_label
        FROM lsm_work.lsm_submission_status_workday_dashboard
        UNION ALL
        SELECT
            operational_supervisor_team_uid,
            operational_supervisor_person_filter_label
        FROM lsm_work.lsm_field_progress_workday_dashboard
        UNION ALL
        SELECT field_team_uid, field_team_person_filter_label
        FROM lsm_work.lsm_field_progress_workday_dashboard
        UNION ALL
        SELECT
            operational_supervisor_team_uid,
            operational_supervisor_person_filter_label
        FROM lsm_work.lsm_supervision_progress_workday_dashboard
        UNION ALL
        SELECT field_team_uid, field_team_person_filter_label
        FROM lsm_work.lsm_supervision_progress_workday_dashboard
        UNION ALL
        SELECT
            operational_supervisor_team_uid,
            operational_supervisor_person_filter_label
        FROM lsm_work.lsm_larvicide_reported_workday_dashboard
        UNION ALL
        SELECT field_team_uid, field_team_person_filter_label
        FROM lsm_work.lsm_larvicide_reported_workday_dashboard
        UNION ALL
        SELECT
            operational_supervisor_team_uid,
            operational_supervisor_person_filter_label
        FROM lsm_work.lsm_entomology_observation_summary_dashboard
        UNION ALL
        SELECT submitting_team_uid, submitting_team_person_filter_label
        FROM lsm_work.lsm_entomology_observation_summary_dashboard
    ) identity
    WHERE team_uid IS NOT NULL AND filter_label IS NULL;

    IF mismatch_count <> 0 THEN
        RAISE EXCEPTION 'a serving team lacks a readable person filter label';
    END IF;

    SELECT count(*) INTO mismatch_count
    FROM lsm_work.lsm_submission_status_workday_dashboard submission
    WHERE (
            submission.operational_role = 'field_work'
        AND (
               submission.field_team_uid IS DISTINCT FROM
                   submission.reporting_team_uid
            OR submission.field_team_person_filter_label IS NULL
        )
    ) OR (
            submission.operational_role <> 'field_work'
        AND (
               submission.field_team_uid IS NOT NULL
            OR submission.field_team_person_filter_label IS NOT NULL
        )
    );

    IF mismatch_count <> 0 THEN
        RAISE EXCEPTION
            'submission field-team filter role is not field-work-only';
    END IF;

    WITH operational_workday AS (
        SELECT workday_code::text, workday_date
        FROM lsm_work.lsm_submission_status_workday_dashboard
        UNION ALL
        SELECT workday_code::text, workday_date
        FROM lsm_work.lsm_field_progress_workday_dashboard
        UNION ALL
        SELECT workday_code::text, workday_date
        FROM lsm_work.lsm_supervision_progress_workday_dashboard
        UNION ALL
        SELECT workday_code::text, workday_date
        FROM lsm_work.lsm_larvicide_reported_workday_dashboard
        UNION ALL
        SELECT workday_code::text, workday_date
        FROM lsm_work.lsm_field_intervention_workday_dashboard
    ),
    accepted_workday AS (
        SELECT workday_code, min(workday_date) AS workday_date
        FROM operational_workday
        WHERE workday_code IS NOT NULL
          AND workday_date IS NOT NULL
        GROUP BY workday_code
        HAVING count(DISTINCT workday_date) = 1
    )
    SELECT count(*) INTO mismatch_count
    FROM lsm_work.lsm_data_quality_issue_dashboard quality
    JOIN accepted_workday accepted
        ON accepted.workday_code = quality.workday_code
    WHERE quality.workday_date IS DISTINCT FROM accepted.workday_date;

    IF mismatch_count <> 0 THEN
        RAISE EXCEPTION
            'quality workday date differs from the operational workday axis';
    END IF;
END
$check$;

SELECT
    'submission' AS surface,
    count(*) AS row_count,
    count(*) FILTER (
        WHERE reporting_team_occupant_first_names IS NOT NULL
    ) AS rows_with_team_people
FROM lsm_work.lsm_submission_status_workday_dashboard
UNION ALL
SELECT
    'field',
    count(*),
    count(*) FILTER (WHERE field_team_occupant_first_names IS NOT NULL)
FROM lsm_work.lsm_field_progress_workday_dashboard
UNION ALL
SELECT
    'supervision',
    count(*),
    count(*) FILTER (WHERE field_team_occupant_first_names IS NOT NULL)
FROM lsm_work.lsm_supervision_progress_workday_dashboard
UNION ALL
SELECT
    'larvicide',
    count(*),
    count(*) FILTER (WHERE field_team_occupant_first_names IS NOT NULL)
FROM lsm_work.lsm_larvicide_reported_workday_dashboard
UNION ALL
SELECT
    'entomology',
    count(*),
    count(*) FILTER (WHERE submitting_team_occupant_first_names IS NOT NULL)
FROM lsm_work.lsm_entomology_observation_summary_dashboard
UNION ALL
SELECT
    'quality',
    count(*),
    count(*) FILTER (WHERE submitting_team_occupant_first_names IS NOT NULL)
FROM lsm_work.lsm_data_quality_issue_dashboard
ORDER BY surface;

ROLLBACK;
