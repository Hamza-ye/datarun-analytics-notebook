-- Read-only Step 0 operational-topology profile for the July/August 2026
-- Al Jawf dengue emergency campaign.
--
-- This script reads current DataRun configuration, canonical projections, and
-- existing shared reference surfaces. It creates no objects. Run it on the
-- intended analytics database when a fresh topology checkpoint is needed.

\set activity_uid 'VtTAdEjwDOb'
\set project_uid 'lOFNXGnsxzr'

\pset null 'NULL'
\pset pager off

BEGIN READ ONLY;

\echo '1) Database identity, activity identity, and configured standing'
SELECT
    current_database() AS database_name,
    current_setting('TIMEZONE') AS database_timezone,
    clock_timestamp() AS database_timestamp;

SELECT
    p.id AS source_project_id,
    p.uid AS project_uid,
    p.code AS project_code,
    p.name AS project_name,
    p.disabled AS project_disabled,
    a.id AS source_activity_id,
    a.uid AS activity_uid,
    a.code AS activity_code,
    a.name AS activity_name,
    a.disabled AS activity_disabled,
    a.start_date,
    a.end_date,
    a.planned_duration_days,
    a.created_date,
    a.last_modified_date
FROM public.project p
JOIN public.activity a
    ON a.project_id = p.id
WHERE p.uid = :'project_uid'
  AND a.uid = :'activity_uid';

\echo '1a) Source-record creation and modification standing'
WITH activity_scope AS (
    SELECT id
    FROM public.activity
    WHERE uid = :'activity_uid'
)
SELECT
    'activity' AS source_class,
    min(created_date) AS minimum_created_date,
    max(created_date) AS maximum_created_date,
    min(last_modified_date) AS minimum_modified_date,
    max(last_modified_date) AS maximum_modified_date
FROM public.activity
WHERE id IN (SELECT id FROM activity_scope)
UNION ALL
SELECT
    'assignment',
    min(created_date),
    max(created_date),
    min(last_modified_date),
    max(last_modified_date)
FROM public.assignment
WHERE activity_id IN (SELECT id FROM activity_scope)
UNION ALL
SELECT
    'team',
    min(created_date),
    max(created_date),
    min(last_modified_date),
    max(last_modified_date)
FROM public.team
WHERE activity_id IN (SELECT id FROM activity_scope)
ORDER BY source_class;

\echo '2) Assignment, target, team, and assignment-grain standing'
WITH activity_scope AS (
    SELECT id
    FROM public.activity
    WHERE uid = :'activity_uid'
),
assignment_scope AS (
    SELECT assignment.*
    FROM public.assignment assignment
    JOIN activity_scope scope
        ON scope.id = assignment.activity_id
)
SELECT
    count(*) AS assignment_rows,
    count(*) FILTER (
        WHERE NOT COALESCE(deleted, false)
          AND deleted_at IS NULL
    ) AS active_assignment_rows,
    count(*) FILTER (
        WHERE COALESCE(deleted, false)
           OR deleted_at IS NOT NULL
    ) AS deleted_assignment_rows,
    count(DISTINCT team_id) FILTER (
        WHERE NOT COALESCE(deleted, false)
          AND deleted_at IS NULL
    ) AS assigned_teams,
    count(DISTINCT org_unit_id) FILTER (
        WHERE NOT COALESCE(deleted, false)
          AND deleted_at IS NULL
    ) AS assigned_target_org_units,
    count(*) FILTER (
        WHERE uid IS NULL
          AND NOT COALESCE(deleted, false)
          AND deleted_at IS NULL
    ) AS active_null_assignment_uids,
    count(*) FILTER (
        WHERE NOT COALESCE(deleted, false)
          AND deleted_at IS NULL
    )
        - count(DISTINCT uid) FILTER (
            WHERE NOT COALESCE(deleted, false)
              AND deleted_at IS NULL
        ) AS duplicate_active_assignment_uids,
    count(*) FILTER (
        WHERE NOT COALESCE(deleted, false)
          AND deleted_at IS NULL
    )
        - count(DISTINCT (team_id, org_unit_id, forms)) FILTER (
            WHERE NOT COALESCE(deleted, false)
              AND deleted_at IS NULL
        ) AS duplicate_active_team_target_form_grain
FROM assignment_scope;

\echo '3) Activity/template scope from assignment forms and team permissions'
WITH activity_scope AS (
    SELECT id
    FROM public.activity
    WHERE uid = :'activity_uid'
),
activity_teams AS (
    SELECT team.*
    FROM public.team team
    JOIN activity_scope scope
        ON scope.id = team.activity_id
),
active_assignments AS (
    SELECT assignment.*
    FROM public.assignment assignment
    JOIN activity_teams team
        ON team.id = assignment.team_id
    WHERE NOT COALESCE(assignment.deleted, false)
      AND assignment.deleted_at IS NULL
),
assignment_forms AS (
    SELECT
        assignment.uid AS assignment_uid,
        assignment.team_id,
        assignment.org_unit_id,
        form.template_uid
    FROM active_assignments assignment
    CROSS JOIN LATERAL jsonb_array_elements_text(
        COALESCE(NULLIF(assignment.forms, '')::jsonb, '[]'::jsonb)
    ) AS form(template_uid)
),
team_permissions AS (
    SELECT
        team.id AS team_id,
        permission ->> 'form' AS template_uid,
        EXISTS (
            SELECT 1
            FROM jsonb_array_elements_text(
                COALESCE(permission -> 'permissions', '[]'::jsonb)
            ) AS action(permission_name)
            WHERE action.permission_name = 'ADD_SUBMISSIONS'
        ) AS can_add_submission
    FROM activity_teams team
    CROSS JOIN LATERAL jsonb_array_elements(
        COALESCE(NULLIF(team.form_permissions, '')::jsonb, '[]'::jsonb)
    ) AS permission
),
candidate_templates AS (
    SELECT template_uid
    FROM assignment_forms
    UNION
    SELECT template_uid
    FROM team_permissions
),
assignment_summary AS (
    SELECT
        template_uid,
        count(*) AS assignment_form_rows,
        count(DISTINCT assignment_uid) AS assignments,
        count(DISTINCT team_id) AS teams,
        count(DISTINCT org_unit_id) AS target_org_units
    FROM assignment_forms
    GROUP BY template_uid
),
permission_summary AS (
    SELECT
        template_uid,
        count(*) AS team_permission_rows,
        count(*) FILTER (
            WHERE can_add_submission
        ) AS team_add_permission_rows,
        count(DISTINCT team_id) FILTER (
            WHERE can_add_submission
        ) AS teams_with_add_permission
    FROM team_permissions
    GROUP BY template_uid
),
assignment_permission_summary AS (
    SELECT
        assignment_form.template_uid,
        count(*) FILTER (
            WHERE permission.can_add_submission
        ) AS assignment_rows_with_add_permission,
        count(*) FILTER (
            WHERE permission.template_uid IS NULL
               OR NOT permission.can_add_submission
        ) AS assignment_rows_without_add_permission
    FROM assignment_forms assignment_form
    LEFT JOIN team_permissions permission
        ON permission.team_id = assignment_form.team_id
       AND permission.template_uid = assignment_form.template_uid
    GROUP BY assignment_form.template_uid
)
SELECT
    candidate.template_uid,
    template.code AS template_code,
    template.name AS template_name,
    template.version_uid AS current_template_version_uid,
    template.version_number AS current_template_version_number,
    template.deleted AS template_deleted,
    COALESCE(assignment.assignment_form_rows, 0) AS assignment_form_rows,
    COALESCE(assignment.assignments, 0) AS assignments,
    COALESCE(assignment.teams, 0) AS assignment_teams,
    COALESCE(assignment.target_org_units, 0) AS target_org_units,
    COALESCE(permission.team_permission_rows, 0) AS team_permission_rows,
    COALESCE(permission.team_add_permission_rows, 0)
        AS team_add_permission_rows,
    COALESCE(permission.teams_with_add_permission, 0)
        AS teams_with_add_permission,
    COALESCE(alignment.assignment_rows_with_add_permission, 0)
        AS assignment_rows_with_add_permission,
    COALESCE(alignment.assignment_rows_without_add_permission, 0)
        AS assignment_rows_without_add_permission,
    CASE
        WHEN COALESCE(assignment.assignment_form_rows, 0) > 0
         AND COALESCE(alignment.assignment_rows_without_add_permission, 0) = 0
            THEN 'assignment_and_permission_eligible'
        WHEN COALESCE(assignment.assignment_form_rows, 0) > 0
         AND COALESCE(alignment.assignment_rows_with_add_permission, 0) = 0
            THEN 'assignment_without_add_permission'
        WHEN COALESCE(assignment.assignment_form_rows, 0) = 0
         AND COALESCE(permission.team_add_permission_rows, 0) > 0
            THEN 'permission_without_assignment'
        ELSE 'partial_or_unresolved'
    END AS scope_status
FROM candidate_templates candidate
LEFT JOIN public.data_template template
    ON template.uid = candidate.template_uid
LEFT JOIN assignment_summary assignment
    ON assignment.template_uid = candidate.template_uid
LEFT JOIN permission_summary permission
    ON permission.template_uid = candidate.template_uid
LEFT JOIN assignment_permission_summary alignment
    ON alignment.template_uid = candidate.template_uid
ORDER BY template.code;

\echo '4) Activity teams, assigned templates, targets, and current capability'
WITH activity_scope AS (
    SELECT id
    FROM public.activity
    WHERE uid = :'activity_uid'
),
activity_teams AS (
    SELECT team.*
    FROM public.team team
    JOIN activity_scope scope
        ON scope.id = team.activity_id
),
active_assignments AS (
    SELECT assignment.*
    FROM public.assignment assignment
    JOIN activity_teams team
        ON team.id = assignment.team_id
    WHERE NOT COALESCE(assignment.deleted, false)
      AND assignment.deleted_at IS NULL
),
assignment_forms AS (
    SELECT
        assignment.uid AS assignment_uid,
        assignment.team_id,
        form.template_uid
    FROM active_assignments assignment
    CROSS JOIN LATERAL jsonb_array_elements_text(
        COALESCE(NULLIF(assignment.forms, '')::jsonb, '[]'::jsonb)
    ) AS form(template_uid)
),
team_permission_templates AS (
    SELECT
        team.id AS team_id,
        permission ->> 'form' AS template_uid
    FROM activity_teams team
    CROSS JOIN LATERAL jsonb_array_elements(
        COALESCE(NULLIF(team.form_permissions, '')::jsonb, '[]'::jsonb)
    ) AS permission
    WHERE COALESCE(
            permission -> 'permissions',
            '[]'::jsonb
        ) ? 'ADD_SUBMISSIONS'
),
team_permission_summary AS (
    SELECT
        permission.team_id,
        string_agg(
            DISTINCT template.code,
            ', ' ORDER BY template.code
        ) AS add_permission_templates
    FROM team_permission_templates permission
    LEFT JOIN public.data_template template
        ON template.uid = permission.template_uid
    GROUP BY permission.team_id
)
SELECT
    team.uid AS team_uid,
    team.code AS team_code,
    team.name AS team_name,
    team.disabled,
    count(DISTINCT assignment.uid) AS assignments,
    count(DISTINCT assignment.org_unit_id) AS target_org_units,
    string_agg(
        DISTINCT template.code,
        ', ' ORDER BY template.code
    ) AS assigned_templates,
    permission_summary.add_permission_templates,
    team.form_permissions,
    team.properties_map
FROM activity_teams team
LEFT JOIN active_assignments assignment
    ON assignment.team_id = team.id
LEFT JOIN assignment_forms assignment_form
    ON assignment_form.team_id = team.id
LEFT JOIN public.data_template template
    ON template.uid = assignment_form.template_uid
LEFT JOIN team_permission_summary permission_summary
    ON permission_summary.team_id = team.id
GROUP BY
    team.uid,
    team.code,
    team.name,
    team.disabled,
    permission_summary.add_permission_templates,
    team.form_permissions,
    team.properties_map
ORDER BY team.code;

\echo '5) Current target hierarchy and template coverage by district'
WITH activity_scope AS (
    SELECT id
    FROM public.activity
    WHERE uid = :'activity_uid'
),
active_assignments AS (
    SELECT assignment.*
    FROM public.assignment assignment
    JOIN activity_scope scope
        ON scope.id = assignment.activity_id
    WHERE NOT COALESCE(assignment.deleted, false)
      AND assignment.deleted_at IS NULL
),
assignment_forms AS (
    SELECT
        assignment.uid AS assignment_uid,
        form.template_uid
    FROM active_assignments assignment
    CROSS JOIN LATERAL jsonb_array_elements_text(
        COALESCE(NULLIF(assignment.forms, '')::jsonb, '[]'::jsonb)
    ) AS form(template_uid)
)
SELECT
    governorate.uid AS governorate_uid,
    governorate.code AS governorate_code,
    governorate.name AS governorate_name,
    district.uid AS district_uid,
    district.code AS district_code,
    district.name AS district_name,
    local_area.uid AS local_area_uid,
    local_area.code AS local_area_code,
    local_area.name AS local_area_name,
    count(DISTINCT target.uid) AS all_targets,
    count(DISTINCT target.uid) FILTER (
        WHERE assignment_form.template_uid = 'YJ1Gc0rxZty'
    ) AS indoor_fog_targets,
    count(DISTINCT target.uid) FILTER (
        WHERE assignment_form.template_uid = 'Jz1s5O9J5CF'
    ) AS outdoor_fog_targets,
    count(DISTINCT target.uid) FILTER (
        WHERE assignment_form.template_uid = 'BoEmHvJUEpb'
    ) AS larval_control_targets,
    count(DISTINCT target.uid) FILTER (
        WHERE assignment_form.template_uid IN (
            'ONIaOpzoYAe',
            'Ls9TW9eSlYH'
        )
    ) AS entomology_targets
FROM active_assignments assignment
JOIN public.org_unit target
    ON target.id = assignment.org_unit_id
LEFT JOIN public.org_unit local_area
    ON local_area.id = target.parent_id
LEFT JOIN public.org_unit district
    ON district.id = local_area.parent_id
LEFT JOIN public.org_unit governorate
    ON governorate.id = district.parent_id
LEFT JOIN assignment_forms assignment_form
    ON assignment_form.assignment_uid = assignment.uid
GROUP BY
    governorate.uid,
    governorate.code,
    governorate.name,
    district.uid,
    district.code,
    district.name,
    local_area.uid,
    local_area.code,
    local_area.name
ORDER BY district.code, local_area.code;

\echo '6) Target-level and hierarchy-quality summary'
WITH activity_scope AS (
    SELECT id
    FROM public.activity
    WHERE uid = :'activity_uid'
),
targets AS (
    SELECT DISTINCT assignment.org_unit_id
    FROM public.assignment assignment
    JOIN activity_scope scope
        ON scope.id = assignment.activity_id
    WHERE NOT COALESCE(assignment.deleted, false)
      AND assignment.deleted_at IS NULL
)
SELECT
    target.level AS recorded_target_level,
    count(*) AS targets,
    count(*) FILTER (
        WHERE local_area.id IS NULL
    ) AS targets_without_parent,
    count(*) FILTER (
        WHERE district.id IS NULL
    ) AS targets_without_district,
    count(*) FILTER (
        WHERE governorate.id IS NULL
    ) AS targets_without_governorate
FROM targets
JOIN public.org_unit target
    ON target.id = targets.org_unit_id
LEFT JOIN public.org_unit local_area
    ON local_area.id = target.parent_id
LEFT JOIN public.org_unit district
    ON district.id = local_area.parent_id
LEFT JOIN public.org_unit governorate
    ON governorate.id = district.parent_id
GROUP BY target.level
ORDER BY target.level NULLS FIRST;

\echo '7) Deleted assignment reassignment evidence'
WITH activity_scope AS (
    SELECT id
    FROM public.activity
    WHERE uid = :'activity_uid'
),
deleted_assignments AS (
    SELECT assignment.*
    FROM public.assignment assignment
    JOIN activity_scope scope
        ON scope.id = assignment.activity_id
    WHERE COALESCE(assignment.deleted, false)
       OR assignment.deleted_at IS NOT NULL
)
SELECT
    deleted_assignment.uid AS deleted_assignment_uid,
    deleted_team.uid AS deleted_team_uid,
    deleted_team.code AS deleted_team_code,
    target.uid AS target_uid,
    target.code AS target_code,
    target.name AS target_name,
    deleted_assignment.forms AS deleted_assignment_forms,
    string_agg(
        current_team.code,
        ', ' ORDER BY current_team.code
    ) FILTER (
        WHERE current_assignment.uid IS NOT NULL
    ) AS current_team_codes
FROM deleted_assignments deleted_assignment
LEFT JOIN public.team deleted_team
    ON deleted_team.id = deleted_assignment.team_id
LEFT JOIN public.org_unit target
    ON target.id = deleted_assignment.org_unit_id
LEFT JOIN public.assignment current_assignment
    ON current_assignment.activity_id = deleted_assignment.activity_id
   AND current_assignment.org_unit_id = deleted_assignment.org_unit_id
   AND NOT COALESCE(current_assignment.deleted, false)
   AND current_assignment.deleted_at IS NULL
LEFT JOIN public.team current_team
    ON current_team.id = current_assignment.team_id
GROUP BY
    deleted_assignment.uid,
    deleted_team.uid,
    deleted_team.code,
    target.uid,
    target.code,
    target.name,
    deleted_assignment.forms
ORDER BY deleted_team.code, target.code;

\echo '8) Team occupancy, multi-team users, and managed-team reachability'
WITH activity_scope AS (
    SELECT id
    FROM public.activity
    WHERE uid = :'activity_uid'
),
activity_teams AS (
    SELECT team.*
    FROM public.team team
    JOIN activity_scope scope
        ON scope.id = team.activity_id
),
occupancy AS (
    SELECT
        team.id AS team_id,
        team.uid AS team_uid,
        team.code AS team_code,
        team_user.user_id,
        app_user.uid AS user_uid,
        app_user.activated
    FROM activity_teams team
    LEFT JOIN junction_relations.junction_team_user team_user
        ON team_user.team_id = team.id
    LEFT JOIN public.app_user app_user
        ON app_user.id = team_user.user_id
),
user_team_counts AS (
    SELECT
        user_id,
        count(DISTINCT team_id) AS activity_team_count
    FROM occupancy
    WHERE user_id IS NOT NULL
    GROUP BY user_id
)
SELECT
    (SELECT count(*) FROM activity_teams) AS activity_teams,
    count(user_id) AS occupancy_rows,
    count(DISTINCT user_id) AS occupied_users,
    count(DISTINCT team_id) FILTER (
        WHERE user_id IS NULL
    ) AS unoccupied_teams,
    count(*) FILTER (
        WHERE user_id IS NOT NULL
          AND NOT COALESCE(activated, false)
    ) AS inactive_user_occupancies,
    (
        SELECT count(*)
        FROM user_team_counts
        WHERE activity_team_count > 1
    ) AS users_in_multiple_activity_teams,
    (
        SELECT max(activity_team_count)
        FROM user_team_counts
    ) AS maximum_teams_per_user
FROM occupancy;

WITH activity_scope AS (
    SELECT id
    FROM public.activity
    WHERE uid = :'activity_uid'
),
activity_teams AS (
    SELECT team.*
    FROM public.team team
    JOIN activity_scope scope
        ON scope.id = team.activity_id
)
SELECT
    manager.uid AS manager_team_uid,
    manager.code AS manager_team_code,
    managed.uid AS managed_team_uid,
    managed.code AS managed_team_code
FROM public.team_managed_teams relation
JOIN activity_teams manager
    ON manager.id = relation.team_id
JOIN public.team managed
    ON managed.id = relation.managed_team_id
ORDER BY manager.code, managed.code;

\echo '9) Activity-specific property/workaround presence'
WITH activity_scope AS (
    SELECT id
    FROM public.activity
    WHERE uid = :'activity_uid'
)
SELECT
    'activity' AS source_class,
    count(*) FILTER (
        WHERE NULLIF(properties_map::text, '') IS NOT NULL
          AND properties_map::text NOT IN ('{}', 'null')
    ) AS rows_with_properties
FROM public.activity
WHERE id IN (SELECT id FROM activity_scope)
UNION ALL
SELECT
    'team',
    count(*) FILTER (
        WHERE NULLIF(properties_map::text, '') IS NOT NULL
          AND properties_map::text NOT IN ('{}', 'null')
    )
FROM public.team
WHERE activity_id IN (SELECT id FROM activity_scope)
UNION ALL
SELECT
    'assignment',
    count(*) FILTER (
        WHERE NULLIF(properties_map::text, '') IS NOT NULL
          AND properties_map::text NOT IN ('{}', 'null')
    )
FROM public.assignment
WHERE activity_id IN (SELECT id FROM activity_scope)
ORDER BY source_class;

\echo '10) Template version and structural capability'
WITH configured_template(template_uid) AS (
    VALUES
        ('YJ1Gc0rxZty'),
        ('Jz1s5O9J5CF'),
        ('ONIaOpzoYAe'),
        ('Ls9TW9eSlYH'),
        ('BoEmHvJUEpb')
),
version_standing AS (
    SELECT
        template.uid AS template_uid,
        count(version.uid) AS version_rows,
        min(version.version_number) AS minimum_version,
        max(version.version_number) AS maximum_version
    FROM public.data_template template
    LEFT JOIN public.data_template_version version
        ON version.template_uid = template.uid
    GROUP BY template.uid
)
SELECT
    template.uid AS template_uid,
    template.code AS template_code,
    template.version_uid AS current_version_uid,
    template.version_number AS current_version_number,
    version_standing.version_rows,
    version_standing.minimum_version,
    version_standing.maximum_version,
    count(element.id) AS field_count,
    count(*) FILTER (
        WHERE element.semantic_type = 'Repeat'
    ) AS repeat_container_count,
    count(*) FILTER (
        WHERE element.semantic_type = 'Team'
    ) AS team_field_count,
    count(*) FILTER (
        WHERE element.semantic_type = 'OrgUnit'
    ) AS org_unit_field_count,
    count(*) FILTER (
        WHERE element.semantic_type = 'Option'
    ) AS option_field_count,
    count(*) FILTER (
        WHERE element.semantic_type = 'MultiSelectOption'
    ) AS multiselect_field_count,
    count(*) FILTER (
        WHERE element.data_type IN ('INTEGER', 'DECIMAL')
    ) AS numeric_field_count,
    count(*) FILTER (
        WHERE element.data_type = 'TIMESTAMP'
    ) AS timestamp_field_count,
    count(*) FILTER (
        WHERE element.parent_repeat_id IS NOT NULL
    ) AS repeat_child_count
FROM configured_template configured
JOIN public.data_template template
    ON template.uid = configured.template_uid
JOIN version_standing
    ON version_standing.template_uid = template.uid
LEFT JOIN public.canonical_element element
    ON element.template_uid = template.uid
GROUP BY
    template.uid,
    template.code,
    template.version_uid,
    template.version_number,
    version_standing.version_rows,
    version_standing.minimum_version,
    version_standing.maximum_version
ORDER BY template.code;

\echo '10a) Historical source evidence available for optional fixture parity (not a readiness gate)'
SELECT
    template.uid AS template_uid,
    template.code AS template_code,
    count(submission.uid) FILTER (
        WHERE NOT COALESCE(submission.deleted, false)
          AND submission.deleted_at IS NULL
    ) AS active_submissions_all_activities,
    count(DISTINCT submission.activity_uid) FILTER (
        WHERE NOT COALESCE(submission.deleted, false)
          AND submission.deleted_at IS NULL
    ) AS observed_activities,
    min(submission.created_date) FILTER (
        WHERE NOT COALESCE(submission.deleted, false)
          AND submission.deleted_at IS NULL
    ) AS first_created_date,
    max(submission.created_date) FILTER (
        WHERE NOT COALESCE(submission.deleted, false)
          AND submission.deleted_at IS NULL
    ) AS last_created_date
FROM public.data_template template
LEFT JOIN public.data_submission submission
    ON submission.template_uid = template.uid
WHERE template.uid IN (
    'YJ1Gc0rxZty',
    'Jz1s5O9J5CF',
    'ONIaOpzoYAe',
    'Ls9TW9eSlYH',
    'BoEmHvJUEpb'
)
GROUP BY template.uid, template.code
ORDER BY template.code;

\echo '11) Structurally important canonical fields'
SELECT
    template.uid AS template_uid,
    template.code AS template_code,
    element.id AS canonical_element_id,
    element.canonical_path,
    element.safe_name,
    element.display_label,
    element.data_type,
    element.semantic_type,
    parent.canonical_path AS parent_repeat_path,
    element.option_set_uid
FROM public.canonical_element element
JOIN public.data_template template
    ON template.uid = element.template_uid
LEFT JOIN public.canonical_element parent
    ON parent.id = element.parent_repeat_id
WHERE element.template_uid IN (
        'YJ1Gc0rxZty',
        'Jz1s5O9J5CF',
        'ONIaOpzoYAe',
        'Ls9TW9eSlYH',
        'BoEmHvJUEpb'
    )
  AND (
      element.semantic_type IN (
          'Repeat',
          'Team',
          'OrgUnit',
          'Option',
          'MultiSelectOption'
      )
      OR element.data_type IN (
          'INTEGER',
          'DECIMAL',
          'TIMESTAMP',
          'BOOLEAN'
      )
  )
ORDER BY
    template.code,
    COALESCE(parent.canonical_path, element.canonical_path),
    element.canonical_path;

\echo '12) Fogging cycle option contract'
SELECT
    option_set.uid AS option_set_uid,
    option_set.name AS option_set_name,
    option_value.uid AS option_uid,
    option_value.code AS cycle_code,
    option_value.name AS cycle_name,
    option_value.sort_order,
    option_value.deleted_at
FROM public.option_set option_set
JOIN public.option_value option_value
    ON option_value.option_set_id = option_set.id
WHERE option_set.uid = 'MUmQQD7Ne5c'
ORDER BY option_value.sort_order;

\echo '12a) Indoor daily-performance campaign-day option contract'
SELECT
    option_set.uid AS option_set_uid,
    option_set.name AS option_set_name,
    option_value.uid AS option_uid,
    option_value.code AS day_code,
    option_value.name AS day_name,
    option_value.sort_order,
    option_value.deleted_at
FROM public.option_set option_set
JOIN public.option_value option_value
    ON option_value.option_set_id = option_set.id
WHERE option_set.uid = 'U9MjwDcNXMG'
ORDER BY option_value.sort_order;

\echo '13) Current reusable reference-surface standing'
SELECT
    max(activity_template_scope_build_timestamp) AS scope_build_timestamp,
    count(*) AS total_scope_rows,
    count(*) FILTER (
        WHERE activity_uid = :'activity_uid'
    ) AS dengue_scope_rows
FROM ref_core.activity_template_scope;

SELECT
    count(*) AS dengue_activity_semantic_role_rows
FROM ref_core.activity_semantic_role
WHERE activity_uid = :'activity_uid';

SELECT
    count(*) AS dengue_template_semantic_role_rows
FROM ref_core.activity_template_semantic_role
WHERE activity_uid = :'activity_uid';

SELECT
    count(*) AS dengue_target_list_rows
FROM ref_core.target_list
WHERE activity_uid = :'activity_uid';

SELECT
    relationship_type,
    count(*) AS relationship_rows,
    count(*) FILTER (
        WHERE current_flag
    ) AS current_relationship_rows,
    count(DISTINCT team_uid) FILTER (
        WHERE current_flag
    ) AS current_teams,
    count(DISTINCT target_org_unit_uid) FILTER (
        WHERE current_flag
    ) AS current_targets
FROM ref_core.relationship
WHERE activity_uid = :'activity_uid'
GROUP BY relationship_type
ORDER BY relationship_type;

\echo '14) Current target point/geometry coverage'
WITH activity_scope AS (
    SELECT id
    FROM public.activity
    WHERE uid = :'activity_uid'
),
targets AS (
    SELECT DISTINCT
        org_unit.id AS org_unit_id,
        org_unit.uid AS org_unit_uid
    FROM public.assignment assignment
    JOIN activity_scope scope
        ON scope.id = assignment.activity_id
    JOIN public.org_unit org_unit
        ON org_unit.id = assignment.org_unit_id
    WHERE NOT COALESCE(assignment.deleted, false)
      AND assignment.deleted_at IS NULL
),
coverage AS (
    SELECT
        target.org_unit_uid,
        point.org_unit_uid IS NOT NULL AS has_shared_point,
        geom.org_unit_id IS NOT NULL
            AND geom.geom IS NOT NULL AS has_raw_point
    FROM targets target
    LEFT JOIN ref_core.platform_org_unit_point point
        ON point.org_unit_uid = target.org_unit_uid
    LEFT JOIN public.org_unit_geoms geom
        ON geom.org_unit_id = target.org_unit_id
       AND geom.geom IS NOT NULL
)
SELECT
    count(*) AS targets,
    count(*) FILTER (
        WHERE has_shared_point
    ) AS shared_points,
    count(*) FILTER (
        WHERE has_raw_point
    ) AS raw_points,
    count(*) FILTER (
        WHERE has_shared_point OR has_raw_point
    ) AS union_points,
    count(*) FILTER (
        WHERE NOT has_shared_point
          AND NOT has_raw_point
    ) AS targets_without_points
FROM coverage;

\echo '15) Current-activity observed submission standing'
SELECT
    submission.template_uid,
    template.code AS template_code,
    submission.template_version_uid,
    submission.template_version_no,
    count(*) AS active_submissions,
    min(submission.created_date) AS minimum_created_date,
    max(submission.created_date) AS maximum_created_date,
    min(submission.last_modified_date) AS minimum_modified_date,
    max(submission.last_modified_date) AS maximum_modified_date,
    count(DISTINCT submission.team_uid) AS observed_teams,
    count(DISTINCT submission.assignment_uid) AS observed_assignments,
    count(DISTINCT submission.org_unit_uid) AS observed_org_units
FROM public.data_submission submission
LEFT JOIN public.data_template template
    ON template.uid = submission.template_uid
WHERE submission.activity_uid = :'activity_uid'
  AND NOT COALESCE(submission.deleted, false)
  AND submission.deleted_at IS NULL
GROUP BY
    submission.template_uid,
    template.code,
    submission.template_version_uid,
    submission.template_version_no
ORDER BY template.code, submission.template_version_no;

\echo '16) Current-activity canonical projection integrity'
WITH active_submissions AS (
    SELECT submission.*
    FROM public.data_submission submission
    WHERE submission.activity_uid = :'activity_uid'
      AND NOT COALESCE(submission.deleted, false)
      AND submission.deleted_at IS NULL
),
active_events AS (
    SELECT event.*
    FROM public.events event
    JOIN active_submissions submission
        ON submission.uid = event.submission_uid
    WHERE event.deleted_at IS NULL
),
active_tall AS (
    SELECT value.*
    FROM public.tall_canonical value
    JOIN active_submissions submission
        ON submission.uid = value.submission_uid
    JOIN active_events event
        ON event.event_id = value.instance_key
       AND event.submission_uid = value.submission_uid
),
duplicate_value_keys AS (
    SELECT
        submission_uid,
        canonical_element_id,
        instance_key,
        count(*) AS row_count
    FROM active_tall
    GROUP BY submission_uid, canonical_element_id, instance_key
    HAVING count(*) > 1
)
SELECT
    (SELECT count(*) FROM active_submissions) AS submissions,
    (SELECT count(*) FROM active_events) AS events,
    (
        SELECT count(*)
        FROM active_events
        WHERE parent_event_id IS NULL
    ) AS root_events,
    (
        SELECT count(*)
        FROM active_events
        WHERE parent_event_id IS NOT NULL
    ) AS detail_events,
    (SELECT count(*) FROM active_tall) AS tall_value_rows,
    (
        SELECT count(DISTINCT instance_key)
        FROM active_tall
    ) AS tall_instances,
    (
        SELECT count(*)
        FROM active_events event
        WHERE NOT EXISTS (
            SELECT 1
            FROM active_tall value
            WHERE value.instance_key = event.event_id
        )
    ) AS events_without_tall_values,
    (SELECT count(*) FROM duplicate_value_keys) AS duplicate_value_keys;

\echo '16a) Current event-role tree'
WITH active_submissions AS (
    SELECT submission.*
    FROM public.data_submission submission
    WHERE submission.activity_uid = :'activity_uid'
      AND NOT COALESCE(submission.deleted, false)
      AND submission.deleted_at IS NULL
)
SELECT
    template.code AS template_code,
    event.event_type,
    CASE
        WHEN event.parent_event_id IS NULL THEN 'submission_root'
        ELSE repeat_element.safe_name
    END AS event_role,
    count(*) AS event_rows,
    count(DISTINCT event.submission_uid) AS submissions
FROM public.events event
JOIN active_submissions submission
    ON submission.uid = event.submission_uid
LEFT JOIN public.data_template template
    ON template.uid = event.template_uid
LEFT JOIN public.canonical_element repeat_element
    ON repeat_element.id = event.event_ce_id
WHERE event.deleted_at IS NULL
GROUP BY
    template.code,
    event.event_type,
    CASE
        WHEN event.parent_event_id IS NULL THEN 'submission_root'
        ELSE repeat_element.safe_name
    END
ORDER BY template.code, event.event_type, event_role;

\echo '17) Recorded submission context versus current assignment/permission scope'
WITH active_submissions AS (
    SELECT submission.*
    FROM public.data_submission submission
    WHERE submission.activity_uid = :'activity_uid'
      AND NOT COALESCE(submission.deleted, false)
      AND submission.deleted_at IS NULL
),
current_eligibility AS (
    SELECT
        assignment.uid AS assignment_uid,
        team.uid AS team_uid,
        org_unit.uid AS org_unit_uid,
        form.template_uid
    FROM public.assignment assignment
    JOIN public.activity activity
        ON activity.id = assignment.activity_id
       AND activity.uid = :'activity_uid'
    JOIN public.team team
        ON team.id = assignment.team_id
    JOIN public.org_unit org_unit
        ON org_unit.id = assignment.org_unit_id
    CROSS JOIN LATERAL jsonb_array_elements_text(
        COALESCE(NULLIF(assignment.forms, '')::jsonb, '[]'::jsonb)
    ) AS form(template_uid)
    WHERE NOT COALESCE(assignment.deleted, false)
      AND assignment.deleted_at IS NULL
),
team_permission AS (
    SELECT
        team.uid AS team_uid,
        permission ->> 'form' AS template_uid
    FROM public.team team
    JOIN public.activity activity
        ON activity.id = team.activity_id
       AND activity.uid = :'activity_uid'
    CROSS JOIN LATERAL jsonb_array_elements(
        COALESCE(NULLIF(team.form_permissions, '')::jsonb, '[]'::jsonb)
    ) AS permission
    WHERE COALESCE(
            permission -> 'permissions',
            '[]'::jsonb
        ) ? 'ADD_SUBMISSIONS'
)
SELECT
    submission.template_uid,
    template.code AS template_code,
    count(*) AS active_submissions,
    count(*) FILTER (
        WHERE recorded_assignment.uid IS NOT NULL
    ) AS recorded_assignment_uid_resolves,
    count(*) FILTER (
        WHERE eligibility.assignment_uid IS NOT NULL
    ) AS current_team_target_form_matches,
    count(*) FILTER (
        WHERE permission.team_uid IS NOT NULL
    ) AS current_team_add_permission_matches,
    count(*) FILTER (
        WHERE eligibility.assignment_uid IS NOT NULL
          AND permission.team_uid IS NOT NULL
    ) AS current_team_target_template_eligible
FROM active_submissions submission
LEFT JOIN public.data_template template
    ON template.uid = submission.template_uid
LEFT JOIN public.assignment recorded_assignment
    ON recorded_assignment.uid = submission.assignment_uid
LEFT JOIN current_eligibility eligibility
    ON eligibility.team_uid = submission.team_uid
   AND eligibility.org_unit_uid = submission.org_unit_uid
   AND eligibility.template_uid = submission.template_uid
LEFT JOIN team_permission permission
    ON permission.team_uid = submission.team_uid
   AND permission.template_uid = submission.template_uid
GROUP BY submission.template_uid, template.code
ORDER BY template.code;

\echo '18) Manual pivot examples for shape/parity evidence only'
SELECT
    pivot_table,
    count(*) AS rows,
    count(DISTINCT submission_uid) AS submissions,
    count(*) FILTER (
        WHERE event_type = 'root'
    ) AS root_rows,
    count(*) FILTER (
        WHERE event_type = 'repeat'
    ) AS repeat_rows,
    count(*) FILTER (
        WHERE event_type = 'repeat'
          AND parent_event_id IS NULL
    ) AS repeat_rows_without_parent
FROM (
    SELECT
        'fact_fog_spray_1060101_indoor_daily_team_performance'
            AS pivot_table,
        submission_uid,
        event_type,
        parent_event_id
    FROM pivot.fact_fog_spray_1060101_indoor_daily_team_performance
    WHERE activity_uid = :'activity_uid'

    UNION ALL

    SELECT
        'fact_fog_spray_10602_outdoor',
        submission_uid,
        event_type,
        parent_event_id
    FROM pivot.fact_fog_spray_10602_outdoor
    WHERE activity_uid = :'activity_uid'

    UNION ALL

    SELECT
        'fact_indoor_ent_surveillance_101',
        submission_uid,
        event_type,
        parent_event_id
    FROM pivot.fact_indoor_ent_surveillance_101
    WHERE activity_uid = :'activity_uid'

    UNION ALL

    SELECT
        'fact_outdoor_ent_surveillance_102',
        submission_uid,
        event_type,
        parent_event_id
    FROM pivot.fact_outdoor_ent_surveillance_102
    WHERE activity_uid = :'activity_uid'

    UNION ALL

    SELECT
        'fact_outdoor_lsm_103v2',
        submission_uid,
        event_type,
        parent_event_id
    FROM pivot.fact_outdoor_lsm_103v2
    WHERE activity_uid = :'activity_uid'
) pivot_example
GROUP BY pivot_table
ORDER BY pivot_table;

COMMIT;
