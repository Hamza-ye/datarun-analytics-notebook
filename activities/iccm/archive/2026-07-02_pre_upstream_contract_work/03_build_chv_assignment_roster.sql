-- Build the ICCM/CHV assignment roster surface.
--
-- This table is intentionally a final/supporting surface, not an audit layer.
-- It contains normal assignment rows plus explicit no-assignment scope rows for
-- configured CHV teams that otherwise cannot participate in completeness.
-- Grain: one CHV team assignment/catchment scope. A CHV team can validly have
-- more than one active assignment/catchment row.

CREATE SCHEMA IF NOT EXISTS iccm_work;

DROP TABLE IF EXISTS iccm_work.chv_assignment_roster;

CREATE TABLE iccm_work.chv_assignment_roster AS
WITH chv_activity AS (
    SELECT
        a.id AS activity_id,
        a.uid AS activity_uid,
        a.code AS activity_code,
        a.name AS activity_name,
        a.disabled AS activity_disabled,
        a.start_date AS activity_start_date,
        a.end_date AS activity_end_date
    FROM public.activity a
    WHERE a.uid = 'ukOZze4TzAU'
),
team_base AS (
    SELECT
        ca.activity_id,
        ca.activity_uid,
        ca.activity_code,
        ca.activity_name,
        ca.activity_disabled,
        ca.activity_start_date,
        ca.activity_end_date,
        t.id AS chv_team_id,
        t.uid AS chv_team_uid,
        t.code AS chv_team_code,
        NULLIF(trim(t.code), '') AS chv_code_current,
        NULLIF(regexp_replace(t.code, '[^0-9]', '', 'g'), '') AS chv_code_digits,
        NULLIF(regexp_replace(lower(trim(t.code)), '\s+', '', 'g'), '') AS chv_team_code_norm,
        t.name AS chv_team_name,
        COALESCE(t.disabled, false) AS chv_team_disabled,
        t.description AS chv_team_description,
        t.created_date AS chv_team_created_date,
        t.last_modified_date AS chv_team_last_modified_date
    FROM public.team t
    JOIN chv_activity ca
        ON ca.activity_id = t.activity_id
),
team_user_rows AS (
    SELECT DISTINCT
        tu.team_id,
        tu.user_id,
        au.uid AS app_user_uid,
        au.login AS app_user_login,
        au.email AS app_user_email,
        au.mobile AS app_user_mobile,
        au.activated AS app_user_activated,
        NULLIF(trim(au.first_name), '') AS app_user_first_name,
        NULLIF(trim(concat_ws(' ', au.first_name, au.last_name)), '') AS app_user_name
    FROM junction_relations.junction_team_user tu
    LEFT JOIN public.app_user au
        ON au.id = tu.user_id
),
team_user_rollup AS (
    SELECT
        tur.team_id,
        count(*) AS team_user_count,
        count(*) FILTER (WHERE COALESCE(tur.app_user_activated, false)) AS team_activated_user_count,
        string_agg(tur.user_id, ' | ' ORDER BY tur.user_id) AS team_user_ids,
        string_agg(tur.app_user_uid, ' | ' ORDER BY tur.app_user_uid) AS team_user_uids,
        string_agg(tur.app_user_login, ' | ' ORDER BY tur.app_user_login) AS team_user_logins,
        string_agg(tur.app_user_first_name, ' | ' ORDER BY tur.app_user_first_name)
            FILTER (WHERE tur.app_user_first_name IS NOT NULL) AS team_user_first_names,
        string_agg(COALESCE(tur.app_user_name, tur.app_user_login, tur.app_user_uid, tur.user_id), ' | '
            ORDER BY COALESCE(tur.app_user_name, tur.app_user_login, tur.app_user_uid, tur.user_id)) AS team_user_labels,
        string_agg(tur.app_user_mobile, ' | ' ORDER BY tur.app_user_mobile) AS team_user_mobiles
    FROM team_user_rows tur
    GROUP BY tur.team_id
),
team_code_counts AS (
    SELECT
        tb.chv_team_code_norm,
        count(*) AS team_code_count
    FROM team_base tb
    WHERE tb.chv_team_code_norm IS NOT NULL
    GROUP BY tb.chv_team_code_norm
),
assignment_counts AS (
    SELECT
        ass.team_id,
        count(*) AS team_assignment_count,
        count(*) FILTER (WHERE COALESCE(ass.deleted, false) = false) AS team_active_assignment_count,
        count(*) FILTER (WHERE COALESCE(ass.deleted, false) = true) AS team_deleted_assignment_count
    FROM public.assignment ass
    JOIN chv_activity ca
        ON ca.activity_id = ass.activity_id
    GROUP BY ass.team_id
),
assignment_rows AS (
    SELECT
        tb.*,
        ass.id AS assignment_id,
        ass.uid AS assignment_uid,
        ass.code AS assignment_code,
        ass.name AS assignment_name,
        ass.path AS assignment_path,
        ass.forms AS assignment_forms,
        ass.level AS assignment_level,
        ass.status AS assignment_status,
        COALESCE(ass.deleted, false) AS assignment_deleted,
        ass.deleted_at AS assignment_deleted_at,
        ass.parent_id AS assignment_parent_id,
        ass.start_day AS assignment_start_day,
        ass.created_date AS assignment_created_date,
        ass.last_modified_date AS assignment_last_modified_date,
        ass.last_submitted_by AS assignment_last_submitted_by,
        ou.id AS catchment_org_unit_id,
        ou.uid AS catchment_org_unit_uid,
        ou.code AS catchment_org_unit_code,
        ou.name AS catchment_org_unit_name,
        ou.level AS catchment_org_unit_level,
        ou.path AS catchment_org_unit_path,
        ou.parent_id AS catchment_parent_org_unit_id,
        p1.uid AS catchment_parent_org_unit_uid,
        p1.code AS catchment_parent_org_unit_code,
        p1.name AS catchment_parent_org_unit_name,
        p1.level AS catchment_parent_org_unit_level,
        p2.uid AS catchment_grandparent_org_unit_uid,
        p2.code AS catchment_grandparent_org_unit_code,
        p2.name AS catchment_grandparent_org_unit_name,
        p2.level AS catchment_grandparent_org_unit_level,
        p3.uid AS catchment_great_grandparent_org_unit_uid,
        p3.code AS catchment_great_grandparent_org_unit_code,
        p3.name AS catchment_great_grandparent_org_unit_name,
        p3.level AS catchment_great_grandparent_org_unit_level,
        p4.uid AS catchment_root_org_unit_uid,
        p4.code AS catchment_root_org_unit_code,
        p4.name AS catchment_root_org_unit_name,
        p4.level AS catchment_root_org_unit_level
    FROM team_base tb
    LEFT JOIN public.assignment ass
        ON ass.team_id = tb.chv_team_id
        AND ass.activity_id = tb.activity_id
    LEFT JOIN public.org_unit ou
        ON ou.id = ass.org_unit_id
    LEFT JOIN public.org_unit p1
        ON p1.id = ou.parent_id
    LEFT JOIN public.org_unit p2
        ON p2.id = p1.parent_id
    LEFT JOIN public.org_unit p3
        ON p3.id = p2.parent_id
    LEFT JOIN public.org_unit p4
        ON p4.id = p3.parent_id
),
with_rollups AS (
    SELECT
        ar.*,
        CASE
            WHEN ar.catchment_org_unit_level = 3 THEN ar.catchment_org_unit_uid
            WHEN ar.catchment_parent_org_unit_level = 3 THEN ar.catchment_parent_org_unit_uid
            WHEN ar.catchment_grandparent_org_unit_level = 3 THEN ar.catchment_grandparent_org_unit_uid
            WHEN ar.catchment_great_grandparent_org_unit_level = 3 THEN ar.catchment_great_grandparent_org_unit_uid
            WHEN ar.catchment_root_org_unit_level = 3 THEN ar.catchment_root_org_unit_uid
        END AS district_org_unit_uid,
        CASE
            WHEN ar.catchment_org_unit_level = 3 THEN ar.catchment_org_unit_code
            WHEN ar.catchment_parent_org_unit_level = 3 THEN ar.catchment_parent_org_unit_code
            WHEN ar.catchment_grandparent_org_unit_level = 3 THEN ar.catchment_grandparent_org_unit_code
            WHEN ar.catchment_great_grandparent_org_unit_level = 3 THEN ar.catchment_great_grandparent_org_unit_code
            WHEN ar.catchment_root_org_unit_level = 3 THEN ar.catchment_root_org_unit_code
        END AS district_org_unit_code,
        CASE
            WHEN ar.catchment_org_unit_level = 3 THEN ar.catchment_org_unit_name
            WHEN ar.catchment_parent_org_unit_level = 3 THEN ar.catchment_parent_org_unit_name
            WHEN ar.catchment_grandparent_org_unit_level = 3 THEN ar.catchment_grandparent_org_unit_name
            WHEN ar.catchment_great_grandparent_org_unit_level = 3 THEN ar.catchment_great_grandparent_org_unit_name
            WHEN ar.catchment_root_org_unit_level = 3 THEN ar.catchment_root_org_unit_name
        END AS district_org_unit_name,
        CASE
            WHEN ar.catchment_org_unit_level = 2 THEN ar.catchment_org_unit_uid
            WHEN ar.catchment_parent_org_unit_level = 2 THEN ar.catchment_parent_org_unit_uid
            WHEN ar.catchment_grandparent_org_unit_level = 2 THEN ar.catchment_grandparent_org_unit_uid
            WHEN ar.catchment_great_grandparent_org_unit_level = 2 THEN ar.catchment_great_grandparent_org_unit_uid
            WHEN ar.catchment_root_org_unit_level = 2 THEN ar.catchment_root_org_unit_uid
        END AS governorate_org_unit_uid,
        CASE
            WHEN ar.catchment_org_unit_level = 2 THEN ar.catchment_org_unit_code
            WHEN ar.catchment_parent_org_unit_level = 2 THEN ar.catchment_parent_org_unit_code
            WHEN ar.catchment_grandparent_org_unit_level = 2 THEN ar.catchment_grandparent_org_unit_code
            WHEN ar.catchment_great_grandparent_org_unit_level = 2 THEN ar.catchment_great_grandparent_org_unit_code
            WHEN ar.catchment_root_org_unit_level = 2 THEN ar.catchment_root_org_unit_code
        END AS governorate_org_unit_code,
        CASE
            WHEN ar.catchment_org_unit_level = 2 THEN ar.catchment_org_unit_name
            WHEN ar.catchment_parent_org_unit_level = 2 THEN ar.catchment_parent_org_unit_name
            WHEN ar.catchment_grandparent_org_unit_level = 2 THEN ar.catchment_grandparent_org_unit_name
            WHEN ar.catchment_great_grandparent_org_unit_level = 2 THEN ar.catchment_great_grandparent_org_unit_name
            WHEN ar.catchment_root_org_unit_level = 2 THEN ar.catchment_root_org_unit_name
        END AS governorate_org_unit_name
    FROM assignment_rows ar
),
catchment_assignment_counts AS (
    SELECT
        wr.catchment_org_unit_uid,
        count(*) FILTER (
            WHERE wr.assignment_uid IS NOT NULL
              AND COALESCE(wr.assignment_deleted, false) = false
        ) AS catchment_active_chv_assignment_count
    FROM with_rollups wr
    GROUP BY wr.catchment_org_unit_uid
)
SELECT
    wr.activity_id,
    wr.activity_uid,
    wr.activity_code,
    wr.activity_name,
    wr.activity_disabled,
    wr.activity_start_date,
    wr.activity_end_date,
    CASE
        WHEN wr.assignment_uid IS NULL THEN 'team_without_assignment'
        ELSE 'assignment'
    END AS assignment_scope_type,
    COALESCE(wr.assignment_uid, 'team_without_assignment:' || wr.chv_team_uid) AS assignment_scope_key,
    wr.assignment_id,
    wr.assignment_uid,
    wr.assignment_code,
    wr.assignment_name,
    wr.assignment_path,
    wr.assignment_forms,
    wr.assignment_level,
    wr.assignment_status,
    wr.assignment_deleted,
    wr.assignment_deleted_at,
    wr.assignment_parent_id,
    wr.assignment_start_day,
    wr.assignment_created_date,
    wr.assignment_last_modified_date,
    wr.assignment_last_submitted_by,
    wr.chv_team_id,
    wr.chv_team_uid,
    wr.chv_team_code,
    wr.chv_code_current,
    wr.chv_code_digits,
    wr.chv_team_code_norm,
    wr.chv_team_name,
    wr.chv_team_disabled,
    wr.chv_team_description,
    wr.chv_team_created_date,
    wr.chv_team_last_modified_date,
    wr.catchment_org_unit_id,
    wr.catchment_org_unit_uid,
    wr.catchment_org_unit_code,
    wr.catchment_org_unit_name,
    wr.catchment_org_unit_level,
    wr.catchment_org_unit_path,
    wr.catchment_parent_org_unit_id,
    wr.catchment_parent_org_unit_uid,
    wr.catchment_parent_org_unit_code,
    wr.catchment_parent_org_unit_name,
    wr.catchment_parent_org_unit_level,
    wr.catchment_grandparent_org_unit_uid,
    wr.catchment_grandparent_org_unit_code,
    wr.catchment_grandparent_org_unit_name,
    wr.catchment_grandparent_org_unit_level,
    wr.catchment_great_grandparent_org_unit_uid,
    wr.catchment_great_grandparent_org_unit_code,
    wr.catchment_great_grandparent_org_unit_name,
    wr.catchment_great_grandparent_org_unit_level,
    wr.catchment_root_org_unit_uid,
    wr.catchment_root_org_unit_code,
    wr.catchment_root_org_unit_name,
    wr.catchment_root_org_unit_level,
    wr.district_org_unit_uid,
    wr.district_org_unit_code,
    wr.district_org_unit_name,
    wr.governorate_org_unit_uid,
    wr.governorate_org_unit_code,
    wr.governorate_org_unit_name,
    COALESCE(tur.team_user_count, 0) AS team_user_count,
    COALESCE(tur.team_activated_user_count, 0) AS team_activated_user_count,
    tur.team_user_ids,
    tur.team_user_uids,
    tur.team_user_logins,
    tur.team_user_first_names,
    tur.team_user_labels,
    tur.team_user_mobiles,
    COALESCE(ac.team_assignment_count, 0) AS team_assignment_count,
    COALESCE(ac.team_active_assignment_count, 0) AS team_active_assignment_count,
    COALESCE(ac.team_deleted_assignment_count, 0) AS team_deleted_assignment_count,
    COALESCE(cac.catchment_active_chv_assignment_count, 0) AS catchment_active_chv_assignment_count,
    wr.assignment_uid IS NOT NULL AS assignment_present_flag,
    wr.assignment_uid IS NOT NULL AND COALESCE(wr.assignment_deleted, false) = false AS assignment_active_flag,
    wr.assignment_uid IS NOT NULL
        AND COALESCE(wr.assignment_deleted, false) = false
        AND COALESCE(wr.chv_team_disabled, false) = false AS roster_active_flag,
    wr.assignment_uid IS NULL AS team_without_assignment_flag,
    COALESCE(tur.team_user_count, 0) > 0 AS team_has_user_flag,
    COALESCE(tur.team_user_count, 0) > 1 AS team_many_users_flag,
    COALESCE(tur.team_activated_user_count, 0) > 1 AS team_many_activated_users_flag,
    COALESCE(tcc.team_code_count, 0) > 1 AS team_code_duplicate_flag,
    wr.catchment_org_unit_uid IS NULL AS catchment_missing_flag,
    wr.district_org_unit_uid IS NULL AND wr.assignment_uid IS NOT NULL AS district_missing_flag,
    wr.governorate_org_unit_uid IS NULL AND wr.assignment_uid IS NOT NULL AS governorate_missing_flag,
    COALESCE(ac.team_active_assignment_count, 0) > 1 AS team_many_active_assignments_flag,
    COALESCE(cac.catchment_active_chv_assignment_count, 0) > 1 AS catchment_many_active_chv_assignments_flag,
    now() AS built_at
FROM with_rollups wr
LEFT JOIN team_user_rollup tur
    ON tur.team_id = wr.chv_team_id
LEFT JOIN team_code_counts tcc
    ON tcc.chv_team_code_norm = wr.chv_team_code_norm
LEFT JOIN assignment_counts ac
    ON ac.team_id = wr.chv_team_id
LEFT JOIN catchment_assignment_counts cac
    ON cac.catchment_org_unit_uid = wr.catchment_org_unit_uid;

CREATE UNIQUE INDEX chv_assignment_roster_scope_key_uidx
    ON iccm_work.chv_assignment_roster (assignment_scope_key);

CREATE UNIQUE INDEX chv_assignment_roster_assignment_uid_uidx
    ON iccm_work.chv_assignment_roster (assignment_uid)
    WHERE assignment_uid IS NOT NULL;

CREATE INDEX chv_assignment_roster_team_idx
    ON iccm_work.chv_assignment_roster (chv_team_uid);

CREATE INDEX chv_assignment_roster_catchment_idx
    ON iccm_work.chv_assignment_roster (catchment_org_unit_uid);

CREATE INDEX chv_assignment_roster_district_idx
    ON iccm_work.chv_assignment_roster (district_org_unit_uid);

CREATE INDEX chv_assignment_roster_flags_idx
    ON iccm_work.chv_assignment_roster (
        assignment_scope_type,
        assignment_active_flag,
        roster_active_flag,
        catchment_missing_flag
    );

COMMENT ON TABLE iccm_work.chv_assignment_roster IS
    'Current-system ICCM/CHV roster: CHV team assignment scopes, catchments, hierarchy rollups, user enrichment, and quality flags.';

ANALYZE iccm_work.chv_assignment_roster;
