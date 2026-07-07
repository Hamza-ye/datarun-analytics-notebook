-- Build district-year malaria analytical fact.
--
-- PARKED/PAUSED BUILDER:
-- This hard district-year rollup is not part of the default surveillance
-- refresh. Rebuild it only after district aggregation and denominator
-- eligibility rules are reaccepted. The schema cleanup drops stale copies from
-- `surveillance`.
--
-- Source:
-- - surveillance.malaria_district_period_fact
--
-- Grain:
-- - year + district_code
--
-- Policy:
-- - Aggregate additive case/testing numerators across periods.
-- - Attach the district-year population denominator once, never summed across
--   periods.
-- - Recalculate annual rates from annual numerator/denominator totals.
-- - Carry period coverage and denominator quality fields for dashboard filters.

BEGIN;

DROP TABLE IF EXISTS surveillance.malaria_district_year_fact;

CREATE TABLE surveillance.malaria_district_year_fact AS
WITH denominator_range AS (
  SELECT
    min(year) AS min_year,
    max(year) AS max_year
  FROM surveillance_audit.population_district_year
),
district_year AS (
  SELECT
    year,
    district_code,
    min(district_name) FILTER (WHERE district_name IS NOT NULL) AS district_name,
    min(governorate_name) FILTER (WHERE governorate_name IS NOT NULL) AS governorate_name,
    CASE
      WHEN bool_or(district_mapping_status = 'unresolved_district_code') THEN 'unresolved_district_code'
      WHEN bool_or(district_mapping_status = 'blank_source_district_code') THEN 'blank_source_district_code'
      ELSE 'mapped'
    END AS district_mapping_status,
    CASE
      WHEN bool_or(district_source_name_status = 'source_name_variant') THEN 'source_name_variant'
      WHEN bool_or(district_source_name_status = 'source_name_matches_mapping') THEN 'source_name_matches_mapping'
      ELSE NULL
    END AS district_source_name_status,
    min(period_start_date) AS first_period_start_date,
    max(period_start_date) AS last_period_start_date,

    count(*) AS district_period_rows,
    count(*) FILTER (WHERE period_type = 'M') AS monthly_period_count,
    count(*) FILTER (WHERE period_type = 'W') AS weekly_period_count,
    min(week) FILTER (WHERE period_type = 'M') AS first_month,
    max(week) FILTER (WHERE period_type = 'M') AS last_month,
    min(week) FILTER (WHERE period_type = 'W') AS first_week,
    max(week) FILTER (WHERE period_type = 'W') AS last_week,
    bool_or(period_type = 'M') AS has_monthly_periods,
    bool_or(period_type = 'W') AS has_weekly_periods,

    sum(hf_period_rows)::bigint AS hf_period_rows,
    min(hf_count)::bigint AS min_reporting_hf_count_in_period,
    max(hf_count)::bigint AS max_reporting_hf_count_in_period,
    sum(rows_with_hf_population_denominator)::bigint AS rows_with_hf_population_denominator,
    sum(rows_without_hf_population_denominator)::bigint AS rows_without_hf_population_denominator,
    sum(synthetic_facility_rows)::bigint AS synthetic_facility_rows,
    sum(district_unresolved_hf_period_rows)::bigint AS district_unresolved_hf_period_rows,
    sum(hf_unresolved_hf_period_rows)::bigint AS hf_unresolved_hf_period_rows,
    sum(district_source_name_variant_hf_period_rows)::bigint AS district_source_name_variant_hf_period_rows,
    sum(population_quality_ok_rows)::bigint AS population_quality_ok_rows,
    sum(population_missing_ppc_rows)::bigint AS population_missing_ppc_rows,
    sum(population_shared_ppc_rows)::bigint AS population_shared_ppc_rows,
    sum(no_hf_population_denominator_rows)::bigint AS no_hf_population_denominator_rows,
    sum(no_hf_population_surface_rows)::bigint AS no_hf_population_surface_rows,
    sum(synthetic_facility_quality_rows)::bigint AS synthetic_facility_quality_rows,

    sum(rdt_positive_cases)::bigint AS rdt_positive_cases,
    sum(microscopy_positive_cases)::bigint AS microscopy_positive_cases,
    sum(confirmed_cases)::bigint AS confirmed_cases,
    sum(probable_cases)::bigint AS probable_cases,
    sum(inpatient_admissions)::bigint AS inpatient_admissions,
    sum(inpatient_deaths)::bigint AS inpatient_deaths,
    sum(total_cases_source_value)::numeric AS total_cases_source_value,

    sum(rdt_examined_total)::bigint AS rdt_examined_total,
    sum(rdt_positive_total)::bigint AS rdt_positive_total,
    sum(microscopy_examined_total)::bigint AS microscopy_examined_total,
    sum(microscopy_positive_total)::bigint AS microscopy_positive_total,

    sum(male_under_5_rdt_examined)::bigint AS male_under_5_rdt_examined,
    sum(male_under_5_rdt_positive)::bigint AS male_under_5_rdt_positive,
    sum(male_under_5_microscopy_examined)::bigint AS male_under_5_microscopy_examined,
    sum(male_under_5_microscopy_positive)::bigint AS male_under_5_microscopy_positive,

    sum(male_over_5_rdt_examined)::bigint AS male_over_5_rdt_examined,
    sum(male_over_5_rdt_positive)::bigint AS male_over_5_rdt_positive,
    sum(male_over_5_microscopy_examined)::bigint AS male_over_5_microscopy_examined,
    sum(male_over_5_microscopy_positive)::bigint AS male_over_5_microscopy_positive,

    sum(female_under_5_rdt_examined)::bigint AS female_under_5_rdt_examined,
    sum(female_under_5_rdt_positive)::bigint AS female_under_5_rdt_positive,
    sum(female_under_5_microscopy_examined)::bigint AS female_under_5_microscopy_examined,
    sum(female_under_5_microscopy_positive)::bigint AS female_under_5_microscopy_positive,

    sum(female_over_5_rdt_examined)::bigint AS female_over_5_rdt_examined,
    sum(female_over_5_rdt_positive)::bigint AS female_over_5_rdt_positive,
    sum(female_over_5_microscopy_examined)::bigint AS female_over_5_microscopy_examined,
    sum(female_over_5_microscopy_positive)::bigint AS female_over_5_microscopy_positive,

    sum(female_total_rdt_examined)::bigint AS female_total_rdt_examined,
    sum(female_total_rdt_positive)::bigint AS female_total_rdt_positive,
    sum(female_total_microscopy_examined)::bigint AS female_total_microscopy_examined,
    sum(female_total_microscopy_positive)::bigint AS female_total_microscopy_positive,

    sum(pregnant_rdt_examined)::bigint AS pregnant_rdt_examined,
    sum(pregnant_rdt_positive)::bigint AS pregnant_rdt_positive,
    sum(pregnant_microscopy_examined)::bigint AS pregnant_microscopy_examined,
    sum(pregnant_microscopy_positive)::bigint AS pregnant_microscopy_positive,

    max(district_population_year) AS district_population_year,
    max(denominator_hf_count)::bigint AS denominator_hf_count,
    max(hf_with_population_count)::bigint AS hf_with_population_count,
    max(hf_without_population_count)::bigint AS hf_without_population_count,
    min(district_population_quality_flag) FILTER (WHERE district_population_quality_flag IS NOT NULL)
      AS district_population_quality_flag,
    bool_or(district_has_shared_ppc_allocation) AS district_has_shared_ppc_allocation,
    bool_or(district_has_missing_population) AS district_has_missing_population,
    bool_or(has_district_population_denominator) AS has_district_population_denominator
  FROM surveillance.malaria_district_period_fact
  GROUP BY
    year,
    district_code
),
district_year_status AS (
  SELECT
    dy.*,
    CASE
      WHEN dy.year < r.min_year OR dy.year > r.max_year THEN 'OUTSIDE_DENOMINATOR_RANGE'
      WHEN dy.district_mapping_status <> 'mapped' THEN 'UNRESOLVED_DISTRICT_CODE'
      WHEN NOT dy.has_district_population_denominator
        OR dy.district_population_year IS NULL
        OR dy.district_population_year <= 0
      THEN 'NO_DISTRICT_POPULATION_DENOMINATOR'
      WHEN dy.district_has_missing_population
        OR dy.district_population_quality_flag = 'HAS_MISSING_HF_POPULATION'
        OR dy.population_missing_ppc_rows > 0
        OR dy.no_hf_population_denominator_rows > 0
      THEN 'DISTRICT_DENOMINATOR_HAS_MISSING_POPULATION'
      WHEN dy.no_hf_population_surface_rows > 0 THEN 'HAS_HF_WITHOUT_POPULATION_SURFACE'
      WHEN dy.district_has_shared_ppc_allocation
        OR dy.district_population_quality_flag = 'HAS_SHARED_PPC_ALLOCATION'
        OR dy.population_shared_ppc_rows > 0
      THEN 'HAS_SHARED_PPC_ALLOCATION'
      ELSE 'OK'
    END AS case_population_metric_reason
  FROM district_year dy
  CROSS JOIN denominator_range r
)
SELECT
  dy.*,
  CASE
    WHEN dy.case_population_metric_reason = 'OK' THEN 'eligible'
    WHEN dy.case_population_metric_reason IN (
      'HAS_SHARED_PPC_ALLOCATION',
      'HAS_HF_WITHOUT_POPULATION_SURFACE'
    ) THEN 'eligible_with_warning'
    ELSE 'counts_only'
  END AS case_population_metric_status,
  CASE
    WHEN dy.case_population_metric_reason IN (
      'OK',
      'HAS_SHARED_PPC_ALLOCATION',
      'HAS_HF_WITHOUT_POPULATION_SURFACE'
    )
      AND dy.district_population_year IS NOT NULL
      AND dy.district_population_year > 0
    THEN dy.confirmed_cases::numeric / dy.district_population_year
    ELSE NULL
  END AS confirmed_cases_per_capita,
  CASE
    WHEN dy.case_population_metric_reason IN (
      'OK',
      'HAS_SHARED_PPC_ALLOCATION',
      'HAS_HF_WITHOUT_POPULATION_SURFACE'
    )
      AND dy.district_population_year IS NOT NULL
      AND dy.district_population_year > 0
    THEN (dy.confirmed_cases::numeric / dy.district_population_year) * 1000
    ELSE NULL
  END AS confirmed_cases_per_1k_population,
  CASE
    WHEN dy.case_population_metric_reason IN (
      'OK',
      'HAS_SHARED_PPC_ALLOCATION',
      'HAS_HF_WITHOUT_POPULATION_SURFACE'
    )
      AND dy.district_population_year IS NOT NULL
      AND dy.district_population_year > 0
    THEN (dy.confirmed_cases::numeric / dy.district_population_year) * 100000
    ELSE NULL
  END AS confirmed_cases_per_100k_population,
  CASE
    WHEN dy.rdt_examined_total > 0
    THEN dy.rdt_positive_total::numeric / NULLIF(dy.rdt_examined_total, 0)
    ELSE NULL
  END AS rdt_positivity_ratio,
  CASE
    WHEN dy.microscopy_examined_total > 0
    THEN dy.microscopy_positive_total::numeric / NULLIF(dy.microscopy_examined_total, 0)
    ELSE NULL
  END AS microscopy_positivity_ratio,
  CASE
    WHEN dy.inpatient_admissions > 0
    THEN dy.inpatient_deaths::numeric / NULLIF(dy.inpatient_admissions, 0)
    ELSE NULL
  END AS inpatient_case_fatality_ratio,
  CASE
    WHEN dy.case_population_metric_reason = 'UNRESOLVED_DISTRICT_CODE' THEN 'UNRESOLVED_DISTRICT_CODE'
    WHEN dy.case_population_metric_reason = 'OUTSIDE_DENOMINATOR_RANGE' THEN 'NO_DISTRICT_POPULATION_DENOMINATOR'
    WHEN NOT dy.has_district_population_denominator THEN 'NO_DISTRICT_POPULATION_DENOMINATOR'
    WHEN dy.no_hf_population_surface_rows > 0 THEN 'HAS_HF_WITHOUT_POPULATION_SURFACE'
    WHEN dy.no_hf_population_denominator_rows > 0 THEN 'HAS_HF_WITHOUT_POPULATION_DENOMINATOR'
    WHEN dy.population_missing_ppc_rows > 0 THEN 'HAS_MISSING_PPC_POPULATION'
    WHEN dy.population_shared_ppc_rows > 0 THEN 'HAS_SHARED_PPC_ALLOCATION'
    ELSE 'OK'
  END AS district_year_population_quality_flag,
  now() AS built_at
FROM district_year_status dy;

CREATE UNIQUE INDEX malaria_district_year_fact_pk
  ON surveillance.malaria_district_year_fact (year, district_code);

CREATE INDEX malaria_district_year_fact_year_idx
  ON surveillance.malaria_district_year_fact (year);

CREATE INDEX malaria_district_year_fact_quality_idx
  ON surveillance.malaria_district_year_fact (district_year_population_quality_flag, has_district_population_denominator);

CREATE INDEX malaria_district_year_fact_metric_status_idx
  ON surveillance.malaria_district_year_fact (case_population_metric_status, case_population_metric_reason);

CREATE INDEX malaria_district_year_fact_mapping_status_idx
  ON surveillance.malaria_district_year_fact (district_mapping_status, year);

COMMIT;
