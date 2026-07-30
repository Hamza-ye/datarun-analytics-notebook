-- Read-only checks for reference/master-list contract strategy.
--
-- Scope:
-- - project/activity/team/team_user/app_user
-- - assignment
-- - org_unit hierarchy, groups, and geoms
-- - observed participation from data_submission
--
-- These checks are evidence for the canonical-list strategy research. They do
-- not create or modify database objects.

\pset null 'NULL'

\echo '1) Public reference table inventory'
SELECT 'project' AS table_name,
       count(*) AS rows,
       count(DISTINCT uid) AS distinct_uid,
       count(*) FILTER (WHERE uid IS NULL) AS missing_uid,
       min(_airbyte_extracted_at) AS min_extracted_at,
       max(_airbyte_extracted_at) AS max_extracted_at
FROM public.project
UNION ALL
SELECT 'activity',
       count(*),
       count(DISTINCT uid),
       count(*) FILTER (WHERE uid IS NULL),
       min(_airbyte_extracted_at),
       max(_airbyte_extracted_at)
FROM public.activity
UNION ALL
SELECT 'team',
       count(*),
       count(DISTINCT uid),
       count(*) FILTER (WHERE uid IS NULL),
       min(_airbyte_extracted_at),
       max(_airbyte_extracted_at)
FROM public.team
UNION ALL
SELECT 'assignment',
       count(*),
       count(DISTINCT uid),
       count(*) FILTER (WHERE uid IS NULL),
       min(_airbyte_extracted_at),
       max(_airbyte_extracted_at)
FROM public.assignment
UNION ALL
SELECT 'org_unit',
       count(*),
       count(DISTINCT uid),
       count(*) FILTER (WHERE uid IS NULL),
       min(_airbyte_extracted_at),
       max(_airbyte_extracted_at)
FROM public.org_unit
UNION ALL
SELECT 'app_user',
       count(*),
       count(DISTINCT uid),
       count(*) FILTER (WHERE uid IS NULL),
       min(_airbyte_extracted_at),
       max(_airbyte_extracted_at)
FROM public.app_user
UNION ALL
SELECT 'team_user',
       count(*),
       count(DISTINCT team_id || ':' || user_id),
       count(*) FILTER (WHERE team_id IS NULL OR user_id IS NULL),
       min(_airbyte_extracted_at),
       max(_airbyte_extracted_at)
FROM junction_relations.junction_team_user
ORDER BY table_name;

\echo '2) Relationship integrity'
SELECT 'activity_missing_project' AS check_name, count(*) AS issue_count
FROM public.activity a
LEFT JOIN public.project p
    ON p.id = a.project_id
WHERE p.id IS NULL
UNION ALL
SELECT 'team_missing_activity', count(*)
FROM public.team t
LEFT JOIN public.activity a
    ON a.id = t.activity_id
WHERE a.id IS NULL
UNION ALL
SELECT 'assignment_missing_activity', count(*)
FROM public.assignment ass
LEFT JOIN public.activity a
    ON a.id = ass.activity_id
WHERE a.id IS NULL
UNION ALL
SELECT 'assignment_missing_team', count(*)
FROM public.assignment ass
LEFT JOIN public.team t
    ON t.id = ass.team_id
WHERE t.id IS NULL
UNION ALL
SELECT 'assignment_missing_org_unit', count(*)
FROM public.assignment ass
LEFT JOIN public.org_unit ou
    ON ou.id = ass.org_unit_id
WHERE ou.id IS NULL
UNION ALL
SELECT 'org_unit_missing_parent_nonroot', count(*)
FROM public.org_unit ou
LEFT JOIN public.org_unit p
    ON p.id = ou.parent_id
WHERE ou.parent_id IS NOT NULL
  AND p.id IS NULL
UNION ALL
SELECT 'team_user_missing_team', count(*)
FROM junction_relations.junction_team_user tu
LEFT JOIN public.team t
    ON t.id = tu.team_id
WHERE t.id IS NULL
UNION ALL
SELECT 'team_user_missing_user', count(*)
FROM junction_relations.junction_team_user tu
LEFT JOIN public.app_user u
    ON u.id = tu.user_id
WHERE u.id IS NULL;

\echo '3) Org-unit hierarchy profile'
SELECT
    level,
    count(*) AS org_units,
    count(*) FILTER (WHERE parent_id IS NULL) AS roots,
    count(DISTINCT parent_id) AS parents,
    count(*) FILTER (WHERE code IS NULL OR btrim(code) = '') AS missing_code,
    count(*) FILTER (WHERE path IS NULL OR btrim(path) = '') AS missing_path
FROM public.org_unit
GROUP BY level
ORDER BY level NULLS LAST;

\echo '4) Identifier and code uniqueness'
SELECT 'org_unit_code' AS key_name,
       count(*) AS duplicate_groups,
       COALESCE(sum(n), 0) AS rows_in_duplicate_groups
FROM (
    SELECT code, count(*) AS n
    FROM public.org_unit
    GROUP BY code
    HAVING count(*) > 1
) d
UNION ALL
SELECT 'org_unit_name',
       count(*),
       COALESCE(sum(n), 0)
FROM (
    SELECT name, count(*) AS n
    FROM public.org_unit
    GROUP BY name
    HAVING count(*) > 1
) d
UNION ALL
SELECT 'team_code_global',
       count(*),
       COALESCE(sum(n), 0)
FROM (
    SELECT code, count(*) AS n
    FROM public.team
    GROUP BY code
    HAVING count(*) > 1
) d
UNION ALL
SELECT 'team_code_per_activity',
       count(*),
       COALESCE(sum(n), 0)
FROM (
    SELECT activity_id, code, count(*) AS n
    FROM public.team
    GROUP BY activity_id, code
    HAVING count(*) > 1
) d
UNION ALL
SELECT 'assignment_code_global',
       count(*),
       COALESCE(sum(n), 0)
FROM (
    SELECT code, count(*) AS n
    FROM public.assignment
    GROUP BY code
    HAVING count(*) > 1
) d
UNION ALL
SELECT 'assignment_code_per_activity',
       count(*),
       COALESCE(sum(n), 0)
FROM (
    SELECT activity_id, code, count(*) AS n
    FROM public.assignment
    GROUP BY activity_id, code
    HAVING count(*) > 1
) d;

\echo '5) Assignment lifecycle profile'
SELECT
    COALESCE(status, 'NULL') AS status,
    COALESCE(deleted, false) AS deleted,
    count(*) AS assignments,
    count(DISTINCT activity_id) AS activities,
    count(DISTINCT team_id) AS teams,
    count(DISTINCT org_unit_id) AS org_units,
    count(*) FILTER (WHERE deleted_at IS NOT NULL) AS deleted_at_rows
FROM public.assignment
GROUP BY COALESCE(status, 'NULL'), COALESCE(deleted, false)
ORDER BY assignments DESC;

\echo '6) Activity scope counts'
SELECT
    p.code AS project_code,
    a.code AS activity_code,
    a.uid AS activity_uid,
    a.disabled AS activity_disabled,
    count(DISTINCT t.id) AS teams,
    count(DISTINCT ass.id) AS assignments,
    count(DISTINCT ass.id) FILTER (WHERE NOT COALESCE(ass.deleted, false))
        AS active_assignments,
    count(DISTINCT ass.org_unit_id) FILTER (WHERE NOT COALESCE(ass.deleted, false))
        AS active_org_units
FROM public.activity a
JOIN public.project p
    ON p.id = a.project_id
LEFT JOIN public.team t
    ON t.activity_id = a.id
LEFT JOIN public.assignment ass
    ON ass.activity_id = a.id
GROUP BY p.code, a.code, a.uid, a.disabled
ORDER BY active_assignments DESC NULLS LAST, teams DESC
LIMIT 80;

\echo '7) Org-unit group sets'
SELECT
    gs.code AS groupset_code,
    gs.name AS groupset_name,
    count(DISTINCT g.id) AS groups,
    count(gm.org_unit_id) AS memberships,
    count(DISTINCT gm.org_unit_id) AS org_units
FROM public.org_unit_groupset gs
LEFT JOIN public.org_unit_groupset_org_unit_group gsg
    ON gsg.groupset_id = gs.id
LEFT JOIN public.org_unit_group g
    ON g.id = gsg.org_unit_group_id
LEFT JOIN public.org_unit_group_members gm
    ON gm.group_id = g.id
GROUP BY gs.code, gs.name
ORDER BY memberships DESC NULLS LAST;

\echo '8) Org-unit groups by member count'
SELECT
    g.code AS group_code,
    g.name AS group_name,
    g.inactive,
    count(gm.org_unit_id) AS members,
    min(ou.level) AS min_level,
    max(ou.level) AS max_level
FROM public.org_unit_group g
LEFT JOIN public.org_unit_group_members gm
    ON gm.group_id = g.id
LEFT JOIN public.org_unit ou
    ON ou.id = gm.org_unit_id
GROUP BY g.code, g.name, g.inactive
ORDER BY members DESC NULLS LAST
LIMIT 100;

\echo '9) Geometry coverage'
SELECT
    geo_type,
    count(*) AS rows,
    count(DISTINCT org_unit_id) AS org_units,
    count(*) FILTER (WHERE geom IS NULL) AS null_geoms
FROM public.org_unit_geoms
GROUP BY geo_type
ORDER BY rows DESC;

\echo '10) Target-list examples from active assignments'
WITH acts AS (
    SELECT id, uid, code, name, disabled
    FROM public.activity
    WHERE uid IN (
        'OKP7MWeEEZe', -- malariaunits_hfs
        'c1bnCUk9Ywi', -- hf_msr
        'XOfojOXGhhn', -- chvs_monthly_reports_tfc
        'ukOZze4TzAU', -- chvsreports
        'JD0PHjVL1r5'  -- amdd202601
    )
)
SELECT
    a.code AS activity_code,
    a.uid AS activity_uid,
    a.disabled AS activity_disabled,
    count(*) AS assignments,
    count(*) FILTER (WHERE NOT COALESCE(ass.deleted, false)) AS active_assignments,
    count(DISTINCT t.uid) FILTER (WHERE NOT COALESCE(ass.deleted, false))
        AS active_teams,
    count(DISTINCT ou.uid) FILTER (WHERE NOT COALESCE(ass.deleted, false))
        AS active_org_units,
    min(ou.level) FILTER (WHERE NOT COALESCE(ass.deleted, false))
        AS min_target_level,
    max(ou.level) FILTER (WHERE NOT COALESCE(ass.deleted, false))
        AS max_target_level,
    count(*) FILTER (
        WHERE NOT COALESCE(ass.deleted, false)
          AND ou.uid IS NULL
    ) AS active_missing_org_unit
FROM acts a
LEFT JOIN public.assignment ass
    ON ass.activity_id = a.id
LEFT JOIN public.team t
    ON t.id = ass.team_id
LEFT JOIN public.org_unit ou
    ON ou.id = ass.org_unit_id
GROUP BY a.code, a.uid, a.disabled
ORDER BY active_assignments DESC;

\echo '11) Target-list examples by org-unit level'
WITH acts AS (
    SELECT id, uid, code
    FROM public.activity
    WHERE uid IN (
        'OKP7MWeEEZe',
        'c1bnCUk9Ywi',
        'XOfojOXGhhn',
        'ukOZze4TzAU',
        'JD0PHjVL1r5'
    )
)
SELECT
    a.code AS activity_code,
    ou.level,
    count(*) AS assignment_rows,
    count(DISTINCT t.uid) AS teams,
    count(DISTINCT ou.uid) AS org_units,
    count(*) FILTER (WHERE ou.uid IS NULL) AS missing_org_unit
FROM acts a
JOIN public.assignment ass
    ON ass.activity_id = a.id
LEFT JOIN public.team t
    ON t.id = ass.team_id
LEFT JOIN public.org_unit ou
    ON ou.id = ass.org_unit_id
WHERE NOT COALESCE(ass.deleted, false)
GROUP BY a.code, ou.level
ORDER BY a.code, ou.level NULLS LAST;

\echo '12) Selected org-unit classification groups'
-- Discovery only: group codes are used here to find candidate maintained
-- overlays by known labels. A downstream target-list contract must declare
-- any group authority explicitly before relying on membership.
WITH named_groups AS (
    SELECT g.id, g.code, g.name
    FROM public.org_unit_group g
    WHERE g.code IN (
        'health_facilities',
        'chvs',
        'amd_01_jan2026_chvs_target',
        'amd_01_jan2026_hfs_target',
        'hfs_directly_supplied_through_mw',
        'health_facilities_targeted',
        'malaria_units',
        'districts',
        'governorates',
        'malaria_regions'
    )
)
SELECT
    ng.code AS group_code,
    ng.name AS group_name,
    count(gm.org_unit_id) AS members,
    count(DISTINCT ou.uid) AS distinct_org_units,
    min(ou.level) AS min_level,
    max(ou.level) AS max_level,
    count(*) FILTER (WHERE ou.uid IS NULL) AS missing_org_unit
FROM named_groups ng
LEFT JOIN public.org_unit_group_members gm
    ON gm.group_id = ng.id
LEFT JOIN public.org_unit ou
    ON ou.id = gm.org_unit_id
GROUP BY ng.code, ng.name
ORDER BY members DESC;

\echo '13) Observed participation from active submissions'
WITH submissions AS (
    SELECT
        activity_uid,
        count(*) AS submissions,
        count(DISTINCT team_uid) AS teams,
        count(DISTINCT org_unit_uid) AS org_units,
        count(DISTINCT assignment_uid) AS assignments
    FROM public.data_submission
    WHERE NOT COALESCE(deleted, false)
      AND deleted_at IS NULL
      AND activity_uid IN (
          'OKP7MWeEEZe',
          'c1bnCUk9Ywi',
          'XOfojOXGhhn',
          'ukOZze4TzAU',
          'JD0PHjVL1r5'
      )
    GROUP BY activity_uid
)
SELECT
    a.code AS activity_code,
    a.uid,
    COALESCE(s.submissions, 0) AS active_submissions,
    COALESCE(s.teams, 0) AS observed_teams,
    COALESCE(s.org_units, 0) AS observed_org_units,
    COALESCE(s.assignments, 0) AS observed_assignments
FROM public.activity a
LEFT JOIN submissions s
    ON s.activity_uid = a.uid
WHERE a.uid IN (
    'OKP7MWeEEZe',
    'c1bnCUk9Ywi',
    'XOfojOXGhhn',
    'ukOZze4TzAU',
    'JD0PHjVL1r5'
)
ORDER BY active_submissions DESC;

\echo '14) Team-user profile by activity'
WITH team_user_counts AS (
    SELECT
        t.id,
        t.uid,
        t.activity_id,
        count(tu.user_id) AS user_count,
        count(tu.user_id) FILTER (WHERE COALESCE(au.activated, false))
            AS activated_user_count
    FROM public.team t
    LEFT JOIN junction_relations.junction_team_user tu
        ON tu.team_id = t.id
    LEFT JOIN public.app_user au
        ON au.id = tu.user_id
    GROUP BY t.id, t.uid, t.activity_id
)
SELECT
    a.code AS activity_code,
    count(*) AS teams,
    count(*) FILTER (WHERE COALESCE(t.disabled, false)) AS disabled_teams,
    count(*) FILTER (WHERE tuc.user_count = 0) AS teams_without_user,
    count(*) FILTER (WHERE tuc.user_count = 1) AS teams_one_user,
    count(*) FILTER (WHERE tuc.user_count > 1) AS teams_many_users,
    max(tuc.user_count) AS max_users_per_team
FROM public.activity a
JOIN public.team t
    ON t.activity_id = a.id
JOIN team_user_counts tuc
    ON tuc.id = t.id
GROUP BY a.code
ORDER BY teams DESC
LIMIT 80;
