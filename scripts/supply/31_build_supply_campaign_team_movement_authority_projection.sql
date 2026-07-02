-- Build the campaign team movement authority projection MVP.
--
-- Current slice:
-- - activity UID: JD0PHjVL1r5
-- - template UIDs: KyX2QVNHAy5, PBPpagrcHRm
--
-- Template/activity codes are carried as labels only. They are not used as
-- source selectors because platform codes may change.
--
-- Grain:
-- - one observed Team-reference value row from active public submissions,
--   events, and tall_canonical.
--
-- Separation of concerns:
-- - planned store/work context comes from assignment target org unit resolved
--   through public.org_unit.id.
-- - observed store/work context comes from data_submission.org_unit_uid.
-- - AMDD properties_map wh_org_unit_uid is corroborating evidence only.
-- - selected Team comes from the data-template Team field value.
-- - managed-team relation comes from public.team_managed_teams.
--
-- This is not a stock ledger, inventory balance, campaign closeout, custody
-- policy, or quantity fact.

CREATE SCHEMA IF NOT EXISTS supply_work;

DROP TABLE IF EXISTS supply_work.supply_campaign_team_movement_authority_projection;

CREATE TABLE supply_work.supply_campaign_team_movement_authority_projection AS
WITH relevant_template AS (
    SELECT
        dt.uid AS template_uid,
        dt.code AS template_code,
        dt.name AS template_name,
        dt.version_number,
        template_scope.movement_template_role,
        template_scope.selected_team_role_candidate
    FROM public.data_template dt
    JOIN (
        VALUES
            (
                'KyX2QVNHAy5',
                'team_receipt',
                'receiving_stock_holding_team'
            ),
            (
                'PBPpagrcHRm',
                'team_return',
                'returning_stock_holding_team'
            )
    ) AS template_scope (
        template_uid,
        movement_template_role,
        selected_team_role_candidate
    )
        ON template_scope.template_uid = dt.uid
    WHERE COALESCE(dt.deleted, false) = false
),
team_field AS (
    SELECT
        ce.template_uid,
        ce.id AS canonical_element_id,
        ce.safe_name,
        ce.canonical_path,
        COALESCE(cec.safe_name_override, cec.safe_name) AS output_name
    FROM public.canonical_element ce
    LEFT JOIN public.canonical_element_config cec
        ON cec.canonical_element_id = ce.id
       AND COALESCE(cec.disabled, false) = false
    WHERE ce.semantic_type = 'Team'
),
active_submission AS (
    SELECT
        act.id AS activity_id,
        act.uid AS activity_uid,
        act.code AS activity_code,
        act.name AS activity_name,
        COALESCE(act.disabled, false) AS activity_disabled,
        rt.template_uid,
        rt.template_code,
        rt.template_name,
        rt.version_number AS template_version_number,
        rt.movement_template_role,
        rt.selected_team_role_candidate,
        ds.uid AS submission_uid,
        ds.status AS submission_status,
        ds.assignment_uid,
        ds.team_uid AS submitting_team_uid,
        ds.team_code AS submitting_team_code,
        ds.org_unit_uid AS observed_store_org_unit_uid,
        ds.org_unit_code AS observed_store_org_unit_code,
        ds.org_unit_name AS observed_store_org_unit_name,
        ds.created_date AS submission_created_date,
        ds.last_modified_date AS submission_last_modified_date,
        ds.template_version_uid,
        ds.template_version_no
    FROM public.data_submission ds
    JOIN public.activity act
        ON act.uid = ds.activity_uid
    JOIN relevant_template rt
        ON rt.template_uid = ds.template_uid
    WHERE act.uid = 'JD0PHjVL1r5'
      AND COALESCE(ds.deleted, false) = false
      AND ds.deleted_at IS NULL
),
team_value AS (
    SELECT
        s.*,
        e.event_id,
        e.parent_event_id,
        e.event_type,
        e.created_at AS event_created_at,
        tf.canonical_element_id AS selected_team_canonical_element_id,
        tf.canonical_path AS selected_team_canonical_path,
        tf.safe_name AS selected_team_field_safe_name,
        tf.output_name AS selected_team_output_name,
        tc.tall_id AS selected_team_tall_id,
        tc.value_text AS selected_team_value_text,
        tc.value_ref_type AS selected_team_value_ref_type,
        tc.value_ref_uid AS selected_team_uid
    FROM active_submission s
    JOIN team_field tf
        ON tf.template_uid = s.template_uid
    JOIN public.tall_canonical tc
        ON tc.submission_uid = s.submission_uid
       AND tc.template_uid = s.template_uid
       AND tc.canonical_element_id = tf.canonical_element_id
    JOIN public.events e
        ON e.event_id = tc.instance_key
       AND e.submission_uid = tc.submission_uid
       AND e.activity_uid = tc.activity_uid
       AND e.template_uid = tc.template_uid
       AND e.deleted_at IS NULL
),
assignment_context AS (
    SELECT
        ass.uid AS assignment_uid,
        ass.org_unit_id AS assignment_target_org_unit_id,
        target_ou.uid AS assignment_target_org_unit_uid,
        target_ou.code AS assignment_target_org_unit_code,
        target_ou.name AS assignment_target_org_unit_name,
        target_ou.level AS assignment_target_org_unit_level,
        ass.forms AS assignment_forms,
        COALESCE(ass.deleted, false) AS assignment_deleted,
        ass.deleted_at AS assignment_deleted_at,
        NULLIF(ass.properties_map, '')::jsonb ->> 'wh_org_unit_uid'
            AS assignment_wh_org_unit_uid,
        NULLIF(ass.properties_map, '')::jsonb ->> 'wh_org_unit_name'
            AS assignment_wh_org_unit_name,
        NULLIF(ass.properties_map, '')::jsonb ->> 'party_type'
            AS assignment_party_type,
        NULLIF(ass.properties_map, '')::jsonb ->> 'team_type'
            AS assignment_team_type
    FROM public.assignment ass
    LEFT JOIN public.org_unit target_ou
        ON target_ou.id = ass.org_unit_id
),
submitting_team_context AS (
    SELECT
        t.id AS submitting_team_id,
        t.uid AS submitting_team_uid,
        t.code AS submitting_team_code,
        t.name AS submitting_team_name,
        COALESCE(t.disabled, false) AS submitting_team_disabled,
        t.form_permissions AS submitting_team_form_permissions,
        NULLIF(t.properties_map, '')::jsonb ->> 'wh_org_unit_uid'
            AS submitting_team_wh_org_unit_uid,
        NULLIF(t.properties_map, '')::jsonb ->> 'wh_org_unit_name'
            AS submitting_team_wh_org_unit_name,
        NULLIF(t.properties_map, '')::jsonb ->> 'team_type'
            AS submitting_team_type
    FROM public.team t
),
selected_team_context AS (
    SELECT
        t.id AS selected_team_id,
        t.uid AS selected_team_uid,
        t.code AS selected_team_code,
        t.name AS selected_team_name,
        COALESCE(t.disabled, false) AS selected_team_disabled,
        selected_activity.uid AS selected_team_activity_uid,
        selected_activity.code AS selected_team_activity_code,
        NULLIF(t.properties_map, '')::jsonb ->> 'managed_by_team_id'
            AS selected_team_managed_by_team_id_property
    FROM public.team t
    LEFT JOIN public.activity selected_activity
        ON selected_activity.id = t.activity_id
),
mu_org_units AS (
    SELECT DISTINCT
        g.properties_map::jsonb ->> 'ou_uid' AS org_unit_uid
    FROM public.org_unit_group g
    WHERE g.properties_map IS NOT NULL
      AND g.properties_map NOT IN ('', '{}')
      AND g.properties_map::jsonb ? 'ou_uid'
),
hf_bridge AS (
    SELECT DISTINCT
        source_identifier_value AS org_unit_uid
    FROM ref_core.identifier_bridge
    WHERE entity_type = 'health_facility'
      AND source_table = 'public.org_unit'
      AND source_identifier_type = 'org_unit_uid'
      AND quality_status IN ('valid', 'valid_with_warning')
),
enriched AS (
    SELECT
        tv.*,
        ac.assignment_target_org_unit_id,
        ac.assignment_target_org_unit_uid,
        ac.assignment_target_org_unit_code,
        ac.assignment_target_org_unit_name,
        ac.assignment_target_org_unit_level,
        ac.assignment_deleted,
        ac.assignment_deleted_at,
        ac.assignment_wh_org_unit_uid,
        ac.assignment_wh_org_unit_name,
        ac.assignment_party_type,
        ac.assignment_team_type,
        stc.submitting_team_id,
        stc.submitting_team_name,
        stc.submitting_team_disabled,
        stc.submitting_team_wh_org_unit_uid,
        stc.submitting_team_wh_org_unit_name,
        stc.submitting_team_type,
        sel.selected_team_id,
        sel.selected_team_code,
        sel.selected_team_name,
        sel.selected_team_disabled,
        sel.selected_team_activity_uid,
        sel.selected_team_activity_code,
        sel.selected_team_managed_by_team_id_property,
        EXISTS (
            SELECT 1
            FROM jsonb_array_elements(
                COALESCE(NULLIF(ac.assignment_forms, '')::jsonb, '[]'::jsonb)
            ) AS form_uid(value)
            WHERE form_uid.value #>> '{}' = tv.template_uid
        ) AS assignment_forms_include_template,
        EXISTS (
            SELECT 1
            FROM jsonb_array_elements(
                COALESCE(
                    NULLIF(stc.submitting_team_form_permissions, '')::jsonb,
                    '[]'::jsonb
                )
            ) AS fp(form_permission)
            WHERE fp.form_permission ->> 'form' = tv.template_uid
              AND COALESCE(fp.form_permission -> 'permissions', '[]'::jsonb)
                  ? 'ADD_SUBMISSIONS'
        ) AS submitting_team_can_add_template,
        EXISTS (
            SELECT 1
            FROM public.team_managed_teams tmt
            WHERE tmt.team_id = stc.submitting_team_id
              AND tmt.managed_team_id = sel.selected_team_id
        ) AS has_team_managed_team_link,
        EXISTS (
            SELECT 1
            FROM public.assignment selected_assignment
            WHERE selected_assignment.team_id = sel.selected_team_id
              AND selected_assignment.activity_id = tv.activity_id
              AND COALESCE(selected_assignment.deleted, false) = false
              AND selected_assignment.deleted_at IS NULL
        ) AS selected_team_has_active_assignment_same_activity,
        CASE
            WHEN mu.org_unit_uid IS NOT NULL THEN 'mu_group_match'
            WHEN tv.observed_store_org_unit_name ILIKE '%malaria%'
              OR tv.observed_store_org_unit_name LIKE '%ملاريا%'
                THEN 'name_suggests_mu_without_group'
            WHEN hf.org_unit_uid IS NOT NULL THEN 'health_facility_bridge'
            WHEN ac.assignment_target_org_unit_level <= 2
                THEN 'admin_level_org_unit'
            WHEN ac.assignment_target_org_unit_uid IS NOT NULL
                THEN 'other_platform_org_unit'
            ELSE 'unresolved_org_unit'
        END AS store_org_unit_class
    FROM team_value tv
    LEFT JOIN assignment_context ac
        ON ac.assignment_uid = tv.assignment_uid
    LEFT JOIN submitting_team_context stc
        ON stc.submitting_team_uid = tv.submitting_team_uid
    LEFT JOIN selected_team_context sel
        ON sel.selected_team_uid = tv.selected_team_uid
    LEFT JOIN mu_org_units mu
        ON mu.org_unit_uid = ac.assignment_target_org_unit_uid
    LEFT JOIN hf_bridge hf
        ON hf.org_unit_uid = ac.assignment_target_org_unit_uid
),
classified AS (
    SELECT
        e.*,
        CASE
            WHEN assignment_target_org_unit_uid IS NULL THEN 'unresolved'
            ELSE 'valid'
        END AS planned_store_context_status,
        CASE
            WHEN observed_store_org_unit_uid IS NULL THEN 'unresolved'
            WHEN observed_store_org_unit_uid = assignment_target_org_unit_uid
                THEN 'valid'
            ELSE 'valid_with_warning'
        END AS observed_store_context_status,
        CASE
            WHEN assignment_wh_org_unit_uid IS NULL THEN 'unresolved'
            WHEN assignment_wh_org_unit_uid = assignment_target_org_unit_uid
             AND assignment_wh_org_unit_uid = observed_store_org_unit_uid
                THEN 'valid'
            ELSE 'valid_with_warning'
        END AS assignment_property_context_status,
        CASE
            WHEN submitting_team_wh_org_unit_uid IS NULL THEN 'unresolved'
            WHEN submitting_team_wh_org_unit_uid = assignment_target_org_unit_uid
             AND submitting_team_wh_org_unit_uid = observed_store_org_unit_uid
                THEN 'valid'
            ELSE 'valid_with_warning'
        END AS submitting_team_property_context_status,
        CASE
            WHEN assignment_deleted OR assignment_deleted_at IS NOT NULL
                THEN 'valid_with_warning'
            WHEN NOT assignment_forms_include_template THEN 'unresolved'
            WHEN submitting_team_disabled THEN 'valid_with_warning'
            WHEN NOT submitting_team_can_add_template THEN 'unresolved'
            ELSE 'valid'
        END AS form_eligibility_status,
        CASE
            WHEN selected_team_uid IS NULL THEN 'unresolved'
            WHEN selected_team_id IS NULL THEN 'unresolved'
            WHEN selected_team_value_ref_type IS DISTINCT FROM 'Team'
                THEN 'unresolved'
            WHEN selected_team_disabled THEN 'valid_with_warning'
            ELSE 'valid'
        END AS selected_team_status,
        CASE
            WHEN selected_team_id IS NULL THEN 'unresolved'
            WHEN has_team_managed_team_link THEN 'valid'
            WHEN selected_team_managed_by_team_id_property = submitting_team_id
                THEN 'valid_with_warning'
            ELSE 'unresolved'
        END AS managed_team_relation_status,
        CASE
            WHEN selected_team_id IS NULL THEN 'unresolved'
            WHEN selected_team_has_active_assignment_same_activity THEN 'valid'
            ELSE 'valid_with_warning'
        END AS selected_team_assignment_status
    FROM enriched e
)
SELECT
    md5(
        'supply_campaign_team_movement:'
        || submission_uid || ':'
        || selected_team_canonical_element_id || ':'
        || event_id
    ) AS movement_authority_projection_key,
    'amdd_team_receipt_return_mvp'::text AS authority_slice,
    'domain_projection_candidate'::text AS surface_lane,
    'metadata+events+tall_canonical+submission'::text
        AS observed_source_authority,
    'assignment_target_org_unit'::text AS planned_store_source_authority,
    'data_submission.org_unit_uid'::text AS observed_store_source_authority,
    'amdd_properties_wh_org_unit_uid'::text
        AS corroborating_store_source_authority,
    'tall_canonical.value_ref_uid:Team'::text
        AS selected_team_source_authority,
    'public.team_managed_teams'::text AS managed_team_source_authority,
    activity_uid,
    activity_code,
    activity_name,
    activity_disabled,
    template_uid,
    template_code,
    template_name,
    template_version_uid,
    template_version_no,
    movement_template_role,
    selected_team_role_candidate,
    submission_uid,
    submission_status,
    submission_created_date,
    submission_last_modified_date,
    event_id,
    parent_event_id,
    event_type,
    event_created_at,
    assignment_uid,
    form_eligibility_status,
    submitting_team_uid,
    submitting_team_id,
    submitting_team_code,
    submitting_team_name,
    submitting_team_disabled,
    selected_team_canonical_element_id,
    selected_team_canonical_path,
    selected_team_field_safe_name,
    selected_team_output_name,
    selected_team_tall_id,
    selected_team_value_text,
    selected_team_value_ref_type,
    selected_team_uid,
    selected_team_id,
    selected_team_code,
    selected_team_name,
    selected_team_activity_uid,
    selected_team_activity_code,
    selected_team_status,
    managed_team_relation_status,
    selected_team_assignment_status,
    selected_team_managed_by_team_id_property,
    has_team_managed_team_link,
    selected_team_has_active_assignment_same_activity,
    assignment_target_org_unit_id,
    assignment_target_org_unit_uid,
    assignment_target_org_unit_code,
    assignment_target_org_unit_name,
    assignment_target_org_unit_level,
    store_org_unit_class,
    planned_store_context_status,
    observed_store_org_unit_uid,
    observed_store_org_unit_code,
    observed_store_org_unit_name,
    observed_store_context_status,
    assignment_wh_org_unit_uid,
    assignment_wh_org_unit_name,
    assignment_property_context_status,
    submitting_team_wh_org_unit_uid,
    submitting_team_wh_org_unit_name,
    submitting_team_property_context_status,
    assignment_party_type,
    assignment_team_type,
    submitting_team_type,
    CASE
        WHEN planned_store_context_status = 'unresolved'
          OR observed_store_context_status = 'unresolved'
          OR form_eligibility_status = 'unresolved'
          OR selected_team_status = 'unresolved'
          OR managed_team_relation_status = 'unresolved'
          OR selected_team_assignment_status = 'unresolved'
            THEN 'unresolved'
        WHEN observed_store_context_status <> 'valid'
          OR assignment_property_context_status <> 'valid'
          OR submitting_team_property_context_status <> 'valid'
          OR form_eligibility_status <> 'valid'
          OR selected_team_status <> 'valid'
          OR managed_team_relation_status <> 'valid'
          OR selected_team_assignment_status <> 'valid'
            THEN 'valid_with_warning'
        ELSE 'valid'
    END AS authority_status,
    now() AS projection_build_timestamp
FROM classified;

CREATE UNIQUE INDEX supply_campaign_team_move_auth_proj_key_idx
    ON supply_work.supply_campaign_team_movement_authority_projection (
        movement_authority_projection_key
    );

CREATE INDEX supply_campaign_team_move_auth_proj_status_idx
    ON supply_work.supply_campaign_team_movement_authority_projection (
        authority_slice,
        template_code,
        authority_status
    );

CREATE INDEX supply_campaign_team_move_auth_proj_submission_idx
    ON supply_work.supply_campaign_team_movement_authority_projection (
        submission_uid
    );

CREATE INDEX supply_campaign_team_move_auth_proj_store_idx
    ON supply_work.supply_campaign_team_movement_authority_projection (
        assignment_target_org_unit_uid,
        selected_team_uid
    );

COMMENT ON TABLE supply_work.supply_campaign_team_movement_authority_projection IS
    'AMDD-only MVP campaign team movement authority projection. One observed Team-reference row per active receipt/return submission; separates assignment target, observed submission org unit, AMDD property corroboration, selected Team, and managed-team relation. Not a ledger, balance, closeout, or campaign custody policy.';
