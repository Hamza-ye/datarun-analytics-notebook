-- Candidate assessment for Population_village_2026.csv raw import.
-- Scope: gis.population_villages_2026_raw -> PPC/year candidate denominators
-- plus comparison to existing village/catchment population references.

WITH raw AS (
  SELECT
    raw_row_id,
    NULLIF(trim(ppc_code), '') AS ppc_code_norm,
    NULLIF(trim(id_code), '') AS id_code_norm,
    NULLIF(trim(grwoth_rate), '') AS growth_rate_text,
    pop_2020,
    pop_2021,
    pop_2022,
    pop_2023,
    pop_2024,
    pop_2025,
    pop_2026
  FROM gis.population_villages_2026_raw
),
valid_ppc AS (
  SELECT *
  FROM raw
  WHERE ppc_code_norm IS NOT NULL
    AND ppc_code_norm <> '0'
),
raw_long AS (
  SELECT
    r.raw_row_id,
    r.ppc_code_norm,
    r.id_code_norm,
    r.growth_rate_text,
    y.year,
    y.population_text,
    CASE
      WHEN NULLIF(trim(y.population_text), '') ~ '^-?([0-9]+([.][0-9]*)?|[.][0-9]+)([eE][+-]?[0-9]+)?$'
      THEN trim(y.population_text)::numeric
      ELSE NULL
    END AS population_value,
    CASE
      WHEN NULLIF(trim(r.growth_rate_text), '') ~ '^-?([0-9]+([.][0-9]*)?|[.][0-9]+)([eE][+-]?[0-9]+)?$'
      THEN trim(r.growth_rate_text)::numeric
      ELSE NULL
    END AS growth_rate_value
  FROM valid_ppc r
  CROSS JOIN LATERAL (
    VALUES
      (2020, r.pop_2020),
      (2021, r.pop_2021),
      (2022, r.pop_2022),
      (2023, r.pop_2023),
      (2024, r.pop_2024),
      (2025, r.pop_2025),
      (2026, r.pop_2026)
  ) AS y(year, population_text)
),
ppc_year AS (
  SELECT
    ppc_code_norm,
    year,
    count(*) AS source_rows,
    count(*) FILTER (WHERE population_value IS NOT NULL) AS numeric_rows,
    count(*) FILTER (
      WHERE NULLIF(trim(population_text), '') IS NOT NULL
        AND population_value IS NULL
    ) AS nonnumeric_rows,
    count(*) FILTER (WHERE population_value = 0) AS zero_rows,
    sum(population_value) AS population_sum,
    min(population_value) AS population_min,
    max(population_value) AS population_max
  FROM raw_long
  GROUP BY ppc_code_norm, year
),
ppc_profile AS (
  SELECT
    ppc_code_norm,
    count(DISTINCT raw_row_id) AS source_rows,
    count(DISTINCT id_code_norm) FILTER (WHERE id_code_norm IS NOT NULL AND id_code_norm <> '0') AS distinct_nonzero_id_codes,
    count(*) FILTER (
      WHERE NULLIF(trim(growth_rate_text), '') IS NULL
    ) AS growth_blank_rows,
    count(*) FILTER (
      WHERE NULLIF(trim(growth_rate_text), '') IS NOT NULL
        AND growth_rate_value IS NULL
    ) AS growth_nonnumeric_rows,
    count(*) FILTER (WHERE growth_rate_value = -1) AS growth_negative_one_rows,
    min(growth_rate_value) AS growth_rate_min,
    max(growth_rate_value) AS growth_rate_max,
    bool_or(population_value IS NULL AND NULLIF(trim(population_text), '') IS NOT NULL) AS has_nonnumeric_population,
    bool_or(population_value = 0) AS has_zero_population
  FROM raw_long
  GROUP BY ppc_code_norm
),
villages_ref AS (
  SELECT
    NULLIF(trim(location_ppc_code::text), '') AS ppc_code_norm,
    max(location_pop2004)::numeric AS location_pop2004,
    max(location_pop2022)::numeric AS location_pop2022,
    count(*) AS reference_rows
  FROM dims.m_villages_locations
  WHERE NULLIF(trim(location_ppc_code::text), '') IS NOT NULL
  GROUP BY NULLIF(trim(location_ppc_code::text), '')
),
hfs_ref AS (
  SELECT
    NULLIF(trim(ppc_code::text), '') AS ppc_code_norm,
    max(pop2004)::numeric AS hfs_pop2004_max,
    max(pop2022)::numeric AS hfs_pop2022_max,
    count(*) AS catchment_rows
  FROM dims.hfs_catchments
  WHERE NULLIF(trim(ppc_code::text), '') IS NOT NULL
  GROUP BY NULLIF(trim(ppc_code::text), '')
),
ppc_joined AS (
  SELECT
    p.ppc_code_norm,
    p.source_rows,
    p.distinct_nonzero_id_codes,
    p.growth_blank_rows,
    p.growth_nonnumeric_rows,
    p.growth_negative_one_rows,
    p.growth_rate_min,
    p.growth_rate_max,
    p.has_nonnumeric_population,
    p.has_zero_population,
    y2022.population_sum AS raw_pop2022_sum,
    y2026.population_sum AS raw_pop2026_sum,
    y2022.nonnumeric_rows AS raw_pop2022_nonnumeric_rows,
    y2026.nonnumeric_rows AS raw_pop2026_nonnumeric_rows,
    v.location_pop2004,
    v.location_pop2022,
    v.reference_rows AS village_reference_rows,
    h.hfs_pop2004_max,
    h.hfs_pop2022_max,
    h.catchment_rows,
    CASE
      WHEN v.ppc_code_norm IS NULL AND h.ppc_code_norm IS NULL THEN 'UNMATCHED_TO_REFERENCE'
      WHEN p.has_nonnumeric_population THEN 'HAS_NONNUMERIC_POPULATION'
      WHEN p.has_zero_population THEN 'HAS_ZERO_POPULATION'
      WHEN p.growth_negative_one_rows > 0 THEN 'HAS_SENTINEL_GROWTH'
      WHEN p.source_rows > 1 THEN 'DUPLICATE_PPC_AGGREGATE_NEEDED'
      ELSE 'CLEAN_SINGLE_PPC'
    END AS primary_quality_class,
    CASE
      WHEN v.location_pop2022 IS NULL OR y2022.population_sum IS NULL THEN NULL
      ELSE abs(y2022.population_sum - v.location_pop2022)
    END AS abs_diff_raw_vs_village_2022,
    CASE
      WHEN v.location_pop2022 IS NULL OR v.location_pop2022 = 0 OR y2022.population_sum IS NULL THEN NULL
      ELSE abs(y2022.population_sum - v.location_pop2022) / v.location_pop2022
    END AS pct_diff_raw_vs_village_2022
  FROM ppc_profile p
  LEFT JOIN ppc_year y2022
    ON y2022.ppc_code_norm = p.ppc_code_norm
   AND y2022.year = 2022
  LEFT JOIN ppc_year y2026
    ON y2026.ppc_code_norm = p.ppc_code_norm
   AND y2026.year = 2026
  LEFT JOIN villages_ref v
    ON v.ppc_code_norm = p.ppc_code_norm
  LEFT JOIN hfs_ref h
    ON h.ppc_code_norm = p.ppc_code_norm
),
summary AS (
  SELECT
    count(*) AS ppc_count,
    count(*) FILTER (WHERE village_reference_rows IS NOT NULL) AS ppc_matching_village_reference,
    count(*) FILTER (WHERE catchment_rows IS NOT NULL) AS ppc_matching_hfs_reference,
    count(*) FILTER (WHERE village_reference_rows IS NULL AND catchment_rows IS NULL) AS ppc_unmatched_to_reference,
    count(*) FILTER (WHERE source_rows > 1) AS ppc_with_duplicate_source_rows,
    count(*) FILTER (WHERE has_nonnumeric_population) AS ppc_with_nonnumeric_population,
    count(*) FILTER (WHERE has_zero_population) AS ppc_with_zero_population,
    count(*) FILTER (WHERE growth_negative_one_rows > 0) AS ppc_with_sentinel_growth,
    count(*) FILTER (WHERE raw_pop2022_sum IS NOT NULL) AS ppc_with_raw_pop2022,
    count(*) FILTER (WHERE raw_pop2026_sum IS NOT NULL) AS ppc_with_raw_pop2026,
    sum(raw_pop2022_sum) AS total_raw_pop2022_sum,
    sum(raw_pop2026_sum) AS total_raw_pop2026_sum
  FROM ppc_joined
),
quality_class AS (
  SELECT
    primary_quality_class,
    count(*) AS ppc_count,
    sum(raw_pop2022_sum) AS raw_pop2022_sum,
    sum(raw_pop2026_sum) AS raw_pop2026_sum
  FROM ppc_joined
  GROUP BY primary_quality_class
),
diff_buckets AS (
  SELECT
    CASE
      WHEN pct_diff_raw_vs_village_2022 IS NULL THEN 'NO_COMPARISON'
      WHEN pct_diff_raw_vs_village_2022 <= 0.001 THEN 'LE_0_1_PCT'
      WHEN pct_diff_raw_vs_village_2022 <= 0.01 THEN 'LE_1_PCT'
      WHEN pct_diff_raw_vs_village_2022 <= 0.05 THEN 'LE_5_PCT'
      WHEN pct_diff_raw_vs_village_2022 <= 0.25 THEN 'LE_25_PCT'
      ELSE 'GT_25_PCT'
    END AS raw_vs_village_2022_diff_bucket,
    count(*) AS ppc_count,
    avg(pct_diff_raw_vs_village_2022) AS avg_pct_diff
  FROM ppc_joined
  GROUP BY 1
),
top_unmatched AS (
  SELECT
    ppc_code_norm,
    source_rows,
    raw_pop2022_sum,
    raw_pop2026_sum
  FROM ppc_joined
  WHERE village_reference_rows IS NULL
    AND catchment_rows IS NULL
  ORDER BY raw_pop2026_sum DESC NULLS LAST, source_rows DESC
  LIMIT 20
)
SELECT section, metric, actual, notes
FROM (
  SELECT
    'summary' AS section,
    'ppc_count' AS metric,
    s.ppc_count::text AS actual,
    'Distinct nonzero PPCs from raw import' AS notes
  FROM summary s
  UNION ALL SELECT 'summary', 'ppc_matching_village_reference', s.ppc_matching_village_reference::text, 'PPC exists in dims.m_villages_locations' FROM summary s
  UNION ALL SELECT 'summary', 'ppc_matching_hfs_reference', s.ppc_matching_hfs_reference::text, 'PPC exists in dims.hfs_catchments' FROM summary s
  UNION ALL SELECT 'summary', 'ppc_unmatched_to_reference', s.ppc_unmatched_to_reference::text, 'PPC not found in either reference' FROM summary s
  UNION ALL SELECT 'summary', 'ppc_with_duplicate_source_rows', s.ppc_with_duplicate_source_rows::text, 'PPC has more than one raw source row' FROM summary s
  UNION ALL SELECT 'summary', 'ppc_with_nonnumeric_population', s.ppc_with_nonnumeric_population::text, 'At least one population year is nonnumeric' FROM summary s
  UNION ALL SELECT 'summary', 'ppc_with_zero_population', s.ppc_with_zero_population::text, 'At least one population year is zero' FROM summary s
  UNION ALL SELECT 'summary', 'ppc_with_sentinel_growth', s.ppc_with_sentinel_growth::text, 'At least one growth rate value is -1' FROM summary s
  UNION ALL SELECT 'summary', 'ppc_with_raw_pop2022', s.ppc_with_raw_pop2022::text, 'PPC has numeric raw 2022 population sum' FROM summary s
  UNION ALL SELECT 'summary', 'ppc_with_raw_pop2026', s.ppc_with_raw_pop2026::text, 'PPC has numeric raw 2026 population sum' FROM summary s
  UNION ALL SELECT 'summary', 'total_raw_pop2022_sum', round(s.total_raw_pop2022_sum, 2)::text, 'Sum of numeric raw 2022 population by PPC' FROM summary s
  UNION ALL SELECT 'summary', 'total_raw_pop2026_sum', round(s.total_raw_pop2026_sum, 2)::text, 'Sum of numeric raw 2026 population by PPC' FROM summary s
  UNION ALL
  SELECT
    'quality_class',
    primary_quality_class,
    jsonb_build_object(
      'ppc_count', ppc_count,
      'raw_pop2022_sum', round(raw_pop2022_sum, 2),
      'raw_pop2026_sum', round(raw_pop2026_sum, 2)
    )::text,
    'Primary mutually exclusive quality class'
  FROM quality_class
  UNION ALL
  SELECT
    'diff_bucket',
    raw_vs_village_2022_diff_bucket,
    jsonb_build_object(
      'ppc_count', ppc_count,
      'avg_pct_diff', round(avg_pct_diff, 6)
    )::text,
    'Raw summed 2022 population compared with dims.m_villages_locations.location_pop2022'
  FROM diff_buckets
  UNION ALL
  SELECT
    'top_unmatched',
    ppc_code_norm,
    jsonb_build_object(
      'source_rows', source_rows,
      'raw_pop2022_sum', round(raw_pop2022_sum, 2),
      'raw_pop2026_sum', round(raw_pop2026_sum, 2)
    )::text,
    'Top unmatched PPCs by 2026 population'
  FROM top_unmatched
) report
ORDER BY section, metric;
