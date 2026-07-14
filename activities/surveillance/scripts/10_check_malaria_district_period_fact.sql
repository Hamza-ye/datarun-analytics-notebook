-- Validation checks for surveillance.malaria_district_period_fact.
--
-- PARKED/PAUSED CHECK:
-- The district-period hard table is not part of the default surveillance
-- refresh. Use only when intentionally reviewing or reaccepting the parked
-- district-period builder.

WITH hf_source AS (
  SELECT * FROM surveillance.malaria_hf_period_fact
),
district_fact AS (
  SELECT * FROM surveillance.malaria_district_period_fact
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
  FROM hf_source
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
  FROM district_fact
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
quality_profile AS (
  SELECT
    district_fact_population_quality_flag,
    count(*) AS rows,
    count(DISTINCT district_code) AS district_count,
    sum(confirmed_cases) AS confirmed_cases
  FROM district_fact
  GROUP BY district_fact_population_quality_flag
)
SELECT section, metric, actual, status, notes
FROM (
  SELECT
    'base' AS section,
    'row_count' AS metric,
    (SELECT count(*)::text FROM district_fact) AS actual,
    CASE WHEN (SELECT count(*) FROM district_fact) > 0 THEN 'PASS' ELSE 'FAIL' END AS status,
    'District-period fact rows' AS notes
  UNION ALL
  SELECT
    'base',
    'duplicate_grain',
    count(*)::text,
    CASE WHEN count(*) = 0 THEN 'PASS' ELSE 'FAIL' END,
    'Duplicate period_type/year/week/district_code rows'
  FROM (
    SELECT period_type, year, week, district_code
    FROM district_fact
    GROUP BY period_type, year, week, district_code
    HAVING count(*) > 1
  ) d
  UNION ALL
  SELECT
    'base',
    'district_period_case_population_rate_columns',
    count(*)::text,
    CASE WHEN count(*) = 0 THEN 'PASS' ELSE 'FAIL' END,
    'District-period fact should not expose scaled case/population rate columns'
  FROM information_schema.columns
  WHERE table_schema = 'surveillance'
    AND table_name = 'malaria_district_period_fact'
    AND column_name IN (
      'confirmed_cases_per_capita',
      'confirmed_cases_per_1k_population',
      'confirmed_cases_per_100k_population'
    )
  UNION ALL
  SELECT
    'base',
    'district_mapping_status_values',
    count(*)::text,
    CASE WHEN count(*) = 0 THEN 'PASS' ELSE 'FAIL' END,
    'District-period mapping status outside accepted values'
  FROM district_fact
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
    'base',
    'unresolved_district_neutral_labels',
    count(*)::text,
    CASE WHEN count(*) = 0 THEN 'PASS' ELSE 'FAIL' END,
    'Unresolved district-period rows should not expose raw post names as BI labels'
  FROM district_fact
  WHERE district_mapping_status <> 'mapped'
    AND (
      district_name IS DISTINCT FROM 'Unresolved source district'
      OR governorate_name IS DISTINCT FROM 'Unresolved source governorate'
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
    'Yearly additive metric parity vs HF-period fact'
  FROM sum_parity
  UNION ALL
  SELECT
    'quality_profile',
    district_fact_population_quality_flag,
    jsonb_build_object(
      'rows', rows,
      'district_count', district_count,
      'confirmed_cases', confirmed_cases
    )::text,
    'INFO',
    'District-period rows by denominator quality flag'
  FROM quality_profile
) checks
ORDER BY section, metric;
