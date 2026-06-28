-- Validation checks for surveillance.malaria_district_year_fact.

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
) checks
ORDER BY section, metric;
