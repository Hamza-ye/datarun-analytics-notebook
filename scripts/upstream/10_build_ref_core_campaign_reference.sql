-- Build generic campaign reference candidates in ref_core.
--
-- This promotes reusable campaign mechanics, not AMDD inventory semantics:
-- - declared campaign family -> project -> activity campaign instances;
-- - planned activity window status;
-- - activity/template scope from assignment.forms and observed submissions;
-- - team ADD_SUBMISSIONS eligibility from team.form_permissions;
-- - reviewed template-role labels keyed by template_uid;
-- - unmapped future templates remain visible rows.
--
-- AMDD is the first declared campaign family. AMDD-specific holder,
-- stocktake, movement-sign, product/unit, and accountability decisions stay in
-- downstream AMDD contracts and projections.

\pset null 'NULL'
\pset pager off

CREATE SCHEMA IF NOT EXISTS ref_core;

DO $$
DECLARE
    existing_relkind "char";
BEGIN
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

CREATE MATERIALIZED VIEW ref_core.campaign_instance AS
WITH declared_campaign_family AS (
    SELECT *
    FROM (
        VALUES
            (
                'amdd_medicine_distribution',
                'AMDD medicine distribution',
                'campaign_project_activity_instance_scope',
                'n6fHFcVEpvR',
                'accepted_first_campaign_family',
                'First declared medicine-distribution campaign family. This row promotes campaign source mechanics, not AMDD inventory semantics.'
            )
    ) AS v(
        campaign_family_key,
        campaign_family_name,
        source_authority_key,
        project_uid,
        campaign_family_status,
        campaign_family_notes
    )
),
declared_campaign_instance AS (
    SELECT *
    FROM (
        VALUES
            (
                'amdd_medicine_distribution',
                'JD0PHjVL1r5',
                'accepted_campaign_instance',
                'current_amdd_inventory_scope'
            )
    ) AS v(
        campaign_family_key,
        activity_uid,
        declared_instance_status,
        declared_instance_notes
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
),
observed_summary AS (
    SELECT
        ds.activity_uid,
        count(*) AS active_submission_rows,
        count(DISTINCT ds.template_uid) AS active_submission_templates,
        min(ds.created_date) AS first_submission_created_date,
        max(ds.created_date) AS last_submission_created_date,
        max(ds.last_modified_date) AS last_submission_modified_date
    FROM public.data_submission ds
    WHERE COALESCE(ds.deleted, false) = false
      AND ds.deleted_at IS NULL
    GROUP BY ds.activity_uid
)
SELECT
    md5(
        'ref_core.campaign_instance:' ||
        dcf.campaign_family_key || ':' ||
        a.uid
    ) AS campaign_instance_key,
    dcf.campaign_family_key,
    dcf.campaign_family_name,
    dcf.source_authority_key,
    dcf.campaign_family_status,
    dcf.campaign_family_notes,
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
    COALESCE(osum.active_submission_rows, 0) AS active_submission_rows,
    COALESCE(osum.active_submission_templates, 0)
        AS active_submission_templates,
    osum.first_submission_created_date,
    osum.last_submission_created_date,
    osum.last_submission_modified_date,
    CASE
        WHEN a.start_date IS NULL OR a.end_date IS NULL
            THEN 'missing_planned_window'
        WHEN a.end_date < a.start_date
            THEN 'invalid_planned_window'
        ELSE 'valid_planned_window'
    END AS planned_window_status,
    CASE
        WHEN dci.declared_instance_status IS NOT NULL
         AND a.start_date IS NOT NULL
         AND a.end_date IS NOT NULL
         AND a.end_date >= a.start_date
            THEN dci.declared_instance_status
        WHEN dci.declared_instance_status IS NOT NULL
            THEN 'declared_instance_needs_window_review'
        WHEN COALESCE(p.disabled, false) OR COALESCE(a.disabled, false)
            THEN 'inactive_disabled'
        WHEN COALESCE(osum.active_submission_rows, 0) > 0
            THEN 'candidate_observed_campaign_instance'
        WHEN COALESCE(asum.active_assignment_rows, 0) > 0
            THEN 'candidate_planned_campaign_instance'
        ELSE 'candidate_project_activity_no_current_evidence'
    END AS campaign_instance_acceptance_status,
    dci.declared_instance_notes,
    CASE
        WHEN COALESCE(p.disabled, false) OR COALESCE(a.disabled, false)
            THEN 'valid_with_warning'
        WHEN a.start_date IS NULL OR a.end_date IS NULL
            THEN 'valid_with_warning'
        WHEN a.end_date < a.start_date
            THEN 'unresolved'
        ELSE 'valid'
    END AS quality_status,
    now() AS campaign_instance_build_timestamp
FROM declared_campaign_family dcf
JOIN public.project p
    ON p.uid = dcf.project_uid
JOIN public.activity a
    ON a.project_id = p.id
LEFT JOIN declared_campaign_instance dci
    ON dci.campaign_family_key = dcf.campaign_family_key
   AND dci.activity_uid = a.uid
LEFT JOIN assignment_summary asum
    ON asum.activity_uid = a.uid
LEFT JOIN observed_summary osum
    ON osum.activity_uid = a.uid;

CREATE UNIQUE INDEX ref_core_campaign_instance_key_idx
    ON ref_core.campaign_instance (campaign_instance_key);

CREATE UNIQUE INDEX ref_core_campaign_instance_activity_idx
    ON ref_core.campaign_instance (activity_uid);

CREATE INDEX ref_core_campaign_instance_family_status_idx
    ON ref_core.campaign_instance (
        campaign_family_key,
        campaign_instance_acceptance_status
    );

ANALYZE ref_core.campaign_instance;

COMMENT ON MATERIALIZED VIEW ref_core.campaign_instance IS
    'Declared campaign-family activity instances from project/activity metadata. Promotes reusable campaign source mechanics, not campaign inventory semantics.';

CREATE MATERIALIZED VIEW ref_core.campaign_template_role AS
WITH declared_template_role AS (
    SELECT *
    FROM (
        VALUES
            (
                'amdd_medicine_distribution',
                'z0xxGWenaov',
                'target_holder_receipt',
                'target_holder_inbound_movement',
                'accepted_template_role',
                'AMDD target-holder receipt template.'
            ),
            (
                'amdd_medicine_distribution',
                'm47cGQCkrKC',
                'target_holder_damaged_expired_removal',
                'target_holder_removal_movement',
                'accepted_template_role',
                'AMDD damaged/expired stock removal from target holder.'
            ),
            (
                'amdd_medicine_distribution',
                'QBVcGxiko2q',
                'mixed_holder_stocktake_snapshot',
                'stocktake_snapshot',
                'accepted_template_role',
                'AMDD stock-on-hand snapshot; holder role is classified downstream by assignment/team context.'
            ),
            (
                'amdd_medicine_distribution',
                'KyX2QVNHAy5',
                'store_team_issue_or_receipt',
                'store_team_movement_candidate',
                'accepted_template_role',
                'AMDD store/team movement candidate with selected Team field.'
            ),
            (
                'amdd_medicine_distribution',
                'PBPpagrcHRm',
                'store_team_return',
                'store_team_movement_candidate',
                'accepted_template_role',
                'AMDD store/team return candidate with selected Team field.'
            ),
            (
                'amdd_medicine_distribution',
                'TL8aYAW2SkP',
                'campaign_invoice_or_issue',
                'parked_middle_chain',
                'parked_template_role',
                'Parked AMDD middle-chain template until store/target-holder relationships are accepted for this slice.'
            ),
            (
                'amdd_medicine_distribution',
                'c8cIacTgINs',
                'campaign_inbound_receipt',
                'parked_middle_chain',
                'parked_template_role',
                'Parked AMDD inbound template until store/target-holder relationships are accepted for this slice.'
            ),
            (
                'amdd_medicine_distribution',
                'liQui5RJ2Lh',
                'campaign_stock_transfer',
                'parked_middle_chain',
                'parked_template_role',
                'Parked AMDD transfer template until store/target-holder relationships are accepted for this slice.'
            )
    ) AS v(
        campaign_family_key,
        template_uid,
        template_role,
        inventory_lane_role,
        declared_template_role_status,
        template_role_notes
    )
),
assignment_form AS (
    SELECT
        ci.campaign_instance_key,
        ci.campaign_family_key,
        ci.activity_uid,
        f.template_uid,
        ass.id AS assignment_id,
        ass.uid AS assignment_uid,
        ass.status AS assignment_status,
        COALESCE(ass.deleted, false) AS assignment_deleted,
        ass.deleted_at AS assignment_deleted_at,
        ass.team_id,
        ass.org_unit_id,
        team.uid AS team_uid,
        team.code AS team_code,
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
    FROM ref_core.campaign_instance ci
    JOIN public.assignment ass
        ON ass.activity_id = ci.source_activity_id
    JOIN public.team team
        ON team.id = ass.team_id
    CROSS JOIN LATERAL jsonb_array_elements_text(
        COALESCE(NULLIF(ass.forms::text, '')::jsonb, '[]'::jsonb)
    ) AS f(template_uid)
),
assignment_summary AS (
    SELECT
        campaign_instance_key,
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
    GROUP BY campaign_instance_key, template_uid
),
observed_summary AS (
    SELECT
        ci.campaign_instance_key,
        ds.template_uid,
        count(*) AS observed_submission_count,
        count(DISTINCT ds.assignment_uid) AS observed_assignments,
        count(DISTINCT ds.team_uid) AS observed_teams,
        count(DISTINCT ds.org_unit_uid) AS observed_org_units,
        min(ds.created_date) AS first_submission_created_date,
        max(ds.created_date) AS last_submission_created_date,
        max(ds.last_modified_date) AS last_submission_modified_date
    FROM ref_core.campaign_instance ci
    JOIN public.data_submission ds
        ON ds.activity_uid = ci.activity_uid
    WHERE COALESCE(ds.deleted, false) = false
      AND ds.deleted_at IS NULL
    GROUP BY ci.campaign_instance_key, ds.template_uid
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
all_template_scope AS (
    SELECT campaign_instance_key, template_uid
    FROM assignment_summary
    UNION
    SELECT campaign_instance_key, template_uid
    FROM observed_summary
    UNION
    SELECT ci.campaign_instance_key, dtr.template_uid
    FROM ref_core.campaign_instance ci
    JOIN declared_template_role dtr
        ON dtr.campaign_family_key = ci.campaign_family_key
    WHERE ci.campaign_instance_acceptance_status = 'accepted_campaign_instance'
)
SELECT
    md5(
        'ref_core.campaign_template_role:' ||
        ci.campaign_instance_key || ':' ||
        ats.template_uid
    ) AS campaign_template_role_key,
    ci.campaign_instance_key,
    ci.campaign_family_key,
    ci.campaign_family_name,
    ci.source_authority_key AS campaign_instance_source_authority_key,
    'campaign_activity_template_role_scope'::text
        AS template_role_source_authority_key,
    ci.project_uid,
    ci.project_code,
    ci.project_name,
    ci.activity_uid,
    ci.activity_code,
    ci.activity_name,
    ci.campaign_instance_acceptance_status,
    ci.planned_start_date,
    ci.planned_end_date,
    ci.planned_window_status,
    ats.template_uid,
    dt.code AS template_code,
    dt.name AS template_name,
    dt.version_number AS template_version_number,
    COALESCE(dt.deleted, false) AS template_deleted_flag,
    dtr.template_role,
    dtr.inventory_lane_role,
    dtr.declared_template_role_status,
    COALESCE(asum.assignment_form_rows, 0) AS assignment_form_rows,
    COALESCE(asum.active_assignment_form_rows, 0)
        AS active_assignment_form_rows,
    COALESCE(asum.active_assignments, 0) AS active_assignments,
    COALESCE(asum.active_assignment_teams, 0) AS active_assignment_teams,
    COALESCE(asum.active_assignment_org_units, 0)
        AS active_assignment_org_units,
    COALESCE(asum.team_add_permission_assignment_rows, 0)
        AS team_add_permission_assignment_rows,
    COALESCE(asum.team_add_permission_teams, 0) AS team_add_permission_teams,
    COALESCE(osum.observed_submission_count, 0)
        AS observed_submission_count,
    COALESCE(osum.observed_assignments, 0) AS observed_assignments,
    COALESCE(osum.observed_teams, 0) AS observed_teams,
    COALESCE(osum.observed_org_units, 0) AS observed_org_units,
    osum.first_submission_created_date,
    osum.last_submission_created_date,
    osum.last_submission_modified_date,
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
        AS team_add_permission_flag,
    COALESCE(osum.observed_submission_count, 0) > 0
        AS observed_submission_flag,
    CASE
        WHEN dtr.template_uid IS NULL
            THEN 'unmapped_template_role'
        WHEN dt.uid IS NULL
            THEN 'template_missing'
        WHEN COALESCE(dt.deleted, false)
            THEN 'template_deleted'
        WHEN ci.campaign_instance_acceptance_status <> 'accepted_campaign_instance'
            THEN 'candidate_instance_template_role'
        WHEN COALESCE(asum.active_assignment_form_rows, 0) = 0
         AND COALESCE(osum.observed_submission_count, 0) = 0
            THEN 'declared_unused_template_role'
        WHEN COALESCE(osum.observed_submission_count, 0) > 0
         AND COALESCE(asum.active_assignment_form_rows, 0) = 0
            THEN 'role_review_observed_without_assignment'
        WHEN COALESCE(asum.active_assignment_form_rows, 0) > 0
         AND COALESCE(asum.team_add_permission_assignment_rows, 0) = 0
            THEN 'role_review_assignment_without_permission'
        ELSE COALESCE(dtr.declared_template_role_status, 'accepted_template_role')
    END AS role_status,
    CASE
        WHEN COALESCE(asum.active_assignment_form_rows, 0) > 0
         AND COALESCE(asum.team_add_permission_assignment_rows, 0) > 0
            THEN 'assignment_and_permission_eligible'
        WHEN COALESCE(asum.active_assignment_form_rows, 0) > 0
            THEN 'assignment_without_add_permission'
        WHEN COALESCE(osum.observed_submission_count, 0) > 0
            THEN 'observed_without_assignment_eligibility'
        WHEN dtr.template_uid IS NOT NULL
            THEN 'declared_unused_on_accepted_instance'
        ELSE 'unresolved_template_scope'
    END AS template_scope_status,
    CASE
        WHEN dtr.template_uid IS NULL
            THEN 'valid_with_warning'
        WHEN dt.uid IS NULL OR COALESCE(dt.deleted, false)
            THEN 'unresolved'
        WHEN COALESCE(asum.active_assignment_form_rows, 0) > 0
         AND COALESCE(asum.team_add_permission_assignment_rows, 0) = 0
            THEN 'valid_with_warning'
        ELSE 'valid'
    END AS quality_status,
    dtr.template_role_notes,
    now() AS campaign_template_role_build_timestamp
FROM all_template_scope ats
JOIN ref_core.campaign_instance ci
    ON ci.campaign_instance_key = ats.campaign_instance_key
LEFT JOIN public.data_template dt
    ON dt.uid = ats.template_uid
LEFT JOIN declared_template_role dtr
    ON dtr.campaign_family_key = ci.campaign_family_key
   AND dtr.template_uid = ats.template_uid
LEFT JOIN assignment_summary asum
    ON asum.campaign_instance_key = ats.campaign_instance_key
   AND asum.template_uid = ats.template_uid
LEFT JOIN observed_summary osum
    ON osum.campaign_instance_key = ats.campaign_instance_key
   AND osum.template_uid = ats.template_uid
LEFT JOIN field_profile fp
    ON fp.template_uid = ats.template_uid;

CREATE UNIQUE INDEX ref_core_campaign_template_role_key_idx
    ON ref_core.campaign_template_role (campaign_template_role_key);

CREATE INDEX ref_core_campaign_template_role_activity_template_idx
    ON ref_core.campaign_template_role (activity_uid, template_uid);

CREATE INDEX ref_core_campaign_template_role_status_idx
    ON ref_core.campaign_template_role (
        campaign_family_key,
        campaign_instance_acceptance_status,
        role_status
    );

CREATE INDEX ref_core_campaign_template_role_code_idx
    ON ref_core.campaign_template_role (template_code);

ANALYZE ref_core.campaign_template_role;

COMMENT ON MATERIALIZED VIEW ref_core.campaign_template_role IS
    'Campaign activity/template role and eligibility candidate. Template UID is the selector; codes/names are labels. Unknown future templates surface as unmapped rows.';
