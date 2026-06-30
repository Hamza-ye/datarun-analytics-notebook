-- Build the ICCM/CHV HF catchment support slice.
--
-- This is an intersection/support surface, not a CHV activity fact.
-- Grain: CHV roster assignment/catchment + resolved HF facility.
-- If a catchment maps to more than one HF, this surface intentionally emits
-- one row per assignment/catchment/HF combination.

CREATE SCHEMA IF NOT EXISTS iccm_work;

DROP TABLE IF EXISTS iccm_work.chv_hf_catchment_support_slice;

CREATE TABLE iccm_work.chv_hf_catchment_support_slice AS
WITH bridge_dedup AS (
    SELECT
        b.ppc_code::text AS ppc_code,
        b.facility_code_resolved::text AS facility_code_resolved,
        min(b.facility_code_source) AS facility_code_source,
        bool_or(b.facility_match_ok) AS facility_match_ok,
        min(b.facility_name) AS facility_name,
        min(b.facility_type) AS facility_type,
        min(b.facility_owner) AS facility_owner,
        min(b.district_code_nmcp::text) AS bridge_district_code,
        min(b.district_name) AS bridge_district_name,
        min(b.gov_name) AS bridge_governorate_name,
        count(*) AS bridge_rows_collapsed_count,
        count(DISTINCT b.catchment_id) AS bridge_catchment_count,
        min(b.catchment_id::text) AS min_bridge_catchment_id,
        max(b.catchment_id::text) AS max_bridge_catchment_id,
        string_agg(DISTINCT b.source_hf_code::text, ' | ' ORDER BY b.source_hf_code::text)
            FILTER (WHERE b.source_hf_code IS NOT NULL) AS source_hf_codes,
        string_agg(DISTINCT b.source_hf_code_link::text, ' | ' ORDER BY b.source_hf_code_link::text)
            FILTER (WHERE b.source_hf_code_link IS NOT NULL) AS source_hf_code_links
    FROM surveillance_audit.hf_catchment_bridge b
    WHERE b.ppc_code IS NOT NULL
    GROUP BY
        b.ppc_code::text,
        b.facility_code_resolved::text
),
ppc_summary AS (
    SELECT
        bd.ppc_code,
        count(*) AS ppc_facility_count,
        count(*) FILTER (WHERE NOT bd.facility_match_ok) AS ppc_unresolved_facility_count,
        sum(bd.bridge_rows_collapsed_count) AS ppc_bridge_rows_collapsed_count
    FROM bridge_dedup bd
    GROUP BY bd.ppc_code
),
roster_scope AS (
    SELECT
        r.*
    FROM iccm_work.chv_assignment_roster r
    WHERE r.assignment_scope_type = 'assignment'
      AND r.catchment_org_unit_uid IS NOT NULL
)
SELECT
    'iccm_work.chv_assignment_roster'::text AS roster_source_table,
    'surveillance_audit.hf_catchment_bridge'::text AS hf_bridge_source_table,
    'catchment_org_unit_code_to_ppc_code'::text AS join_method,
    rs.assignment_scope_key
        || ':'
        || COALESCE(bd.facility_code_resolved, 'UNMATCHED_HF') AS slice_row_id,
    rs.activity_uid,
    rs.assignment_scope_key,
    rs.assignment_uid,
    rs.assignment_code,
    rs.assignment_status,
    rs.assignment_deleted,
    rs.assignment_active_flag,
    rs.roster_active_flag,
    rs.chv_team_uid,
    rs.chv_team_code,
    rs.chv_code_current,
    rs.team_user_first_names as chv_team_user_first_names,
    rs.chv_team_disabled,
    rs.catchment_org_unit_uid,
    rs.catchment_org_unit_code,
    rs.catchment_org_unit_name,
    rs.catchment_org_unit_level,
    rs.district_org_unit_uid,
    rs.district_org_unit_code,
    rs.district_org_unit_name,
    rs.governorate_org_unit_uid,
    rs.governorate_org_unit_code,
    rs.governorate_org_unit_name,
    rs.catchment_active_chv_assignment_count,
    rs.catchment_many_active_chv_assignments_flag,
    bd.ppc_code AS bridge_ppc_code,
    bd.facility_code_resolved AS hf_code,
    bd.facility_code_source AS hf_code_source,
    bd.facility_match_ok AS hf_facility_match_ok,
    bd.facility_name AS hf_name,
    bd.facility_type AS hf_type,
    bd.facility_owner AS hf_owner,
    bd.bridge_district_code,
    bd.bridge_district_name,
    bd.bridge_governorate_name,
    COALESCE(bd.bridge_rows_collapsed_count, 0) AS bridge_rows_collapsed_count,
    COALESCE(bd.bridge_catchment_count, 0) AS bridge_catchment_count,
    bd.min_bridge_catchment_id,
    bd.max_bridge_catchment_id,
    bd.source_hf_codes,
    bd.source_hf_code_links,
    COALESCE(ps.ppc_facility_count, 0) AS ppc_facility_count,
    COALESCE(ps.ppc_unresolved_facility_count, 0) AS ppc_unresolved_facility_count,
    COALESCE(ps.ppc_bridge_rows_collapsed_count, 0) AS ppc_bridge_rows_collapsed_count,
    COALESCE(ps.ppc_facility_count, 0) > 1 AS ppc_has_multiple_facilities_flag,
    bd.ppc_code IS NULL AS unmatched_chv_catchment_flag,
    bd.ppc_code IS NOT NULL
        AND rs.district_org_unit_code IS NOT NULL
        AND bd.bridge_district_code IS NOT NULL
        AND rs.district_org_unit_code <> bd.bridge_district_code AS district_code_mismatch_flag,
    CASE
        WHEN bd.ppc_code IS NULL THEN 'UNMATCHED_CHV_CATCHMENT'
        WHEN COALESCE(ps.ppc_facility_count, 0) > 1 THEN 'MATCHED_PPC_MULTIPLE_FACILITIES'
        WHEN NOT COALESCE(bd.facility_match_ok, false) THEN 'MATCHED_UNRESOLVED_HF'
        ELSE 'MATCHED_RESOLVED_HF'
    END AS hf_match_status,
    now() AS built_at
FROM roster_scope rs
LEFT JOIN bridge_dedup bd
    ON bd.ppc_code = rs.catchment_org_unit_code::text
LEFT JOIN ppc_summary ps
    ON ps.ppc_code = rs.catchment_org_unit_code::text;

CREATE UNIQUE INDEX chv_hf_catchment_support_slice_row_uidx
    ON iccm_work.chv_hf_catchment_support_slice (
        assignment_scope_key,
        COALESCE(hf_code, 'UNMATCHED_HF')
    );

CREATE INDEX chv_hf_catchment_support_slice_catchment_idx
    ON iccm_work.chv_hf_catchment_support_slice (catchment_org_unit_uid);

CREATE INDEX chv_hf_catchment_support_slice_hf_idx
    ON iccm_work.chv_hf_catchment_support_slice (hf_code);

CREATE INDEX chv_hf_catchment_support_slice_district_idx
    ON iccm_work.chv_hf_catchment_support_slice (district_org_unit_code);

CREATE INDEX chv_hf_catchment_support_slice_flags_idx
    ON iccm_work.chv_hf_catchment_support_slice (
        hf_match_status,
        ppc_has_multiple_facilities_flag,
        unmatched_chv_catchment_flag
    );

COMMENT ON TABLE iccm_work.chv_hf_catchment_support_slice IS
    'ICCM/CHV support slice linking CHV roster assignment catchments to HF facilities through deduplicated surveillance PPC catchment bridge. Not a CHV activity fact.';

ANALYZE iccm_work.chv_hf_catchment_support_slice;
