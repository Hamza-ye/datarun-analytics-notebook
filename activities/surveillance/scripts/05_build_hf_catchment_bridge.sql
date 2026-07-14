-- Build the surveillance HF catchment bridge directly from dims.
--
-- This replaces the active dependency on analytics.mv_hf_catchments_surface.
-- The old analytics MV remains available as a historical/parity reference until
-- downstream historical analytics objects are retired.

BEGIN;

CREATE SCHEMA IF NOT EXISTS surveillance;
CREATE SCHEMA IF NOT EXISTS surveillance_audit;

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

COMMIT;
