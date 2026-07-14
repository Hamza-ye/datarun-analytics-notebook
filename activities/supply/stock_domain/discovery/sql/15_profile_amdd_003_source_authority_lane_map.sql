-- AMDD-003: independently profile activity/template source authority and the
-- mechanical evidence needed for a candidate lane map.
--
-- This pass is source-read-only. It starts from public platform metadata and
-- observed submissions, then compares the mechanical result with current
-- declared ref_core roles as evidence. It creates session-local temporary
-- tables inside a transaction that is always rolled back; it creates, changes,
-- or drops no persistent object. It does not accept movement signs, custody,
-- product/UOM rules, stocktake selection, accountability, or boundary meaning.
--
-- Time discipline:
-- - data_submission created_date/last_modified_date are platform submission
--   times only;
-- - events/tall are used only to resolve transformed Team values and lineage;
-- - events/tall creation/update times are not used;
-- - _airbyte_* columns are not selected or used as evidence.

\pset null 'NULL'
\pset pager off

-- PostgreSQL does not permit CREATE TEMP TABLE AS in a formally READ ONLY
-- transaction. REPEATABLE READ plus the terminal ROLLBACK provides a stable
-- profile while all writes remain session-local temporary work.
BEGIN TRANSACTION ISOLATION LEVEL REPEATABLE READ;

CREATE TEMP TABLE amdd003_activity_scope AS
SELECT DISTINCT
    p.id AS project_id,
    p.uid AS project_uid,
    p.code AS project_code,
    p.name AS project_name,
    a.id AS activity_id,
    a.uid AS activity_uid,
    a.code AS activity_code,
    a.name AS activity_name,
    COALESCE(a.disabled, false) AS activity_disabled,
    a.start_date::date AS planned_start_date,
    a.end_date::date AS planned_end_date
FROM public.project p
JOIN public.activity a
    ON a.project_id = p.id
WHERE p.uid = 'n6fHFcVEpvR';

CREATE UNIQUE INDEX amdd003_activity_scope_activity_id_idx
    ON amdd003_activity_scope (activity_id);

CREATE TEMP TABLE amdd003_mechanical_template_scope AS
WITH assignment_form AS (
    SELECT DISTINCT
        act.activity_uid,
        f.template_uid,
        true AS assignment_form_seen,
        false AS observed_submission_seen
    FROM amdd003_activity_scope act
    JOIN public.assignment ass
        ON ass.activity_id = act.activity_id
    CROSS JOIN LATERAL jsonb_array_elements_text(
        COALESCE(NULLIF(ass.forms, '')::jsonb, '[]'::jsonb)
    ) AS f(template_uid)
),
observed_form AS (
    SELECT DISTINCT
        ds.activity_uid,
        ds.template_uid,
        false AS assignment_form_seen,
        true AS observed_submission_seen
    FROM public.data_submission ds
    JOIN amdd003_activity_scope act
        ON act.activity_uid = ds.activity_uid
    WHERE ds.template_uid IS NOT NULL
),
combined AS (
    SELECT * FROM assignment_form
    UNION ALL
    SELECT * FROM observed_form
)
SELECT
    c.activity_uid,
    c.template_uid,
    bool_or(c.assignment_form_seen) AS assignment_form_seen,
    bool_or(c.observed_submission_seen) AS observed_submission_seen
FROM combined c
GROUP BY c.activity_uid, c.template_uid;

CREATE UNIQUE INDEX amdd003_mechanical_template_scope_idx
    ON amdd003_mechanical_template_scope (activity_uid, template_uid);

CREATE TEMP TABLE amdd003_assignment_template AS
WITH assignment_form AS (
    SELECT DISTINCT
        act.activity_uid,
        act.activity_code,
        f.template_uid,
        ass.id AS assignment_id,
        ass.uid AS assignment_uid,
        ass.status AS assignment_status,
        COALESCE(ass.deleted, false) AS assignment_deleted,
        ass.deleted_at AS assignment_deleted_at,
        ass.org_unit_id AS assignment_target_org_unit_id,
        ou.uid AS assignment_target_org_unit_uid,
        ou.code AS assignment_target_org_unit_code,
        ou.name AS assignment_target_org_unit_name,
        ou.level AS assignment_target_org_unit_level,
        ass.properties_map AS assignment_properties_map,
        NULLIF(ass.properties_map, '')::jsonb ->> 'wh_org_unit_uid'
            AS assignment_wh_org_unit_uid,
        team.id AS team_id,
        team.uid AS team_uid,
        team.code AS team_code,
        COALESCE(team.disabled, false) AS team_disabled,
        team.form_permissions,
        team.properties_map AS team_properties_map,
        NULLIF(team.properties_map, '')::jsonb ->> 'wh_org_unit_uid'
            AS team_wh_org_unit_uid
    FROM amdd003_activity_scope act
    JOIN public.assignment ass
        ON ass.activity_id = act.activity_id
    JOIN public.team team
        ON team.id = ass.team_id
    LEFT JOIN public.org_unit ou
        ON ou.id = ass.org_unit_id
    CROSS JOIN LATERAL jsonb_array_elements_text(
        COALESCE(NULLIF(ass.forms, '')::jsonb, '[]'::jsonb)
    ) AS f(template_uid)
),
permission_status AS (
    SELECT
        af.*,
        EXISTS (
            SELECT 1
            FROM jsonb_array_elements(
                COALESCE(NULLIF(af.form_permissions, '')::jsonb, '[]'::jsonb)
            ) AS fp(form_permission)
            WHERE fp.form_permission ->> 'form' = af.template_uid
              AND COALESCE(
                    fp.form_permission -> 'permissions',
                    '[]'::jsonb
                  ) ? 'ADD_SUBMISSIONS'
        ) AS team_can_add_submission
    FROM assignment_form af
)
SELECT
    ps.*,
    NOT ps.assignment_deleted
        AND ps.assignment_deleted_at IS NULL
        AND NOT ps.team_disabled AS active_assignment_team_flag,
    NOT ps.assignment_deleted
        AND ps.assignment_deleted_at IS NULL
        AND NOT ps.team_disabled
        AND ps.team_can_add_submission AS mechanically_eligible_flag
FROM permission_status ps;

CREATE INDEX amdd003_assignment_template_scope_idx
    ON amdd003_assignment_template (activity_uid, template_uid);
CREATE INDEX amdd003_assignment_template_assignment_idx
    ON amdd003_assignment_template (assignment_uid, template_uid);

\echo '0) Profile boundary and source-record duplicate visibility'
SELECT
    current_database() AS database_name,
    clock_timestamp() AS profile_executed_at,
    'data_submission created/modified are platform times; transformed and Airbyte times excluded'::text
        AS time_rule;

WITH duplicate_check AS (
    SELECT 'project.id'::text AS source_key, count(*) AS rows,
           count(DISTINCT p.id) AS distinct_keys
    FROM public.project p
    WHERE p.uid = 'n6fHFcVEpvR'
    UNION ALL
    SELECT 'activity.id', count(*), count(DISTINCT a.id)
    FROM public.activity a
    JOIN public.project p ON p.id = a.project_id
    WHERE p.uid = 'n6fHFcVEpvR'
    UNION ALL
    SELECT 'assignment.id', count(*), count(DISTINCT ass.id)
    FROM public.assignment ass
    JOIN amdd003_activity_scope act ON act.activity_id = ass.activity_id
    UNION ALL
    SELECT 'data_submission.id', count(*), count(DISTINCT ds.id)
    FROM public.data_submission ds
    JOIN amdd003_activity_scope act ON act.activity_uid = ds.activity_uid
)
SELECT
    source_key,
    rows,
    distinct_keys,
    rows - distinct_keys AS duplicate_key_rows
FROM duplicate_check
ORDER BY source_key;

\echo '1) AMDD project activities: planned and observed scope remain separate'
SELECT
    act.project_uid,
    act.project_code,
    act.activity_uid,
    act.activity_code,
    act.activity_name,
    act.activity_disabled,
    act.planned_start_date,
    act.planned_end_date,
    count(DISTINCT ass.uid) FILTER (
        WHERE COALESCE(ass.deleted, false) = false
          AND ass.deleted_at IS NULL
    ) AS active_assignments,
    count(DISTINCT ds.uid) FILTER (
        WHERE COALESCE(ds.deleted, false) = false
          AND ds.deleted_at IS NULL
    ) AS active_submissions,
    count(DISTINCT ds.template_uid) FILTER (
        WHERE COALESCE(ds.deleted, false) = false
          AND ds.deleted_at IS NULL
    ) AS observed_templates,
    min(ds.created_date) FILTER (
        WHERE COALESCE(ds.deleted, false) = false
          AND ds.deleted_at IS NULL
    ) AS min_submission_created_date,
    max(ds.created_date) FILTER (
        WHERE COALESCE(ds.deleted, false) = false
          AND ds.deleted_at IS NULL
    ) AS max_submission_created_date,
    max(ds.last_modified_date) FILTER (
        WHERE COALESCE(ds.deleted, false) = false
          AND ds.deleted_at IS NULL
    ) AS max_submission_last_modified_date
FROM amdd003_activity_scope act
LEFT JOIN public.assignment ass
    ON ass.activity_id = act.activity_id
LEFT JOIN public.data_submission ds
    ON ds.activity_uid = act.activity_uid
GROUP BY
    act.project_uid,
    act.project_code,
    act.activity_uid,
    act.activity_code,
    act.activity_name,
    act.activity_disabled,
    act.planned_start_date,
    act.planned_end_date
ORDER BY act.activity_code;

\echo '2) Mechanical template dictionary; no lane role inferred here'
WITH field_summary AS (
    SELECT
        ce.template_uid,
        count(*) AS field_count,
        count(*) FILTER (WHERE ce.semantic_type = 'Team') AS team_fields,
        count(*) FILTER (WHERE ce.semantic_type = 'Repeat') AS repeat_fields,
        count(*) FILTER (WHERE ce.safe_name IN ('wh_category', 'wh_category_hf'))
            AS category_fields,
        count(*) FILTER (WHERE ce.safe_name = 'wh_quantity') AS quantity_fields,
        count(*) FILTER (WHERE ce.safe_name = 'wh_uom') AS uom_fields,
        count(*) FILTER (WHERE ce.safe_name = 'wh_entry_type') AS entry_type_fields
    FROM public.canonical_element ce
    GROUP BY ce.template_uid
)
SELECT
    mts.activity_uid,
    act.activity_code,
    mts.template_uid,
    dt.code AS template_code,
    dt.name AS template_name,
    dt.version_number,
    COALESCE(dt.deleted, false) AS template_deleted,
    mts.assignment_form_seen,
    mts.observed_submission_seen,
    COALESCE(fs.field_count, 0) AS field_count,
    COALESCE(fs.team_fields, 0) AS team_fields,
    COALESCE(fs.repeat_fields, 0) AS repeat_fields,
    COALESCE(fs.category_fields, 0) AS category_fields,
    COALESCE(fs.quantity_fields, 0) AS quantity_fields,
    COALESCE(fs.uom_fields, 0) AS uom_fields,
    COALESCE(fs.entry_type_fields, 0) AS entry_type_fields
FROM amdd003_mechanical_template_scope mts
JOIN amdd003_activity_scope act
    ON act.activity_uid = mts.activity_uid
LEFT JOIN public.data_template dt
    ON dt.uid = mts.template_uid
LEFT JOIN field_summary fs
    ON fs.template_uid = mts.template_uid
ORDER BY act.activity_code, dt.code, mts.template_uid;

\echo '3) Planned assignment/form/permission eligibility by template'
SELECT
    at.activity_code,
    at.activity_uid,
    at.template_uid,
    dt.code AS template_code,
    count(*) AS assignment_form_rows,
    count(*) FILTER (WHERE at.active_assignment_team_flag)
        AS active_assignment_team_rows,
    count(*) FILTER (WHERE at.mechanically_eligible_flag)
        AS mechanically_eligible_rows,
    count(DISTINCT at.assignment_uid) FILTER (
        WHERE at.mechanically_eligible_flag
    ) AS eligible_assignments,
    count(DISTINCT at.team_uid) FILTER (
        WHERE at.mechanically_eligible_flag
    ) AS eligible_teams,
    count(DISTINCT at.assignment_target_org_unit_uid) FILTER (
        WHERE at.mechanically_eligible_flag
    ) AS eligible_target_org_units,
    count(*) FILTER (
        WHERE at.mechanically_eligible_flag
          AND at.assignment_target_org_unit_uid IS NULL
    ) AS eligible_unresolved_targets,
    string_agg(DISTINCT at.assignment_status, ', ' ORDER BY at.assignment_status)
        AS assignment_statuses
FROM amdd003_assignment_template at
LEFT JOIN public.data_template dt
    ON dt.uid = at.template_uid
GROUP BY
    at.activity_code,
    at.activity_uid,
    at.template_uid,
    dt.code
ORDER BY at.activity_code, dt.code, at.template_uid;

\echo '4) Active observed submissions and assignment-target alignment'
SELECT
    act.activity_code,
    ds.activity_uid,
    ds.template_uid,
    dt.code AS template_code,
    count(*) AS active_submissions,
    count(DISTINCT ds.assignment_uid) AS observed_assignments,
    count(DISTINCT ds.team_uid) AS submitting_teams,
    count(DISTINCT ds.org_unit_uid) AS observed_org_units,
    count(*) FILTER (WHERE ass.uid IS NULL) AS unresolved_assignment_rows,
    count(*) FILTER (WHERE at.assignment_uid IS NOT NULL)
        AS assignment_currently_carries_template_rows,
    count(*) FILTER (WHERE at.mechanically_eligible_flag)
        AS currently_mechanically_eligible_submission_rows,
    count(*) FILTER (
        WHERE ass.uid IS NOT NULL
          AND ou.uid = ds.org_unit_uid
    ) AS current_assignment_target_matches_observed_org_unit,
    count(*) FILTER (
        WHERE ass.uid IS NOT NULL
          AND ou.uid IS DISTINCT FROM ds.org_unit_uid
    ) AS current_assignment_target_differs_from_observed_org_unit,
    count(*) FILTER (
        WHERE at.mechanically_eligible_flag
          AND at.assignment_target_org_unit_uid = ds.org_unit_uid
    ) AS eligible_assignment_target_matches_observed_org_unit,
    count(*) FILTER (
        WHERE ass.uid IS NOT NULL
          AND at.assignment_uid IS NULL
    ) AS current_assignment_no_longer_carries_template_rows,
    min(ds.created_date) AS min_submission_created_date,
    max(ds.created_date) AS max_submission_created_date,
    max(ds.last_modified_date) AS max_submission_last_modified_date
FROM public.data_submission ds
JOIN amdd003_activity_scope act
    ON act.activity_uid = ds.activity_uid
LEFT JOIN public.data_template dt
    ON dt.uid = ds.template_uid
LEFT JOIN public.assignment ass
    ON ass.uid = ds.assignment_uid
LEFT JOIN public.org_unit ou
    ON ou.id = ass.org_unit_id
LEFT JOIN amdd003_assignment_template at
    ON at.assignment_uid = ds.assignment_uid
   AND at.template_uid = ds.template_uid
WHERE COALESCE(ds.deleted, false) = false
  AND ds.deleted_at IS NULL
GROUP BY
    act.activity_code,
    ds.activity_uid,
    ds.template_uid,
    dt.code
ORDER BY act.activity_code, dt.code, ds.template_uid;

\echo '5) Current declared ref_core role rows as comparison evidence only'
SELECT
    atr.activity_uid,
    atr.activity_code,
    atr.template_uid,
    atr.template_code,
    atr.template_semantic_role,
    atr.inventory_lane_role,
    atr.template_semantic_status,
    atr.activity_template_scope_status,
    atr.assignment_eligible_flag,
    atr.assignment_team_add_permission_flag,
    atr.quality_status
FROM ref_core.activity_template_semantic_role atr
JOIN amdd003_activity_scope act
    ON act.activity_uid = atr.activity_uid
ORDER BY atr.activity_code, atr.template_code, atr.template_uid;

\echo '6) Team-field counterparty and managed-team corroboration'
WITH team_values AS (
    SELECT DISTINCT
        ds.activity_uid,
        ds.template_uid,
        ds.uid AS submission_uid,
        submitting_team.id AS submitting_team_id,
        submitting_team.uid AS submitting_team_uid,
        tc.value_ref_uid AS selected_team_uid,
        selected_team.id AS selected_team_id
    FROM public.data_submission ds
    JOIN amdd003_activity_scope act
        ON act.activity_uid = ds.activity_uid
    JOIN public.tall_canonical tc
        ON tc.submission_uid = ds.uid
       AND tc.activity_uid = ds.activity_uid
       AND tc.template_uid = ds.template_uid
       AND tc.value_ref_type = 'Team'
    JOIN public.canonical_element ce
        ON ce.id = tc.canonical_element_id
       AND ce.semantic_type = 'Team'
    LEFT JOIN public.team submitting_team
        ON submitting_team.uid = ds.team_uid
    LEFT JOIN public.team selected_team
        ON selected_team.uid = tc.value_ref_uid
    WHERE COALESCE(ds.deleted, false) = false
      AND ds.deleted_at IS NULL
)
SELECT
    tv.activity_uid,
    tv.template_uid,
    dt.code AS template_code,
    count(*) AS distinct_team_value_rows,
    count(DISTINCT tv.submission_uid) AS submissions,
    count(DISTINCT tv.submitting_team_uid) AS submitting_teams,
    count(DISTINCT tv.selected_team_uid) AS selected_teams,
    count(*) FILTER (WHERE tv.selected_team_id IS NULL)
        AS unresolved_selected_team_rows,
    count(*) FILTER (
        WHERE EXISTS (
            SELECT 1
            FROM public.team_managed_teams tmt
            WHERE tmt.team_id = tv.submitting_team_id
              AND tmt.managed_team_id = tv.selected_team_id
        )
    ) AS rows_with_managed_team_link,
    count(*) FILTER (
        WHERE tv.submitting_team_id = tv.selected_team_id
    ) AS submitting_team_selected_itself
FROM team_values tv
LEFT JOIN public.data_template dt
    ON dt.uid = tv.template_uid
GROUP BY tv.activity_uid, tv.template_uid, dt.code
ORDER BY dt.code, tv.template_uid;

\echo '7) wh_org_unit_uid property evidence stays separate from target identity'
SELECT
    at.activity_uid,
    at.template_uid,
    dt.code AS template_code,
    count(*) FILTER (WHERE at.mechanically_eligible_flag) AS eligible_rows,
    count(*) FILTER (
        WHERE at.mechanically_eligible_flag
          AND at.assignment_wh_org_unit_uid IS NOT NULL
    ) AS assignment_property_rows,
    count(*) FILTER (
        WHERE at.mechanically_eligible_flag
          AND at.team_wh_org_unit_uid IS NOT NULL
    ) AS team_property_rows,
    count(*) FILTER (
        WHERE at.mechanically_eligible_flag
          AND at.assignment_wh_org_unit_uid = at.assignment_target_org_unit_uid
    ) AS assignment_property_matches_target,
    count(*) FILTER (
        WHERE at.mechanically_eligible_flag
          AND at.team_wh_org_unit_uid = at.assignment_target_org_unit_uid
    ) AS team_property_matches_target,
    count(*) FILTER (
        WHERE at.mechanically_eligible_flag
          AND at.assignment_wh_org_unit_uid IS NOT NULL
          AND store_ou.uid IS NULL
    ) AS unresolved_assignment_property_org_units
FROM amdd003_assignment_template at
LEFT JOIN public.data_template dt
    ON dt.uid = at.template_uid
LEFT JOIN public.org_unit store_ou
    ON store_ou.uid = at.assignment_wh_org_unit_uid
GROUP BY at.activity_uid, at.template_uid, dt.code
ORDER BY dt.code, at.template_uid;

ROLLBACK;
