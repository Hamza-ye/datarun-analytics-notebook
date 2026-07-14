-- Validation checks for analytics.mv_malaria_hf_period_facts.

WITH src AS (
  SELECT * FROM analytics.mv_malaria_post_pre_2023_wide
),
fact AS (
  SELECT * FROM analytics.mv_malaria_hf_period_facts
),
row_counts AS (
  SELECT
    (SELECT count(*) FROM src) AS src_rows,
    (SELECT count(*) FROM fact) AS fact_rows
),
dupes AS (
  SELECT count(*) AS duplicate_keys
  FROM (
    SELECT period_type, year, week, hf_code, count(*)
    FROM fact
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
    FROM src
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
    FROM fact
    GROUP BY year
  ) f
    ON f.year = s.year
),
population_coverage AS (
  SELECT
    year,
    count(*) AS fact_rows,
    count(*) FILTER (WHERE facility_has_population_surface) AS rows_with_population_surface,
    count(*) FILTER (WHERE has_hf_population_denominator) AS rows_with_population_denominator,
    count(*) FILTER (WHERE fact_population_quality_flag = 'OK') AS rows_population_ok,
    count(*) FILTER (WHERE fact_population_quality_flag = 'HF_HAS_SHARED_PPC_ALLOCATION') AS rows_shared_ppc,
    count(*) FILTER (WHERE fact_population_quality_flag = 'HF_HAS_MISSING_PPC_POPULATION') AS rows_missing_ppc_pop,
    count(*) FILTER (WHERE fact_population_quality_flag = 'NO_HF_POPULATION_SURFACE') AS rows_no_population_surface,
    count(*) FILTER (WHERE fact_population_quality_flag = 'SYNTHETIC_FACILITY') AS rows_synthetic_facility,
    sum(total_confirmed_cases) AS total_confirmed_cases,
    sum(total_confirmed_cases) FILTER (WHERE has_hf_population_denominator) AS confirmed_with_denominator
  FROM fact
  GROUP BY year
),
quality_profile AS (
  SELECT
    fact_population_quality_flag,
    count(*) AS rows,
    count(DISTINCT hf_code) AS hf_count,
    sum(total_confirmed_cases) AS total_confirmed_cases
  FROM fact
  GROUP BY fact_population_quality_flag
)
SELECT section, metric, actual, status, notes
FROM (
  SELECT
    'base' AS section,
    'row_count' AS metric,
    rc.fact_rows::text || ' / ' || rc.src_rows::text AS actual,
    CASE WHEN rc.fact_rows = rc.src_rows THEN 'PASS' ELSE 'FAIL' END AS status,
    'fact rows / source rows' AS notes
  FROM row_counts rc
  UNION ALL
  SELECT 'base', 'duplicate_keys', d.duplicate_keys::text,
    CASE WHEN d.duplicate_keys = 0 THEN 'PASS' ELSE 'FAIL' END,
    'Unique by period_type/year/week/hf_code'
  FROM dupes d
  UNION ALL
  SELECT
    'sum_parity',
    sp.year::text,
    jsonb_build_object(
      'pos_rdt_diff', sp.fact_pos_rdt - sp.src_pos_rdt,
      'pos_mic_diff', sp.fact_pos_mic - sp.src_pos_mic,
      'probable_cases_diff', sp.fact_probable_cases - sp.src_probable_cases,
      'total_addmision_diff', sp.fact_total_addmision - sp.src_total_addmision,
      'total_death_of_addmision_diff', sp.fact_total_death_of_addmision - sp.src_total_death_of_addmision
    )::text,
    CASE
      WHEN sp.fact_pos_rdt = sp.src_pos_rdt
        AND sp.fact_pos_mic = sp.src_pos_mic
        AND sp.fact_probable_cases = sp.src_probable_cases
        AND sp.fact_total_addmision = sp.src_total_addmision
        AND sp.fact_total_death_of_addmision = sp.src_total_death_of_addmision
      THEN 'PASS'
      ELSE 'FAIL'
    END,
    'Metric sum parity against mv_malaria_post_pre_2023_wide'
  FROM sum_parity sp
  UNION ALL
  SELECT
    'population_coverage',
    pc.year::text,
    jsonb_build_object(
      'fact_rows', pc.fact_rows,
      'rows_with_population_surface', pc.rows_with_population_surface,
      'rows_with_population_denominator', pc.rows_with_population_denominator,
      'rows_population_ok', pc.rows_population_ok,
      'rows_shared_ppc', pc.rows_shared_ppc,
      'rows_missing_ppc_pop', pc.rows_missing_ppc_pop,
      'rows_no_population_surface', pc.rows_no_population_surface,
      'rows_synthetic_facility', pc.rows_synthetic_facility,
      'total_confirmed_cases', pc.total_confirmed_cases,
      'confirmed_with_denominator', pc.confirmed_with_denominator
    )::text,
    'INFO',
    'Population denominator coverage by year'
  FROM population_coverage pc
  UNION ALL
  SELECT
    'quality_profile',
    qp.fact_population_quality_flag,
    jsonb_build_object(
      'rows', qp.rows,
      'hf_count', qp.hf_count,
      'total_confirmed_cases', qp.total_confirmed_cases
    )::text,
    'INFO',
    'Fact rows by population quality flag'
  FROM quality_profile qp
) checks
ORDER BY section, metric;
