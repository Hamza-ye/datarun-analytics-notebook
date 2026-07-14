-- Refresh malaria surveillance denominator and fact surfaces.
--
-- The active surveillance layer uses refresh-built tables instead of
-- materialized views to keep dependencies explicit and avoid MV-on-MV cascades.
--
-- Prerequisite:
-- - run 07_build_malaria_period_source.sql first, or use
--   refresh_surveillance_surfaces.sh.

BEGIN;

CREATE SCHEMA IF NOT EXISTS surveillance;
CREATE SCHEMA IF NOT EXISTS surveillance_audit;

COMMENT ON SCHEMA surveillance IS
  'Malaria surveillance BI-facing analytical surfaces.';

COMMENT ON SCHEMA surveillance_audit IS
  'Surveillance source-normalized, denominator, patch, and QA rebuild tables.';

CREATE TABLE IF NOT EXISTS surveillance_audit.population_village_year_patch (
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
  ON surveillance_audit.population_village_year_patch (ppc_code, year, active, created_at DESC);

DO $$
BEGIN
  IF to_regclass('surveillance_audit.population_villages_2026_raw') IS NULL
    AND to_regclass('surveillance.population_villages_2026_raw') IS NOT NULL
  THEN
    EXECUTE 'CREATE TABLE surveillance_audit.population_villages_2026_raw (LIKE surveillance.population_villages_2026_raw INCLUDING ALL)';
    EXECUTE 'INSERT INTO surveillance_audit.population_villages_2026_raw SELECT * FROM surveillance.population_villages_2026_raw';
  END IF;

  IF to_regclass('surveillance.population_village_year_patch') IS NOT NULL
  THEN
    EXECUTE $migrate_patch$
      INSERT INTO surveillance_audit.population_village_year_patch (
        patch_id,
        ppc_code,
        year,
        patched_population_value,
        patch_reason,
        approved_by,
        approved_at,
        active,
        created_at
      )
      SELECT
        patch_id,
        ppc_code,
        year,
        patched_population_value,
        patch_reason,
        approved_by,
        approved_at,
        active,
        created_at
      FROM surveillance.population_village_year_patch
      ON CONFLICT (patch_id) DO NOTHING
    $migrate_patch$;

    PERFORM setval(
      pg_get_serial_sequence('surveillance_audit.population_village_year_patch', 'patch_id'),
      COALESCE((SELECT max(patch_id) FROM surveillance_audit.population_village_year_patch), 1),
      (SELECT count(*) > 0 FROM surveillance_audit.population_village_year_patch)
    );
  END IF;
END $$;

DROP TABLE IF EXISTS surveillance.malaria_hf_period_semantic_fact;
DROP TABLE IF EXISTS surveillance.malaria_hf_year_fact;
DROP TABLE IF EXISTS surveillance.malaria_hf_period_fact;
DROP TABLE IF EXISTS surveillance_audit.population_district_year;
DROP TABLE IF EXISTS surveillance_audit.population_hf_year;
DROP TABLE IF EXISTS surveillance_audit.population_ppc_hf_year;
DROP TABLE IF EXISTS surveillance_audit.population_village_year;
DROP TABLE IF EXISTS surveillance_audit.population_village_year_base;
DROP TABLE IF EXISTS surveillance_audit.reporting_hf_catchment_status;
DROP TABLE IF EXISTS surveillance_audit.reporting_hf_scope_status;
DROP TABLE IF EXISTS surveillance_audit.hf_catchment_bridge;

CREATE TABLE surveillance_audit.hf_catchment_bridge AS
WITH source AS (
  SELECT
    c.catchment_id,
    c.district_id_nmcp::text AS source_district_id_nmcp,
    c.hf_code::text AS source_hf_code,
    c.hf_code_link::text AS source_hf_code_link,
    c.hf_name AS source_hf_name,
    c.ppc_code::text AS ppc_code,
    c.urban_rural_id,
    c.urban_rural,
    c.gis_location_code,
    c.subdistrict_name,
    c.village_name,
    c.subvillage_name,
    c.ppd_name,
    c.settlement
  FROM dims.hfs_catchments c
),
resolved AS (
  SELECT
    s.catchment_id,
    s.source_district_id_nmcp,
    s.source_hf_code,
    s.source_hf_code_link,
    s.source_hf_name,
    s.ppc_code,
    s.urban_rural_id,
    s.urban_rural,
    s.gis_location_code,
    s.subdistrict_name,
    s.village_name,
    s.subvillage_name,
    s.ppd_name,
    s.settlement,
    dm.district_code_nmcp AS district_code_nmcp,
    dm.district_name_en AS district_name_nmcp,
    dm.gov_name_en AS gov_name_nmcp,
    hf_link.hf_code AS hf_code_link_norm,
    hf_link.hf_name AS hf_name_link,
    hf_link.hf_type AS hf_type_link,
    hf_link.hf_owner AS hf_owner_link,
    hf_source.hf_code AS source_hf_code_norm,
    hf_source.hf_name AS source_hf_name_match,
    hf_source.hf_type AS source_hf_type_match,
    hf_source.hf_owner AS source_hf_owner_match,
    v.location_pop2004,
    v.location_pop2022,
    v.location_urban_rural AS village_urban_rural
  FROM source s
  LEFT JOIN dims.dim_health_facilities hf_link
    ON hf_link.hf_code::text = s.source_hf_code_link
  LEFT JOIN dims.dim_health_facilities hf_source
    ON hf_source.hf_code::text = s.source_hf_code
  LEFT JOIN dims.district_codes_mapping dm
    ON dm.district_code_nmcp::text = s.source_district_id_nmcp
  LEFT JOIN dims.m_villages_locations v
    ON v.location_ppc_code::text = s.ppc_code
)
SELECT
  catchment_id,
  CASE
    WHEN source_hf_code_link IS NOT NULL AND hf_code_link_norm IS NOT NULL THEN source_hf_code_link
    ELSE concat('UNRESOLVED_HF_', catchment_id::text)
  END AS facility_code_resolved,
  CASE
    WHEN source_hf_code_link IS NOT NULL AND hf_code_link_norm IS NOT NULL THEN 'hf_code_link'
    ELSE 'unresolved'
  END AS facility_code_source,
  CASE
    WHEN source_hf_code_link IS NOT NULL AND hf_code_link_norm IS NOT NULL
    THEN true
    ELSE false
  END AS facility_match_ok,
  COALESCE(
    CASE
      WHEN source_hf_code_link IS NOT NULL AND hf_code_link_norm IS NOT NULL THEN hf_name_link
    END,
    source_hf_name
  ) AS facility_name,
  COALESCE(
    CASE
      WHEN source_hf_code_link IS NOT NULL AND hf_code_link_norm IS NOT NULL THEN hf_type_link
    END,
    NULL
  ) AS facility_type,
  COALESCE(
    CASE
      WHEN source_hf_code_link IS NOT NULL AND hf_code_link_norm IS NOT NULL THEN hf_owner_link
    END,
    NULL
  ) AS facility_owner,
  district_code_nmcp,
  district_name_nmcp AS district_name,
  gov_name_nmcp AS gov_name,
  ppc_code,
  location_pop2004,
  location_pop2022,
  urban_rural_id,
  urban_rural AS urban_rural_name,
  source_hf_code,
  source_hf_code_link,
  source_hf_code_norm IS NOT NULL AS source_hf_code_match_ok,
  source_hf_code_norm AS source_hf_code_match_hf_code,
  source_hf_name_match AS source_hf_code_match_hf_name,
  source_hf_type_match AS source_hf_code_match_hf_type,
  source_hf_owner_match AS source_hf_code_match_hf_owner,
  source_hf_code_norm IS NOT NULL
    AND hf_code_link_norm IS NOT NULL
    AND source_hf_code_norm::text <> hf_code_link_norm::text
    AS source_hf_code_conflicts_with_hf_code_link
FROM resolved;

ALTER TABLE surveillance_audit.hf_catchment_bridge
  ADD CONSTRAINT hf_catchment_bridge_pk PRIMARY KEY (catchment_id);

CREATE INDEX hf_catchment_bridge_analytics_key_idx
  ON surveillance_audit.hf_catchment_bridge (district_code_nmcp, facility_code_resolved);

CREATE INDEX hf_catchment_bridge_facility_idx
  ON surveillance_audit.hf_catchment_bridge (facility_code_resolved);

CREATE INDEX hf_catchment_bridge_ppc_idx
  ON surveillance_audit.hf_catchment_bridge (ppc_code);

CREATE TABLE surveillance_audit.reporting_hf_scope_status AS
WITH reporting AS (
  SELECT
    hf_code::text AS hf_code,
    min(hf_name) FILTER (WHERE hf_name IS NOT NULL) AS reporting_hf_name,
    min(hf_type) FILTER (WHERE hf_type IS NOT NULL) AS reporting_hf_type,
    min(hf_owner) FILTER (WHERE hf_owner IS NOT NULL) AS reporting_hf_owner,
    min(gov_name) FILTER (WHERE gov_name IS NOT NULL) AS reporting_gov_name,
    min(district_name) FILTER (WHERE district_name IS NOT NULL) AS reporting_district_name,
    min(year) AS first_report_year,
    max(year) AS last_report_year,
    bool_or(year <= 2021) AS reported_by_2021,
    bool_or(year > 2021) AS reported_after_2021,
    count(*) AS reporting_period_rows,
    sum(COALESCE(confirmed_cases, 0))::bigint AS confirmed_cases_all_years,
    sum(COALESCE(confirmed_cases, 0)) FILTER (WHERE year > 2021)::bigint AS confirmed_cases_after_2021
  FROM surveillance_audit.malaria_period_source
  WHERE hf_code IS NOT NULL
  GROUP BY hf_code::text
),
scoped AS (
  SELECT
    r.*,
    dhf.hf_name AS dim_hf_name,
    dhf.hf_type AS dim_hf_type,
    dhf.hf_owner AS dim_hf_owner,
    dhf.managing_program,
    CASE
      WHEN r.hf_code LIKE 'UNRESOLVED\_%' ESCAPE '\' OR dhf.hf_code IS NULL THEN 'unresolved_scope'
      WHEN dhf.managing_program = 'SANA''A' THEN 'current_nmcp_scope'
      WHEN dhf.managing_program = 'ADEN' THEN 'outside_current_scope'
      ELSE 'other_scope'
    END AS dimension_program_scope
  FROM reporting r
  LEFT JOIN dims.dim_health_facilities dhf
    ON dhf.hf_code::text = r.hf_code
)
SELECT
  hf_code,
  COALESCE(dim_hf_name, reporting_hf_name) AS hf_name,
  COALESCE(dim_hf_type, reporting_hf_type) AS hf_type,
  COALESCE(dim_hf_owner, reporting_hf_owner) AS hf_owner,
  reporting_gov_name,
  reporting_district_name,
  managing_program,
  dimension_program_scope,
  CASE
    WHEN dimension_program_scope = 'unresolved_scope' THEN 'unresolved_scope'
    WHEN reported_after_2021 THEN 'current_nmcp_scope'
    WHEN managing_program = 'SANA''A' THEN 'current_nmcp_scope'
    WHEN managing_program = 'ADEN' THEN 'outside_current_scope'
    ELSE 'other_scope'
  END AS effective_program_scope,
  CASE
    WHEN dimension_program_scope = 'unresolved_scope' THEN 'unresolved_or_synthetic_hf'
    WHEN reported_after_2021 THEN 'reported_after_2021_continuity'
    WHEN managing_program = 'SANA''A' THEN 'dim_managing_program_sanaa'
    WHEN managing_program = 'ADEN' THEN 'dim_managing_program_aden'
    ELSE 'dim_managing_program_other'
  END AS effective_program_scope_basis,
  CASE
    WHEN dimension_program_scope = 'unresolved_scope' THEN 'needs_hf_identity_review'
    WHEN reported_after_2021 AND managing_program IS DISTINCT FROM 'SANA''A'
    THEN 'review_dimension_scope_post_2021_reporting'
    ELSE 'no_review_required'
  END AS scope_review_status,
  first_report_year,
  last_report_year,
  reported_by_2021,
  reported_after_2021,
  reporting_period_rows,
  confirmed_cases_all_years,
  COALESCE(confirmed_cases_after_2021, 0) AS confirmed_cases_after_2021,
  now() AS built_at
FROM scoped;

ALTER TABLE surveillance_audit.reporting_hf_scope_status
  ADD CONSTRAINT reporting_hf_scope_status_pk PRIMARY KEY (hf_code);

CREATE INDEX reporting_hf_scope_status_effective_scope_idx
  ON surveillance_audit.reporting_hf_scope_status (effective_program_scope, scope_review_status);

CREATE TABLE surveillance_audit.reporting_hf_catchment_status AS
WITH reporting AS (
  SELECT
    m.hf_code::text AS hf_code,
    min(m.hf_name) FILTER (WHERE m.hf_name IS NOT NULL) AS reporting_hf_name,
    min(m.gov_name) FILTER (WHERE m.gov_name IS NOT NULL) AS reporting_gov_name,
    min(m.district_name) FILTER (WHERE m.district_name IS NOT NULL) AS reporting_district_name,
    min(m.year) AS first_report_year,
    max(m.year) AS last_report_year,
    bool_or(m.year <= 2021) AS reported_by_2021,
    bool_or(m.year > 2021) AS reported_after_2021,
    count(*) AS reporting_period_rows,
    sum(COALESCE(m.confirmed_cases, 0))::bigint AS confirmed_cases_all_years,
    sum(COALESCE(m.confirmed_cases, 0)) FILTER (WHERE m.year > 2021)::bigint AS confirmed_cases_after_2021
  FROM surveillance_audit.malaria_period_source m
  WHERE m.hf_code IS NOT NULL
  GROUP BY m.hf_code::text
),
bridge_by_link AS (
  SELECT
    source_hf_code_link::text AS hf_code,
    count(*) AS catchment_rows_by_hf_code_link,
    count(DISTINCT ppc_code) FILTER (WHERE ppc_code IS NOT NULL AND ppc_code <> '0') AS ppc_count_by_hf_code_link
  FROM surveillance_audit.hf_catchment_bridge
  WHERE source_hf_code_link IS NOT NULL
    AND facility_match_ok
  GROUP BY source_hf_code_link::text
),
bridge_by_source_hf_code AS (
  SELECT
    source_hf_code::text AS hf_code,
    count(*) AS catchment_rows_by_source_hf_code,
    count(DISTINCT ppc_code) FILTER (WHERE ppc_code IS NOT NULL AND ppc_code <> '0') AS ppc_count_by_source_hf_code
  FROM surveillance_audit.hf_catchment_bridge
  WHERE source_hf_code IS NOT NULL
    AND source_hf_code_match_ok
  GROUP BY source_hf_code::text
)
SELECT
  r.hf_code,
  COALESCE(scope.hf_name, dhf.hf_name, r.reporting_hf_name) AS hf_name,
  COALESCE(scope.hf_type, dhf.hf_type) AS hf_type,
  COALESCE(scope.hf_owner, dhf.hf_owner) AS hf_owner,
  r.reporting_gov_name,
  r.reporting_district_name,
  dhf.managing_program,
  scope.dimension_program_scope,
  scope.effective_program_scope,
  scope.effective_program_scope_basis,
  scope.scope_review_status,
  COALESCE(bl.catchment_rows_by_hf_code_link, 0) AS catchment_rows_by_hf_code_link,
  COALESCE(bl.ppc_count_by_hf_code_link, 0) AS ppc_count_by_hf_code_link,
  COALESCE(bs.catchment_rows_by_source_hf_code, 0) AS catchment_rows_by_source_hf_code,
  COALESCE(bs.ppc_count_by_source_hf_code, 0) AS ppc_count_by_source_hf_code,
  bl.hf_code IS NOT NULL AS has_hf_code_link_catchment,
  bs.hf_code IS NOT NULL AS has_source_hf_code_catchment_evidence,
  CASE
    WHEN r.hf_code LIKE 'UNRESOLVED\_%' ESCAPE '\' OR dhf.hf_code IS NULL
    THEN 'unresolved_or_synthetic_hf'
    WHEN bl.hf_code IS NOT NULL THEN 'linked_by_hf_code_link'
    WHEN bs.hf_code IS NOT NULL THEN 'missing_hf_code_link_has_hf_code_evidence'
    ELSE 'missing_hf_code_link_no_catchment_evidence'
  END AS catchment_mapping_status,
  CASE
    WHEN r.hf_code LIKE 'UNRESOLVED\_%' ESCAPE '\' OR dhf.hf_code IS NULL
    THEN 'resolve_hf_identity_first'
    WHEN bl.hf_code IS NOT NULL THEN 'no_action'
    WHEN bs.hf_code IS NOT NULL THEN 'review_code_system_collision_do_not_fallback'
    ELSE 'add_or_review_hf_code_link_catchment'
  END AS staff_action_hint,
  r.first_report_year,
  r.last_report_year,
  r.reported_by_2021,
  r.reported_after_2021,
  r.reporting_period_rows,
  r.confirmed_cases_all_years,
  COALESCE(r.confirmed_cases_after_2021, 0) AS confirmed_cases_after_2021,
  now() AS built_at
FROM reporting r
LEFT JOIN dims.dim_health_facilities dhf
  ON dhf.hf_code::text = r.hf_code
LEFT JOIN surveillance_audit.reporting_hf_scope_status scope
  ON scope.hf_code = r.hf_code
LEFT JOIN bridge_by_link bl
  ON bl.hf_code = r.hf_code
LEFT JOIN bridge_by_source_hf_code bs
  ON bs.hf_code = r.hf_code;

ALTER TABLE surveillance_audit.reporting_hf_catchment_status
  ADD CONSTRAINT reporting_hf_catchment_status_pk PRIMARY KEY (hf_code);

CREATE INDEX reporting_hf_catchment_status_mapping_idx
  ON surveillance_audit.reporting_hf_catchment_status (catchment_mapping_status, effective_program_scope);

CREATE TABLE surveillance_audit.population_village_year_base AS
WITH years AS (
  SELECT generate_series(2018, 2026)::int AS year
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
  FROM surveillance_audit.population_villages_2026_raw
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
      WHEN ry.ref_pop2004 IS NOT NULL
        AND ry.ref_pop2022 IS NOT NULL
        AND ry.ref_pop2004 > 0
        AND ry.ref_pop2022 > 0
      THEN 'dims_population_anchor'
      ELSE 'missing'
    END AS population_source,
    CASE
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
      WHEN ry.ref_pop2004 IS NOT NULL
        AND ry.ref_pop2022 IS NOT NULL
        AND ry.ref_pop2004 > 0
        AND ry.ref_pop2022 > 0
      THEN 'ANCHOR_CAGR_OK'
      ELSE 'MISSING_NO_VALID_POPULATION_ANCHORS'
    END AS quality_flag,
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
      WHEN ry.year < 2020
      THEN 'NO_CSV_YEAR_AVAILABLE'
      WHEN raw.ppc_code IS NULL
      THEN 'FALLBACK_NO_CSV_MATCH'
      WHEN raw.nonnumeric_rows > 0
      THEN 'FALLBACK_CSV_NONNUMERIC'
      WHEN raw.sentinel_growth_rows > 0
      THEN 'FALLBACK_CSV_SENTINEL_GROWTH'
      WHEN COALESCE(raw.population_sum_positive, 0) <= 0
      THEN 'FALLBACK_CSV_NONPOSITIVE_POPULATION'
      ELSE 'FALLBACK_OTHER'
    END AS raw_population_evidence_quality_flag,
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
  raw_population_evidence_quality_flag,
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
  now() AS built_at
FROM selected;

ALTER TABLE surveillance_audit.population_village_year_base
  ADD CONSTRAINT population_village_year_base_pk PRIMARY KEY (ppc_code, year);

CREATE INDEX population_village_year_base_year_idx
  ON surveillance_audit.population_village_year_base (year);

CREATE INDEX population_village_year_base_quality_idx
  ON surveillance_audit.population_village_year_base (quality_flag, use_in_denominator);

CREATE TABLE surveillance_audit.population_village_year AS
WITH active_patch AS (
  SELECT DISTINCT ON (ppc_code, year)
    ppc_code,
    year,
    patched_population_value,
    patch_reason,
    approved_by,
    approved_at,
    created_at AS patch_created_at
  FROM surveillance_audit.population_village_year_patch
  WHERE active
  ORDER BY ppc_code, year, created_at DESC, patch_id DESC
)
SELECT
  b.ppc_code,
  b.year,
  COALESCE(p.patched_population_value, b.population_value) AS population_value,
  CASE WHEN p.ppc_code IS NOT NULL THEN 'patch' ELSE b.population_source END AS population_source,
  CASE WHEN p.ppc_code IS NOT NULL THEN 'manual_patch' ELSE b.population_method END AS population_method,
  CASE WHEN p.ppc_code IS NOT NULL THEN 'PATCHED' ELSE b.quality_flag END AS quality_flag,
  CASE WHEN p.ppc_code IS NOT NULL THEN 'PATCHED' ELSE b.raw_population_evidence_quality_flag END AS raw_population_evidence_quality_flag,
  COALESCE(p.patched_population_value, b.population_value) IS NOT NULL
    AND COALESCE(p.patched_population_value, b.population_value) > 0 AS use_in_denominator,
  p.ppc_code IS NOT NULL AS is_patched,
  p.patch_reason,
  p.approved_by,
  p.approved_at,
  b.source_rows,
  b.numeric_rows,
  b.nonnumeric_rows,
  b.nonpositive_rows,
  b.sentinel_growth_rows,
  b.distinct_nonzero_id_codes,
  b.source_file_sha256,
  b.ref_pop2004,
  b.ref_pop2022,
  b.in_villages,
  b.in_hfs,
  b.built_at AS base_built_at,
  now() AS built_at
FROM surveillance_audit.population_village_year_base b
LEFT JOIN active_patch p
  ON p.ppc_code = b.ppc_code
 AND p.year = b.year;

ALTER TABLE surveillance_audit.population_village_year
  ADD CONSTRAINT population_village_year_pk PRIMARY KEY (ppc_code, year);

CREATE INDEX population_village_year_year_idx
  ON surveillance_audit.population_village_year (year);

CREATE INDEX population_village_year_quality_idx
  ON surveillance_audit.population_village_year (quality_flag, use_in_denominator);

CREATE TABLE surveillance_audit.population_ppc_hf_year AS
WITH ppc_hf_pairs AS (
  SELECT
    c.ppc_code::text AS ppc_code,
    c.facility_code_resolved AS hf_code,
    bool_or(c.facility_match_ok) AS facility_match_ok,
    count(*) AS catchment_rows,
    min(c.district_code_nmcp::text) FILTER (WHERE c.district_code_nmcp IS NOT NULL) AS district_code_nmcp,
    min(c.district_name) FILTER (WHERE c.district_name IS NOT NULL) AS district_name,
    min(c.gov_name) FILTER (WHERE c.gov_name IS NOT NULL) AS gov_name
  FROM surveillance_audit.hf_catchment_bridge c
  WHERE c.ppc_code IS NOT NULL
    AND c.facility_code_resolved IS NOT NULL
  GROUP BY c.ppc_code::text, c.facility_code_resolved
),
ppc_hf_cardinality AS (
  SELECT
    ppc_code,
    count(*) AS hf_count_for_ppc,
    sum(catchment_rows) AS catchment_rows_for_ppc
  FROM ppc_hf_pairs
  GROUP BY ppc_code
),
allocated AS (
  SELECT
    p.ppc_code,
    p.hf_code,
    pop.year,
    p.district_code_nmcp,
    p.district_name,
    p.gov_name,
    p.facility_match_ok,
    p.catchment_rows,
    card.hf_count_for_ppc,
    card.catchment_rows_for_ppc,
    pop.population_value AS ppc_population_value,
    pop.population_source,
    pop.population_method,
    pop.quality_flag AS population_quality_flag,
    pop.raw_population_evidence_quality_flag,
    pop.use_in_denominator,
    CASE
      WHEN card.hf_count_for_ppc = 1 THEN 1::numeric
      ELSE 1::numeric / card.hf_count_for_ppc
    END AS allocation_weight,
    CASE
      WHEN card.hf_count_for_ppc = 1 THEN 'single_hf_ppc'
      ELSE 'equal_split_shared_ppc'
    END AS allocation_method
  FROM ppc_hf_pairs p
  JOIN ppc_hf_cardinality card
    ON card.ppc_code = p.ppc_code
  JOIN surveillance_audit.population_village_year pop
    ON pop.ppc_code = p.ppc_code
)
SELECT
  ppc_code,
  hf_code,
  year,
  district_code_nmcp,
  district_name,
  gov_name,
  facility_match_ok,
  catchment_rows,
  hf_count_for_ppc,
  catchment_rows_for_ppc,
  ppc_population_value,
  CASE
    WHEN use_in_denominator AND ppc_population_value > 0 THEN ppc_population_value * allocation_weight
    ELSE NULL
  END AS allocated_population_value,
  allocation_weight,
  allocation_method,
  population_source,
  population_method,
  population_quality_flag,
  raw_population_evidence_quality_flag,
  use_in_denominator,
  now() AS built_at
FROM allocated;

ALTER TABLE surveillance_audit.population_ppc_hf_year
  ADD CONSTRAINT population_ppc_hf_year_pk PRIMARY KEY (ppc_code, hf_code, year);

CREATE INDEX population_ppc_hf_year_hf_year_idx
  ON surveillance_audit.population_ppc_hf_year (hf_code, year);

CREATE INDEX population_ppc_hf_year_quality_idx
  ON surveillance_audit.population_ppc_hf_year (allocation_method, population_quality_flag, use_in_denominator);

CREATE TABLE surveillance_audit.population_hf_year AS
SELECT
  hf_code,
  year,
  min(district_code_nmcp) FILTER (WHERE district_code_nmcp IS NOT NULL) AS district_code_nmcp,
  min(district_name) FILTER (WHERE district_name IS NOT NULL) AS district_name,
  min(gov_name) FILTER (WHERE gov_name IS NOT NULL) AS gov_name,
  count(*) AS ppc_hf_rows,
  count(DISTINCT ppc_code) AS ppc_count,
  count(DISTINCT ppc_code) FILTER (WHERE use_in_denominator) AS ppc_with_population_count,
  count(DISTINCT ppc_code) FILTER (WHERE NOT use_in_denominator) AS ppc_without_population_count,
  count(DISTINCT ppc_code) FILTER (WHERE allocation_method = 'equal_split_shared_ppc') AS shared_ppc_count,
  count(DISTINCT ppc_code) FILTER (WHERE population_source = 'dims_population_anchor') AS population_anchor_ppc_count,
  count(DISTINCT ppc_code) FILTER (WHERE population_quality_flag = 'MISSING_NO_VALID_POPULATION_ANCHORS') AS missing_anchor_ppc_count,
  sum(catchment_rows) AS catchment_pair_rows,
  sum(allocated_population_value) AS hf_population_year,
  count(*) FILTER (WHERE raw_population_evidence_quality_flag = 'CSV_CLEAN_SINGLE_PPC') AS csv_clean_ppc_rows,
  count(*) FILTER (WHERE raw_population_evidence_quality_flag = 'CSV_DUPLICATE_PPC_AGGREGATED') AS csv_duplicate_ppc_rows,
  count(*) FILTER (WHERE raw_population_evidence_quality_flag LIKE 'FALLBACK_%') AS fallback_ppc_rows,
  count(DISTINCT ppc_code) FILTER (WHERE raw_population_evidence_quality_flag IN (
    'FALLBACK_CSV_NONNUMERIC',
    'FALLBACK_CSV_SENTINEL_GROWTH',
    'FALLBACK_CSV_NONPOSITIVE_POPULATION',
    'FALLBACK_OTHER'
  )) AS invalid_raw_population_evidence_ppc_count,
  bool_or(allocation_method = 'equal_split_shared_ppc') AS has_shared_ppc_allocation,
  bool_or(NOT use_in_denominator) AS has_missing_population,
  count(DISTINCT ppc_code) FILTER (WHERE use_in_denominator)::numeric
    / NULLIF(count(DISTINCT ppc_code), 0) AS ppc_population_coverage_fraction,
  0.95::numeric AS denominator_coverage_threshold,
  CASE
    WHEN count(DISTINCT ppc_code) = 0 THEN 'no_ppc_memberships'
    WHEN count(DISTINCT ppc_code) FILTER (WHERE use_in_denominator) = count(DISTINCT ppc_code) THEN 'complete'
    WHEN count(DISTINCT ppc_code) FILTER (WHERE use_in_denominator)::numeric
      / NULLIF(count(DISTINCT ppc_code), 0) >= 0.95
    THEN 'partial_ge_95pct'
    WHEN count(DISTINCT ppc_code) FILTER (WHERE use_in_denominator) > 0 THEN 'partial_below_95pct'
    ELSE 'no_ppc_population'
  END AS denominator_coverage_status,
  COALESCE(
    count(DISTINCT ppc_code) FILTER (WHERE use_in_denominator)::numeric
      / NULLIF(count(DISTINCT ppc_code), 0),
    0
  ) >= 0.95 AS denominator_coverage_meets_threshold,
  CASE
    WHEN bool_or(NOT use_in_denominator) THEN 'HAS_MISSING_PPC_POPULATION'
    WHEN bool_or(allocation_method = 'equal_split_shared_ppc') THEN 'HAS_SHARED_PPC_ALLOCATION'
    ELSE 'OK'
  END AS population_quality_flag,
  now() AS built_at
FROM surveillance_audit.population_ppc_hf_year
GROUP BY hf_code, year;

ALTER TABLE surveillance_audit.population_hf_year
  ADD CONSTRAINT population_hf_year_pk PRIMARY KEY (hf_code, year);

CREATE INDEX population_hf_year_district_idx
  ON surveillance_audit.population_hf_year (district_code_nmcp, year);

CREATE INDEX population_hf_year_quality_idx
  ON surveillance_audit.population_hf_year (population_quality_flag);

CREATE TABLE surveillance_audit.population_district_year AS
SELECT
  district_code_nmcp,
  year,
  min(district_name) FILTER (WHERE district_name IS NOT NULL) AS district_name,
  min(gov_name) FILTER (WHERE gov_name IS NOT NULL) AS gov_name,
  count(*) AS hf_rows,
  count(DISTINCT hf_code) AS hf_count,
  count(DISTINCT hf_code) FILTER (WHERE hf_population_year IS NOT NULL AND hf_population_year > 0) AS hf_with_population_count,
  count(DISTINCT hf_code) FILTER (WHERE hf_population_year IS NULL OR hf_population_year <= 0) AS hf_without_population_count,
  sum(ppc_count) AS ppc_hf_memberships,
  sum(ppc_with_population_count) AS ppc_hf_memberships_with_population,
  sum(ppc_without_population_count) AS ppc_hf_memberships_without_population,
  sum(population_anchor_ppc_count) AS ppc_hf_memberships_with_population_anchors,
  sum(missing_anchor_ppc_count) AS ppc_hf_memberships_missing_population_anchors,
  sum(shared_ppc_count) AS shared_ppc_hf_memberships,
  sum(hf_population_year) AS district_population_year,
  bool_or(has_shared_ppc_allocation) AS has_shared_ppc_allocation,
  bool_or(has_missing_population) AS has_missing_population,
  sum(ppc_with_population_count)::numeric / NULLIF(sum(ppc_count), 0) AS ppc_population_coverage_fraction,
  0.95::numeric AS denominator_coverage_threshold,
  CASE
    WHEN sum(ppc_count) = 0 THEN 'no_ppc_memberships'
    WHEN sum(ppc_with_population_count) = sum(ppc_count) THEN 'complete'
    WHEN sum(ppc_with_population_count)::numeric / NULLIF(sum(ppc_count), 0) >= 0.95 THEN 'partial_ge_95pct'
    WHEN sum(ppc_with_population_count) > 0 THEN 'partial_below_95pct'
    ELSE 'no_ppc_population'
  END AS denominator_coverage_status,
  COALESCE(sum(ppc_with_population_count)::numeric / NULLIF(sum(ppc_count), 0), 0) >= 0.95
    AS denominator_coverage_meets_threshold,
  CASE
    WHEN bool_or(has_missing_population) THEN 'HAS_MISSING_HF_POPULATION'
    WHEN bool_or(has_shared_ppc_allocation) THEN 'HAS_SHARED_PPC_ALLOCATION'
    ELSE 'OK'
  END AS population_quality_flag,
  now() AS built_at
FROM surveillance_audit.population_hf_year
GROUP BY district_code_nmcp, year;

CREATE UNIQUE INDEX population_district_year_pk
  ON surveillance_audit.population_district_year (district_code_nmcp, year);

CREATE INDEX population_district_year_quality_idx
  ON surveillance_audit.population_district_year (population_quality_flag);

CREATE TEMP TABLE malaria_hf_period_fact_enriched AS
WITH base AS (
  SELECT
    m.*,
    COALESCE(m.confirmed_cases, 0) AS total_confirmed_cases,
    COALESCE(m.rdt_examined_total, 0) AS core_rdt_examined_total,
    COALESCE(m.mic_examined_total, 0) AS core_mic_examined_total,
    COALESCE(m.pos_rdt, 0) AS core_rdt_positive_total,
    COALESCE(m.pos_mic, 0) AS core_mic_positive_total
  FROM surveillance_audit.malaria_period_source m
),
joined AS (
  SELECT
    b.*,
    NULLIF(dhf.managing_program, '') AS managing_program,
    scope.dimension_program_scope,
    CASE
      WHEN scope.effective_program_scope IS NOT NULL THEN scope.effective_program_scope
      WHEN dhf.hf_code IS NULL OR b.hf_code LIKE 'UNRESOLVED\_%' THEN 'unresolved_scope'
      WHEN dhf.managing_program = 'SANA''A' THEN 'current_nmcp_scope'
      WHEN dhf.managing_program = 'ADEN' THEN 'outside_current_scope'
      ELSE 'other_scope'
    END AS program_scope,
    scope.effective_program_scope_basis,
    scope.scope_review_status,
    CASE
      WHEN b.year BETWEEN 2011 AND 2016 THEN 'legacy_monthly_2011_2016'
      WHEN b.year = 2017 THEN 'transition_total_only_2017'
      WHEN b.year BETWEEN 2018 AND 2022 THEN 'legacy_weekly_2018_2022'
      WHEN b.year >= 2023 THEN 'current_post_2023_weekly'
      ELSE 'unclassified_source_era'
    END AS source_era,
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
    hp.population_anchor_ppc_count,
    hp.missing_anchor_ppc_count,
    hp.shared_ppc_count,
    hp.catchment_pair_rows,
    hp.csv_clean_ppc_rows,
    hp.csv_duplicate_ppc_rows,
    hp.fallback_ppc_rows,
    hp.invalid_raw_population_evidence_ppc_count,
    hp.ppc_population_coverage_fraction,
    hp.denominator_coverage_threshold,
    hp.denominator_coverage_status,
    hp.denominator_coverage_meets_threshold,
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
  LEFT JOIN dims.dim_health_facilities dhf
    ON dhf.hf_code::text = b.hf_code
  LEFT JOIN surveillance_audit.reporting_hf_scope_status scope
    ON scope.hf_code = b.hf_code
  LEFT JOIN surveillance_audit.population_hf_year hp
    ON hp.hf_code = b.hf_code
   AND hp.year = b.year
)
SELECT
  *,
  hf_population_year IS NOT NULL AND hf_population_year > 0 AS has_hf_population_denominator,
  CASE
    WHEN core_rdt_examined_total > 0 THEN core_rdt_positive_total::numeric / NULLIF(core_rdt_examined_total, 0)
    ELSE NULL
  END AS rdt_positivity_ratio,
  CASE
    WHEN core_mic_examined_total > 0 THEN core_mic_positive_total::numeric / NULLIF(core_mic_examined_total, 0)
    ELSE NULL
  END AS mic_positivity_ratio,
  CASE
    WHEN total_addmision > 0 THEN total_death_of_addmision::numeric / NULLIF(total_addmision, 0)
    ELSE NULL
  END AS case_fatality_ratio,
  CASE
    WHEN facility_is_synthetic THEN 'SYNTHETIC_FACILITY'
    WHEN NOT facility_has_population_surface THEN 'NO_HF_POPULATION_SURFACE'
    WHEN NOT (hf_population_year IS NOT NULL AND hf_population_year > 0) THEN 'NO_HF_POPULATION_DENOMINATOR'
    WHEN has_missing_population AND denominator_coverage_meets_threshold THEN 'HF_HAS_MINOR_MISSING_PPC_POPULATION'
    WHEN has_missing_population THEN 'HF_HAS_MISSING_PPC_POPULATION'
    WHEN has_shared_ppc_allocation THEN 'HF_HAS_SHARED_PPC_ALLOCATION'
    ELSE 'OK'
  END AS fact_population_quality_flag,
  now() AS built_at
FROM joined;

CREATE TABLE surveillance.malaria_hf_period_fact AS
SELECT
  year,
  period_type,
  week,
  period_start_date,
  nmcp_unit_name,
  district_code,
  gov_name,
  gov_name AS governorate_name,
  district_name,
  hf_code,
  hf_name,
  hf_type,
  hf_owner,
  hf_code_eidews,
  hf_code_mapped,
  managing_program,
  dimension_program_scope,
  program_scope,
  effective_program_scope_basis,
  scope_review_status,
  source_era,
  district_mapping_status,
  hf_mapping_status,
  district_source_name_status,

  COALESCE(pos_rdt, 0) AS rdt_positive_cases,
  COALESCE(pos_mic, 0) AS microscopy_positive_cases,
  total_confirmed_cases AS confirmed_cases,
  probable_cases,
  total_addmision AS inpatient_admissions,
  total_death_of_addmision AS inpatient_deaths,
  total_caes AS total_cases_source_value,

  core_rdt_examined_total AS rdt_examined_total,
  core_rdt_positive_total AS rdt_positive_total,
  core_mic_examined_total AS microscopy_examined_total,
  core_mic_positive_total AS microscopy_positive_total,

  mls5_rpt_tt AS male_under_5_rdt_examined,
  mls5_rpt_pos AS male_under_5_rdt_positive,
  mls5_para_pf AS male_under_5_rdt_pf,
  mls5_para_pv AS male_under_5_rdt_pv,
  mls5_para_othr AS male_under_5_rdt_other,
  mls5_mic_tt AS male_under_5_microscopy_examined,
  mls5_mic_pos AS male_under_5_microscopy_positive,
  mls5_pf AS male_under_5_microscopy_pf,
  mls5_pv AS male_under_5_microscopy_pv,
  mls5_po AS male_under_5_microscopy_other,
  mls5_pm AS male_under_5_microscopy_mixed,
  mls5_pc AS male_under_5_probable_cases,
  mls5_ta AS male_under_5_inpatient_admissions,
  mls5_da AS male_under_5_inpatient_deaths,

  mgt5_rpt_tt AS male_over_5_rdt_examined,
  mgt5_rpt_pos AS male_over_5_rdt_positive,
  mgt5_para_pf AS male_over_5_rdt_pf,
  mgt5_para_pv AS male_over_5_rdt_pv,
  mgt5_para_othr AS male_over_5_rdt_other,
  mgt5_mic_tt AS male_over_5_microscopy_examined,
  mgt5_mic_pos AS male_over_5_microscopy_positive,
  mgt5_pf AS male_over_5_microscopy_pf,
  mgt5_pv AS male_over_5_microscopy_pv,
  mgt5_po AS male_over_5_microscopy_other,
  mgt5_pm AS male_over_5_microscopy_mixed,
  mgt5_pc AS male_over_5_probable_cases,
  mgt5_ta AS male_over_5_inpatient_admissions,
  mgt5_da AS male_over_5_inpatient_deaths,

  fls5_rpt_tt AS female_under_5_rdt_examined,
  fls5_rpt_pos AS female_under_5_rdt_positive,
  fls5_para_pf AS female_under_5_rdt_pf,
  fls5_para_pv AS female_under_5_rdt_pv,
  fls5_para_othr AS female_under_5_rdt_other,
  fls5_mic_tt AS female_under_5_microscopy_examined,
  fls5_mic_pos AS female_under_5_microscopy_positive,
  fls5_pf AS female_under_5_microscopy_pf,
  fls5_pv AS female_under_5_microscopy_pv,
  fls5_po AS female_under_5_microscopy_other,
  fls5_pm AS female_under_5_microscopy_mixed,
  fls5_pc AS female_under_5_probable_cases,
  fls5_ta AS female_under_5_inpatient_admissions,
  fls5_da AS female_under_5_inpatient_deaths,

  fgt5_rpt_tt AS female_over_5_rdt_examined,
  fgt5_rpt_pos AS female_over_5_rdt_positive,
  fgt5_para_pf AS female_over_5_rdt_pf,
  fgt5_para_pv AS female_over_5_rdt_pv,
  fgt5_para_othr AS female_over_5_rdt_other,
  fgt5_mic_tt AS female_over_5_microscopy_examined,
  fgt5_mic_pos AS female_over_5_microscopy_positive,
  fgt5_pf AS female_over_5_microscopy_pf,
  fgt5_pv AS female_over_5_microscopy_pv,
  fgt5_po AS female_over_5_microscopy_other,
  fgt5_pm AS female_over_5_microscopy_mixed,
  fgt5_pc AS female_over_5_probable_cases,
  fgt5_ta AS female_over_5_inpatient_admissions,
  fgt5_da AS female_over_5_inpatient_deaths,

  tf_rpt_tt AS female_total_rdt_examined,
  tf_rpt_pos AS female_total_rdt_positive,
  tf_para_pf AS female_total_rdt_pf,
  tf_para_pv AS female_total_rdt_pv,
  tf_para_othr AS female_total_rdt_other,
  tf_mic_tt AS female_total_microscopy_examined,
  tf_mic_pos AS female_total_microscopy_positive,
  tf_pf AS female_total_microscopy_pf,
  tf_pv AS female_total_microscopy_pv,
  tf_po AS female_total_microscopy_other,
  tf_pm AS female_total_microscopy_mixed,
  tf_pc AS female_total_probable_cases,
  tf_ta AS female_total_inpatient_admissions,
  tf_da AS female_total_inpatient_deaths,

  pf_rpt_tt AS pregnant_rdt_examined,
  pf_rpt_pos AS pregnant_rdt_positive,
  pf_para_pf AS pregnant_rdt_pf,
  pf_para_pv AS pregnant_rdt_pv,
  pf_para_othr AS pregnant_rdt_other,
  pf_mic_tt AS pregnant_microscopy_examined,
  pf_mic_pos AS pregnant_microscopy_positive,
  pf_pf AS pregnant_microscopy_pf,
  pf_pv AS pregnant_microscopy_pv,
  pf_po AS pregnant_microscopy_other,
  pf_pm AS pregnant_microscopy_mixed,
  pf_pc AS pregnant_probable_cases,
  pf_ta AS pregnant_inpatient_admissions,
  pf_da AS pregnant_inpatient_deaths,

  case_district_code_nmcp,
  case_district_name,
  case_gov_name,
  population_district_code_nmcp,
  population_district_name,
  population_gov_name,
  hf_population_year,
  population_ppc_count,
  ppc_with_population_count,
  ppc_without_population_count,
  population_anchor_ppc_count,
  missing_anchor_ppc_count,
  shared_ppc_count,
  catchment_pair_rows,
  csv_clean_ppc_rows,
  csv_duplicate_ppc_rows,
  fallback_ppc_rows,
  invalid_raw_population_evidence_ppc_count,
  ppc_population_coverage_fraction,
  denominator_coverage_threshold,
  denominator_coverage_status,
  denominator_coverage_meets_threshold,
  has_shared_ppc_allocation,
  has_missing_population,
  hf_population_quality_flag,
  facility_has_population_surface,
  facility_is_synthetic,
  case_population_district_mismatch,
  has_hf_population_denominator,
  fact_population_quality_flag,
  built_at
FROM malaria_hf_period_fact_enriched;

CREATE UNIQUE INDEX malaria_hf_period_fact_pk
  ON surveillance.malaria_hf_period_fact (period_type, year, week, hf_code);

CREATE INDEX malaria_hf_period_fact_district_period_idx
  ON surveillance.malaria_hf_period_fact (district_code, period_start_date);

CREATE INDEX malaria_hf_period_fact_hf_idx
  ON surveillance.malaria_hf_period_fact (hf_code);

CREATE INDEX malaria_hf_period_fact_population_quality_idx
  ON surveillance.malaria_hf_period_fact (fact_population_quality_flag, has_hf_population_denominator);

CREATE INDEX malaria_hf_period_fact_scope_idx
  ON surveillance.malaria_hf_period_fact (program_scope, source_era, year);

CREATE INDEX malaria_hf_period_fact_mapping_status_idx
  ON surveillance.malaria_hf_period_fact (district_mapping_status, hf_mapping_status, year);

CREATE TABLE surveillance.malaria_hf_year_fact AS
WITH denominator_range AS (
  SELECT
    min(year) AS min_year,
    max(year) AS max_year
  FROM surveillance_audit.population_hf_year
),
hf_year AS (
  SELECT
    f.year,
    f.hf_code,
    min(f.hf_name) FILTER (WHERE f.hf_name IS NOT NULL) AS hf_name,
    min(f.hf_type) FILTER (WHERE f.hf_type IS NOT NULL) AS hf_type,
    min(f.hf_owner) FILTER (WHERE f.hf_owner IS NOT NULL) AS hf_owner,
    min(f.hf_code_eidews) FILTER (WHERE f.hf_code_eidews IS NOT NULL) AS hf_code_eidews,
    min(f.hf_code_mapped) FILTER (WHERE f.hf_code_mapped IS NOT NULL) AS hf_code_mapped,
    min(f.managing_program) FILTER (WHERE f.managing_program IS NOT NULL) AS managing_program,
    min(f.dimension_program_scope) FILTER (WHERE f.dimension_program_scope IS NOT NULL) AS dimension_program_scope,
    min(f.program_scope) FILTER (WHERE f.program_scope IS NOT NULL) AS program_scope,
    min(f.effective_program_scope_basis) FILTER (WHERE f.effective_program_scope_basis IS NOT NULL) AS effective_program_scope_basis,
    min(f.scope_review_status) FILTER (WHERE f.scope_review_status IS NOT NULL) AS scope_review_status,
    min(f.source_era) FILTER (WHERE f.source_era IS NOT NULL) AS source_era,
    CASE
      WHEN bool_or(f.district_mapping_status = 'unresolved_district_code') THEN 'unresolved_district_code'
      WHEN bool_or(f.district_mapping_status = 'blank_source_district_code') THEN 'blank_source_district_code'
      ELSE 'mapped'
    END AS district_mapping_status,
    CASE
      WHEN bool_or(f.hf_mapping_status = 'unresolved_hf_code') THEN 'unresolved_hf_code'
      WHEN bool_or(f.hf_mapping_status = 'blank_source_hf_code') THEN 'blank_source_hf_code'
      ELSE 'mapped'
    END AS hf_mapping_status,
    CASE
      WHEN bool_or(f.district_source_name_status = 'source_name_variant') THEN 'source_name_variant'
      WHEN bool_or(f.district_source_name_status = 'source_name_matches_mapping') THEN 'source_name_matches_mapping'
      ELSE NULL
    END AS district_source_name_status,
    min(f.district_code) FILTER (WHERE f.district_code IS NOT NULL) AS district_code,
    min(f.district_name) FILTER (WHERE f.district_name IS NOT NULL) AS district_name,
    min(f.governorate_name) FILTER (WHERE f.governorate_name IS NOT NULL) AS governorate_name,
    min(f.period_start_date) AS first_period_start_date,
    max(f.period_start_date) AS last_period_start_date,

    count(*) AS hf_period_rows,
    count(*) FILTER (WHERE f.period_type = 'M') AS monthly_period_count,
    count(*) FILTER (WHERE f.period_type = 'W') AS weekly_period_count,
    min(f.week) FILTER (WHERE f.period_type = 'M') AS first_month,
    max(f.week) FILTER (WHERE f.period_type = 'M') AS last_month,
    min(f.week) FILTER (WHERE f.period_type = 'W') AS first_week,
    max(f.week) FILTER (WHERE f.period_type = 'W') AS last_week,
    bool_or(f.period_type = 'M') AS has_monthly_periods,
    bool_or(f.period_type = 'W') AS has_weekly_periods,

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
    sum(COALESCE(f.pregnant_microscopy_positive, 0))::bigint AS pregnant_microscopy_positive,

    min(f.case_district_code_nmcp) FILTER (WHERE f.case_district_code_nmcp IS NOT NULL) AS case_district_code_nmcp,
    min(f.case_district_name) FILTER (WHERE f.case_district_name IS NOT NULL) AS case_district_name,
    min(f.case_gov_name) FILTER (WHERE f.case_gov_name IS NOT NULL) AS case_gov_name,
    min(f.population_district_code_nmcp) FILTER (WHERE f.population_district_code_nmcp IS NOT NULL) AS population_district_code_nmcp,
    min(f.population_district_name) FILTER (WHERE f.population_district_name IS NOT NULL) AS population_district_name,
    min(f.population_gov_name) FILTER (WHERE f.population_gov_name IS NOT NULL) AS population_gov_name,
    max(f.hf_population_year) AS hf_population_year,
    max(f.population_ppc_count) AS population_ppc_count,
    max(f.ppc_with_population_count) AS ppc_with_population_count,
    max(f.ppc_without_population_count) AS ppc_without_population_count,
    max(f.population_anchor_ppc_count) AS population_anchor_ppc_count,
    max(f.missing_anchor_ppc_count) AS missing_anchor_ppc_count,
    max(f.shared_ppc_count) AS shared_ppc_count,
    max(f.catchment_pair_rows) AS catchment_pair_rows,
    max(f.csv_clean_ppc_rows) AS csv_clean_ppc_rows,
    max(f.csv_duplicate_ppc_rows) AS csv_duplicate_ppc_rows,
    max(f.fallback_ppc_rows) AS fallback_ppc_rows,
    max(f.invalid_raw_population_evidence_ppc_count) AS invalid_raw_population_evidence_ppc_count,
    max(f.ppc_population_coverage_fraction) AS ppc_population_coverage_fraction,
    max(f.denominator_coverage_threshold) AS denominator_coverage_threshold,
    min(f.denominator_coverage_status) FILTER (WHERE f.denominator_coverage_status IS NOT NULL) AS denominator_coverage_status,
    bool_or(f.denominator_coverage_meets_threshold) AS denominator_coverage_meets_threshold,
    bool_or(f.has_shared_ppc_allocation) AS has_shared_ppc_allocation,
    bool_or(f.has_missing_population) AS has_missing_population,
    bool_or(f.facility_has_population_surface) AS facility_has_population_surface,
    bool_or(f.facility_is_synthetic) AS facility_is_synthetic,
    count(*) FILTER (WHERE f.district_mapping_status <> 'mapped') AS district_unresolved_period_rows,
    count(*) FILTER (WHERE f.hf_mapping_status <> 'mapped') AS hf_unresolved_period_rows,
    count(*) FILTER (WHERE f.district_source_name_status = 'source_name_variant') AS district_source_name_variant_period_rows,
    bool_or(f.case_population_district_mismatch) AS case_population_district_mismatch,
    bool_or(f.has_hf_population_denominator) AS has_hf_population_denominator,
    min(f.hf_population_quality_flag) FILTER (WHERE f.hf_population_quality_flag IS NOT NULL) AS hf_population_quality_flag
  FROM surveillance.malaria_hf_period_fact f
  GROUP BY
    f.year,
    f.hf_code
),
hf_year_status AS (
  SELECT
    h.*,
    CASE
      WHEN h.year < r.min_year OR h.year > r.max_year THEN 'OUTSIDE_DENOMINATOR_RANGE'
      WHEN h.facility_is_synthetic THEN 'SYNTHETIC_FACILITY'
      WHEN NOT h.facility_has_population_surface THEN 'NO_HF_POPULATION_SURFACE'
      WHEN NOT h.has_hf_population_denominator THEN 'NO_HF_POPULATION_DENOMINATOR'
      WHEN h.has_missing_population AND h.denominator_coverage_meets_threshold THEN 'HF_DENOMINATOR_PARTIAL_GE_95PCT'
      WHEN h.has_missing_population THEN 'HF_DENOMINATOR_COVERAGE_BELOW_THRESHOLD'
      WHEN h.has_shared_ppc_allocation THEN 'HF_HAS_SHARED_PPC_ALLOCATION'
      ELSE 'OK'
    END AS case_population_metric_reason
  FROM hf_year h
  CROSS JOIN denominator_range r
)
SELECT
  h.*,
  CASE
    WHEN h.case_population_metric_reason = 'OK' THEN 'eligible'
    WHEN h.case_population_metric_reason IN (
      'HF_HAS_SHARED_PPC_ALLOCATION',
      'HF_DENOMINATOR_PARTIAL_GE_95PCT'
    ) THEN 'eligible_with_warning'
    ELSE 'counts_only'
  END AS case_population_metric_status,
  CASE
    WHEN h.case_population_metric_reason IN (
      'OK',
      'HF_HAS_SHARED_PPC_ALLOCATION',
      'HF_DENOMINATOR_PARTIAL_GE_95PCT'
    )
      AND h.hf_population_year IS NOT NULL
      AND h.hf_population_year > 0
    THEN h.confirmed_cases::numeric / h.hf_population_year
    ELSE NULL
  END AS confirmed_cases_per_capita,
  CASE
    WHEN h.case_population_metric_reason IN (
      'OK',
      'HF_HAS_SHARED_PPC_ALLOCATION',
      'HF_DENOMINATOR_PARTIAL_GE_95PCT'
    )
      AND h.hf_population_year IS NOT NULL
      AND h.hf_population_year > 0
    THEN (h.confirmed_cases::numeric / h.hf_population_year) * 1000
    ELSE NULL
  END AS confirmed_cases_per_1k_population,
  CASE
    WHEN h.case_population_metric_reason IN (
      'OK',
      'HF_HAS_SHARED_PPC_ALLOCATION',
      'HF_DENOMINATOR_PARTIAL_GE_95PCT'
    )
      AND h.hf_population_year IS NOT NULL
      AND h.hf_population_year > 0
    THEN (h.confirmed_cases::numeric / h.hf_population_year) * 100000
    ELSE NULL
  END AS confirmed_cases_per_100k_population,
  CASE
    WHEN h.rdt_examined_total > 0
    THEN h.rdt_positive_total::numeric / NULLIF(h.rdt_examined_total, 0)
    ELSE NULL
  END AS rdt_positivity_ratio,
  CASE
    WHEN h.microscopy_examined_total > 0
    THEN h.microscopy_positive_total::numeric / NULLIF(h.microscopy_examined_total, 0)
    ELSE NULL
  END AS microscopy_positivity_ratio,
  CASE
    WHEN h.inpatient_admissions > 0
    THEN h.inpatient_deaths::numeric / NULLIF(h.inpatient_admissions, 0)
    ELSE NULL
  END AS inpatient_case_fatality_ratio,
  now() AS built_at
FROM hf_year_status h;

CREATE UNIQUE INDEX malaria_hf_year_fact_pk
  ON surveillance.malaria_hf_year_fact (year, hf_code);

CREATE INDEX malaria_hf_year_fact_year_idx
  ON surveillance.malaria_hf_year_fact (year);

CREATE INDEX malaria_hf_year_fact_district_idx
  ON surveillance.malaria_hf_year_fact (district_code, year);

CREATE INDEX malaria_hf_year_fact_metric_status_idx
  ON surveillance.malaria_hf_year_fact (case_population_metric_status, case_population_metric_reason);

CREATE INDEX malaria_hf_year_fact_scope_idx
  ON surveillance.malaria_hf_year_fact (program_scope, source_era, year);

CREATE INDEX malaria_hf_year_fact_mapping_status_idx
  ON surveillance.malaria_hf_year_fact (district_mapping_status, hf_mapping_status, year);

COMMIT;
