-- Profile unresolved ICCM TFC -> CHV targets.
--
-- Purpose:
-- Inspect target CHV org units that are present in current TFC assignment
-- evidence but do not bridge to an enabled current CHV team-position by the
-- explicit normalized-code bridge rule.
--
-- This is read-only. It is evidence for the ICCM second-slice stress-test authority
-- questions; it does not patch, bridge, or promote these rows.
--
-- Code comparisons in this profile are explicit bridge probes for the CHV
-- domain-code question. They are not platform entity selectors.

\pset null 'NULL'

\echo '1) Unresolved TFC target rows'
SELECT
    ai.tfc_team_code,
    ai.tfc_team_name,
    ai.tfc_app_user_first_names,
    ai.tfc_assignment_uid,
    ai.target_chv_org_unit_code,
    ai.target_chv_code_norm,
    ai.target_chv_org_unit_name,
    ai.target_parent_district_org_unit_code,
    ai.target_parent_district_org_unit_name,
    ai.assignment_status
FROM iccm_work.iccm_tfc_chv_authority_input ai
WHERE ai.bridge_quality_status = 'unresolved_no_chv_team_code_match'
ORDER BY ai.tfc_team_code, ai.target_chv_code_norm;

\echo '2) Summary by target district and TFC'
SELECT
    ai.target_parent_district_org_unit_code,
    ai.target_parent_district_org_unit_name,
    ai.tfc_team_code,
    ai.tfc_team_name,
    count(*) AS unresolved_targets
FROM iccm_work.iccm_tfc_chv_authority_input ai
WHERE ai.bridge_quality_status = 'unresolved_no_chv_team_code_match'
GROUP BY
    ai.target_parent_district_org_unit_code,
    ai.target_parent_district_org_unit_name,
    ai.tfc_team_code,
    ai.tfc_team_name
ORDER BY unresolved_targets DESC, ai.target_parent_district_org_unit_code, ai.tfc_team_code;

\echo '3) Legacy monthly continuity in iccm.chv_malaria_data'
WITH unresolved AS (
    SELECT DISTINCT target_chv_code_norm
    FROM iccm_work.iccm_tfc_chv_authority_input
    WHERE bridge_quality_status = 'unresolved_no_chv_team_code_match'
),
legacy AS (
    SELECT
        regexp_replace(cmd.chv_code::text, '[^0-9]', '', 'g') AS chv_code_norm,
        cmd.*
    FROM iccm.chv_malaria_data cmd
)
SELECT
    u.target_chv_code_norm,
    count(l.*) AS legacy_rows,
    count(DISTINCT l.district_code) FILTER (WHERE l.district_code IS NOT NULL)
        AS legacy_district_count,
    string_agg(DISTINCT l.district_code::text, ' | ' ORDER BY l.district_code::text)
        FILTER (WHERE l.district_code IS NOT NULL) AS legacy_district_codes,
    string_agg(DISTINCT l.district_name, ' | ' ORDER BY l.district_name)
        FILTER (WHERE l.district_name IS NOT NULL) AS legacy_district_names,
    string_agg(DISTINCT l.chv_full_name, ' | ' ORDER BY l.chv_full_name)
        FILTER (WHERE l.chv_full_name IS NOT NULL) AS legacy_chv_names,
    min(l.period_start_date) AS first_legacy_period,
    max(l.period_start_date) AS last_legacy_period
FROM unresolved u
LEFT JOIN legacy l
    ON l.chv_code_norm = u.target_chv_code_norm
GROUP BY u.target_chv_code_norm
ORDER BY u.target_chv_code_norm;

\echo '4) Target org-unit position and same-code org-unit counterparts'
WITH unresolved AS (
    SELECT DISTINCT
        ai.target_chv_org_unit_uid,
        ai.target_chv_org_unit_code,
        ai.target_chv_code_norm,
        ai.target_chv_org_unit_name
    FROM iccm_work.iccm_tfc_chv_authority_input ai
    WHERE ai.bridge_quality_status = 'unresolved_no_chv_team_code_match'
),
org_candidates AS (
    SELECT
        u.target_chv_code_norm,
        u.target_chv_org_unit_uid,
        u.target_chv_org_unit_code,
        u.target_chv_org_unit_name,
        CASE
            WHEN ou.uid = u.target_chv_org_unit_uid THEN 'target_org_unit'
            WHEN ou.code = u.target_chv_code_norm THEN 'same_code_without_leading_9'
            WHEN ou.code = u.target_chv_org_unit_code THEN 'same_code_with_leading_9'
            ELSE 'other'
        END AS org_candidate_type,
        ou.uid AS org_unit_uid,
        ou.code AS org_unit_code,
        ou.name AS org_unit_name,
        ou.level AS org_unit_level,
        ou.path AS org_unit_path,
        p1.code AS parent_code,
        p1.name AS parent_name,
        p1.level AS parent_level,
        p2.code AS grandparent_code,
        p2.name AS grandparent_name,
        p2.level AS grandparent_level,
        p3.code AS great_grandparent_code,
        p3.name AS great_grandparent_name,
        p3.level AS great_grandparent_level,
        ou.created_date,
        ou.last_modified_date
    FROM unresolved u
    JOIN public.org_unit ou
        ON ou.uid = u.target_chv_org_unit_uid
        OR ou.code = u.target_chv_code_norm
        OR ou.code = u.target_chv_org_unit_code
    LEFT JOIN public.org_unit p1
        ON p1.id = ou.parent_id
    LEFT JOIN public.org_unit p2
        ON p2.id = p1.parent_id
    LEFT JOIN public.org_unit p3
        ON p3.id = p2.parent_id
)
SELECT *
FROM org_candidates
ORDER BY target_chv_code_norm, org_candidate_type, org_unit_code;

\echo '5) Team candidates by normalized code, raw target code, or exact name'
WITH unresolved AS (
    SELECT DISTINCT
        ai.target_chv_org_unit_code,
        ai.target_chv_code_norm,
        ai.target_chv_org_unit_name
    FROM iccm_work.iccm_tfc_chv_authority_input ai
    WHERE ai.bridge_quality_status = 'unresolved_no_chv_team_code_match'
),
team_user_rollup AS (
    SELECT
        tu.team_id,
        count(*) AS team_user_rows,
        count(*) FILTER (WHERE COALESCE(au.activated, false)) AS activated_user_rows,
        string_agg(DISTINCT NULLIF(trim(au.first_name), ''), ' | ' ORDER BY NULLIF(trim(au.first_name), ''))
            FILTER (WHERE NULLIF(trim(au.first_name), '') IS NOT NULL) AS app_user_first_names,
        string_agg(DISTINCT au.login, ' | ' ORDER BY au.login)
            FILTER (WHERE au.login IS NOT NULL) AS app_user_logins
    FROM junction_relations.junction_team_user tu
    LEFT JOIN public.app_user au
        ON au.id = tu.user_id
    GROUP BY tu.team_id
)
SELECT
    u.target_chv_code_norm,
    u.target_chv_org_unit_code,
    u.target_chv_org_unit_name,
    CASE
        WHEN t.code = u.target_chv_code_norm THEN 'team_code_matches_normalized_target'
        WHEN t.code = u.target_chv_org_unit_code THEN 'team_code_matches_raw_target'
        WHEN NULLIF(trim(t.name), '') = NULLIF(trim(u.target_chv_org_unit_name), '')
            THEN 'team_name_matches_target_org_unit_name'
        ELSE 'other'
    END AS team_candidate_type,
    t.uid AS team_uid,
    t.code AS team_code,
    t.name AS team_name,
    COALESCE(t.disabled, false) AS team_disabled,
    a.uid AS team_activity_uid,
    a.code AS team_activity_code,
    a.name AS team_activity_name,
    COALESCE(tur.team_user_rows, 0) AS team_user_rows,
    COALESCE(tur.activated_user_rows, 0) AS activated_user_rows,
    tur.app_user_first_names,
    tur.app_user_logins,
    t.form_permissions,
    t.created_date,
    t.last_modified_date
FROM unresolved u
JOIN public.team t
    ON t.code = u.target_chv_code_norm
    OR t.code = u.target_chv_org_unit_code
    OR NULLIF(trim(t.name), '') = NULLIF(trim(u.target_chv_org_unit_name), '')
LEFT JOIN public.activity a
    ON a.id = t.activity_id
LEFT JOIN team_user_rollup tur
    ON tur.team_id = t.id
ORDER BY u.target_chv_code_norm, team_candidate_type, team_code, team_uid;

\echo '6) Assignments where candidate teams are actors'
WITH unresolved AS (
    SELECT DISTINCT
        ai.target_chv_org_unit_code,
        ai.target_chv_code_norm,
        ai.target_chv_org_unit_name
    FROM iccm_work.iccm_tfc_chv_authority_input ai
    WHERE ai.bridge_quality_status = 'unresolved_no_chv_team_code_match'
),
candidate_team AS (
    SELECT DISTINCT
        u.target_chv_code_norm,
        t.id AS team_id
    FROM unresolved u
    JOIN public.team t
        ON t.code = u.target_chv_code_norm
        OR t.code = u.target_chv_org_unit_code
        OR NULLIF(trim(t.name), '') = NULLIF(trim(u.target_chv_org_unit_name), '')
)
SELECT
    ct.target_chv_code_norm,
    t.code AS team_code,
    t.name AS team_name,
    COALESCE(t.disabled, false) AS team_disabled,
    ta.uid AS team_activity_uid,
    ta.code AS team_activity_code,
    ta.name AS team_activity_name,
    ass.uid AS assignment_uid,
    COALESCE(ass.deleted, false) AS assignment_deleted,
    ass.status AS assignment_status,
    ass.forms AS assignment_forms,
    aa.uid AS assignment_activity_uid,
    aa.code AS assignment_activity_code,
    aa.name AS assignment_activity_name,
    ou.uid AS assignment_org_unit_uid,
    ou.code AS assignment_org_unit_code,
    ou.name AS assignment_org_unit_name,
    ou.level AS assignment_org_unit_level,
    p1.code AS assignment_parent_code,
    p1.name AS assignment_parent_name,
    p1.level AS assignment_parent_level,
    p2.code AS assignment_grandparent_code,
    p2.name AS assignment_grandparent_name,
    p2.level AS assignment_grandparent_level,
    ass.start_day,
    ass.created_date,
    ass.last_modified_date
FROM candidate_team ct
JOIN public.team t
    ON t.id = ct.team_id
LEFT JOIN public.activity ta
    ON ta.id = t.activity_id
LEFT JOIN public.assignment ass
    ON ass.team_id = t.id
LEFT JOIN public.activity aa
    ON aa.id = ass.activity_id
LEFT JOIN public.org_unit ou
    ON ou.id = ass.org_unit_id
LEFT JOIN public.org_unit p1
    ON p1.id = ou.parent_id
LEFT JOIN public.org_unit p2
    ON p2.id = p1.parent_id
ORDER BY ct.target_chv_code_norm, COALESCE(ass.deleted, false), aa.code, ass.uid;

\echo '7) Assignments where unresolved target org unit is the assigned target'
WITH unresolved AS (
    SELECT DISTINCT target_chv_org_unit_uid, target_chv_code_norm
    FROM iccm_work.iccm_tfc_chv_authority_input
    WHERE bridge_quality_status = 'unresolved_no_chv_team_code_match'
)
SELECT
    u.target_chv_code_norm,
    ass.uid AS assignment_uid,
    COALESCE(ass.deleted, false) AS assignment_deleted,
    ass.status AS assignment_status,
    ass.forms AS assignment_forms,
    a.uid AS assignment_activity_uid,
    a.code AS assignment_activity_code,
    a.name AS assignment_activity_name,
    t.uid AS actor_team_uid,
    t.code AS actor_team_code,
    t.name AS actor_team_name,
    COALESCE(t.disabled, false) AS actor_team_disabled,
    ass.start_day,
    ass.created_date,
    ass.last_modified_date
FROM unresolved u
JOIN public.org_unit ou
    ON ou.uid = u.target_chv_org_unit_uid
JOIN public.assignment ass
    ON ass.org_unit_id = ou.id
LEFT JOIN public.activity a
    ON a.id = ass.activity_id
LEFT JOIN public.team t
    ON t.id = ass.team_id
ORDER BY u.target_chv_code_norm, COALESCE(ass.deleted, false), a.code, actor_team_code, ass.uid;

\echo '8) Data submissions where unresolved CHV code appears as actor or target'
WITH unresolved AS (
    SELECT DISTINCT
        target_chv_org_unit_uid,
        target_chv_org_unit_code,
        target_chv_code_norm
    FROM iccm_work.iccm_tfc_chv_authority_input
    WHERE bridge_quality_status = 'unresolved_no_chv_team_code_match'
),
submission_hits AS (
    SELECT
        u.target_chv_code_norm,
        CASE
            WHEN ds.team_code = u.target_chv_code_norm THEN 'submission_actor_team_code_matches_normalized_target'
            WHEN ds.team_code = u.target_chv_org_unit_code THEN 'submission_actor_team_code_matches_raw_target'
            WHEN ds.org_unit_uid = u.target_chv_org_unit_uid THEN 'submission_target_org_unit_uid_matches'
            WHEN ds.org_unit_code = u.target_chv_org_unit_code THEN 'submission_target_org_unit_code_matches_raw_target'
            WHEN ds.org_unit_code = u.target_chv_code_norm THEN 'submission_target_org_unit_code_matches_normalized_target'
            ELSE 'other'
        END AS submission_match_type,
        ds.uid AS submission_uid,
        ds.serial_number,
        ds.status AS submission_status,
        COALESCE(ds.deleted, false) AS submission_deleted,
        ds.activity_uid,
        a.code AS activity_code,
        a.name AS activity_name,
        ds.template_uid,
        dt.code AS template_code,
        dt.name AS template_name,
        ds.team_uid,
        ds.team_code,
        ds.org_unit_uid,
        ds.org_unit_code,
        ds.org_unit_name,
        ds.assignment_uid,
        ds.created_date,
        ds.last_modified_date,
        ds.finished_entry_time
    FROM unresolved u
    JOIN public.data_submission ds
        ON ds.team_code IN (u.target_chv_code_norm, u.target_chv_org_unit_code)
        OR ds.org_unit_uid = u.target_chv_org_unit_uid
        OR ds.org_unit_code IN (u.target_chv_org_unit_code, u.target_chv_code_norm)
    LEFT JOIN public.activity a
        ON a.uid = ds.activity_uid
    LEFT JOIN public.data_template dt
        ON dt.uid = ds.template_uid
)
SELECT
    target_chv_code_norm,
    submission_match_type,
    submission_status,
    submission_deleted,
    activity_uid,
    activity_code,
    activity_name,
    template_uid,
    template_code,
    template_name,
    count(*) AS submissions,
    min(created_date) AS first_submission_created_date,
    max(created_date) AS last_submission_created_date,
    string_agg(DISTINCT assignment_uid, ' | ' ORDER BY assignment_uid)
        FILTER (WHERE assignment_uid IS NOT NULL) AS assignment_uids
FROM submission_hits
GROUP BY
    target_chv_code_norm,
    submission_match_type,
    submission_status,
    submission_deleted,
    activity_uid,
    activity_code,
    activity_name,
    template_uid,
    template_code,
    template_name
ORDER BY target_chv_code_norm, submission_match_type, last_submission_created_date DESC NULLS LAST;

\echo '9) Latest submission samples for unresolved CHV actor/target hits'
WITH unresolved AS (
    SELECT DISTINCT
        target_chv_org_unit_uid,
        target_chv_org_unit_code,
        target_chv_code_norm
    FROM iccm_work.iccm_tfc_chv_authority_input
    WHERE bridge_quality_status = 'unresolved_no_chv_team_code_match'
),
submission_hits AS (
    SELECT
        u.target_chv_code_norm,
        CASE
            WHEN ds.team_code = u.target_chv_code_norm THEN 'actor_norm'
            WHEN ds.team_code = u.target_chv_org_unit_code THEN 'actor_raw'
            WHEN ds.org_unit_uid = u.target_chv_org_unit_uid THEN 'target_uid'
            WHEN ds.org_unit_code = u.target_chv_org_unit_code THEN 'target_raw'
            WHEN ds.org_unit_code = u.target_chv_code_norm THEN 'target_norm'
            ELSE 'other'
        END AS submission_match_type,
        ds.uid AS submission_uid,
        ds.serial_number,
        ds.status AS submission_status,
        COALESCE(ds.deleted, false) AS submission_deleted,
        ds.activity_uid,
        a.code AS activity_code,
        a.name AS activity_name,
        ds.template_uid,
        dt.code AS template_code,
        dt.name AS template_name,
        ds.team_code,
        ds.org_unit_code,
        ds.org_unit_name,
        ds.assignment_uid,
        ds.created_date,
        ds.last_modified_date,
        row_number() OVER (
            PARTITION BY u.target_chv_code_norm, ds.uid
            ORDER BY ds.created_date DESC NULLS LAST
        ) AS exact_dedupe_rank,
        row_number() OVER (
            PARTITION BY u.target_chv_code_norm
            ORDER BY ds.created_date DESC NULLS LAST, ds.serial_number DESC NULLS LAST
        ) AS code_rank
    FROM unresolved u
    JOIN public.data_submission ds
        ON ds.team_code IN (u.target_chv_code_norm, u.target_chv_org_unit_code)
        OR ds.org_unit_uid = u.target_chv_org_unit_uid
        OR ds.org_unit_code IN (u.target_chv_org_unit_code, u.target_chv_code_norm)
    LEFT JOIN public.activity a
        ON a.uid = ds.activity_uid
    LEFT JOIN public.data_template dt
        ON dt.uid = ds.template_uid
    WHERE NOT COALESCE(ds.deleted, false)
)
SELECT
    target_chv_code_norm,
    submission_match_type,
    submission_uid,
    serial_number,
    submission_status,
    activity_code,
    activity_name,
    template_code,
    template_name,
    team_code,
    org_unit_code,
    org_unit_name,
    assignment_uid,
    created_date,
    last_modified_date
FROM submission_hits
WHERE exact_dedupe_rank = 1
  AND code_rank <= 5
ORDER BY target_chv_code_norm, created_date DESC NULLS LAST, serial_number DESC NULLS LAST;

\echo '10) TFC submissions on the unresolved TFC assignment UIDs'
WITH unresolved AS (
    SELECT DISTINCT
        tfc_assignment_uid,
        tfc_team_code,
        target_chv_code_norm
    FROM iccm_work.iccm_tfc_chv_authority_input
    WHERE bridge_quality_status = 'unresolved_no_chv_team_code_match'
)
SELECT
    u.target_chv_code_norm,
    u.tfc_team_code,
    u.tfc_assignment_uid,
    ds.status AS submission_status,
    COALESCE(ds.deleted, false) AS submission_deleted,
    ds.activity_uid,
    a.code AS activity_code,
    a.name AS activity_name,
    ds.template_uid,
    dt.code AS template_code,
    dt.name AS template_name,
    count(ds.uid) AS submissions,
    min(ds.created_date) AS first_submission_created_date,
    max(ds.created_date) AS last_submission_created_date,
    string_agg(DISTINCT ds.team_code, ' | ' ORDER BY ds.team_code)
        FILTER (WHERE ds.team_code IS NOT NULL) AS submission_team_codes,
    string_agg(DISTINCT ds.org_unit_code, ' | ' ORDER BY ds.org_unit_code)
        FILTER (WHERE ds.org_unit_code IS NOT NULL) AS submission_org_unit_codes
FROM unresolved u
LEFT JOIN public.data_submission ds
    ON ds.assignment_uid = u.tfc_assignment_uid
LEFT JOIN public.activity a
    ON a.uid = ds.activity_uid
LEFT JOIN public.data_template dt
    ON dt.uid = ds.template_uid
GROUP BY
    u.target_chv_code_norm,
    u.tfc_team_code,
    u.tfc_assignment_uid,
    ds.status,
    COALESCE(ds.deleted, false),
    ds.activity_uid,
    a.code,
    a.name,
    ds.template_uid,
    dt.code,
    dt.name
ORDER BY u.target_chv_code_norm, last_submission_created_date DESC NULLS LAST;

\echo '11) Event evidence on unresolved TFC assignment UIDs'
WITH unresolved AS (
    SELECT DISTINCT
        tfc_assignment_uid,
        tfc_team_code,
        target_chv_code_norm
    FROM iccm_work.iccm_tfc_chv_authority_input
    WHERE bridge_quality_status = 'unresolved_no_chv_team_code_match'
)
SELECT
    u.target_chv_code_norm,
    u.tfc_team_code,
    u.tfc_assignment_uid,
    e.event_type,
    e.activity_uid,
    a.code AS activity_code,
    a.name AS activity_name,
    e.template_uid,
    dt.code AS template_code,
    dt.name AS template_name,
    count(e.event_id) AS events,
    min(e.created_at) AS first_event_created_at,
    max(e.created_at) AS last_event_created_at,
    string_agg(DISTINCT e.team_uid, ' | ' ORDER BY e.team_uid)
        FILTER (WHERE e.team_uid IS NOT NULL) AS event_team_uids,
    string_agg(DISTINCT e.org_unit_uid, ' | ' ORDER BY e.org_unit_uid)
        FILTER (WHERE e.org_unit_uid IS NOT NULL) AS event_org_unit_uids
FROM unresolved u
LEFT JOIN public.events e
    ON e.assignment_uid = u.tfc_assignment_uid
LEFT JOIN public.activity a
    ON a.uid = e.activity_uid
LEFT JOIN public.data_template dt
    ON dt.uid = e.template_uid
GROUP BY
    u.target_chv_code_norm,
    u.tfc_team_code,
    u.tfc_assignment_uid,
    e.event_type,
    e.activity_uid,
    a.code,
    a.name,
    e.template_uid,
    dt.code,
    dt.name
ORDER BY u.target_chv_code_norm, last_event_created_at DESC NULLS LAST;
