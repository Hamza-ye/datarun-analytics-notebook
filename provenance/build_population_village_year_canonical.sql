-- Build the minimal canonical village population-year layer.
--
-- Policy:
-- - Use customer CSV values for matched PPC/year rows when numeric, positive, and not sentinel-growth.
-- - Aggregate duplicate raw rows by PPC/year with an explicit quality flag.
-- - Fall back to existing dims population anchors using 2004-2022 CAGR where CSV is invalid/missing.
-- - Keep one canonical baseline row per reference PPC/year for 2020-2026.
-- - Preserve patch table across rebuilds; effective MV applies active patches.

BEGIN;

CREATE TABLE IF NOT EXISTS analytics.population_village_year_patch (
  patch_id bigserial PRIMARY KEY,
  ppc_code text NOT NULL,
  year integer NOT NULL,
  patched_population_value numeric NOT NULL,
  patch_reason text NOT NULL,
  approved_by text,
  approved_at timestamptz,
  active boolean NOT NULL DEFAULT true,
  created_at timestamptz NOT NULL DEFAULT now(),
  CHECK (year BETWEEN 1900 AND 2100),
  CHECK (patched_population_value > 0)
);

CREATE INDEX IF NOT EXISTS population_village_year_patch_active_idx
  ON analytics.population_village_year_patch (ppc_code, year, active, created_at DESC);

DROP MATERIALIZED VIEW IF EXISTS analytics.mv_population_village_year_effective;
DROP TABLE IF EXISTS analytics.population_village_year_canonical;

CREATE TABLE analytics.population_village_year_canonical AS
WITH years AS (
  SELECT generate_series(2020, 2026)::int AS year
),
reference_ppc AS (
  SELECT
    ppc_code,
    max(location_pop2004)::numeric AS village_pop2004,
    max(location_pop2022)::numeric AS village_pop2022,
    max(hfs_pop2004)::numeric AS hfs_pop2004,
    max(hfs_pop2022)::numeric AS hfs_pop2022,
    bool_or(in_villages) AS in_villages,
    bool_or(in_hfs) AS in_hfs
  FROM (
    SELECT
      NULLIF(trim(location_ppc_code::text), '') AS ppc_code,
      location_pop2004,
      location_pop2022,
      NULL::integer AS hfs_pop2004,
      NULL::integer AS hfs_pop2022,
      true AS in_villages,
      false AS in_hfs
    FROM dims.m_villages_locations
    WHERE NULLIF(trim(location_ppc_code::text), '') IS NOT NULL
    UNION ALL
    SELECT
      NULLIF(trim(ppc_code::text), '') AS ppc_code,
      NULL::integer AS location_pop2004,
      NULL::integer AS location_pop2022,
      pop2004 AS hfs_pop2004,
      pop2022 AS hfs_pop2022,
      false AS in_villages,
      true AS in_hfs
    FROM dims.hfs_catchments
    WHERE NULLIF(trim(ppc_code::text), '') IS NOT NULL
  ) r
  WHERE ppc_code <> '0'
  GROUP BY ppc_code
),
reference_years AS (
  SELECT
    r.ppc_code,
    y.year,
    COALESCE(r.village_pop2004, r.hfs_pop2004) AS ref_pop2004,
    COALESCE(r.village_pop2022, r.hfs_pop2022) AS ref_pop2022,
    r.in_villages,
    r.in_hfs
  FROM reference_ppc r
  CROSS JOIN years y
),
raw_valid_ppc AS (
  SELECT
    raw_row_id,
    NULLIF(trim(ppc_code), '') AS ppc_code,
    NULLIF(trim(id_code), '') AS id_code,
    NULLIF(trim(grwoth_rate), '') AS growth_rate_text,
    pop_2020,
    pop_2021,
    pop_2022,
    pop_2023,
    pop_2024,
    pop_2025,
    pop_2026,
    source_file_sha256
  FROM gis.population_villages_2026_raw
  WHERE NULLIF(trim(ppc_code), '') IS NOT NULL
    AND NULLIF(trim(ppc_code), '') <> '0'
),
raw_long AS (
  SELECT
    r.raw_row_id,
    r.ppc_code,
    r.id_code,
    r.source_file_sha256,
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
  FROM raw_valid_ppc r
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
raw_ppc_year AS (
  SELECT
    ppc_code,
    year,
    count(*) AS source_rows,
    count(*) FILTER (WHERE population_value IS NOT NULL) AS numeric_rows,
    count(*) FILTER (
      WHERE NULLIF(trim(population_text), '') IS NOT NULL
        AND population_value IS NULL
    ) AS nonnumeric_rows,
    count(*) FILTER (WHERE population_value <= 0) AS nonpositive_rows,
    count(*) FILTER (WHERE growth_rate_value = -1) AS sentinel_growth_rows,
    count(DISTINCT id_code) FILTER (WHERE id_code IS NOT NULL AND id_code <> '0') AS distinct_nonzero_id_codes,
    sum(population_value) FILTER (WHERE population_value > 0) AS population_sum_positive,
    max(source_file_sha256) AS source_file_sha256
  FROM raw_long
  GROUP BY ppc_code, year
),
selected AS (
  SELECT
    ry.ppc_code,
    ry.year,
    CASE
      WHEN raw.ppc_code IS NOT NULL
        AND raw.nonnumeric_rows = 0
        AND raw.sentinel_growth_rows = 0
        AND COALESCE(raw.population_sum_positive, 0) > 0
      THEN raw.population_sum_positive
      WHEN ry.ref_pop2004 IS NOT NULL
        AND ry.ref_pop2022 IS NOT NULL
        AND ry.ref_pop2004 > 0
        AND ry.ref_pop2022 > 0
      THEN round(
        ry.ref_pop2004 *
        power(ry.ref_pop2022 / NULLIF(ry.ref_pop2004, 0), (ry.year - 2004)::numeric / 18.0),
        6
      )
      ELSE NULL
    END AS population_value,
    CASE
      WHEN raw.ppc_code IS NOT NULL
        AND raw.nonnumeric_rows = 0
        AND raw.sentinel_growth_rows = 0
        AND COALESCE(raw.population_sum_positive, 0) > 0
      THEN 'customer_csv_2026'
      WHEN ry.ref_pop2004 IS NOT NULL
        AND ry.ref_pop2022 IS NOT NULL
        AND ry.ref_pop2004 > 0
        AND ry.ref_pop2022 > 0
      THEN 'dims_population_anchor'
      ELSE 'missing'
    END AS population_source,
    CASE
      WHEN raw.ppc_code IS NOT NULL
        AND raw.nonnumeric_rows = 0
        AND raw.sentinel_growth_rows = 0
        AND COALESCE(raw.population_sum_positive, 0) > 0
        AND raw.source_rows = 1
      THEN 'csv_2020_2026_single_ppc'
      WHEN raw.ppc_code IS NOT NULL
        AND raw.nonnumeric_rows = 0
        AND raw.sentinel_growth_rows = 0
        AND COALESCE(raw.population_sum_positive, 0) > 0
        AND raw.source_rows > 1
      THEN 'csv_2020_2026_ppc_sum'
      WHEN ry.ref_pop2004 IS NOT NULL
        AND ry.ref_pop2022 IS NOT NULL
        AND ry.ref_pop2004 > 0
        AND ry.ref_pop2022 > 0
        AND ry.year <= 2022
      THEN 'fallback_interpolated_2004_2022_cagr'
      WHEN ry.ref_pop2004 IS NOT NULL
        AND ry.ref_pop2022 IS NOT NULL
        AND ry.ref_pop2004 > 0
        AND ry.ref_pop2022 > 0
        AND ry.year > 2022
      THEN 'fallback_projected_2004_2022_cagr'
      ELSE 'missing_no_valid_population'
    END AS population_method,
    CASE
      WHEN raw.ppc_code IS NOT NULL
        AND raw.nonnumeric_rows = 0
        AND raw.sentinel_growth_rows = 0
        AND COALESCE(raw.population_sum_positive, 0) > 0
        AND raw.source_rows = 1
      THEN 'CSV_CLEAN_SINGLE_PPC'
      WHEN raw.ppc_code IS NOT NULL
        AND raw.nonnumeric_rows = 0
        AND raw.sentinel_growth_rows = 0
        AND COALESCE(raw.population_sum_positive, 0) > 0
        AND raw.source_rows > 1
      THEN 'CSV_DUPLICATE_PPC_AGGREGATED'
      WHEN raw.ppc_code IS NULL
      THEN 'FALLBACK_NO_CSV_MATCH'
      WHEN raw.nonnumeric_rows > 0
      THEN 'FALLBACK_CSV_NONNUMERIC'
      WHEN raw.sentinel_growth_rows > 0
      THEN 'FALLBACK_CSV_SENTINEL_GROWTH'
      WHEN COALESCE(raw.population_sum_positive, 0) <= 0
      THEN 'FALLBACK_CSV_NONPOSITIVE_POPULATION'
      ELSE 'FALLBACK_OTHER'
    END AS quality_flag,
    raw.source_rows,
    raw.numeric_rows,
    raw.nonnumeric_rows,
    raw.nonpositive_rows,
    raw.sentinel_growth_rows,
    raw.distinct_nonzero_id_codes,
    raw.source_file_sha256,
    ry.ref_pop2004,
    ry.ref_pop2022,
    ry.in_villages,
    ry.in_hfs
  FROM reference_years ry
  LEFT JOIN raw_ppc_year raw
    ON raw.ppc_code = ry.ppc_code
   AND raw.year = ry.year
)
SELECT
  ppc_code,
  year,
  population_value,
  population_source,
  population_method,
  quality_flag,
  population_value IS NOT NULL AND population_value > 0 AS use_in_denominator,
  source_rows,
  numeric_rows,
  nonnumeric_rows,
  nonpositive_rows,
  sentinel_growth_rows,
  distinct_nonzero_id_codes,
  source_file_sha256,
  ref_pop2004,
  ref_pop2022,
  in_villages,
  in_hfs,
  now() AS created_at
FROM selected;

ALTER TABLE analytics.population_village_year_canonical
  ADD CONSTRAINT population_village_year_canonical_pk
  PRIMARY KEY (ppc_code, year);

CREATE INDEX population_village_year_canonical_year_idx
  ON analytics.population_village_year_canonical (year);

CREATE INDEX population_village_year_canonical_quality_idx
  ON analytics.population_village_year_canonical (quality_flag, use_in_denominator);

CREATE MATERIALIZED VIEW analytics.mv_population_village_year_effective AS
WITH active_patch AS (
  SELECT DISTINCT ON (ppc_code, year)
    ppc_code,
    year,
    patched_population_value,
    patch_reason,
    approved_by,
    approved_at,
    created_at AS patch_created_at
  FROM analytics.population_village_year_patch
  WHERE active
  ORDER BY ppc_code, year, created_at DESC, patch_id DESC
)
SELECT
  c.ppc_code,
  c.year,
  COALESCE(p.patched_population_value, c.population_value) AS population_value,
  CASE WHEN p.ppc_code IS NOT NULL THEN 'patch' ELSE c.population_source END AS population_source,
  CASE WHEN p.ppc_code IS NOT NULL THEN 'manual_patch' ELSE c.population_method END AS population_method,
  CASE WHEN p.ppc_code IS NOT NULL THEN 'PATCHED' ELSE c.quality_flag END AS quality_flag,
  COALESCE(p.patched_population_value, c.population_value) IS NOT NULL
    AND COALESCE(p.patched_population_value, c.population_value) > 0 AS use_in_denominator,
  p.ppc_code IS NOT NULL AS is_patched,
  p.patch_reason,
  p.approved_by,
  p.approved_at,
  c.source_rows,
  c.numeric_rows,
  c.nonnumeric_rows,
  c.nonpositive_rows,
  c.sentinel_growth_rows,
  c.distinct_nonzero_id_codes,
  c.source_file_sha256,
  c.ref_pop2004,
  c.ref_pop2022,
  c.in_villages,
  c.in_hfs,
  c.created_at AS canonical_created_at
FROM analytics.population_village_year_canonical c
LEFT JOIN active_patch p
  ON p.ppc_code = c.ppc_code
 AND p.year = c.year
WITH DATA;

CREATE UNIQUE INDEX mv_population_village_year_effective_pk
  ON analytics.mv_population_village_year_effective (ppc_code, year);

CREATE INDEX mv_population_village_year_effective_year_idx
  ON analytics.mv_population_village_year_effective (year);

CREATE INDEX mv_population_village_year_effective_quality_idx
  ON analytics.mv_population_village_year_effective (quality_flag, use_in_denominator);

COMMIT;
