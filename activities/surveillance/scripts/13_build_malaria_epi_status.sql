-- Build malaria EPI status tables from the surveillance district facts.
--
-- PARKED/PAUSED BUILDER:
-- Current district EPI hard tables are not part of the default surveillance
-- refresh and are not public classification surfaces. Rebuild only after the
-- EPI/status method and corrected denominator eligibility model are accepted.
-- The schema cleanup drops stale copies from `surveillance`.
--
-- Sources:
-- - surveillance.malaria_district_year_fact
-- - surveillance.malaria_district_period_fact
--
-- Tables:
-- - surveillance.malaria_epi_district_year
-- - surveillance.malaria_epi_district_period
--
-- Policy:
-- - Keep EPI status separate from base facts.
-- - Use prior 5 years for rolling district baselines.
-- - Require at least 3 usable baseline observations before classifying.
-- - Annual status does not classify incomplete annual coverage as normal,
--   alert, or epidemic.

BEGIN;

DROP TABLE IF EXISTS surveillance.malaria_epi_district_period;
DROP TABLE IF EXISTS surveillance.malaria_epi_district_year;

CREATE TABLE surveillance.malaria_epi_district_year AS
WITH observed AS (
  SELECT
    f.year,
    f.district_code,
    f.district_name,
    f.governorate_name,
    f.district_mapping_status,
    f.district_source_name_status,
    f.first_period_start_date,
    f.last_period_start_date,
    f.district_period_rows,
    f.monthly_period_count,
    f.weekly_period_count,
    f.first_month,
    f.last_month,
    f.first_week,
    f.last_week,
    f.confirmed_cases AS annual_confirmed_cases,
    f.district_population_year,
    f.has_district_population_denominator,
    f.district_year_population_quality_flag AS population_quality_flag,
    CASE
      WHEN f.district_population_year IS NOT NULL AND f.district_population_year > 0
      THEN (f.confirmed_cases::numeric / f.district_population_year) * 1000
      ELSE NULL
    END AS incidence_per_1k_population,
    CASE
      WHEN f.weekly_period_count >= 52 AND NOT f.has_monthly_periods
      THEN 'COMPLETE_WEEKLY_YEAR'
      WHEN f.monthly_period_count >= 12 AND NOT f.has_weekly_periods
      THEN 'COMPLETE_MONTHLY_YEAR'
      WHEN f.has_monthly_periods AND f.has_weekly_periods
      THEN 'MIXED_PERIOD_GRAIN'
      ELSE 'INCOMPLETE_PERIOD_COVERAGE'
    END AS data_completeness_flag,
    f.district_mapping_status = 'mapped'
      AND f.has_district_population_denominator
      AND f.district_population_year IS NOT NULL
      AND f.district_population_year > 0 AS has_usable_denominator
  FROM surveillance.malaria_district_year_fact f
),
baseline AS (
  SELECT
    t.year,
    t.district_code,
    t.year - 5 AS baseline_window_year_start,
    t.year - 1 AS baseline_window_year_end,
    min(b.year) AS baseline_year_start,
    max(b.year) AS baseline_year_end,
    count(b.incidence_per_1k_population) AS baseline_n,
    percentile_cont(0.5) WITHIN GROUP (ORDER BY b.incidence_per_1k_population)
      AS baseline_median_per_1k_population,
    percentile_cont(0.75) WITHIN GROUP (ORDER BY b.incidence_per_1k_population)
      AS alert_threshold_p75_per_1k_population,
    avg(b.incidence_per_1k_population)
      AS baseline_mean_per_1k_population,
    stddev_samp(b.incidence_per_1k_population)
      AS baseline_stddev_per_1k_population
  FROM observed t
  LEFT JOIN observed b
    ON b.district_code = t.district_code
   AND b.year BETWEEN t.year - 5 AND t.year - 1
   AND b.has_usable_denominator
   AND b.data_completeness_flag IN ('COMPLETE_WEEKLY_YEAR', 'COMPLETE_MONTHLY_YEAR')
  GROUP BY
    t.year,
    t.district_code
)
SELECT
  o.year,
  o.district_code,
  o.district_name,
  o.governorate_name,
  o.district_mapping_status,
  o.district_source_name_status,
  o.first_period_start_date,
  o.last_period_start_date,
  o.district_period_rows,
  o.monthly_period_count,
  o.weekly_period_count,
  o.first_month,
  o.last_month,
  o.first_week,
  o.last_week,
  o.annual_confirmed_cases,
  o.district_population_year,
  o.incidence_per_1k_population,
  b.baseline_window_year_start,
  b.baseline_window_year_end,
  b.baseline_year_start,
  b.baseline_year_end,
  b.baseline_n,
  b.baseline_median_per_1k_population,
  b.alert_threshold_p75_per_1k_population,
  b.baseline_mean_per_1k_population,
  b.baseline_stddev_per_1k_population,
  CASE
    WHEN b.baseline_stddev_per_1k_population IS NOT NULL
    THEN b.baseline_mean_per_1k_population + (2 * b.baseline_stddev_per_1k_population)
    ELSE NULL
  END AS action_threshold_mean_plus_2sd_per_1k_population,
  CASE
    WHEN NOT o.has_usable_denominator THEN 'INSUFFICIENT_DENOMINATOR'
    WHEN o.data_completeness_flag = 'INCOMPLETE_PERIOD_COVERAGE' THEN 'INCOMPLETE_PERIOD_COVERAGE'
    WHEN b.baseline_n < 3 THEN 'INSUFFICIENT_BASELINE'
    WHEN o.incidence_per_1k_population >= b.baseline_mean_per_1k_population + (2 * b.baseline_stddev_per_1k_population) THEN 'EPIDEMIC'
    WHEN o.incidence_per_1k_population >= b.alert_threshold_p75_per_1k_population THEN 'ALERT'
    ELSE 'NORMAL'
  END AS epi_status_code,
  CASE
    WHEN NOT o.has_usable_denominator THEN 0
    WHEN o.data_completeness_flag = 'INCOMPLETE_PERIOD_COVERAGE' THEN 0
    WHEN b.baseline_n < 3 THEN 0
    WHEN o.incidence_per_1k_population >= b.baseline_mean_per_1k_population + (2 * b.baseline_stddev_per_1k_population) THEN 3
    WHEN o.incidence_per_1k_population >= b.alert_threshold_p75_per_1k_population THEN 2
    ELSE 1
  END AS epi_status_rank,
  'rolling_prior_5_year_same_district_annual_min3' AS threshold_method,
  o.population_quality_flag,
  o.data_completeness_flag,
  o.has_usable_denominator,
  now() AS built_at
FROM observed o
JOIN baseline b
  ON b.year = o.year
 AND b.district_code = o.district_code;

CREATE UNIQUE INDEX malaria_epi_district_year_pk
  ON surveillance.malaria_epi_district_year (year, district_code);

CREATE INDEX malaria_epi_district_year_status_idx
  ON surveillance.malaria_epi_district_year (year, epi_status_code);

CREATE INDEX malaria_epi_district_year_quality_idx
  ON surveillance.malaria_epi_district_year (population_quality_flag, data_completeness_flag);

CREATE TABLE surveillance.malaria_epi_district_period AS
WITH observed AS (
  SELECT
    f.period_type,
    f.year,
    f.week AS period_number,
    f.period_start_date,
    f.district_code,
    f.district_name,
    f.governorate_name,
    f.district_mapping_status,
    f.district_source_name_status,
    f.hf_period_rows,
    f.hf_count,
    f.confirmed_cases AS period_confirmed_cases,
    f.district_population_year,
    f.has_district_population_denominator,
    f.district_fact_population_quality_flag AS population_quality_flag,
    CASE
      WHEN f.district_population_year IS NOT NULL AND f.district_population_year > 0
      THEN (f.confirmed_cases::numeric / f.district_population_year) * 1000
      ELSE NULL
    END AS period_incidence_per_1k_population,
    CASE
      WHEN f.period_type = 'W' AND f.week BETWEEN 1 AND 53 THEN 'OBSERVED_WEEK'
      WHEN f.period_type = 'M' AND f.week BETWEEN 1 AND 12 THEN 'OBSERVED_MONTH'
      ELSE 'INVALID_PERIOD_NUMBER'
    END AS data_completeness_flag,
    f.district_mapping_status = 'mapped'
      AND f.has_district_population_denominator
      AND f.district_population_year IS NOT NULL
      AND f.district_population_year > 0 AS has_usable_denominator
  FROM surveillance.malaria_district_period_fact f
),
baseline AS (
  SELECT
    t.period_type,
    t.year,
    t.period_number,
    t.district_code,
    t.year - 5 AS baseline_window_year_start,
    t.year - 1 AS baseline_window_year_end,
    min(b.year) AS baseline_year_start,
    max(b.year) AS baseline_year_end,
    count(b.period_incidence_per_1k_population) AS baseline_n,
    percentile_cont(0.5) WITHIN GROUP (ORDER BY b.period_incidence_per_1k_population)
      AS baseline_median_per_1k_population,
    percentile_cont(0.75) WITHIN GROUP (ORDER BY b.period_incidence_per_1k_population)
      AS alert_threshold_p75_per_1k_population,
    avg(b.period_incidence_per_1k_population)
      AS baseline_mean_per_1k_population,
    stddev_samp(b.period_incidence_per_1k_population)
      AS baseline_stddev_per_1k_population
  FROM observed t
  LEFT JOIN observed b
    ON b.period_type = t.period_type
   AND b.period_number = t.period_number
   AND b.district_code = t.district_code
   AND b.year BETWEEN t.year - 5 AND t.year - 1
   AND b.has_usable_denominator
   AND b.data_completeness_flag IN ('OBSERVED_WEEK', 'OBSERVED_MONTH')
  GROUP BY
    t.period_type,
    t.year,
    t.period_number,
    t.district_code
)
SELECT
  o.period_type,
  o.year,
  o.period_number,
  o.period_start_date,
  o.district_code,
  o.district_name,
  o.governorate_name,
  o.district_mapping_status,
  o.district_source_name_status,
  o.hf_period_rows,
  o.hf_count,
  o.period_confirmed_cases,
  o.district_population_year,
  o.period_incidence_per_1k_population,
  b.baseline_window_year_start,
  b.baseline_window_year_end,
  b.baseline_year_start,
  b.baseline_year_end,
  b.baseline_n,
  b.baseline_median_per_1k_population,
  b.alert_threshold_p75_per_1k_population,
  b.baseline_mean_per_1k_population,
  b.baseline_stddev_per_1k_population,
  CASE
    WHEN b.baseline_stddev_per_1k_population IS NOT NULL
    THEN b.baseline_mean_per_1k_population + (2 * b.baseline_stddev_per_1k_population)
    ELSE NULL
  END AS action_threshold_mean_plus_2sd_per_1k_population,
  CASE
    WHEN NOT o.has_usable_denominator THEN 'INSUFFICIENT_DENOMINATOR'
    WHEN o.data_completeness_flag = 'INVALID_PERIOD_NUMBER' THEN 'INVALID_PERIOD_NUMBER'
    WHEN b.baseline_n < 3 THEN 'INSUFFICIENT_BASELINE'
    WHEN o.period_incidence_per_1k_population >= b.baseline_mean_per_1k_population + (2 * b.baseline_stddev_per_1k_population) THEN 'EPIDEMIC'
    WHEN o.period_incidence_per_1k_population >= b.alert_threshold_p75_per_1k_population THEN 'ALERT'
    ELSE 'NORMAL'
  END AS epi_status_code,
  CASE
    WHEN NOT o.has_usable_denominator THEN 0
    WHEN o.data_completeness_flag = 'INVALID_PERIOD_NUMBER' THEN 0
    WHEN b.baseline_n < 3 THEN 0
    WHEN o.period_incidence_per_1k_population >= b.baseline_mean_per_1k_population + (2 * b.baseline_stddev_per_1k_population) THEN 3
    WHEN o.period_incidence_per_1k_population >= b.alert_threshold_p75_per_1k_population THEN 2
    ELSE 1
  END AS epi_status_rank,
  'rolling_prior_5_year_same_district_period_min3' AS threshold_method,
  o.population_quality_flag,
  o.data_completeness_flag,
  o.has_usable_denominator,
  now() AS built_at
FROM observed o
JOIN baseline b
  ON b.period_type = o.period_type
 AND b.year = o.year
 AND b.period_number = o.period_number
 AND b.district_code = o.district_code;

CREATE UNIQUE INDEX malaria_epi_district_period_pk
  ON surveillance.malaria_epi_district_period (period_type, year, period_number, district_code);

CREATE INDEX malaria_epi_district_period_status_idx
  ON surveillance.malaria_epi_district_period (period_type, year, period_number, epi_status_code);

CREATE INDEX malaria_epi_district_period_quality_idx
  ON surveillance.malaria_epi_district_period (population_quality_flag, data_completeness_flag);

COMMIT;
