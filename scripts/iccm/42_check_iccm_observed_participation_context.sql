-- Check the generated ICCM observed participation context projection.

\pset null 'NULL'

\echo '1) Grain and row counts'
SELECT
    count(*) AS rows,
    count(DISTINCT observed_participation_context_key) AS distinct_context_keys,
    count(DISTINCT observed_participation_key) AS observed_participation_rows,
    count(DISTINCT root_event_id) FILTER (WHERE root_event_id IS NOT NULL)
        AS root_events,
    count(*) FILTER (WHERE root_event_id IS NULL) AS submission_only_gap_rows,
    count(DISTINCT submission_uid) AS submissions,
    count(DISTINCT actor_team_uid) AS actor_teams
FROM iccm_work.iccm_observed_participation_context;

\echo '2) Source participation preservation'
WITH source_rows AS (
    SELECT observed_participation_key
    FROM iccm_work.iccm_observed_participation
),
context_rows AS (
    SELECT observed_participation_key
    FROM iccm_work.iccm_observed_participation_context
)
SELECT
    (SELECT count(*) FROM source_rows) AS source_participation_rows,
    (SELECT count(*) FROM context_rows) AS context_rows,
    count(*) FILTER (WHERE c.observed_participation_key IS NULL)
        AS source_rows_missing_from_context
FROM source_rows s
LEFT JOIN context_rows c
    ON c.observed_participation_key = s.observed_participation_key;

\echo '3) Counts by observed lane and context status'
SELECT
    observed_lane,
    work_type,
    observed_status,
    context_status,
    context_quality_status,
    count(*) AS rows,
    count(DISTINCT submission_uid) AS submissions,
    count(DISTINCT root_event_id) FILTER (WHERE root_event_id IS NOT NULL)
        AS root_events,
    count(*) FILTER (WHERE root_event_id IS NULL) AS submission_only_gap_rows,
    count(DISTINCT observed_chv_team_uid) FILTER (
        WHERE observed_chv_team_uid IS NOT NULL
    ) AS observed_chv_teams,
    count(DISTINCT target_chv_team_uid) FILTER (
        WHERE target_chv_team_uid IS NOT NULL
    ) AS target_chv_teams
FROM iccm_work.iccm_observed_participation_context
GROUP BY
    observed_lane,
    work_type,
    observed_status,
    context_status,
    context_quality_status
ORDER BY observed_lane, work_type, context_status, context_quality_status;

\echo '4) Direct CHV context checks'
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
          AND assignment_uid IS NOT NULL
          AND observed_chv_catchment_org_unit_uid IS NULL
    ) AS direct_rows_without_exact_assignment_scope,
    count(*) FILTER (
        WHERE observed_lane = 'chv_direct_work'
          AND observed_chv_admin_identity_evidence_status LIKE '%target_only%'
    ) AS direct_rows_joined_to_target_only_identity,
    count(*) FILTER (
        WHERE observed_lane = 'chv_direct_work'
          AND target_chv_code_norm IS NOT NULL
    ) AS direct_rows_with_tfc_target_columns_populated
FROM iccm_work.iccm_observed_participation_context;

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
    count(DISTINCT target_chv_team_uid) FILTER (
        WHERE target_chv_team_uid IS NOT NULL
    ) AS bridged_target_chv_teams,
    count(*) FILTER (
        WHERE target_chv_admin_identity_evidence_status LIKE '%target_only%'
    ) AS target_only_context_rows
FROM iccm_work.iccm_observed_participation_context
WHERE observed_lane = 'tfc_monthly_support'
GROUP BY
    tfc_authority_status,
    tfc_bridge_quality_status,
    target_chv_admin_status,
    target_chv_admin_quality_status
ORDER BY rows DESC;

\echo '6) Duplicate and invariant checks'
WITH checks AS (
    SELECT 'duplicate_observed_participation_context_key' AS check_name, count(*) AS issue_count
    FROM (
        SELECT observed_participation_context_key
        FROM iccm_work.iccm_observed_participation_context
        GROUP BY observed_participation_context_key
        HAVING count(*) > 1
    ) d
    UNION ALL
    SELECT 'duplicate_observed_participation_key', count(*)
    FROM (
        SELECT observed_participation_key
        FROM iccm_work.iccm_observed_participation_context
        GROUP BY observed_participation_key
        HAVING count(*) > 1
    ) d
    UNION ALL
    SELECT 'source_rows_missing_from_context', count(*)
    FROM iccm_work.iccm_observed_participation p
    LEFT JOIN iccm_work.iccm_observed_participation_context c
        ON c.observed_participation_key = p.observed_participation_key
    WHERE c.observed_participation_key IS NULL
    UNION ALL
    SELECT 'source_unresolved_rows_not_preserved_as_unresolved', count(*)
    FROM iccm_work.iccm_observed_participation_context
    WHERE observed_status = 'unresolved'
      AND context_status <> 'unresolved'
    UNION ALL
    SELECT 'direct_rows_without_current_chv_actor', count(*)
    FROM iccm_work.iccm_observed_participation_context
    WHERE observed_lane = 'chv_direct_work'
      AND observed_chv_team_uid IS NULL
    UNION ALL
    SELECT 'direct_rows_without_chv_admin', count(*)
    FROM iccm_work.iccm_observed_participation_context
    WHERE observed_lane = 'chv_direct_work'
      AND observed_chv_admin_district_code IS NULL
    UNION ALL
    SELECT 'direct_rows_joined_to_target_only_identity', count(*)
    FROM iccm_work.iccm_observed_participation_context
    WHERE observed_lane = 'chv_direct_work'
      AND observed_chv_admin_identity_evidence_status LIKE '%target_only%'
    UNION ALL
    SELECT 'direct_rows_with_tfc_target_columns_populated', count(*)
    FROM iccm_work.iccm_observed_participation_context
    WHERE observed_lane = 'chv_direct_work'
      AND target_chv_code_norm IS NOT NULL
    UNION ALL
    SELECT 'tfc_rows_with_observed_chv_actor_columns_populated', count(*)
    FROM iccm_work.iccm_observed_participation_context
    WHERE observed_lane = 'tfc_monthly_support'
      AND observed_chv_code_norm IS NOT NULL
    UNION ALL
    SELECT 'tfc_rows_without_authority_input', count(*)
    FROM iccm_work.iccm_observed_participation_context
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
    context_status,
    context_quality_status,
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
FROM iccm_work.iccm_observed_participation_context
WHERE context_status <> 'valid'
ORDER BY
    context_status,
    context_quality_status,
    observed_lane,
    work_type,
    submission_uid
LIMIT 120;
