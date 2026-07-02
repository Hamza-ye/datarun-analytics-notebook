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
            'candidate_mvp'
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
            'candidate_mvp'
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
            'candidate_mvp'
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
            'candidate_mvp'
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
            'candidate_mvp'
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
    'MVP source-authority declarations. These rows state which source answers a domain question; they are not generated facts.';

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
        'public.team_user:' ||
        COALESCE(tu.team_id, '') || ':' ||
        COALESCE(tu.user_id, '')
    ) AS occupancy_key,
    'team_user_occupancy'::text AS relationship_type,
    'public.team_user'::text AS source_table,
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
FROM public.team_user tu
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
        ELSE 'canonical_hf_code'
    END AS quality_reason
FROM ranked r
WHERE r.source_rank = 1;

COMMENT ON VIEW ref_core.health_facility IS
    'Conformed health-facility registry candidate sourced from dims.dim_health_facilities by hf_code.';

CREATE OR REPLACE VIEW ref_core.identifier_bridge AS
SELECT
    md5('bridge:health_facility:self_hf_code:' || hf.hf_code) AS bridge_key,
    'identity'::text AS bridge_domain,
    'health_facility'::text AS entity_type,
    hf.health_facility_key AS canonical_entity_key,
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
    hf.health_facility_key AS canonical_entity_key,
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
    aa.admin_area_key AS canonical_entity_key,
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
    aa.admin_area_key AS canonical_entity_key,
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
    'Generic identifier bridge MVP. It includes exact source-to-canonical mappings only; unresolved/manual domain bridges stay outside until reviewed.';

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
    'public.team_user'::text AS source_authority,
    'public.team_user'::text AS source_table,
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
FROM ref_core.team_user_occupancy tuo;

COMMENT ON VIEW ref_core.relationship IS
    'Generic relationship registry MVP with assignment_scope and team_user_occupancy rows.';
