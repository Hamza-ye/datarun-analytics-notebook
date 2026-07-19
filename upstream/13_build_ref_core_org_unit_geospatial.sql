-- Build the reusable platform organization-unit point companion.
--
-- One row is one platform organization unit with an accepted point from the
-- Yemen village/location dimension. Activity facts join this companion by
-- org-unit UID; they do not copy the coordinate source into their own grains.

\set ON_ERROR_STOP on
\pset pager off
\timing on

BEGIN;
SET LOCAL statement_timeout = '5min';

CREATE SCHEMA IF NOT EXISTS ref_core;

DROP MATERIALIZED VIEW IF EXISTS ref_core.platform_org_unit_point;

CREATE MATERIALIZED VIEW ref_core.platform_org_unit_point AS
SELECT
    org_unit.platform_org_unit_key,
    org_unit.org_unit_uid,
    org_unit.org_unit_code,
    org_unit.org_unit_name,
    org_unit.org_unit_level,
    org_unit.org_unit_path,
    location.location_longitude::double precision AS longitude,
    location.location_latitude::double precision AS latitude,
    ST_SetSRID(
        ST_MakePoint(
            location.location_longitude,
            location.location_latitude
        ),
        4326
    )::geometry(Point, 4326) AS point_geometry
FROM ref_core.platform_org_unit org_unit
JOIN dims.m_villages_locations location
    ON location.location_ppc_code = org_unit.org_unit_code
WHERE location.location_longitude BETWEEN 41 AND 55
  AND location.location_latitude BETWEEN 11 AND 20;

CREATE UNIQUE INDEX platform_org_unit_point_uid_uidx
    ON ref_core.platform_org_unit_point (org_unit_uid);
CREATE UNIQUE INDEX platform_org_unit_point_code_uidx
    ON ref_core.platform_org_unit_point (org_unit_code);
CREATE INDEX platform_org_unit_point_geom_gix
    ON ref_core.platform_org_unit_point
    USING gist (point_geometry);

ANALYZE ref_core.platform_org_unit_point;

COMMENT ON MATERIALIZED VIEW ref_core.platform_org_unit_point IS
    'One platform organization unit with an accepted Yemen village/location WGS84 point; reusable reference context, not an activity observation or individual-source GPS position.';

COMMIT;
\timing off
