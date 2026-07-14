-- Check the generated ICCM observed participation candidate.

\pset null 'NULL'

\echo '1) Grain and row counts'
SELECT
    count(*) AS rows,
    count(DISTINCT observed_participation_key) AS distinct_keys,
    count(DISTINCT root_event_id) FILTER (WHERE root_event_id IS NOT NULL)
        AS root_events,
    count(*) FILTER (WHERE root_event_id IS NULL) AS submission_only_gap_rows,
    count(DISTINCT submission_uid) AS submissions,
    count(DISTINCT actor_team_uid) AS actor_teams
FROM iccm_work.iccm_observed_participation;

\echo '2) Counts by observed lane and template'
SELECT
    observed_lane,
    work_type,
    activity_code,
    template_code,
    observed_status,
    observed_quality_status,
    count(*) AS rows,
    count(DISTINCT submission_uid) AS submissions,
    count(DISTINCT root_event_id) FILTER (WHERE root_event_id IS NOT NULL)
        AS root_events,
    count(*) FILTER (WHERE root_event_id IS NULL) AS submission_only_gap_rows,
    sum(active_event_count) AS active_events,
    sum(active_tall_row_count) AS active_tall_rows,
    count(DISTINCT actor_team_uid) AS actor_teams
FROM iccm_work.iccm_observed_participation
GROUP BY
    observed_lane,
    work_type,
    activity_code,
    template_code,
    observed_status,
    observed_quality_status
ORDER BY observed_lane, work_type, observed_status, observed_quality_status;

\echo '3) Active submission to participation coverage'
WITH scope(activity_uid, template_uid, observed_lane, work_type) AS (
    VALUES
        ('ukOZze4TzAU'::text, 'RQlMiMcukid'::text, 'chv_direct_work'::text, 'awareness'::text),
        ('ukOZze4TzAU'::text, 'KcsA3KETRbY'::text, 'chv_direct_work'::text, 'case_register'::text),
        ('ukOZze4TzAU'::text, 'zglED4TsbTh'::text, 'chv_direct_work'::text, 'stock_consumption'::text),
        ('XOfojOXGhhn'::text, 'uTociSCWOiK'::text, 'tfc_monthly_support'::text, 'tfc_monthly_report'::text)
),
active_submission AS (
    SELECT
        s.observed_lane,
        s.work_type,
        s.activity_uid,
        s.template_uid,
        ds.uid AS submission_uid
    FROM scope s
    JOIN public.data_submission ds
        ON ds.activity_uid = s.activity_uid
       AND ds.template_uid = s.template_uid
    WHERE NOT COALESCE(ds.deleted, false)
      AND ds.deleted_at IS NULL
),
active_root_event AS (
    SELECT
        s.submission_uid,
        count(*) AS active_root_event_count
    FROM active_submission s
    JOIN public.events e
        ON e.submission_uid = s.submission_uid
       AND e.activity_uid = s.activity_uid
       AND e.template_uid = s.template_uid
    WHERE e.deleted_at IS NULL
      AND e.parent_event_id IS NULL
    GROUP BY s.submission_uid
),
participation AS (
    SELECT
        submission_uid,
        count(*) AS participation_rows,
        count(*) FILTER (WHERE root_event_id IS NOT NULL)
            AS participation_root_event_rows,
        count(*) FILTER (WHERE root_event_id IS NULL)
            AS participation_submission_only_rows
    FROM iccm_work.iccm_observed_participation
    GROUP BY submission_uid
)
SELECT
    s.observed_lane,
    s.work_type,
    count(*) AS active_submissions,
    count(*) FILTER (WHERE re.submission_uid IS NOT NULL)
        AS active_submissions_with_root_event,
    count(*) FILTER (WHERE re.submission_uid IS NULL)
        AS active_submissions_without_root_event,
    COALESCE(sum(re.active_root_event_count), 0) AS active_root_events,
    COALESCE(sum(p.participation_rows), 0) AS participation_rows,
    COALESCE(sum(p.participation_root_event_rows), 0)
        AS participation_root_event_rows,
    COALESCE(sum(p.participation_submission_only_rows), 0)
        AS participation_submission_only_rows,
    count(*) FILTER (WHERE p.submission_uid IS NULL)
        AS active_submissions_missing_from_participation
FROM active_submission s
LEFT JOIN active_root_event re
    ON re.submission_uid = s.submission_uid
LEFT JOIN participation p
    ON p.submission_uid = s.submission_uid
GROUP BY s.observed_lane, s.work_type
ORDER BY s.observed_lane, s.work_type;

\echo '4) Duplicate and source-only invariant checks'
WITH checks AS (
    SELECT 'duplicate_observed_participation_key' AS check_name, count(*) AS issue_count
    FROM (
        SELECT observed_participation_key
        FROM iccm_work.iccm_observed_participation
        GROUP BY observed_participation_key
        HAVING count(*) > 1
    ) d
    UNION ALL
    SELECT 'duplicate_root_event_id', count(*)
    FROM (
        SELECT root_event_id
        FROM iccm_work.iccm_observed_participation
        WHERE root_event_id IS NOT NULL
        GROUP BY root_event_id
        HAVING count(*) > 1
    ) d
    UNION ALL
    SELECT 'duplicate_submission_only_gap_row', count(*)
    FROM (
        SELECT submission_uid
        FROM iccm_work.iccm_observed_participation
        WHERE root_event_id IS NULL
        GROUP BY submission_uid
        HAVING count(*) > 1
    ) d
    UNION ALL
    SELECT 'rows_without_active_root_event', count(*)
    FROM iccm_work.iccm_observed_participation
    WHERE root_event_id IS NULL
    UNION ALL
    SELECT 'rows_without_active_tall_values', count(*)
    FROM iccm_work.iccm_observed_participation
    WHERE active_tall_row_count = 0
    UNION ALL
    SELECT 'rows_with_unexpected_actor_entity_type', count(*)
    FROM iccm_work.iccm_observed_participation
    WHERE observed_actor_entity_type NOT IN (
        'chv_team_position',
        'tfc_team_position'
    )
)
SELECT check_name, issue_count
FROM checks
ORDER BY check_name;

\echo '5) Warning and unresolved samples'
SELECT
    observed_lane,
    work_type,
    observed_status,
    observed_quality_status,
    submission_uid,
    root_event_id,
    actor_team_code,
    assignment_uid,
    submission_org_unit_code,
    active_event_count,
    active_root_event_count,
    active_tall_row_count,
    submission_created_date,
    submission_last_modified_date
FROM iccm_work.iccm_observed_participation
WHERE observed_status <> 'valid'
ORDER BY observed_status, observed_quality_status, observed_lane, work_type, submission_uid
LIMIT 120;
