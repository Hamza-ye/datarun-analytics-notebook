-- Validation checks for the malaria surveillance analytical surfaces.

WITH checks AS (
  SELECT
    'base' AS section,
    'raw_row_count' AS metric,
    (SELECT count(*)::text FROM surveillance_audit.population_villages_2026_raw) AS actual,
    CASE
      WHEN (SELECT count(*) FROM surveillance_audit.population_villages_2026_raw) = 153725 THEN 'PASS'
      ELSE 'WARN'
    END AS status,
    'Customer CSV raw rows adopted into surveillance' AS notes
  UNION ALL
  SELECT
    'base',
    'hf_catchment_bridge_rows',
    (SELECT count(*)::text FROM surveillance_audit.hf_catchment_bridge),
    CASE
      WHEN (SELECT count(*) FROM surveillance_audit.hf_catchment_bridge) = (SELECT count(*) FROM analytics.mv_hf_catchments_surface) THEN 'PASS'
      ELSE 'FAIL'
    END,
    'Bridge rows vs historical analytics catchment MV'
  UNION ALL
  SELECT
    'base',
    'population_village_year_rows',
    (SELECT count(*)::text FROM surveillance_audit.population_village_year),
    CASE
      WHEN (SELECT count(*) FROM surveillance_audit.population_village_year) = (
        SELECT count(DISTINCT ppc_code) * count(DISTINCT year)
        FROM surveillance_audit.population_village_year
      )
      THEN 'PASS'
      ELSE 'WARN'
    END,
    'Expected one row per PPC per accepted denominator year'
  UNION ALL
  SELECT
    'base',
    'population_village_year_range',
    jsonb_build_object(
      'min_year', min(year),
      'max_year', max(year)
    )::text,
    CASE WHEN min(year) = 2018 AND max(year) = 2026 THEN 'PASS' ELSE 'FAIL' END,
    'Current denominator surface year range'
  FROM surveillance_audit.population_village_year
  UNION ALL
  SELECT
    'base',
    'population_village_year_zero_ppc',
    count(*)::text,
    CASE WHEN count(*) = 0 THEN 'PASS' ELSE 'FAIL' END,
    'PPC code 0 should be excluded from population denominator construction'
  FROM surveillance_audit.population_village_year
  WHERE ppc_code = '0'
  UNION ALL
  SELECT
    'base',
    'population_ppc_hf_year_rows',
    (SELECT count(*)::text FROM surveillance_audit.population_ppc_hf_year),
    CASE WHEN (SELECT count(*) FROM surveillance_audit.population_ppc_hf_year) > 0 THEN 'PASS' ELSE 'FAIL' END,
    'PPC-HF-year allocation rows'
  UNION ALL
  SELECT
    'base',
    'population_hf_year_rows',
    (SELECT count(*)::text FROM surveillance_audit.population_hf_year),
    CASE WHEN (SELECT count(*) FROM surveillance_audit.population_hf_year) > 0 THEN 'PASS' ELSE 'FAIL' END,
    'HF-year population rows'
  UNION ALL
  SELECT
    'base',
    'population_district_year_rows',
    (SELECT count(*)::text FROM surveillance_audit.population_district_year),
    CASE WHEN (SELECT count(*) FROM surveillance_audit.population_district_year) > 0 THEN 'PASS' ELSE 'FAIL' END,
    'District-year population rows'
  UNION ALL
  SELECT
    'base',
    'malaria_period_source_rows',
    (SELECT count(*)::text FROM surveillance_audit.malaria_period_source),
    CASE WHEN (SELECT count(*) FROM surveillance_audit.malaria_period_source) > 0 THEN 'PASS' ELSE 'FAIL' END,
    'Canonical source-normalized malaria rows'
  UNION ALL
  SELECT
    'base',
    'malaria_hf_period_fact_rows',
    (SELECT count(*)::text FROM surveillance.malaria_hf_period_fact),
    CASE
      WHEN (SELECT count(*) FROM surveillance.malaria_hf_period_fact) = (SELECT count(*) FROM surveillance_audit.malaria_period_source) THEN 'PASS'
      ELSE 'FAIL'
    END,
    'Fact rows vs source-normalized malaria rows'
  UNION ALL
  SELECT
    'base',
    'malaria_hf_year_fact_rows',
    (SELECT count(*)::text FROM surveillance.malaria_hf_year_fact),
    CASE WHEN (SELECT count(*) FROM surveillance.malaria_hf_year_fact) > 0 THEN 'PASS' ELSE 'FAIL' END,
    'HF-year metric fact rows'
  UNION ALL
  SELECT
    'base',
    'malaria_hf_year_fact_matches_hf_period_grain',
    jsonb_build_object(
      'hf_year_rows', (SELECT count(*) FROM surveillance.malaria_hf_year_fact),
      'hf_period_distinct_year_hf', (
        SELECT count(*)
        FROM (
          SELECT year, hf_code
          FROM surveillance.malaria_hf_period_fact
          GROUP BY year, hf_code
        ) g
      )
    )::text,
    CASE
      WHEN (SELECT count(*) FROM surveillance.malaria_hf_year_fact) = (
        SELECT count(*)
        FROM (
          SELECT year, hf_code
          FROM surveillance.malaria_hf_period_fact
          GROUP BY year, hf_code
        ) g
      )
      THEN 'PASS'
      ELSE 'FAIL'
    END,
    'One HF-year row per HF-period year/HF grain'
  UNION ALL
  SELECT
    'base',
    'malaria_hf_period_fact_source_abbrev_columns',
    count(*)::text,
    CASE WHEN count(*) = 0 THEN 'PASS' ELSE 'FAIL' END,
    'HF-period fact should not expose source-abbreviation metric columns'
  FROM information_schema.columns
  WHERE table_schema = 'surveillance'
    AND table_name = 'malaria_hf_period_fact'
    AND (
      column_name ~ '^(mls5|mgt5|fls5|fgt5|tf|pf)_'
      OR column_name IN ('pos_rdt', 'pos_mic', 'total_addmision', 'total_death_of_addmision', 'total_caes', 'mic_examined_total', 'mic_positive_total')
    )
  UNION ALL
  SELECT
    'base',
    'malaria_hf_period_fact_rate_columns',
    count(*)::text,
    CASE WHEN count(*) = 0 THEN 'PASS' ELSE 'FAIL' END,
    'HF-period fact should keep numerators/denominators and leave display rates to BI metrics/views'
  FROM information_schema.columns
  WHERE table_schema = 'surveillance'
    AND table_name = 'malaria_hf_period_fact'
    AND (
      column_name LIKE '%\_per\_%' ESCAPE '\'
      OR column_name LIKE '%\_ratio' ESCAPE '\'
      OR column_name LIKE '%\_rate' ESCAPE '\'
      OR column_name LIKE '%\_per_capita%' ESCAPE '\'
    )
  UNION ALL
  SELECT
    'base',
    'malaria_hf_period_fact_governorate_name_alias',
    count(*)::text,
    CASE WHEN count(*) = 1 THEN 'PASS' ELSE 'FAIL' END,
    'HF-period fact should expose governorate_name as the BI-facing governorate dimension'
  FROM information_schema.columns
  WHERE table_schema = 'surveillance'
    AND table_name = 'malaria_hf_period_fact'
    AND column_name = 'governorate_name'
  UNION ALL
  SELECT
    'base',
    'malaria_hf_period_fact_governorate_alias_parity',
    count(*)::text,
    CASE WHEN count(*) = 0 THEN 'PASS' ELSE 'FAIL' END,
    'Compatibility gov_name and BI-facing governorate_name should stay identical until gov_name is retired'
  FROM surveillance.malaria_hf_period_fact
  WHERE gov_name IS DISTINCT FROM governorate_name
  UNION ALL
  SELECT
    'scope',
    'malaria_hf_period_fact_program_scope_values',
    count(*)::text,
    CASE WHEN count(*) = 0 THEN 'PASS' ELSE 'FAIL' END,
    'HF-period program scope outside accepted values'
  FROM surveillance.malaria_hf_period_fact
  WHERE program_scope NOT IN (
    'current_nmcp_scope',
    'outside_current_scope',
    'unresolved_scope',
    'other_scope'
  )
  UNION ALL
  SELECT
    'scope',
    'reporting_hf_scope_status_rows',
    (SELECT count(*)::text FROM surveillance_audit.reporting_hf_scope_status),
    CASE WHEN (SELECT count(*) FROM surveillance_audit.reporting_hf_scope_status) > 0 THEN 'PASS' ELSE 'FAIL' END,
    'Effective/reporting-continuity scope audit rows'
  UNION ALL
  SELECT
    'scope',
    'reporting_hf_catchment_status_rows',
    (SELECT count(*)::text FROM surveillance_audit.reporting_hf_catchment_status),
    CASE WHEN (SELECT count(*) FROM surveillance_audit.reporting_hf_catchment_status) > 0 THEN 'PASS' ELSE 'FAIL' END,
    'Reporting HF catchment mapping QA rows'
  UNION ALL
  SELECT
    'scope',
    'malaria_hf_period_fact_source_era_values',
    count(*)::text,
    CASE WHEN count(*) = 0 THEN 'PASS' ELSE 'FAIL' END,
    'HF-period source era outside accepted values'
  FROM surveillance.malaria_hf_period_fact
  WHERE source_era NOT IN (
    'legacy_monthly_2011_2016',
    'transition_total_only_2017',
    'legacy_weekly_2018_2022',
    'current_post_2023_weekly',
    'unclassified_source_era'
  )
  UNION ALL
  SELECT
    'scope',
    'malaria_hf_period_fact_mapping_status_values',
    count(*)::text,
    CASE WHEN count(*) = 0 THEN 'PASS' ELSE 'FAIL' END,
    'HF-period mapping status outside accepted values'
  FROM surveillance.malaria_hf_period_fact
  WHERE district_mapping_status NOT IN (
    'mapped',
    'unresolved_district_code',
    'blank_source_district_code'
  )
    OR hf_mapping_status NOT IN (
      'mapped',
      'unresolved_hf_code',
      'blank_source_hf_code'
    )
    OR (
      district_source_name_status IS NOT NULL
      AND district_source_name_status NOT IN (
        'source_name_matches_mapping',
        'source_name_variant'
      )
    )
  UNION ALL
  SELECT
    'scope',
    'malaria_hf_period_fact_unresolved_labels',
    count(*)::text,
    CASE WHEN count(*) = 0 THEN 'PASS' ELSE 'FAIL' END,
    'Unresolved source district rows should use neutral BI labels; raw post names belong in QA tables'
  FROM surveillance.malaria_hf_period_fact
  WHERE district_mapping_status <> 'mapped'
    AND (
      district_name IS DISTINCT FROM 'Unresolved source district'
      OR gov_name IS DISTINCT FROM 'Unresolved source governorate'
    )
  UNION ALL
  SELECT
    'scope',
    'malaria_hf_year_fact_program_scope_values',
    count(*)::text,
    CASE WHEN count(*) = 0 THEN 'PASS' ELSE 'FAIL' END,
    'HF-year program scope outside accepted values'
  FROM surveillance.malaria_hf_year_fact
  WHERE program_scope NOT IN (
    'current_nmcp_scope',
    'outside_current_scope',
    'unresolved_scope',
    'other_scope'
  )
  UNION ALL
  SELECT
    'scope',
    'malaria_hf_year_fact_source_era_values',
    count(*)::text,
    CASE WHEN count(*) = 0 THEN 'PASS' ELSE 'FAIL' END,
    'HF-year source era outside accepted values'
  FROM surveillance.malaria_hf_year_fact
  WHERE source_era NOT IN (
    'legacy_monthly_2011_2016',
    'transition_total_only_2017',
    'legacy_weekly_2018_2022',
    'current_post_2023_weekly',
    'unclassified_source_era'
  )
  UNION ALL
  SELECT
    'scope',
    'malaria_hf_year_fact_mapping_status_values',
    count(*)::text,
    CASE WHEN count(*) = 0 THEN 'PASS' ELSE 'FAIL' END,
    'HF-year mapping status outside accepted values'
  FROM surveillance.malaria_hf_year_fact
  WHERE district_mapping_status NOT IN (
    'mapped',
    'unresolved_district_code',
    'blank_source_district_code'
  )
    OR hf_mapping_status NOT IN (
      'mapped',
      'unresolved_hf_code',
      'blank_source_hf_code'
    )
    OR (
      district_source_name_status IS NOT NULL
      AND district_source_name_status NOT IN (
        'source_name_matches_mapping',
        'source_name_variant'
      )
    )
  UNION ALL
  SELECT
    'scope',
    'malaria_hf_year_fact_unresolved_labels',
    count(*)::text,
    CASE WHEN count(*) = 0 THEN 'PASS' ELSE 'FAIL' END,
    'Unresolved source district HF-year rows should use neutral BI labels'
  FROM surveillance.malaria_hf_year_fact
  WHERE district_mapping_status <> 'mapped'
    AND (
      district_name IS DISTINCT FROM 'Unresolved source district'
      OR governorate_name IS DISTINCT FROM 'Unresolved source governorate'
    )
  UNION ALL
  SELECT
    'duplicates',
    'hf_catchment_bridge',
    count(*)::text,
    CASE WHEN count(*) = 0 THEN 'PASS' ELSE 'FAIL' END,
    'Duplicate catchment_id rows'
  FROM (
    SELECT catchment_id
    FROM surveillance_audit.hf_catchment_bridge
    GROUP BY catchment_id
    HAVING count(*) > 1
  ) d
  UNION ALL
  SELECT
    'duplicates',
    'population_village_year',
    count(*)::text,
    CASE WHEN count(*) = 0 THEN 'PASS' ELSE 'FAIL' END,
    'Duplicate ppc_code/year rows'
  FROM (
    SELECT ppc_code, year
    FROM surveillance_audit.population_village_year
    GROUP BY ppc_code, year
    HAVING count(*) > 1
  ) d
  UNION ALL
  SELECT
    'duplicates',
    'population_ppc_hf_year',
    count(*)::text,
    CASE WHEN count(*) = 0 THEN 'PASS' ELSE 'FAIL' END,
    'Duplicate ppc_code/hf_code/year rows'
  FROM (
    SELECT ppc_code, hf_code, year
    FROM surveillance_audit.population_ppc_hf_year
    GROUP BY ppc_code, hf_code, year
    HAVING count(*) > 1
  ) d
  UNION ALL
  SELECT
    'duplicates',
    'population_hf_year',
    count(*)::text,
    CASE WHEN count(*) = 0 THEN 'PASS' ELSE 'FAIL' END,
    'Duplicate hf_code/year rows'
  FROM (
    SELECT hf_code, year
    FROM surveillance_audit.population_hf_year
    GROUP BY hf_code, year
    HAVING count(*) > 1
  ) d
  UNION ALL
  SELECT
    'duplicates',
    'population_district_year',
    count(*)::text,
    CASE WHEN count(*) = 0 THEN 'PASS' ELSE 'FAIL' END,
    'Duplicate district_code/year rows'
  FROM (
    SELECT district_code_nmcp, year
    FROM surveillance_audit.population_district_year
    GROUP BY district_code_nmcp, year
    HAVING count(*) > 1
  ) d
  UNION ALL
  SELECT
    'duplicates',
    'malaria_hf_period_fact',
    count(*)::text,
    CASE WHEN count(*) = 0 THEN 'PASS' ELSE 'FAIL' END,
    'Duplicate period_type/year/week/hf_code rows'
  FROM (
    SELECT period_type, year, week, hf_code
    FROM surveillance.malaria_hf_period_fact
    GROUP BY period_type, year, week, hf_code
    HAVING count(*) > 1
  ) d
  UNION ALL
  SELECT
    'duplicates',
    'malaria_hf_year_fact',
    count(*)::text,
    CASE WHEN count(*) = 0 THEN 'PASS' ELSE 'FAIL' END,
    'Duplicate year/hf_code rows'
  FROM (
    SELECT year, hf_code
    FROM surveillance.malaria_hf_year_fact
    GROUP BY year, hf_code
    HAVING count(*) > 1
  ) d
  UNION ALL
  SELECT
    'metric_boundary',
    'hf_year_metric_status_values',
    count(*)::text,
    CASE WHEN count(*) = 0 THEN 'PASS' ELSE 'FAIL' END,
    'HF-year metric status outside accepted classes'
  FROM surveillance.malaria_hf_year_fact
  WHERE case_population_metric_status NOT IN ('eligible', 'eligible_with_warning', 'counts_only')
  UNION ALL
  SELECT
    'metric_boundary',
    'hf_year_counts_only_rate_columns',
    count(*)::text,
    CASE WHEN count(*) = 0 THEN 'PASS' ELSE 'FAIL' END,
    'Counts-only HF-year rows should not expose case/population rates'
  FROM surveillance.malaria_hf_year_fact
  WHERE case_population_metric_status = 'counts_only'
    AND (
      confirmed_cases_per_capita IS NOT NULL
      OR confirmed_cases_per_1k_population IS NOT NULL
      OR confirmed_cases_per_100k_population IS NOT NULL
    )
  UNION ALL
  SELECT
    'metric_boundary',
    'hf_year_denominator_mismatch',
    count(*)::text,
    CASE WHEN count(*) = 0 THEN 'PASS' ELSE 'FAIL' END,
    'HF-year denominator differs from surveillance_audit.population_hf_year where denominator row exists'
  FROM surveillance.malaria_hf_year_fact y
  JOIN surveillance_audit.population_hf_year p
    ON p.year = y.year
   AND p.hf_code = y.hf_code
  WHERE y.hf_population_year IS DISTINCT FROM p.hf_population_year
  UNION ALL
  SELECT
    'metric_boundary',
    'hf_year_denominator_counted_once',
    count(*)::text,
    CASE WHEN count(*) = 0 THEN 'PASS' ELSE 'FAIL' END,
    'HF-year denominator should match one max denominator per HF-year from HF-period rows'
  FROM (
    SELECT
      p.year,
      p.hf_code,
      max(p.hf_population_year) AS period_hf_population_year
    FROM surveillance.malaria_hf_period_fact p
    GROUP BY p.year, p.hf_code
  ) hp
  JOIN surveillance.malaria_hf_year_fact y
    ON y.year = hp.year
   AND y.hf_code = hp.hf_code
  WHERE y.hf_population_year IS DISTINCT FROM hp.period_hf_population_year
  UNION ALL
  SELECT
    'coverage',
    'hf_catchment_bridge_zero_ppc_rows',
    count(*)::text,
    'INFO',
    'Source catchment bridge rows retained with PPC code 0'
  FROM surveillance_audit.hf_catchment_bridge
  WHERE ppc_code = '0'
),
catchment_old_surface AS (
  SELECT
    catchment_id,
    facility_code_resolved,
    facility_code_source,
    facility_match_ok,
    facility_name,
    facility_type,
    facility_owner,
    district_code_nmcp,
    district_name,
    gov_name,
    ppc_code,
    location_pop2004,
    location_pop2022,
    urban_rural_id,
    urban_rural_name,
    source_hf_code,
    source_hf_code_link
  FROM analytics.mv_hf_catchments_surface
),
catchment_new_bridge AS (
  SELECT
    catchment_id,
    facility_code_resolved,
    facility_code_source,
    facility_match_ok,
    facility_name,
    facility_type,
    facility_owner,
    district_code_nmcp,
    district_name,
    gov_name,
    ppc_code,
    location_pop2004,
    location_pop2022,
    urban_rural_id,
    urban_rural_name,
    source_hf_code,
    source_hf_code_link
  FROM surveillance_audit.hf_catchment_bridge
),
catchment_old_minus_new AS (
  SELECT * FROM catchment_old_surface
  EXCEPT
  SELECT * FROM catchment_new_bridge
),
catchment_new_minus_old AS (
  SELECT * FROM catchment_new_bridge
  EXCEPT
  SELECT * FROM catchment_old_surface
),
sum_parity AS (
  SELECT
    COALESCE(s.year, f.year) AS year,
    COALESCE(s.confirmed_cases, 0) AS src_confirmed_cases,
    COALESCE(f.confirmed_cases, 0) AS fact_confirmed_cases,
    COALESCE(s.rdt_examined_total, 0) AS src_rdt_examined_total,
    COALESCE(f.rdt_examined_total, 0) AS fact_rdt_examined_total,
    COALESCE(s.pos_rdt, 0) AS src_pos_rdt,
    COALESCE(f.rdt_positive_cases, 0) AS fact_rdt_positive_cases,
    COALESCE(f.rdt_positive_total, 0) AS fact_rdt_positive_total,
    COALESCE(s.mic_examined_total, 0) AS src_mic_examined_total,
    COALESCE(f.microscopy_examined_total, 0) AS fact_microscopy_examined_total,
    COALESCE(s.pos_mic, 0) AS src_pos_mic,
    COALESCE(f.microscopy_positive_cases, 0) AS fact_microscopy_positive_cases,
    COALESCE(f.microscopy_positive_total, 0) AS fact_microscopy_positive_total,
    COALESCE(s.probable_cases, 0) AS src_probable_cases,
    COALESCE(f.probable_cases, 0) AS fact_probable_cases,
    COALESCE(s.total_addmision, 0) AS src_total_addmision,
    COALESCE(f.inpatient_admissions, 0) AS fact_inpatient_admissions,
    COALESCE(s.total_death_of_addmision, 0) AS src_total_death_of_addmision,
    COALESCE(f.inpatient_deaths, 0) AS fact_inpatient_deaths
  FROM (
    SELECT
      year,
      sum(confirmed_cases) AS confirmed_cases,
      sum(rdt_examined_total) AS rdt_examined_total,
      sum(pos_rdt) AS pos_rdt,
      sum(mic_examined_total) AS mic_examined_total,
      sum(pos_mic) AS pos_mic,
      sum(probable_cases) AS probable_cases,
      sum(total_addmision) AS total_addmision,
      sum(total_death_of_addmision) AS total_death_of_addmision
    FROM surveillance_audit.malaria_period_source
    GROUP BY year
  ) s
  FULL JOIN (
    SELECT
      year,
      sum(confirmed_cases) AS confirmed_cases,
      sum(rdt_examined_total) AS rdt_examined_total,
      sum(rdt_positive_cases) AS rdt_positive_cases,
      sum(rdt_positive_total) AS rdt_positive_total,
      sum(microscopy_examined_total) AS microscopy_examined_total,
      sum(microscopy_positive_cases) AS microscopy_positive_cases,
      sum(microscopy_positive_total) AS microscopy_positive_total,
      sum(probable_cases) AS probable_cases,
      sum(inpatient_admissions) AS inpatient_admissions,
      sum(inpatient_deaths) AS inpatient_deaths
    FROM surveillance.malaria_hf_period_fact
    GROUP BY year
  ) f
    ON f.year = s.year
),
allocation_reconciliation AS (
  SELECT
    p.year,
    round(sum(p.allocated_population_value), 6) AS ppc_allocated,
    round(h.hf_total, 6) AS hf_total,
    round(d.district_total, 6) AS district_total
  FROM surveillance_audit.population_ppc_hf_year p
  JOIN (
    SELECT year, sum(hf_population_year) AS hf_total
    FROM surveillance_audit.population_hf_year
    GROUP BY year
  ) h
    ON h.year = p.year
  JOIN (
    SELECT year, sum(district_population_year) AS district_total
    FROM surveillance_audit.population_district_year
    GROUP BY year
  ) d
    ON d.year = p.year
  GROUP BY p.year, h.hf_total, d.district_total
),
quality_profile AS (
  SELECT
    fact_population_quality_flag,
    count(*) AS rows,
    count(DISTINCT hf_code) AS hf_count,
    sum(confirmed_cases) AS total_confirmed_cases
  FROM surveillance.malaria_hf_period_fact
  GROUP BY fact_population_quality_flag
),
hf_year_metric_profile AS (
  SELECT
    case_population_metric_status,
    case_population_metric_reason,
    count(*) AS rows,
    count(DISTINCT hf_code) AS hf_count,
    sum(confirmed_cases) AS total_confirmed_cases
  FROM surveillance.malaria_hf_year_fact
  GROUP BY case_population_metric_status, case_population_metric_reason
)
SELECT section, metric, actual, status, notes
FROM checks
UNION ALL
SELECT
  'catchment_bridge_parity',
  'old_minus_new',
  count(*)::text,
  CASE WHEN count(*) = 0 THEN 'PASS' ELSE 'FAIL' END,
  'Rows in old analytics catchment MV absent or different in surveillance bridge'
FROM catchment_old_minus_new
UNION ALL
SELECT
  'catchment_bridge_parity',
  'new_minus_old',
  count(*)::text,
  CASE WHEN count(*) = 0 THEN 'PASS' ELSE 'FAIL' END,
  'Rows in surveillance bridge absent or different in old analytics catchment MV'
FROM catchment_new_minus_old
UNION ALL
SELECT
  'sum_parity',
  year::text,
  jsonb_build_object(
    'confirmed_cases_diff', fact_confirmed_cases - src_confirmed_cases,
    'rdt_examined_total_diff', fact_rdt_examined_total - src_rdt_examined_total,
    'rdt_positive_diff', fact_rdt_positive_cases - src_pos_rdt,
    'rdt_positive_total_diff', fact_rdt_positive_total - src_pos_rdt,
    'microscopy_examined_total_diff', fact_microscopy_examined_total - src_mic_examined_total,
    'microscopy_positive_diff', fact_microscopy_positive_cases - src_pos_mic,
    'microscopy_positive_total_diff', fact_microscopy_positive_total - src_pos_mic,
    'probable_cases_diff', fact_probable_cases - src_probable_cases,
    'inpatient_admissions_diff', fact_inpatient_admissions - src_total_addmision,
    'inpatient_deaths_diff', fact_inpatient_deaths - src_total_death_of_addmision
  )::text,
  CASE
    WHEN fact_confirmed_cases = src_confirmed_cases
      AND fact_rdt_examined_total = src_rdt_examined_total
      AND fact_rdt_positive_cases = src_pos_rdt
      AND fact_rdt_positive_total = src_pos_rdt
      AND fact_microscopy_examined_total = src_mic_examined_total
      AND fact_microscopy_positive_cases = src_pos_mic
      AND fact_microscopy_positive_total = src_pos_mic
      AND fact_probable_cases = src_probable_cases
      AND fact_inpatient_admissions = src_total_addmision
      AND fact_inpatient_deaths = src_total_death_of_addmision
    THEN 'PASS'
    ELSE 'FAIL'
  END,
  'Metric sum parity against surveillance_audit.malaria_period_source'
FROM sum_parity
UNION ALL
SELECT
  'allocation_reconciliation',
  year::text,
  jsonb_build_object(
    'ppc_allocated', ppc_allocated,
    'hf_total', hf_total,
    'district_total', district_total
  )::text,
  CASE WHEN ppc_allocated = hf_total AND hf_total = district_total THEN 'PASS' ELSE 'FAIL' END,
  'Population totals reconcile across PPC-HF, HF, and district layers'
FROM allocation_reconciliation
UNION ALL
SELECT
  'quality_profile',
  fact_population_quality_flag,
  jsonb_build_object(
    'rows', rows,
    'hf_count', hf_count,
    'total_confirmed_cases', total_confirmed_cases
  )::text,
  'INFO',
  'Malaria HF-period rows by population quality flag'
FROM quality_profile
UNION ALL
SELECT
  'metric_profile',
  case_population_metric_status || ':' || case_population_metric_reason,
  jsonb_build_object(
    'rows', rows,
    'hf_count', hf_count,
    'total_confirmed_cases', total_confirmed_cases
  )::text,
  'INFO',
  'Malaria HF-year rows by case/population metric status'
FROM hf_year_metric_profile
ORDER BY section, metric;
