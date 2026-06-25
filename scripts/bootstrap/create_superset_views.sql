-- Create BI-safe, minimal views for Superset consumption.
-- These views are intentionally lightweight:
-- - trusted base fields (IDs, geography, facility, flags)
-- - raw count fields from fact surface
-- - rates computed from available population in view (facility_pop2022 if present, fallback facility_pop2004)

CREATE OR REPLACE VIEW analytics.vw_malaria_case_facts_bi AS
WITH prepared AS (
  SELECT
    m.*,
    COALESCE(m.facility_pop2022, m.facility_pop2004) AS facility_pop_ref
  FROM analytics.mv_malaria_case_facts_enriched m
)
SELECT
  year,
  period_type,
  week,
  period_start_date,
  CASE
    WHEN district_code_nmcp = 'UNRESOLVED_DH_UNRESOLVED' THEN NULL
    ELSE district_code_nmcp
  END AS district_code_nmcp,
  gov_name,
  district_name,
  hf_code,
  facility_name,
  facility_type,
  facility_owner,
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
  facility_pop2004,
  facility_pop2022,
  catchment_count,
  catchment_match_count,
  catchment_unresolved_count,
  unresolved_rate,
  district_source_is_single,
  facility_has_catchment_surface,
  facility_is_synthetic,
  district_code_mismatch,
  missing_district_code_nmcp,
  rdt_positivity_ratio,
  mic_positivity_ratio,
  case_fatality_ratio,
  pos_rdt_per_100k_pop_2022,
  admissions_per_100k_pop_2022,
  deaths_per_100k_pop_2022,
  CASE
    WHEN p.facility_pop_ref IS NOT NULL AND p.facility_pop_ref > 0
      THEN (p.pos_rdt::numeric / p.facility_pop_ref) * 100000
    ELSE NULL
  END AS pos_rdt_per_100k_from_ref_pop,
  CASE
    WHEN p.facility_pop_ref IS NOT NULL AND p.facility_pop_ref > 0
      THEN (p.total_addmision::numeric / p.facility_pop_ref) * 100000
    ELSE NULL
  END AS admissions_per_100k_from_ref_pop,
  CASE
    WHEN p.facility_pop_ref IS NOT NULL AND p.facility_pop_ref > 0
      THEN (p.total_death_of_addmision::numeric / p.facility_pop_ref) * 100000
    ELSE NULL
  END AS deaths_per_100k_from_ref_pop,
  CASE
    WHEN p.facility_pop_ref IS NOT NULL AND p.facility_pop_ref > 0
      THEN (p.pos_rdt::numeric / p.facility_pop_ref)
    ELSE NULL
  END AS pos_rdt_per_capita
FROM prepared p;

CREATE OR REPLACE VIEW analytics.vw_malaria_facility_surface_bi AS
SELECT
  facility_code_resolved,
  facility_code_source,
  facility_code_source = 'hf_code_link' AS facility_code_link_is_primary,
  facility_name,
  facility_type,
  facility_owner,
  district_source_is_single,
  district_code_nmcp,
  district_name,
  gov_name,
  urban_rural_name,
  catchment_count,
  catchment_match_count,
  catchment_unresolved_count,
  facility_pop2004,
  facility_pop2022,
  villages_with_pop2022_count,
  villages_with_pop2004_count,
  unresolved_rate
FROM analytics.mv_hf_facility_surface;

-- quick validation
SELECT
  'vw_malaria_case_facts_bi'::text AS view_name,
  COUNT(*)::bigint AS row_count
FROM analytics.vw_malaria_case_facts_bi
UNION ALL
SELECT
  'vw_malaria_facility_surface_bi'::text AS view_name,
  COUNT(*)::bigint AS row_count
FROM analytics.vw_malaria_facility_surface_bi;
