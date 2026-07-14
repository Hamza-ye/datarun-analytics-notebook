-- Check the regular supply assignment roster after running
-- 05_build_supply_regular_assignment_roster.sql.

\pset null 'NULL'

WITH source_counts AS (
    SELECT
        a.code AS activity_code,
        a.uid AS activity_uid,
        count(*) AS source_assignments,
        count(*) FILTER (WHERE COALESCE(ass.deleted, false) = false) AS source_active_assignments,
        count(*) FILTER (WHERE COALESCE(ass.deleted, false) = true) AS source_deleted_assignments,
        count(DISTINCT ass.team_id) AS source_teams,
        count(DISTINCT ass.org_unit_id) AS source_org_units
    FROM public.activity a
    JOIN public.assignment ass
        ON ass.activity_id = a.id
    WHERE a.uid IN ('OKP7MWeEEZe', 'c1bnCUk9Ywi')
    GROUP BY a.code, a.uid
),
roster_counts AS (
    SELECT
        activity_code,
        activity_uid,
        count(*) AS roster_rows,
        count(*) FILTER (WHERE assignment_active_flag) AS roster_active_assignments,
        count(*) FILTER (WHERE assignment_deleted) AS roster_deleted_assignments,
        count(DISTINCT actor_team_uid) AS roster_teams,
        count(DISTINCT stock_org_unit_uid) AS roster_org_units,
        count(DISTINCT district_org_unit_uid) AS roster_districts,
        count(DISTINCT governorate_org_unit_uid) AS roster_governorates
    FROM supply_work.supply_regular_assignment_roster
    GROUP BY activity_code, activity_uid
)
SELECT
    coalesce(sc.activity_code, rc.activity_code) AS activity_code,
    coalesce(sc.activity_uid, rc.activity_uid) AS activity_uid,
    sc.source_assignments,
    rc.roster_rows,
    rc.roster_rows - sc.source_assignments AS roster_minus_source_assignments,
    sc.source_active_assignments,
    rc.roster_active_assignments,
    sc.source_deleted_assignments,
    rc.roster_deleted_assignments,
    sc.source_teams,
    rc.roster_teams,
    sc.source_org_units,
    rc.roster_org_units,
    rc.roster_districts,
    rc.roster_governorates
FROM source_counts sc
FULL OUTER JOIN roster_counts rc
    ON rc.activity_uid = sc.activity_uid
ORDER BY activity_code;

WITH checks AS (
    SELECT 'duplicate_assignment_scope_key' AS check_name, count(*) AS issue_count
    FROM (
        SELECT assignment_scope_key
        FROM supply_work.supply_regular_assignment_roster
        GROUP BY assignment_scope_key
        HAVING count(*) > 1
    ) d
    UNION ALL
    SELECT 'duplicate_activity_assignment_uid', count(*)
    FROM (
        SELECT activity_uid, assignment_uid
        FROM supply_work.supply_regular_assignment_roster
        GROUP BY activity_uid, assignment_uid
        HAVING count(*) > 1
    ) d
    UNION ALL
    SELECT 'rows_missing_actor_team', count(*)
    FROM supply_work.supply_regular_assignment_roster
    WHERE actor_team_missing_flag
    UNION ALL
    SELECT 'rows_missing_stock_org_unit', count(*)
    FROM supply_work.supply_regular_assignment_roster
    WHERE stock_org_unit_missing_flag
    UNION ALL
    SELECT 'rows_missing_stock_org_unit_level', count(*)
    FROM supply_work.supply_regular_assignment_roster
    WHERE stock_org_unit_level_missing_flag
    UNION ALL
    SELECT 'rows_missing_district', count(*)
    FROM supply_work.supply_regular_assignment_roster
    WHERE district_missing_flag
    UNION ALL
    SELECT 'rows_missing_governorate', count(*)
    FROM supply_work.supply_regular_assignment_roster
    WHERE governorate_missing_flag
)
SELECT check_name, issue_count
FROM checks
ORDER BY check_name;

SELECT
    activity_code,
    assignment_deleted,
    stock_org_unit_level,
    stock_parent_org_unit_level,
    stock_grandparent_org_unit_level,
    count(*) AS rows
FROM supply_work.supply_regular_assignment_roster
GROUP BY
    activity_code,
    assignment_deleted,
    stock_org_unit_level,
    stock_parent_org_unit_level,
    stock_grandparent_org_unit_level
ORDER BY
    activity_code,
    assignment_deleted,
    stock_org_unit_level,
    stock_parent_org_unit_level;
