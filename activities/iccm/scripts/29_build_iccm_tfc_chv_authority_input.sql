-- Build the ICCM generated TFC -> CHV target authority input.
--
-- Grain:
-- - one active TFC assignment target row eligible for chv_monthly_data_tfc.
--
-- This table models current TFC/coordinator responsibility evidence only. It
-- does not define universal CHV administration, CHV identity, or CHV
-- catchment/service area.

CREATE SCHEMA IF NOT EXISTS iccm_work;

DROP TABLE IF EXISTS iccm_work.iccm_tfc_chv_authority_input;

CREATE TABLE iccm_work.iccm_tfc_chv_authority_input AS
WITH tfc_scope AS (
    SELECT
        a.id AS activity_id,
        a.uid AS activity_uid,
        a.code AS activity_code,
        dt.uid AS template_uid,
        dt.code AS template_code
    FROM public.activity a
    JOIN public.data_template dt
        ON dt.uid = 'uTociSCWOiK'
    WHERE a.uid = 'XOfojOXGhhn'
      AND NOT COALESCE(a.disabled, false)
      AND NOT COALESCE(dt.deleted, false)
),
tfc_team_user_rows AS (
    SELECT DISTINCT
        tu.team_id,
        au.uid AS app_user_uid,
        NULLIF(trim(au.first_name), '') AS app_user_first_name,
        COALESCE(au.activated, false) AS app_user_activated
    FROM junction_relations.junction_team_user tu
    LEFT JOIN public.app_user au
        ON au.id = tu.user_id
),
tfc_team_user_rollup AS (
    SELECT
        ttur.team_id,
        count(DISTINCT ttur.app_user_uid) FILTER (WHERE ttur.app_user_uid IS NOT NULL)
            AS tfc_team_user_count,
        count(DISTINCT ttur.app_user_uid) FILTER (
            WHERE ttur.app_user_uid IS NOT NULL
              AND ttur.app_user_activated
        ) AS tfc_activated_user_count,
        string_agg(DISTINCT ttur.app_user_first_name, ' | ' ORDER BY ttur.app_user_first_name)
            FILTER (WHERE ttur.app_user_first_name IS NOT NULL)
            AS tfc_app_user_first_names
    FROM tfc_team_user_rows ttur
    GROUP BY ttur.team_id
),
chv_identity AS (
    SELECT
        s.chv_code_norm,
        count(DISTINCT s.chv_team_uid) AS matched_chv_team_count,
        min(s.chv_team_uid) AS chv_team_uid,
        min(s.chv_team_code) AS chv_team_code,
        min(s.chv_team_name) AS chv_team_name,
        min(s.app_user_first_names) AS chv_app_user_first_names,
        max(s.active_assignment_count) AS chv_active_assignment_count,
        max(s.catchment_count) AS chv_catchment_count,
        max(s.assignment_district_count) AS chv_assignment_district_count,
        min(s.assignment_district_org_unit_code)
            FILTER (WHERE s.assignment_district_org_unit_code IS NOT NULL)
            AS chv_assignment_district_code,
        string_agg(DISTINCT s.assignment_district_org_unit_code, ' | '
            ORDER BY s.assignment_district_org_unit_code)
            FILTER (WHERE s.assignment_district_org_unit_code IS NOT NULL)
            AS chv_assignment_district_codes,
        min(s.scope_quality_status) AS chv_scope_quality_status
    FROM iccm_work.iccm_chv_scope_input s
    GROUP BY s.chv_code_norm
),
tfc_assignment AS (
    SELECT
        ts.activity_uid,
        ts.activity_code,
        ts.template_uid,
        ts.template_code,
        ass.uid AS tfc_assignment_uid,
        t.uid AS tfc_team_uid,
        t.code AS tfc_team_code,
        t.name AS tfc_team_name,
        CASE
            WHEN regexp_replace(t.code::text, '[^0-9]', '', 'g') LIKE '9%'
                THEN substr(regexp_replace(t.code::text, '[^0-9]', '', 'g'), 2)
            ELSE regexp_replace(t.code::text, '[^0-9]', '', 'g')
        END AS tfc_team_code_norm,
        left(
            CASE
                WHEN regexp_replace(t.code::text, '[^0-9]', '', 'g') LIKE '9%'
                    THEN substr(regexp_replace(t.code::text, '[^0-9]', '', 'g'), 2)
                ELSE regexp_replace(t.code::text, '[^0-9]', '', 'g')
            END,
            4
        ) AS tfc_team_district_prefix,
        COALESCE(ttur.tfc_team_user_count, 0) AS tfc_team_user_count,
        COALESCE(ttur.tfc_activated_user_count, 0) AS tfc_activated_user_count,
        ttur.tfc_app_user_first_names,
        ass.forms AS assignment_forms,
        ass.status AS assignment_status,
        ou.uid AS target_chv_org_unit_uid,
        ou.code AS target_chv_org_unit_code,
        ou.name AS target_chv_org_unit_name,
        ou.level AS target_chv_org_unit_level,
        CASE
            WHEN regexp_replace(ou.code::text, '[^0-9]', '', 'g') LIKE '9%'
                THEN substr(regexp_replace(ou.code::text, '[^0-9]', '', 'g'), 2)
            ELSE regexp_replace(ou.code::text, '[^0-9]', '', 'g')
        END AS target_chv_code_norm,
        left(
            CASE
                WHEN regexp_replace(ou.code::text, '[^0-9]', '', 'g') LIKE '9%'
                    THEN substr(regexp_replace(ou.code::text, '[^0-9]', '', 'g'), 2)
                ELSE regexp_replace(ou.code::text, '[^0-9]', '', 'g')
            END,
            4
        ) AS target_chv_code_district_prefix,
        CASE
            WHEN ou.level = 3 THEN ou.uid
            WHEN p1.level = 3 THEN p1.uid
            WHEN p2.level = 3 THEN p2.uid
        END AS target_parent_district_org_unit_uid,
        CASE
            WHEN ou.level = 3 THEN ou.code
            WHEN p1.level = 3 THEN p1.code
            WHEN p2.level = 3 THEN p2.code
        END AS target_parent_district_org_unit_code,
        CASE
            WHEN ou.level = 3 THEN ou.name
            WHEN p1.level = 3 THEN p1.name
            WHEN p2.level = 3 THEN p2.name
        END AS target_parent_district_org_unit_name
    FROM tfc_scope ts
    JOIN public.assignment ass
        ON ass.activity_id = ts.activity_id
    LEFT JOIN public.team t
        ON t.id = ass.team_id
    LEFT JOIN tfc_team_user_rollup ttur
        ON ttur.team_id = t.id
    LEFT JOIN public.org_unit ou
        ON ou.id = ass.org_unit_id
    LEFT JOIN public.org_unit p1
        ON p1.id = ou.parent_id
    LEFT JOIN public.org_unit p2
        ON p2.id = p1.parent_id
    WHERE NOT COALESCE(ass.deleted, false)
      AND NOT COALESCE(t.disabled, false)
      AND COALESCE(NULLIF(ass.forms, '')::jsonb, '[]'::jsonb) ? ts.template_uid
      AND EXISTS (
          SELECT 1
          FROM jsonb_array_elements(
              COALESCE(NULLIF(t.form_permissions, '')::jsonb, '[]'::jsonb)
          ) AS fp(form_permission)
          WHERE fp.form_permission ->> 'form' = ts.template_uid
            AND COALESCE(fp.form_permission -> 'permissions', '[]'::jsonb)
                ? 'ADD_SUBMISSIONS'
      )
),
resolved AS (
    SELECT
        ta.*,
        ci.matched_chv_team_count,
        ci.chv_team_uid,
        ci.chv_team_code,
        ci.chv_team_name,
        ci.chv_app_user_first_names,
        ci.chv_active_assignment_count,
        ci.chv_catchment_count,
        ci.chv_assignment_district_count,
        ci.chv_assignment_district_code,
        ci.chv_assignment_district_codes,
        ci.chv_scope_quality_status,
        CASE
            WHEN COALESCE(ci.matched_chv_team_count, 0) = 0
                THEN 'unresolved_no_chv_team_code_match'
            WHEN ci.matched_chv_team_count > 1
                THEN 'ambiguous_multiple_chv_team_matches'
            WHEN COALESCE(ci.chv_active_assignment_count, 0) = 0
                THEN 'valid_with_warning_chv_without_active_assignment'
            WHEN COALESCE(ci.chv_assignment_district_count, 0) > 1
                THEN 'valid_with_warning_chv_multiple_assignment_districts'
            WHEN ta.target_parent_district_org_unit_code IS NOT NULL
             AND ci.chv_assignment_district_code IS NOT NULL
             AND ta.target_parent_district_org_unit_code <> ci.chv_assignment_district_code
                THEN 'valid_with_warning_target_vs_chv_assignment_district_mismatch'
            ELSE 'valid'
        END AS bridge_quality_status
    FROM tfc_assignment ta
    LEFT JOIN chv_identity ci
        ON ci.chv_code_norm = ta.target_chv_code_norm
)
SELECT
    md5('tfc_chv:' || activity_uid || ':' || template_uid || ':' || tfc_assignment_uid)
        AS authority_input_key,
    'tfc_chv_target'::text AS authority_slice,
    activity_uid,
    activity_code,
    template_uid,
    template_code,
    tfc_assignment_uid,
    tfc_team_uid,
    tfc_team_code,
    tfc_team_name,
    tfc_team_code_norm,
    tfc_team_district_prefix,
    tfc_team_user_count,
    tfc_activated_user_count,
    tfc_app_user_first_names,
    assignment_forms,
    assignment_status,
    target_chv_org_unit_uid,
    target_chv_org_unit_code,
    target_chv_org_unit_name,
    target_chv_org_unit_level,
    target_chv_code_norm,
    target_chv_code_district_prefix,
    target_parent_district_org_unit_uid,
    target_parent_district_org_unit_code,
    target_parent_district_org_unit_name,
    matched_chv_team_count,
    chv_team_uid,
    chv_team_code,
    chv_team_name,
    chv_app_user_first_names,
    chv_active_assignment_count,
    chv_catchment_count,
    chv_assignment_district_count,
    chv_assignment_district_code,
    chv_assignment_district_codes,
    chv_scope_quality_status,
    bridge_quality_status,
    CASE
        WHEN bridge_quality_status = 'valid' THEN 'valid'
        WHEN bridge_quality_status LIKE 'valid_with_warning%' THEN 'valid_with_warning'
        WHEN bridge_quality_status LIKE 'ambiguous%' THEN 'ambiguous'
        ELSE 'unresolved'
    END AS authority_status,
    'public.assignment'::text AS source_authority,
    'normalized_target_org_unit_code_to_chv_team_code'::text AS bridge_method,
    'current_tfc_assignment_target_scope_only'::text AS relationship_policy,
    now() AS built_at
FROM resolved;

CREATE UNIQUE INDEX iccm_tfc_chv_authority_input_key_idx
    ON iccm_work.iccm_tfc_chv_authority_input (authority_input_key);

CREATE INDEX iccm_tfc_chv_authority_input_status_idx
    ON iccm_work.iccm_tfc_chv_authority_input (authority_status, bridge_quality_status);

CREATE INDEX iccm_tfc_chv_authority_input_tfc_idx
    ON iccm_work.iccm_tfc_chv_authority_input (tfc_team_uid);

CREATE INDEX iccm_tfc_chv_authority_input_chv_idx
    ON iccm_work.iccm_tfc_chv_authority_input (chv_team_uid);

COMMENT ON TABLE iccm_work.iccm_tfc_chv_authority_input IS
    'Generated ICCM reference candidate for current TFC assignment targets bridged to CHV team-positions. Current TFC responsibility evidence only; not universal CHV administration.';

ANALYZE iccm_work.iccm_tfc_chv_authority_input;
