-- Validate the reusable platform organization-unit point companion.

\set ON_ERROR_STOP on
\pset pager off
\pset null 'NULL'

DO $$
DECLARE
    source_rows bigint;
    point_rows bigint;
    duplicate_uids bigint;
    duplicate_codes bigint;
    coordinate_mismatches bigint;
    invalid_points bigint;
BEGIN
    SELECT count(*)
    INTO source_rows
    FROM ref_core.platform_org_unit org_unit
    JOIN dims.m_villages_locations location
        ON location.location_ppc_code = org_unit.org_unit_code
    WHERE location.location_longitude BETWEEN 41 AND 55
      AND location.location_latitude BETWEEN 11 AND 20;

    SELECT count(*)
    INTO point_rows
    FROM ref_core.platform_org_unit_point;

    IF point_rows <> source_rows THEN
        RAISE EXCEPTION
            'org-unit point row count % differs from accepted source %',
            point_rows,
            source_rows;
    END IF;

    SELECT count(*)
    INTO duplicate_uids
    FROM (
        SELECT org_unit_uid
        FROM ref_core.platform_org_unit_point
        GROUP BY org_unit_uid
        HAVING count(*) > 1
    ) duplicate;

    SELECT count(*)
    INTO duplicate_codes
    FROM (
        SELECT org_unit_code
        FROM ref_core.platform_org_unit_point
        GROUP BY org_unit_code
        HAVING count(*) > 1
    ) duplicate;

    IF duplicate_uids <> 0 OR duplicate_codes <> 0 THEN
        RAISE EXCEPTION
            'org-unit point uniqueness failed: uid %, code %',
            duplicate_uids,
            duplicate_codes;
    END IF;

    SELECT count(*)
    INTO coordinate_mismatches
    FROM ref_core.platform_org_unit_point point
    JOIN dims.m_villages_locations location
        ON location.location_ppc_code = point.org_unit_code
    WHERE point.longitude IS DISTINCT FROM location.location_longitude
       OR point.latitude IS DISTINCT FROM location.location_latitude;

    IF coordinate_mismatches <> 0 THEN
        RAISE EXCEPTION
            'org-unit point coordinate parity failed for % rows',
            coordinate_mismatches;
    END IF;

    SELECT count(*)
    INTO invalid_points
    FROM ref_core.platform_org_unit_point
    WHERE longitude NOT BETWEEN 41 AND 55
       OR latitude NOT BETWEEN 11 AND 20
       OR ST_SRID(point_geometry) <> 4326
       OR GeometryType(point_geometry) <> 'POINT'
       OR NOT ST_IsValid(point_geometry);

    IF invalid_points <> 0 THEN
        RAISE EXCEPTION
            'org-unit point geometry validation failed for % rows',
            invalid_points;
    END IF;
END
$$;

SELECT
    count(*) AS point_org_units,
    count(DISTINCT org_unit_uid) AS distinct_org_units,
    min(longitude) AS min_longitude,
    max(longitude) AS max_longitude,
    min(latitude) AS min_latitude,
    max(latitude) AS max_latitude
FROM ref_core.platform_org_unit_point;
