-- Build the ICCM/CHV administration context surface.
--
-- This is a relationship/context table for filtering and later aggregation.
-- It does not change CHV service, stock, supervision, or TFC fact grains.
--
-- Grain: one active current CHV team.

CREATE SCHEMA IF NOT EXISTS iccm_work;

DROP TABLE IF EXISTS iccm_work.chv_admin_context;

CREATE TABLE iccm_work.chv_admin_context AS
WITH active_chv AS (
    SELECT
        r.chv_team_uid,
        min(r.chv_team_code) AS chv_team_code,
        min(r.chv_code_current) AS chv_code_current,
        min(r.chv_team_name) AS chv_team_name,
        count(DISTINCT r.assignment_scope_key) AS assignment_scope_count,
        count(DISTINCT r.catchment_org_unit_uid)
            FILTER (WHERE r.catchment_org_unit_uid IS NOT NULL) AS catchment_count
    FROM iccm_work.chv_assignment_roster r
    WHERE r.roster_active_flag
    GROUP BY r.chv_team_uid
),
chv_user_names AS (
    SELECT
        r.chv_team_uid,
        min(r.team_user_first_names) AS chv_app_user_first_names
    FROM iccm_work.chv_assignment_roster r
    WHERE r.roster_active_flag
    GROUP BY r.chv_team_uid
),
hf_by_chv AS (
    SELECT
        h.chv_team_uid,
        count(DISTINCT h.hf_code) FILTER (WHERE h.hf_code IS NOT NULL) AS inferred_hf_count,
        count(DISTINCT h.catchment_org_unit_uid)
            FILTER (WHERE h.catchment_org_unit_uid IS NOT NULL) AS hf_evidence_catchment_count,
        count(*) FILTER (WHERE h.unmatched_chv_catchment_flag) AS unmatched_catchment_count,
        CASE
            WHEN count(DISTINCT h.hf_code) FILTER (WHERE h.hf_code IS NOT NULL) = 1
             AND count(*) FILTER (WHERE h.unmatched_chv_catchment_flag) = 0
                THEN min(h.hf_code)
        END AS admin_hf_code,
        CASE
            WHEN count(DISTINCT h.hf_code) FILTER (WHERE h.hf_code IS NOT NULL) = 1
             AND count(*) FILTER (WHERE h.unmatched_chv_catchment_flag) = 0
                THEN min(h.hf_name)
        END AS admin_hf_name,
        CASE
            WHEN count(DISTINCT h.hf_code) FILTER (WHERE h.hf_code IS NOT NULL) = 1
             AND count(*) FILTER (WHERE h.unmatched_chv_catchment_flag) = 0
                THEN min(h.hf_type)
        END AS admin_hf_type,
        CASE
            WHEN count(DISTINCT h.hf_code) FILTER (WHERE h.hf_code IS NOT NULL) = 1
             AND count(*) FILTER (WHERE h.unmatched_chv_catchment_flag) = 0
                THEN min(h.hf_owner)
        END AS admin_hf_owner
    FROM iccm_work.chv_hf_catchment_support_slice h
    WHERE h.roster_active_flag
    GROUP BY h.chv_team_uid
),
tfc_assignments AS (
    SELECT
        a.uid AS tfc_assignment_uid,
        t.uid AS tfc_team_uid,
        t.code AS tfc_team_code,
        t.name AS tfc_team_name,
        ou.uid AS tfc_target_org_unit_uid,
        ou.code AS tfc_target_org_unit_code,
        CASE
            WHEN regexp_replace(ou.code::text, '[^0-9]', '', 'g') LIKE '9%'
                THEN substr(regexp_replace(ou.code::text, '[^0-9]', '', 'g'), 2)
            ELSE regexp_replace(ou.code::text, '[^0-9]', '', 'g')
        END AS target_chv_code_norm
    FROM public.assignment a
    JOIN public.activity act
        ON act.id = a.activity_id
        AND act.uid = 'XOfojOXGhhn'
    LEFT JOIN public.team t
        ON t.id = a.team_id
    LEFT JOIN public.org_unit ou
        ON ou.id = a.org_unit_id
    WHERE COALESCE(a.deleted, false) = false
),
tfc_team_user_rows AS (
    SELECT DISTINCT
        t.uid AS tfc_team_uid,
        tu.user_id,
        NULLIF(trim(au.first_name), '') AS tfc_app_user_first_name
    FROM public.team t
    JOIN public.activity act
        ON act.id = t.activity_id
        AND act.uid = 'XOfojOXGhhn'
    LEFT JOIN junction_relations.junction_team_user tu
        ON tu.team_id = t.id
    LEFT JOIN public.app_user au
        ON au.id = tu.user_id
),
tfc_team_user_names AS (
    SELECT
        ttur.tfc_team_uid,
        string_agg(ttur.tfc_app_user_first_name, ' | ' ORDER BY ttur.tfc_app_user_first_name)
            FILTER (WHERE ttur.tfc_app_user_first_name IS NOT NULL) AS tfc_app_user_first_names
    FROM tfc_team_user_rows ttur
    GROUP BY ttur.tfc_team_uid
),
tfc_by_chv AS (
    SELECT
        ta.target_chv_code_norm,
        count(*) AS tfc_assignment_count,
        count(DISTINCT ta.tfc_team_uid) AS tfc_team_count,
        min(ta.tfc_assignment_uid) AS tfc_assignment_uid,
        min(ta.tfc_team_uid) AS tfc_team_uid,
        min(ta.tfc_team_code) AS tfc_team_code,
        min(ta.tfc_team_name) AS tfc_team_name,
        min(ta.tfc_target_org_unit_uid) AS tfc_target_org_unit_uid
    FROM tfc_assignments ta
    WHERE ta.target_chv_code_norm IS NOT NULL
      AND ta.target_chv_code_norm <> ''
    GROUP BY ta.target_chv_code_norm
)
SELECT
    ac.chv_team_uid,
    ac.chv_team_code,
    ac.chv_code_current,
    ac.chv_team_name,
    cun.chv_app_user_first_names,
    ac.assignment_scope_count,
    ac.catchment_count,
    CASE
        WHEN COALESCE(hc.inferred_hf_count, 0) = 0 THEN 'NO_HF_MATCH'
        WHEN hc.inferred_hf_count = 1
         AND COALESCE(hc.unmatched_catchment_count, 0) = 0 THEN 'CLEAN_ONE_HF'
        WHEN hc.inferred_hf_count = 1
         AND COALESCE(hc.unmatched_catchment_count, 0) > 0 THEN 'PARTIAL_HF_MATCH'
        WHEN hc.inferred_hf_count > 1 THEN 'MULTIPLE_HF_INFERRED'
        ELSE 'UNRESOLVED_HF'
    END AS admin_hf_relation_status,
    hc.admin_hf_code,
    hc.admin_hf_name,
    hc.admin_hf_type,
    hc.admin_hf_owner,
    COALESCE(hc.inferred_hf_count, 0) AS inferred_hf_count,
    COALESCE(hc.hf_evidence_catchment_count, 0) AS hf_evidence_catchment_count,
    COALESCE(hc.unmatched_catchment_count, 0) AS unmatched_catchment_count,
    'inferred_chv_catchment_hf'::text AS admin_hf_relation_source,
    CASE
        WHEN tb.target_chv_code_norm IS NULL THEN 'NO_TFC_MATCH'
        WHEN tb.tfc_team_count = 1 THEN 'CLEAN_ONE_TFC'
        WHEN tb.tfc_team_count > 1 THEN 'MULTIPLE_TFC_INFERRED'
        ELSE 'UNRESOLVED_TFC'
    END AS tfc_relation_status,
    CASE WHEN tb.tfc_team_count = 1 THEN tb.tfc_team_uid END AS tfc_team_uid,
    CASE WHEN tb.tfc_team_count = 1 THEN tb.tfc_team_code END AS tfc_team_code,
    CASE WHEN tb.tfc_team_count = 1 THEN tb.tfc_team_name END AS tfc_team_name,
    CASE WHEN tb.tfc_team_count = 1 THEN tun.tfc_app_user_first_names END AS tfc_app_user_first_names,
    CASE WHEN tb.tfc_team_count = 1 THEN tb.tfc_assignment_uid END AS tfc_assignment_uid,
    CASE WHEN tb.tfc_team_count = 1 THEN tb.tfc_target_org_unit_uid END AS tfc_target_org_unit_uid,
    COALESCE(tb.tfc_assignment_count, 0) AS tfc_assignment_count,
    COALESCE(tb.tfc_team_count, 0) AS inferred_tfc_team_count,
    'inferred_tfc_assignment_target_chv_code'::text AS tfc_relation_source,
    now() AS built_at
FROM active_chv ac
LEFT JOIN chv_user_names cun
    ON cun.chv_team_uid = ac.chv_team_uid
LEFT JOIN hf_by_chv hc
    ON hc.chv_team_uid = ac.chv_team_uid
LEFT JOIN tfc_by_chv tb
    ON tb.target_chv_code_norm = ac.chv_code_current
LEFT JOIN tfc_team_user_names tun
    ON tun.tfc_team_uid = tb.tfc_team_uid;

CREATE UNIQUE INDEX chv_admin_context_team_uidx
    ON iccm_work.chv_admin_context (chv_team_uid);

CREATE INDEX chv_admin_context_hf_idx
    ON iccm_work.chv_admin_context (admin_hf_code);

CREATE INDEX chv_admin_context_tfc_idx
    ON iccm_work.chv_admin_context (tfc_team_uid);

CREATE INDEX chv_admin_context_status_idx
    ON iccm_work.chv_admin_context (
        admin_hf_relation_status,
        tfc_relation_status
    );

COMMENT ON TABLE iccm_work.chv_admin_context IS
    'One-row-per-active-CHV administration context. Infers administering HF through CHV catchments and infers TFC/coordinator through active TFC assignment target CHV code. Relationship context only; not a service or stock fact.';

ANALYZE iccm_work.chv_admin_context;
