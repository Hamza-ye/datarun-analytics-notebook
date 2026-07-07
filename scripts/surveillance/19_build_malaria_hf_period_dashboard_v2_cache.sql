-- Build the Surveillance Alerts Dashboard V2 presentation cache.
--
-- Source:
-- - surveillance.malaria_hf_period_fact
-- - surveillance.malaria_hf_period_alert_signal
--
-- Grain:
-- - period_type + year + period_number + hf_code
--
-- Policy:
-- - Preserve one row per accepted HF-period fact row.
-- - Keep additive burden/testing fields separate from denominator-qualified
--   incidence and signal fields.
-- - Materialize the dashboard join/latest-week flags so Superset charts do not
--   re-run the same expensive virtual dataset query for every request.

BEGIN;

DROP TABLE IF EXISTS surveillance.malaria_hf_period_dashboard_v2_cache__new;

CREATE TABLE surveillance.malaria_hf_period_dashboard_v2_cache__new AS
WITH latest_current_week AS (
  SELECT max(period_start_date) AS latest_period_start_date
  FROM surveillance.malaria_hf_period_fact
  WHERE period_type = 'W'
    AND program_scope = 'current_nmcp_scope'
    AND year >= 2018
)
SELECT
  f.period_type,
  f.year,
  f.week AS period_number,
  f.period_start_date,
  f.nmcp_unit_name,
  f.gov_name AS governorate_name,
  f.district_code,
  f.district_name,
  f.hf_code,
  f.hf_name,
  f.hf_type,
  f.hf_owner,
  f.managing_program,
  f.program_scope,
  f.source_era,
  f.confirmed_cases,
  f.probable_cases,
  f.rdt_examined_total,
  f.rdt_positive_total,
  f.microscopy_examined_total,
  f.microscopy_positive_total,
  f.inpatient_admissions,
  f.inpatient_deaths,
  f.hf_population_year,
  f.fact_population_quality_flag,
  f.has_hf_population_denominator,
  f.facility_is_synthetic,
  s.case_population_metric_status,
  s.case_population_metric_reason,
  COALESCE(s.has_signal_denominator, false) AS has_signal_denominator,
  s.period_incidence_per_1k_allocated_hf_population::double precision
    AS period_incidence_per_1k_allocated_hf_population,
  s.baseline_n,
  s.baseline_years_used,
  s.missing_baseline_years,
  s.unusable_baseline_years,
  s.baseline_median_per_1k_allocated_hf_population::double precision
    AS baseline_median_per_1k_allocated_hf_population,
  s.baseline_mean_per_1k_allocated_hf_population::double precision
    AS baseline_mean_per_1k_allocated_hf_population,
  s.baseline_stddev_per_1k_allocated_hf_population::double precision
    AS baseline_stddev_per_1k_allocated_hf_population,
  s.alert_threshold_p75_per_1k_allocated_hf_population::double precision
    AS alert_threshold_p75_per_1k_allocated_hf_population,
  s.action_threshold_mean_plus_2sd_per_1k_allocated_hf_population::double precision
    AS action_threshold_mean_plus_2sd_per_1k_allocated_hf_population,
  s.signal_code,
  s.signal_rank,
  s.signal_method,
  CASE
    WHEN s.baseline_stddev_per_1k_allocated_hf_population > 0
      AND s.period_incidence_per_1k_allocated_hf_population IS NOT NULL
    THEN (
      (
        s.period_incidence_per_1k_allocated_hf_population
        - s.baseline_mean_per_1k_allocated_hf_population
      ) / s.baseline_stddev_per_1k_allocated_hf_population
    )::double precision
    ELSE NULL
  END AS period_incidence_z_score,
  f.period_type = 'W'
    AND f.program_scope = 'current_nmcp_scope'
    AND f.year >= 2018
      AS dashboard_reported_burden_scope_included,
  f.period_type = 'W'
    AND f.program_scope = 'current_nmcp_scope'
    AND f.year >= 2018
    AND COALESCE(s.has_signal_denominator, false)
      AS dashboard_denominator_metric_scope_included,
  f.period_type = 'W'
    AND f.program_scope = 'current_nmcp_scope'
    AND f.year >= 2018
    AND COALESCE(s.has_signal_denominator, false)
    AND COALESCE(s.baseline_n, 0) >= 3
      AS dashboard_baseline_signal_scope_included,
  COALESCE(
    f.period_type = 'W'
    AND f.program_scope = 'current_nmcp_scope'
    AND f.year >= 2018
    AND f.period_start_date = l.latest_period_start_date,
    false
  )
      AS is_latest_current_week,
  now() AS built_at
FROM surveillance.malaria_hf_period_fact f
LEFT JOIN surveillance.malaria_hf_period_alert_signal s
  ON s.period_type = f.period_type
 AND s.year = f.year
 AND s.period_number = f.week
 AND s.hf_code = f.hf_code
CROSS JOIN latest_current_week l;

DROP TABLE IF EXISTS surveillance.malaria_hf_period_dashboard_v2_cache;

ALTER TABLE surveillance.malaria_hf_period_dashboard_v2_cache__new
  RENAME TO malaria_hf_period_dashboard_v2_cache;

CREATE UNIQUE INDEX malaria_hf_period_dashboard_v2_cache_pk
  ON surveillance.malaria_hf_period_dashboard_v2_cache
    (period_type, year, period_number, hf_code);

CREATE INDEX malaria_hf_period_dashboard_v2_cache_reported_latest_idx
  ON surveillance.malaria_hf_period_dashboard_v2_cache
    (is_latest_current_week, governorate_name, district_name, hf_code)
  WHERE dashboard_reported_burden_scope_included;

CREATE INDEX malaria_hf_period_dashboard_v2_cache_denominator_latest_idx
  ON surveillance.malaria_hf_period_dashboard_v2_cache
    (is_latest_current_week, governorate_name, district_name, hf_code)
  WHERE dashboard_denominator_metric_scope_included;

CREATE INDEX malaria_hf_period_dashboard_v2_cache_reported_period_idx
  ON surveillance.malaria_hf_period_dashboard_v2_cache
    (period_start_date, governorate_name, district_name, hf_code)
  WHERE dashboard_reported_burden_scope_included;

CREATE INDEX malaria_hf_period_dashboard_v2_cache_denominator_period_idx
  ON surveillance.malaria_hf_period_dashboard_v2_cache
    (period_start_date, governorate_name, district_name, hf_code)
  WHERE dashboard_denominator_metric_scope_included;

CREATE INDEX malaria_hf_period_dashboard_v2_cache_baseline_signal_period_idx
  ON surveillance.malaria_hf_period_dashboard_v2_cache
    (period_start_date, governorate_name, district_name, hf_code)
  WHERE dashboard_baseline_signal_scope_included;

CREATE INDEX malaria_hf_period_dashboard_v2_cache_qa_idx
  ON surveillance.malaria_hf_period_dashboard_v2_cache
    (
      period_type,
      program_scope,
      source_era,
      case_population_metric_status,
      case_population_metric_reason,
      signal_code
    );

CREATE INDEX malaria_hf_period_dashboard_v2_cache_signal_idx
  ON surveillance.malaria_hf_period_dashboard_v2_cache
    (signal_code, signal_rank);

ANALYZE surveillance.malaria_hf_period_dashboard_v2_cache;

COMMENT ON TABLE surveillance.malaria_hf_period_dashboard_v2_cache IS
  'Presentation cache for Surveillance Alerts Dashboard V2. Refreshes from accepted HF-period fact and HF-period alert signal surfaces.';

COMMENT ON COLUMN surveillance.malaria_hf_period_dashboard_v2_cache.dashboard_reported_burden_scope_included IS
  'Dashboard V2 flag for additive reported burden/testing/death charts: weekly current NMCP reporting-continuity scope from 2018 onward.';

COMMENT ON COLUMN surveillance.malaria_hf_period_dashboard_v2_cache.dashboard_denominator_metric_scope_included IS
  'Dashboard V2 flag for incidence, threshold, and denominator-qualified signal charts: reported-burden scope plus signal denominator eligibility.';

COMMENT ON COLUMN surveillance.malaria_hf_period_dashboard_v2_cache.dashboard_baseline_signal_scope_included IS
  'Dashboard V2 flag for baseline-ready alert/action signal charts: denominator-metric scope plus at least 3 usable baseline observations.';

COMMIT;
