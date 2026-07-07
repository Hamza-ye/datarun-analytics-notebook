-- Validation checks for surveillance.malaria_hf_period_dashboard_v2_cache.

WITH cache AS (
  SELECT * FROM surveillance.malaria_hf_period_dashboard_v2_cache
),
hf_period AS (
  SELECT * FROM surveillance.malaria_hf_period_fact
),
signal AS (
  SELECT * FROM surveillance.malaria_hf_period_alert_signal
),
duplicate_cache AS (
  SELECT period_type, year, period_number, hf_code
  FROM cache
  GROUP BY period_type, year, period_number, hf_code
  HAVING count(*) > 1
),
missing_fact_rows AS (
  SELECT f.period_type, f.year, f.week AS period_number, f.hf_code
  FROM hf_period f
  EXCEPT
  SELECT c.period_type, c.year, c.period_number, c.hf_code
  FROM cache c
),
extra_cache_rows AS (
  SELECT c.period_type, c.year, c.period_number, c.hf_code
  FROM cache c
  EXCEPT
  SELECT f.period_type, f.year, f.week AS period_number, f.hf_code
  FROM hf_period f
),
cache_without_signal AS (
  SELECT c.*
  FROM cache c
  LEFT JOIN signal s
    ON s.period_type = c.period_type
   AND s.year = c.year
   AND s.period_number = c.period_number
   AND s.hf_code = c.hf_code
  WHERE s.hf_code IS NULL
),
bad_reported_flag AS (
  SELECT *
  FROM cache
  WHERE dashboard_reported_burden_scope_included IS DISTINCT FROM (
    period_type = 'W'
    AND program_scope = 'current_nmcp_scope'
    AND year >= 2018
  )
),
bad_denominator_flag AS (
  SELECT *
  FROM cache
  WHERE dashboard_denominator_metric_scope_included IS DISTINCT FROM (
    period_type = 'W'
    AND program_scope = 'current_nmcp_scope'
    AND year >= 2018
    AND COALESCE(has_signal_denominator, false)
  )
),
bad_baseline_signal_flag AS (
  SELECT *
  FROM cache
  WHERE dashboard_baseline_signal_scope_included IS DISTINCT FROM (
    period_type = 'W'
    AND program_scope = 'current_nmcp_scope'
    AND year >= 2018
    AND COALESCE(has_signal_denominator, false)
    AND COALESCE(baseline_n, 0) >= 3
  )
),
latest_current_week AS (
  SELECT max(period_start_date) AS latest_period_start_date
  FROM cache
  WHERE dashboard_reported_burden_scope_included
),
bad_latest_flag AS (
  SELECT *
  FROM cache c
  CROSS JOIN latest_current_week l
  WHERE c.is_latest_current_week IS DISTINCT FROM
    COALESCE(
      c.dashboard_reported_burden_scope_included
      AND c.period_start_date = l.latest_period_start_date,
      false
    )
),
dashboard_default_included_column AS (
  SELECT column_name
  FROM information_schema.columns
  WHERE table_schema = 'surveillance'
    AND table_name = 'malaria_hf_period_dashboard_v2_cache'
    AND column_name = 'dashboard_default_included'
),
expected_indexes(indexname) AS (
  VALUES
    ('malaria_hf_period_dashboard_v2_cache_pk'),
    ('malaria_hf_period_dashboard_v2_cache_reported_latest_idx'),
    ('malaria_hf_period_dashboard_v2_cache_denominator_latest_idx'),
    ('malaria_hf_period_dashboard_v2_cache_reported_period_idx'),
    ('malaria_hf_period_dashboard_v2_cache_denominator_period_idx'),
    ('malaria_hf_period_dashboard_v2_cache_baseline_signal_period_idx'),
    ('malaria_hf_period_dashboard_v2_cache_qa_idx'),
    ('malaria_hf_period_dashboard_v2_cache_signal_idx')
),
missing_indexes AS (
  SELECT indexname
  FROM expected_indexes
  EXCEPT
  SELECT indexname
  FROM pg_indexes
  WHERE schemaname = 'surveillance'
    AND tablename = 'malaria_hf_period_dashboard_v2_cache'
)
SELECT section, metric, actual, status, notes
FROM (
  SELECT
    'shape' AS section,
    'row_count_matches_hf_period_fact' AS metric,
    jsonb_build_object(
      'dashboard_cache_rows', (SELECT count(*) FROM cache),
      'hf_period_rows', (SELECT count(*) FROM hf_period)
    )::text AS actual,
    CASE
      WHEN (SELECT count(*) FROM cache) = (SELECT count(*) FROM hf_period)
      THEN 'PASS'
      ELSE 'FAIL'
    END AS status,
    'Dashboard cache preserves one row per accepted HF-period fact row' AS notes
  UNION ALL
  SELECT
    'shape',
    'duplicate_cache_grain',
    (SELECT count(*)::text FROM duplicate_cache),
    CASE WHEN (SELECT count(*) FROM duplicate_cache) = 0 THEN 'PASS' ELSE 'FAIL' END,
    'Duplicate period_type/year/period_number/hf_code dashboard cache rows'
  UNION ALL
  SELECT
    'shape',
    'missing_fact_rows',
    (SELECT count(*)::text FROM missing_fact_rows),
    CASE WHEN (SELECT count(*) FROM missing_fact_rows) = 0 THEN 'PASS' ELSE 'FAIL' END,
    'Accepted HF-period fact rows missing from dashboard cache'
  UNION ALL
  SELECT
    'shape',
    'extra_cache_rows',
    (SELECT count(*)::text FROM extra_cache_rows),
    CASE WHEN (SELECT count(*) FROM extra_cache_rows) = 0 THEN 'PASS' ELSE 'FAIL' END,
    'Dashboard cache rows that do not exist in accepted HF-period fact'
  UNION ALL
  SELECT
    'shape',
    'cache_rows_without_alert_signal',
    (SELECT count(*)::text FROM cache_without_signal),
    CASE WHEN (SELECT count(*) FROM cache_without_signal) = 0 THEN 'PASS' ELSE 'FAIL' END,
    'Alert signal should preserve the same grain as HF-period fact before dashboard caching'
  UNION ALL
  SELECT
    'shape',
    'dashboard_default_included_absent',
    (SELECT count(*)::text FROM dashboard_default_included_column),
    CASE WHEN (SELECT count(*) FROM dashboard_default_included_column) = 0 THEN 'PASS' ELSE 'FAIL' END,
    'The old combined dashboard_default_included flag must not return'
  UNION ALL
  SELECT
    'shape',
    'expected_indexes_present',
    COALESCE((SELECT string_agg(indexname, ', ' ORDER BY indexname) FROM missing_indexes), ''),
    CASE WHEN (SELECT count(*) FROM missing_indexes) = 0 THEN 'PASS' ELSE 'FAIL' END,
    'Performance indexes expected by Surveillance Alerts Dashboard V2'
  UNION ALL
  SELECT
    'policy',
    'reported_burden_flag_matches_contract',
    (SELECT count(*)::text FROM bad_reported_flag),
    CASE WHEN (SELECT count(*) FROM bad_reported_flag) = 0 THEN 'PASS' ELSE 'FAIL' END,
    'Reported burden scope is weekly + current NMCP reporting-continuity scope from 2018 onward'
  UNION ALL
  SELECT
    'policy',
    'denominator_metric_flag_matches_contract',
    (SELECT count(*)::text FROM bad_denominator_flag),
    CASE WHEN (SELECT count(*) FROM bad_denominator_flag) = 0 THEN 'PASS' ELSE 'FAIL' END,
    'Denominator metric scope is reported-burden scope plus signal denominator eligibility'
  UNION ALL
  SELECT
    'policy',
    'baseline_signal_flag_matches_contract',
    (SELECT count(*)::text FROM bad_baseline_signal_flag),
    CASE WHEN (SELECT count(*) FROM bad_baseline_signal_flag) = 0 THEN 'PASS' ELSE 'FAIL' END,
    'Baseline signal scope is denominator-metric scope plus at least 3 usable baseline observations'
  UNION ALL
  SELECT
    'policy',
    'latest_current_week_flag_matches_contract',
    (SELECT count(*)::text FROM bad_latest_flag),
    CASE WHEN (SELECT count(*) FROM bad_latest_flag) = 0 THEN 'PASS' ELSE 'FAIL' END,
    'Latest-week flag should point to max current reported-burden week only'
  UNION ALL
  SELECT
    'profile',
    'scope_row_counts',
    jsonb_build_object(
      'reported_burden_rows',
      count(*) FILTER (WHERE dashboard_reported_burden_scope_included),
      'denominator_metric_rows',
      count(*) FILTER (WHERE dashboard_denominator_metric_scope_included),
      'baseline_signal_rows',
      count(*) FILTER (WHERE dashboard_baseline_signal_scope_included),
      'latest_current_week_rows',
      count(*) FILTER (WHERE is_latest_current_week)
    )::text,
    'INFO',
    'Dashboard V2 scope counts; changes as imports and denominator QA change'
  FROM cache
) checks
ORDER BY section, metric;
