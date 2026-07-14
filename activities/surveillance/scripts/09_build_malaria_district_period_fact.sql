-- Build district-period malaria analytical fact with readable case metric names.
--
-- PARKED/PAUSED BUILDER:
-- This hard district rollup is not part of the default surveillance refresh.
-- Rebuild it only after district aggregation and denominator eligibility rules
-- are reaccepted. The schema cleanup drops stale copies from `surveillance`.
--
-- Source:
-- - surveillance.malaria_hf_period_fact
-- - surveillance_audit.population_district_year
--
-- Grain:
-- - period_type + year + week + district_code
--
-- Metric naming policy:
-- - Keep raw post source labels in surveillance_audit QA tables.
-- - Expose readable metric names in analytical facts.

BEGIN;

DROP TABLE IF EXISTS surveillance.malaria_district_period_fact;

CREATE TABLE surveillance.malaria_district_period_fact AS
WITH district_period AS (
  SELECT
    f.period_type,
    f.year,
    f.week,
    min(f.period_start_date) AS period_start_date,
    f.district_code AS district_code,
    min(f.district_name) FILTER (WHERE f.district_name IS NOT NULL) AS district_name,
    min(f.gov_name) FILTER (WHERE f.gov_name IS NOT NULL) AS governorate_name,
    CASE
      WHEN bool_or(f.district_mapping_status = 'unresolved_district_code') THEN 'unresolved_district_code'
      WHEN bool_or(f.district_mapping_status = 'blank_source_district_code') THEN 'blank_source_district_code'
      ELSE 'mapped'
    END AS district_mapping_status,
    CASE
      WHEN bool_or(f.district_source_name_status = 'source_name_variant') THEN 'source_name_variant'
      WHEN bool_or(f.district_source_name_status = 'source_name_matches_mapping') THEN 'source_name_matches_mapping'
      ELSE NULL
    END AS district_source_name_status,
    count(*) AS hf_period_rows,
    count(DISTINCT f.hf_code) AS hf_count,
    count(*) FILTER (WHERE f.has_hf_population_denominator) AS rows_with_hf_population_denominator,
    count(*) FILTER (WHERE NOT f.has_hf_population_denominator) AS rows_without_hf_population_denominator,
    count(*) FILTER (WHERE f.facility_is_synthetic) AS synthetic_facility_rows,
    count(*) FILTER (WHERE f.district_mapping_status <> 'mapped') AS district_unresolved_hf_period_rows,
    count(*) FILTER (WHERE f.hf_mapping_status <> 'mapped') AS hf_unresolved_hf_period_rows,
    count(*) FILTER (WHERE f.district_source_name_status = 'source_name_variant') AS district_source_name_variant_hf_period_rows,
    count(*) FILTER (WHERE f.fact_population_quality_flag = 'OK') AS population_quality_ok_rows,
    count(*) FILTER (WHERE f.fact_population_quality_flag = 'HF_HAS_MISSING_PPC_POPULATION') AS population_missing_ppc_rows,
    count(*) FILTER (WHERE f.fact_population_quality_flag = 'HF_HAS_SHARED_PPC_ALLOCATION') AS population_shared_ppc_rows,
    count(*) FILTER (WHERE f.fact_population_quality_flag = 'NO_HF_POPULATION_DENOMINATOR') AS no_hf_population_denominator_rows,
    count(*) FILTER (WHERE f.fact_population_quality_flag = 'NO_HF_POPULATION_SURFACE') AS no_hf_population_surface_rows,
    count(*) FILTER (WHERE f.fact_population_quality_flag = 'SYNTHETIC_FACILITY') AS synthetic_facility_quality_rows,

    sum(COALESCE(f.rdt_positive_cases, 0))::bigint AS rdt_positive_cases,
    sum(COALESCE(f.microscopy_positive_cases, 0))::bigint AS microscopy_positive_cases,
    sum(COALESCE(f.confirmed_cases, 0))::bigint AS confirmed_cases,
    sum(COALESCE(f.probable_cases, 0))::bigint AS probable_cases,
    sum(COALESCE(f.inpatient_admissions, 0))::bigint AS inpatient_admissions,
    sum(COALESCE(f.inpatient_deaths, 0))::bigint AS inpatient_deaths,
    sum(COALESCE(f.total_cases_source_value, 0))::numeric AS total_cases_source_value,

    sum(COALESCE(f.rdt_examined_total, 0))::bigint AS rdt_examined_total,
    sum(COALESCE(f.rdt_positive_total, 0))::bigint AS rdt_positive_total,
    sum(COALESCE(f.microscopy_examined_total, 0))::bigint AS microscopy_examined_total,
    sum(COALESCE(f.microscopy_positive_total, 0))::bigint AS microscopy_positive_total,

    sum(COALESCE(f.male_under_5_rdt_examined, 0))::bigint AS male_under_5_rdt_examined,
    sum(COALESCE(f.male_under_5_rdt_positive, 0))::bigint AS male_under_5_rdt_positive,
    sum(COALESCE(f.male_under_5_microscopy_examined, 0))::bigint AS male_under_5_microscopy_examined,
    sum(COALESCE(f.male_under_5_microscopy_positive, 0))::bigint AS male_under_5_microscopy_positive,

    sum(COALESCE(f.male_over_5_rdt_examined, 0))::bigint AS male_over_5_rdt_examined,
    sum(COALESCE(f.male_over_5_rdt_positive, 0))::bigint AS male_over_5_rdt_positive,
    sum(COALESCE(f.male_over_5_microscopy_examined, 0))::bigint AS male_over_5_microscopy_examined,
    sum(COALESCE(f.male_over_5_microscopy_positive, 0))::bigint AS male_over_5_microscopy_positive,

    sum(COALESCE(f.female_under_5_rdt_examined, 0))::bigint AS female_under_5_rdt_examined,
    sum(COALESCE(f.female_under_5_rdt_positive, 0))::bigint AS female_under_5_rdt_positive,
    sum(COALESCE(f.female_under_5_microscopy_examined, 0))::bigint AS female_under_5_microscopy_examined,
    sum(COALESCE(f.female_under_5_microscopy_positive, 0))::bigint AS female_under_5_microscopy_positive,

    sum(COALESCE(f.female_over_5_rdt_examined, 0))::bigint AS female_over_5_rdt_examined,
    sum(COALESCE(f.female_over_5_rdt_positive, 0))::bigint AS female_over_5_rdt_positive,
    sum(COALESCE(f.female_over_5_microscopy_examined, 0))::bigint AS female_over_5_microscopy_examined,
    sum(COALESCE(f.female_over_5_microscopy_positive, 0))::bigint AS female_over_5_microscopy_positive,

    sum(COALESCE(f.female_total_rdt_examined, 0))::bigint AS female_total_rdt_examined,
    sum(COALESCE(f.female_total_rdt_positive, 0))::bigint AS female_total_rdt_positive,
    sum(COALESCE(f.female_total_microscopy_examined, 0))::bigint AS female_total_microscopy_examined,
    sum(COALESCE(f.female_total_microscopy_positive, 0))::bigint AS female_total_microscopy_positive,

    sum(COALESCE(f.pregnant_rdt_examined, 0))::bigint AS pregnant_rdt_examined,
    sum(COALESCE(f.pregnant_rdt_positive, 0))::bigint AS pregnant_rdt_positive,
    sum(COALESCE(f.pregnant_microscopy_examined, 0))::bigint AS pregnant_microscopy_examined,
    sum(COALESCE(f.pregnant_microscopy_positive, 0))::bigint AS pregnant_microscopy_positive
  FROM surveillance.malaria_hf_period_fact f
  GROUP BY
    f.period_type,
    f.year,
    f.week,
    f.district_code
)
SELECT
  dp.*,
  pop.district_population_year,
  pop.hf_count AS denominator_hf_count,
  pop.hf_with_population_count,
  pop.hf_without_population_count,
  pop.population_quality_flag AS district_population_quality_flag,
  pop.has_shared_ppc_allocation AS district_has_shared_ppc_allocation,
  pop.has_missing_population AS district_has_missing_population,
  pop.district_code_nmcp IS NOT NULL AS has_district_population_denominator,
  CASE
    WHEN dp.rdt_examined_total > 0
    THEN dp.rdt_positive_total::numeric / NULLIF(dp.rdt_examined_total, 0)
    ELSE NULL
  END AS rdt_positivity_ratio,
  CASE
    WHEN dp.microscopy_examined_total > 0
    THEN dp.microscopy_positive_total::numeric / NULLIF(dp.microscopy_examined_total, 0)
    ELSE NULL
  END AS microscopy_positivity_ratio,
  CASE
    WHEN dp.inpatient_admissions > 0
    THEN dp.inpatient_deaths::numeric / NULLIF(dp.inpatient_admissions, 0)
    ELSE NULL
  END AS inpatient_case_fatality_ratio,
  CASE
    WHEN dp.district_mapping_status <> 'mapped' THEN 'UNRESOLVED_DISTRICT_CODE'
    WHEN pop.district_code_nmcp IS NULL THEN 'NO_DISTRICT_POPULATION_DENOMINATOR'
    WHEN dp.no_hf_population_surface_rows > 0 THEN 'HAS_HF_WITHOUT_POPULATION_SURFACE'
    WHEN dp.no_hf_population_denominator_rows > 0 THEN 'HAS_HF_WITHOUT_POPULATION_DENOMINATOR'
    WHEN dp.population_missing_ppc_rows > 0 THEN 'HAS_MISSING_PPC_POPULATION'
    WHEN dp.population_shared_ppc_rows > 0 THEN 'HAS_SHARED_PPC_ALLOCATION'
    ELSE 'OK'
  END AS district_fact_population_quality_flag,
  now() AS built_at
FROM district_period dp
LEFT JOIN surveillance_audit.population_district_year pop
  ON pop.district_code_nmcp = dp.district_code
 AND pop.year = dp.year;

CREATE UNIQUE INDEX malaria_district_period_fact_pk
  ON surveillance.malaria_district_period_fact (period_type, year, week, district_code);

CREATE INDEX malaria_district_period_fact_period_idx
  ON surveillance.malaria_district_period_fact (year, week, period_type);

CREATE INDEX malaria_district_period_fact_quality_idx
  ON surveillance.malaria_district_period_fact (district_fact_population_quality_flag, has_district_population_denominator);

CREATE INDEX malaria_district_period_fact_mapping_status_idx
  ON surveillance.malaria_district_period_fact (district_mapping_status, year, week);

COMMIT;
