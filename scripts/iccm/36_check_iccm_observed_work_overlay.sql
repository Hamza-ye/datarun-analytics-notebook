-- Check the generated ICCM observed-work overlay.

\pset null 'NULL'

\echo '1) Grain and row counts'
SELECT
    count(*) AS rows,
    count(DISTINCT observed_overlay_key) AS distinct_keys,
    count(DISTINCT root_event_id) AS root_events,
    count(DISTINCT submission_uid) AS submissions,
    count(DISTINCT observed_chv_team_uid) FILTER (
        WHERE observed_lane = 'chv_direct_work'
    ) AS observed_chv_actor_teams,
    count(DISTINCT target_chv_team_uid) FILTER (
        WHERE observed_lane = 'tfc_monthly_support'
          AND target_chv_team_uid IS NOT NULL
    ) AS bridged_tfc_target_chv_teams
FROM iccm_work.iccm_observed_work_overlay;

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
    count(DISTINCT root_event_id) AS root_events,
    sum(active_event_count) AS active_events,
    sum(active_tall_row_count) AS active_tall_rows,
    count(DISTINCT observed_chv_team_uid) FILTER (
        WHERE observed_chv_team_uid IS NOT NULL
    ) AS observed_chv_teams,
    count(DISTINCT target_chv_team_uid) FILTER (
        WHERE target_chv_team_uid IS NOT NULL
    ) AS target_chv_teams
FROM iccm_work.iccm_observed_work_overlay
GROUP BY
    observed_lane,
    work_type,
    activity_code,
    template_code,
    observed_status,
    observed_quality_status
ORDER BY observed_lane, work_type, observed_status, observed_quality_status;

\echo '3) Active submission to root-event projection coverage'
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
    SELECT DISTINCT
        e.submission_uid
    FROM public.events e
    JOIN active_submission s
        ON s.submission_uid = e.submission_uid
       AND s.activity_uid = e.activity_uid
       AND s.template_uid = e.template_uid
    WHERE e.deleted_at IS NULL
      AND e.parent_event_id IS NULL
),
overlay AS (
    SELECT DISTINCT submission_uid
    FROM iccm_work.iccm_observed_work_overlay
)
SELECT
    s.observed_lane,
    s.work_type,
    count(*) AS active_submissions,
    count(*) FILTER (WHERE re.submission_uid IS NOT NULL) AS active_submissions_with_root_event,
    count(*) FILTER (WHERE re.submission_uid IS NULL) AS active_submissions_without_root_event,
    count(*) FILTER (
        WHERE re.submission_uid IS NOT NULL
          AND o.submission_uid IS NULL
    ) AS active_root_events_missing_from_overlay
FROM active_submission s
LEFT JOIN active_root_event re
    ON re.submission_uid = s.submission_uid
LEFT JOIN overlay o
    ON o.submission_uid = s.submission_uid
GROUP BY s.observed_lane, s.work_type
ORDER BY s.observed_lane, s.work_type;

\echo '4) Direct CHV actor identity checks'
SELECT
    count(*) FILTER (WHERE observed_lane = 'chv_direct_work') AS direct_rows,
    count(*) FILTER (
        WHERE observed_lane = 'chv_direct_work'
          AND observed_chv_team_uid IS NULL
    ) AS direct_rows_without_current_chv_actor,
    count(*) FILTER (
        WHERE observed_lane = 'chv_direct_work'
          AND observed_chv_admin_district_code IS NULL
    ) AS direct_rows_without_chv_admin,
    count(*) FILTER (
        WHERE observed_lane = 'chv_direct_work'
          AND observed_chv_admin_identity_evidence_status LIKE '%target_only%'
    ) AS direct_rows_joined_to_target_only_identity,
    count(*) FILTER (
        WHERE observed_lane = 'chv_direct_work'
          AND target_chv_code_norm IS NOT NULL
    ) AS direct_rows_with_tfc_target_columns_populated
FROM iccm_work.iccm_observed_work_overlay;

\echo '5) TFC target context checks'
SELECT
    tfc_authority_status,
    tfc_bridge_quality_status,
    target_chv_admin_status,
    target_chv_admin_quality_status,
    count(*) AS rows,
    count(DISTINCT submission_uid) AS submissions,
    count(DISTINCT tfc_team_uid) AS tfc_teams,
    count(DISTINCT target_chv_code_norm) AS target_chv_codes,
    count(DISTINCT target_chv_team_uid) FILTER (WHERE target_chv_team_uid IS NOT NULL)
        AS bridged_target_chv_teams,
    count(*) FILTER (
        WHERE target_chv_admin_identity_evidence_status LIKE '%target_only%'
    ) AS target_only_context_rows
FROM iccm_work.iccm_observed_work_overlay
WHERE observed_lane = 'tfc_monthly_support'
GROUP BY
    tfc_authority_status,
    tfc_bridge_quality_status,
    target_chv_admin_status,
    target_chv_admin_quality_status
ORDER BY rows DESC;

\echo '6) Duplicate and invariant checks'
WITH checks AS (
    SELECT 'duplicate_observed_overlay_key' AS check_name, count(*) AS issue_count
    FROM (
        SELECT observed_overlay_key
        FROM iccm_work.iccm_observed_work_overlay
        GROUP BY observed_overlay_key
        HAVING count(*) > 1
    ) d
    UNION ALL
    SELECT 'duplicate_root_event_id', count(*)
    FROM (
        SELECT root_event_id
        FROM iccm_work.iccm_observed_work_overlay
        GROUP BY root_event_id
        HAVING count(*) > 1
    ) d
    UNION ALL
    SELECT 'rows_without_active_tall_values', count(*)
    FROM iccm_work.iccm_observed_work_overlay
    WHERE active_tall_row_count = 0
    UNION ALL
    SELECT 'direct_rows_without_current_chv_actor', count(*)
    FROM iccm_work.iccm_observed_work_overlay
    WHERE observed_lane = 'chv_direct_work'
      AND observed_chv_team_uid IS NULL
    UNION ALL
    SELECT 'direct_rows_joined_to_target_only_identity', count(*)
    FROM iccm_work.iccm_observed_work_overlay
    WHERE observed_lane = 'chv_direct_work'
      AND observed_chv_admin_identity_evidence_status LIKE '%target_only%'
    UNION ALL
    SELECT 'direct_rows_with_tfc_target_columns_populated', count(*)
    FROM iccm_work.iccm_observed_work_overlay
    WHERE observed_lane = 'chv_direct_work'
      AND target_chv_code_norm IS NOT NULL
    UNION ALL
    SELECT 'tfc_rows_with_observed_chv_actor_columns_populated', count(*)
    FROM iccm_work.iccm_observed_work_overlay
    WHERE observed_lane = 'tfc_monthly_support'
      AND observed_chv_code_norm IS NOT NULL
    UNION ALL
    SELECT 'tfc_rows_without_authority_input', count(*)
    FROM iccm_work.iccm_observed_work_overlay
    WHERE observed_lane = 'tfc_monthly_support'
      AND tfc_authority_input_key IS NULL
)
SELECT check_name, issue_count
FROM checks
ORDER BY check_name;

\echo '7) Warning and unresolved samples'
SELECT
    observed_lane,
    work_type,
    observed_status,
    observed_quality_status,
    submission_uid,
    root_event_id,
    actor_team_code,
    observed_chv_code_norm,
    observed_chv_admin_district_code,
    observed_assignment_district_code,
    target_chv_code_norm,
    target_chv_admin_district_code,
    target_parent_district_org_unit_code,
    tfc_team_code,
    assignment_uid
FROM iccm_work.iccm_observed_work_overlay
WHERE observed_status <> 'valid'
ORDER BY observed_status, observed_quality_status, observed_lane, work_type, submission_uid
LIMIT 120;
