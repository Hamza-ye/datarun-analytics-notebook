-- Validation checks for the canonical surveillance schema.

WITH checks AS (
  SELECT
    'base' AS section,
    'raw_row_count' AS metric,
    (SELECT count(*)::text FROM surveillance.population_villages_2026_raw) AS actual,
    CASE
      WHEN (SELECT count(*) FROM surveillance.population_villages_2026_raw) = 153725 THEN 'PASS'
      ELSE 'WARN'
    END AS status,
    'Customer CSV raw rows adopted into surveillance' AS notes
  UNION ALL
  SELECT
    'base',
    'population_village_year_rows',
    (SELECT count(*)::text FROM surveillance.population_village_year),
    CASE WHEN (SELECT count(*) FROM surveillance.population_village_year) = 755937 THEN 'PASS' ELSE 'WARN' END,
    'Expected from current 107,991 PPCs * 7 years'
  UNION ALL
  SELECT
    'base',
    'population_ppc_hf_year_rows',
    (SELECT count(*)::text FROM surveillance.population_ppc_hf_year),
    CASE WHEN (SELECT count(*) FROM surveillance.population_ppc_hf_year) = 759052 THEN 'PASS' ELSE 'WARN' END,
    'PPC-HF-year allocation rows'
  UNION ALL
  SELECT
    'base',
    'population_hf_year_rows',
    (SELECT count(*)::text FROM surveillance.population_hf_year),
    CASE WHEN (SELECT count(*) FROM surveillance.population_hf_year) = 91567 THEN 'PASS' ELSE 'WARN' END,
    'HF-year population rows'
  UNION ALL
  SELECT
    'base',
    'population_district_year_rows',
    (SELECT count(*)::text FROM surveillance.population_district_year),
    CASE WHEN (SELECT count(*) FROM surveillance.population_district_year) = 1610 THEN 'PASS' ELSE 'WARN' END,
    'District-year population rows'
  UNION ALL
  SELECT
    'base',
    'malaria_hf_period_fact_rows',
    (SELECT count(*)::text FROM surveillance.malaria_hf_period_fact),
    CASE
      WHEN (SELECT count(*) FROM surveillance.malaria_hf_period_fact) = (SELECT count(*) FROM analytics.mv_malaria_post_pre_2023_wide) THEN 'PASS'
      ELSE 'FAIL'
    END,
    'Fact rows vs current source-normalized malaria staging'
  UNION ALL
  SELECT
    'duplicates',
    'population_village_year',
    count(*)::text,
    CASE WHEN count(*) = 0 THEN 'PASS' ELSE 'FAIL' END,
    'Duplicate ppc_code/year rows'
  FROM (
    SELECT ppc_code, year
    FROM surveillance.population_village_year
    GROUP BY ppc_code, year
    HAVING count(*) > 1
  ) d
  UNION ALL
  SELECT
    'duplicates',
    'population_ppc_hf_year',
    count(*)::text,
    CASE WHEN count(*) = 0 THEN 'PASS' ELSE 'FAIL' END,
    'Duplicate ppc_code/hf_code/year rows'
  FROM (
    SELECT ppc_code, hf_code, year
    FROM surveillance.population_ppc_hf_year
    GROUP BY ppc_code, hf_code, year
    HAVING count(*) > 1
  ) d
  UNION ALL
  SELECT
    'duplicates',
    'population_hf_year',
    count(*)::text,
    CASE WHEN count(*) = 0 THEN 'PASS' ELSE 'FAIL' END,
    'Duplicate hf_code/year rows'
  FROM (
    SELECT hf_code, year
    FROM surveillance.population_hf_year
    GROUP BY hf_code, year
    HAVING count(*) > 1
  ) d
  UNION ALL
  SELECT
    'duplicates',
    'population_district_year',
    count(*)::text,
    CASE WHEN count(*) = 0 THEN 'PASS' ELSE 'FAIL' END,
    'Duplicate district_code/year rows'
  FROM (
    SELECT district_code_nmcp, year
    FROM surveillance.population_district_year
    GROUP BY district_code_nmcp, year
    HAVING count(*) > 1
  ) d
  UNION ALL
  SELECT
    'duplicates',
    'malaria_hf_period_fact',
    count(*)::text,
    CASE WHEN count(*) = 0 THEN 'PASS' ELSE 'FAIL' END,
    'Duplicate period_type/year/week/hf_code rows'
  FROM (
    SELECT period_type, year, week, hf_code
    FROM surveillance.malaria_hf_period_fact
    GROUP BY period_type, year, week, hf_code
    HAVING count(*) > 1
  ) d
),
sum_parity AS (
  SELECT
    COALESCE(s.year, f.year) AS year,
    COALESCE(s.pos_rdt, 0) AS src_pos_rdt,
    COALESCE(f.pos_rdt, 0) AS fact_pos_rdt,
    COALESCE(s.pos_mic, 0) AS src_pos_mic,
    COALESCE(f.pos_mic, 0) AS fact_pos_mic,
    COALESCE(s.probable_cases, 0) AS src_probable_cases,
    COALESCE(f.probable_cases, 0) AS fact_probable_cases,
    COALESCE(s.total_addmision, 0) AS src_total_addmision,
    COALESCE(f.total_addmision, 0) AS fact_total_addmision,
    COALESCE(s.total_death_of_addmision, 0) AS src_total_death_of_addmision,
    COALESCE(f.total_death_of_addmision, 0) AS fact_total_death_of_addmision
  FROM (
    SELECT
      year,
      sum(pos_rdt) AS pos_rdt,
      sum(pos_mic) AS pos_mic,
      sum(probable_cases) AS probable_cases,
      sum(total_addmision) AS total_addmision,
      sum(total_death_of_addmision) AS total_death_of_addmision
    FROM analytics.mv_malaria_post_pre_2023_wide
    GROUP BY year
  ) s
  FULL JOIN (
    SELECT
      year,
      sum(pos_rdt) AS pos_rdt,
      sum(pos_mic) AS pos_mic,
      sum(probable_cases) AS probable_cases,
      sum(total_addmision) AS total_addmision,
      sum(total_death_of_addmision) AS total_death_of_addmision
    FROM surveillance.malaria_hf_period_fact
    GROUP BY year
  ) f
    ON f.year = s.year
),
allocation_reconciliation AS (
  SELECT
    p.year,
    round(sum(p.allocated_population_value), 6) AS ppc_allocated,
    round(h.hf_total, 6) AS hf_total,
    round(d.district_total, 6) AS district_total
  FROM surveillance.population_ppc_hf_year p
  JOIN (
    SELECT year, sum(hf_population_year) AS hf_total
    FROM surveillance.population_hf_year
    GROUP BY year
  ) h
    ON h.year = p.year
  JOIN (
    SELECT year, sum(district_population_year) AS district_total
    FROM surveillance.population_district_year
    GROUP BY year
  ) d
    ON d.year = p.year
  GROUP BY p.year, h.hf_total, d.district_total
),
quality_profile AS (
  SELECT
    fact_population_quality_flag,
    count(*) AS rows,
    count(DISTINCT hf_code) AS hf_count,
    sum(total_confirmed_cases) AS total_confirmed_cases
  FROM surveillance.malaria_hf_period_fact
  GROUP BY fact_population_quality_flag
)
SELECT section, metric, actual, status, notes
FROM checks
UNION ALL
SELECT
  'sum_parity',
  year::text,
  jsonb_build_object(
    'pos_rdt_diff', fact_pos_rdt - src_pos_rdt,
    'pos_mic_diff', fact_pos_mic - src_pos_mic,
    'probable_cases_diff', fact_probable_cases - src_probable_cases,
    'total_addmision_diff', fact_total_addmision - src_total_addmision,
    'total_death_of_addmision_diff', fact_total_death_of_addmision - src_total_death_of_addmision
  )::text,
  CASE
    WHEN fact_pos_rdt = src_pos_rdt
      AND fact_pos_mic = src_pos_mic
      AND fact_probable_cases = src_probable_cases
      AND fact_total_addmision = src_total_addmision
      AND fact_total_death_of_addmision = src_total_death_of_addmision
    THEN 'PASS'
    ELSE 'FAIL'
  END,
  'Metric sum parity against analytics.mv_malaria_post_pre_2023_wide'
FROM sum_parity
UNION ALL
SELECT
  'allocation_reconciliation',
  year::text,
  jsonb_build_object(
    'ppc_allocated', ppc_allocated,
    'hf_total', hf_total,
    'district_total', district_total
  )::text,
  CASE WHEN ppc_allocated = hf_total AND hf_total = district_total THEN 'PASS' ELSE 'FAIL' END,
  'Population totals reconcile across PPC-HF, HF, and district layers'
FROM allocation_reconciliation
UNION ALL
SELECT
  'quality_profile',
  fact_population_quality_flag,
  jsonb_build_object(
    'rows', rows,
    'hf_count', hf_count,
    'total_confirmed_cases', total_confirmed_cases
  )::text,
  'INFO',
  'Malaria HF-period rows by population quality flag'
FROM quality_profile
ORDER BY section, metric;

