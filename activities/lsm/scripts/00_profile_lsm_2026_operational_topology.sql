-- Read-only Step 0 operational-topology profile for the July 2026 LSM activity.
--
-- This script reads current DataRun configuration and canonical projections.
-- It creates no objects. Later LSM builds may mutate the local lab when their
-- SQL is committed here and remains replayable on the intended remote database.

\set activity_uid 'GipTtuKF85W'
\set project_uid 'LHE9ACwYBAH'

\pset null 'NULL'
\pset pager off

BEGIN READ ONLY;

\echo '1) Activity identity and configured standing'
SELECT
    p.uid AS project_uid,
    p.code AS project_code,
    p.name AS project_name,
    p.disabled AS project_disabled,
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

\echo '2) Assignment, target, and team totals'
WITH activity_scope AS (
    SELECT id
    FROM public.activity
    WHERE uid = :'activity_uid'
),
assignment_scope AS (
    SELECT a.*
    FROM public.assignment a
    JOIN activity_scope s
        ON s.id = a.activity_id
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
    ) AS assigned_target_org_units
FROM assignment_scope;

\echo '3) Activity/template eligibility reconciled from source rows'
WITH activity_scope AS (
    SELECT id
    FROM public.activity
    WHERE uid = :'activity_uid'
),
activity_teams AS (
    SELECT
        t.*,
        CASE
            WHEN t.form_permissions LIKE '%Eelt7ZePvz0%' THEN 'field'
            WHEN t.form_permissions LIKE '%QIMwgBqVsqW%' THEN 'supervisor'
            ELSE 'other'
        END AS team_kind
    FROM public.team t
    JOIN activity_scope s
        ON s.id = t.activity_id
),
active_assignments AS (
    SELECT
        a.*,
        t.team_kind
    FROM public.assignment a
    JOIN activity_teams t
        ON t.id = a.team_id
    WHERE NOT COALESCE(a.deleted, false)
      AND a.deleted_at IS NULL
),
assignment_forms AS (
    SELECT
        a.*,
        f.template_uid
    FROM active_assignments a
    CROSS JOIN LATERAL jsonb_array_elements_text(
        COALESCE(NULLIF(a.forms, '')::jsonb, '[]'::jsonb)
    ) AS f(template_uid)
),
team_permissions AS (
    SELECT
        t.id AS team_id,
        permission ->> 'form' AS template_uid,
        EXISTS (
            SELECT 1
            FROM jsonb_array_elements_text(
                COALESCE(permission -> 'permissions', '[]'::jsonb)
            ) AS action(permission_name)
            WHERE action.permission_name = 'ADD_SUBMISSIONS'
        ) AS can_add_submission
    FROM activity_teams t
    CROSS JOIN LATERAL jsonb_array_elements(
        COALESCE(NULLIF(t.form_permissions, '')::jsonb, '[]'::jsonb)
    ) AS permission
)
SELECT
    af.team_kind,
    af.template_uid,
    dt.code AS template_code,
    dt.name AS template_name,
    dt.version_uid AS current_template_version_uid,
    dt.version_number AS current_template_version_number,
    count(*) AS assignment_form_rows,
    count(DISTINCT af.team_id) AS teams,
    count(DISTINCT af.org_unit_id) AS target_org_units,
    count(*) FILTER (WHERE tp.can_add_submission) AS eligible_rows,
    count(*) FILTER (
        WHERE tp.template_uid IS NULL
           OR NOT tp.can_add_submission
    ) AS assignment_without_add_permission
FROM assignment_forms af
LEFT JOIN team_permissions tp
    ON tp.team_id = af.team_id
   AND tp.template_uid = af.template_uid
LEFT JOIN public.data_template dt
    ON dt.uid = af.template_uid
GROUP BY
    af.team_kind,
    af.template_uid,
    dt.code,
    dt.name,
    dt.version_uid,
    dt.version_number
ORDER BY af.team_kind, dt.code;

\echo '4) Supervisor managed-team reachability'
WITH activity_scope AS (
    SELECT id
    FROM public.activity
    WHERE uid = :'activity_uid'
),
activity_teams AS (
    SELECT
        t.*,
        CASE
            WHEN t.form_permissions LIKE '%Eelt7ZePvz0%' THEN 'field'
            WHEN t.form_permissions LIKE '%QIMwgBqVsqW%' THEN 'supervisor'
            ELSE 'other'
        END AS team_kind
    FROM public.team t
    JOIN activity_scope s
        ON s.id = t.activity_id
)
SELECT
    manager.code AS supervisor_code,
    count(*) AS managed_team_rows,
    count(DISTINCT managed.uid) AS managed_field_teams
FROM public.team_managed_teams relation
JOIN activity_teams manager
    ON manager.id = relation.team_id
   AND manager.team_kind = 'supervisor'
JOIN activity_teams managed
    ON managed.id = relation.managed_team_id
   AND managed.team_kind = 'field'
GROUP BY manager.code
ORDER BY manager.code;

\echo '5) Template structural capabilities'
WITH configured_template(template_uid) AS (
    VALUES
        ('Eelt7ZePvz0'),
        ('QIMwgBqVsqW'),
        ('gGyX1CVnOaw'),
        ('Ls9TW9eSlYH'),
        ('ONIaOpzoYAe')
)
SELECT
    dt.uid AS template_uid,
    dt.code AS template_code,
    dt.version_number,
    count(*) AS field_count,
    count(*) FILTER (WHERE ce.semantic_type = 'Repeat')
        AS repeat_container_count,
    count(*) FILTER (WHERE ce.semantic_type = 'Team') AS team_field_count,
    count(*) FILTER (WHERE ce.semantic_type = 'OrgUnit')
        AS org_unit_field_count,
    count(*) FILTER (WHERE ce.semantic_type = 'Option')
        AS option_field_count,
    count(*) FILTER (WHERE ce.semantic_type = 'MultiSelectOption')
        AS multiselect_field_count,
    count(*) FILTER (WHERE ce.data_type IN ('INTEGER', 'DECIMAL'))
        AS numeric_field_count,
    bool_or(ce.canonical_path = 'workdays') AS has_workday_field,
    bool_or(ce.canonical_path IN ('visitdate', 'ExecutionDate'))
        AS has_explicit_date_field
FROM configured_template configured
JOIN public.data_template dt
    ON dt.uid = configured.template_uid
JOIN public.canonical_element ce
    ON ce.template_uid = dt.uid
GROUP BY dt.uid, dt.code, dt.version_number
ORDER BY dt.code;

\echo '6) Current work-day option values (dynamic configuration, not a fixed analytical limit)'
SELECT
    option_set.uid AS option_set_uid,
    option_value.uid AS option_uid,
    option_value.code AS workday_code,
    option_value.name AS workday_name,
    option_value.sort_order
FROM public.option_set option_set
JOIN public.option_value option_value
    ON option_value.option_set_id = option_set.id
WHERE option_set.uid = 'LT0LMYKsxhO'
  AND option_value.deleted_at IS NULL
ORDER BY option_value.sort_order;

\echo '7) Current-activity observed submission standing'
SELECT
    ds.template_uid,
    dt.code AS template_code,
    ds.template_version_uid,
    ds.template_version_no,
    count(*) AS active_submissions,
    min(ds.created_date) AS min_created_date,
    max(ds.created_date) AS max_created_date,
    count(DISTINCT ds.team_uid) AS observed_teams,
    count(DISTINCT ds.assignment_uid) AS observed_assignments,
    count(DISTINCT ds.org_unit_uid) AS observed_org_units
FROM public.data_submission ds
LEFT JOIN public.data_template dt
    ON dt.uid = ds.template_uid
WHERE ds.activity_uid = :'activity_uid'
  AND NOT COALESCE(ds.deleted, false)
  AND ds.deleted_at IS NULL
GROUP BY
    ds.template_uid,
    dt.code,
    ds.template_version_uid,
    ds.template_version_no
ORDER BY dt.code, ds.template_version_no;

\echo '8) Canonical projection integrity for current-activity observations'
WITH active_submissions AS (
    SELECT *
    FROM public.data_submission
    WHERE activity_uid = :'activity_uid'
      AND NOT COALESCE(deleted, false)
      AND deleted_at IS NULL
),
active_events AS (
    SELECT e.*
    FROM public.events e
    JOIN active_submissions ds
        ON ds.uid = e.submission_uid
    WHERE e.deleted_at IS NULL
),
active_tall AS (
    SELECT tc.*
    FROM public.tall_canonical tc
    JOIN active_submissions ds
        ON ds.uid = tc.submission_uid
    JOIN active_events e
        ON e.event_id = tc.instance_key
       AND e.submission_uid = tc.submission_uid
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
    (SELECT count(*) FROM active_events WHERE parent_event_id IS NULL)
        AS root_events,
    (SELECT count(*) FROM active_events WHERE parent_event_id IS NOT NULL)
        AS detail_events,
    (SELECT count(*) FROM active_tall) AS tall_value_rows,
    (SELECT count(DISTINCT instance_key) FROM active_tall)
        AS tall_instances,
    (SELECT count(*) FROM active_events e
     WHERE NOT EXISTS (
         SELECT 1 FROM active_tall tc WHERE tc.instance_key = e.event_id
     )) AS events_without_tall_values,
    (SELECT count(*) FROM duplicate_value_keys) AS duplicate_value_keys;

COMMIT;
