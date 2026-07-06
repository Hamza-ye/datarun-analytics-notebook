-- Check the ICCM scope quality / reporting visibility surface.
--
-- Read-only. This verifies the generated CHV/month visibility surface against
-- the accepted current-path inputs:
-- - iccm_chv_scope_input
-- - iccm_tfc_chv_authority_input
-- - iccm_chv_tfc_monthly_service_comparison
--
-- It does not query archived or removal-bound ICCM chv_* objects.

\set ON_ERROR_STOP on

\pset null 'NULL'

\echo '1) Grain and row counts'
SELECT
    count(*) AS rows,
    count(DISTINCT scope_quality_summary_key) AS distinct_keys,
    count(DISTINCT visibility_chv_join_key) AS chv_join_keys,
    count(DISTINCT visibility_chv_team_uid) FILTER (
        WHERE visibility_chv_team_uid IS NOT NULL
    ) AS chv_teams,
    count(DISTINCT visibility_tfc_team_uid) FILTER (
        WHERE visibility_tfc_team_uid IS NOT NULL
    ) AS tfc_teams,
    count(DISTINCT visibility_district_code) FILTER (
        WHERE visibility_district_code IS NOT NULL
    ) AS districts,
    count(DISTINCT period_start_date) AS months,
    min(period_start_date) AS min_period_start_date,
    max(period_start_date) AS max_period_start_date
FROM iccm_work.iccm_scope_quality_summary;

\echo '2) Scope and reporting visibility status'
SELECT
    scope_visibility_status,
    reporting_visibility_status,
    management_attention_status,
    count(*) AS rows,
    count(DISTINCT visibility_chv_join_key) AS chv_join_keys
FROM iccm_work.iccm_scope_quality_summary
GROUP BY
    scope_visibility_status,
    reporting_visibility_status,
    management_attention_status
ORDER BY rows DESC, scope_visibility_status, reporting_visibility_status;

\echo '3) Universe seed composition'
SELECT
    seeded_by_current_chv_scope,
    seeded_by_tfc_target_responsibility,
    seeded_by_observed_source,
    count(DISTINCT visibility_chv_join_key) AS chv_join_keys,
    count(*) AS month_rows
FROM iccm_work.iccm_scope_quality_summary
GROUP BY
    seeded_by_current_chv_scope,
    seeded_by_tfc_target_responsibility,
    seeded_by_observed_source
ORDER BY chv_join_keys DESC;

\echo '4) Latest month management visibility by district/TFC'
WITH latest_month AS (
    SELECT max(period_start_date) AS period_start_date
    FROM iccm_work.iccm_scope_quality_summary
)
SELECT
    s.period_start_date,
    s.visibility_district_code,
    s.visibility_district_name,
    s.visibility_tfc_team_code,
    s.visibility_tfc_team_name,
    count(*) AS chv_rows,
    count(*) FILTER (WHERE s.no_source_observed_for_month)
        AS no_source_rows,
    count(*) FILTER (WHERE s.missing_tfc_responsibility)
        AS missing_tfc_responsibility_rows,
    count(*) FILTER (WHERE s.direct_source_present)
        AS direct_source_rows,
    count(*) FILTER (WHERE s.tfc_source_present)
        AS tfc_source_rows
FROM iccm_work.iccm_scope_quality_summary s
JOIN latest_month lm
    ON lm.period_start_date = s.period_start_date
GROUP BY
    s.period_start_date,
    s.visibility_district_code,
    s.visibility_district_name,
    s.visibility_tfc_team_code,
    s.visibility_tfc_team_name
ORDER BY no_source_rows DESC, missing_tfc_responsibility_rows DESC
LIMIT 40;

\echo '5) Current CHV app activity visibility'
SELECT
    app_activity_visibility_status,
    count(*) AS month_rows,
    count(DISTINCT visibility_chv_join_key) AS chv_join_keys,
    count(DISTINCT visibility_chv_join_key) FILTER (
        WHERE in_current_chv_scope
    ) AS current_scope_chvs,
    count(DISTINCT visibility_chv_join_key) FILTER (
        WHERE app_activity_attention_needed
    ) AS current_scope_attention_chvs,
    min(latest_user_seen_at) AS oldest_latest_user_seen_at,
    max(latest_user_seen_at) AS newest_latest_user_seen_at
FROM iccm_work.iccm_scope_quality_summary
GROUP BY app_activity_visibility_status
ORDER BY current_scope_attention_chvs DESC, current_scope_chvs DESC;

\echo '6) Latest month app activity attention by district/TFC'
WITH latest_month AS (
    SELECT max(period_start_date) AS period_start_date
    FROM iccm_work.iccm_scope_quality_summary
)
SELECT
    s.period_start_date,
    s.visibility_district_code,
    s.visibility_district_name,
    s.visibility_tfc_team_code,
    s.visibility_tfc_team_name,
    count(DISTINCT s.visibility_chv_join_key) FILTER (
        WHERE s.app_activity_attention_needed
    ) AS app_activity_attention_chvs,
    count(DISTINCT s.visibility_chv_join_key) FILTER (
        WHERE s.app_user_never_seen
    ) AS app_user_never_seen_chvs,
    count(DISTINCT s.visibility_chv_join_key) FILTER (
        WHERE s.app_user_inactive_30d
    ) AS app_user_inactive_30d_chvs,
    count(DISTINCT s.visibility_chv_join_key) FILTER (
        WHERE s.no_app_user_assigned
    ) AS no_app_user_assigned_chvs
FROM iccm_work.iccm_scope_quality_summary s
JOIN latest_month lm
    ON lm.period_start_date = s.period_start_date
WHERE s.in_current_chv_scope
GROUP BY
    s.period_start_date,
    s.visibility_district_code,
    s.visibility_district_name,
    s.visibility_tfc_team_code,
    s.visibility_tfc_team_name
ORDER BY
    app_user_never_seen_chvs DESC,
    app_user_inactive_30d_chvs DESC,
    no_app_user_assigned_chvs DESC
LIMIT 40;

\echo '7) Source totals preserved from comparison rows'
WITH expected AS (
    SELECT
        count(*)::numeric AS comparison_rows,
        sum(COALESCE(direct_source_work_item_count, 0))::numeric
            AS direct_source_work_item_count,
        sum(COALESCE(tfc_source_work_item_count, 0))::numeric
            AS tfc_source_work_item_count,
        sum(COALESCE(direct_case_row_count, 0))::numeric
            AS direct_case_row_count,
        sum(COALESCE(tfc_reported_probable_cases, 0))::numeric
            AS tfc_reported_probable_cases,
        sum(COALESCE(direct_awareness_session_count, 0))::numeric
            AS direct_awareness_session_count,
        sum(COALESCE(tfc_reported_education_sessions_total, 0))::numeric
            AS tfc_reported_education_sessions_total
    FROM iccm_work.iccm_chv_tfc_monthly_service_comparison
),
actual AS (
    SELECT
        count(*) FILTER (WHERE comparison_key IS NOT NULL)::numeric
            AS comparison_rows,
        sum(COALESCE(direct_source_work_item_count, 0))::numeric
            AS direct_source_work_item_count,
        sum(COALESCE(tfc_source_work_item_count, 0))::numeric
            AS tfc_source_work_item_count,
        sum(COALESCE(direct_case_row_count, 0))::numeric
            AS direct_case_row_count,
        sum(COALESCE(tfc_reported_probable_cases, 0))::numeric
            AS tfc_reported_probable_cases,
        sum(COALESCE(direct_awareness_session_count, 0))::numeric
            AS direct_awareness_session_count,
        sum(COALESCE(tfc_reported_education_sessions_total, 0))::numeric
            AS tfc_reported_education_sessions_total
    FROM iccm_work.iccm_scope_quality_summary
)
SELECT *
FROM (
    SELECT 'comparison_rows' AS metric,
           e.comparison_rows AS expected_value,
           a.comparison_rows AS actual_value
    FROM expected e CROSS JOIN actual a
    UNION ALL
    SELECT 'direct_source_work_item_count',
           e.direct_source_work_item_count,
           a.direct_source_work_item_count
    FROM expected e CROSS JOIN actual a
    UNION ALL
    SELECT 'tfc_source_work_item_count',
           e.tfc_source_work_item_count,
           a.tfc_source_work_item_count
    FROM expected e CROSS JOIN actual a
    UNION ALL
    SELECT 'direct_case_row_count',
           e.direct_case_row_count,
           a.direct_case_row_count
    FROM expected e CROSS JOIN actual a
    UNION ALL
    SELECT 'tfc_reported_probable_cases',
           e.tfc_reported_probable_cases,
           a.tfc_reported_probable_cases
    FROM expected e CROSS JOIN actual a
    UNION ALL
    SELECT 'direct_awareness_session_count',
           e.direct_awareness_session_count,
           a.direct_awareness_session_count
    FROM expected e CROSS JOIN actual a
    UNION ALL
    SELECT 'tfc_reported_education_sessions_total',
           e.tfc_reported_education_sessions_total,
           a.tfc_reported_education_sessions_total
    FROM expected e CROSS JOIN actual a
) q
ORDER BY metric;

\echo '8) Invariants that should return zero rows'
WITH expected_shape AS (
    WITH month_universe AS (
        SELECT count(DISTINCT period_start_date) AS month_count
        FROM iccm_work.iccm_chv_tfc_monthly_service_comparison
    ),
    scope_keys AS (
        SELECT
            CASE
                WHEN chv_team_uid IS NOT NULL THEN 'team:' || chv_team_uid
                WHEN chv_code_norm IS NOT NULL THEN 'code:' || chv_code_norm
            END AS chv_join_key
        FROM iccm_work.iccm_chv_scope_input
        WHERE chv_team_uid IS NOT NULL
           OR chv_code_norm IS NOT NULL
    ),
    tfc_keys AS (
        SELECT
            CASE
                WHEN chv_team_uid IS NOT NULL THEN 'team:' || chv_team_uid
                WHEN target_chv_code_norm IS NOT NULL
                    THEN 'code:' || target_chv_code_norm
                WHEN target_chv_org_unit_uid IS NOT NULL
                    THEN 'target_org:' || target_chv_org_unit_uid
            END AS chv_join_key
        FROM iccm_work.iccm_tfc_chv_authority_input
        WHERE chv_team_uid IS NOT NULL
           OR target_chv_code_norm IS NOT NULL
           OR target_chv_org_unit_uid IS NOT NULL
    ),
    observed_keys AS (
        SELECT comparison_chv_join_key AS chv_join_key
        FROM iccm_work.iccm_chv_tfc_monthly_service_comparison
    ),
    union_keys AS (
        SELECT chv_join_key FROM scope_keys WHERE chv_join_key IS NOT NULL
        UNION
        SELECT chv_join_key FROM tfc_keys WHERE chv_join_key IS NOT NULL
        UNION
        SELECT chv_join_key FROM observed_keys WHERE chv_join_key IS NOT NULL
    )
    SELECT
        (SELECT count(*) FROM union_keys) AS key_count,
        (SELECT month_count FROM month_universe) AS month_count
),
actual_shape AS (
    SELECT
        count(DISTINCT visibility_chv_join_key) AS key_count,
        count(DISTINCT period_start_date) AS month_count,
        count(*) AS row_count
    FROM iccm_work.iccm_scope_quality_summary
),
shape_mismatch AS (
    SELECT count(*) AS issue_count
    FROM expected_shape e CROSS JOIN actual_shape a
    WHERE e.key_count <> a.key_count
       OR e.month_count <> a.month_count
       OR e.key_count * e.month_count <> a.row_count
),
duplicate_key AS (
    SELECT count(*) AS issue_count
    FROM (
        SELECT scope_quality_summary_key
        FROM iccm_work.iccm_scope_quality_summary
        GROUP BY scope_quality_summary_key
        HAVING count(*) > 1
    ) d
),
duplicate_grain AS (
    SELECT count(*) AS issue_count
    FROM (
        SELECT period_start_date, visibility_chv_join_key
        FROM iccm_work.iccm_scope_quality_summary
        GROUP BY period_start_date, visibility_chv_join_key
        HAVING count(*) > 1
    ) d
),
comparison_rows_missing AS (
    SELECT count(*) AS issue_count
    FROM iccm_work.iccm_chv_tfc_monthly_service_comparison c
    LEFT JOIN iccm_work.iccm_scope_quality_summary s
        ON s.comparison_key = c.comparison_key
    WHERE s.scope_quality_summary_key IS NULL
),
no_source_with_counts AS (
    SELECT count(*) AS issue_count
    FROM iccm_work.iccm_scope_quality_summary
    WHERE no_source_observed_for_month
      AND (
          direct_source_present
          OR tfc_source_present
          OR COALESCE(direct_source_work_item_count, 0) <> 0
          OR COALESCE(tfc_source_work_item_count, 0) <> 0
      )
),
missing_tfc_flag_mismatch AS (
    SELECT count(*) AS issue_count
    FROM iccm_work.iccm_scope_quality_summary
    WHERE missing_tfc_responsibility
      IS DISTINCT FROM (
          in_current_chv_scope AND NOT in_tfc_target_responsibility
      )
),
invalid_reporting_status AS (
    SELECT count(*) AS issue_count
    FROM iccm_work.iccm_scope_quality_summary
    WHERE reporting_visibility_status NOT IN (
        'both_sources',
        'direct_chv_only',
        'tfc_monthly_only',
        'no_source_observed_for_month'
    )
),
invalid_app_activity_status AS (
    SELECT count(*) AS issue_count
    FROM iccm_work.iccm_scope_quality_summary
    WHERE app_activity_visibility_status NOT IN (
        'no_app_user_assigned',
        'assigned_app_user_never_seen',
        'app_user_seen_but_inactive_30d',
        'app_user_seen_recently_30d',
        'no_chv_team_uid_for_app_activity',
        'no_app_activity_context'
    )
),
current_scope_missing_app_activity_context AS (
    SELECT count(*) AS issue_count
    FROM iccm_work.iccm_scope_quality_summary
    WHERE in_current_chv_scope
      AND app_activity_visibility_status IN (
          'no_chv_team_uid_for_app_activity',
          'no_app_activity_context'
      )
),
app_activity_flag_mismatch AS (
    SELECT count(*) AS issue_count
    FROM iccm_work.iccm_scope_quality_summary
    WHERE app_activity_attention_needed IS DISTINCT FROM (
        in_current_chv_scope
        AND app_activity_visibility_status IN (
            'no_app_user_assigned',
            'assigned_app_user_never_seen',
            'app_user_seen_but_inactive_30d',
            'no_app_activity_context',
            'no_chv_team_uid_for_app_activity'
        )
    )
),
source_total_delta AS (
    WITH expected AS (
        SELECT
            COALESCE(sum(direct_source_work_item_count), 0)::numeric
                AS direct_source_work_item_count,
            COALESCE(sum(tfc_source_work_item_count), 0)::numeric
                AS tfc_source_work_item_count
        FROM iccm_work.iccm_chv_tfc_monthly_service_comparison
    ),
    actual AS (
        SELECT
            COALESCE(sum(direct_source_work_item_count), 0)::numeric
                AS direct_source_work_item_count,
            COALESCE(sum(tfc_source_work_item_count), 0)::numeric
                AS tfc_source_work_item_count
        FROM iccm_work.iccm_scope_quality_summary
    )
    SELECT count(*) FILTER (
        WHERE e.direct_source_work_item_count <> a.direct_source_work_item_count
           OR e.tfc_source_work_item_count <> a.tfc_source_work_item_count
    ) AS issue_count
    FROM expected e CROSS JOIN actual a
)
SELECT 'shape_mismatch' AS invariant, issue_count FROM shape_mismatch
UNION ALL
SELECT 'duplicate_key', issue_count FROM duplicate_key
UNION ALL
SELECT 'duplicate_grain', issue_count FROM duplicate_grain
UNION ALL
SELECT 'comparison_rows_missing', issue_count FROM comparison_rows_missing
UNION ALL
SELECT 'no_source_with_counts', issue_count FROM no_source_with_counts
UNION ALL
SELECT 'missing_tfc_flag_mismatch', issue_count
FROM missing_tfc_flag_mismatch
UNION ALL
SELECT 'invalid_reporting_status', issue_count FROM invalid_reporting_status
UNION ALL
SELECT 'invalid_app_activity_status', issue_count
FROM invalid_app_activity_status
UNION ALL
SELECT 'current_scope_missing_app_activity_context', issue_count
FROM current_scope_missing_app_activity_context
UNION ALL
SELECT 'app_activity_flag_mismatch', issue_count
FROM app_activity_flag_mismatch
UNION ALL
SELECT 'source_total_delta', issue_count FROM source_total_delta
ORDER BY invariant;

\echo '7) CHVs with missing TFC responsibility and no source in latest month'
WITH latest_month AS (
    SELECT max(period_start_date) AS period_start_date
    FROM iccm_work.iccm_scope_quality_summary
)
SELECT
    s.visibility_chv_code_norm,
    s.visibility_chv_name,
    s.visibility_district_name,
    s.scope_status,
    s.scope_quality_status,
    s.admin_status,
    s.admin_quality_status,
    s.latest_any_source_month,
    s.observed_month_row_count
FROM iccm_work.iccm_scope_quality_summary s
JOIN latest_month lm
    ON lm.period_start_date = s.period_start_date
WHERE s.missing_tfc_responsibility
  AND s.no_source_observed_for_month
ORDER BY
    s.visibility_district_name,
    s.visibility_chv_code_norm
LIMIT 80;
