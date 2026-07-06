-- HISTORICAL/RETIRED BOOTSTRAP SQL.
--
-- Do not run this as an active malaria surveillance refresh. It can recreate
-- older analytics materialized views with pre-contract geography fallback and
-- naming behavior. Current rebuilds live under scripts/surveillance/.
--
-- Analytics surface for Superset:
-- 1) facility-level catchment enrichment (population + match metadata)
-- 2) malaria fact enriched with population/context
-- 3) period-level quantiles for robust dashboard distributions
--
-- Historical note: this file originally created production objects intended for
-- BI usage. It is no longer the active production path.

BEGIN;

DROP MATERIALIZED VIEW IF EXISTS analytics.mv_hf_facility_surface;
DROP MATERIALIZED VIEW IF EXISTS analytics.mv_malaria_case_facts_enriched;
DROP MATERIALIZED VIEW IF EXISTS analytics.mv_malaria_case_quantiles;

-- 1) Facility/catchment enrichment
--    deterministic facility key: facility_code_resolved from dims.hf catchments surface
CREATE MATERIALIZED VIEW analytics.mv_hf_facility_surface AS
WITH facility_catchment AS (
  SELECT
    c.catchment_id,
    c.facility_code_resolved,
    c.facility_code_source,
    c.facility_match_ok,
    c.facility_name,
    c.facility_type,
    c.facility_owner,
    c.district_code_nmcp,
    c.district_name,
    c.gov_name,
    c.urban_rural_id,
    c.urban_rural_name,
    c.ppc_code,
    c.location_pop2004,
    c.location_pop2022
  FROM analytics.mv_hf_catchments_surface c
),
ppc_population AS (
  SELECT
    facility_code_resolved,
    ppc_code,
    MAX(location_pop2004) AS village_pop2004,
    MAX(location_pop2022) AS village_pop2022
  FROM facility_catchment
  WHERE ppc_code IS NOT NULL
  GROUP BY facility_code_resolved, ppc_code
),
facility_base AS (
  SELECT
    fc.facility_code_resolved,
    COUNT(*) AS catchment_count,
    COUNT(*) FILTER (WHERE fc.facility_match_ok) AS catchment_match_count,
    COUNT(*) FILTER (WHERE NOT fc.facility_match_ok) AS catchment_unresolved_count,
    MIN(fc.facility_code_source) AS facility_code_source,
    MIN(fc.facility_name) AS facility_name,
    MIN(fc.facility_type) AS facility_type,
    MIN(fc.facility_owner) AS facility_owner,
    COUNT(DISTINCT fc.district_code_nmcp) FILTER (WHERE fc.district_code_nmcp IS NOT NULL) AS facility_district_value_count,
    MIN(fc.district_code_nmcp) FILTER (WHERE fc.district_code_nmcp IS NOT NULL) AS district_code_nmcp,
    MIN(fc.district_name) FILTER (WHERE fc.district_name IS NOT NULL) AS district_name,
    MIN(fc.gov_name) FILTER (WHERE fc.gov_name IS NOT NULL) AS gov_name,
    MIN(fc.urban_rural_name) FILTER (WHERE fc.urban_rural_name IS NOT NULL) AS urban_rural_name,
    COUNT(DISTINCT fc.urban_rural_id) FILTER (WHERE fc.urban_rural_id IS NOT NULL) AS urban_rural_id_count
  FROM facility_catchment fc
  GROUP BY fc.facility_code_resolved
),
facility_population AS (
  SELECT
    pp.facility_code_resolved,
    SUM(pp.village_pop2004) FILTER (WHERE pp.village_pop2004 IS NOT NULL) AS facility_pop2004,
    SUM(pp.village_pop2022) FILTER (WHERE pp.village_pop2022 IS NOT NULL) AS facility_pop2022,
    CASE
      WHEN SUM(pp.village_pop2004) FILTER (WHERE pp.village_pop2004 IS NOT NULL) IS NOT NULL
        AND SUM(pp.village_pop2022) FILTER (WHERE pp.village_pop2022 IS NOT NULL) IS NOT NULL
        AND SUM(pp.village_pop2004) FILTER (WHERE pp.village_pop2004 IS NOT NULL) > 0
      THEN
        SUM(pp.village_pop2022) FILTER (WHERE pp.village_pop2022 IS NOT NULL)::numeric /
        NULLIF(SUM(pp.village_pop2004) FILTER (WHERE pp.village_pop2004 IS NOT NULL), 0)
      ELSE NULL
    END AS facility_pop_2004_to_2022_growth_ratio,
    COUNT(*) FILTER (WHERE pp.village_pop2022 IS NOT NULL) AS villages_with_pop2022_count,
    COUNT(*) FILTER (WHERE pp.village_pop2004 IS NOT NULL) AS villages_with_pop2004_count
  FROM ppc_population pp
  GROUP BY pp.facility_code_resolved
)
SELECT
  fb.facility_code_resolved,
  fb.facility_code_source,
  (fb.facility_district_value_count = 1) AS district_source_is_single,
  fb.district_code_nmcp,
  fb.district_name,
  fb.gov_name,
  fb.facility_name,
  fb.facility_type,
  fb.facility_owner,
  fb.catchment_count,
  fb.catchment_match_count,
  fb.catchment_unresolved_count,
  fb.urban_rural_name,
  fb.urban_rural_id_count,
  fp.facility_pop2004,
  fp.facility_pop2022,
  fp.facility_pop_2004_to_2022_growth_ratio,
  fp.villages_with_pop2022_count,
  fp.villages_with_pop2004_count,
  CASE
    WHEN fb.catchment_count > 0 THEN fb.catchment_unresolved_count::numeric / fb.catchment_count
    ELSE NULL
  END AS unresolved_rate
FROM facility_base fb
LEFT JOIN facility_population fp
  ON fp.facility_code_resolved = fb.facility_code_resolved
WITH DATA;

CREATE UNIQUE INDEX mv_hf_facility_surface_pkey
  ON analytics.mv_hf_facility_surface (facility_code_resolved);

CREATE INDEX mv_hf_facility_surface_district
  ON analytics.mv_hf_facility_surface (district_code_nmcp);

CREATE INDEX mv_hf_facility_surface_match
  ON analytics.mv_hf_facility_surface (district_source_is_single);

-- 2) Enriched malaria fact with catchment context + standard KPI rates
CREATE MATERIALIZED VIEW analytics.mv_malaria_case_facts_enriched AS
WITH malaria_base AS (
  SELECT
    m.year,
    m.period_type,
    m.week,
    m.period_start_date,
    m.nmcp_unit_name,
    m.district_code AS district_code_raw,
    m.gov_name,
    m.district_name AS district_name_raw,
    m.hf_code,
    m.hf_name,
    m.hf_type,
    m.hf_owner,
    m.hf_code_eidews,
    m.hf_code_mapped,
    m.pos_rdt,
    m.pos_mic,
    m.probable_cases,
    m.total_addmision,
    m.total_death_of_addmision,
    m.total_caes,
    m.mls5_rpt_tt,
    m.mls5_rpt_pos,
    m.mls5_mic_tt,
    m.mls5_mic_pos,
    m.mgt5_rpt_tt,
    m.mgt5_rpt_pos,
    m.mgt5_mic_tt,
    m.mgt5_mic_pos,
    m.fls5_rpt_tt,
    m.fls5_rpt_pos,
    m.fls5_mic_tt,
    m.fls5_mic_pos,
    m.fgt5_rpt_tt,
    m.fgt5_rpt_pos,
    m.fgt5_mic_tt,
    m.fgt5_mic_pos,
    m.tf_rpt_tt,
    m.tf_rpt_pos,
    m.tf_mic_tt,
    m.tf_mic_pos,
    m.pf_rpt_tt,
    m.pf_rpt_pos,
    m.pf_mic_tt,
    m.pf_mic_pos
  FROM analytics.mv_malaria_post_pre_2023_wide m
),
typed AS (
  SELECT
    b.*,
    f.facility_name AS facility_name_surface,
    f.facility_type AS facility_type_surface,
    f.facility_owner AS facility_owner_surface,
    f.district_code_nmcp AS facility_district_code_nmcp,
    f.district_name AS facility_district_name,
    f.gov_name AS facility_gov_name,
    f.facility_pop2004,
    f.facility_pop2022,
    f.facility_pop_2004_to_2022_growth_ratio,
    CASE
      WHEN b.year IS NULL THEN NULL
      WHEN f.facility_pop2004 IS NOT NULL
        AND f.facility_pop_2004_to_2022_growth_ratio IS NOT NULL
        AND b.year::numeric BETWEEN 2004 AND 2022
      THEN ROUND(
        f.facility_pop2004::numeric *
        POWER(f.facility_pop_2004_to_2022_growth_ratio, (b.year - 2004)::numeric / 18.0),
        2
      )
      WHEN b.year < 2004 AND f.facility_pop2004 IS NOT NULL THEN f.facility_pop2004
      WHEN b.year > 2022 AND f.facility_pop2022 IS NOT NULL THEN f.facility_pop2022
      WHEN f.facility_pop2022 IS NOT NULL THEN f.facility_pop2022
      WHEN f.facility_pop2004 IS NOT NULL THEN f.facility_pop2004
      ELSE NULL
    END AS facility_pop_year,
    CASE
      WHEN b.year IS NULL THEN NULL
      WHEN f.facility_pop2004 IS NOT NULL
        AND f.facility_pop_2004_to_2022_growth_ratio IS NOT NULL
        AND b.year::numeric BETWEEN 2004 AND 2022
      THEN 'cagr_2004_2022'
      WHEN b.year < 2004 AND f.facility_pop2004 IS NOT NULL THEN 'clamped_to_2004'
      WHEN b.year > 2022 AND f.facility_pop2022 IS NOT NULL THEN 'clamped_to_2022'
      WHEN f.facility_pop2022 IS NOT NULL THEN 'anchor_2022'
      WHEN f.facility_pop2004 IS NOT NULL THEN 'anchor_2004'
      ELSE NULL
    END AS facility_pop_year_method,
    f.catchment_count,
    f.catchment_unresolved_count,
    f.catchment_match_count,
    f.unresolved_rate,
    f.district_source_is_single,
    CASE
      WHEN b.hf_code LIKE 'UNRESOLVED\_%' THEN true
      ELSE false
    END AS facility_is_synthetic,
    CASE
      WHEN b.hf_code IS NOT NULL
        AND f.facility_code_resolved IS NOT NULL
      THEN true
      ELSE false
    END AS facility_has_catchment_surface
  FROM malaria_base b
  LEFT JOIN analytics.mv_hf_facility_surface f
    ON f.facility_code_resolved = b.hf_code
),
rates AS (
  SELECT
    t.*,
    (COALESCE(t.mls5_rpt_tt, 0) + COALESCE(t.mgt5_rpt_tt, 0) + COALESCE(t.fls5_rpt_tt, 0) + COALESCE(t.fgt5_rpt_tt, 0) + COALESCE(t.tf_rpt_tt, 0) + COALESCE(t.pf_rpt_tt, 0)) AS rdt_examined_total,
    (COALESCE(t.mls5_mic_tt, 0) + COALESCE(t.mgt5_mic_tt, 0) + COALESCE(t.fls5_mic_tt, 0) + COALESCE(t.fgt5_mic_tt, 0) + COALESCE(t.tf_mic_tt, 0) + COALESCE(t.pf_mic_tt, 0)) AS mic_examined_total,
    (COALESCE(t.mls5_rpt_pos, 0) + COALESCE(t.mgt5_rpt_pos, 0) + COALESCE(t.fls5_rpt_pos, 0) + COALESCE(t.fgt5_rpt_pos, 0) + COALESCE(t.tf_rpt_pos, 0) + COALESCE(t.pf_rpt_pos, 0)) AS rdt_positive_total,
    (COALESCE(t.mls5_mic_pos, 0) + COALESCE(t.mgt5_mic_pos, 0) + COALESCE(t.fls5_mic_pos, 0) + COALESCE(t.fgt5_mic_pos, 0) + COALESCE(t.tf_mic_pos, 0) + COALESCE(t.pf_mic_pos, 0)) AS mic_positive_total,
    (COALESCE(t.pos_rdt, 0) + COALESCE(t.pos_mic, 0)) AS total_parasite_confirmed_approx,
    CASE
      WHEN (COALESCE(t.mls5_rpt_tt, 0) + COALESCE(t.mgt5_rpt_tt, 0) + COALESCE(t.fls5_rpt_tt, 0) + COALESCE(t.fgt5_rpt_tt, 0) + COALESCE(t.tf_rpt_tt, 0) + COALESCE(t.pf_rpt_tt, 0)) > 0
      THEN (COALESCE(t.pos_rdt, 0)::numeric / NULLIF((COALESCE(t.mls5_rpt_tt, 0) + COALESCE(t.mgt5_rpt_tt, 0) + COALESCE(t.fls5_rpt_tt, 0) + COALESCE(t.fgt5_rpt_tt, 0) + COALESCE(t.tf_rpt_tt, 0) + COALESCE(t.pf_rpt_tt, 0)), 0))
      ELSE NULL
    END AS rdt_positivity_ratio,
    CASE
      WHEN (COALESCE(t.mls5_mic_tt, 0) + COALESCE(t.mgt5_mic_tt, 0) + COALESCE(t.fls5_mic_tt, 0) + COALESCE(t.fgt5_mic_tt, 0) + COALESCE(t.tf_mic_tt, 0) + COALESCE(t.pf_mic_tt, 0)) > 0
      THEN (COALESCE(t.pos_mic, 0)::numeric / NULLIF((COALESCE(t.mls5_mic_tt, 0) + COALESCE(t.mgt5_mic_tt, 0) + COALESCE(t.fls5_mic_tt, 0) + COALESCE(t.fgt5_mic_tt, 0) + COALESCE(t.tf_mic_tt, 0) + COALESCE(t.pf_mic_tt, 0)), 0))
      ELSE NULL
    END AS mic_positivity_ratio,
    CASE
      WHEN COALESCE(t.total_addmision, 0) > 0
      THEN (COALESCE(t.total_death_of_addmision, 0)::numeric / NULLIF(t.total_addmision, 0))
      ELSE NULL
    END AS case_fatality_ratio,
    CASE
      WHEN t.facility_pop_year IS NOT NULL AND t.facility_pop_year > 0
      THEN (COALESCE(t.pos_rdt, 0)::numeric / t.facility_pop_year) * 100000
      ELSE NULL
    END AS pos_rdt_per_100k_pop_year,
    CASE
      WHEN t.facility_pop_year IS NOT NULL AND t.facility_pop_year > 0
      THEN (COALESCE(t.pos_rdt, 0)::numeric / t.facility_pop_year)
      ELSE NULL
    END AS pos_rdt_per_capita,
    CASE
      WHEN t.facility_pop2022 IS NOT NULL AND t.facility_pop2022 > 0
      THEN (COALESCE(t.pos_rdt, 0)::numeric / t.facility_pop2022) * 100000
      ELSE NULL
    END AS pos_rdt_per_100k_pop_2022,
    CASE
      WHEN t.facility_pop_year IS NOT NULL AND t.facility_pop_year > 0
      THEN (COALESCE(t.total_addmision, 0)::numeric / t.facility_pop_year) * 100000
      ELSE NULL
    END AS admissions_per_100k_pop_year,
    CASE
      WHEN t.facility_pop_year IS NOT NULL AND t.facility_pop_year > 0
      THEN (COALESCE(t.total_addmision, 0)::numeric / t.facility_pop_year)
      ELSE NULL
    END AS admissions_per_capita,
    CASE
      WHEN t.facility_pop2022 IS NOT NULL AND t.facility_pop2022 > 0
      THEN (COALESCE(t.total_addmision, 0)::numeric / t.facility_pop2022) * 100000
      ELSE NULL
    END AS admissions_per_100k_pop_2022,
    CASE
      WHEN t.facility_pop_year IS NOT NULL AND t.facility_pop_year > 0
      THEN (COALESCE(t.total_death_of_addmision, 0)::numeric / t.facility_pop_year) * 100000
      ELSE NULL
    END AS deaths_per_100k_pop_year,
    CASE
      WHEN t.facility_pop_year IS NOT NULL AND t.facility_pop_year > 0
      THEN (COALESCE(t.total_death_of_addmision, 0)::numeric / t.facility_pop_year)
      ELSE NULL
    END AS deaths_per_capita,
    CASE
      WHEN t.facility_pop2022 IS NOT NULL AND t.facility_pop2022 > 0
      THEN (COALESCE(t.total_death_of_addmision, 0)::numeric / t.facility_pop2022) * 100000
      ELSE NULL
    END AS deaths_per_100k_pop_2022,
    CASE
      WHEN t.facility_district_code_nmcp IS NOT NULL
        AND t.facility_district_code_nmcp <> t.district_code_raw
      THEN true
      ELSE false
    END AS district_code_mismatch
  FROM typed t
)
SELECT
  year,
  period_type,
  week,
  period_start_date,
  COALESCE(facility_district_code_nmcp, district_code_raw) AS district_code_nmcp,
  COALESCE(facility_gov_name, gov_name) AS gov_name,
  COALESCE(facility_district_name, district_name_raw) AS district_name,
  hf_code,
  COALESCE(facility_name_surface, hf_name) AS facility_name,
  COALESCE(facility_type_surface, hf_type) AS facility_type,
  COALESCE(facility_owner_surface, hf_owner) AS facility_owner,
  hf_code_eidews,
  hf_code_mapped,
  pos_rdt,
  pos_mic,
  probable_cases,
  total_addmision,
  total_death_of_addmision,
  total_caes,
  mls5_rpt_tt,
  mls5_rpt_pos,
  mls5_mic_tt,
  mls5_mic_pos,
  mgt5_rpt_tt,
  mgt5_rpt_pos,
  mgt5_mic_tt,
  mgt5_mic_pos,
  fls5_rpt_tt,
  fls5_rpt_pos,
  fls5_mic_tt,
  fls5_mic_pos,
  fgt5_rpt_tt,
  fgt5_rpt_pos,
  fgt5_mic_tt,
  fgt5_mic_pos,
  tf_rpt_tt,
  tf_rpt_pos,
  tf_mic_tt,
  tf_mic_pos,
  pf_rpt_tt,
  pf_rpt_pos,
  pf_mic_tt,
  pf_mic_pos,
  rdt_examined_total,
  mic_examined_total,
  rdt_positive_total,
  mic_positive_total,
  total_parasite_confirmed_approx,
  rdt_positivity_ratio,
  mic_positivity_ratio,
  case_fatality_ratio,
  pos_rdt_per_100k_pop_year,
  pos_rdt_per_100k_pop_2022,
  admissions_per_100k_pop_year,
  admissions_per_100k_pop_2022,
  deaths_per_100k_pop_year,
  deaths_per_100k_pop_2022,
  facility_pop2004,
  facility_pop2022,
  facility_pop_2004_to_2022_growth_ratio,
  facility_pop_year,
  facility_pop_year_method,
  catchment_count,
  catchment_match_count,
  catchment_unresolved_count,
  unresolved_rate,
  district_source_is_single,
  facility_has_catchment_surface,
  facility_is_synthetic,
  district_code_mismatch,
  COALESCE(facility_district_code_nmcp, district_code_raw) IS NULL AS missing_district_code_nmcp
FROM rates;

CREATE UNIQUE INDEX mv_malaria_case_facts_enriched_pk
  ON analytics.mv_malaria_case_facts_enriched (period_type, year, week, hf_code);

CREATE INDEX mv_malaria_case_facts_enriched_district
  ON analytics.mv_malaria_case_facts_enriched (district_code_nmcp, period_start_date);

CREATE INDEX mv_malaria_case_facts_enriched_hf
  ON analytics.mv_malaria_case_facts_enriched (hf_code);

CREATE INDEX mv_malaria_case_facts_enriched_flags
  ON analytics.mv_malaria_case_facts_enriched (facility_is_synthetic, facility_has_catchment_surface);

-- 3) Distribution layer for median / quartiles
CREATE MATERIALIZED VIEW analytics.mv_malaria_case_quantiles AS
WITH scope_all AS (
  SELECT
    'all_rows'::text AS facility_scope,
    m.*
  FROM analytics.mv_malaria_case_facts_enriched m
),
scope_matched AS (
  SELECT
    'matched_facilities_only'::text AS facility_scope,
    m.*
  FROM analytics.mv_malaria_case_facts_enriched m
  WHERE NOT m.facility_is_synthetic
),
scoped AS (
  SELECT * FROM scope_all
  UNION ALL
  SELECT * FROM scope_matched
)
SELECT
  facility_scope,
  year,
  period_type,
  week,
  district_code_nmcp,
  district_name,
  COUNT(*) AS facility_rows,
  COUNT(*) FILTER (WHERE facility_pop_year IS NOT NULL) AS facility_rows_with_pop,
  COUNT(*) FILTER (WHERE facility_has_catchment_surface) AS rows_with_catchment_surface,
  PERCENTILE_CONT(0.25) WITHIN GROUP (ORDER BY COALESCE(pos_rdt, 0)::numeric) AS pos_rdt_q1,
  PERCENTILE_CONT(0.50) WITHIN GROUP (ORDER BY COALESCE(pos_rdt, 0)::numeric) AS pos_rdt_q2_median,
  PERCENTILE_CONT(0.75) WITHIN GROUP (ORDER BY COALESCE(pos_rdt, 0)::numeric) AS pos_rdt_q3,
  PERCENTILE_CONT(0.25) WITHIN GROUP (ORDER BY COALESCE(pos_mic, 0)::numeric) AS pos_mic_q1,
  PERCENTILE_CONT(0.50) WITHIN GROUP (ORDER BY COALESCE(pos_mic, 0)::numeric) AS pos_mic_q2_median,
  PERCENTILE_CONT(0.75) WITHIN GROUP (ORDER BY COALESCE(pos_mic, 0)::numeric) AS pos_mic_q3,
  PERCENTILE_CONT(0.25) WITHIN GROUP (ORDER BY COALESCE(total_addmision, 0)::numeric) AS admissions_q1,
  PERCENTILE_CONT(0.50) WITHIN GROUP (ORDER BY COALESCE(total_addmision, 0)::numeric) AS admissions_q2_median,
  PERCENTILE_CONT(0.75) WITHIN GROUP (ORDER BY COALESCE(total_addmision, 0)::numeric) AS admissions_q3
FROM scoped
GROUP BY facility_scope, year, period_type, week, district_code_nmcp, district_name
WITH DATA;

CREATE INDEX mv_malaria_case_quantiles_lookup
  ON analytics.mv_malaria_case_quantiles (facility_scope, year, period_type, week, district_code_nmcp);

COMMIT;
