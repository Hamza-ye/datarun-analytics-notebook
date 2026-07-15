-- Lightweight daily LSM drift, freshness, scope, and issue check.
--
-- Run this after the full foundation/authority/metric checks (04, 06, 08) and
-- the pending-safe first-production check (09). It reports raw operational
-- timestamps and ages without inventing a stale/fresh threshold.

\pset null 'NULL'

BEGIN;

CREATE TEMPORARY TABLE lsm_daily_check_result (
    check_name text PRIMARY KEY,
    blocking_flag boolean NOT NULL,
    issue_count bigint NOT NULL,
    check_detail text NOT NULL
) ON COMMIT DROP;

CREATE TEMPORARY TABLE daily_observed_submission ON COMMIT DROP AS
SELECT * FROM lsm_work.lsm_observed_submission;

CREATE TEMPORARY TABLE daily_observed_value ON COMMIT DROP AS
SELECT * FROM lsm_work.lsm_observed_value;

CREATE TEMPORARY TABLE daily_readiness ON COMMIT DROP AS
SELECT * FROM lsm_work.lsm_scope_readiness_projection;

CREATE TEMPORARY TABLE daily_quality_issue ON COMMIT DROP AS
SELECT * FROM lsm_work.lsm_data_quality_issue;

WITH expected_template(
    template_uid,
    operational_role,
    accepted_current_version_no
) AS (
    VALUES
        ('Eelt7ZePvz0', 'field_work', 36::bigint),
        ('QIMwgBqVsqW', 'supervision', 3::bigint),
        ('gGyX1CVnOaw', 'larvicide_movement', 16::bigint),
        ('Ls9TW9eSlYH', 'outdoor_entomology', 10::bigint),
        ('ONIaOpzoYAe', 'indoor_entomology', 53::bigint)
),
active_source_submission AS (
    SELECT submission.uid AS submission_uid
    FROM public.data_submission submission
    JOIN expected_template template
        ON template.template_uid = submission.template_uid
    WHERE submission.activity_uid = 'GipTtuKF85W'
      AND NOT COALESCE(submission.deleted, false)
      AND submission.deleted_at IS NULL
),
current_version AS (
    SELECT DISTINCT
        template_uid,
        operational_role,
        current_template_version_no
    FROM daily_readiness
),
workday_option AS (
    SELECT DISTINCT
        element.template_uid,
        option_value.uid AS workday_option_uid,
        option_value.code AS workday_code,
        option_value.name AS workday_name,
        option_value.sort_order AS workday_sort_order
    FROM public.canonical_element element
    JOIN public.option_set option_set
        ON option_set.uid = element.option_set_uid
    JOIN public.option_value option_value
        ON option_value.option_set_id = option_set.id
    WHERE element.template_uid IN (
        'Eelt7ZePvz0', 'QIMwgBqVsqW', 'gGyX1CVnOaw'
    )
      AND lower(element.safe_name) = 'workdays'
      AND option_value.deleted_at IS NULL
),
workday_alignment AS (
    SELECT
        workday_option_uid,
        count(DISTINCT template_uid) AS template_count,
        count(DISTINCT workday_code) AS code_count,
        count(DISTINCT workday_name) AS name_count,
        count(DISTINCT workday_sort_order) AS sort_order_count
    FROM workday_option
    GROUP BY workday_option_uid
),
observed_value_count AS (
    SELECT submission_uid, count(*) AS value_count
    FROM daily_observed_value
    GROUP BY submission_uid
),
check_result AS (
    SELECT
        'missing_activity_template_scope_pairs'::text AS check_name,
        true AS blocking_flag,
        count(*) AS issue_count,
        'all five LSM activity/template pairs remain accepted in shared scope authority'::text
            AS check_detail
    FROM expected_template expected
    WHERE NOT EXISTS (
        SELECT 1
        FROM ref_core.activity_template_scope scope
        WHERE scope.activity_uid = 'GipTtuKF85W'
          AND scope.template_uid = expected.template_uid
          AND scope.activity_template_scope_status =
              'assignment_and_permission_eligible'
          AND scope.quality_status = 'valid'
    )

    UNION ALL
    SELECT
        'accepted_current_template_version_drift', true, count(*),
        'current template versions match the accepted live field contract'
    FROM expected_template expected
    LEFT JOIN current_version current
        ON current.template_uid = expected.template_uid
       AND current.operational_role = expected.operational_role
    WHERE current.template_uid IS NULL
       OR current.current_template_version_no <>
          expected.accepted_current_version_no

    UNION ALL
    SELECT
        'active_submission_conservation_mismatch', true, count(*),
        'every active source submission in the fixed boundary appears once in the observed surface'
    FROM (
        SELECT
            COALESCE(source.submission_uid, observed.submission_uid)
                AS submission_uid
        FROM active_source_submission source
        FULL JOIN daily_observed_submission observed
            ON observed.submission_uid = source.submission_uid
        WHERE source.submission_uid IS NULL
           OR observed.submission_uid IS NULL
    ) issue

    UNION ALL
    SELECT
        'duplicate_observed_submission_key', true, count(*),
        'observed submission UID and stable key remain unique'
    FROM (
        SELECT submission_uid
        FROM daily_observed_submission
        GROUP BY submission_uid
        HAVING count(*) > 1
        UNION ALL
        SELECT observed_submission_key
        FROM daily_observed_submission
        GROUP BY observed_submission_key
        HAVING count(*) > 1
    ) issue

    UNION ALL
    SELECT
        'duplicate_observed_value_key', true, count(*),
        'canonical tall IDs and observed-value keys remain unique'
    FROM (
        SELECT tall_id::text AS value_key
        FROM daily_observed_value
        GROUP BY tall_id
        HAVING count(*) > 1
        UNION ALL
        SELECT observed_value_key AS value_key
        FROM daily_observed_value
        GROUP BY observed_value_key
        HAVING count(*) > 1
    ) issue

    UNION ALL
    SELECT
        'submission_event_value_rollup_mismatch', true, count(*),
        'root/detail events and canonical values reconcile per active submission'
    FROM daily_observed_submission submission
    LEFT JOIN observed_value_count value
        ON value.submission_uid = submission.submission_uid
    WHERE submission.active_event_count <>
          submission.root_event_count + submission.detail_event_count
       OR submission.canonical_value_count <>
          COALESCE(value.value_count, 0)

    UNION ALL
    SELECT
        'workday_option_alignment_drift', true, count(*),
        'field, supervision, and larvicide forms retain the same current workday UID/code/name/order set'
    FROM workday_alignment
    WHERE template_count <> 3
       OR code_count <> 1
       OR name_count <> 1
       OR sort_order_count <> 1

    UNION ALL
    SELECT
        'duplicate_readiness_key', true, count(*),
        'assignment/form readiness grain remains unique'
    FROM (
        SELECT readiness_key
        FROM daily_readiness
        GROUP BY readiness_key
        HAVING count(*) > 1
    ) issue

    UNION ALL
    SELECT
        'duplicate_quality_issue_key', true, count(*),
        'issue code plus affected lineage key remains unique'
    FROM (
        SELECT data_quality_issue_key
        FROM daily_quality_issue
        GROUP BY data_quality_issue_key
        HAVING count(*) > 1
    ) issue

    UNION ALL
    SELECT
        'current_scope_change_rows', false, count(*),
        'snapshot/live additions or removals remain visible and do not rewrite the stable denominator'
    FROM daily_readiness
    WHERE scope_change_status NOT IN (
        'in_snapshot_and_live', 'not_applicable'
    )

    UNION ALL
    SELECT
        'readiness_warning_or_unresolved_rows', false, count(*),
        'current readiness warnings stay visible for operational review'
    FROM daily_readiness
    WHERE readiness_quality_status <> 'valid'

    UNION ALL
    SELECT
        'observed_warning_or_unresolved_submissions', false, count(*),
        'observed warnings stay visible without excluding submissions'
    FROM daily_observed_submission
    WHERE observed_quality_status <> 'valid'

    UNION ALL
    SELECT
        'observed_values_outside_current_model', false, count(*),
        'older or unexpected canonical fields retain lineage but do not override current field meaning'
    FROM daily_observed_value
    WHERE NOT current_model_element_flag

    UNION ALL
    SELECT
        'unresolved_observed_references', false, count(*),
        'unresolved Team/Option/OrgUnit values remain visible for follow-up'
    FROM daily_observed_value
    WHERE reference_resolution_status = 'unresolved_reference'

    UNION ALL
    SELECT
        'open_data_quality_issues', false, count(*),
        'current issue rows are visible diagnostics rather than a blended score'
    FROM daily_quality_issue
)
INSERT INTO lsm_daily_check_result (
    check_name,
    blocking_flag,
    issue_count,
    check_detail
)
SELECT check_name, blocking_flag, issue_count, check_detail
FROM check_result;

\echo '1) Daily blocking invariants and visible information'
SELECT
    check_name,
    CASE WHEN blocking_flag THEN 'blocking' ELSE 'information' END AS class,
    issue_count,
    check_detail
FROM lsm_daily_check_result
ORDER BY blocking_flag DESC, check_name;

\echo '2) Raw operational freshness by role and classification'
SELECT
    current_timestamp AS database_checked_at,
    operational_role,
    production_classification,
    entomology_phase,
    count(*) AS submissions,
    max(source_date) AS latest_source_date,
    max(submission_created_date) AS latest_submission_created_date,
    current_timestamp - max(submission_created_date)
        AS age_since_latest_submission_creation,
    max(start_entry_time) AS latest_start_entry_time,
    max(finished_entry_time) AS latest_finished_entry_time
FROM daily_observed_submission
GROUP BY operational_role, production_classification, entomology_phase
ORDER BY operational_role, production_classification, entomology_phase;

\echo '3) Readiness, observation, and scope-change shape'
SELECT
    operational_role,
    observation_status,
    scope_change_status,
    readiness_quality_status,
    count(*) AS readiness_rows,
    count(DISTINCT team_uid) AS teams,
    count(DISTINCT target_org_unit_uid) AS targets,
    sum(production_submission_count) AS production_submissions
FROM daily_readiness
GROUP BY
    operational_role,
    observation_status,
    scope_change_status,
    readiness_quality_status
ORDER BY
    operational_role,
    observation_status,
    scope_change_status,
    readiness_quality_status;

\echo '4) Observed template versions and current-field coverage'
SELECT
    submission.operational_role,
    submission.template_uid,
    submission.template_version_no,
    submission.current_template_version_no,
    submission.current_template_version_flag,
    count(DISTINCT submission.submission_uid) AS submissions,
    count(value.tall_id) AS canonical_values,
    count(value.tall_id) FILTER (
        WHERE value.current_model_element_flag
    ) AS current_model_values,
    count(value.tall_id) FILTER (
        WHERE NOT value.current_model_element_flag
    ) AS outside_current_model_values
FROM daily_observed_submission submission
LEFT JOIN daily_observed_value value
    ON value.submission_uid = submission.submission_uid
GROUP BY
    submission.operational_role,
    submission.template_uid,
    submission.template_version_no,
    submission.current_template_version_no,
    submission.current_template_version_flag
ORDER BY
    submission.operational_role,
    submission.template_uid,
    submission.template_version_no;

\echo '5) Current workday option contract'
SELECT DISTINCT
    element.template_uid,
    option_value.uid AS workday_option_uid,
    option_value.code AS workday_code,
    option_value.name AS workday_name,
    option_value.sort_order AS workday_sort_order
FROM public.canonical_element element
JOIN public.option_set option_set
    ON option_set.uid = element.option_set_uid
JOIN public.option_value option_value
    ON option_value.option_set_id = option_set.id
WHERE element.template_uid IN (
    'Eelt7ZePvz0', 'QIMwgBqVsqW', 'gGyX1CVnOaw'
)
  AND lower(element.safe_name) = 'workdays'
  AND option_value.deleted_at IS NULL
ORDER BY workday_sort_order, workday_code, template_uid;

\echo '6) Current quality issue distribution'
SELECT issue_family, issue_code, issue_severity, count(*) AS issue_count
FROM daily_quality_issue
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
    FROM lsm_daily_check_result
    WHERE blocking_flag;

    IF blocking_issue_count > 0 THEN
        RAISE EXCEPTION
            'LSM daily checks failed (% issues): %',
            blocking_issue_count,
            blocking_summary;
    END IF;
END
$check$;

ROLLBACK;
