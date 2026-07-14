-- Build HF/year and district/year population layers from effective PPC/year population.
--
-- Policy:
-- - ppc_code/year is the denominator source of truth from mv_population_village_year_effective.
-- - PPCs linked to one resolved HF are assigned 100% to that HF.
-- - PPCs linked to multiple resolved HFs are split equally across distinct HFs and flagged.
-- - PPCs without usable population are carried into QA counts, but not denominator totals.

BEGIN;

DROP MATERIALIZED VIEW IF EXISTS analytics.mv_district_population_year;
DROP MATERIALIZED VIEW IF EXISTS analytics.mv_hf_population_year;
DROP MATERIALIZED VIEW IF EXISTS analytics.mv_ppc_hf_population_year;

CREATE MATERIALIZED VIEW analytics.mv_ppc_hf_population_year AS
WITH ppc_hf_pairs AS (
  SELECT
    c.ppc_code::text AS ppc_code,
    c.facility_code_resolved AS hf_code,
    bool_or(c.facility_match_ok) AS facility_match_ok,
    count(*) AS catchment_rows,
    min(c.district_code_nmcp::text) FILTER (WHERE c.district_code_nmcp IS NOT NULL) AS district_code_nmcp,
    min(c.district_name) FILTER (WHERE c.district_name IS NOT NULL) AS district_name,
    min(c.gov_name) FILTER (WHERE c.gov_name IS NOT NULL) AS gov_name
  FROM analytics.mv_hf_catchments_surface c
  WHERE c.ppc_code IS NOT NULL
    AND c.facility_code_resolved IS NOT NULL
  GROUP BY c.ppc_code::text, c.facility_code_resolved
),
ppc_hf_cardinality AS (
  SELECT
    ppc_code,
    count(*) AS hf_count_for_ppc,
    sum(catchment_rows) AS catchment_rows_for_ppc
  FROM ppc_hf_pairs
  GROUP BY ppc_code
),
allocated AS (
  SELECT
    p.ppc_code,
    p.hf_code,
    pop.year,
    p.district_code_nmcp,
    p.district_name,
    p.gov_name,
    p.facility_match_ok,
    p.catchment_rows,
    card.hf_count_for_ppc,
    card.catchment_rows_for_ppc,
    pop.population_value AS ppc_population_value,
    pop.population_source,
    pop.population_method,
    pop.quality_flag AS population_quality_flag,
    pop.use_in_denominator,
    CASE
      WHEN card.hf_count_for_ppc = 1 THEN 1::numeric
      ELSE 1::numeric / card.hf_count_for_ppc
    END AS allocation_weight,
    CASE
      WHEN card.hf_count_for_ppc = 1 THEN 'single_hf_ppc'
      ELSE 'equal_split_shared_ppc'
    END AS allocation_method
  FROM ppc_hf_pairs p
  JOIN ppc_hf_cardinality card
    ON card.ppc_code = p.ppc_code
  JOIN analytics.mv_population_village_year_effective pop
    ON pop.ppc_code = p.ppc_code
)
SELECT
  ppc_code,
  hf_code,
  year,
  district_code_nmcp,
  district_name,
  gov_name,
  facility_match_ok,
  catchment_rows,
  hf_count_for_ppc,
  catchment_rows_for_ppc,
  ppc_population_value,
  CASE
    WHEN use_in_denominator AND ppc_population_value > 0 THEN ppc_population_value * allocation_weight
    ELSE NULL
  END AS allocated_population_value,
  allocation_weight,
  allocation_method,
  population_source,
  population_method,
  population_quality_flag,
  use_in_denominator,
  now() AS built_at
FROM allocated
WITH DATA;

CREATE UNIQUE INDEX mv_ppc_hf_population_year_pk
  ON analytics.mv_ppc_hf_population_year (ppc_code, hf_code, year);

CREATE INDEX mv_ppc_hf_population_year_hf_year_idx
  ON analytics.mv_ppc_hf_population_year (hf_code, year);

CREATE INDEX mv_ppc_hf_population_year_quality_idx
  ON analytics.mv_ppc_hf_population_year (allocation_method, population_quality_flag, use_in_denominator);

CREATE MATERIALIZED VIEW analytics.mv_hf_population_year AS
SELECT
  hf_code,
  year,
  min(district_code_nmcp) FILTER (WHERE district_code_nmcp IS NOT NULL) AS district_code_nmcp,
  min(district_name) FILTER (WHERE district_name IS NOT NULL) AS district_name,
  min(gov_name) FILTER (WHERE gov_name IS NOT NULL) AS gov_name,
  count(*) AS ppc_hf_rows,
  count(DISTINCT ppc_code) AS ppc_count,
  count(DISTINCT ppc_code) FILTER (WHERE use_in_denominator) AS ppc_with_population_count,
  count(DISTINCT ppc_code) FILTER (WHERE NOT use_in_denominator) AS ppc_without_population_count,
  count(DISTINCT ppc_code) FILTER (WHERE allocation_method = 'equal_split_shared_ppc') AS shared_ppc_count,
  sum(catchment_rows) AS catchment_pair_rows,
  sum(allocated_population_value) AS hf_population_year,
  count(*) FILTER (WHERE population_quality_flag = 'CSV_CLEAN_SINGLE_PPC') AS csv_clean_ppc_rows,
  count(*) FILTER (WHERE population_quality_flag = 'CSV_DUPLICATE_PPC_AGGREGATED') AS csv_duplicate_ppc_rows,
  count(*) FILTER (WHERE population_quality_flag LIKE 'FALLBACK_%') AS fallback_ppc_rows,
  bool_or(allocation_method = 'equal_split_shared_ppc') AS has_shared_ppc_allocation,
  bool_or(NOT use_in_denominator) AS has_missing_population,
  CASE
    WHEN bool_or(NOT use_in_denominator) THEN 'HAS_MISSING_PPC_POPULATION'
    WHEN bool_or(allocation_method = 'equal_split_shared_ppc') THEN 'HAS_SHARED_PPC_ALLOCATION'
    ELSE 'OK'
  END AS population_quality_flag,
  now() AS built_at
FROM analytics.mv_ppc_hf_population_year
GROUP BY hf_code, year
WITH DATA;

CREATE UNIQUE INDEX mv_hf_population_year_pk
  ON analytics.mv_hf_population_year (hf_code, year);

CREATE INDEX mv_hf_population_year_district_idx
  ON analytics.mv_hf_population_year (district_code_nmcp, year);

CREATE INDEX mv_hf_population_year_quality_idx
  ON analytics.mv_hf_population_year (population_quality_flag);

CREATE MATERIALIZED VIEW analytics.mv_district_population_year AS
SELECT
  district_code_nmcp,
  year,
  min(district_name) FILTER (WHERE district_name IS NOT NULL) AS district_name,
  min(gov_name) FILTER (WHERE gov_name IS NOT NULL) AS gov_name,
  count(*) AS hf_rows,
  count(DISTINCT hf_code) AS hf_count,
  count(DISTINCT hf_code) FILTER (WHERE hf_population_year IS NOT NULL AND hf_population_year > 0) AS hf_with_population_count,
  count(DISTINCT hf_code) FILTER (WHERE hf_population_year IS NULL OR hf_population_year <= 0) AS hf_without_population_count,
  sum(ppc_count) AS ppc_hf_memberships,
  sum(ppc_with_population_count) AS ppc_hf_memberships_with_population,
  sum(ppc_without_population_count) AS ppc_hf_memberships_without_population,
  sum(shared_ppc_count) AS shared_ppc_hf_memberships,
  sum(hf_population_year) AS district_population_year,
  bool_or(has_shared_ppc_allocation) AS has_shared_ppc_allocation,
  bool_or(has_missing_population) AS has_missing_population,
  CASE
    WHEN bool_or(has_missing_population) THEN 'HAS_MISSING_HF_POPULATION'
    WHEN bool_or(has_shared_ppc_allocation) THEN 'HAS_SHARED_PPC_ALLOCATION'
    ELSE 'OK'
  END AS population_quality_flag,
  now() AS built_at
FROM analytics.mv_hf_population_year
GROUP BY district_code_nmcp, year
WITH DATA;

CREATE UNIQUE INDEX mv_district_population_year_pk
  ON analytics.mv_district_population_year (district_code_nmcp, year);

CREATE INDEX mv_district_population_year_quality_idx
  ON analytics.mv_district_population_year (population_quality_flag);

COMMIT;
