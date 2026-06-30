-- Check the ICCM/CHV assignment roster surface after running
-- 03_build_chv_assignment_roster.sql.

\pset null 'NULL'

WITH source_counts AS (
    WITH chv_activity AS (
        SELECT id
        FROM public.activity
        WHERE uid = 'ukOZze4TzAU'
    ),
    teams AS (
        SELECT t.*
        FROM public.team t
        JOIN chv_activity ca
            ON ca.id = t.activity_id
    ),
    assignments AS (
        SELECT ass.*
        FROM public.assignment ass
        JOIN chv_activity ca
            ON ca.id = ass.activity_id
    )
    SELECT 'source_teams' AS metric, count(*)::bigint AS value FROM teams
    UNION ALL
    SELECT 'source_all_assignments', count(*) FROM assignments
    UNION ALL
    SELECT 'source_active_assignments', count(*) FROM assignments WHERE COALESCE(deleted, false) = false
    UNION ALL
    SELECT 'source_deleted_assignments', count(*) FROM assignments WHERE COALESCE(deleted, false) = true
    UNION ALL
    SELECT 'source_teams_without_any_assignment', count(*)
    FROM teams t
    WHERE NOT EXISTS (
        SELECT 1
        FROM assignments a
        WHERE a.team_id = t.id
    )
),
roster_counts AS (
    SELECT 'roster_rows' AS metric, count(*)::bigint AS value FROM iccm_work.chv_assignment_roster
    UNION ALL
    SELECT 'roster_assignment_rows', count(*) FROM iccm_work.chv_assignment_roster WHERE assignment_scope_type = 'assignment'
    UNION ALL
    SELECT 'roster_team_without_assignment_rows', count(*) FROM iccm_work.chv_assignment_roster WHERE assignment_scope_type = 'team_without_assignment'
    UNION ALL
    SELECT 'roster_active_assignment_rows', count(*) FROM iccm_work.chv_assignment_roster WHERE assignment_active_flag
    UNION ALL
    SELECT 'roster_deleted_assignment_rows', count(*) FROM iccm_work.chv_assignment_roster WHERE assignment_deleted
    UNION ALL
    SELECT 'roster_distinct_teams', count(DISTINCT chv_team_uid) FROM iccm_work.chv_assignment_roster
    UNION ALL
    SELECT 'roster_distinct_catchments', count(DISTINCT catchment_org_unit_uid) FROM iccm_work.chv_assignment_roster
    UNION ALL
    SELECT 'roster_distinct_districts', count(DISTINCT district_org_unit_uid) FROM iccm_work.chv_assignment_roster
)
SELECT metric, value
FROM source_counts
UNION ALL
SELECT metric, value
FROM roster_counts
ORDER BY metric;

WITH checks AS (
    SELECT 'duplicate_assignment_scope_key' AS check_name, count(*) AS issue_count
    FROM (
        SELECT assignment_scope_key
        FROM iccm_work.chv_assignment_roster
        GROUP BY assignment_scope_key
        HAVING count(*) > 1
    ) d
    UNION ALL
    SELECT 'duplicate_assignment_uid', count(*)
    FROM (
        SELECT assignment_uid
        FROM iccm_work.chv_assignment_roster
        WHERE assignment_uid IS NOT NULL
        GROUP BY assignment_uid
        HAVING count(*) > 1
    ) d
    UNION ALL
    SELECT 'assignment_rows_missing_catchment', count(*)
    FROM iccm_work.chv_assignment_roster
    WHERE assignment_scope_type = 'assignment'
      AND catchment_missing_flag
    UNION ALL
    SELECT 'assignment_rows_missing_district', count(*)
    FROM iccm_work.chv_assignment_roster
    WHERE assignment_scope_type = 'assignment'
      AND district_missing_flag
    UNION ALL
    SELECT 'assignment_rows_missing_governorate', count(*)
    FROM iccm_work.chv_assignment_roster
    WHERE assignment_scope_type = 'assignment'
      AND governorate_missing_flag
    UNION ALL
    SELECT 'teams_without_user', count(DISTINCT chv_team_uid)
    FROM iccm_work.chv_assignment_roster
    WHERE NOT team_has_user_flag
    UNION ALL
    SELECT 'teams_with_user_but_without_first_name', count(DISTINCT chv_team_uid)
    FROM iccm_work.chv_assignment_roster
    WHERE team_user_count > 0
      AND team_user_first_names IS NULL
    UNION ALL
    SELECT 'teams_with_many_users', count(DISTINCT chv_team_uid)
    FROM iccm_work.chv_assignment_roster
    WHERE team_many_users_flag
    UNION ALL
    SELECT 'teams_with_multiple_user_first_names', count(DISTINCT chv_team_uid)
    FROM iccm_work.chv_assignment_roster
    WHERE position(' | ' in team_user_first_names) > 0
    UNION ALL
    SELECT 'teams_with_duplicate_code', count(DISTINCT chv_team_uid)
    FROM iccm_work.chv_assignment_roster
    WHERE team_code_duplicate_flag
)
SELECT check_name, issue_count
FROM checks
ORDER BY check_name;

WITH relationship_observations AS (
    SELECT 'teams_with_many_active_assignments' AS observation_name, count(DISTINCT chv_team_uid) AS observed_count
    FROM iccm_work.chv_assignment_roster
    WHERE team_many_active_assignments_flag
    UNION ALL
    SELECT 'max_active_assignments_per_team', max(team_active_assignment_count)
    FROM iccm_work.chv_assignment_roster
    UNION ALL
    SELECT 'catchments_with_many_active_chv_assignments', count(DISTINCT catchment_org_unit_uid)
    FROM iccm_work.chv_assignment_roster
    WHERE catchment_many_active_chv_assignments_flag
    UNION ALL
    SELECT 'max_active_chvs_per_catchment', max(catchment_active_chv_assignment_count)
    FROM iccm_work.chv_assignment_roster
)
SELECT observation_name, observed_count
FROM relationship_observations
ORDER BY observation_name;

SELECT
    assignment_scope_type,
    assignment_status,
    assignment_deleted,
    catchment_org_unit_level,
    catchment_parent_org_unit_level,
    catchment_grandparent_org_unit_level,
    count(*) AS rows
FROM iccm_work.chv_assignment_roster
GROUP BY
    assignment_scope_type,
    assignment_status,
    assignment_deleted,
    catchment_org_unit_level,
    catchment_parent_org_unit_level,
    catchment_grandparent_org_unit_level
ORDER BY
    assignment_scope_type,
    assignment_deleted,
    catchment_org_unit_level;

SELECT
    assignment_scope_key,
    chv_team_code,
    chv_team_name,
    team_user_count,
    team_user_first_names,
    team_user_labels,
    chv_team_disabled
FROM iccm_work.chv_assignment_roster
WHERE assignment_scope_type = 'team_without_assignment'
ORDER BY chv_team_code
LIMIT 30;
