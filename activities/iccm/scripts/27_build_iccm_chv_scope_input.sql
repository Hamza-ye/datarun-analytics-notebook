-- Build the ICCM generated CHV identity and catchment-scope input.
--
-- Grain:
-- - one active CHV catchment assignment row.
-- - plus one unresolved registry row for each enabled CHV team-position
--   without an active catchment assignment.
--
-- This is a generated evidence/input surface, not the final CHV registry.
-- It keeps identity, district/admin hints, and work-area catchment scope
-- separate enough for the TFC/CHV second-slice stress test.

CREATE SCHEMA IF NOT EXISTS iccm_work;

DROP TABLE IF EXISTS iccm_work.iccm_chv_scope_input;

CREATE TABLE iccm_work.iccm_chv_scope_input AS
WITH chv_activity AS (
    SELECT
        a.id AS activity_id,
        a.uid AS activity_uid,
        a.code AS activity_code,
        a.name AS activity_name
    FROM public.activity a
    WHERE a.uid = 'ukOZze4TzAU'
),
team_user_rows AS (
    SELECT DISTINCT
        tu.team_id,
        au.uid AS app_user_uid,
        au.login AS app_user_login,
        NULLIF(trim(au.first_name), '') AS app_user_first_name,
        COALESCE(au.activated, false) AS app_user_activated
    FROM junction_relations.junction_team_user tu
    LEFT JOIN public.app_user au
        ON au.id = tu.user_id
),
team_user_rollup AS (
    SELECT
        tur.team_id,
        count(DISTINCT tur.app_user_uid) FILTER (WHERE tur.app_user_uid IS NOT NULL)
            AS team_user_count,
        count(DISTINCT tur.app_user_uid) FILTER (
            WHERE tur.app_user_uid IS NOT NULL
              AND tur.app_user_activated
        ) AS activated_user_count,
        string_agg(DISTINCT tur.app_user_first_name, ' | ' ORDER BY tur.app_user_first_name)
            FILTER (WHERE tur.app_user_first_name IS NOT NULL) AS app_user_first_names
    FROM team_user_rows tur
    GROUP BY tur.team_id
),
team_base AS (
    SELECT
        ca.activity_uid,
        ca.activity_code,
        ca.activity_name,
        t.id AS chv_team_id,
        t.uid AS chv_team_uid,
        t.code AS chv_team_code,
        t.name AS chv_team_name,
        NULLIF(regexp_replace(t.code::text, '[^0-9]', '', 'g'), '') AS chv_code_norm,
        left(NULLIF(regexp_replace(t.code::text, '[^0-9]', '', 'g'), ''), 4)
            AS chv_code_admin_district_prefix,
        COALESCE(tur.team_user_count, 0) AS team_user_count,
        COALESCE(tur.activated_user_count, 0) AS activated_user_count,
        tur.app_user_first_names,
        CASE
            WHEN COALESCE(tur.team_user_count, 0) = 0 THEN 'no_user'
            WHEN COALESCE(tur.team_user_count, 0) = 1
             AND COALESCE(tur.activated_user_count, 0) = 1 THEN 'one_activated_user'
            WHEN COALESCE(tur.team_user_count, 0) = 1 THEN 'one_inactive_or_unknown_user'
            ELSE 'multiple_users'
        END AS team_user_status
    FROM public.team t
    JOIN chv_activity ca
        ON ca.activity_id = t.activity_id
    LEFT JOIN team_user_rollup tur
        ON tur.team_id = t.id
    WHERE NOT COALESCE(t.disabled, false)
),
assignment_rows AS (
    SELECT
        tb.*,
        ass.uid AS assignment_uid,
        ass.forms AS assignment_forms,
        ass.status AS assignment_status,
        ass.start_day AS assignment_start_day,
        ass.created_date AS assignment_created_date,
        ass.last_modified_date AS assignment_last_modified_date,
        ou.uid AS catchment_org_unit_uid,
        ou.code AS catchment_org_unit_code,
        ou.name AS catchment_org_unit_name,
        ou.level AS catchment_org_unit_level,
        p1.uid AS parent_org_unit_uid,
        p1.code AS parent_org_unit_code,
        p1.name AS parent_org_unit_name,
        p1.level AS parent_org_unit_level,
        p2.uid AS grandparent_org_unit_uid,
        p2.code AS grandparent_org_unit_code,
        p2.name AS grandparent_org_unit_name,
        p2.level AS grandparent_org_unit_level,
        p3.uid AS great_grandparent_org_unit_uid,
        p3.code AS great_grandparent_org_unit_code,
        p3.name AS great_grandparent_org_unit_name,
        p3.level AS great_grandparent_org_unit_level
    FROM team_base tb
    JOIN public.assignment ass
        ON ass.team_id = tb.chv_team_id
    JOIN chv_activity ca
        ON ca.activity_uid = tb.activity_uid
       AND ca.activity_id = ass.activity_id
    LEFT JOIN public.org_unit ou
        ON ou.id = ass.org_unit_id
    LEFT JOIN public.org_unit p1
        ON p1.id = ou.parent_id
    LEFT JOIN public.org_unit p2
        ON p2.id = p1.parent_id
    LEFT JOIN public.org_unit p3
        ON p3.id = p2.parent_id
    WHERE NOT COALESCE(ass.deleted, false)
),
assignment_with_admin AS (
    SELECT
        ar.*,
        CASE
            WHEN ar.catchment_org_unit_level = 3 THEN ar.catchment_org_unit_uid
            WHEN ar.parent_org_unit_level = 3 THEN ar.parent_org_unit_uid
            WHEN ar.grandparent_org_unit_level = 3 THEN ar.grandparent_org_unit_uid
            WHEN ar.great_grandparent_org_unit_level = 3 THEN ar.great_grandparent_org_unit_uid
        END AS assignment_district_org_unit_uid,
        CASE
            WHEN ar.catchment_org_unit_level = 3 THEN ar.catchment_org_unit_code
            WHEN ar.parent_org_unit_level = 3 THEN ar.parent_org_unit_code
            WHEN ar.grandparent_org_unit_level = 3 THEN ar.grandparent_org_unit_code
            WHEN ar.great_grandparent_org_unit_level = 3 THEN ar.great_grandparent_org_unit_code
        END AS assignment_district_org_unit_code,
        CASE
            WHEN ar.catchment_org_unit_level = 3 THEN ar.catchment_org_unit_name
            WHEN ar.parent_org_unit_level = 3 THEN ar.parent_org_unit_name
            WHEN ar.grandparent_org_unit_level = 3 THEN ar.grandparent_org_unit_name
            WHEN ar.great_grandparent_org_unit_level = 3 THEN ar.great_grandparent_org_unit_name
        END AS assignment_district_org_unit_name,
        CASE
            WHEN ar.catchment_org_unit_level = 2 THEN ar.catchment_org_unit_uid
            WHEN ar.parent_org_unit_level = 2 THEN ar.parent_org_unit_uid
            WHEN ar.grandparent_org_unit_level = 2 THEN ar.grandparent_org_unit_uid
            WHEN ar.great_grandparent_org_unit_level = 2 THEN ar.great_grandparent_org_unit_uid
        END AS assignment_governorate_org_unit_uid,
        CASE
            WHEN ar.catchment_org_unit_level = 2 THEN ar.catchment_org_unit_code
            WHEN ar.parent_org_unit_level = 2 THEN ar.parent_org_unit_code
            WHEN ar.grandparent_org_unit_level = 2 THEN ar.grandparent_org_unit_code
            WHEN ar.great_grandparent_org_unit_level = 2 THEN ar.great_grandparent_org_unit_code
        END AS assignment_governorate_org_unit_code,
        CASE
            WHEN ar.catchment_org_unit_level = 2 THEN ar.catchment_org_unit_name
            WHEN ar.parent_org_unit_level = 2 THEN ar.parent_org_unit_name
            WHEN ar.grandparent_org_unit_level = 2 THEN ar.grandparent_org_unit_name
            WHEN ar.great_grandparent_org_unit_level = 2 THEN ar.great_grandparent_org_unit_name
        END AS assignment_governorate_org_unit_name
    FROM assignment_rows ar
),
team_scope_rollup AS (
    SELECT
        tb.chv_team_uid,
        count(awa.assignment_uid) AS active_assignment_count,
        count(DISTINCT awa.catchment_org_unit_uid)
            FILTER (WHERE awa.catchment_org_unit_uid IS NOT NULL) AS catchment_count,
        count(DISTINCT awa.assignment_district_org_unit_uid)
            FILTER (WHERE awa.assignment_district_org_unit_uid IS NOT NULL)
            AS assignment_district_count
    FROM team_base tb
    LEFT JOIN assignment_with_admin awa
        ON awa.chv_team_uid = tb.chv_team_uid
    GROUP BY tb.chv_team_uid
),
assignment_output AS (
    SELECT
        md5('chv_scope:' || awa.chv_team_uid || ':' || awa.assignment_uid)
            AS chv_scope_input_key,
        'catchment_assignment'::text AS scope_row_type,
        awa.activity_uid,
        awa.activity_code,
        awa.chv_team_uid,
        awa.chv_team_code,
        awa.chv_code_norm,
        awa.chv_code_admin_district_prefix,
        awa.chv_team_name,
        awa.team_user_count,
        awa.activated_user_count,
        awa.app_user_first_names,
        awa.team_user_status,
        awa.assignment_uid,
        awa.assignment_forms,
        awa.assignment_status,
        awa.assignment_start_day,
        awa.assignment_created_date,
        awa.assignment_last_modified_date,
        awa.catchment_org_unit_uid,
        awa.catchment_org_unit_code,
        awa.catchment_org_unit_name,
        awa.catchment_org_unit_level,
        awa.assignment_district_org_unit_uid,
        awa.assignment_district_org_unit_code,
        awa.assignment_district_org_unit_name,
        awa.assignment_governorate_org_unit_uid,
        awa.assignment_governorate_org_unit_code,
        awa.assignment_governorate_org_unit_name,
        tsr.active_assignment_count,
        tsr.catchment_count,
        tsr.assignment_district_count,
        CASE
            WHEN awa.assignment_district_org_unit_uid IS NULL
                THEN 'unresolved_no_assignment_district'
            WHEN tsr.assignment_district_count > 1
                THEN 'valid_with_warning_multiple_assignment_districts'
            WHEN awa.chv_code_admin_district_prefix <> awa.assignment_district_org_unit_code
                THEN 'valid_with_warning_code_prefix_district_mismatch'
            ELSE 'valid'
        END AS scope_quality_status,
        'public.assignment'::text AS scope_source_table,
        'public.team'::text AS identity_source_table
    FROM assignment_with_admin awa
    JOIN team_scope_rollup tsr
        ON tsr.chv_team_uid = awa.chv_team_uid
),
unassigned_output AS (
    SELECT
        md5('chv_scope:' || tb.chv_team_uid || ':no_active_assignment')
            AS chv_scope_input_key,
        'chv_without_active_assignment'::text AS scope_row_type,
        tb.activity_uid,
        tb.activity_code,
        tb.chv_team_uid,
        tb.chv_team_code,
        tb.chv_code_norm,
        tb.chv_code_admin_district_prefix,
        tb.chv_team_name,
        tb.team_user_count,
        tb.activated_user_count,
        tb.app_user_first_names,
        tb.team_user_status,
        NULL::text AS assignment_uid,
        NULL::text AS assignment_forms,
        NULL::text AS assignment_status,
        NULL::bigint AS assignment_start_day,
        NULL::timestamp without time zone AS assignment_created_date,
        NULL::timestamp without time zone AS assignment_last_modified_date,
        NULL::text AS catchment_org_unit_uid,
        NULL::text AS catchment_org_unit_code,
        NULL::text AS catchment_org_unit_name,
        NULL::bigint AS catchment_org_unit_level,
        NULL::text AS assignment_district_org_unit_uid,
        NULL::text AS assignment_district_org_unit_code,
        NULL::text AS assignment_district_org_unit_name,
        NULL::text AS assignment_governorate_org_unit_uid,
        NULL::text AS assignment_governorate_org_unit_code,
        NULL::text AS assignment_governorate_org_unit_name,
        tsr.active_assignment_count,
        tsr.catchment_count,
        tsr.assignment_district_count,
        'unresolved_no_active_assignment'::text AS scope_quality_status,
        'public.team_without_active_assignment'::text AS scope_source_table,
        'public.team'::text AS identity_source_table
    FROM team_base tb
    JOIN team_scope_rollup tsr
        ON tsr.chv_team_uid = tb.chv_team_uid
    WHERE tsr.active_assignment_count = 0
)
SELECT
    *,
    now() AS built_at
FROM assignment_output
UNION ALL
SELECT
    *,
    now() AS built_at
FROM unassigned_output;

CREATE UNIQUE INDEX iccm_chv_scope_input_key_idx
    ON iccm_work.iccm_chv_scope_input (chv_scope_input_key);

CREATE INDEX iccm_chv_scope_input_team_idx
    ON iccm_work.iccm_chv_scope_input (chv_team_uid);

CREATE INDEX iccm_chv_scope_input_code_idx
    ON iccm_work.iccm_chv_scope_input (chv_code_norm);

CREATE INDEX iccm_chv_scope_input_status_idx
    ON iccm_work.iccm_chv_scope_input (scope_quality_status);

COMMENT ON TABLE iccm_work.iccm_chv_scope_input IS
    'Generated ICCM reference candidate for CHV team-position identity and active catchment assignment scope. Keeps unassigned CHV teams unresolved; not a final CHV registry.';

ANALYZE iccm_work.iccm_chv_scope_input;
