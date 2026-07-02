-- Check the ICCM/CHV HF catchment support slice after running
-- 16_build_chv_hf_catchment_support_slice.sql.

\pset null 'NULL'

WITH bridge_dedup AS (
    SELECT
        b.ppc_code::text AS ppc_code,
        b.facility_code_resolved::text AS facility_code_resolved
    FROM surveillance_audit.hf_catchment_bridge b
    WHERE b.ppc_code IS NOT NULL
    GROUP BY
        b.ppc_code::text,
        b.facility_code_resolved::text
),
ppc_summary AS (
    SELECT
        bd.ppc_code,
        count(*) AS ppc_facility_count
    FROM bridge_dedup bd
    GROUP BY bd.ppc_code
),
roster_scope AS (
    SELECT
        r.assignment_scope_key,
        r.catchment_org_unit_uid,
        r.catchment_org_unit_code
    FROM iccm_work.chv_assignment_roster r
    WHERE r.assignment_scope_type = 'assignment'
      AND r.catchment_org_unit_uid IS NOT NULL
),
expected AS (
    SELECT
        count(*) AS roster_assignment_catchment_rows,
        count(DISTINCT rs.catchment_org_unit_uid) AS roster_catchment_uids,
        count(DISTINCT rs.catchment_org_unit_code) AS roster_catchment_codes,
        sum(GREATEST(COALESCE(ps.ppc_facility_count, 0), 1)) AS expected_slice_rows
    FROM roster_scope rs
    LEFT JOIN ppc_summary ps
        ON ps.ppc_code = rs.catchment_org_unit_code::text
),
actual AS (
    SELECT
        count(*) AS slice_rows,
        count(DISTINCT assignment_scope_key) AS slice_assignment_scope_keys,
        count(DISTINCT catchment_org_unit_uid) AS slice_catchment_uids,
        count(DISTINCT catchment_org_unit_code) AS slice_catchment_codes,
        count(DISTINCT hf_code) FILTER (WHERE hf_code IS NOT NULL) AS slice_hfs
    FROM iccm_work.chv_hf_catchment_support_slice
)
SELECT
    e.roster_assignment_catchment_rows,
    a.slice_rows,
    a.slice_rows - e.expected_slice_rows AS row_delta_from_expected,
    e.roster_catchment_uids,
    a.slice_catchment_uids,
    e.roster_catchment_codes,
    a.slice_catchment_codes,
    a.slice_assignment_scope_keys,
    a.slice_hfs
FROM expected e
CROSS JOIN actual a;

WITH checks AS (
    SELECT 'duplicate_assignment_hf_grain' AS check_name, count(*) AS issue_count
    FROM (
        SELECT assignment_scope_key, COALESCE(hf_code, 'UNMATCHED_HF')
        FROM iccm_work.chv_hf_catchment_support_slice
        GROUP BY assignment_scope_key, COALESCE(hf_code, 'UNMATCHED_HF')
        HAVING count(*) > 1
    ) d
    UNION ALL
    SELECT 'rows_without_assignment_scope_key', count(*)
    FROM iccm_work.chv_hf_catchment_support_slice
    WHERE assignment_scope_key IS NULL
    UNION ALL
    SELECT 'rows_without_catchment', count(*)
    FROM iccm_work.chv_hf_catchment_support_slice
    WHERE catchment_org_unit_uid IS NULL
       OR catchment_org_unit_code IS NULL
    UNION ALL
    SELECT 'district_code_mismatch_rows', count(*)
    FROM iccm_work.chv_hf_catchment_support_slice
    WHERE district_code_mismatch_flag
)
SELECT check_name, issue_count
FROM checks
ORDER BY check_name;

WITH relationship_observations AS (
    SELECT 'rows_with_multiple_facility_ppc' AS observation_name, count(*) AS observed_count
    FROM iccm_work.chv_hf_catchment_support_slice
    WHERE ppc_has_multiple_facilities_flag
    UNION ALL
    SELECT 'catchments_with_multiple_hfs', count(*)
    FROM (
        SELECT catchment_org_unit_code
        FROM iccm_work.chv_hf_catchment_support_slice
        GROUP BY catchment_org_unit_code
        HAVING count(DISTINCT hf_code) FILTER (WHERE hf_code IS NOT NULL) > 1
    ) d
    UNION ALL
    SELECT 'max_hfs_per_catchment', max(hf_count)
    FROM (
        SELECT
            catchment_org_unit_code,
            count(DISTINCT hf_code) FILTER (WHERE hf_code IS NOT NULL) AS hf_count
        FROM iccm_work.chv_hf_catchment_support_slice
        GROUP BY catchment_org_unit_code
    ) d
    UNION ALL
    SELECT 'hfs_serving_multiple_catchments', count(*)
    FROM (
        SELECT hf_code
        FROM iccm_work.chv_hf_catchment_support_slice
        WHERE hf_code IS NOT NULL
        GROUP BY hf_code
        HAVING count(DISTINCT catchment_org_unit_code) > 1
    ) d
    UNION ALL
    SELECT 'max_catchments_per_hf', max(catchment_count)
    FROM (
        SELECT
            hf_code,
            count(DISTINCT catchment_org_unit_code) AS catchment_count
        FROM iccm_work.chv_hf_catchment_support_slice
        WHERE hf_code IS NOT NULL
        GROUP BY hf_code
    ) d
)
SELECT observation_name, observed_count
FROM relationship_observations
ORDER BY observation_name;

SELECT
    hf_match_status,
    count(*) AS rows,
    count(DISTINCT assignment_scope_key) AS assignment_scopes,
    count(DISTINCT catchment_org_unit_uid) AS catchment_uids,
    count(DISTINCT catchment_org_unit_code) AS catchment_codes,
    count(DISTINCT hf_code) FILTER (WHERE hf_code IS NOT NULL) AS hf_codes
FROM iccm_work.chv_hf_catchment_support_slice
GROUP BY hf_match_status
ORDER BY hf_match_status;

SELECT
    count(*) AS rows,
    count(DISTINCT catchment_org_unit_code) AS catchment_codes,
    sum(bridge_rows_collapsed_count) AS bridge_rows_collapsed,
    sum(bridge_catchment_count) AS bridge_catchment_count
FROM iccm_work.chv_hf_catchment_support_slice
WHERE bridge_rows_collapsed_count > 1;

SELECT
    catchment_org_unit_code,
    district_org_unit_code,
    count(*) AS rows,
    min(hf_match_status) AS hf_match_status
FROM iccm_work.chv_hf_catchment_support_slice
WHERE unmatched_chv_catchment_flag
GROUP BY
    catchment_org_unit_code,
    district_org_unit_code
ORDER BY catchment_org_unit_code;

SELECT
    district_org_unit_code,
    district_org_unit_name,
    count(*) AS slice_rows,
    count(DISTINCT catchment_org_unit_code) AS catchment_codes,
    count(DISTINCT hf_code) FILTER (WHERE hf_code IS NOT NULL) AS hf_codes,
    count(*) FILTER (WHERE unmatched_chv_catchment_flag) AS unmatched_rows
FROM iccm_work.chv_hf_catchment_support_slice
GROUP BY
    district_org_unit_code,
    district_org_unit_name
ORDER BY district_org_unit_code;
