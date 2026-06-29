-- Assess whether ICCM/CHV catchments have a clean path to HF intersection
-- analytics.
--
-- This script is intentionally read-only. It does not create
-- iccm_work.chv_hf_catchment_support_slice.

\pset null 'NULL'

SELECT
    'iccm_work.chv_assignment_roster' AS object_name,
    to_regclass('iccm_work.chv_assignment_roster') IS NOT NULL AS exists_flag
UNION ALL
SELECT
    'surveillance_audit.hf_catchment_bridge',
    to_regclass('surveillance_audit.hf_catchment_bridge') IS NOT NULL
UNION ALL
SELECT
    'dims.hfs_catchments',
    to_regclass('dims.hfs_catchments') IS NOT NULL;

SELECT
    count(*) AS bridge_rows,
    count(DISTINCT catchment_id) AS bridge_catchments,
    count(DISTINCT ppc_code) FILTER (WHERE ppc_code IS NOT NULL) AS bridge_ppc_codes,
    count(DISTINCT facility_code_resolved) AS bridge_facilities,
    count(*) FILTER (WHERE facility_match_ok) AS resolved_facility_rows,
    count(*) FILTER (WHERE NOT facility_match_ok) AS unresolved_facility_rows,
    count(*) FILTER (WHERE ppc_code IS NULL) AS rows_without_ppc_code
FROM surveillance_audit.hf_catchment_bridge;

SELECT
    count(*) AS roster_assignment_rows,
    count(DISTINCT chv_team_uid) AS chv_teams,
    count(DISTINCT catchment_org_unit_uid) FILTER (WHERE catchment_org_unit_uid IS NOT NULL) AS chv_catchment_uids,
    count(DISTINCT catchment_org_unit_code) FILTER (WHERE catchment_org_unit_code IS NOT NULL) AS chv_catchment_codes,
    count(*) FILTER (WHERE catchment_org_unit_uid IS NULL) AS rows_without_catchment,
    count(*) FILTER (WHERE assignment_scope_type = 'team_without_assignment') AS team_without_assignment_rows
FROM iccm_work.chv_assignment_roster;

WITH chv AS (
    SELECT DISTINCT
        catchment_org_unit_uid AS chv_catchment_uid,
        catchment_org_unit_code::text AS chv_catchment_code,
        NULLIF(regexp_replace(catchment_org_unit_code::text, '[^0-9]', '', 'g'), '') AS chv_catchment_digits,
        district_org_unit_code::text AS chv_district_code
    FROM iccm_work.chv_assignment_roster
    WHERE catchment_org_unit_uid IS NOT NULL
),
bridge AS (
    SELECT
        catchment_id::text AS bridge_catchment_id,
        NULLIF(regexp_replace(catchment_id::text, '[^0-9]', '', 'g'), '') AS bridge_catchment_digits,
        ppc_code::text AS bridge_ppc_code,
        NULLIF(regexp_replace(ppc_code::text, '[^0-9]', '', 'g'), '') AS bridge_ppc_digits,
        facility_code_resolved,
        facility_match_ok,
        district_code_nmcp::text AS bridge_district_code
    FROM surveillance_audit.hf_catchment_bridge
),
dims_catchments AS (
    SELECT
        catchment_id::text AS dims_catchment_id,
        NULLIF(regexp_replace(catchment_id::text, '[^0-9]', '', 'g'), '') AS dims_catchment_digits,
        ppc_code::text AS dims_ppc_code,
        NULLIF(regexp_replace(ppc_code::text, '[^0-9]', '', 'g'), '') AS dims_ppc_digits,
        gis_location_code::text AS dims_gis_location_code,
        NULLIF(regexp_replace(gis_location_code::text, '[^0-9]', '', 'g'), '') AS dims_gis_digits,
        hf_code_link::text AS dims_facility_code,
        district_id_nmcp::text AS dims_district_code
    FROM dims.hfs_catchments
),
candidate_pairs AS (
    SELECT
        'roster_code_to_bridge_ppc_code' AS method,
        c.chv_catchment_uid,
        c.chv_catchment_code,
        c.chv_district_code,
        b.bridge_catchment_id AS matched_row_key,
        b.bridge_ppc_code AS matched_ppc_code,
        b.facility_code_resolved AS matched_facility_code,
        b.facility_match_ok,
        b.bridge_district_code AS matched_district_code
    FROM chv c
    LEFT JOIN bridge b
        ON b.bridge_ppc_code = c.chv_catchment_code
    UNION ALL
    SELECT
        'roster_digits_to_bridge_ppc_digits',
        c.chv_catchment_uid,
        c.chv_catchment_code,
        c.chv_district_code,
        b.bridge_catchment_id,
        b.bridge_ppc_code,
        b.facility_code_resolved,
        b.facility_match_ok,
        b.bridge_district_code
    FROM chv c
    LEFT JOIN bridge b
        ON b.bridge_ppc_digits = c.chv_catchment_digits
    UNION ALL
    SELECT
        'roster_code_to_bridge_catchment_id',
        c.chv_catchment_uid,
        c.chv_catchment_code,
        c.chv_district_code,
        b.bridge_catchment_id,
        b.bridge_ppc_code,
        b.facility_code_resolved,
        b.facility_match_ok,
        b.bridge_district_code
    FROM chv c
    LEFT JOIN bridge b
        ON b.bridge_catchment_id = c.chv_catchment_code
    UNION ALL
    SELECT
        'roster_digits_to_bridge_catchment_digits',
        c.chv_catchment_uid,
        c.chv_catchment_code,
        c.chv_district_code,
        b.bridge_catchment_id,
        b.bridge_ppc_code,
        b.facility_code_resolved,
        b.facility_match_ok,
        b.bridge_district_code
    FROM chv c
    LEFT JOIN bridge b
        ON b.bridge_catchment_digits = c.chv_catchment_digits
    UNION ALL
    SELECT
        'roster_code_to_dims_gis_location_code',
        c.chv_catchment_uid,
        c.chv_catchment_code,
        c.chv_district_code,
        d.dims_catchment_id,
        d.dims_ppc_code,
        d.dims_facility_code,
        d.dims_facility_code IS NOT NULL,
        d.dims_district_code
    FROM chv c
    LEFT JOIN dims_catchments d
        ON d.dims_gis_location_code = c.chv_catchment_code
    UNION ALL
    SELECT
        'roster_digits_to_dims_gis_digits',
        c.chv_catchment_uid,
        c.chv_catchment_code,
        c.chv_district_code,
        d.dims_catchment_id,
        d.dims_ppc_code,
        d.dims_facility_code,
        d.dims_facility_code IS NOT NULL,
        d.dims_district_code
    FROM chv c
    LEFT JOIN dims_catchments d
        ON d.dims_gis_digits = c.chv_catchment_digits
),
per_chv AS (
    SELECT
        method,
        chv_catchment_uid,
        count(DISTINCT matched_row_key) FILTER (WHERE matched_row_key IS NOT NULL) AS matched_rows,
        count(DISTINCT matched_ppc_code) FILTER (WHERE matched_ppc_code IS NOT NULL) AS matched_ppc_codes,
        count(DISTINCT matched_facility_code) FILTER (WHERE matched_facility_code IS NOT NULL) AS matched_facilities,
        bool_or(facility_match_ok) FILTER (WHERE matched_row_key IS NOT NULL) AS any_facility_match_ok
    FROM candidate_pairs
    GROUP BY method, chv_catchment_uid
),
method_summary AS (
    SELECT
        method,
        count(*) AS chv_catchments_tested,
        count(*) FILTER (WHERE matched_rows > 0) AS matched_chv_catchments,
        count(*) FILTER (WHERE matched_rows = 0) AS unmatched_chv_catchments,
        sum(matched_rows) AS matched_rows,
        sum(matched_ppc_codes) AS matched_ppc_codes,
        sum(matched_facilities) AS matched_facilities,
        count(*) FILTER (WHERE matched_facilities > 1) AS chv_catchments_with_multiple_facilities,
        max(matched_facilities) AS max_facilities_per_chv_catchment,
        count(*) FILTER (WHERE any_facility_match_ok) AS chv_catchments_with_resolved_facility
    FROM per_chv
    GROUP BY method
)
SELECT
    method,
    chv_catchments_tested,
    matched_chv_catchments,
    unmatched_chv_catchments,
    matched_rows,
    matched_ppc_codes,
    matched_facilities,
    chv_catchments_with_multiple_facilities,
    max_facilities_per_chv_catchment,
    chv_catchments_with_resolved_facility,
    matched_chv_catchments = chv_catchments_tested
        AND chv_catchments_with_multiple_facilities = 0 AS clean_one_facility_candidate
FROM method_summary
ORDER BY matched_chv_catchments DESC, chv_catchments_with_multiple_facilities, method;

WITH chv AS (
    SELECT DISTINCT
        catchment_org_unit_uid AS chv_catchment_uid,
        catchment_org_unit_code::text AS chv_catchment_code,
        NULLIF(regexp_replace(catchment_org_unit_code::text, '[^0-9]', '', 'g'), '') AS chv_catchment_digits,
        district_org_unit_code::text AS chv_district_code
    FROM iccm_work.chv_assignment_roster
    WHERE catchment_org_unit_uid IS NOT NULL
),
bridge AS (
    SELECT
        catchment_id::text AS bridge_catchment_id,
        NULLIF(regexp_replace(catchment_id::text, '[^0-9]', '', 'g'), '') AS bridge_catchment_digits,
        ppc_code::text AS bridge_ppc_code,
        NULLIF(regexp_replace(ppc_code::text, '[^0-9]', '', 'g'), '') AS bridge_ppc_digits,
        facility_code_resolved,
        facility_match_ok,
        district_code_nmcp::text AS bridge_district_code
    FROM surveillance_audit.hf_catchment_bridge
),
dims_catchments AS (
    SELECT
        catchment_id::text AS dims_catchment_id,
        NULLIF(regexp_replace(catchment_id::text, '[^0-9]', '', 'g'), '') AS dims_catchment_digits,
        ppc_code::text AS dims_ppc_code,
        NULLIF(regexp_replace(ppc_code::text, '[^0-9]', '', 'g'), '') AS dims_ppc_digits,
        gis_location_code::text AS dims_gis_location_code,
        NULLIF(regexp_replace(gis_location_code::text, '[^0-9]', '', 'g'), '') AS dims_gis_digits,
        hf_code_link::text AS dims_facility_code,
        district_id_nmcp::text AS dims_district_code
    FROM dims.hfs_catchments
),
candidate_pairs AS (
    SELECT
        'roster_code_to_bridge_ppc_code' AS method,
        c.chv_catchment_uid,
        c.chv_district_code,
        b.bridge_catchment_id AS matched_row_key,
        b.bridge_district_code AS matched_district_code
    FROM chv c
    LEFT JOIN bridge b
        ON b.bridge_ppc_code = c.chv_catchment_code
    UNION ALL
    SELECT
        'roster_digits_to_bridge_ppc_digits',
        c.chv_catchment_uid,
        c.chv_district_code,
        b.bridge_catchment_id,
        b.bridge_district_code
    FROM chv c
    LEFT JOIN bridge b
        ON b.bridge_ppc_digits = c.chv_catchment_digits
    UNION ALL
    SELECT
        'roster_code_to_bridge_catchment_id',
        c.chv_catchment_uid,
        c.chv_district_code,
        b.bridge_catchment_id,
        b.bridge_district_code
    FROM chv c
    LEFT JOIN bridge b
        ON b.bridge_catchment_id = c.chv_catchment_code
    UNION ALL
    SELECT
        'roster_digits_to_bridge_catchment_digits',
        c.chv_catchment_uid,
        c.chv_district_code,
        b.bridge_catchment_id,
        b.bridge_district_code
    FROM chv c
    LEFT JOIN bridge b
        ON b.bridge_catchment_digits = c.chv_catchment_digits
    UNION ALL
    SELECT
        'roster_code_to_dims_gis_location_code',
        c.chv_catchment_uid,
        c.chv_district_code,
        d.dims_catchment_id,
        d.dims_district_code
    FROM chv c
    LEFT JOIN dims_catchments d
        ON d.dims_gis_location_code = c.chv_catchment_code
    UNION ALL
    SELECT
        'roster_digits_to_dims_gis_digits',
        c.chv_catchment_uid,
        c.chv_district_code,
        d.dims_catchment_id,
        d.dims_district_code
    FROM chv c
    LEFT JOIN dims_catchments d
        ON d.dims_gis_digits = c.chv_catchment_digits
)
SELECT
    method,
    count(*) FILTER (WHERE matched_row_key IS NOT NULL) AS matched_pairs,
    count(*) FILTER (
        WHERE matched_row_key IS NOT NULL
          AND chv_district_code = matched_district_code
    ) AS district_code_equal_pairs,
    count(*) FILTER (
        WHERE matched_row_key IS NOT NULL
          AND chv_district_code IS NOT NULL
          AND matched_district_code IS NOT NULL
          AND chv_district_code <> matched_district_code
    ) AS district_code_mismatch_pairs,
    count(*) FILTER (
        WHERE matched_row_key IS NOT NULL
          AND (chv_district_code IS NULL OR matched_district_code IS NULL)
    ) AS district_code_null_pairs
FROM candidate_pairs
GROUP BY method
ORDER BY matched_pairs DESC, method;
