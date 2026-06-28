-- Validation checks for allocated HF/year and district/year population layers.

WITH ppc_effective AS (
  SELECT
    year,
    count(*) AS ppc_rows,
    count(*) FILTER (WHERE use_in_denominator) AS usable_ppc_rows,
    sum(population_value) FILTER (WHERE use_in_denominator) AS ppc_population_total
  FROM analytics.mv_population_village_year_effective
  GROUP BY year
),
ppc_in_surface AS (
  SELECT DISTINCT ppc_code::text AS ppc_code
  FROM analytics.mv_hf_catchments_surface
  WHERE ppc_code IS NOT NULL
),
effective_in_surface AS (
  SELECT
    e.year,
    count(*) AS ppc_rows_in_surface,
    count(*) FILTER (WHERE e.use_in_denominator) AS usable_ppc_rows_in_surface,
    sum(e.population_value) FILTER (WHERE e.use_in_denominator) AS ppc_population_in_surface_total
  FROM analytics.mv_population_village_year_effective e
  JOIN ppc_in_surface s
    ON s.ppc_code = e.ppc_code
  GROUP BY e.year
),
allocated AS (
  SELECT
    year,
    count(*) AS ppc_hf_year_rows,
    count(*) FILTER (WHERE allocation_method = 'equal_split_shared_ppc') AS shared_ppc_hf_year_rows,
    count(DISTINCT ppc_code) FILTER (WHERE allocation_method = 'equal_split_shared_ppc') AS shared_ppc_count,
    sum(allocated_population_value) AS allocated_population_total,
    sum(ppc_population_value * allocation_weight) FILTER (WHERE use_in_denominator) AS weighted_population_total
  FROM analytics.mv_ppc_hf_population_year
  GROUP BY year
),
hf AS (
  SELECT
    year,
    count(*) AS hf_year_rows,
    count(DISTINCT hf_code) AS hf_count,
    count(*) FILTER (WHERE hf_population_year IS NOT NULL AND hf_population_year > 0) AS hf_with_population_rows,
    count(*) FILTER (WHERE has_shared_ppc_allocation) AS hf_with_shared_ppc_rows,
    count(*) FILTER (WHERE has_missing_population) AS hf_with_missing_population_rows,
    sum(hf_population_year) AS hf_population_total
  FROM analytics.mv_hf_population_year
  GROUP BY year
),
district AS (
  SELECT
    year,
    count(*) AS district_year_rows,
    count(DISTINCT district_code_nmcp) AS district_count,
    count(*) FILTER (WHERE district_population_year IS NOT NULL AND district_population_year > 0) AS districts_with_population_rows,
    count(*) FILTER (WHERE has_shared_ppc_allocation) AS districts_with_shared_ppc_rows,
    count(*) FILTER (WHERE has_missing_population) AS districts_with_missing_population_rows,
    sum(district_population_year) AS district_population_total
  FROM analytics.mv_district_population_year
  GROUP BY year
),
dupes AS (
  SELECT
    (SELECT count(*) FROM (
      SELECT ppc_code, hf_code, year, count(*)
      FROM analytics.mv_ppc_hf_population_year
      GROUP BY ppc_code, hf_code, year
      HAVING count(*) > 1
    ) d) AS ppc_hf_duplicate_keys,
    (SELECT count(*) FROM (
      SELECT hf_code, year, count(*)
      FROM analytics.mv_hf_population_year
      GROUP BY hf_code, year
      HAVING count(*) > 1
    ) d) AS hf_duplicate_keys,
    (SELECT count(*) FROM (
      SELECT district_code_nmcp, year, count(*)
      FROM analytics.mv_district_population_year
      GROUP BY district_code_nmcp, year
      HAVING count(*) > 1
    ) d) AS district_duplicate_keys
),
year_reconcile AS (
  SELECT
    a.year,
    e.ppc_population_in_surface_total,
    a.allocated_population_total,
    h.hf_population_total,
    d.district_population_total,
    abs(a.allocated_population_total - e.ppc_population_in_surface_total) AS allocated_vs_ppc_abs_diff,
    abs(h.hf_population_total - a.allocated_population_total) AS hf_vs_allocated_abs_diff,
    abs(d.district_population_total - h.hf_population_total) AS district_vs_hf_abs_diff,
    e.ppc_rows_in_surface,
    e.usable_ppc_rows_in_surface,
    a.ppc_hf_year_rows,
    a.shared_ppc_hf_year_rows,
    a.shared_ppc_count,
    h.hf_year_rows,
    h.hf_with_population_rows,
    h.hf_with_shared_ppc_rows,
    h.hf_with_missing_population_rows,
    d.district_year_rows,
    d.districts_with_population_rows,
    d.districts_with_shared_ppc_rows,
    d.districts_with_missing_population_rows
  FROM allocated a
  JOIN effective_in_surface e
    ON e.year = a.year
  JOIN hf h
    ON h.year = a.year
  JOIN district d
    ON d.year = a.year
)
SELECT section, metric, actual, status, notes
FROM (
  SELECT
    'base' AS section,
    'ppc_hf_duplicate_keys' AS metric,
    ppc_hf_duplicate_keys::text AS actual,
    CASE WHEN ppc_hf_duplicate_keys = 0 THEN 'PASS' ELSE 'FAIL' END AS status,
    'Unique by ppc_code/hf_code/year' AS notes
  FROM dupes
  UNION ALL
  SELECT 'base', 'hf_duplicate_keys', hf_duplicate_keys::text,
    CASE WHEN hf_duplicate_keys = 0 THEN 'PASS' ELSE 'FAIL' END,
    'Unique by hf_code/year'
  FROM dupes
  UNION ALL
  SELECT 'base', 'district_duplicate_keys', district_duplicate_keys::text,
    CASE WHEN district_duplicate_keys = 0 THEN 'PASS' ELSE 'FAIL' END,
    'Unique by district_code_nmcp/year'
  FROM dupes
  UNION ALL
  SELECT
    'year_reconcile',
    yr.year::text,
    jsonb_build_object(
      'ppc_population_in_surface_total', round(yr.ppc_population_in_surface_total, 2),
      'allocated_population_total', round(yr.allocated_population_total, 2),
      'hf_population_total', round(yr.hf_population_total, 2),
      'district_population_total', round(yr.district_population_total, 2),
      'allocated_vs_ppc_abs_diff', round(yr.allocated_vs_ppc_abs_diff, 6),
      'hf_vs_allocated_abs_diff', round(yr.hf_vs_allocated_abs_diff, 6),
      'district_vs_hf_abs_diff', round(yr.district_vs_hf_abs_diff, 6),
      'ppc_rows_in_surface', yr.ppc_rows_in_surface,
      'usable_ppc_rows_in_surface', yr.usable_ppc_rows_in_surface,
      'ppc_hf_year_rows', yr.ppc_hf_year_rows,
      'shared_ppc_hf_year_rows', yr.shared_ppc_hf_year_rows,
      'shared_ppc_count', yr.shared_ppc_count,
      'hf_year_rows', yr.hf_year_rows,
      'hf_with_population_rows', yr.hf_with_population_rows,
      'hf_with_shared_ppc_rows', yr.hf_with_shared_ppc_rows,
      'hf_with_missing_population_rows', yr.hf_with_missing_population_rows,
      'district_year_rows', yr.district_year_rows,
      'districts_with_population_rows', yr.districts_with_population_rows,
      'districts_with_shared_ppc_rows', yr.districts_with_shared_ppc_rows,
      'districts_with_missing_population_rows', yr.districts_with_missing_population_rows
    )::text,
    CASE
      WHEN yr.allocated_vs_ppc_abs_diff < 0.01
        AND yr.hf_vs_allocated_abs_diff < 0.01
        AND yr.district_vs_hf_abs_diff < 0.01
      THEN 'PASS'
      ELSE 'WARN'
    END,
    'Allocated PPC totals should reconcile to HF and district totals by year'
  FROM year_reconcile yr
) checks
ORDER BY section, metric;
