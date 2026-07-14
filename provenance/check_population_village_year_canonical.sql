-- Validation checks for the canonical/effective village population-year layer.

WITH canonical AS (
  SELECT *
  FROM analytics.population_village_year_canonical
),
effective AS (
  SELECT *
  FROM analytics.mv_population_village_year_effective
),
base AS (
  SELECT
    count(*) AS canonical_rows,
    count(DISTINCT ppc_code) AS canonical_ppc,
    min(year) AS min_year,
    max(year) AS max_year,
    count(*) FILTER (WHERE use_in_denominator) AS canonical_usable_rows,
    count(*) FILTER (WHERE NOT use_in_denominator) AS canonical_unusable_rows
  FROM canonical
),
effective_base AS (
  SELECT
    count(*) AS effective_rows,
    count(DISTINCT ppc_code) AS effective_ppc,
    count(*) FILTER (WHERE use_in_denominator) AS effective_usable_rows,
    count(*) FILTER (WHERE is_patched) AS patched_rows
  FROM effective
),
dupes AS (
  SELECT count(*) AS duplicate_keys
  FROM (
    SELECT ppc_code, year, count(*)
    FROM canonical
    GROUP BY ppc_code, year
    HAVING count(*) > 1
  ) d
),
year_profile AS (
  SELECT
    year,
    count(*) AS rows,
    count(*) FILTER (WHERE use_in_denominator) AS usable_rows,
    sum(population_value) FILTER (WHERE use_in_denominator) AS population_total,
    count(*) FILTER (WHERE quality_flag = 'CSV_CLEAN_SINGLE_PPC') AS csv_clean_rows,
    count(*) FILTER (WHERE quality_flag = 'CSV_DUPLICATE_PPC_AGGREGATED') AS csv_duplicate_rows,
    count(*) FILTER (WHERE quality_flag LIKE 'FALLBACK_%') AS fallback_rows
  FROM canonical
  GROUP BY year
),
quality_profile AS (
  SELECT
    quality_flag,
    count(*) AS rows,
    count(DISTINCT ppc_code) AS ppc_count,
    sum(population_value) FILTER (WHERE use_in_denominator) AS population_total
  FROM canonical
  GROUP BY quality_flag
),
source_profile AS (
  SELECT
    population_source,
    population_method,
    count(*) AS rows,
    count(DISTINCT ppc_code) AS ppc_count,
    sum(population_value) FILTER (WHERE use_in_denominator) AS population_total
  FROM canonical
  GROUP BY population_source, population_method
)
SELECT section, metric, actual, status, notes
FROM (
  SELECT
    'base' AS section,
    'canonical_rows' AS metric,
    b.canonical_rows::text AS actual,
    CASE WHEN b.canonical_rows = b.canonical_ppc * 7 THEN 'PASS' ELSE 'WARN' END AS status,
    'Expected one row per PPC for years 2020-2026' AS notes
  FROM base b
  UNION ALL
  SELECT 'base', 'canonical_ppc', b.canonical_ppc::text, 'INFO', 'Distinct reference PPCs in canonical layer' FROM base b
  UNION ALL
  SELECT 'base', 'year_range', b.min_year::text || '..' || b.max_year::text,
    CASE WHEN b.min_year = 2020 AND b.max_year = 2026 THEN 'PASS' ELSE 'WARN' END,
    'Canonical population year range'
  FROM base b
  UNION ALL
  SELECT 'base', 'canonical_usable_rows', b.canonical_usable_rows::text,
    CASE WHEN b.canonical_usable_rows > 0 THEN 'PASS' ELSE 'FAIL' END,
    'Rows with positive denominator'
  FROM base b
  UNION ALL
  SELECT 'base', 'canonical_unusable_rows', b.canonical_unusable_rows::text,
    CASE WHEN b.canonical_unusable_rows = 0 THEN 'PASS' ELSE 'WARN' END,
    'Rows without usable denominator'
  FROM base b
  UNION ALL
  SELECT 'base', 'effective_rows', eb.effective_rows::text,
    CASE WHEN eb.effective_rows = b.canonical_rows THEN 'PASS' ELSE 'FAIL' END,
    'Effective MV should match canonical grain'
  FROM effective_base eb, base b
  UNION ALL
  SELECT 'base', 'effective_usable_rows', eb.effective_usable_rows::text,
    CASE WHEN eb.effective_usable_rows > 0 THEN 'PASS' ELSE 'FAIL' END,
    'Effective rows with positive denominator'
  FROM effective_base eb
  UNION ALL
  SELECT 'base', 'patched_rows', eb.patched_rows::text,
    'INFO',
    'Active patch rows currently applied'
  FROM effective_base eb
  UNION ALL
  SELECT 'base', 'duplicate_keys', d.duplicate_keys::text,
    CASE WHEN d.duplicate_keys = 0 THEN 'PASS' ELSE 'FAIL' END,
    'Canonical must be unique by ppc_code/year'
  FROM dupes d
  UNION ALL
  SELECT
    'year_profile',
    yp.year::text,
    jsonb_build_object(
      'rows', yp.rows,
      'usable_rows', yp.usable_rows,
      'population_total', round(yp.population_total, 2),
      'csv_clean_rows', yp.csv_clean_rows,
      'csv_duplicate_rows', yp.csv_duplicate_rows,
      'fallback_rows', yp.fallback_rows
    )::text,
    CASE WHEN yp.usable_rows = yp.rows THEN 'PASS' ELSE 'WARN' END,
    'Canonical rows and population by year'
  FROM year_profile yp
  UNION ALL
  SELECT
    'quality_profile',
    qp.quality_flag,
    jsonb_build_object(
      'rows', qp.rows,
      'ppc_count', qp.ppc_count,
      'population_total', round(qp.population_total, 2)
    )::text,
    'INFO',
    'Canonical population by quality flag'
  FROM quality_profile qp
  UNION ALL
  SELECT
    'source_profile',
    sp.population_source || ':' || sp.population_method,
    jsonb_build_object(
      'rows', sp.rows,
      'ppc_count', sp.ppc_count,
      'population_total', round(sp.population_total, 2)
    )::text,
    'INFO',
    'Canonical population by source/method'
  FROM source_profile sp
) checks
ORDER BY section, metric;
