-- Minimal analytics surface for facility catchments
-- Goal:
-- - one row per catchment_id
-- - deterministic facility key resolution:
--   primary hf_code -> fallback hf_code_link -> unresolved synthetic
-- - canonical NMCP district code for downstream joins
-- - include population (if ppc_code maps) and lightweight facility context
--
-- Note:
-- - Source tables are mostly static; this MV is designed to be simple and stable.
-- - Unmapped facilities are intentionally preserved with a synthetic key + match flag.

BEGIN;

DROP MATERIALIZED VIEW IF EXISTS analytics.mv_hf_catchments_surface;

CREATE MATERIALIZED VIEW analytics.mv_hf_catchments_surface AS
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
    hf_main.hf_code AS hf_code_main,
    hf_main.hf_name AS hf_name_main,
    hf_main.hf_type AS hf_type_main,
    hf_main.hf_owner AS hf_owner_main,
    hf_link.hf_code AS hf_code_link_norm,
    hf_link.hf_name AS hf_name_link,
    hf_link.hf_type AS hf_type_link,
    hf_link.hf_owner AS hf_owner_link,
    v.location_pop2004,
    v.location_pop2022,
    v.location_urban_rural AS village_urban_rural
  FROM source s
  LEFT JOIN dims.dim_health_facilities hf_main
    ON hf_main.hf_code::text = s.source_hf_code
  LEFT JOIN dims.dim_health_facilities hf_link
    ON hf_link.hf_code::text = s.source_hf_code_link
  LEFT JOIN dims.district_codes_mapping dm
    ON dm.district_code_nmcp::text = s.source_district_id_nmcp
  LEFT JOIN dims.m_villages_locations v
    ON v.location_ppc_code::text = s.ppc_code
)
SELECT
  catchment_id,
  CASE
    WHEN source_hf_code IS NOT NULL AND hf_code_main IS NOT NULL THEN source_hf_code
    WHEN source_hf_code IS NOT NULL AND source_hf_code_link IS NOT NULL AND hf_code_link_norm IS NOT NULL THEN source_hf_code_link
    WHEN source_hf_code IS NULL AND source_hf_code_link IS NOT NULL AND hf_code_link_norm IS NOT NULL THEN source_hf_code_link
    ELSE concat('UNRESOLVED_HF_', catchment_id::text)
  END AS facility_code_resolved,
  CASE
    WHEN source_hf_code IS NOT NULL AND hf_code_main IS NOT NULL THEN 'hf_code'
    WHEN source_hf_code IS NOT NULL AND source_hf_code_link IS NOT NULL AND hf_code_link_norm IS NOT NULL THEN 'hf_code_link'
    WHEN source_hf_code IS NULL AND source_hf_code_link IS NOT NULL AND hf_code_link_norm IS NOT NULL THEN 'hf_code_link'
    ELSE 'unresolved'
  END AS facility_code_source,
  CASE
    WHEN (source_hf_code IS NOT NULL AND hf_code_main IS NOT NULL)
      OR (source_hf_code IS NOT NULL AND source_hf_code_link IS NOT NULL AND hf_code_link_norm IS NOT NULL)
      OR (source_hf_code IS NULL AND source_hf_code_link IS NOT NULL AND hf_code_link_norm IS NOT NULL)
    THEN true
    ELSE false
  END AS facility_match_ok,
  COALESCE(
    CASE
      WHEN source_hf_code IS NOT NULL AND hf_code_main IS NOT NULL THEN hf_name_main
      WHEN source_hf_code IS NOT NULL AND source_hf_code_link IS NOT NULL AND hf_code_link_norm IS NOT NULL THEN hf_name_link
      WHEN source_hf_code IS NULL AND source_hf_code_link IS NOT NULL AND hf_code_link_norm IS NOT NULL THEN hf_name_link
    END,
    source_hf_name
  ) AS facility_name,
  COALESCE(
    CASE
      WHEN source_hf_code IS NOT NULL AND hf_code_main IS NOT NULL THEN hf_type_main
      WHEN source_hf_code IS NOT NULL AND source_hf_code_link IS NOT NULL AND hf_code_link_norm IS NOT NULL THEN hf_type_link
      WHEN source_hf_code IS NULL AND source_hf_code_link IS NOT NULL AND hf_code_link_norm IS NOT NULL THEN hf_type_link
    END,
    NULL
  ) AS facility_type,
  COALESCE(
    CASE
      WHEN source_hf_code IS NOT NULL AND hf_code_main IS NOT NULL THEN hf_owner_main
      WHEN source_hf_code IS NOT NULL AND source_hf_code_link IS NOT NULL AND hf_code_link_norm IS NOT NULL THEN hf_owner_link
      WHEN source_hf_code IS NULL AND source_hf_code_link IS NOT NULL AND hf_code_link_norm IS NOT NULL THEN hf_owner_link
    END,
    NULL
  ) AS facility_owner,
  COALESCE(district_code_nmcp, source_district_id_nmcp) AS district_code_nmcp,
  district_name_nmcp AS district_name,
  gov_name_nmcp AS gov_name,
  ppc_code,
  location_pop2004,
  location_pop2022,
  urban_rural_id,
  urban_rural AS urban_rural_name,
  source_hf_code,
  source_hf_code_link
FROM resolved
WITH DATA;

CREATE UNIQUE INDEX mv_hf_catchments_surface_pkey
  ON analytics.mv_hf_catchments_surface (catchment_id);

CREATE INDEX mv_hf_catchments_surface_analytics_key
  ON analytics.mv_hf_catchments_surface (district_code_nmcp, facility_code_resolved);

COMMIT;
