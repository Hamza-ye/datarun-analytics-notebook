-- Check the generated ICCM CHV identity/catchment-scope input.

\pset null 'NULL'

\echo '1) Grain and row counts'
SELECT
    count(*) AS rows,
    count(DISTINCT chv_scope_input_key) AS distinct_keys,
    count(DISTINCT chv_team_uid) AS chv_teams,
    count(DISTINCT assignment_uid) FILTER (WHERE assignment_uid IS NOT NULL)
        AS active_assignments,
    count(DISTINCT catchment_org_unit_uid) FILTER (WHERE catchment_org_unit_uid IS NOT NULL)
        AS catchments,
    count(DISTINCT assignment_district_org_unit_uid)
        FILTER (WHERE assignment_district_org_unit_uid IS NOT NULL)
        AS assignment_districts
FROM iccm_work.iccm_chv_scope_input;

\echo '2) Row type and quality status'
SELECT
    scope_row_type,
    scope_quality_status,
    count(*) AS rows,
    count(DISTINCT chv_team_uid) AS chv_teams,
    count(DISTINCT assignment_uid) FILTER (WHERE assignment_uid IS NOT NULL)
        AS active_assignments,
    count(DISTINCT catchment_org_unit_uid) FILTER (WHERE catchment_org_unit_uid IS NOT NULL)
        AS catchments
FROM iccm_work.iccm_chv_scope_input
GROUP BY scope_row_type, scope_quality_status
ORDER BY rows DESC;

\echo '3) Team user status'
SELECT
    team_user_status,
    count(DISTINCT chv_team_uid) AS chv_teams,
    count(*) AS rows
FROM iccm_work.iccm_chv_scope_input
GROUP BY team_user_status
ORDER BY chv_teams DESC;

\echo '4) Duplicate checks'
WITH checks AS (
    SELECT 'duplicate_chv_scope_input_key' AS check_name, count(*) AS issue_count
    FROM (
        SELECT chv_scope_input_key
        FROM iccm_work.iccm_chv_scope_input
        GROUP BY chv_scope_input_key
        HAVING count(*) > 1
    ) d
    UNION ALL
    SELECT 'duplicate_assignment_uid', count(*)
    FROM (
        SELECT assignment_uid
        FROM iccm_work.iccm_chv_scope_input
        WHERE assignment_uid IS NOT NULL
        GROUP BY assignment_uid
        HAVING count(*) > 1
    ) d
    UNION ALL
    SELECT 'enabled_chv_team_without_scope_row', count(*)
    FROM (
        SELECT t.uid
        FROM public.team t
        JOIN public.activity a
            ON a.id = t.activity_id
           AND a.uid = 'ukOZze4TzAU'
        LEFT JOIN iccm_work.iccm_chv_scope_input s
            ON s.chv_team_uid = t.uid
        WHERE NOT COALESCE(t.disabled, false)
          AND s.chv_team_uid IS NULL
    ) d
)
SELECT check_name, issue_count
FROM checks
ORDER BY check_name;

\echo '5) Warning/unresolved samples'
SELECT
    scope_row_type,
    scope_quality_status,
    chv_team_code,
    chv_team_name,
    chv_code_admin_district_prefix,
    assignment_uid,
    catchment_org_unit_code,
    catchment_org_unit_name,
    assignment_district_org_unit_code,
    assignment_district_org_unit_name,
    active_assignment_count,
    assignment_district_count,
    team_user_status
FROM iccm_work.iccm_chv_scope_input
WHERE scope_quality_status <> 'valid'
ORDER BY scope_quality_status, chv_team_code, catchment_org_unit_code
LIMIT 100;
