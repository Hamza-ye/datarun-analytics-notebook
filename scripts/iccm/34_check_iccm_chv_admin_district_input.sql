-- Check the generated ICCM CHV admin-district input.

\pset null 'NULL'

\echo '1) Grain and source coverage'
SELECT
    count(*) AS rows,
    count(DISTINCT chv_admin_input_key) AS distinct_keys,
    count(DISTINCT chv_code_norm) AS distinct_chv_codes,
    count(*) FILTER (WHERE legacy_rows IS NOT NULL) AS legacy_codes,
    count(*) FILTER (WHERE current_chv_team_count IS NOT NULL) AS current_chv_codes,
    count(*) FILTER (WHERE tfc_target_rows IS NOT NULL) AS tfc_target_codes,
    count(*) FILTER (
        WHERE current_chv_team_count IS NULL
          AND tfc_target_rows IS NOT NULL
    ) AS target_only_codes
FROM iccm_work.iccm_chv_admin_district_input;

\echo '2) Evidence status and source policy'
SELECT
    identity_evidence_status,
    admin_source_policy,
    admin_status,
    admin_quality_status,
    count(*) AS chv_codes
FROM iccm_work.iccm_chv_admin_district_input
GROUP BY
    identity_evidence_status,
    admin_source_policy,
    admin_status,
    admin_quality_status
ORDER BY chv_codes DESC, identity_evidence_status, admin_quality_status;

\echo '3) Admin district resolution'
SELECT
    admin_status,
    admin_quality_status,
    count(*) AS chv_codes,
    count(DISTINCT candidate_admin_district_code) FILTER (
        WHERE candidate_admin_district_code IS NOT NULL
    ) AS candidate_districts,
    count(*) FILTER (WHERE candidate_admin_district_org_unit_uid IS NULL)
        AS missing_platform_district
FROM iccm_work.iccm_chv_admin_district_input
GROUP BY admin_status, admin_quality_status
ORDER BY chv_codes DESC;

\echo '4) Assignment and TFC district relation to candidate admin district'
SELECT
    count(*) AS chv_codes,
    count(*) FILTER (WHERE assignment_district_mismatch_rows > 0)
        AS codes_with_assignment_district_mismatch,
    sum(assignment_district_mismatch_rows) AS assignment_district_mismatch_rows,
    count(*) FILTER (WHERE tfc_target_district_mismatch_rows > 0)
        AS codes_with_tfc_target_district_mismatch,
    sum(tfc_target_district_mismatch_rows) AS tfc_target_district_mismatch_rows,
    count(*) FILTER (WHERE assignment_district_count > 1)
        AS codes_with_multiple_assignment_districts,
    count(*) FILTER (WHERE target_parent_district_count > 1)
        AS codes_with_multiple_tfc_target_districts
FROM iccm_work.iccm_chv_admin_district_input;

\echo '5) Target-only rows'
SELECT
    chv_code_norm,
    identity_evidence_status,
    admin_source_policy,
    admin_status,
    admin_quality_status,
    candidate_admin_district_code,
    candidate_admin_district_org_unit_name,
    legacy_rows,
    current_chv_team_count,
    tfc_target_rows,
    target_chv_org_unit_code,
    target_chv_org_unit_name,
    target_parent_district_codes,
    tfc_team_codes
FROM iccm_work.iccm_chv_admin_district_input
WHERE current_chv_team_count IS NULL
  AND tfc_target_rows IS NOT NULL
ORDER BY chv_code_norm;

\echo '6) Warning and unresolved samples'
SELECT
    chv_code_norm,
    identity_evidence_status,
    admin_source_policy,
    admin_status,
    admin_quality_status,
    candidate_admin_district_code,
    candidate_admin_district_org_unit_name,
    legacy_district_code,
    assignment_district_codes,
    assignment_district_mismatch_rows,
    target_parent_district_codes,
    tfc_target_district_mismatch_rows,
    chv_team_code,
    target_chv_org_unit_code,
    tfc_team_codes
FROM iccm_work.iccm_chv_admin_district_input
WHERE admin_status <> 'valid'
ORDER BY admin_status, admin_quality_status, chv_code_norm
LIMIT 160;

\echo '7) Duplicate and invariant checks'
WITH checks AS (
    SELECT 'duplicate_admin_input_key' AS check_name, count(*) AS issue_count
    FROM (
        SELECT chv_admin_input_key
        FROM iccm_work.iccm_chv_admin_district_input
        GROUP BY chv_admin_input_key
        HAVING count(*) > 1
    ) d
    UNION ALL
    SELECT 'duplicate_chv_code_norm', count(*)
    FROM (
        SELECT chv_code_norm
        FROM iccm_work.iccm_chv_admin_district_input
        GROUP BY chv_code_norm
        HAVING count(*) > 1
    ) d
    UNION ALL
    SELECT 'legacy_district_unstable', count(*)
    FROM iccm_work.iccm_chv_admin_district_input
    WHERE COALESCE(legacy_district_count, 1) > 1
    UNION ALL
    SELECT 'legacy_district_code_prefix_mismatch', count(*)
    FROM iccm_work.iccm_chv_admin_district_input
    WHERE legacy_rows IS NOT NULL
      AND legacy_district_code IS DISTINCT FROM chv_code_admin_district_prefix
    UNION ALL
    SELECT 'missing_candidate_admin_district_code', count(*)
    FROM iccm_work.iccm_chv_admin_district_input
    WHERE candidate_admin_district_code IS NULL
    UNION ALL
    SELECT 'candidate_admin_district_not_level3_platform_ou', count(*)
    FROM iccm_work.iccm_chv_admin_district_input
    WHERE candidate_admin_district_org_unit_uid IS NULL
    UNION ALL
    SELECT 'target_only_without_warning_status', count(*)
    FROM iccm_work.iccm_chv_admin_district_input
    WHERE current_chv_team_count IS NULL
      AND tfc_target_rows IS NOT NULL
      AND admin_quality_status <> 'valid_with_warning_target_only_identity'
)
SELECT check_name, issue_count
FROM checks
ORDER BY check_name;

\echo '8) District counts by source policy'
SELECT
    admin_source_policy,
    candidate_admin_district_code,
    candidate_admin_district_org_unit_name,
    count(*) AS chv_codes
FROM iccm_work.iccm_chv_admin_district_input
GROUP BY
    admin_source_policy,
    candidate_admin_district_code,
    candidate_admin_district_org_unit_name
ORDER BY admin_source_policy, chv_codes DESC, candidate_admin_district_code
LIMIT 160;
