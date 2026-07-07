-- Validation checks for surveillance.malaria_district_year_fact.
--
-- PARKED/PAUSED CHECK:
-- The district-year hard table is not part of the default surveillance refresh.
-- Use only when intentionally reviewing or reaccepting the parked district-year
-- builder.

WITH district_period AS (
  SELECT * FROM surveillance.malaria_district_period_fact
),
district_year AS (
  SELECT * FROM surveillance.malaria_district_year_fact
),
source_sums AS (
  SELECT
    year,
    sum(rdt_positive_cases) AS rdt_positive_cases,
    sum(microscopy_positive_cases) AS microscopy_positive_cases,
    sum(confirmed_cases) AS confirmed_cases,
    sum(probable_cases) AS probable_cases,
    sum(inpatient_admissions) AS inpatient_admissions,
    sum(inpatient_deaths) AS inpatient_deaths,
    sum(rdt_examined_total) AS rdt_examined_total,
    sum(rdt_positive_total) AS rdt_positive_total,
    sum(microscopy_examined_total) AS microscopy_examined_total,
    sum(microscopy_positive_total) AS microscopy_positive_total
  FROM district_period
  GROUP BY year
),
fact_sums AS (
  SELECT
    year,
    sum(rdt_positive_cases) AS rdt_positive_cases,
    sum(microscopy_positive_cases) AS microscopy_positive_cases,
    sum(confirmed_cases) AS confirmed_cases,
    sum(probable_cases) AS probable_cases,
    sum(inpatient_admissions) AS inpatient_admissions,
    sum(inpatient_deaths) AS inpatient_deaths,
    sum(rdt_examined_total) AS rdt_examined_total,
    sum(rdt_positive_total) AS rdt_positive_total,
    sum(microscopy_examined_total) AS microscopy_examined_total,
    sum(microscopy_positive_total) AS microscopy_positive_total
  FROM district_year
  GROUP BY year
),
sum_parity AS (
  SELECT
    COALESCE(s.year, f.year) AS year,
    COALESCE(f.rdt_positive_cases, 0) - COALESCE(s.rdt_positive_cases, 0) AS rdt_positive_diff,
    COALESCE(f.microscopy_positive_cases, 0) - COALESCE(s.microscopy_positive_cases, 0) AS microscopy_positive_diff,
    COALESCE(f.confirmed_cases, 0) - COALESCE(s.confirmed_cases, 0) AS confirmed_cases_diff,
    COALESCE(f.probable_cases, 0) - COALESCE(s.probable_cases, 0) AS probable_cases_diff,
    COALESCE(f.inpatient_admissions, 0) - COALESCE(s.inpatient_admissions, 0) AS inpatient_admissions_diff,
    COALESCE(f.inpatient_deaths, 0) - COALESCE(s.inpatient_deaths, 0) AS inpatient_deaths_diff,
    COALESCE(f.rdt_examined_total, 0) - COALESCE(s.rdt_examined_total, 0) AS rdt_examined_total_diff,
    COALESCE(f.rdt_positive_total, 0) - COALESCE(s.rdt_positive_total, 0) AS rdt_positive_total_diff,
    COALESCE(f.microscopy_examined_total, 0) - COALESCE(s.microscopy_examined_total, 0) AS microscopy_examined_total_diff,
    COALESCE(f.microscopy_positive_total, 0) - COALESCE(s.microscopy_positive_total, 0) AS microscopy_positive_total_diff
  FROM source_sums s
  FULL JOIN fact_sums f
    ON f.year = s.year
),
period_grain AS (
  SELECT year, district_code
  FROM district_period
  GROUP BY year, district_code
),
denominator_mismatch AS (
  SELECT y.year, y.district_code
  FROM district_year y
  LEFT JOIN surveillance_audit.population_district_year p
    ON p.year = y.year
   AND p.district_code_nmcp = y.district_code
  WHERE p.district_code_nmcp IS NOT NULL
    AND (
      y.district_population_year IS DISTINCT FROM p.district_population_year
      OR y.denominator_hf_count IS DISTINCT FROM p.hf_count
    )
),
quality_profile AS (
  SELECT
    district_year_population_quality_flag,
    count(*) AS rows,
    count(DISTINCT district_code) AS district_count,
    sum(confirmed_cases) AS confirmed_cases
  FROM district_year
  GROUP BY district_year_population_quality_flag
),
metric_profile AS (
  SELECT
    case_population_metric_status,
    case_population_metric_reason,
    count(*) AS rows,
    count(DISTINCT district_code) AS district_count,
    sum(confirmed_cases) AS confirmed_cases
  FROM district_year
  GROUP BY case_population_metric_status, case_population_metric_reason
)
SELECT section, metric, actual, status, notes
FROM (
  SELECT
    'base' AS section,
    'row_count' AS metric,
    (SELECT count(*)::text FROM district_year) AS actual,
    CASE WHEN (SELECT count(*) FROM district_year) > 0 THEN 'PASS' ELSE 'FAIL' END AS status,
    'District-year fact rows' AS notes
  UNION ALL
  SELECT
    'base',
    'row_count_matches_period_grain',
    jsonb_build_object(
      'district_year_rows', (SELECT count(*) FROM district_year),
      'district_period_distinct_year_district', (SELECT count(*) FROM period_grain)
    )::text,
    CASE
      WHEN (SELECT count(*) FROM district_year) = (SELECT count(*) FROM period_grain)
      THEN 'PASS'
      ELSE 'FAIL'
    END,
    'One district-year row per district-period year/district grain'
  UNION ALL
  SELECT
    'base',
    'duplicate_grain',
    count(*)::text,
    CASE WHEN count(*) = 0 THEN 'PASS' ELSE 'FAIL' END,
    'Duplicate year/district_code rows'
  FROM (
    SELECT year, district_code
    FROM district_year
    GROUP BY year, district_code
    HAVING count(*) > 1
  ) d
  UNION ALL
  SELECT
    'denominator',
    'population_district_year_mismatch',
    count(*)::text,
    CASE WHEN count(*) = 0 THEN 'PASS' ELSE 'FAIL' END,
    'District-year denominator differs from surveillance_audit.population_district_year where a denominator row exists'
  FROM denominator_mismatch
  UNION ALL
  SELECT
    'metric_boundary',
    'metric_status_values',
    count(*)::text,
    CASE WHEN count(*) = 0 THEN 'PASS' ELSE 'FAIL' END,
    'District-year metric status outside accepted classes'
  FROM district_year
  WHERE case_population_metric_status NOT IN ('eligible', 'eligible_with_warning', 'counts_only')
  UNION ALL
  SELECT
    'metric_boundary',
    'district_mapping_status_values',
    count(*)::text,
    CASE WHEN count(*) = 0 THEN 'PASS' ELSE 'FAIL' END,
    'District-year mapping status outside accepted values'
  FROM district_year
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
    'metric_boundary',
    'unresolved_district_counts_only',
    count(*)::text,
    CASE WHEN count(*) = 0 THEN 'PASS' ELSE 'FAIL' END,
    'Unresolved district-year rows should remain counts-only'
  FROM district_year
  WHERE district_mapping_status <> 'mapped'
    AND case_population_metric_status <> 'counts_only'
  UNION ALL
  SELECT
    'metric_boundary',
    'unresolved_district_neutral_labels',
    count(*)::text,
    CASE WHEN count(*) = 0 THEN 'PASS' ELSE 'FAIL' END,
    'Unresolved district-year rows should not expose raw post names as BI labels'
  FROM district_year
  WHERE district_mapping_status <> 'mapped'
    AND (
      district_name IS DISTINCT FROM 'Unresolved source district'
      OR governorate_name IS DISTINCT FROM 'Unresolved source governorate'
    )
  UNION ALL
  SELECT
    'metric_boundary',
    'counts_only_rate_columns',
    count(*)::text,
    CASE WHEN count(*) = 0 THEN 'PASS' ELSE 'FAIL' END,
    'Counts-only district-year rows should not expose case/population rates'
  FROM district_year
  WHERE case_population_metric_status = 'counts_only'
    AND (
      confirmed_cases_per_capita IS NOT NULL
      OR confirmed_cases_per_1k_population IS NOT NULL
      OR confirmed_cases_per_100k_population IS NOT NULL
    )
  UNION ALL
  SELECT
    'sum_parity',
    year::text,
    jsonb_build_object(
      'rdt_positive_diff', rdt_positive_diff,
      'microscopy_positive_diff', microscopy_positive_diff,
      'confirmed_cases_diff', confirmed_cases_diff,
      'probable_cases_diff', probable_cases_diff,
      'inpatient_admissions_diff', inpatient_admissions_diff,
      'inpatient_deaths_diff', inpatient_deaths_diff,
      'rdt_examined_total_diff', rdt_examined_total_diff,
      'rdt_positive_total_diff', rdt_positive_total_diff,
      'microscopy_examined_total_diff', microscopy_examined_total_diff,
      'microscopy_positive_total_diff', microscopy_positive_total_diff
    )::text,
    CASE
      WHEN rdt_positive_diff = 0
        AND microscopy_positive_diff = 0
        AND confirmed_cases_diff = 0
        AND probable_cases_diff = 0
        AND inpatient_admissions_diff = 0
        AND inpatient_deaths_diff = 0
        AND rdt_examined_total_diff = 0
        AND rdt_positive_total_diff = 0
        AND microscopy_examined_total_diff = 0
        AND microscopy_positive_total_diff = 0
      THEN 'PASS'
      ELSE 'FAIL'
    END,
    'Yearly additive metric parity vs district-period fact'
  FROM sum_parity
  UNION ALL
  SELECT
    'quality_profile',
    district_year_population_quality_flag,
    jsonb_build_object(
      'rows', rows,
      'district_count', district_count,
      'confirmed_cases', confirmed_cases
    )::text,
    'INFO',
    'District-year rows by denominator quality flag'
  FROM quality_profile
  UNION ALL
  SELECT
    'metric_profile',
    case_population_metric_status || ':' || case_population_metric_reason,
    jsonb_build_object(
      'rows', rows,
      'district_count', district_count,
      'confirmed_cases', confirmed_cases
    )::text,
    'INFO',
    'District-year rows by case/population metric status'
  FROM metric_profile
) checks
ORDER BY section, metric;
