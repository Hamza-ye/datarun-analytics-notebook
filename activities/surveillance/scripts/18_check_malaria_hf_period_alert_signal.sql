-- Validation checks for surveillance.malaria_hf_period_alert_signal.

WITH signal AS (
  SELECT * FROM surveillance.malaria_hf_period_alert_signal
),
hf_period AS (
  SELECT * FROM surveillance.malaria_hf_period_fact
),
duplicate_signal AS (
  SELECT period_type, year, period_number, hf_code
  FROM signal
  GROUP BY period_type, year, period_number, hf_code
  HAVING count(*) > 1
),
invalid_signal_code AS (
  SELECT signal_code
  FROM signal
  WHERE signal_code NOT IN (
    'within_expected_range',
    'above_alert_threshold',
    'above_action_threshold',
    'insufficient_baseline',
    'insufficient_denominator',
    'not_evaluated_outside_scope'
  )
),
invalid_scope AS (
  SELECT program_scope
  FROM signal
  WHERE program_scope NOT IN (
    'current_nmcp_scope',
    'outside_current_scope',
    'unresolved_scope',
    'other_scope'
  )
),
invalid_source_era AS (
  SELECT source_era
  FROM signal
  WHERE source_era NOT IN (
    'legacy_monthly_2011_2016',
    'transition_total_only_2017',
    'legacy_weekly_2018_2022',
    'current_post_2023_weekly',
    'unclassified_source_era'
  )
),
invalid_mapping_status AS (
  SELECT *
  FROM signal
  WHERE district_mapping_status NOT IN (
    'mapped',
    'unresolved_district_code',
    'blank_source_district_code'
  )
    OR hf_mapping_status NOT IN (
      'mapped',
      'unresolved_hf_code',
      'blank_source_hf_code'
    )
    OR (
      district_source_name_status IS NOT NULL
      AND district_source_name_status NOT IN (
        'source_name_matches_mapping',
        'source_name_variant'
      )
    )
),
bad_outside_scope_signal AS (
  SELECT *
  FROM signal
  WHERE program_scope <> 'current_nmcp_scope'
    AND signal_code <> 'not_evaluated_outside_scope'
),
bad_denominator_signal AS (
  SELECT *
  FROM signal
  WHERE program_scope = 'current_nmcp_scope'
    AND NOT has_signal_denominator
    AND signal_code <> 'insufficient_denominator'
),
bad_baseline_signal AS (
  SELECT *
  FROM signal
  WHERE program_scope = 'current_nmcp_scope'
    AND has_signal_denominator
    AND baseline_n < 3
    AND signal_code <> 'insufficient_baseline'
),
bad_alert_without_baseline AS (
  SELECT *
  FROM signal
  WHERE signal_code IN (
    'within_expected_range',
    'above_alert_threshold',
    'above_action_threshold'
  )
    AND baseline_n < 3
),
bad_zero_case_alert_action AS (
  SELECT *
  FROM signal
  WHERE signal_code IN (
    'above_alert_threshold',
    'above_action_threshold'
  )
    AND period_confirmed_cases <= 0
),
bad_missing_baseline_used AS (
  SELECT *
  FROM signal
  WHERE baseline_years_used && missing_baseline_years
)
SELECT section, metric, actual, status, notes
FROM (
  SELECT
    'shape' AS section,
    'row_count_matches_hf_period_fact' AS metric,
    jsonb_build_object(
      'alert_signal_rows', (SELECT count(*) FROM signal),
      'hf_period_rows', (SELECT count(*) FROM hf_period)
    )::text AS actual,
    CASE
      WHEN (SELECT count(*) FROM signal) = (SELECT count(*) FROM hf_period)
      THEN 'PASS'
      ELSE 'FAIL'
    END AS status,
    'HF alert signal preserves one row per observed HF-period row' AS notes
  UNION ALL
  SELECT
    'shape',
    'duplicate_signal_grain',
    (SELECT count(*)::text FROM duplicate_signal),
    CASE WHEN (SELECT count(*) FROM duplicate_signal) = 0 THEN 'PASS' ELSE 'FAIL' END,
    'Duplicate period_type/year/period_number/hf_code signal rows'
  UNION ALL
  SELECT
    'shape',
    'governorate_name_alias_present',
    count(*)::text,
    CASE WHEN count(*) = 1 THEN 'PASS' ELSE 'FAIL' END,
    'HF alert signal should expose governorate_name as the BI-facing governorate dimension'
  FROM information_schema.columns
  WHERE table_schema = 'surveillance'
    AND table_name = 'malaria_hf_period_alert_signal'
    AND column_name = 'governorate_name'
  UNION ALL
  SELECT
    'shape',
    'governorate_alias_parity',
    count(*)::text,
    CASE WHEN count(*) = 0 THEN 'PASS' ELSE 'FAIL' END,
    'Compatibility gov_name and BI-facing governorate_name should stay identical until gov_name is retired'
  FROM signal
  WHERE gov_name IS DISTINCT FROM governorate_name
  UNION ALL
  SELECT
    'values',
    'invalid_signal_code',
    (SELECT count(*)::text FROM invalid_signal_code),
    CASE WHEN (SELECT count(*) FROM invalid_signal_code) = 0 THEN 'PASS' ELSE 'FAIL' END,
    'Signal code outside accepted contract values'
  UNION ALL
  SELECT
    'values',
    'invalid_program_scope',
    (SELECT count(*)::text FROM invalid_scope),
    CASE WHEN (SELECT count(*) FROM invalid_scope) = 0 THEN 'PASS' ELSE 'FAIL' END,
    'Program scope outside accepted contract values'
  UNION ALL
  SELECT
    'values',
    'invalid_source_era',
    (SELECT count(*)::text FROM invalid_source_era),
    CASE WHEN (SELECT count(*) FROM invalid_source_era) = 0 THEN 'PASS' ELSE 'FAIL' END,
    'Source era outside accepted contract values'
  UNION ALL
  SELECT
    'values',
    'invalid_mapping_status',
    (SELECT count(*)::text FROM invalid_mapping_status),
    CASE WHEN (SELECT count(*) FROM invalid_mapping_status) = 0 THEN 'PASS' ELSE 'FAIL' END,
    'Mapping status outside accepted contract values'
  UNION ALL
  SELECT
    'policy',
    'outside_scope_not_evaluated',
    (SELECT count(*)::text FROM bad_outside_scope_signal),
    CASE WHEN (SELECT count(*) FROM bad_outside_scope_signal) = 0 THEN 'PASS' ELSE 'FAIL' END,
    'Outside-current-scope rows should not receive evaluated alert signals'
  UNION ALL
  SELECT
    'policy',
    'current_scope_without_denominator_not_evaluated',
    (SELECT count(*)::text FROM bad_denominator_signal),
    CASE WHEN (SELECT count(*) FROM bad_denominator_signal) = 0 THEN 'PASS' ELSE 'FAIL' END,
    'Current-scope rows without denominator-qualified incidence should be insufficient_denominator'
  UNION ALL
  SELECT
    'policy',
    'min3_baseline_enforced',
    (SELECT count(*)::text FROM bad_baseline_signal),
    CASE WHEN (SELECT count(*) FROM bad_baseline_signal) = 0 THEN 'PASS' ELSE 'FAIL' END,
    'Current-scope denominator-qualified rows with baseline_n < 3 should be insufficient_baseline'
  UNION ALL
  SELECT
    'policy',
    'zero_case_rows_not_alert_action',
    (SELECT count(*)::text FROM bad_zero_case_alert_action),
    CASE WHEN (SELECT count(*) FROM bad_zero_case_alert_action) = 0 THEN 'PASS' ELSE 'FAIL' END,
    'Zero-case rows should not be classified above alert/action when zero thresholds exist'
  UNION ALL
  SELECT
    'policy',
    'evaluated_signals_have_min3_baseline',
    (SELECT count(*)::text FROM bad_alert_without_baseline),
    CASE WHEN (SELECT count(*) FROM bad_alert_without_baseline) = 0 THEN 'PASS' ELSE 'FAIL' END,
    'Evaluated signal rows should have at least 3 usable baseline observations'
  UNION ALL
  SELECT
    'source_gap',
    'missing_baseline_not_treated_as_used',
    (SELECT count(*)::text FROM bad_missing_baseline_used),
    CASE WHEN (SELECT count(*) FROM bad_missing_baseline_used) = 0 THEN 'PASS' ELSE 'FAIL' END,
    'A source year may be used as baseline only when it has an imported denominator-qualified row'
  UNION ALL
  SELECT
    'profile',
    'rows_with_missing_baseline_years',
    count(*)::text,
    'INFO',
    'Current source gap visibility; this count changes as imports arrive'
  FROM signal
  WHERE cardinality(missing_baseline_years) > 0
  UNION ALL
  SELECT
    'profile',
    'rows_by_signal_code',
    COALESCE(jsonb_object_agg(signal_code, row_count ORDER BY signal_code)::text, '{}'),
    'INFO',
    'HF alert signal row counts by signal code'
  FROM (
    SELECT signal_code, count(*) AS row_count
    FROM signal
    GROUP BY signal_code
  ) s
  UNION ALL
  SELECT
    'profile',
    'current_scope_weekly_signal_summary',
    COALESCE(jsonb_object_agg(signal_code, row_count ORDER BY signal_code)::text, '{}'),
    'INFO',
    'Current NMCP weekly reporting-continuity rows from 2018 onward by signal code'
  FROM (
    SELECT signal_code, count(*) AS row_count
    FROM signal
    WHERE program_scope = 'current_nmcp_scope'
      AND period_type = 'W'
      AND year >= 2018
    GROUP BY signal_code
  ) s
) checks
ORDER BY section, metric;
