-- Canonical malaria HF-period fact with durable HF/year population denominator.
--
-- This is a new fact surface and does not replace the existing Superset fact yet.
-- Current source-normalized input is analytics.mv_malaria_post_pre_2023_wide.
-- Population denominator comes from analytics.mv_hf_population_year.

BEGIN;

DROP MATERIALIZED VIEW IF EXISTS analytics.mv_malaria_hf_period_facts;

CREATE MATERIALIZED VIEW analytics.mv_malaria_hf_period_facts AS
WITH base AS (
  SELECT
    m.*,
    COALESCE(m.pos_rdt, 0) + COALESCE(m.pos_mic, 0) AS total_confirmed_cases,
    COALESCE(m.mls5_rpt_tt, 0) + COALESCE(m.mgt5_rpt_tt, 0) + COALESCE(m.fls5_rpt_tt, 0) + COALESCE(m.fgt5_rpt_tt, 0) + COALESCE(m.tf_rpt_tt, 0) + COALESCE(m.pf_rpt_tt, 0) AS rdt_examined_total,
    COALESCE(m.mls5_mic_tt, 0) + COALESCE(m.mgt5_mic_tt, 0) + COALESCE(m.fls5_mic_tt, 0) + COALESCE(m.fgt5_mic_tt, 0) + COALESCE(m.tf_mic_tt, 0) + COALESCE(m.pf_mic_tt, 0) AS mic_examined_total,
    COALESCE(m.mls5_rpt_pos, 0) + COALESCE(m.mgt5_rpt_pos, 0) + COALESCE(m.fls5_rpt_pos, 0) + COALESCE(m.fgt5_rpt_pos, 0) + COALESCE(m.tf_rpt_pos, 0) + COALESCE(m.pf_rpt_pos, 0) AS rdt_positive_total,
    COALESCE(m.mls5_mic_pos, 0) + COALESCE(m.mgt5_mic_pos, 0) + COALESCE(m.fls5_mic_pos, 0) + COALESCE(m.fgt5_mic_pos, 0) + COALESCE(m.tf_mic_pos, 0) + COALESCE(m.pf_mic_pos, 0) AS mic_positive_total
  FROM analytics.mv_malaria_post_pre_2023_wide m
),
joined AS (
  SELECT
    b.*,
    b.district_code AS case_district_code_nmcp,
    b.district_name AS case_district_name,
    b.gov_name AS case_gov_name,
    hp.district_code_nmcp AS population_district_code_nmcp,
    hp.district_name AS population_district_name,
    hp.gov_name AS population_gov_name,
    hp.hf_population_year,
    hp.ppc_count AS population_ppc_count,
    hp.ppc_with_population_count,
    hp.ppc_without_population_count,
    hp.shared_ppc_count,
    hp.catchment_pair_rows,
    hp.csv_clean_ppc_rows,
    hp.csv_duplicate_ppc_rows,
    hp.fallback_ppc_rows,
    hp.has_shared_ppc_allocation,
    hp.has_missing_population,
    hp.population_quality_flag AS hf_population_quality_flag,
    hp.hf_code IS NOT NULL AS facility_has_population_surface,
    b.hf_code LIKE 'UNRESOLVED\_%' AS facility_is_synthetic,
    CASE
      WHEN hp.district_code_nmcp IS NOT NULL
        AND b.district_code IS NOT NULL
        AND hp.district_code_nmcp <> b.district_code
      THEN true
      ELSE false
    END AS case_population_district_mismatch
  FROM base b
  LEFT JOIN analytics.mv_hf_population_year hp
    ON hp.hf_code = b.hf_code
   AND hp.year = b.year
)
SELECT
  *,
  hf_population_year IS NOT NULL AND hf_population_year > 0 AS has_hf_population_denominator,
  CASE
    WHEN rdt_examined_total > 0 THEN pos_rdt::numeric / NULLIF(rdt_examined_total, 0)
    ELSE NULL
  END AS rdt_positivity_ratio,
  CASE
    WHEN mic_examined_total > 0 THEN pos_mic::numeric / NULLIF(mic_examined_total, 0)
    ELSE NULL
  END AS mic_positivity_ratio,
  CASE
    WHEN total_addmision > 0 THEN total_death_of_addmision::numeric / NULLIF(total_addmision, 0)
    ELSE NULL
  END AS case_fatality_ratio,
  CASE
    WHEN hf_population_year IS NOT NULL AND hf_population_year > 0
    THEN total_confirmed_cases::numeric / hf_population_year
    ELSE NULL
  END AS confirmed_per_capita_hf_pop_year,
  CASE
    WHEN hf_population_year IS NOT NULL AND hf_population_year > 0
    THEN (total_confirmed_cases::numeric / hf_population_year) * 100000
    ELSE NULL
  END AS confirmed_per_100k_hf_pop_year,
  CASE
    WHEN hf_population_year IS NOT NULL AND hf_population_year > 0
    THEN (COALESCE(total_addmision, 0)::numeric / hf_population_year) * 100000
    ELSE NULL
  END AS admissions_per_100k_hf_pop_year,
  CASE
    WHEN hf_population_year IS NOT NULL AND hf_population_year > 0
    THEN (COALESCE(total_death_of_addmision, 0)::numeric / hf_population_year) * 100000
    ELSE NULL
  END AS deaths_per_100k_hf_pop_year,
  CASE
    WHEN facility_is_synthetic THEN 'SYNTHETIC_FACILITY'
    WHEN NOT facility_has_population_surface THEN 'NO_HF_POPULATION_SURFACE'
    WHEN NOT (hf_population_year IS NOT NULL AND hf_population_year > 0) THEN 'NO_HF_POPULATION_DENOMINATOR'
    WHEN has_missing_population THEN 'HF_HAS_MISSING_PPC_POPULATION'
    WHEN has_shared_ppc_allocation THEN 'HF_HAS_SHARED_PPC_ALLOCATION'
    ELSE 'OK'
  END AS fact_population_quality_flag,
  now() AS built_at
FROM joined
WITH DATA;

CREATE UNIQUE INDEX mv_malaria_hf_period_facts_pk
  ON analytics.mv_malaria_hf_period_facts (period_type, year, week, hf_code);

CREATE INDEX mv_malaria_hf_period_facts_district_period_idx
  ON analytics.mv_malaria_hf_period_facts (district_code, period_start_date);

CREATE INDEX mv_malaria_hf_period_facts_hf_idx
  ON analytics.mv_malaria_hf_period_facts (hf_code);

CREATE INDEX mv_malaria_hf_period_facts_population_quality_idx
  ON analytics.mv_malaria_hf_period_facts (fact_population_quality_flag, has_hf_population_denominator);

COMMIT;
