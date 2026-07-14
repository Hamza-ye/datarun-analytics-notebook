-- Build the MVP routine MU -> HF authority input.
--
-- Scope:
-- - routine receipt lane: malariaunits_hfs / hf_receipt_902
-- - one row per active malariaunits_hfs assignment that is allowed to submit
--   hf_receipt_902 by both assignment.forms and team.form_permissions
--
-- This is a narrow authority input, not a full audit surface. It uses public
-- source tables directly:
-- - assignment.org_unit_id gives the routine HF target.
-- - assignment.forms + team.form_permissions define receipt form eligibility.
-- - team_user -> user_group_users gives the submitting team's MU staff group.
-- - org_unit_group.properties_map gives the MU org_unit key.

CREATE SCHEMA IF NOT EXISTS supply_work;

DROP TABLE IF EXISTS supply_work.supply_routine_mu_authority_input;

CREATE TABLE supply_work.supply_routine_mu_authority_input AS
WITH routine_scope AS (
    SELECT
        a.id AS activity_id,
        a.uid AS activity_uid,
        a.code AS activity_code,
        dt.uid AS template_uid,
        dt.code AS template_code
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
        mug.user_group_mu_match_method
    FROM routine_scope rs
    JOIN public.team t
        ON t.activity_id = rs.activity_id
       AND NOT COALESCE(t.disabled, false)
    LEFT JOIN public.team_user tu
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
        count(DISTINCT app_user_uid) FILTER (WHERE app_user_uid IS NOT NULL)
            AS team_user_count,
        count(DISTINCT user_group_uid) FILTER (WHERE user_group_uid IS NOT NULL)
            AS mu_user_group_count,
        count(DISTINCT mu_org_unit_uid) FILTER (WHERE mu_org_unit_uid IS NOT NULL)
            AS mu_org_unit_count,
        min(app_user_uid) FILTER (WHERE app_user_uid IS NOT NULL) AS app_user_uid,
        min(app_user_login) FILTER (WHERE app_user_login IS NOT NULL)
            AS app_user_login,
        min(user_group_code) FILTER (WHERE user_group_code IS NOT NULL)
            AS mu_user_group_code,
        min(user_group_name) FILTER (WHERE user_group_name IS NOT NULL)
            AS mu_user_group_name,
        min(org_unit_group_code) FILTER (WHERE org_unit_group_code IS NOT NULL)
            AS mu_org_unit_group_code,
        min(org_unit_group_name) FILTER (WHERE org_unit_group_name IS NOT NULL)
            AS mu_org_unit_group_name,
        min(mu_org_unit_uid) FILTER (WHERE mu_org_unit_uid IS NOT NULL)
            AS mu_org_unit_uid,
        min(mu_org_unit_code) FILTER (WHERE mu_org_unit_code IS NOT NULL)
            AS mu_org_unit_code,
        min(mu_org_unit_name) FILTER (WHERE mu_org_unit_name IS NOT NULL)
            AS mu_org_unit_name,
        min(user_group_mu_match_method)
            FILTER (WHERE user_group_mu_match_method IS NOT NULL)
            AS mu_context_match_method
    FROM routine_team_users
    GROUP BY team_uid, team_code, team_name
),
hf_registry AS (
    SELECT
        hf_code::text AS hf_code,
        min(hf_name) AS hf_name
    FROM dims.dim_health_facilities
    GROUP BY hf_code::text
),
target_mu_evidence AS (
    SELECT
        gm.org_unit_id,
        count(DISTINCT mou.mu_org_unit_uid)
            FILTER (WHERE mou.mu_org_unit_uid IS NOT NULL)
            AS target_mu_org_unit_count,
        min(mou.org_unit_group_code)
            FILTER (WHERE mou.org_unit_group_code IS NOT NULL)
            AS target_mu_org_unit_group_code,
        min(mou.org_unit_group_name)
            FILTER (WHERE mou.org_unit_group_name IS NOT NULL)
            AS target_mu_org_unit_group_name,
        min(mou.mu_org_unit_uid)
            FILTER (WHERE mou.mu_org_unit_uid IS NOT NULL)
            AS target_mu_org_unit_uid,
        min(mou.mu_org_unit_code)
            FILTER (WHERE mou.mu_org_unit_code IS NOT NULL)
            AS target_mu_org_unit_code,
        min(mou.mu_org_unit_name)
            FILTER (WHERE mou.mu_org_unit_name IS NOT NULL)
            AS target_mu_org_unit_name
    FROM public.org_unit_group_members gm
    LEFT JOIN mu_org_unit mou
        ON mou.org_unit_group_id = gm.group_id
    GROUP BY gm.org_unit_id
),
target_assignment AS (
    SELECT
        rs.activity_uid,
        rs.activity_code,
        rs.template_uid,
        rs.template_code,
        ass.uid AS assignment_uid,
        t.uid AS team_uid,
        t.code AS team_code,
        ou.uid AS target_org_unit_uid,
        ou.code AS target_org_unit_code,
        ou.name AS target_org_unit_name,
        COALESCE(hf.hf_code, ou.code::text) AS target_hf_code,
        COALESCE(hf.hf_name, ou.name) AS target_hf_name,
        CASE
            WHEN hf.hf_code IS NOT NULL THEN 'dims_hf_code'
            WHEN ou.code IS NOT NULL THEN 'platform_org_unit_code_mvp_bridge'
            ELSE 'unresolved'
        END AS target_hf_match_method,
        CASE
            WHEN hf.hf_code IS NOT NULL THEN 'valid'
            WHEN ou.code IS NOT NULL THEN 'valid_with_warning'
            ELSE 'unresolved'
        END AS target_hf_status,
        COALESCE(tme.target_mu_org_unit_count, 0) AS target_mu_org_unit_count,
        tme.target_mu_org_unit_group_code,
        tme.target_mu_org_unit_group_name,
        tme.target_mu_org_unit_uid,
        tme.target_mu_org_unit_code,
        tme.target_mu_org_unit_name
    FROM routine_scope rs
    JOIN public.assignment ass
        ON ass.activity_id = rs.activity_id
    LEFT JOIN public.team t
        ON t.id = ass.team_id
    LEFT JOIN public.org_unit ou
        ON ou.id = ass.org_unit_id
    LEFT JOIN hf_registry hf
        ON hf.hf_code = ou.code::text
    LEFT JOIN target_mu_evidence tme
        ON tme.org_unit_id = ou.id
    WHERE NOT COALESCE(ass.deleted, false)
      AND NOT COALESCE(t.disabled, false)
      AND COALESCE(NULLIF(ass.forms, '')::jsonb, '[]'::jsonb) ? rs.template_uid
      AND EXISTS (
          SELECT 1
          FROM jsonb_array_elements(
              COALESCE(NULLIF(t.form_permissions, '')::jsonb, '[]'::jsonb)
          ) AS fp(form_permission)
          WHERE fp.form_permission ->> 'form' = rs.template_uid
            AND COALESCE(fp.form_permission -> 'permissions', '[]'::jsonb)
                ? 'ADD_SUBMISSIONS'
      )
),
resolved AS (
    SELECT
        ta.*,
        tme.app_user_uid,
        tme.app_user_login,
        tme.mu_user_group_code,
        tme.mu_user_group_name,
        tme.mu_org_unit_group_code,
        tme.mu_org_unit_group_name,
        tme.mu_org_unit_uid,
        tme.mu_org_unit_code,
        tme.mu_org_unit_name,
        CASE
            WHEN COALESCE(tme.team_user_count, 0) = 0 THEN 'no_team_user'
            WHEN COALESCE(tme.mu_user_group_count, 0) = 0 THEN 'no_mu_user_group'
            WHEN tme.mu_org_unit_count = 1 THEN 'valid'
            ELSE 'ambiguous'
        END AS mu_context_status,
        tme.mu_context_match_method
    FROM target_assignment ta
    LEFT JOIN team_mu_evidence tme
        ON tme.team_uid = ta.team_uid
)
SELECT
    md5(ta.activity_uid || ':' || ta.template_uid || ':' || ta.assignment_uid)
        AS authority_input_key,
    'routine_mu_hf'::text AS authority_slice,
    ta.activity_uid,
    ta.activity_code,
    ta.template_uid,
    ta.template_code,
    ta.assignment_uid,
    ta.team_uid,
    ta.team_code,
    ta.app_user_uid,
    ta.app_user_login,
    ta.mu_user_group_code,
    ta.mu_user_group_name,
    ta.mu_org_unit_group_code,
    ta.mu_org_unit_group_name,
    ta.mu_org_unit_uid,
    ta.mu_org_unit_code,
    ta.mu_org_unit_name,
    ta.target_org_unit_uid,
    ta.target_org_unit_code,
    ta.target_org_unit_name,
    ta.target_hf_code,
    ta.target_hf_name,
    ta.target_hf_match_method,
    ta.target_mu_org_unit_group_code,
    ta.target_mu_org_unit_uid,
    ta.target_mu_org_unit_code,
    ta.mu_context_status,
    ta.target_hf_status,
    CASE
        WHEN ta.target_mu_org_unit_count > 1 THEN 'ambiguous_target_mu_catchment'
        WHEN ta.target_mu_org_unit_uid IS NULL THEN 'no_target_mu_catchment'
        WHEN ta.mu_org_unit_uid IS NULL THEN 'no_team_mu_context'
        WHEN ta.target_mu_org_unit_uid = ta.mu_org_unit_uid THEN 'same_mu'
        ELSE 'cross_mu_route'
    END AS route_context_status,
    ta.mu_context_match_method,
    CASE
        WHEN ta.mu_context_status = 'valid'
          AND ta.target_hf_status = 'valid'
          AND ta.target_mu_org_unit_uid = ta.mu_org_unit_uid
            THEN 'valid'
        WHEN ta.mu_context_status = 'valid'
          AND ta.target_hf_status IN ('valid', 'valid_with_warning')
            THEN 'valid_with_warning'
        ELSE 'unresolved'
    END AS authority_status,
    'public.assignment.forms + public.team.form_permissions + public.team_user:user_group_users:org_unit_group.properties_map'::text
        AS authority_source
FROM resolved ta;

CREATE UNIQUE INDEX supply_routine_mu_authority_input_key_idx
    ON supply_work.supply_routine_mu_authority_input (authority_input_key);

CREATE INDEX supply_routine_mu_authority_input_assignment_idx
    ON supply_work.supply_routine_mu_authority_input (assignment_uid);

CREATE INDEX supply_routine_mu_authority_input_mu_hf_idx
    ON supply_work.supply_routine_mu_authority_input (
        mu_org_unit_uid,
        target_hf_code
    );

COMMENT ON TABLE supply_work.supply_routine_mu_authority_input IS
    'MVP routine MU -> HF authority input. One row per active malariaunits_hfs assignment; narrow surface for learning and review.';
