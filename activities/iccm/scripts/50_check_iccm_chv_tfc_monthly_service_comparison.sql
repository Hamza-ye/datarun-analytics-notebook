-- Check the ICCM direct CHV vs TFC monthly service comparison candidate.
--
-- Read-only. This verifies that the comparison surface preserves monthly
-- totals from the two accepted current-path candidate inputs:
-- - iccm_service_metric_period
-- - iccm_tfc_monthly_support_metric_period
--
-- It does not query archived or removal-bound ICCM chv_* objects.

\set ON_ERROR_STOP on

\pset null 'NULL'

\echo '1) Grain and row counts'
SELECT
    count(*) AS rows,
    count(DISTINCT comparison_key) AS distinct_keys,
    count(DISTINCT comparison_chv_join_key) AS chv_join_keys,
    count(DISTINCT comparison_chv_team_uid) FILTER (
        WHERE comparison_chv_team_uid IS NOT NULL
    ) AS chv_teams,
    count(DISTINCT comparison_tfc_team_uid) FILTER (
        WHERE comparison_tfc_team_uid IS NOT NULL
    ) AS tfc_teams,
    count(DISTINCT comparison_district_code) FILTER (
        WHERE comparison_district_code IS NOT NULL
    ) AS districts,
    min(period_start_date) AS min_period_start_date,
    max(period_start_date) AS max_period_start_date
FROM iccm_work.iccm_chv_tfc_monthly_service_comparison;

\echo '2) Source presence and comparison status'
SELECT
    source_presence_status,
    comparison_status,
    count(*) AS rows,
    sum(COALESCE(direct_source_work_item_count, 0))
        AS direct_source_work_items,
    sum(COALESCE(tfc_source_work_item_count, 0))
        AS tfc_source_work_items,
    sum(comparable_metric_difference_count)
        AS comparable_metric_difference_count
FROM iccm_work.iccm_chv_tfc_monthly_service_comparison
GROUP BY source_presence_status, comparison_status
ORDER BY source_presence_status, comparison_status;

\echo '3) Period/key rows excluded from the monthly comparison'
SELECT
    'direct_service_metric_period' AS source_table,
    count(*) FILTER (WHERE period_start_date IS NULL) AS null_period_rows,
    count(*) FILTER (
        WHERE period_start_date IS NOT NULL
          AND observed_chv_team_uid IS NULL
          AND observed_chv_code_norm IS NULL
    ) AS null_join_key_rows
FROM iccm_work.iccm_service_metric_period
UNION ALL
SELECT
    'tfc_monthly_support_metric_period' AS source_table,
    count(*) FILTER (WHERE period_start_date IS NULL) AS null_period_rows,
    count(*) FILTER (
        WHERE period_start_date IS NOT NULL
          AND target_chv_team_uid IS NULL
          AND target_chv_code_norm IS NULL
          AND target_chv_org_unit_uid IS NULL
    ) AS null_join_key_rows
FROM iccm_work.iccm_tfc_monthly_support_metric_period;

\echo '4) Direct CHV monthly totals preserved'
WITH expected AS (
    SELECT
        sum(source_work_item_count)::numeric AS source_work_item_count,
        sum(metric_value_work_item_count)::numeric
            AS metric_value_work_item_count,
        sum(unresolved_work_item_count)::numeric AS unresolved_work_item_count,
        sum(warning_work_item_count)::numeric AS warning_work_item_count,
        sum(awareness_session_count)::numeric AS awareness_session_count,
        sum(awareness_beneficiaries_total)::numeric
            AS awareness_beneficiaries_total,
        sum(case_row_count)::numeric AS case_row_count,
        sum(case_tested_count)::numeric AS case_tested_count,
        sum(case_positive_count)::numeric AS case_positive_count,
        sum(case_positive_pf_count)::numeric AS case_positive_pf_count,
        sum(case_positive_pv_count)::numeric AS case_positive_pv_count,
        sum(case_positive_mixed_count)::numeric AS case_positive_mixed_count,
        sum(case_managed_treatment_count)::numeric
            AS case_managed_treatment_count,
        sum(case_referral_count)::numeric AS case_referral_count
    FROM iccm_work.iccm_service_metric_period
    WHERE period_start_date IS NOT NULL
      AND (
          observed_chv_team_uid IS NOT NULL
          OR observed_chv_code_norm IS NOT NULL
      )
),
actual AS (
    SELECT
        sum(direct_source_work_item_count)::numeric AS source_work_item_count,
        sum(direct_metric_value_work_item_count)::numeric
            AS metric_value_work_item_count,
        sum(direct_unresolved_work_item_count)::numeric
            AS unresolved_work_item_count,
        sum(direct_warning_work_item_count)::numeric AS warning_work_item_count,
        sum(direct_awareness_session_count)::numeric
            AS awareness_session_count,
        sum(direct_awareness_beneficiaries_total)::numeric
            AS awareness_beneficiaries_total,
        sum(direct_case_row_count)::numeric AS case_row_count,
        sum(direct_case_tested_count)::numeric AS case_tested_count,
        sum(direct_case_positive_count)::numeric AS case_positive_count,
        sum(direct_case_positive_pf_count)::numeric AS case_positive_pf_count,
        sum(direct_case_positive_pv_count)::numeric AS case_positive_pv_count,
        sum(direct_case_positive_mixed_count)::numeric
            AS case_positive_mixed_count,
        sum(direct_case_managed_treatment_count)::numeric
            AS case_managed_treatment_count,
        sum(direct_case_referral_count)::numeric AS case_referral_count
    FROM iccm_work.iccm_chv_tfc_monthly_service_comparison
    WHERE direct_source_present
)
SELECT *
FROM (
    SELECT 'source_work_item_count' AS metric,
           e.source_work_item_count AS expected_value,
           a.source_work_item_count AS actual_value
    FROM expected e CROSS JOIN actual a
    UNION ALL
    SELECT 'metric_value_work_item_count',
           e.metric_value_work_item_count,
           a.metric_value_work_item_count
    FROM expected e CROSS JOIN actual a
    UNION ALL
    SELECT 'unresolved_work_item_count',
           e.unresolved_work_item_count,
           a.unresolved_work_item_count
    FROM expected e CROSS JOIN actual a
    UNION ALL
    SELECT 'warning_work_item_count',
           e.warning_work_item_count,
           a.warning_work_item_count
    FROM expected e CROSS JOIN actual a
    UNION ALL
    SELECT 'awareness_session_count',
           e.awareness_session_count,
           a.awareness_session_count
    FROM expected e CROSS JOIN actual a
    UNION ALL
    SELECT 'awareness_beneficiaries_total',
           e.awareness_beneficiaries_total,
           a.awareness_beneficiaries_total
    FROM expected e CROSS JOIN actual a
    UNION ALL
    SELECT 'case_row_count', e.case_row_count, a.case_row_count
    FROM expected e CROSS JOIN actual a
    UNION ALL
    SELECT 'case_tested_count', e.case_tested_count, a.case_tested_count
    FROM expected e CROSS JOIN actual a
    UNION ALL
    SELECT 'case_positive_count', e.case_positive_count, a.case_positive_count
    FROM expected e CROSS JOIN actual a
    UNION ALL
    SELECT 'case_positive_pf_count',
           e.case_positive_pf_count,
           a.case_positive_pf_count
    FROM expected e CROSS JOIN actual a
    UNION ALL
    SELECT 'case_positive_pv_count',
           e.case_positive_pv_count,
           a.case_positive_pv_count
    FROM expected e CROSS JOIN actual a
    UNION ALL
    SELECT 'case_positive_mixed_count',
           e.case_positive_mixed_count,
           a.case_positive_mixed_count
    FROM expected e CROSS JOIN actual a
    UNION ALL
    SELECT 'case_managed_treatment_count',
           e.case_managed_treatment_count,
           a.case_managed_treatment_count
    FROM expected e CROSS JOIN actual a
    UNION ALL
    SELECT 'case_referral_count',
           e.case_referral_count,
           a.case_referral_count
    FROM expected e CROSS JOIN actual a
) q
ORDER BY metric;

\echo '5) TFC monthly support totals preserved'
WITH expected AS (
    SELECT
        sum(source_work_item_count)::numeric AS source_work_item_count,
        sum(metric_value_work_item_count)::numeric
            AS metric_value_work_item_count,
        sum(unresolved_work_item_count)::numeric AS unresolved_work_item_count,
        sum(warning_work_item_count)::numeric AS warning_work_item_count,
        sum(tfc_reported_probable_cases)::numeric AS probable_cases,
        sum(tfc_reported_mrdt_tested_cases)::numeric AS mrdt_tested_cases,
        sum(tfc_reported_confirmed_positive_cases)::numeric
            AS confirmed_positive_cases,
        sum(tfc_reported_pf_cases)::numeric AS pf_cases,
        sum(tfc_reported_pv_cases)::numeric AS pv_cases,
        sum(tfc_reported_mixed_cases)::numeric AS mixed_cases,
        sum(tfc_reported_simple_malaria_cases)::numeric
            AS simple_malaria_cases,
        sum(tfc_reported_severe_malaria_cases)::numeric
            AS severe_malaria_cases,
        sum(tfc_reported_treated_cases)::numeric AS treated_cases,
        sum(tfc_reported_referred_cases)::numeric AS referred_cases,
        sum(tfc_reported_lsm_education_sessions)::numeric
            AS lsm_education_sessions,
        sum(tfc_reported_itns_usage_education_sessions)::numeric
            AS itns_usage_education_sessions,
        sum(tfc_reported_malaria_transmission_education_sessions)::numeric
            AS malaria_transmission_education_sessions,
        sum(tfc_reported_mrdt_received)::numeric AS mrdt_received,
        sum(tfc_reported_act_received)::numeric AS act_received
    FROM iccm_work.iccm_tfc_monthly_support_metric_period
    WHERE period_start_date IS NOT NULL
      AND (
          target_chv_team_uid IS NOT NULL
          OR target_chv_code_norm IS NOT NULL
          OR target_chv_org_unit_uid IS NOT NULL
      )
),
actual AS (
    SELECT
        sum(tfc_source_work_item_count)::numeric AS source_work_item_count,
        sum(tfc_metric_value_work_item_count)::numeric
            AS metric_value_work_item_count,
        sum(tfc_unresolved_work_item_count)::numeric
            AS unresolved_work_item_count,
        sum(tfc_warning_work_item_count)::numeric AS warning_work_item_count,
        sum(tfc_reported_probable_cases)::numeric AS probable_cases,
        sum(tfc_reported_mrdt_tested_cases)::numeric AS mrdt_tested_cases,
        sum(tfc_reported_confirmed_positive_cases)::numeric
            AS confirmed_positive_cases,
        sum(tfc_reported_pf_cases)::numeric AS pf_cases,
        sum(tfc_reported_pv_cases)::numeric AS pv_cases,
        sum(tfc_reported_mixed_cases)::numeric AS mixed_cases,
        sum(tfc_reported_simple_malaria_cases)::numeric
            AS simple_malaria_cases,
        sum(tfc_reported_severe_malaria_cases)::numeric
            AS severe_malaria_cases,
        sum(tfc_reported_treated_cases)::numeric AS treated_cases,
        sum(tfc_reported_referred_cases)::numeric AS referred_cases,
        sum(tfc_reported_lsm_education_sessions)::numeric
            AS lsm_education_sessions,
        sum(tfc_reported_itns_usage_education_sessions)::numeric
            AS itns_usage_education_sessions,
        sum(tfc_reported_malaria_transmission_education_sessions)::numeric
            AS malaria_transmission_education_sessions,
        sum(tfc_reported_mrdt_received)::numeric AS mrdt_received,
        sum(tfc_reported_act_received)::numeric AS act_received
    FROM iccm_work.iccm_chv_tfc_monthly_service_comparison
    WHERE tfc_source_present
)
SELECT *
FROM (
    SELECT 'source_work_item_count' AS metric,
           e.source_work_item_count AS expected_value,
           a.source_work_item_count AS actual_value
    FROM expected e CROSS JOIN actual a
    UNION ALL
    SELECT 'metric_value_work_item_count',
           e.metric_value_work_item_count,
           a.metric_value_work_item_count
    FROM expected e CROSS JOIN actual a
    UNION ALL
    SELECT 'unresolved_work_item_count',
           e.unresolved_work_item_count,
           a.unresolved_work_item_count
    FROM expected e CROSS JOIN actual a
    UNION ALL
    SELECT 'warning_work_item_count',
           e.warning_work_item_count,
           a.warning_work_item_count
    FROM expected e CROSS JOIN actual a
    UNION ALL
    SELECT 'probable_cases', e.probable_cases, a.probable_cases
    FROM expected e CROSS JOIN actual a
    UNION ALL
    SELECT 'mrdt_tested_cases', e.mrdt_tested_cases, a.mrdt_tested_cases
    FROM expected e CROSS JOIN actual a
    UNION ALL
    SELECT 'confirmed_positive_cases',
           e.confirmed_positive_cases,
           a.confirmed_positive_cases
    FROM expected e CROSS JOIN actual a
    UNION ALL
    SELECT 'pf_cases', e.pf_cases, a.pf_cases
    FROM expected e CROSS JOIN actual a
    UNION ALL
    SELECT 'pv_cases', e.pv_cases, a.pv_cases
    FROM expected e CROSS JOIN actual a
    UNION ALL
    SELECT 'mixed_cases', e.mixed_cases, a.mixed_cases
    FROM expected e CROSS JOIN actual a
    UNION ALL
    SELECT 'simple_malaria_cases',
           e.simple_malaria_cases,
           a.simple_malaria_cases
    FROM expected e CROSS JOIN actual a
    UNION ALL
    SELECT 'severe_malaria_cases',
           e.severe_malaria_cases,
           a.severe_malaria_cases
    FROM expected e CROSS JOIN actual a
    UNION ALL
    SELECT 'treated_cases', e.treated_cases, a.treated_cases
    FROM expected e CROSS JOIN actual a
    UNION ALL
    SELECT 'referred_cases', e.referred_cases, a.referred_cases
    FROM expected e CROSS JOIN actual a
    UNION ALL
    SELECT 'lsm_education_sessions',
           e.lsm_education_sessions,
           a.lsm_education_sessions
    FROM expected e CROSS JOIN actual a
    UNION ALL
    SELECT 'itns_usage_education_sessions',
           e.itns_usage_education_sessions,
           a.itns_usage_education_sessions
    FROM expected e CROSS JOIN actual a
    UNION ALL
    SELECT 'malaria_transmission_education_sessions',
           e.malaria_transmission_education_sessions,
           a.malaria_transmission_education_sessions
    FROM expected e CROSS JOIN actual a
    UNION ALL
    SELECT 'mrdt_received', e.mrdt_received, a.mrdt_received
    FROM expected e CROSS JOIN actual a
    UNION ALL
    SELECT 'act_received', e.act_received, a.act_received
    FROM expected e CROSS JOIN actual a
) q
ORDER BY metric;

\echo '6) Invariants that should return zero rows'
WITH duplicate_grain AS (
    SELECT count(*) AS issue_count
    FROM (
        SELECT period_start_date, comparison_chv_join_key
        FROM iccm_work.iccm_chv_tfc_monthly_service_comparison
        GROUP BY period_start_date, comparison_chv_join_key
        HAVING count(*) > 1
    ) x
),
invalid_presence AS (
    SELECT count(*) AS issue_count
    FROM iccm_work.iccm_chv_tfc_monthly_service_comparison
    WHERE source_presence_status NOT IN (
        'both_sources',
        'direct_chv_only',
        'tfc_monthly_only'
    )
),
no_source_rows AS (
    SELECT count(*) AS issue_count
    FROM iccm_work.iccm_chv_tfc_monthly_service_comparison
    WHERE NOT direct_source_present
      AND NOT tfc_source_present
),
delta_without_both_sources AS (
    SELECT count(*) AS issue_count
    FROM iccm_work.iccm_chv_tfc_monthly_service_comparison
    WHERE source_presence_status <> 'both_sources'
      AND (
          delta_case_rows_vs_tfc_probable_cases IS NOT NULL
          OR delta_tested_cases IS NOT NULL
          OR delta_confirmed_positive_cases IS NOT NULL
          OR delta_treated_cases IS NOT NULL
          OR delta_referred_cases IS NOT NULL
          OR delta_awareness_vs_tfc_education_sessions IS NOT NULL
      )
),
negative_metrics AS (
    SELECT count(*) AS issue_count
    FROM iccm_work.iccm_chv_tfc_monthly_service_comparison
    WHERE COALESCE(direct_source_work_item_count, 0) < 0
       OR COALESCE(tfc_source_work_item_count, 0) < 0
       OR COALESCE(direct_case_row_count, 0) < 0
       OR COALESCE(tfc_reported_probable_cases, 0) < 0
       OR COALESCE(direct_awareness_session_count, 0) < 0
       OR COALESCE(tfc_reported_education_sessions_total, 0) < 0
),
direct_total_delta AS (
    WITH expected AS (
        SELECT
            COALESCE(sum(source_work_item_count), 0)::numeric AS source_rows,
            COALESCE(sum(case_row_count), 0)::numeric AS case_rows,
            COALESCE(sum(awareness_session_count), 0)::numeric
                AS awareness_sessions
        FROM iccm_work.iccm_service_metric_period
        WHERE period_start_date IS NOT NULL
          AND (
              observed_chv_team_uid IS NOT NULL
              OR observed_chv_code_norm IS NOT NULL
          )
    ),
    actual AS (
        SELECT
            COALESCE(sum(direct_source_work_item_count), 0)::numeric
                AS source_rows,
            COALESCE(sum(direct_case_row_count), 0)::numeric AS case_rows,
            COALESCE(sum(direct_awareness_session_count), 0)::numeric
                AS awareness_sessions
        FROM iccm_work.iccm_chv_tfc_monthly_service_comparison
        WHERE direct_source_present
    )
    SELECT
        count(*) FILTER (
            WHERE e.source_rows <> a.source_rows
               OR e.case_rows <> a.case_rows
               OR e.awareness_sessions <> a.awareness_sessions
        ) AS issue_count
    FROM expected e CROSS JOIN actual a
),
tfc_total_delta AS (
    WITH expected AS (
        SELECT
            COALESCE(sum(source_work_item_count), 0)::numeric AS source_rows,
            COALESCE(sum(tfc_reported_probable_cases), 0)::numeric
                AS probable_cases,
            COALESCE(sum(tfc_reported_confirmed_positive_cases), 0)::numeric
                AS positive_cases
        FROM iccm_work.iccm_tfc_monthly_support_metric_period
        WHERE period_start_date IS NOT NULL
          AND (
              target_chv_team_uid IS NOT NULL
              OR target_chv_code_norm IS NOT NULL
              OR target_chv_org_unit_uid IS NOT NULL
          )
    ),
    actual AS (
        SELECT
            COALESCE(sum(tfc_source_work_item_count), 0)::numeric
                AS source_rows,
            COALESCE(sum(tfc_reported_probable_cases), 0)::numeric
                AS probable_cases,
            COALESCE(sum(tfc_reported_confirmed_positive_cases), 0)::numeric
                AS positive_cases
        FROM iccm_work.iccm_chv_tfc_monthly_service_comparison
        WHERE tfc_source_present
    )
    SELECT
        count(*) FILTER (
            WHERE e.source_rows <> a.source_rows
               OR e.probable_cases <> a.probable_cases
               OR e.positive_cases <> a.positive_cases
        ) AS issue_count
    FROM expected e CROSS JOIN actual a
)
SELECT 'duplicate_grain' AS invariant, issue_count FROM duplicate_grain
UNION ALL
SELECT 'invalid_presence', issue_count FROM invalid_presence
UNION ALL
SELECT 'no_source_rows', issue_count FROM no_source_rows
UNION ALL
SELECT 'delta_without_both_sources', issue_count
FROM delta_without_both_sources
UNION ALL
SELECT 'negative_metrics', issue_count FROM negative_metrics
UNION ALL
SELECT 'direct_total_delta', issue_count FROM direct_total_delta
UNION ALL
SELECT 'tfc_total_delta', issue_count FROM tfc_total_delta
ORDER BY invariant;

\echo '7) Largest comparable differences, for review'
SELECT
    period_start_date,
    comparison_chv_code_norm,
    comparison_chv_name,
    comparison_tfc_team_name,
    comparison_district_name,
    source_presence_status,
    comparison_status,
    direct_case_row_count,
    tfc_reported_probable_cases,
    delta_case_rows_vs_tfc_probable_cases,
    direct_case_positive_count,
    tfc_reported_confirmed_positive_cases,
    delta_confirmed_positive_cases,
    direct_awareness_session_count,
    tfc_reported_education_sessions_total,
    delta_awareness_vs_tfc_education_sessions
FROM iccm_work.iccm_chv_tfc_monthly_service_comparison
WHERE source_presence_status = 'both_sources'
  AND comparable_metric_difference_count > 0
ORDER BY
    abs(COALESCE(delta_case_rows_vs_tfc_probable_cases, 0))
  + abs(COALESCE(delta_confirmed_positive_cases, 0))
  + abs(COALESCE(delta_awareness_vs_tfc_education_sessions, 0)) DESC,
    period_start_date DESC,
    comparison_chv_name
LIMIT 50;
