-- Build generic DataRun activity/template semantic reference surfaces.
--
-- DataRun records operational work, access, forms, submissions, and selected
-- values. It does not know AMDD, routine, store custody, or campaign domain
-- meaning. This script therefore promotes reusable activity/template mechanics:
-- - generic activity/template scope from assignment.forms, team.form_permissions,
--   and template metadata;
-- - declared work-family rows that classify activities for a domain slice;
-- - declared template semantic-role rows keyed by template_uid.
--
-- AMDD medicine distribution is currently represented as declared rows in the
-- generic surfaces. AMDD holder classification, stocktake selection, movement
-- signs, product/unit, and accountability decisions stay in downstream AMDD
-- supply contracts.
--
-- Installation/schema-migration boundary:
-- this script drops and recreates relation identities. Do not use it for an
-- operational refresh after downstream dependencies exist. Use
-- 16_refresh_ref_core_activity_template_semantics.sql for in-place refresh.

\pset null 'NULL'
\pset pager off

CREATE SCHEMA IF NOT EXISTS ref_core;

DO $$
DECLARE
    existing_relkind "char";
BEGIN
    IF to_regclass('ref_core.activity_template_semantic_role') IS NOT NULL THEN
        EXECUTE 'DROP MATERIALIZED VIEW ref_core.activity_template_semantic_role';
    END IF;

    IF to_regclass('ref_core.activity_semantic_role') IS NOT NULL THEN
        EXECUTE 'DROP MATERIALIZED VIEW ref_core.activity_semantic_role';
    END IF;

    IF to_regclass('ref_core.activity_template_scope') IS NOT NULL THEN
        EXECUTE 'DROP MATERIALIZED VIEW ref_core.activity_template_scope';
    END IF;

    SELECT c.relkind
    INTO existing_relkind
    FROM pg_class c
    JOIN pg_namespace n
        ON n.oid = c.relnamespace
    WHERE n.nspname = 'ref_core'
      AND c.relname = 'campaign_template_role';

    IF existing_relkind = 'v' THEN
        EXECUTE 'DROP VIEW ref_core.campaign_template_role';
    ELSIF existing_relkind = 'm' THEN
        EXECUTE 'DROP MATERIALIZED VIEW ref_core.campaign_template_role';
    ELSIF existing_relkind IS NOT NULL THEN
        RAISE EXCEPTION 'ref_core.campaign_template_role exists with unsupported relkind %',
            existing_relkind;
    END IF;

    SELECT c.relkind
    INTO existing_relkind
    FROM pg_class c
    JOIN pg_namespace n
        ON n.oid = c.relnamespace
    WHERE n.nspname = 'ref_core'
      AND c.relname = 'campaign_instance';

    IF existing_relkind = 'v' THEN
        EXECUTE 'DROP VIEW ref_core.campaign_instance';
    ELSIF existing_relkind = 'm' THEN
        EXECUTE 'DROP MATERIALIZED VIEW ref_core.campaign_instance';
    ELSIF existing_relkind IS NOT NULL THEN
        RAISE EXCEPTION 'ref_core.campaign_instance exists with unsupported relkind %',
            existing_relkind;
    END IF;
END $$;

CREATE MATERIALIZED VIEW ref_core.activity_template_scope AS
WITH assignment_form AS (
    SELECT
        p.id AS source_project_id,
        p.uid AS project_uid,
        a.id AS source_activity_id,
        a.uid AS activity_uid,
        f.template_uid,
        ass.id AS assignment_id,
        ass.uid AS assignment_uid,
        ass.org_unit_id,
        team.id AS team_id,
        team.uid AS team_uid,
        COALESCE(ass.deleted, false) AS assignment_deleted,
        ass.deleted_at AS assignment_deleted_at,
        COALESCE(team.disabled, false) AS team_disabled,
        EXISTS (
            SELECT 1
            FROM jsonb_array_elements(
                COALESCE(
                    NULLIF(team.form_permissions::text, '')::jsonb,
                    '[]'::jsonb
                )
            ) AS fp(form_permission)
            WHERE fp.form_permission ->> 'form' = f.template_uid
              AND COALESCE(fp.form_permission -> 'permissions', '[]'::jsonb)
                  ? 'ADD_SUBMISSIONS'
        ) AS team_can_add_submission
    FROM public.assignment ass
    JOIN public.activity a
        ON a.id = ass.activity_id
    JOIN public.project p
        ON p.id = a.project_id
    JOIN public.team team
        ON team.id = ass.team_id
    CROSS JOIN LATERAL jsonb_array_elements_text(
        COALESCE(NULLIF(ass.forms::text, '')::jsonb, '[]'::jsonb)
    ) AS f(template_uid)
),
assignment_summary AS (
    SELECT
        source_project_id,
        project_uid,
        source_activity_id,
        activity_uid,
        template_uid,
        count(*) AS assignment_form_rows,
        count(*) FILTER (
            WHERE NOT assignment_deleted
              AND assignment_deleted_at IS NULL
        ) AS active_assignment_form_rows,
        count(DISTINCT assignment_uid) FILTER (
            WHERE NOT assignment_deleted
              AND assignment_deleted_at IS NULL
        ) AS active_assignments,
        count(DISTINCT team_uid) FILTER (
            WHERE NOT assignment_deleted
              AND assignment_deleted_at IS NULL
        ) AS active_assignment_teams,
        count(DISTINCT org_unit_id) FILTER (
            WHERE NOT assignment_deleted
              AND assignment_deleted_at IS NULL
        ) AS active_assignment_org_units,
        count(*) FILTER (
            WHERE NOT assignment_deleted
              AND assignment_deleted_at IS NULL
              AND NOT team_disabled
              AND team_can_add_submission
        ) AS team_add_permission_assignment_rows,
        count(DISTINCT team_uid) FILTER (
            WHERE NOT assignment_deleted
              AND assignment_deleted_at IS NULL
              AND NOT team_disabled
              AND team_can_add_submission
        ) AS team_add_permission_teams
    FROM assignment_form
    GROUP BY
        source_project_id,
        project_uid,
        source_activity_id,
        activity_uid,
        template_uid
),
team_permission_form AS (
    SELECT
        p.id AS source_project_id,
        p.uid AS project_uid,
        a.id AS source_activity_id,
        a.uid AS activity_uid,
        fp.form_permission ->> 'form' AS template_uid,
        team.id AS team_id,
        team.uid AS team_uid,
        COALESCE(team.disabled, false) AS team_disabled,
        COALESCE(fp.form_permission -> 'permissions', '[]'::jsonb)
            ? 'ADD_SUBMISSIONS' AS team_can_add_submission
    FROM public.team team
    JOIN public.activity a
        ON a.id = team.activity_id
    JOIN public.project p
        ON p.id = a.project_id
    CROSS JOIN LATERAL jsonb_array_elements(
        COALESCE(
            NULLIF(team.form_permissions::text, '')::jsonb,
            '[]'::jsonb
        )
    ) AS fp(form_permission)
    WHERE fp.form_permission ->> 'form' IS NOT NULL
),
permission_summary AS (
    SELECT
        source_project_id,
        project_uid,
        source_activity_id,
        activity_uid,
        template_uid,
        count(*) AS team_permission_rows,
        count(*) FILTER (
            WHERE NOT team_disabled
              AND team_can_add_submission
        ) AS team_add_permission_rows,
        count(DISTINCT team_uid) AS team_permission_teams,
        count(DISTINCT team_uid) FILTER (
            WHERE NOT team_disabled
              AND team_can_add_submission
        ) AS team_add_permission_teams
    FROM team_permission_form
    GROUP BY
        source_project_id,
        project_uid,
        source_activity_id,
        activity_uid,
        template_uid
),
field_profile AS (
    SELECT
        ce.template_uid,
        count(*) AS field_count,
        count(*) FILTER (WHERE ce.semantic_type = 'Team')
            AS team_field_count,
        count(*) FILTER (WHERE ce.semantic_type = 'OrgUnit')
            AS org_unit_field_count,
        count(*) FILTER (WHERE ce.semantic_type = 'Repeat')
            AS repeat_field_count,
        count(*) FILTER (WHERE ce.safe_name IN ('wh_category', 'wh_category_hf'))
            AS category_field_count,
        count(*) FILTER (WHERE ce.safe_name = 'wh_quantity')
            AS quantity_field_count,
        count(*) FILTER (WHERE ce.safe_name = 'wh_uom')
            AS uom_field_count,
        count(*) FILTER (WHERE ce.safe_name = 'wh_entry_type')
            AS entry_type_field_count
    FROM public.canonical_element ce
    GROUP BY ce.template_uid
),
all_scope AS (
    SELECT
        source_project_id,
        project_uid,
        source_activity_id,
        activity_uid,
        template_uid
    FROM assignment_summary
    UNION
    SELECT
        source_project_id,
        project_uid,
        source_activity_id,
        activity_uid,
        template_uid
    FROM permission_summary
)
SELECT
    md5(
        'ref_core.activity_template_scope:' ||
        s.activity_uid || ':' ||
        s.template_uid
    ) AS activity_template_scope_key,
    'activity_template_operational_scope'::text AS source_authority_key,
    s.source_project_id,
    s.project_uid,
    p.code AS project_code,
    p.name AS project_name,
    COALESCE(p.disabled, false) AS project_disabled_flag,
    s.source_activity_id,
    s.activity_uid,
    a.code AS activity_code,
    a.name AS activity_name,
    COALESCE(a.disabled, false) AS activity_disabled_flag,
    a.start_date AS planned_start_date,
    a.end_date AS planned_end_date,
    a.created_date AS activity_created_date,
    a.last_modified_date AS activity_last_modified_date,
    s.template_uid,
    dt.code AS template_code,
    dt.name AS template_name,
    dt.version_number AS template_version_number,
    COALESCE(dt.deleted, false) AS template_deleted_flag,
    COALESCE(asum.assignment_form_rows, 0) AS assignment_form_rows,
    COALESCE(asum.active_assignment_form_rows, 0)
        AS active_assignment_form_rows,
    COALESCE(asum.active_assignments, 0) AS active_assignments,
    COALESCE(asum.active_assignment_teams, 0) AS active_assignment_teams,
    COALESCE(asum.active_assignment_org_units, 0)
        AS active_assignment_org_units,
    COALESCE(asum.team_add_permission_assignment_rows, 0)
        AS team_add_permission_assignment_rows,
    COALESCE(asum.team_add_permission_teams, 0)
        AS assignment_team_add_permission_teams,
    COALESCE(psum.team_permission_rows, 0) AS team_permission_rows,
    COALESCE(psum.team_add_permission_rows, 0) AS team_add_permission_rows,
    COALESCE(psum.team_permission_teams, 0) AS team_permission_teams,
    COALESCE(psum.team_add_permission_teams, 0) AS team_add_permission_teams,
    COALESCE(fp.field_count, 0) AS field_count,
    COALESCE(fp.team_field_count, 0) AS team_field_count,
    COALESCE(fp.org_unit_field_count, 0) AS org_unit_field_count,
    COALESCE(fp.repeat_field_count, 0) AS repeat_field_count,
    COALESCE(fp.category_field_count, 0) AS category_field_count,
    COALESCE(fp.quantity_field_count, 0) AS quantity_field_count,
    COALESCE(fp.uom_field_count, 0) AS uom_field_count,
    COALESCE(fp.entry_type_field_count, 0) AS entry_type_field_count,
    COALESCE(asum.active_assignment_form_rows, 0) > 0
        AS assignment_eligible_flag,
    COALESCE(asum.team_add_permission_assignment_rows, 0) > 0
        AS assignment_team_add_permission_flag,
    COALESCE(psum.team_add_permission_rows, 0) > 0
        AS team_add_permission_flag,
    CASE
        WHEN COALESCE(asum.active_assignment_form_rows, 0) > 0
         AND COALESCE(asum.team_add_permission_assignment_rows, 0) > 0
            THEN 'assignment_and_permission_eligible'
        WHEN COALESCE(asum.active_assignment_form_rows, 0) > 0
            THEN 'assignment_without_add_permission'
        WHEN COALESCE(psum.team_add_permission_rows, 0) > 0
            THEN 'permission_without_assignment'
        ELSE 'unresolved_template_scope'
    END AS activity_template_scope_status,
    CASE
        WHEN dt.uid IS NULL
            THEN 'unresolved'
        WHEN COALESCE(dt.deleted, false)
            THEN 'valid_with_warning'
        WHEN COALESCE(asum.active_assignment_form_rows, 0) > 0
         AND COALESCE(asum.team_add_permission_assignment_rows, 0) = 0
            THEN 'valid_with_warning'
        ELSE 'valid'
    END AS quality_status,
    now() AS activity_template_scope_build_timestamp
FROM all_scope s
JOIN public.project p
    ON p.id = s.source_project_id
JOIN public.activity a
    ON a.id = s.source_activity_id
LEFT JOIN public.data_template dt
    ON dt.uid = s.template_uid
LEFT JOIN assignment_summary asum
    ON asum.source_activity_id = s.source_activity_id
   AND asum.template_uid = s.template_uid
LEFT JOIN permission_summary psum
    ON psum.source_activity_id = s.source_activity_id
   AND psum.template_uid = s.template_uid
LEFT JOIN field_profile fp
    ON fp.template_uid = s.template_uid;

CREATE UNIQUE INDEX ref_core_activity_template_scope_key_idx
    ON ref_core.activity_template_scope (activity_template_scope_key);

CREATE INDEX ref_core_activity_template_scope_activity_template_idx
    ON ref_core.activity_template_scope (activity_uid, template_uid);

CREATE INDEX ref_core_activity_template_scope_status_idx
    ON ref_core.activity_template_scope (
        project_uid,
        activity_uid,
        activity_template_scope_status
    );

CREATE INDEX ref_core_activity_template_scope_template_code_idx
    ON ref_core.activity_template_scope (template_code);

ANALYZE ref_core.activity_template_scope;

COMMENT ON MATERIALIZED VIEW ref_core.activity_template_scope IS
    'Generic DataRun activity/template scope from assignment.forms, team.form_permissions, and template metadata. Observed submissions are not reference authority and are not included here.';

CREATE MATERIALIZED VIEW ref_core.activity_semantic_role AS
WITH declared_work_family AS (
    SELECT *
    FROM (
        VALUES
            (
                'supply',
                'amdd_medicine_distribution',
                'AMDD medicine distribution',
                'activity_semantic_role_scope',
                'n6fHFcVEpvR',
                'declared_work_family',
                'Medicine-distribution field-operation family declared for the supply domain. This is a row in a generic activity semantic surface, not a campaign-specific ref_core object.'
            )
    ) AS v(
        domain_area,
        work_family_key,
        work_family_name,
        source_authority_key,
        project_uid,
        work_family_status,
        work_family_notes
    )
),
declared_activity_role AS (
    SELECT *
    FROM (
        VALUES
            (
                'supply',
                'amdd_medicine_distribution',
                'JD0PHjVL1r5',
                'medicine_distribution_activity',
                'accepted_current_activity_scope',
                'current_amdd_inventory_scope'
            )
    ) AS v(
        domain_area,
        work_family_key,
        activity_uid,
        activity_semantic_role,
        declared_activity_semantic_status,
        declared_activity_notes
    )
),
assignment_summary AS (
    SELECT
        a.uid AS activity_uid,
        count(*) AS assignment_rows,
        count(*) FILTER (
            WHERE NOT COALESCE(ass.deleted, false)
              AND ass.deleted_at IS NULL
        ) AS active_assignment_rows,
        count(DISTINCT ass.team_id) FILTER (
            WHERE NOT COALESCE(ass.deleted, false)
              AND ass.deleted_at IS NULL
        ) AS active_assignment_teams,
        count(DISTINCT ass.org_unit_id) FILTER (
            WHERE NOT COALESCE(ass.deleted, false)
              AND ass.deleted_at IS NULL
        ) AS active_assignment_org_units,
        count(DISTINCT form_uid) FILTER (
            WHERE NOT COALESCE(ass.deleted, false)
              AND ass.deleted_at IS NULL
        ) AS active_assignment_templates
    FROM public.activity a
    JOIN public.assignment ass
        ON ass.activity_id = a.id
    LEFT JOIN LATERAL jsonb_array_elements_text(
        COALESCE(NULLIF(ass.forms::text, '')::jsonb, '[]'::jsonb)
    ) AS f(form_uid)
        ON true
    GROUP BY a.uid
)
SELECT
    md5(
        'ref_core.activity_semantic_role:' ||
        dwf.domain_area || ':' ||
        dwf.work_family_key || ':' ||
        a.uid
    ) AS activity_semantic_role_key,
    dwf.domain_area,
    dwf.work_family_key,
    dwf.work_family_name,
    dwf.source_authority_key,
    dwf.work_family_status,
    dwf.work_family_notes,
    p.id AS source_project_id,
    p.uid AS project_uid,
    p.code AS project_code,
    p.name AS project_name,
    COALESCE(p.disabled, false) AS project_disabled_flag,
    a.id AS source_activity_id,
    a.uid AS activity_uid,
    a.code AS activity_code,
    a.name AS activity_name,
    COALESCE(a.disabled, false) AS activity_disabled_flag,
    a.start_date AS planned_start_date,
    a.end_date AS planned_end_date,
    a.created_date AS activity_created_date,
    a.last_modified_date AS activity_last_modified_date,
    COALESCE(asum.assignment_rows, 0) AS assignment_rows,
    COALESCE(asum.active_assignment_rows, 0) AS active_assignment_rows,
    COALESCE(asum.active_assignment_teams, 0) AS active_assignment_teams,
    COALESCE(asum.active_assignment_org_units, 0)
        AS active_assignment_org_units,
    COALESCE(asum.active_assignment_templates, 0)
        AS active_assignment_templates,
    CASE
        WHEN a.start_date IS NULL OR a.end_date IS NULL
            THEN 'missing_planned_window'
        WHEN a.end_date < a.start_date
            THEN 'invalid_planned_window'
        ELSE 'valid_planned_window'
    END AS planned_window_status,
    COALESCE(dar.activity_semantic_role, 'unmapped_activity_role')
        AS activity_semantic_role,
    CASE
        WHEN dar.declared_activity_semantic_status IS NOT NULL
         AND a.start_date IS NOT NULL
         AND a.end_date IS NOT NULL
         AND a.end_date >= a.start_date
            THEN dar.declared_activity_semantic_status
        WHEN dar.declared_activity_semantic_status IS NOT NULL
            THEN 'declared_activity_needs_window_review'
        WHEN COALESCE(p.disabled, false) OR COALESCE(a.disabled, false)
            THEN 'inactive_disabled'
        WHEN COALESCE(asum.active_assignment_rows, 0) > 0
            THEN 'candidate_planned_activity_scope'
        ELSE 'candidate_project_activity_no_current_evidence'
    END AS activity_semantic_status,
    dar.declared_activity_notes,
    CASE
        WHEN COALESCE(p.disabled, false) OR COALESCE(a.disabled, false)
            THEN 'valid_with_warning'
        WHEN a.start_date IS NULL OR a.end_date IS NULL
            THEN 'valid_with_warning'
        WHEN a.end_date < a.start_date
            THEN 'unresolved'
        ELSE 'valid'
    END AS quality_status,
    now() AS activity_semantic_role_build_timestamp
FROM declared_work_family dwf
JOIN public.project p
    ON p.uid = dwf.project_uid
JOIN public.activity a
    ON a.project_id = p.id
LEFT JOIN declared_activity_role dar
    ON dar.domain_area = dwf.domain_area
   AND dar.work_family_key = dwf.work_family_key
   AND dar.activity_uid = a.uid
LEFT JOIN assignment_summary asum
    ON asum.activity_uid = a.uid
;

CREATE UNIQUE INDEX ref_core_activity_semantic_role_key_idx
    ON ref_core.activity_semantic_role (activity_semantic_role_key);

CREATE UNIQUE INDEX ref_core_activity_semantic_role_scope_idx
    ON ref_core.activity_semantic_role (
        domain_area,
        work_family_key,
        activity_uid
    );

CREATE INDEX ref_core_activity_semantic_role_status_idx
    ON ref_core.activity_semantic_role (
        domain_area,
        work_family_key,
        activity_semantic_status
    );

ANALYZE ref_core.activity_semantic_role;

COMMENT ON MATERIALIZED VIEW ref_core.activity_semantic_role IS
    'Generic declared activity semantic roles keyed by domain/work family/activity. AMDD is represented as rows; observed submissions are not reference authority.';

CREATE MATERIALIZED VIEW ref_core.activity_template_semantic_role AS
WITH declared_template_role AS (
    SELECT *
    FROM (
        VALUES
            (
                'supply',
                'amdd_medicine_distribution',
                'z0xxGWenaov',
                'target_holder_receipt',
                'target_holder_inbound_movement',
                'accepted_template_role',
                'AMDD target-holder receipt template.'
            ),
            (
                'supply',
                'amdd_medicine_distribution',
                'm47cGQCkrKC',
                'target_holder_damaged_expired_removal',
                'target_holder_removal_movement',
                'accepted_template_role',
                'AMDD damaged/expired stock removal from target holder.'
            ),
            (
                'supply',
                'amdd_medicine_distribution',
                'QBVcGxiko2q',
                'mixed_holder_stocktake_snapshot',
                'stocktake_snapshot',
                'accepted_template_role',
                'AMDD stock-on-hand snapshot; holder role is classified downstream by assignment/team context.'
            ),
            (
                'supply',
                'amdd_medicine_distribution',
                'KyX2QVNHAy5',
                'store_team_issue_or_receipt',
                'store_team_movement_candidate',
                'accepted_template_role',
                'AMDD store/team movement candidate with selected Team field.'
            ),
            (
                'supply',
                'amdd_medicine_distribution',
                'PBPpagrcHRm',
                'store_team_return',
                'store_team_movement_candidate',
                'accepted_template_role',
                'AMDD store/team return candidate with selected Team field.'
            ),
            (
                'supply',
                'amdd_medicine_distribution',
                'TL8aYAW2SkP',
                'invoice_or_issue',
                'parked_middle_chain',
                'parked_template_role',
                'Parked AMDD middle-chain template until store/target-holder relationships are accepted for this slice.'
            ),
            (
                'supply',
                'amdd_medicine_distribution',
                'c8cIacTgINs',
                'inbound_receipt',
                'parked_middle_chain',
                'parked_template_role',
                'Parked AMDD inbound template until store/target-holder relationships are accepted for this slice.'
            ),
            (
                'supply',
                'amdd_medicine_distribution',
                'liQui5RJ2Lh',
                'stock_transfer',
                'parked_middle_chain',
                'parked_template_role',
                'Parked AMDD transfer template until store/target-holder relationships are accepted for this slice.'
            )
    ) AS v(
        domain_area,
        work_family_key,
        template_uid,
        template_semantic_role,
        inventory_lane_role,
        declared_template_semantic_status,
        template_semantic_notes
    )
),
all_template_scope AS (
    SELECT
        ar.activity_semantic_role_key,
        ats.template_uid
    FROM ref_core.activity_semantic_role ar
    JOIN ref_core.activity_template_scope ats
        ON ats.activity_uid = ar.activity_uid
    UNION
    SELECT
        ar.activity_semantic_role_key,
        dtr.template_uid
    FROM ref_core.activity_semantic_role ar
    JOIN declared_template_role dtr
        ON dtr.domain_area = ar.domain_area
       AND dtr.work_family_key = ar.work_family_key
    WHERE ar.activity_semantic_status = 'accepted_current_activity_scope'
)
SELECT
    md5(
        'ref_core.activity_template_semantic_role:' ||
        ar.activity_semantic_role_key || ':' ||
        ats.template_uid
    ) AS activity_template_semantic_role_key,
    ar.activity_semantic_role_key,
    ar.domain_area,
    ar.work_family_key,
    ar.work_family_name,
    ar.source_authority_key AS activity_semantic_source_authority_key,
    'activity_template_semantic_role_scope'::text
        AS template_semantic_source_authority_key,
    ar.project_uid,
    ar.project_code,
    ar.project_name,
    ar.activity_uid,
    ar.activity_code,
    ar.activity_name,
    ar.activity_semantic_role,
    ar.activity_semantic_status,
    ar.planned_start_date,
    ar.planned_end_date,
    ar.planned_window_status,
    ats.template_uid,
    COALESCE(scope.template_code, dt.code) AS template_code,
    COALESCE(scope.template_name, dt.name) AS template_name,
    COALESCE(scope.template_version_number, dt.version_number)
        AS template_version_number,
    COALESCE(scope.template_deleted_flag, COALESCE(dt.deleted, false))
        AS template_deleted_flag,
    dtr.template_semantic_role,
    dtr.inventory_lane_role,
    dtr.declared_template_semantic_status,
    COALESCE(scope.assignment_form_rows, 0) AS assignment_form_rows,
    COALESCE(scope.active_assignment_form_rows, 0)
        AS active_assignment_form_rows,
    COALESCE(scope.active_assignments, 0) AS active_assignments,
    COALESCE(scope.active_assignment_teams, 0) AS active_assignment_teams,
    COALESCE(scope.active_assignment_org_units, 0)
        AS active_assignment_org_units,
    COALESCE(scope.team_add_permission_assignment_rows, 0)
        AS team_add_permission_assignment_rows,
    COALESCE(scope.assignment_team_add_permission_teams, 0)
        AS assignment_team_add_permission_teams,
    COALESCE(scope.team_permission_rows, 0) AS team_permission_rows,
    COALESCE(scope.team_add_permission_rows, 0) AS team_add_permission_rows,
    COALESCE(scope.team_permission_teams, 0) AS team_permission_teams,
    COALESCE(scope.team_add_permission_teams, 0) AS team_add_permission_teams,
    COALESCE(scope.field_count, 0) AS field_count,
    COALESCE(scope.team_field_count, 0) AS team_field_count,
    COALESCE(scope.org_unit_field_count, 0) AS org_unit_field_count,
    COALESCE(scope.repeat_field_count, 0) AS repeat_field_count,
    COALESCE(scope.category_field_count, 0) AS category_field_count,
    COALESCE(scope.quantity_field_count, 0) AS quantity_field_count,
    COALESCE(scope.uom_field_count, 0) AS uom_field_count,
    COALESCE(scope.entry_type_field_count, 0) AS entry_type_field_count,
    COALESCE(scope.assignment_eligible_flag, false)
        AS assignment_eligible_flag,
    COALESCE(scope.assignment_team_add_permission_flag, false)
        AS assignment_team_add_permission_flag,
    COALESCE(scope.team_add_permission_flag, false)
        AS team_add_permission_flag,
    CASE
        WHEN dtr.template_uid IS NULL
            THEN 'unmapped_template_role'
        WHEN COALESCE(scope.template_code, dt.code) IS NULL
            THEN 'template_missing'
        WHEN COALESCE(scope.template_deleted_flag, COALESCE(dt.deleted, false))
            THEN 'template_deleted'
        WHEN ar.activity_semantic_status <> 'accepted_current_activity_scope'
            THEN 'candidate_activity_template_role'
        WHEN COALESCE(scope.active_assignment_form_rows, 0) = 0
         AND COALESCE(scope.team_add_permission_rows, 0) = 0
            THEN 'declared_unused_template_role'
        WHEN COALESCE(scope.team_add_permission_rows, 0) > 0
         AND COALESCE(scope.active_assignment_form_rows, 0) = 0
            THEN 'role_review_permission_without_assignment'
        WHEN COALESCE(scope.active_assignment_form_rows, 0) > 0
         AND COALESCE(scope.team_add_permission_assignment_rows, 0) = 0
            THEN 'role_review_assignment_without_permission'
        ELSE COALESCE(
            dtr.declared_template_semantic_status,
            'accepted_template_role'
        )
    END AS template_semantic_status,
    COALESCE(
        scope.activity_template_scope_status,
        CASE
            WHEN dtr.template_uid IS NOT NULL
                THEN 'declared_unused_on_accepted_activity'
            ELSE 'unresolved_template_scope'
        END
    ) AS activity_template_scope_status,
    CASE
        WHEN dtr.template_uid IS NULL
            THEN 'valid_with_warning'
        WHEN COALESCE(scope.template_code, dt.code) IS NULL
            THEN 'unresolved'
        WHEN COALESCE(scope.template_deleted_flag, COALESCE(dt.deleted, false))
            THEN 'unresolved'
        WHEN COALESCE(scope.active_assignment_form_rows, 0) > 0
         AND COALESCE(scope.team_add_permission_assignment_rows, 0) = 0
            THEN 'valid_with_warning'
        ELSE 'valid'
    END AS quality_status,
    dtr.template_semantic_notes,
    now() AS activity_template_semantic_role_build_timestamp
FROM all_template_scope ats
JOIN ref_core.activity_semantic_role ar
    ON ar.activity_semantic_role_key = ats.activity_semantic_role_key
LEFT JOIN ref_core.activity_template_scope scope
    ON scope.activity_uid = ar.activity_uid
   AND scope.template_uid = ats.template_uid
LEFT JOIN public.data_template dt
    ON dt.uid = ats.template_uid
LEFT JOIN declared_template_role dtr
    ON dtr.domain_area = ar.domain_area
   AND dtr.work_family_key = ar.work_family_key
   AND dtr.template_uid = ats.template_uid;

CREATE UNIQUE INDEX ref_core_activity_template_semantic_role_key_idx
    ON ref_core.activity_template_semantic_role (
        activity_template_semantic_role_key
    );

CREATE INDEX ref_core_activity_template_semantic_role_scope_idx
    ON ref_core.activity_template_semantic_role (
        domain_area,
        work_family_key,
        activity_semantic_status,
        template_semantic_status
    );

CREATE INDEX ref_core_activity_template_semantic_role_activity_template_idx
    ON ref_core.activity_template_semantic_role (activity_uid, template_uid);

CREATE INDEX ref_core_activity_template_semantic_role_code_idx
    ON ref_core.activity_template_semantic_role (template_code);

ANALYZE ref_core.activity_template_semantic_role;

COMMENT ON MATERIALIZED VIEW ref_core.activity_template_semantic_role IS
    'Generic declared template semantic roles over planned DataRun activity/template scope. Domain families add rows to this surface; ref_core does not create one object per activity type and does not use observed submissions as authority.';
