-- Validation checks for malaria EPI status tables.
--
-- PARKED/PAUSED CHECK:
-- Current district EPI hard tables are not part of the default surveillance
-- refresh. Use only when intentionally reviewing or reaccepting the parked
-- EPI/status builders.

WITH annual_source AS (
  SELECT * FROM surveillance.malaria_district_year_fact
),
annual_epi AS (
  SELECT * FROM surveillance.malaria_epi_district_year
),
period_source AS (
  SELECT * FROM surveillance.malaria_district_period_fact
),
period_epi AS (
  SELECT * FROM surveillance.malaria_epi_district_period
),
annual_status_profile AS (
  SELECT
    epi_status_code,
    count(*) AS rows,
    count(DISTINCT district_code) AS district_count,
    sum(annual_confirmed_cases) AS confirmed_cases
  FROM annual_epi
  GROUP BY epi_status_code
),
period_status_profile AS (
  SELECT
    period_type,
    epi_status_code,
    count(*) AS rows,
    count(DISTINCT district_code) AS district_count,
    sum(period_confirmed_cases) AS confirmed_cases
  FROM period_epi
  GROUP BY period_type, epi_status_code
)
SELECT section, metric, actual, status, notes
FROM (
  SELECT
    'annual_base' AS section,
    'row_count' AS metric,
    (SELECT count(*)::text FROM annual_epi) AS actual,
    CASE WHEN (SELECT count(*) FROM annual_epi) > 0 THEN 'PASS' ELSE 'FAIL' END AS status,
    'Annual EPI status rows' AS notes
  UNION ALL
  SELECT
    'annual_base',
    'row_count_matches_district_year_fact',
    jsonb_build_object(
      'district_year_fact_rows', (SELECT count(*) FROM annual_source),
      'annual_epi_rows', (SELECT count(*) FROM annual_epi)
    )::text,
    CASE
      WHEN (SELECT count(*) FROM annual_source) = (SELECT count(*) FROM annual_epi)
      THEN 'PASS'
      ELSE 'FAIL'
    END,
    'One annual EPI row per district-year fact row'
  UNION ALL
  SELECT
    'annual_base',
    'duplicate_grain',
    count(*)::text,
    CASE WHEN count(*) = 0 THEN 'PASS' ELSE 'FAIL' END,
    'Duplicate year/district_code annual EPI rows'
  FROM (
    SELECT year, district_code
    FROM annual_epi
    GROUP BY year, district_code
    HAVING count(*) > 1
  ) d
  UNION ALL
  SELECT
    'annual_base',
    'invalid_status_code',
    count(*)::text,
    CASE WHEN count(*) = 0 THEN 'PASS' ELSE 'FAIL' END,
    'Annual EPI status code outside allowed values'
  FROM annual_epi
  WHERE epi_status_code NOT IN (
    'NORMAL',
    'ALERT',
    'EPIDEMIC',
    'INSUFFICIENT_BASELINE',
    'INSUFFICIENT_DENOMINATOR',
    'INCOMPLETE_PERIOD_COVERAGE'
  )
  UNION ALL
  SELECT
    'annual_base',
    'invalid_mapping_status',
    count(*)::text,
    CASE WHEN count(*) = 0 THEN 'PASS' ELSE 'FAIL' END,
    'Annual EPI mapping status outside accepted values'
  FROM annual_epi
  WHERE district_mapping_status NOT IN (
    'mapped',
    'unresolved_district_code',
    'blank_source_district_code'
  )
    OR (
      district_source_name_status IS NOT NULL
      AND district_source_name_status NOT IN (
        'source_name_matches_mapping',
        'source_name_variant'
      )
    )
  UNION ALL
  SELECT
    'annual_policy',
    'incomplete_year_classified_as_normal_alert_epidemic',
    count(*)::text,
    CASE WHEN count(*) = 0 THEN 'PASS' ELSE 'FAIL' END,
    'Incomplete annual coverage should not get a normal/alert/epidemic annual status'
  FROM annual_epi
  WHERE data_completeness_flag = 'INCOMPLETE_PERIOD_COVERAGE'
    AND epi_status_code IN ('NORMAL', 'ALERT', 'EPIDEMIC')
  UNION ALL
  SELECT
    'period_base',
    'row_count',
    (SELECT count(*)::text FROM period_epi),
    CASE WHEN (SELECT count(*) FROM period_epi) > 0 THEN 'PASS' ELSE 'FAIL' END,
    'Period EPI status rows'
  UNION ALL
  SELECT
    'period_base',
    'row_count_matches_district_period_fact',
    jsonb_build_object(
      'district_period_fact_rows', (SELECT count(*) FROM period_source),
      'period_epi_rows', (SELECT count(*) FROM period_epi)
    )::text,
    CASE
      WHEN (SELECT count(*) FROM period_source) = (SELECT count(*) FROM period_epi)
      THEN 'PASS'
      ELSE 'FAIL'
    END,
    'One period EPI row per district-period fact row'
  UNION ALL
  SELECT
    'period_base',
    'duplicate_grain',
    count(*)::text,
    CASE WHEN count(*) = 0 THEN 'PASS' ELSE 'FAIL' END,
    'Duplicate period_type/year/period_number/district_code period EPI rows'
  FROM (
    SELECT period_type, year, period_number, district_code
    FROM period_epi
    GROUP BY period_type, year, period_number, district_code
    HAVING count(*) > 1
  ) d
  UNION ALL
  SELECT
    'period_base',
    'invalid_status_code',
    count(*)::text,
    CASE WHEN count(*) = 0 THEN 'PASS' ELSE 'FAIL' END,
    'Period EPI status code outside allowed values'
  FROM period_epi
  WHERE epi_status_code NOT IN (
    'NORMAL',
    'ALERT',
    'EPIDEMIC',
    'INSUFFICIENT_BASELINE',
    'INSUFFICIENT_DENOMINATOR',
    'INVALID_PERIOD_NUMBER'
  )
  UNION ALL
  SELECT
    'period_base',
    'invalid_mapping_status',
    count(*)::text,
    CASE WHEN count(*) = 0 THEN 'PASS' ELSE 'FAIL' END,
    'Period EPI mapping status outside accepted values'
  FROM period_epi
  WHERE district_mapping_status NOT IN (
    'mapped',
    'unresolved_district_code',
    'blank_source_district_code'
  )
    OR (
      district_source_name_status IS NOT NULL
      AND district_source_name_status NOT IN (
        'source_name_matches_mapping',
        'source_name_variant'
      )
    )
  UNION ALL
  SELECT
    'annual_status_profile',
    epi_status_code,
    jsonb_build_object(
      'rows', rows,
      'district_count', district_count,
      'confirmed_cases', confirmed_cases
    )::text,
    'INFO',
    'Annual EPI rows by status'
  FROM annual_status_profile
  UNION ALL
  SELECT
    'period_status_profile',
    period_type || ':' || epi_status_code,
    jsonb_build_object(
      'rows', rows,
      'district_count', district_count,
      'confirmed_cases', confirmed_cases
    )::text,
    'INFO',
    'Period EPI rows by period type and status'
  FROM period_status_profile
) checks
ORDER BY section, metric;
