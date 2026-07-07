-- Build HF-period malaria alert signal surface.
--
-- Source:
-- - surveillance.malaria_hf_period_fact
-- - surveillance.malaria_hf_year_fact
--
-- Grain:
-- - period_type + year + period_number + hf_code
--
-- Policy:
-- - Preserve all observed HF-period rows.
-- - Evaluate only current-scope rows with denominator-qualified allocated HF
--   incidence.
-- - Use same-HF, same-period, prior-5-year baselines with at least 3 usable
--   observations.
-- - Missing source years or weeks remain missing baseline evidence, not zeroes.

BEGIN;

DROP TABLE IF EXISTS surveillance.malaria_hf_period_alert_signal;

CREATE TABLE surveillance.malaria_hf_period_alert_signal AS
WITH observed AS (
  SELECT
    f.period_type,
    f.year,
    f.week AS period_number,
    f.period_start_date,
    f.nmcp_unit_name,
    f.district_code,
    f.gov_name,
    f.governorate_name,
    f.district_name,
    f.hf_code,
    f.hf_name,
    f.hf_type,
    f.hf_owner,
    f.hf_code_eidews,
    f.hf_code_mapped,
    f.managing_program,
    f.dimension_program_scope,
    f.program_scope,
    f.effective_program_scope_basis,
    f.scope_review_status,
    f.source_era,
    f.district_mapping_status,
    f.hf_mapping_status,
    f.district_source_name_status,
    f.confirmed_cases AS period_confirmed_cases,
    f.hf_population_year,
    f.fact_population_quality_flag,
    y.case_population_metric_status,
    y.case_population_metric_reason,
    CASE
      WHEN y.case_population_metric_status IN ('eligible', 'eligible_with_warning', 'valid_with_warning')
        AND f.hf_population_year IS NOT NULL
        AND f.hf_population_year > 0
      THEN (f.confirmed_cases::numeric / f.hf_population_year) * 1000
      ELSE NULL
    END AS period_incidence_per_1k_allocated_hf_population,
    y.case_population_metric_status IN ('eligible', 'eligible_with_warning', 'valid_with_warning')
      AND f.hf_population_year IS NOT NULL
      AND f.hf_population_year > 0 AS has_signal_denominator
  FROM surveillance.malaria_hf_period_fact f
  LEFT JOIN surveillance.malaria_hf_year_fact y
    ON y.year = f.year
   AND y.hf_code = f.hf_code
),
baseline_years AS (
  SELECT
    o.period_type,
    o.year,
    o.period_number,
    o.hf_code,
    gs.baseline_year
  FROM observed o
  CROSS JOIN LATERAL generate_series(o.year - 5, o.year - 1) AS gs(baseline_year)
),
baseline_observations AS (
  SELECT
    bys.period_type,
    bys.year,
    bys.period_number,
    bys.hf_code,
    bys.baseline_year,
    b.year IS NOT NULL AS baseline_row_exists,
    COALESCE(b.has_signal_denominator, false) AS baseline_has_signal_denominator,
    b.period_incidence_per_1k_allocated_hf_population AS baseline_incidence_per_1k
  FROM baseline_years bys
  LEFT JOIN observed b
    ON b.period_type = bys.period_type
   AND b.year = bys.baseline_year
   AND b.period_number = bys.period_number
   AND b.hf_code = bys.hf_code
),
baseline AS (
  SELECT
    period_type,
    year,
    period_number,
    hf_code,
    year - 5 AS baseline_window_year_start,
    year - 1 AS baseline_window_year_end,
    array_agg(baseline_year ORDER BY baseline_year) AS baseline_years_expected,
    COALESCE(
      array_agg(baseline_year ORDER BY baseline_year)
        FILTER (WHERE baseline_row_exists AND baseline_has_signal_denominator),
      ARRAY[]::integer[]
    ) AS baseline_years_used,
    COALESCE(
      array_agg(baseline_year ORDER BY baseline_year)
        FILTER (WHERE NOT baseline_row_exists),
      ARRAY[]::integer[]
    ) AS missing_baseline_years,
    COALESCE(
      array_agg(baseline_year ORDER BY baseline_year)
        FILTER (WHERE baseline_row_exists AND NOT baseline_has_signal_denominator),
      ARRAY[]::integer[]
    ) AS unusable_baseline_years,
    count(baseline_incidence_per_1k) AS baseline_n,
    percentile_cont(0.5) WITHIN GROUP (ORDER BY baseline_incidence_per_1k)
      AS baseline_median_per_1k_allocated_hf_population,
    percentile_cont(0.75) WITHIN GROUP (ORDER BY baseline_incidence_per_1k)
      AS alert_threshold_p75_per_1k_allocated_hf_population,
    avg(baseline_incidence_per_1k)
      AS baseline_mean_per_1k_allocated_hf_population,
    stddev_samp(baseline_incidence_per_1k)
      AS baseline_stddev_per_1k_allocated_hf_population
  FROM baseline_observations
  GROUP BY
    period_type,
    year,
    period_number,
    hf_code
),
scored AS (
  SELECT
    o.*,
    b.baseline_window_year_start,
    b.baseline_window_year_end,
    b.baseline_years_expected,
    b.baseline_years_used,
    b.missing_baseline_years,
    b.unusable_baseline_years,
    b.baseline_n,
    b.baseline_median_per_1k_allocated_hf_population,
    b.alert_threshold_p75_per_1k_allocated_hf_population,
    b.baseline_mean_per_1k_allocated_hf_population,
    b.baseline_stddev_per_1k_allocated_hf_population,
    CASE
      WHEN b.baseline_stddev_per_1k_allocated_hf_population IS NOT NULL
      THEN b.baseline_mean_per_1k_allocated_hf_population
        + (2 * b.baseline_stddev_per_1k_allocated_hf_population)
      ELSE NULL
    END AS action_threshold_mean_plus_2sd_per_1k_allocated_hf_population
  FROM observed o
  JOIN baseline b
    ON b.period_type = o.period_type
   AND b.year = o.year
   AND b.period_number = o.period_number
   AND b.hf_code = o.hf_code
)
SELECT
  s.*,
  CASE
    WHEN s.program_scope <> 'current_nmcp_scope' THEN 'not_evaluated_outside_scope'
    WHEN NOT s.has_signal_denominator THEN 'insufficient_denominator'
    WHEN s.baseline_n < 3 THEN 'insufficient_baseline'
    WHEN s.action_threshold_mean_plus_2sd_per_1k_allocated_hf_population IS NOT NULL
      AND s.period_incidence_per_1k_allocated_hf_population
        >= s.action_threshold_mean_plus_2sd_per_1k_allocated_hf_population
    THEN 'above_action_threshold'
    WHEN s.alert_threshold_p75_per_1k_allocated_hf_population IS NOT NULL
      AND s.period_incidence_per_1k_allocated_hf_population
        >= s.alert_threshold_p75_per_1k_allocated_hf_population
    THEN 'above_alert_threshold'
    ELSE 'within_expected_range'
  END AS signal_code,
  CASE
    WHEN s.program_scope <> 'current_nmcp_scope' THEN 0
    WHEN NOT s.has_signal_denominator THEN 0
    WHEN s.baseline_n < 3 THEN 0
    WHEN s.action_threshold_mean_plus_2sd_per_1k_allocated_hf_population IS NOT NULL
      AND s.period_incidence_per_1k_allocated_hf_population
        >= s.action_threshold_mean_plus_2sd_per_1k_allocated_hf_population
    THEN 3
    WHEN s.alert_threshold_p75_per_1k_allocated_hf_population IS NOT NULL
      AND s.period_incidence_per_1k_allocated_hf_population
        >= s.alert_threshold_p75_per_1k_allocated_hf_population
    THEN 2
    ELSE 1
  END AS signal_rank,
  'same_hf_same_period_prior_5_year_min3_p75_mean_plus_2sd' AS signal_method,
  now() AS built_at
FROM scored s;

CREATE UNIQUE INDEX malaria_hf_period_alert_signal_pk
  ON surveillance.malaria_hf_period_alert_signal (period_type, year, period_number, hf_code);

CREATE INDEX malaria_hf_period_alert_signal_scope_idx
  ON surveillance.malaria_hf_period_alert_signal (program_scope, source_era, year);

CREATE INDEX malaria_hf_period_alert_signal_code_idx
  ON surveillance.malaria_hf_period_alert_signal (signal_code, signal_rank);

CREATE INDEX malaria_hf_period_alert_signal_district_idx
  ON surveillance.malaria_hf_period_alert_signal (district_code, year, period_number);

CREATE INDEX malaria_hf_period_alert_signal_hf_idx
  ON surveillance.malaria_hf_period_alert_signal (hf_code, year, period_number);

COMMENT ON TABLE surveillance.malaria_hf_period_alert_signal IS
  'HF-period malaria alert signal for program triage and dashboard review.';

COMMENT ON COLUMN surveillance.malaria_hf_period_alert_signal.period_incidence_per_1k_allocated_hf_population IS
  'Period confirmed cases per 1,000 allocated HF population, populated only when denominator quality allows signal evaluation.';

COMMENT ON COLUMN surveillance.malaria_hf_period_alert_signal.signal_code IS
  'Program triage signal code from same-HF same-period prior-5-year baseline.';

COMMIT;
