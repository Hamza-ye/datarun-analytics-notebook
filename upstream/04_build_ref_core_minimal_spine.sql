-- Build the first minimal ref_core spine as views.
--
-- This is intentionally generic. It exposes platform/source registries,
-- exact identifier bridges, assignment-scope relationships, and team-user
-- occupancy. Domain-specific supply, ICCM, stock, CHV, or MU rules stay in
-- their candidate work areas until explicitly promoted.

CREATE SCHEMA IF NOT EXISTS ref_core;

CREATE OR REPLACE VIEW ref_core.source_authority_registry AS
SELECT
    v.source_authority_key,
    v.domain_area,
    v.authority_slice,
    v.domain_question,
    v.layer_role,
    v.primary_source_tables,
    v.source_filter_policy,
    v.target_entity_type,
    v.relationship_type,
    v.observed_source_policy,
    v.quality_policy,
    v.implementation_status
FROM (
    VALUES
        (
            'supply_routine_receipt_scope',
            'supply',
            'routine_mu_hf_receipt',
            'Which HF targets are in scope for routine MU-to-HF receipt work?',
            'planned_scope',
            'public.assignment, public.team, public.data_template',
            'active assignment for activity OKP7MWeEEZe where assignment.forms and team.form_permissions allow template z0xxGWenaov',
            'health_facility',
            'assignment_scope',
            'observed stock movement values come from active public.events + public.tall_canonical under PLATFORM_CANONICAL_SOURCE_CONTRACT.md',
            'valid exact assignment scope; bridge warnings stay visible',
            'candidate'
        ),
        (
            'supply_routine_receipt_source_mu_context',
            'supply',
            'routine_mu_hf_receipt',
            'Which MU/source org unit context does the routine receipt team-position represent?',
            'responsibility_context',
            'public.team, junction_relations.junction_team_user, public.app_user, public.user_group_users, public.user_group, public.org_unit_group',
            'enabled team-position for activity OKP7MWeEEZe where team.form_permissions allow template z0xxGWenaov, linked through team_user/user_group membership to MU org-unit groups whose properties_map declares ou_uid',
            'platform_org_unit',
            'team_position_source_mu_context',
            'observed stock movement values come from active public.events + public.tall_canonical under PLATFORM_CANONICAL_SOURCE_CONTRACT.md',
            'valid only when the team-position resolves to exactly one MU org unit; missing and ambiguous cases stay visible',
            'candidate'
        ),
        (
            'supply_routine_receipt_target_mu_route_group',
            'supply',
            'routine_mu_hf_receipt',
            'Which MU org-unit group includes the routine receipt target HF for route warning context?',
            'route_group_context',
            'public.org_unit_group_members, public.org_unit_group, public.org_unit',
            'target org unit membership in MU org-unit groups whose properties_map declares ou_uid; this is HF-to-MU route/group evidence, not village/population catchment authority',
            'platform_org_unit',
            'target_org_unit_mu_route_group_context',
            'observed stock movement values come from active public.events + public.tall_canonical under PLATFORM_CANONICAL_SOURCE_CONTRACT.md',
            'valid per group membership row; consumers surface missing, multiple, same-MU, and cross-MU route context explicitly',
            'candidate'
        ),
        (
            'supply_hf_stocktake_reporting_scope',
            'supply',
            'hf_stocktake_reporting',
            'Which HF targets are expected to submit routine stocktake reports?',
            'target_list_membership',
            'public.assignment, public.team, public.data_template',
            'active assignment for activity c1bnCUk9Ywi where assignment.forms and team.form_permissions allow template eKCIxhng48k',
            'health_facility',
            'assignment_scope',
            'observed reporting participation comes from active root public.events + public.tall_canonical date evidence',
            'target list comes from assignment scope; observed rows never create denominator membership',
            'candidate'
        ),
        (
            'iccm_chv_catchment_scope',
            'iccm',
            'chv_catchment_scope',
            'Which catchments are active CHV team-positions assigned to work in?',
            'planned_scope',
            'public.assignment, public.team',
            'active assignment for CHV activity ukOZze4TzAU; team is CHV actor identity only in this activity context',
            'platform_org_unit',
            'assignment_scope',
            'direct CHV observed work comes from active public.events + public.tall_canonical under the canonical source contract',
            'catchment scope is context and does not define durable admin district',
            'candidate'
        ),
        (
            'iccm_tfc_chv_target_scope',
            'iccm',
            'tfc_chv_target',
            'Which CHV targets are in current TFC responsibility scope?',
            'planned_scope',
            'public.assignment, public.team, public.data_template',
            'active assignment for activity XOfojOXGhhn where assignment.forms and team.form_permissions allow template uTociSCWOiK',
            'chv',
            'assignment_scope',
            'TFC monthly observed participation comes from active public.events + public.tall_canonical; target CHV rows are not CHV actor observations',
            'target-only CHVs stay target-only until bridged to durable CHV identity',
            'candidate'
        ),
        (
            'iccm_chv_admin_district',
            'iccm',
            'chv_admin_district',
            'Which district is the durable admin district for a CHV identity?',
            'identity_profile',
            'iccm.chv_malaria_data, public.team, public.assignment',
            'legacy monthly district where present, otherwise reviewed CHV-code prefix policy; assignment and TFC target districts remain warning context',
            'admin_area',
            'admin_membership',
            'not an observed-work source',
            'do not replace admin authority with catchment or TFC target district by inference',
            'candidate'
        ),
        (
            'lsm_2026_field_live_scope',
            'lsm',
            'lsm_2026_field_scope',
            'Which field assignment targets are currently in scope for the July 2026 LSM activity?',
            'target_list_membership',
            'public.assignment, public.team, public.data_template',
            'current active assignment for activity GipTtuKF85W where assignment.forms and team.form_permissions allow template Eelt7ZePvz0',
            'platform_org_unit',
            'assignment_scope',
            'observed field work comes from active public.events + public.tall_canonical under PLATFORM_CANONICAL_SOURCE_CONTRACT.md',
            'current live list is change-visible context and does not rewrite the stable go-live denominator',
            'candidate'
        ),
        (
            'lsm_2026_field_go_live_scope',
            'lsm',
            'lsm_2026_field_scope',
            'Which field assignment targets formed the stable go-live denominator for the July 2026 LSM activity?',
            'target_list_membership_snapshot',
            'ref_core.target_list_snapshot_membership captured from public.assignment, public.team, public.data_template',
            'one-time capture of active assignment scope for activity GipTtuKF85W where assignment.forms and team.form_permissions allow template Eelt7ZePvz0',
            'platform_org_unit',
            'target_list_membership',
            'observed field work remains a separate numerator from active public.events + public.tall_canonical',
            'snapshot membership is insert-once and rebuild-stable; current additions and removals remain visible through the live list',
            'candidate'
        ),
        (
            'activity_template_operational_scope',
            'platform',
            'activity_template',
            'Which templates are operationally eligible for each DataRun activity?',
            'planned_scope',
            'public.project, public.activity, public.assignment, public.team, public.data_template, public.canonical_element',
            'activity/template scope from assignment.forms, team.form_permissions, and template metadata; template uid is the selector',
            'activity_template',
            'operational_scope',
            'observed submissions are downstream observed-work evidence; they do not define reference authority',
            'assignment/permission mismatches remain visible review statuses, not silent exclusions',
            'candidate'
        ),
        (
            'activity_semantic_role_scope',
            'platform',
            'activity_semantic',
            'Which declared domain work family does an activity belong to for a slice?',
            'semantic_role_registry',
            'public.project, public.activity, public.assignment',
            'declared work-family project uid plus explicit activity acceptance; activity dates and assignment counts are status/evidence',
            'activity',
            'semantic_role',
            'observed submissions are downstream observed-work evidence; they do not create domain-family authority',
            'accepted activity scopes need valid planned windows; unaccepted planned activities stay visible for review',
            'candidate'
        ),
        (
            'activity_template_semantic_role_scope',
            'platform',
            'activity_template_semantic',
            'Which declared semantic role does each activity/template play for a domain slice?',
            'template_role_registry',
            'public.data_template, public.assignment, public.team, public.canonical_element',
            'template semantic roles are declared rows over generic activity/template scope; template uid is the selector and code/name are labels',
            'activity_template',
            'semantic_role',
            'observed rows consume semantic role/status downstream after the template role is mapped; unknown planned templates remain unmapped rows',
            'unmapped templates and assignment/permission mismatches are visible review statuses, not silent exclusions',
            'candidate'
        )
) AS v(
    source_authority_key,
    domain_area,
    authority_slice,
    domain_question,
    layer_role,
    primary_source_tables,
    source_filter_policy,
    target_entity_type,
    relationship_type,
    observed_source_policy,
    quality_policy,
    implementation_status
);

COMMENT ON VIEW ref_core.source_authority_registry IS
    'Source-authority declarations stating which source answers a domain question; not observed rows or generated downstream outputs.';

CREATE OR REPLACE VIEW ref_core.activity AS
SELECT
    md5('public.activity:' || a.uid) AS activity_key,
    'public.activity'::text AS source_table,
    a.id AS source_id,
    a.uid AS activity_uid,
    a.code AS activity_code,
    a.name AS activity_name,
    COALESCE(a.disabled, false) AS disabled_flag,
    a.project_id,
    a.start_date,
    a.end_date,
    a.valid_from,
    a.valid_to,
    a.created_date,
    a.last_modified_date,
    CASE
        WHEN COALESCE(a.disabled, false) THEN 'inactive_disabled'
        ELSE 'active'
    END AS activity_status,
    CASE
        WHEN a.uid IS NULL THEN 'unresolved'
        WHEN COALESCE(a.disabled, false) THEN 'valid_with_warning'
        ELSE 'valid'
    END AS quality_status
FROM public.activity a;

COMMENT ON VIEW ref_core.activity IS
    'Conformed platform activity/workflow registry sourced from public.activity.';

CREATE OR REPLACE VIEW ref_core.app_user AS
SELECT
    md5('public.app_user:' || au.uid) AS app_user_key,
    'public.app_user'::text AS source_table,
    au.id AS source_id,
    au.uid AS app_user_uid,
    au.login AS app_user_login,
    au.email AS app_user_email,
    au.first_name,
    au.last_name,
    COALESCE(au.activated, false) AS activated_flag,
    au.created_date,
    au.last_modified_date,
    CASE
        WHEN COALESCE(au.activated, false) THEN 'active'
        ELSE 'inactive_or_unknown'
    END AS app_user_status,
    CASE
        WHEN au.uid IS NULL THEN 'unresolved'
        WHEN COALESCE(au.activated, false) THEN 'valid'
        ELSE 'valid_with_warning'
    END AS quality_status
FROM public.app_user au;

COMMENT ON VIEW ref_core.app_user IS
    'Conformed platform account registry sourced from public.app_user.';

CREATE OR REPLACE VIEW ref_core.team_position AS
SELECT
    md5('public.team:' || t.uid) AS team_position_key,
    'public.team'::text AS source_table,
    t.id AS source_id,
    t.uid AS team_uid,
    t.code AS team_code,
    t.name AS team_name,
    t.description,
    a.uid AS activity_uid,
    a.code AS activity_code,
    a.name AS activity_name,
    COALESCE(t.disabled, false) AS disabled_flag,
    COALESCE(NULLIF(t.form_permissions, '')::jsonb, '[]'::jsonb)
        AS form_permissions_json,
    t.created_date,
    t.last_modified_date,
    CASE
        WHEN COALESCE(t.disabled, false) THEN 'inactive_disabled'
        ELSE 'active'
    END AS team_position_status,
    CASE
        WHEN t.uid IS NULL THEN 'unresolved'
        WHEN COALESCE(t.disabled, false) THEN 'valid_with_warning'
        ELSE 'valid'
    END AS quality_status
FROM public.team t
LEFT JOIN public.activity a
    ON a.id = t.activity_id;

COMMENT ON VIEW ref_core.team_position IS
    'Operational persona/position registry. A team becomes a domain role only through declared relationships.';

CREATE OR REPLACE VIEW ref_core.team_user_occupancy AS
SELECT
    md5(
        'junction_relations.junction_team_user:' ||
        COALESCE(tu.team_id, '') || ':' ||
        COALESCE(tu.user_id, '')
    ) AS occupancy_key,
    'team_user_occupancy'::text AS relationship_type,
    'junction_relations.junction_team_user'::text AS source_table,
    tu.team_id AS source_team_id,
    tu.user_id AS source_user_id,
    t.uid AS team_uid,
    t.code AS team_code,
    t.name AS team_name,
    a.uid AS activity_uid,
    a.code AS activity_code,
    au.uid AS app_user_uid,
    au.login AS app_user_login,
    au.first_name AS app_user_first_name,
    au.last_name AS app_user_last_name,
    COALESCE(au.activated, false) AS app_user_activated_flag,
    CASE
        WHEN t.uid IS NULL OR au.uid IS NULL THEN 'unresolved'
        WHEN COALESCE(t.disabled, false) THEN 'valid_with_warning'
        WHEN NOT COALESCE(au.activated, false) THEN 'valid_with_warning'
        ELSE 'valid'
    END AS quality_status,
    CASE
        WHEN t.uid IS NULL THEN 'team_missing'
        WHEN au.uid IS NULL THEN 'app_user_missing'
        WHEN COALESCE(t.disabled, false) THEN 'team_disabled'
        WHEN NOT COALESCE(au.activated, false) THEN 'app_user_inactive_or_unknown'
        ELSE 'current_occupancy'
    END AS quality_reason
FROM junction_relations.junction_team_user tu
LEFT JOIN public.team t
    ON t.id = tu.team_id
LEFT JOIN public.activity a
    ON a.id = t.activity_id
LEFT JOIN public.app_user au
    ON au.id = tu.user_id;

COMMENT ON VIEW ref_core.team_user_occupancy IS
    'Team-position to app-user occupancy/enrichment. This is not a global responsibility shortcut.';

CREATE OR REPLACE VIEW ref_core.platform_org_unit AS
SELECT
    md5('public.org_unit:' || ou.uid) AS platform_org_unit_key,
    'public.org_unit'::text AS source_table,
    ou.id AS source_id,
    ou.uid AS org_unit_uid,
    ou.code AS org_unit_code,
    ou.name AS org_unit_name,
    ou.level AS org_unit_level,
    ou.path AS org_unit_path,
    parent.uid AS parent_org_unit_uid,
    parent.code AS parent_org_unit_code,
    parent.name AS parent_org_unit_name,
    parent.level AS parent_org_unit_level,
    ou.created_date,
    ou.last_modified_date,
    CASE
        WHEN ou.uid IS NULL THEN 'unresolved'
        ELSE 'valid'
    END AS quality_status
FROM public.org_unit ou
LEFT JOIN public.org_unit parent
    ON parent.id = ou.parent_id;

COMMENT ON VIEW ref_core.platform_org_unit IS
    'Platform org-unit registry without assigning one universal domain meaning to org_unit.';

CREATE OR REPLACE VIEW ref_core.admin_area AS
SELECT
    md5(
        'dims.district_codes_mapping:' ||
        COALESCE(NULLIF(dcm.district_code_nmcp, ''), '') || ':' ||
        COALESCE(NULLIF(dcm.org_unit_uid, ''), '') || ':' ||
        COALESCE(NULLIF(dcm.district_name_en, ''), '')
    ) AS admin_area_key,
    'district'::text AS admin_area_level,
    'dims.district_codes_mapping'::text AS source_table,
    dcm.gov_code,
    dcm.gov_name_en,
    dcm.gov_name_ar,
    dcm.district_code_nmcp,
    dcm.district_code_old_hfs_ids,
    dcm.district_code_wmr,
    dcm.district_code_nmcp_gis_hafed,
    dcm.district_code_heram_who_,
    dcm.district_code_ocha,
    dcm.district_name_en,
    dcm.district_name_ar,
    dcm.org_unit_uid AS platform_org_unit_uid,
    dcm.org_unit_id AS platform_org_unit_id,
    CASE
        WHEN NULLIF(dcm.district_code_nmcp, '') IS NULL THEN 'unresolved'
        ELSE 'valid'
    END AS quality_status
FROM dims.district_codes_mapping dcm;

COMMENT ON VIEW ref_core.admin_area IS
    'District/admin code mapping registry sourced from dims.district_codes_mapping.';

CREATE OR REPLACE VIEW ref_core.health_facility AS
WITH ranked AS (
    SELECT
        hf.*,
        count(*) OVER (PARTITION BY hf.hf_code::text) AS source_row_count,
        row_number() OVER (
            PARTITION BY hf.hf_code::text
            ORDER BY hf.created_at DESC NULLS LAST, hf.hf_id
        ) AS source_rank
    FROM dims.dim_health_facilities hf
    WHERE NULLIF(hf.hf_code::text, '') IS NOT NULL
)
SELECT
    md5('dims.dim_health_facilities:' || r.hf_code::text) AS health_facility_key,
    'dims.dim_health_facilities'::text AS source_table,
    r.hf_id AS source_hf_id,
    r.hf_code::text AS hf_code,
    r.hf_name,
    r.hf_type,
    r.hf_owner,
    r.managing_program,
    r.gov_id,
    r.gov_en,
    r.district_code,
    r.district_en,
    r.longitude,
    r.latitude,
    r.elevation,
    r.hf_code_eidews,
    r.hf_name_eidews,
    r.hf_code_mapped,
    r.hf_name_mapped,
    r.created_at,
    r.source_row_count,
    CASE
        WHEN r.source_row_count > 1 THEN 'valid_with_warning'
        ELSE 'valid'
    END AS quality_status,
    CASE
        WHEN r.source_row_count > 1 THEN 'duplicate_hf_code_in_source'
        ELSE 'unique_hf_code_in_source'
    END AS quality_reason
FROM ranked r
WHERE r.source_rank = 1;

COMMENT ON VIEW ref_core.health_facility IS
    'Conformed health-facility registry candidate sourced from dims.dim_health_facilities by hf_code.';

DO $$
DECLARE
    target_list_relkind "char";
BEGIN
    SELECT c.relkind
    INTO target_list_relkind
    FROM pg_class c
    JOIN pg_namespace n
        ON n.oid = c.relnamespace
    WHERE n.nspname = 'ref_core'
      AND c.relname = 'target_list';

    IF target_list_relkind = 'v' THEN
        EXECUTE 'DROP VIEW ref_core.target_list';
    ELSIF target_list_relkind = 'm' THEN
        EXECUTE 'DROP MATERIALIZED VIEW ref_core.target_list';
    ELSIF target_list_relkind IS NOT NULL THEN
        RAISE EXCEPTION 'ref_core.target_list exists with unsupported relkind %',
            target_list_relkind;
    END IF;
END $$;

DROP VIEW IF EXISTS ref_core.identifier_bridge;

CREATE OR REPLACE VIEW ref_core.identifier_bridge AS
SELECT
    md5('bridge:health_facility:self_hf_code:' || hf.hf_code) AS bridge_key,
    'identity'::text AS bridge_domain,
    'health_facility'::text AS entity_type,
    hf.health_facility_key AS bridged_entity_key,
    'dims'::text AS source_system,
    'dims.dim_health_facilities'::text AS source_table,
    'hf_code'::text AS source_identifier_type,
    hf.hf_code AS source_identifier_value,
    hf.hf_code AS source_code,
    hf.hf_name AS source_name,
    'self_hf_code'::text AS match_method,
    1.00::numeric AS match_confidence,
    NULL::timestamp without time zone AS valid_from,
    NULL::timestamp without time zone AS valid_to,
    true AS current_flag,
    'dims.dim_health_facilities'::text AS source_authority,
    hf.quality_status,
    hf.quality_reason AS notes
FROM ref_core.health_facility hf

UNION ALL

SELECT
    md5('bridge:platform_org_unit:health_facility:' || ou.org_unit_uid)
        AS bridge_key,
    'identity'::text AS bridge_domain,
    'health_facility'::text AS entity_type,
    hf.health_facility_key AS bridged_entity_key,
    'datarun_public'::text AS source_system,
    'public.org_unit'::text AS source_table,
    'org_unit_uid'::text AS source_identifier_type,
    ou.org_unit_uid AS source_identifier_value,
    ou.org_unit_code AS source_code,
    ou.org_unit_name AS source_name,
    'platform_org_unit_code_to_hf_code'::text AS match_method,
    1.00::numeric AS match_confidence,
    NULL::timestamp without time zone AS valid_from,
    NULL::timestamp without time zone AS valid_to,
    true AS current_flag,
    'dims.dim_health_facilities.hf_code'::text AS source_authority,
    CASE
        WHEN hf.quality_status = 'valid' THEN 'valid'
        ELSE 'valid_with_warning'
    END AS quality_status,
    CASE
        WHEN hf.quality_status = 'valid' THEN 'exact_code_match'
        ELSE 'exact_code_match_with_facility_source_warning'
    END AS notes
FROM ref_core.platform_org_unit ou
JOIN ref_core.health_facility hf
    ON hf.hf_code = ou.org_unit_code::text

UNION ALL

SELECT
    md5(
        'bridge:admin_area:self_nmcp_district_code:' ||
        COALESCE(aa.district_code_nmcp, aa.admin_area_key)
    ) AS bridge_key,
    'identity'::text AS bridge_domain,
    'admin_area'::text AS entity_type,
    aa.admin_area_key AS bridged_entity_key,
    'dims'::text AS source_system,
    'dims.district_codes_mapping'::text AS source_table,
    'district_code_nmcp'::text AS source_identifier_type,
    aa.district_code_nmcp AS source_identifier_value,
    aa.district_code_nmcp AS source_code,
    aa.district_name_en AS source_name,
    'self_nmcp_district_code'::text AS match_method,
    1.00::numeric AS match_confidence,
    NULL::timestamp without time zone AS valid_from,
    NULL::timestamp without time zone AS valid_to,
    true AS current_flag,
    'dims.district_codes_mapping'::text AS source_authority,
    aa.quality_status,
    'district mapping source row'::text AS notes
FROM ref_core.admin_area aa
WHERE aa.district_code_nmcp IS NOT NULL

UNION ALL

SELECT
    md5('bridge:platform_org_unit:admin_area:' || aa.platform_org_unit_uid)
        AS bridge_key,
    'identity'::text AS bridge_domain,
    'admin_area'::text AS entity_type,
    aa.admin_area_key AS bridged_entity_key,
    'datarun_public'::text AS source_system,
    'public.org_unit'::text AS source_table,
    'org_unit_uid'::text AS source_identifier_type,
    aa.platform_org_unit_uid AS source_identifier_value,
    pou.org_unit_code AS source_code,
    pou.org_unit_name AS source_name,
    'district_mapping_org_unit_uid'::text AS match_method,
    1.00::numeric AS match_confidence,
    NULL::timestamp without time zone AS valid_from,
    NULL::timestamp without time zone AS valid_to,
    true AS current_flag,
    'dims.district_codes_mapping.org_unit_uid'::text AS source_authority,
    CASE
        WHEN pou.org_unit_uid IS NULL THEN 'unresolved'
        WHEN aa.quality_status = 'valid' THEN 'valid'
        ELSE 'valid_with_warning'
    END AS quality_status,
    CASE
        WHEN pou.org_unit_uid IS NULL THEN 'mapped_platform_org_unit_missing'
        ELSE 'mapped_platform_org_unit_uid'
    END AS notes
FROM ref_core.admin_area aa
LEFT JOIN ref_core.platform_org_unit pou
    ON pou.org_unit_uid = aa.platform_org_unit_uid
WHERE aa.platform_org_unit_uid IS NOT NULL;

COMMENT ON VIEW ref_core.identifier_bridge IS
    'Generic identifier bridge with exact reviewed source mappings only; unresolved or manual domain bridges stay outside until reviewed.';

CREATE OR REPLACE VIEW ref_core.relationship AS
SELECT
    md5('relationship:assignment_scope:' || ass.uid) AS relationship_key,
    'assignment_scope'::text AS relationship_type,
    'team_position'::text AS left_entity_type,
    t.uid AS left_entity_key,
    'platform_org_unit'::text AS right_entity_type,
    ou.uid AS right_entity_key,
    a.uid AS activity_uid,
    NULL::text AS template_uid,
    'public.assignment'::text AS source_authority,
    'public.assignment'::text AS source_table,
    ass.uid AS source_key,
    ass.code AS source_code,
    ass.name AS source_name,
    ass.uid AS assignment_uid,
    ass.status AS assignment_status,
    COALESCE(NULLIF(ass.forms, '')::jsonb, '[]'::jsonb) AS assignment_forms_json,
    COALESCE(NULLIF(t.form_permissions, '')::jsonb, '[]'::jsonb)
        AS team_form_permissions_json,
    t.uid AS team_uid,
    t.code AS team_code,
    ou.uid AS target_org_unit_uid,
    ou.code AS target_org_unit_code,
    ou.name AS target_org_unit_name,
    ou.level AS target_org_unit_level,
    ass.created_date AS valid_from,
    NULL::timestamp without time zone AS valid_to,
    NOT COALESCE(ass.deleted, false)
      AND ass.deleted_at IS NULL
      AND NOT COALESCE(t.disabled, false) AS current_flag,
    CASE
        WHEN COALESCE(ass.deleted, false) OR ass.deleted_at IS NOT NULL
            THEN 'inactive_deleted_assignment'
        WHEN COALESCE(t.disabled, false)
            THEN 'inactive_disabled_team'
        ELSE 'active'
    END AS relationship_status,
    CASE
        WHEN ass.uid IS NULL OR t.uid IS NULL OR ou.uid IS NULL THEN 'unresolved'
        WHEN COALESCE(ass.deleted, false)
          OR ass.deleted_at IS NOT NULL
          OR COALESCE(t.disabled, false)
            THEN 'valid_with_warning'
        ELSE 'valid'
    END AS quality_status,
    false AS is_primary,
    NULL::numeric AS weight,
    'raw platform assignment scope; domain semantics require a source-authority declaration'
        AS notes
FROM public.assignment ass
LEFT JOIN public.activity a
    ON a.id = ass.activity_id
LEFT JOIN public.team t
    ON t.id = ass.team_id
LEFT JOIN public.org_unit ou
    ON ou.id = ass.org_unit_id

UNION ALL

SELECT
    tuo.occupancy_key AS relationship_key,
    'team_user_occupancy'::text AS relationship_type,
    'team_position'::text AS left_entity_type,
    tuo.team_uid AS left_entity_key,
    'app_user'::text AS right_entity_type,
    tuo.app_user_uid AS right_entity_key,
    tuo.activity_uid,
    NULL::text AS template_uid,
    'junction_relations.junction_team_user'::text AS source_authority,
    'junction_relations.junction_team_user'::text AS source_table,
    tuo.occupancy_key AS source_key,
    tuo.team_code AS source_code,
    tuo.team_name AS source_name,
    NULL::text AS assignment_uid,
    NULL::text AS assignment_status,
    NULL::jsonb AS assignment_forms_json,
    NULL::jsonb AS team_form_permissions_json,
    tuo.team_uid,
    tuo.team_code,
    NULL::text AS target_org_unit_uid,
    NULL::text AS target_org_unit_code,
    NULL::text AS target_org_unit_name,
    NULL::bigint AS target_org_unit_level,
    NULL::timestamp without time zone AS valid_from,
    NULL::timestamp without time zone AS valid_to,
    tuo.quality_status <> 'unresolved' AS current_flag,
    'current'::text AS relationship_status,
    tuo.quality_status,
    false AS is_primary,
    NULL::numeric AS weight,
    tuo.quality_reason AS notes
FROM ref_core.team_user_occupancy tuo

UNION ALL

SELECT
    rm.relationship_key,
    rm.relationship_type,
    rm.left_entity_type,
    rm.left_entity_key,
    rm.right_entity_type,
    rm.right_entity_key,
    rm.activity_uid,
    rm.template_uid,
    rm.source_authority,
    rm.source_table,
    rm.source_key,
    rm.source_code,
    rm.source_name,
    rm.assignment_uid,
    rm.assignment_status,
    rm.assignment_forms_json,
    rm.team_form_permissions_json,
    rm.team_uid,
    rm.team_code,
    rm.target_org_unit_uid,
    rm.target_org_unit_code,
    rm.target_org_unit_name,
    rm.target_org_unit_level,
    rm.valid_from,
    rm.valid_to,
    rm.current_flag,
    rm.relationship_status,
    rm.quality_status,
    rm.is_primary,
    rm.weight,
    rm.notes
FROM (
    WITH routine_scope AS (
        SELECT
            a.id AS activity_id,
            a.uid AS activity_uid,
            dt.uid AS template_uid
        FROM public.activity a
        JOIN public.data_template dt
            ON dt.uid = 'z0xxGWenaov'
        WHERE a.uid = 'OKP7MWeEEZe'
          AND NOT COALESCE(a.disabled, false)
          AND NOT COALESCE(dt.deleted, false)
    ),
    mu_org_unit_group AS (
        SELECT
            g.id AS org_unit_group_id,
            g.uid AS org_unit_group_uid,
            g.code AS org_unit_group_code,
            g.name AS org_unit_group_name,
            g.properties_map::jsonb ->> 'ou_uid' AS mu_org_unit_uid,
            g.properties_map::jsonb ->> 'ou_code' AS mu_org_unit_code,
            regexp_replace(
                lower(g.code),
                '^(oug_mu_)|(_staff$)|(_unit$)|[^a-z0-9]+',
                '',
                'g'
            ) AS norm_code,
            regexp_replace(
                lower(g.name),
                '(malaria|unit|staff|[^a-z0-9]+)',
                '',
                'g'
            ) AS norm_name
        FROM public.org_unit_group g
        WHERE g.code LIKE 'oug_mu_%'
          AND g.properties_map IS NOT NULL
          AND g.properties_map <> '{}'
    ),
    mu_org_unit AS (
        SELECT
            mog.*,
            ou.name AS mu_org_unit_name,
            ou.level AS mu_org_unit_level
        FROM mu_org_unit_group mog
        LEFT JOIN public.org_unit ou
            ON ou.uid = mog.mu_org_unit_uid
    ),
    mu_user_group_candidates AS (
        SELECT
            ug.id AS user_group_id,
            ug.uid AS user_group_uid,
            ug.code AS user_group_code,
            ug.name AS user_group_name,
            mou.org_unit_group_uid,
            mou.org_unit_group_code,
            mou.org_unit_group_name,
            mou.mu_org_unit_uid,
            mou.mu_org_unit_code,
            mou.mu_org_unit_name,
            mou.mu_org_unit_level,
            CASE
                WHEN regexp_replace(
                        lower(ug.code),
                        '^(ug_mu_)|(_staff$)|(_unit$)|[^a-z0-9]+',
                        '',
                        'g'
                     ) = mou.norm_code THEN 'user_group_code_norm'
                WHEN regexp_replace(
                        lower(ug.name),
                        '(malaria|unit|staff|[^a-z0-9]+)',
                        '',
                        'g'
                     ) = mou.norm_name THEN 'user_group_name_norm'
            END AS user_group_mu_match_method,
            row_number() OVER (
                PARTITION BY ug.uid
                ORDER BY
                    CASE
                        WHEN regexp_replace(
                                lower(ug.code),
                                '^(ug_mu_)|(_staff$)|(_unit$)|[^a-z0-9]+',
                                '',
                                'g'
                             ) = mou.norm_code THEN 1
                        ELSE 2
                    END,
                    mou.org_unit_group_code
            ) AS match_rank
        FROM public.user_group ug
        LEFT JOIN mu_org_unit mou
            ON regexp_replace(
                   lower(ug.code),
                   '^(ug_mu_)|(_staff$)|(_unit$)|[^a-z0-9]+',
                   '',
                   'g'
               ) = mou.norm_code
            OR regexp_replace(
                   lower(ug.name),
                   '(malaria|unit|staff|[^a-z0-9]+)',
                   '',
                   'g'
               ) = mou.norm_name
        WHERE ug.code LIKE 'ug_mu_%'
    ),
    mu_user_group AS (
        SELECT *
        FROM mu_user_group_candidates
        WHERE match_rank = 1
    ),
    routine_team_users AS (
        SELECT
            t.id AS team_id,
            t.uid AS team_uid,
            t.code AS team_code,
            t.name AS team_name,
            au.uid AS app_user_uid,
            au.login AS app_user_login,
            mug.user_group_uid,
            mug.user_group_code,
            mug.user_group_name,
            mug.org_unit_group_uid,
            mug.org_unit_group_code,
            mug.org_unit_group_name,
            mug.mu_org_unit_uid,
            mug.mu_org_unit_code,
            mug.mu_org_unit_name,
            mug.mu_org_unit_level,
            mug.user_group_mu_match_method
        FROM routine_scope rs
        JOIN public.team t
            ON t.activity_id = rs.activity_id
           AND NOT COALESCE(t.disabled, false)
        LEFT JOIN junction_relations.junction_team_user tu
            ON tu.team_id = t.id
        LEFT JOIN public.app_user au
            ON au.id = tu.user_id
        LEFT JOIN public.user_group_users ugu
            ON ugu.user_id = au.id
        LEFT JOIN mu_user_group mug
            ON mug.user_group_id = ugu.user_group_id
    ),
    team_mu_evidence AS (
        SELECT
            team_uid,
            team_code,
            team_name,
            count(DISTINCT app_user_uid)
                FILTER (WHERE app_user_uid IS NOT NULL) AS team_user_count,
            count(DISTINCT user_group_uid)
                FILTER (WHERE user_group_uid IS NOT NULL)
                AS mu_user_group_count,
            count(DISTINCT mu_org_unit_uid)
                FILTER (WHERE mu_org_unit_uid IS NOT NULL)
                AS mu_org_unit_count,
            min(user_group_code) FILTER (WHERE user_group_code IS NOT NULL)
                AS mu_user_group_code,
            min(user_group_name) FILTER (WHERE user_group_name IS NOT NULL)
                AS mu_user_group_name,
            min(org_unit_group_code)
                FILTER (WHERE org_unit_group_code IS NOT NULL)
                AS mu_org_unit_group_code,
            min(org_unit_group_name)
                FILTER (WHERE org_unit_group_name IS NOT NULL)
                AS mu_org_unit_group_name,
            min(mu_org_unit_uid) FILTER (WHERE mu_org_unit_uid IS NOT NULL)
                AS mu_org_unit_uid,
            min(mu_org_unit_code) FILTER (WHERE mu_org_unit_code IS NOT NULL)
                AS mu_org_unit_code,
            min(mu_org_unit_name) FILTER (WHERE mu_org_unit_name IS NOT NULL)
                AS mu_org_unit_name,
            min(mu_org_unit_level) FILTER (WHERE mu_org_unit_level IS NOT NULL)
                AS mu_org_unit_level,
            min(user_group_mu_match_method)
                FILTER (WHERE user_group_mu_match_method IS NOT NULL)
                AS mu_context_match_method
        FROM routine_team_users
        GROUP BY team_uid, team_code, team_name
    )
    SELECT
        md5(
            'relationship:supply_routine_receipt_source_mu_context:' || t.uid
        ) AS relationship_key,
        'team_position_source_mu_context'::text AS relationship_type,
        'team_position'::text AS left_entity_type,
        t.uid AS left_entity_key,
        'platform_org_unit'::text AS right_entity_type,
        tme.mu_org_unit_uid AS right_entity_key,
        rs.activity_uid,
        rs.template_uid,
        'supply_routine_receipt_source_mu_context'::text
            AS source_authority,
        'junction_relations.junction_team_user:user_group_users:user_group:org_unit_group'::text
            AS source_table,
        t.uid AS source_key,
        t.code AS source_code,
        t.name AS source_name,
        NULL::text AS assignment_uid,
        NULL::text AS assignment_status,
        NULL::jsonb AS assignment_forms_json,
        COALESCE(NULLIF(t.form_permissions, '')::jsonb, '[]'::jsonb)
            AS team_form_permissions_json,
        t.uid AS team_uid,
        t.code AS team_code,
        tme.mu_org_unit_uid AS target_org_unit_uid,
        tme.mu_org_unit_code AS target_org_unit_code,
        tme.mu_org_unit_name AS target_org_unit_name,
        tme.mu_org_unit_level AS target_org_unit_level,
        t.created_date AS valid_from,
        NULL::timestamp without time zone AS valid_to,
        true AS current_flag,
        'active'::text AS relationship_status,
        CASE
            WHEN COALESCE(tme.team_user_count, 0) = 0 THEN 'unresolved'
            WHEN COALESCE(tme.mu_user_group_count, 0) = 0 THEN 'unresolved'
            WHEN tme.mu_org_unit_count = 1 THEN 'valid'
            ELSE 'ambiguous'
        END AS quality_status,
        true AS is_primary,
        NULL::numeric AS weight,
        CASE
            WHEN COALESCE(tme.team_user_count, 0) = 0 THEN 'no_team_user'
            WHEN COALESCE(tme.mu_user_group_count, 0) = 0
                THEN 'no_mu_user_group'
            WHEN tme.mu_org_unit_count = 1
                THEN COALESCE(tme.mu_context_match_method, 'resolved')
            ELSE 'multiple_mu_org_units'
        END AS notes
    FROM routine_scope rs
    JOIN public.team t
        ON t.activity_id = rs.activity_id
       AND NOT COALESCE(t.disabled, false)
       AND EXISTS (
           SELECT 1
           FROM jsonb_array_elements(
               COALESCE(NULLIF(t.form_permissions, '')::jsonb, '[]'::jsonb)
           ) AS fp(form_permission)
           WHERE fp.form_permission ->> 'form' = rs.template_uid
             AND COALESCE(fp.form_permission -> 'permissions', '[]'::jsonb)
                 ? 'ADD_SUBMISSIONS'
       )
    LEFT JOIN team_mu_evidence tme
        ON tme.team_uid = t.uid
) rm

UNION ALL

SELECT
    rg.relationship_key,
    rg.relationship_type,
    rg.left_entity_type,
    rg.left_entity_key,
    rg.right_entity_type,
    rg.right_entity_key,
    rg.activity_uid,
    rg.template_uid,
    rg.source_authority,
    rg.source_table,
    rg.source_key,
    rg.source_code,
    rg.source_name,
    rg.assignment_uid,
    rg.assignment_status,
    rg.assignment_forms_json,
    rg.team_form_permissions_json,
    rg.team_uid,
    rg.team_code,
    rg.target_org_unit_uid,
    rg.target_org_unit_code,
    rg.target_org_unit_name,
    rg.target_org_unit_level,
    rg.valid_from,
    rg.valid_to,
    rg.current_flag,
    rg.relationship_status,
    rg.quality_status,
    rg.is_primary,
    rg.weight,
    rg.notes
FROM (
    WITH routine_scope AS (
        SELECT
            a.uid AS activity_uid,
            dt.uid AS template_uid
        FROM public.activity a
        JOIN public.data_template dt
            ON dt.uid = 'z0xxGWenaov'
        WHERE a.uid = 'OKP7MWeEEZe'
          AND NOT COALESCE(a.disabled, false)
          AND NOT COALESCE(dt.deleted, false)
    ),
    mu_org_unit_group AS (
        SELECT
            g.id AS org_unit_group_id,
            g.uid AS org_unit_group_uid,
            g.code AS org_unit_group_code,
            g.name AS org_unit_group_name,
            g.properties_map::jsonb ->> 'ou_uid' AS mu_org_unit_uid,
            g.properties_map::jsonb ->> 'ou_code' AS mu_org_unit_code,
            regexp_replace(
                lower(g.code),
                '^(oug_mu_)|(_staff$)|(_unit$)|[^a-z0-9]+',
                '',
                'g'
            ) AS norm_code,
            regexp_replace(
                lower(g.name),
                '(malaria|unit|staff|[^a-z0-9]+)',
                '',
                'g'
            ) AS norm_name
        FROM public.org_unit_group g
        WHERE g.code LIKE 'oug_mu_%'
          AND g.properties_map IS NOT NULL
          AND g.properties_map <> '{}'
    ),
    mu_org_unit AS (
        SELECT
            mog.*,
            ou.name AS mu_org_unit_name,
            ou.level AS mu_org_unit_level
        FROM mu_org_unit_group mog
        LEFT JOIN public.org_unit ou
            ON ou.uid = mog.mu_org_unit_uid
    )
    SELECT
        md5(
            'relationship:supply_routine_receipt_target_mu_route_group:' ||
            COALESCE(target_ou.uid, gm.org_unit_id::text, '') || ':' ||
            COALESCE(mou.org_unit_group_uid, gm.group_id::text, '')
        ) AS relationship_key,
        'target_org_unit_mu_route_group_context'::text AS relationship_type,
        'platform_org_unit'::text AS left_entity_type,
        target_ou.uid AS left_entity_key,
        'platform_org_unit'::text AS right_entity_type,
        mou.mu_org_unit_uid AS right_entity_key,
        rs.activity_uid,
        rs.template_uid,
        'supply_routine_receipt_target_mu_route_group'::text
            AS source_authority,
        'public.org_unit_group_members:org_unit_group.properties_map'::text
            AS source_table,
        COALESCE(target_ou.uid, gm.org_unit_id::text, '') || ':' ||
            COALESCE(mou.org_unit_group_uid, gm.group_id::text, '')
            AS source_key,
        mou.org_unit_group_code AS source_code,
        mou.org_unit_group_name AS source_name,
        NULL::text AS assignment_uid,
        NULL::text AS assignment_status,
        NULL::jsonb AS assignment_forms_json,
        NULL::jsonb AS team_form_permissions_json,
        NULL::text AS team_uid,
        NULL::text AS team_code,
        mou.mu_org_unit_uid AS target_org_unit_uid,
        mou.mu_org_unit_code AS target_org_unit_code,
        mou.mu_org_unit_name AS target_org_unit_name,
        mou.mu_org_unit_level AS target_org_unit_level,
        NULL::timestamp without time zone AS valid_from,
        NULL::timestamp without time zone AS valid_to,
        target_ou.uid IS NOT NULL
          AND mou.mu_org_unit_uid IS NOT NULL AS current_flag,
        'active'::text AS relationship_status,
        CASE
            WHEN target_ou.uid IS NULL OR mou.mu_org_unit_uid IS NULL
                THEN 'unresolved'
            ELSE 'valid'
        END AS quality_status,
        false AS is_primary,
        NULL::numeric AS weight,
        'mu_route_group_membership'::text AS notes
    FROM routine_scope rs
    JOIN public.org_unit_group_members gm
        ON true
    JOIN mu_org_unit mou
        ON mou.org_unit_group_id = gm.group_id
    LEFT JOIN public.org_unit target_ou
        ON target_ou.id = gm.org_unit_id
) rg;

COMMENT ON VIEW ref_core.relationship IS
    'Generic relationship registry with assignment_scope, team_user_occupancy, and declared source-context rows.';

CREATE TABLE IF NOT EXISTS ref_core.target_list_snapshot_membership (
    target_list_snapshot_membership_key text PRIMARY KEY,
    snapshot_name text NOT NULL,
    target_list_name text NOT NULL,
    source_authority_key text NOT NULL,
    snapshot_effective_at timestamp without time zone NOT NULL,
    snapshot_captured_at timestamp with time zone NOT NULL,
    activity_uid text NOT NULL,
    template_uid text NOT NULL,
    source_relationship_key text NOT NULL,
    source_relationship_type text NOT NULL,
    assignment_uid text,
    assignment_status text,
    team_uid text,
    team_code text,
    target_org_unit_uid text,
    target_org_unit_code text,
    target_org_unit_name text,
    target_org_unit_level bigint,
    source_authority text NOT NULL,
    source_table text NOT NULL,
    source_key text NOT NULL,
    source_valid_from timestamp without time zone,
    source_valid_to timestamp without time zone,
    source_current_flag_at_capture boolean NOT NULL,
    membership_status_at_capture text NOT NULL,
    quality_status_at_capture text NOT NULL,
    quality_reason text NOT NULL,
    UNIQUE (snapshot_name, source_relationship_key)
);

COMMENT ON TABLE ref_core.target_list_snapshot_membership IS
    'Insert-once named target-list membership snapshots captured from declared reference relationships; current target lists remain separate.';

CREATE INDEX IF NOT EXISTS ref_core_target_list_snapshot_authority_idx
    ON ref_core.target_list_snapshot_membership (source_authority_key);

CREATE INDEX IF NOT EXISTS ref_core_target_list_snapshot_activity_template_idx
    ON ref_core.target_list_snapshot_membership (activity_uid, template_uid);

CREATE INDEX IF NOT EXISTS ref_core_target_list_snapshot_target_idx
    ON ref_core.target_list_snapshot_membership (target_org_unit_uid);

INSERT INTO ref_core.target_list_snapshot_membership (
    target_list_snapshot_membership_key,
    snapshot_name,
    target_list_name,
    source_authority_key,
    snapshot_effective_at,
    snapshot_captured_at,
    activity_uid,
    template_uid,
    source_relationship_key,
    source_relationship_type,
    assignment_uid,
    assignment_status,
    team_uid,
    team_code,
    target_org_unit_uid,
    target_org_unit_code,
    target_org_unit_name,
    target_org_unit_level,
    source_authority,
    source_table,
    source_key,
    source_valid_from,
    source_valid_to,
    source_current_flag_at_capture,
    membership_status_at_capture,
    quality_status_at_capture,
    quality_reason
)
SELECT
    md5(
        'target_list_snapshot:lsm_2026_field_go_live:' ||
        relationship.relationship_key
    ),
    'lsm_2026_field_go_live',
    'lsm_2026_field_go_live_target',
    'lsm_2026_field_go_live_scope',
    activity.start_date,
    statement_timestamp(),
    relationship.activity_uid,
    'Eelt7ZePvz0',
    relationship.relationship_key,
    relationship.relationship_type,
    relationship.assignment_uid,
    relationship.assignment_status,
    relationship.team_uid,
    relationship.team_code,
    relationship.target_org_unit_uid,
    relationship.target_org_unit_code,
    relationship.target_org_unit_name,
    relationship.target_org_unit_level,
    relationship.source_authority,
    relationship.source_table,
    relationship.source_key,
    relationship.valid_from,
    relationship.valid_to,
    relationship.current_flag,
    relationship.relationship_status,
    relationship.quality_status,
    'captured_from_current_assignment_scope_before_lsm_go_live'
FROM ref_core.relationship relationship
JOIN public.activity activity
    ON activity.uid = relationship.activity_uid
WHERE relationship.relationship_type = 'assignment_scope'
  AND relationship.current_flag
  AND relationship.activity_uid = 'GipTtuKF85W'
  AND COALESCE(relationship.assignment_forms_json, '[]'::jsonb)
      ? 'Eelt7ZePvz0'
  AND EXISTS (
      SELECT 1
      FROM jsonb_array_elements(
          COALESCE(
              relationship.team_form_permissions_json,
              '[]'::jsonb
          )
      ) AS fp(form_permission)
      WHERE fp.form_permission ->> 'form' = 'Eelt7ZePvz0'
        AND COALESCE(
                fp.form_permission -> 'permissions',
                '[]'::jsonb
            ) ? 'ADD_SUBMISSIONS'
  )
  AND NOT EXISTS (
      SELECT 1
      FROM ref_core.target_list_snapshot_membership existing
      WHERE existing.snapshot_name = 'lsm_2026_field_go_live'
  );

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
      AND c.relname = 'target_list';

    IF existing_relkind = 'v' THEN
        EXECUTE 'DROP VIEW ref_core.target_list';
    ELSIF existing_relkind = 'm' THEN
        EXECUTE 'DROP MATERIALIZED VIEW ref_core.target_list';
    ELSIF existing_relkind IS NOT NULL THEN
        RAISE EXCEPTION 'ref_core.target_list exists with unsupported relkind %',
            existing_relkind;
    END IF;
END $$;

CREATE MATERIALIZED VIEW ref_core.target_list AS
WITH current_target_list_rule AS (
    SELECT *
    FROM (
        VALUES
            (
                'supply_routine_receipt_scope',
                'supply_routine_receipt_hf_target',
                'OKP7MWeEEZe',
                'z0xxGWenaov'
            ),
            (
                'supply_hf_stocktake_reporting_scope',
                'hf_stocktake_reporting_target',
                'c1bnCUk9Ywi',
                'eKCIxhng48k'
            ),
            (
                'lsm_2026_field_live_scope',
                'lsm_2026_field_live_target',
                'GipTtuKF85W',
                'Eelt7ZePvz0'
            )
    ) AS v(
        source_authority_key,
        target_list_name,
        activity_uid,
        template_uid
    )
),
eligible_assignment_scope AS (
    SELECT
        sar.source_authority_key,
        sar.domain_area,
        sar.authority_slice,
        r.target_list_name,
        sar.domain_question,
        sar.target_entity_type,
        r.activity_uid,
        r.template_uid,
        rel.relationship_key,
        rel.relationship_type,
        rel.assignment_uid,
        rel.assignment_status,
        rel.team_uid,
        rel.team_code,
        rel.target_org_unit_uid,
        rel.target_org_unit_code,
        rel.target_org_unit_name,
        rel.target_org_unit_level,
        rel.source_authority,
        rel.source_table,
        rel.source_key,
        rel.valid_from,
        rel.valid_to,
        rel.current_flag,
        sar.source_filter_policy,
        sar.quality_policy
    FROM current_target_list_rule r
    JOIN ref_core.source_authority_registry sar
        ON sar.source_authority_key = r.source_authority_key
    JOIN ref_core.relationship rel
        ON rel.relationship_type = 'assignment_scope'
       AND rel.current_flag
       AND rel.activity_uid = r.activity_uid
       AND COALESCE(rel.assignment_forms_json, '[]'::jsonb) ? r.template_uid
       AND EXISTS (
           SELECT 1
           FROM jsonb_array_elements(
               COALESCE(rel.team_form_permissions_json, '[]'::jsonb)
           ) AS fp(form_permission)
           WHERE fp.form_permission ->> 'form' = r.template_uid
             AND COALESCE(fp.form_permission -> 'permissions', '[]'::jsonb)
                 ? 'ADD_SUBMISSIONS'
       )
),
current_membership AS (
SELECT
    md5(
        'target_list:' ||
        eas.source_authority_key || ':' ||
        eas.relationship_key
    ) AS target_list_key,
    eas.target_list_name,
    eas.source_authority_key,
    eas.domain_area,
    eas.authority_slice,
    eas.domain_question,
    eas.target_entity_type,
    CASE
        WHEN eas.target_entity_type = 'health_facility'
            THEN ib.bridged_entity_key
        WHEN eas.target_entity_type = 'platform_org_unit'
            THEN platform_org_unit.platform_org_unit_key
    END AS target_entity_key,
    CASE
        WHEN eas.target_entity_type = 'health_facility'
            THEN COALESCE(hf.hf_code, eas.target_org_unit_code::text)
        ELSE eas.target_org_unit_code::text
    END AS target_entity_code,
    CASE
        WHEN eas.target_entity_type = 'health_facility'
            THEN COALESCE(hf.hf_name, eas.target_org_unit_name)
        ELSE eas.target_org_unit_name
    END AS target_entity_name,
    eas.activity_uid,
    eas.template_uid,
    eas.relationship_key AS source_relationship_key,
    eas.relationship_type AS source_relationship_type,
    eas.assignment_uid,
    eas.assignment_status,
    eas.team_uid,
    eas.team_code,
    eas.target_org_unit_uid,
    eas.target_org_unit_code,
    eas.target_org_unit_name,
    eas.target_org_unit_level,
    ib.bridge_key,
    ib.match_method AS bridge_match_method,
    ib.quality_status AS bridge_quality_status,
    CASE
        WHEN eas.target_entity_type = 'platform_org_unit'
          AND platform_org_unit.platform_org_unit_key IS NOT NULL
            THEN 'platform_org_unit_uid'
        WHEN ib.bridge_key IS NOT NULL THEN 'dims_hf_code'
        WHEN eas.target_org_unit_code IS NOT NULL
            THEN 'platform_org_unit_code_warning_bridge'
        ELSE 'unresolved'
    END AS target_bridge_method,
    CASE
        WHEN eas.target_entity_type = 'platform_org_unit'
          AND platform_org_unit.platform_org_unit_key IS NOT NULL THEN 'valid'
        WHEN ib.bridge_key IS NOT NULL THEN ib.quality_status
        WHEN eas.target_org_unit_code IS NOT NULL THEN 'valid_with_warning'
        ELSE 'unresolved'
    END AS quality_status,
    CASE
        WHEN eas.target_entity_type = 'platform_org_unit'
          AND platform_org_unit.platform_org_unit_key IS NOT NULL
            THEN 'target_org_unit_uid_matches_platform_org_unit'
        WHEN ib.bridge_key IS NOT NULL
            THEN 'target_org_unit_code_matches_dim_health_facilities_hf_code'
        WHEN eas.target_org_unit_code IS NOT NULL
            THEN 'target_org_unit_code_warning_bridge_until_dim_review'
        ELSE 'target_org_unit_missing_or_unbridgeable'
    END AS quality_reason,
    CASE
        WHEN eas.target_entity_type = 'platform_org_unit'
          AND platform_org_unit.platform_org_unit_key IS NOT NULL THEN 'active'
        WHEN ib.bridge_key IS NOT NULL THEN 'active'
        WHEN eas.target_org_unit_code IS NOT NULL
            THEN 'active_with_bridge_warning'
        ELSE 'unresolved'
    END AS membership_status,
    CASE
        WHEN eas.target_entity_type = 'platform_org_unit'
            THEN platform_org_unit.platform_org_unit_key IS NOT NULL
        ELSE eas.target_org_unit_code IS NOT NULL
    END AS denominator_eligible_flag,
    eas.source_authority,
    eas.source_table,
    eas.source_key,
    eas.valid_from,
    eas.valid_to,
    eas.current_flag,
    eas.current_flag AS source_current_flag_at_capture,
    eas.source_filter_policy,
    eas.quality_policy,
    'current_live'::text AS scope_time_perspective,
    NULL::text AS snapshot_name,
    NULL::timestamp without time zone AS snapshot_effective_at,
    NULL::timestamp with time zone AS snapshot_captured_at
FROM eligible_assignment_scope eas
LEFT JOIN ref_core.identifier_bridge ib
    ON ib.entity_type = 'health_facility'
   AND ib.source_table = 'public.org_unit'
   AND ib.source_identifier_type = 'org_unit_uid'
   AND ib.source_identifier_value = eas.target_org_unit_uid
LEFT JOIN ref_core.health_facility hf
    ON hf.health_facility_key = ib.bridged_entity_key
LEFT JOIN ref_core.platform_org_unit platform_org_unit
    ON platform_org_unit.org_unit_uid = eas.target_org_unit_uid
),
snapshot_membership AS (
    SELECT
        snapshot.target_list_snapshot_membership_key AS target_list_key,
        snapshot.target_list_name,
        snapshot.source_authority_key,
        registry.domain_area,
        registry.authority_slice,
        registry.domain_question,
        registry.target_entity_type,
        platform_org_unit.platform_org_unit_key AS target_entity_key,
        snapshot.target_org_unit_code::text AS target_entity_code,
        snapshot.target_org_unit_name AS target_entity_name,
        snapshot.activity_uid,
        snapshot.template_uid,
        snapshot.source_relationship_key,
        snapshot.source_relationship_type,
        snapshot.assignment_uid,
        snapshot.assignment_status,
        snapshot.team_uid,
        snapshot.team_code,
        snapshot.target_org_unit_uid,
        snapshot.target_org_unit_code,
        snapshot.target_org_unit_name,
        snapshot.target_org_unit_level,
        NULL::text AS bridge_key,
        NULL::text AS bridge_match_method,
        NULL::text AS bridge_quality_status,
        CASE
            WHEN platform_org_unit.platform_org_unit_key IS NOT NULL
                THEN 'platform_org_unit_uid'
            ELSE 'unresolved'
        END AS target_bridge_method,
        CASE
            WHEN platform_org_unit.platform_org_unit_key IS NOT NULL
                THEN snapshot.quality_status_at_capture
            ELSE 'unresolved'
        END AS quality_status,
        CASE
            WHEN platform_org_unit.platform_org_unit_key IS NOT NULL
                THEN snapshot.quality_reason
            ELSE 'snapshot_target_org_unit_missing'
        END AS quality_reason,
        CASE
            WHEN platform_org_unit.platform_org_unit_key IS NOT NULL
                THEN 'active_snapshot_membership'
            ELSE 'unresolved'
        END AS membership_status,
        platform_org_unit.platform_org_unit_key IS NOT NULL
            AS denominator_eligible_flag,
        snapshot.source_authority,
        snapshot.source_table,
        snapshot.source_key,
        snapshot.source_valid_from AS valid_from,
        snapshot.source_valid_to AS valid_to,
        true AS current_flag,
        snapshot.source_current_flag_at_capture,
        registry.source_filter_policy,
        registry.quality_policy,
        'go_live_snapshot'::text AS scope_time_perspective,
        snapshot.snapshot_name,
        snapshot.snapshot_effective_at,
        snapshot.snapshot_captured_at
    FROM ref_core.target_list_snapshot_membership snapshot
    JOIN ref_core.source_authority_registry registry
        ON registry.source_authority_key = snapshot.source_authority_key
    LEFT JOIN ref_core.platform_org_unit platform_org_unit
        ON platform_org_unit.org_unit_uid = snapshot.target_org_unit_uid
)
SELECT *
FROM current_membership
UNION ALL
SELECT *
FROM snapshot_membership;

CREATE UNIQUE INDEX ref_core_target_list_key_idx
    ON ref_core.target_list (target_list_key);

CREATE INDEX ref_core_target_list_source_authority_idx
    ON ref_core.target_list (source_authority_key);

CREATE INDEX ref_core_target_list_assignment_idx
    ON ref_core.target_list (assignment_uid);

CREATE INDEX ref_core_target_list_target_org_unit_idx
    ON ref_core.target_list (target_org_unit_uid);

CREATE INDEX ref_core_target_list_target_entity_idx
    ON ref_core.target_list (target_entity_type, target_entity_code);

CREATE INDEX ref_core_target_list_name_perspective_idx
    ON ref_core.target_list (target_list_name, scope_time_perspective);

ANALYZE ref_core.target_list;

COMMENT ON MATERIALIZED VIEW ref_core.target_list IS
    'Named current and insert-once snapshot target-list membership generated from source-authority declarations, reference relationships, and explicit identifier bridges.';
