-- Profile the ICCM/TFC/CHV second-slice candidate under the upstream
-- reference-list contract.
--
-- Read-only. This profiles source authority questions from public tables and
-- active canonical projections. Existing iccm_work surfaces are evidence only.

\pset null 'NULL'

\echo '1) Candidate ICCM activities'
WITH activity_scope AS (
    SELECT
        p.uid AS project_uid,
        p.code AS project_code,
        a.id AS activity_id,
        a.uid AS activity_uid,
        a.code AS activity_code,
        a.name AS activity_name,
        COALESCE(a.disabled, false) AS activity_disabled,
        a.start_date,
        a.end_date
    FROM public.activity a
    LEFT JOIN public.project p
        ON p.id = a.project_id
    WHERE p.uid = 'H3aZm36ZGMF'
       OR a.uid IN ('ukOZze4TzAU', 'XOfojOXGhhn', 'RXcOzWO4HhD', 'oBne891mA9n')
)
SELECT
    project_uid,
    project_code,
    activity_uid,
    activity_code,
    activity_name,
    activity_disabled,
    start_date,
    end_date,
    count(DISTINCT t.uid) AS teams,
    count(DISTINCT t.uid) FILTER (WHERE NOT COALESCE(t.disabled, false)) AS enabled_teams,
    count(DISTINCT ass.uid) AS assignments,
    count(DISTINCT ass.uid) FILTER (WHERE NOT COALESCE(ass.deleted, false)) AS active_assignments,
    count(DISTINCT ou.uid) FILTER (WHERE NOT COALESCE(ass.deleted, false)) AS active_target_org_units
FROM activity_scope s
LEFT JOIN public.team t
    ON t.activity_id = s.activity_id
LEFT JOIN public.assignment ass
    ON ass.activity_id = s.activity_id
LEFT JOIN public.org_unit ou
    ON ou.id = ass.org_unit_id
GROUP BY
    project_uid,
    project_code,
    activity_uid,
    activity_code,
    activity_name,
    activity_disabled,
    start_date,
    end_date
ORDER BY activity_code;

\echo '2) Active assignment target levels by activity'
WITH scoped_activity AS (
    SELECT id, uid, code
    FROM public.activity
    WHERE uid IN ('ukOZze4TzAU', 'XOfojOXGhhn', 'RXcOzWO4HhD', 'oBne891mA9n')
)
SELECT
    a.uid AS activity_uid,
    a.code AS activity_code,
    ou.level AS target_org_unit_level,
    count(*) AS active_assignment_rows,
    count(DISTINCT ass.team_id) AS teams,
    count(DISTINCT ou.uid) AS target_org_units
FROM scoped_activity a
JOIN public.assignment ass
    ON ass.activity_id = a.id
LEFT JOIN public.org_unit ou
    ON ou.id = ass.org_unit_id
WHERE NOT COALESCE(ass.deleted, false)
GROUP BY a.uid, a.code, ou.level
ORDER BY a.code, ou.level NULLS LAST;

\echo '3) Team occupancy profile by activity'
WITH scoped_activity AS (
    SELECT id, uid, code
    FROM public.activity
    WHERE uid IN ('ukOZze4TzAU', 'XOfojOXGhhn', 'RXcOzWO4HhD', 'oBne891mA9n')
),
team_user_counts AS (
    SELECT
        t.id AS team_id,
        count(tu.user_id) AS user_rows,
        count(DISTINCT tu.user_id) AS distinct_users,
        count(DISTINCT tu.user_id) FILTER (WHERE COALESCE(au.activated, false))
            AS activated_users
    FROM public.team t
    LEFT JOIN public.team_user tu
        ON tu.team_id = t.id
    LEFT JOIN public.app_user au
        ON au.id = tu.user_id
    GROUP BY t.id
)
SELECT
    a.uid AS activity_uid,
    a.code AS activity_code,
    count(*) AS teams,
    count(*) FILTER (WHERE COALESCE(t.disabled, false)) AS disabled_teams,
    count(*) FILTER (WHERE COALESCE(tuc.distinct_users, 0) = 0) AS teams_without_user,
    count(*) FILTER (WHERE COALESCE(tuc.distinct_users, 0) = 1) AS teams_with_one_user,
    count(*) FILTER (WHERE COALESCE(tuc.distinct_users, 0) > 1) AS teams_with_many_users,
    count(*) FILTER (WHERE COALESCE(tuc.activated_users, 0) = 0) AS teams_without_activated_user,
    count(*) FILTER (WHERE COALESCE(tuc.activated_users, 0) > 1) AS teams_with_many_activated_users
FROM scoped_activity a
JOIN public.team t
    ON t.activity_id = a.id
LEFT JOIN team_user_counts tuc
    ON tuc.team_id = t.id
GROUP BY a.uid, a.code
ORDER BY a.code;

\echo '4) Template observation and form eligibility'
WITH scoped_activity AS (
    SELECT id, uid, code
    FROM public.activity
    WHERE uid IN ('ukOZze4TzAU', 'XOfojOXGhhn', 'RXcOzWO4HhD', 'oBne891mA9n')
),
observed AS (
    SELECT
        ds.activity_uid,
        ds.template_uid,
        count(*) AS active_submissions,
        count(DISTINCT ds.team_uid) AS observed_teams,
        count(DISTINCT ds.assignment_uid) AS observed_assignments,
        count(DISTINCT ds.org_unit_uid) AS observed_org_units
    FROM public.data_submission ds
    JOIN scoped_activity a
        ON a.uid = ds.activity_uid
    WHERE COALESCE(ds.deleted, false) = false
      AND ds.deleted_at IS NULL
    GROUP BY ds.activity_uid, ds.template_uid
),
events AS (
    SELECT
        e.activity_uid,
        e.template_uid,
        count(*) FILTER (WHERE e.parent_event_id IS NULL) AS active_root_events,
        count(*) FILTER (WHERE e.parent_event_id IS NOT NULL) AS active_detail_events
    FROM public.events e
    JOIN public.data_submission ds
        ON ds.uid = e.submission_uid
       AND ds.activity_uid = e.activity_uid
       AND ds.template_uid = e.template_uid
    JOIN scoped_activity a
        ON a.uid = e.activity_uid
    WHERE e.deleted_at IS NULL
      AND COALESCE(ds.deleted, false) = false
      AND ds.deleted_at IS NULL
    GROUP BY e.activity_uid, e.template_uid
),
assignment_forms AS (
    SELECT
        a.uid AS activity_uid,
        f.template_uid,
        count(*) AS active_assignments_with_form,
        count(DISTINCT ass.team_id) AS teams_with_assignment_form
    FROM scoped_activity a
    JOIN public.assignment ass
        ON ass.activity_id = a.id
    CROSS JOIN LATERAL jsonb_array_elements_text(
        COALESCE(NULLIF(ass.forms, '')::jsonb, '[]'::jsonb)
    ) AS f(template_uid)
    WHERE NOT COALESCE(ass.deleted, false)
    GROUP BY a.uid, f.template_uid
),
team_permissions AS (
    SELECT
        a.uid AS activity_uid,
        fp.form_permission ->> 'form' AS template_uid,
        count(DISTINCT t.id) AS teams_with_add_permission
    FROM scoped_activity a
    JOIN public.team t
        ON t.activity_id = a.id
    CROSS JOIN LATERAL jsonb_array_elements(
        COALESCE(NULLIF(t.form_permissions, '')::jsonb, '[]'::jsonb)
    ) AS fp(form_permission)
    WHERE NOT COALESCE(t.disabled, false)
      AND COALESCE(fp.form_permission -> 'permissions', '[]'::jsonb)
          ? 'ADD_SUBMISSIONS'
    GROUP BY a.uid, fp.form_permission ->> 'form'
),
template_scope AS (
    SELECT activity_uid, template_uid FROM observed
    UNION
    SELECT activity_uid, template_uid FROM assignment_forms
    UNION
    SELECT activity_uid, template_uid FROM team_permissions
)
SELECT
    a.code AS activity_code,
    ts.activity_uid,
    dt.uid AS template_uid,
    dt.code AS template_code,
    dt.name AS template_name,
    COALESCE(o.active_submissions, 0) AS active_submissions,
    COALESCE(e.active_root_events, 0) AS active_root_events,
    COALESCE(e.active_detail_events, 0) AS active_detail_events,
    COALESCE(o.observed_teams, 0) AS observed_teams,
    COALESCE(o.observed_assignments, 0) AS observed_assignments,
    COALESCE(o.observed_org_units, 0) AS observed_org_units,
    COALESCE(af.active_assignments_with_form, 0) AS active_assignments_with_form,
    COALESCE(af.teams_with_assignment_form, 0) AS teams_with_assignment_form,
    COALESCE(tp.teams_with_add_permission, 0) AS teams_with_add_permission
FROM template_scope ts
JOIN scoped_activity a
    ON a.uid = ts.activity_uid
LEFT JOIN public.data_template dt
    ON dt.uid = ts.template_uid
LEFT JOIN observed o
    ON o.activity_uid = ts.activity_uid
   AND o.template_uid = ts.template_uid
LEFT JOIN events e
    ON e.activity_uid = ts.activity_uid
   AND e.template_uid = ts.template_uid
LEFT JOIN assignment_forms af
    ON af.activity_uid = ts.activity_uid
   AND af.template_uid = ts.template_uid
LEFT JOIN team_permissions tp
    ON tp.activity_uid = ts.activity_uid
   AND tp.template_uid = ts.template_uid
ORDER BY a.code, dt.code NULLS LAST, ts.template_uid;

\echo '5) CHV team-position identity and active catchment scope'
WITH chv_activity AS (
    SELECT id, uid, code
    FROM public.activity
    WHERE uid = 'ukOZze4TzAU'
),
chv_team AS (
    SELECT
        t.id AS team_id,
        t.uid AS team_uid,
        t.code AS team_code,
        NULLIF(regexp_replace(t.code, '[^0-9]', '', 'g'), '') AS chv_code_norm,
        t.name AS team_name,
        COALESCE(t.disabled, false) AS team_disabled
    FROM public.team t
    JOIN chv_activity a
        ON a.id = t.activity_id
),
chv_assignment AS (
    SELECT
        ct.*,
        ass.uid AS assignment_uid,
        COALESCE(ass.deleted, false) AS assignment_deleted,
        ou.uid AS catchment_org_unit_uid,
        ou.code AS catchment_org_unit_code,
        ou.name AS catchment_org_unit_name,
        ou.level AS catchment_org_unit_level,
        p1.uid AS parent_uid,
        p1.code AS parent_code,
        p1.level AS parent_level,
        p2.uid AS grandparent_uid,
        p2.code AS grandparent_code,
        p2.level AS grandparent_level,
        CASE
            WHEN ou.level = 3 THEN ou.uid
            WHEN p1.level = 3 THEN p1.uid
            WHEN p2.level = 3 THEN p2.uid
        END AS district_org_unit_uid,
        CASE
            WHEN ou.level = 3 THEN ou.code
            WHEN p1.level = 3 THEN p1.code
            WHEN p2.level = 3 THEN p2.code
        END AS district_org_unit_code
    FROM chv_team ct
    LEFT JOIN public.assignment ass
        ON ass.team_id = ct.team_id
       AND ass.activity_id = (SELECT id FROM chv_activity)
    LEFT JOIN public.org_unit ou
        ON ou.id = ass.org_unit_id
    LEFT JOIN public.org_unit p1
        ON p1.id = ou.parent_id
    LEFT JOIN public.org_unit p2
        ON p2.id = p1.parent_id
)
SELECT
    count(DISTINCT team_uid) AS chv_teams,
    count(DISTINCT team_uid) FILTER (WHERE NOT team_disabled) AS enabled_chv_teams,
    count(DISTINCT team_uid) FILTER (
        WHERE NOT team_disabled
          AND assignment_uid IS NULL
    ) AS enabled_teams_without_assignment,
    count(*) FILTER (
        WHERE NOT team_disabled
          AND assignment_uid IS NOT NULL
          AND NOT assignment_deleted
    ) AS active_assignment_rows,
    count(DISTINCT team_uid) FILTER (
        WHERE NOT team_disabled
          AND assignment_uid IS NOT NULL
          AND NOT assignment_deleted
    ) AS teams_with_active_assignment,
    count(DISTINCT catchment_org_unit_uid) FILTER (
        WHERE NOT assignment_deleted
    ) AS active_catchments,
    count(DISTINCT district_org_unit_uid) FILTER (
        WHERE NOT assignment_deleted
    ) AS active_districts,
    count(*) FILTER (
        WHERE assignment_uid IS NOT NULL
          AND NOT assignment_deleted
          AND district_org_unit_uid IS NULL
    ) AS active_assignments_missing_district,
    count(DISTINCT chv_code_norm) AS distinct_chv_codes
FROM chv_assignment;

\echo '6) CHV assignment district cardinality by team'
WITH chv_activity AS (
    SELECT id
    FROM public.activity
    WHERE uid = 'ukOZze4TzAU'
),
chv_assignment AS (
    SELECT
        t.uid AS team_uid,
        t.code AS team_code,
        ass.uid AS assignment_uid,
        ou.uid AS catchment_org_unit_uid,
        CASE
            WHEN ou.level = 3 THEN ou.uid
            WHEN p1.level = 3 THEN p1.uid
            WHEN p2.level = 3 THEN p2.uid
        END AS district_org_unit_uid
    FROM public.team t
    JOIN chv_activity a
        ON a.id = t.activity_id
    LEFT JOIN public.assignment ass
        ON ass.team_id = t.id
       AND ass.activity_id = a.id
    LEFT JOIN public.org_unit ou
        ON ou.id = ass.org_unit_id
    LEFT JOIN public.org_unit p1
        ON p1.id = ou.parent_id
    LEFT JOIN public.org_unit p2
        ON p2.id = p1.parent_id
    WHERE NOT COALESCE(t.disabled, false)
      AND ass.uid IS NOT NULL
      AND NOT COALESCE(ass.deleted, false)
)
SELECT
    CASE
        WHEN district_count = 0 THEN 'no_district'
        WHEN district_count = 1 THEN 'one_district'
        ELSE 'multiple_districts'
    END AS chv_district_scope_status,
    count(*) AS chv_teams,
    sum(active_assignment_rows) AS active_assignment_rows,
    max(active_assignment_rows) AS max_assignments_per_team
FROM (
    SELECT
        team_uid,
        count(DISTINCT assignment_uid) AS active_assignment_rows,
        count(DISTINCT district_org_unit_uid) AS district_count
    FROM chv_assignment
    GROUP BY team_uid
) s
GROUP BY
    CASE
        WHEN district_count = 0 THEN 'no_district'
        WHEN district_count = 1 THEN 'one_district'
        ELSE 'multiple_districts'
    END
ORDER BY chv_district_scope_status;

\echo '7) TFC target-org-unit to CHV team bridge'
WITH chv_activity AS (
    SELECT id
    FROM public.activity
    WHERE uid = 'ukOZze4TzAU'
),
tfc_activity AS (
    SELECT id
    FROM public.activity
    WHERE uid = 'XOfojOXGhhn'
),
chv_team AS (
    SELECT
        t.id AS team_id,
        t.uid AS chv_team_uid,
        t.code AS chv_team_code,
        NULLIF(regexp_replace(t.code, '[^0-9]', '', 'g'), '') AS chv_code_norm,
        count(DISTINCT ass.uid) FILTER (WHERE NOT COALESCE(ass.deleted, false))
            AS active_assignment_count,
        count(DISTINCT CASE
            WHEN ou.level = 3 THEN ou.uid
            WHEN p1.level = 3 THEN p1.uid
            WHEN p2.level = 3 THEN p2.uid
        END) FILTER (WHERE NOT COALESCE(ass.deleted, false)) AS active_district_count,
        min(CASE
            WHEN ou.level = 3 THEN ou.code
            WHEN p1.level = 3 THEN p1.code
            WHEN p2.level = 3 THEN p2.code
        END) FILTER (WHERE NOT COALESCE(ass.deleted, false)) AS active_district_code
    FROM public.team t
    JOIN chv_activity a
        ON a.id = t.activity_id
    LEFT JOIN public.assignment ass
        ON ass.team_id = t.id
       AND ass.activity_id = a.id
    LEFT JOIN public.org_unit ou
        ON ou.id = ass.org_unit_id
    LEFT JOIN public.org_unit p1
        ON p1.id = ou.parent_id
    LEFT JOIN public.org_unit p2
        ON p2.id = p1.parent_id
    WHERE NOT COALESCE(t.disabled, false)
    GROUP BY t.id, t.uid, t.code
),
tfc_assignment AS (
    SELECT
        ass.uid AS tfc_assignment_uid,
        t.uid AS tfc_team_uid,
        t.code AS tfc_team_code,
        ou.uid AS target_org_unit_uid,
        ou.code AS target_org_unit_code,
        ou.name AS target_org_unit_name,
        ou.level AS target_org_unit_level,
        CASE
            WHEN regexp_replace(ou.code::text, '[^0-9]', '', 'g') LIKE '9%'
                THEN substr(regexp_replace(ou.code::text, '[^0-9]', '', 'g'), 2)
            ELSE regexp_replace(ou.code::text, '[^0-9]', '', 'g')
        END AS target_chv_code_norm,
        CASE
            WHEN ou.level = 3 THEN ou.code
            WHEN p1.level = 3 THEN p1.code
            WHEN p2.level = 3 THEN p2.code
        END AS target_district_code
    FROM public.assignment ass
    JOIN tfc_activity a
        ON a.id = ass.activity_id
    LEFT JOIN public.team t
        ON t.id = ass.team_id
    LEFT JOIN public.org_unit ou
        ON ou.id = ass.org_unit_id
    LEFT JOIN public.org_unit p1
        ON p1.id = ou.parent_id
    LEFT JOIN public.org_unit p2
        ON p2.id = p1.parent_id
    WHERE NOT COALESCE(ass.deleted, false)
      AND NOT COALESCE(t.disabled, false)
),
bridge AS (
    SELECT
        ta.*,
        count(ct.chv_team_uid) AS matched_chv_team_count,
        min(ct.chv_team_uid) AS matched_chv_team_uid,
        min(ct.chv_team_code) AS matched_chv_team_code,
        max(ct.active_assignment_count) AS matched_chv_active_assignment_count,
        max(ct.active_district_count) AS matched_chv_active_district_count,
        min(ct.active_district_code) AS matched_chv_active_district_code
    FROM tfc_assignment ta
    LEFT JOIN chv_team ct
        ON ct.chv_code_norm = ta.target_chv_code_norm
    GROUP BY
        ta.tfc_assignment_uid,
        ta.tfc_team_uid,
        ta.tfc_team_code,
        ta.target_org_unit_uid,
        ta.target_org_unit_code,
        ta.target_org_unit_name,
        ta.target_org_unit_level,
        ta.target_chv_code_norm,
        ta.target_district_code
)
SELECT
    CASE
        WHEN matched_chv_team_count = 0 THEN 'unresolved_no_chv_team_code_match'
        WHEN matched_chv_team_count > 1 THEN 'ambiguous_multiple_chv_team_matches'
        WHEN COALESCE(matched_chv_active_assignment_count, 0) = 0
            THEN 'valid_with_warning_chv_team_without_active_assignment'
        WHEN COALESCE(matched_chv_active_district_count, 0) > 1
            THEN 'valid_with_warning_chv_multiple_districts'
        WHEN target_district_code IS NOT NULL
         AND matched_chv_active_district_code IS NOT NULL
         AND target_district_code <> matched_chv_active_district_code
            THEN 'valid_with_warning_target_vs_chv_district_mismatch'
        ELSE 'valid'
    END AS bridge_status,
    count(*) AS tfc_assignment_rows,
    count(DISTINCT tfc_team_uid) AS tfc_teams,
    count(DISTINCT target_org_unit_uid) AS target_org_units,
    count(DISTINCT target_chv_code_norm) AS target_chv_codes,
    count(DISTINCT matched_chv_team_uid) AS matched_chv_teams
FROM bridge
GROUP BY
    CASE
        WHEN matched_chv_team_count = 0 THEN 'unresolved_no_chv_team_code_match'
        WHEN matched_chv_team_count > 1 THEN 'ambiguous_multiple_chv_team_matches'
        WHEN COALESCE(matched_chv_active_assignment_count, 0) = 0
            THEN 'valid_with_warning_chv_team_without_active_assignment'
        WHEN COALESCE(matched_chv_active_district_count, 0) > 1
            THEN 'valid_with_warning_chv_multiple_districts'
        WHEN target_district_code IS NOT NULL
         AND matched_chv_active_district_code IS NOT NULL
         AND target_district_code <> matched_chv_active_district_code
            THEN 'valid_with_warning_target_vs_chv_district_mismatch'
        ELSE 'valid'
    END
ORDER BY tfc_assignment_rows DESC;

\echo '8) TFC target bridge warning samples'
WITH chv_activity AS (
    SELECT id
    FROM public.activity
    WHERE uid = 'ukOZze4TzAU'
),
tfc_activity AS (
    SELECT id
    FROM public.activity
    WHERE uid = 'XOfojOXGhhn'
),
chv_team AS (
    SELECT
        t.uid AS chv_team_uid,
        t.code AS chv_team_code,
        NULLIF(regexp_replace(t.code, '[^0-9]', '', 'g'), '') AS chv_code_norm,
        count(DISTINCT ass.uid) FILTER (WHERE NOT COALESCE(ass.deleted, false))
            AS active_assignment_count,
        count(DISTINCT CASE
            WHEN ou.level = 3 THEN ou.uid
            WHEN p1.level = 3 THEN p1.uid
            WHEN p2.level = 3 THEN p2.uid
        END) FILTER (WHERE NOT COALESCE(ass.deleted, false)) AS active_district_count,
        min(CASE
            WHEN ou.level = 3 THEN ou.code
            WHEN p1.level = 3 THEN p1.code
            WHEN p2.level = 3 THEN p2.code
        END) FILTER (WHERE NOT COALESCE(ass.deleted, false)) AS active_district_code
    FROM public.team t
    JOIN chv_activity a
        ON a.id = t.activity_id
    LEFT JOIN public.assignment ass
        ON ass.team_id = t.id
       AND ass.activity_id = a.id
    LEFT JOIN public.org_unit ou
        ON ou.id = ass.org_unit_id
    LEFT JOIN public.org_unit p1
        ON p1.id = ou.parent_id
    LEFT JOIN public.org_unit p2
        ON p2.id = p1.parent_id
    WHERE NOT COALESCE(t.disabled, false)
    GROUP BY t.uid, t.code
),
tfc_assignment AS (
    SELECT
        ass.uid AS tfc_assignment_uid,
        t.uid AS tfc_team_uid,
        t.code AS tfc_team_code,
        ou.uid AS target_org_unit_uid,
        ou.code AS target_org_unit_code,
        ou.name AS target_org_unit_name,
        CASE
            WHEN regexp_replace(ou.code::text, '[^0-9]', '', 'g') LIKE '9%'
                THEN substr(regexp_replace(ou.code::text, '[^0-9]', '', 'g'), 2)
            ELSE regexp_replace(ou.code::text, '[^0-9]', '', 'g')
        END AS target_chv_code_norm,
        CASE
            WHEN ou.level = 3 THEN ou.code
            WHEN p1.level = 3 THEN p1.code
            WHEN p2.level = 3 THEN p2.code
        END AS target_district_code
    FROM public.assignment ass
    JOIN tfc_activity a
        ON a.id = ass.activity_id
    LEFT JOIN public.team t
        ON t.id = ass.team_id
    LEFT JOIN public.org_unit ou
        ON ou.id = ass.org_unit_id
    LEFT JOIN public.org_unit p1
        ON p1.id = ou.parent_id
    LEFT JOIN public.org_unit p2
        ON p2.id = p1.parent_id
    WHERE NOT COALESCE(ass.deleted, false)
      AND NOT COALESCE(t.disabled, false)
),
bridge AS (
    SELECT
        ta.*,
        count(ct.chv_team_uid) AS matched_chv_team_count,
        min(ct.chv_team_uid) AS matched_chv_team_uid,
        min(ct.chv_team_code) AS matched_chv_team_code,
        max(ct.active_assignment_count) AS matched_chv_active_assignment_count,
        max(ct.active_district_count) AS matched_chv_active_district_count,
        min(ct.active_district_code) AS matched_chv_active_district_code
    FROM tfc_assignment ta
    LEFT JOIN chv_team ct
        ON ct.chv_code_norm = ta.target_chv_code_norm
    GROUP BY
        ta.tfc_assignment_uid,
        ta.tfc_team_uid,
        ta.tfc_team_code,
        ta.target_org_unit_uid,
        ta.target_org_unit_code,
        ta.target_org_unit_name,
        ta.target_chv_code_norm,
        ta.target_district_code
),
classified AS (
    SELECT
        *,
        CASE
            WHEN matched_chv_team_count = 0 THEN 'unresolved_no_chv_team_code_match'
            WHEN matched_chv_team_count > 1 THEN 'ambiguous_multiple_chv_team_matches'
            WHEN COALESCE(matched_chv_active_assignment_count, 0) = 0
                THEN 'valid_with_warning_chv_team_without_active_assignment'
            WHEN COALESCE(matched_chv_active_district_count, 0) > 1
                THEN 'valid_with_warning_chv_multiple_districts'
            WHEN target_district_code IS NOT NULL
             AND matched_chv_active_district_code IS NOT NULL
             AND target_district_code <> matched_chv_active_district_code
                THEN 'valid_with_warning_target_vs_chv_district_mismatch'
            ELSE 'valid'
        END AS bridge_status
    FROM bridge
)
SELECT
    bridge_status,
    tfc_team_code,
    target_org_unit_code,
    target_org_unit_name,
    target_chv_code_norm,
    target_district_code,
    matched_chv_team_code,
    matched_chv_active_assignment_count,
    matched_chv_active_district_count,
    matched_chv_active_district_code
FROM classified
WHERE bridge_status <> 'valid'
ORDER BY bridge_status, tfc_team_code, target_org_unit_code
LIMIT 100;

\echo '9) Observed participation is smaller than planned scope'
WITH scoped AS (
    SELECT
        a.id AS activity_id,
        a.uid AS activity_uid,
        a.code AS activity_code
    FROM public.activity a
    WHERE a.uid IN ('ukOZze4TzAU', 'XOfojOXGhhn')
),
planned AS (
    SELECT
        s.activity_uid,
        count(DISTINCT ass.uid) FILTER (WHERE NOT COALESCE(ass.deleted, false))
            AS active_assignments,
        count(DISTINCT ass.team_id) FILTER (WHERE NOT COALESCE(ass.deleted, false))
            AS active_assignment_teams,
        count(DISTINCT ass.org_unit_id) FILTER (WHERE NOT COALESCE(ass.deleted, false))
            AS active_assignment_org_units
    FROM scoped s
    LEFT JOIN public.assignment ass
        ON ass.activity_id = s.activity_id
    GROUP BY s.activity_uid
),
observed AS (
    SELECT
        ds.activity_uid,
        count(*) AS active_submissions,
        count(DISTINCT ds.team_uid) AS observed_teams,
        count(DISTINCT ds.assignment_uid) AS observed_assignments,
        count(DISTINCT ds.org_unit_uid) AS observed_org_units
    FROM public.data_submission ds
    JOIN scoped s
        ON s.activity_uid = ds.activity_uid
    WHERE COALESCE(ds.deleted, false) = false
      AND ds.deleted_at IS NULL
    GROUP BY ds.activity_uid
)
SELECT
    s.activity_code,
    s.activity_uid,
    p.active_assignments,
    p.active_assignment_teams,
    p.active_assignment_org_units,
    COALESCE(o.active_submissions, 0) AS active_submissions,
    COALESCE(o.observed_teams, 0) AS observed_teams,
    COALESCE(o.observed_assignments, 0) AS observed_assignments,
    COALESCE(o.observed_org_units, 0) AS observed_org_units
FROM scoped s
LEFT JOIN planned p
    ON p.activity_uid = s.activity_uid
LEFT JOIN observed o
    ON o.activity_uid = s.activity_uid
ORDER BY s.activity_code;

\echo '10) Current iccm_work surfaces as historical evidence'
SELECT
    'iccm_work.chv_assignment_roster' AS surface,
    count(*) AS rows,
    count(DISTINCT chv_team_uid) AS chv_teams,
    count(DISTINCT assignment_uid) FILTER (WHERE assignment_uid IS NOT NULL)
        AS assignments,
    count(DISTINCT catchment_org_unit_uid) FILTER (WHERE catchment_org_unit_uid IS NOT NULL)
        AS org_units
FROM iccm_work.chv_assignment_roster
UNION ALL
SELECT
    'iccm_work.chv_admin_context',
    count(*),
    count(DISTINCT chv_team_uid),
    count(DISTINCT tfc_assignment_uid) FILTER (WHERE tfc_assignment_uid IS NOT NULL),
    count(DISTINCT tfc_target_org_unit_uid) FILTER (WHERE tfc_target_org_unit_uid IS NOT NULL)
FROM iccm_work.chv_admin_context
UNION ALL
SELECT
    'iccm_work.chv_monthly_tfc_support_fact',
    count(*),
    count(DISTINCT target_current_chv_team_uid)
        FILTER (WHERE target_current_chv_team_uid IS NOT NULL),
    count(DISTINCT coordinator_assignment_uid)
        FILTER (WHERE coordinator_assignment_uid IS NOT NULL),
    count(DISTINCT target_chv_org_unit_uid)
        FILTER (WHERE target_chv_org_unit_uid IS NOT NULL)
FROM iccm_work.chv_monthly_tfc_support_fact
ORDER BY surface;

\echo '11) Active submission to active event/tall projection coverage'
WITH scoped_activity AS (
    SELECT id, uid, code
    FROM public.activity
    WHERE uid IN ('ukOZze4TzAU', 'XOfojOXGhhn', 'RXcOzWO4HhD')
),
template_scope AS (
    SELECT DISTINCT
        ds.activity_uid,
        ds.template_uid
    FROM public.data_submission ds
    JOIN scoped_activity a
        ON a.uid = ds.activity_uid
),
active_submission AS (
    SELECT
        ds.uid AS submission_uid,
        ds.activity_uid,
        ds.template_uid
    FROM public.data_submission ds
    JOIN template_scope ts
        ON ts.activity_uid = ds.activity_uid
       AND ts.template_uid = ds.template_uid
    WHERE COALESCE(ds.deleted, false) = false
      AND ds.deleted_at IS NULL
),
active_event AS (
    SELECT
        e.submission_uid,
        e.activity_uid,
        e.template_uid,
        e.event_id,
        e.parent_event_id
    FROM public.events e
    JOIN active_submission ds
        ON ds.submission_uid = e.submission_uid
       AND ds.activity_uid = e.activity_uid
       AND ds.template_uid = e.template_uid
    WHERE e.deleted_at IS NULL
),
tall_event AS (
    SELECT DISTINCT
        e.activity_uid,
        e.template_uid,
        e.event_id
    FROM active_event e
    JOIN public.tall_canonical tc
        ON tc.submission_uid = e.submission_uid
       AND tc.instance_key = e.event_id
)
SELECT
    a.code AS activity_code,
    dt.code AS template_code,
    count(DISTINCT ds.submission_uid) AS active_submissions,
    count(DISTINCT ds.submission_uid) FILTER (
        WHERE EXISTS (
            SELECT 1
            FROM active_event e
            WHERE e.submission_uid = ds.submission_uid
              AND e.parent_event_id IS NULL
        )
    ) AS submissions_with_active_root_event,
    count(DISTINCT ds.submission_uid) FILTER (
        WHERE NOT EXISTS (
            SELECT 1
            FROM active_event e
            WHERE e.submission_uid = ds.submission_uid
              AND e.parent_event_id IS NULL
        )
    ) AS submissions_without_active_root_event,
    count(DISTINCT e.event_id) AS active_events,
    count(DISTINCT e.event_id) FILTER (WHERE e.parent_event_id IS NULL)
        AS active_root_events,
    count(DISTINCT e.event_id) FILTER (WHERE e.parent_event_id IS NOT NULL)
        AS active_detail_events,
    count(DISTINCT te.event_id) AS active_events_with_tall_values,
    count(DISTINCT e.event_id) - count(DISTINCT te.event_id)
        AS active_events_without_tall_values
FROM active_submission ds
JOIN scoped_activity a
    ON a.uid = ds.activity_uid
LEFT JOIN public.data_template dt
    ON dt.uid = ds.template_uid
LEFT JOIN active_event e
    ON e.submission_uid = ds.submission_uid
   AND e.activity_uid = ds.activity_uid
   AND e.template_uid = ds.template_uid
LEFT JOIN tall_event te
    ON te.activity_uid = e.activity_uid
   AND te.template_uid = e.template_uid
   AND te.event_id = e.event_id
GROUP BY a.code, dt.code
ORDER BY a.code, dt.code;

\echo '12) team_managed_teams activity-role profile'
SELECT
    manager_activity.uid AS manager_activity_uid,
    manager_activity.code AS manager_activity_code,
    managed_activity.uid AS managed_activity_uid,
    managed_activity.code AS managed_activity_code,
    count(*) AS relationship_rows,
    count(DISTINCT manager_team.uid) AS manager_teams,
    count(DISTINCT managed_team.uid) AS managed_teams
FROM public.team_managed_teams tmt
LEFT JOIN public.team manager_team
    ON manager_team.id = tmt.team_id
LEFT JOIN public.activity manager_activity
    ON manager_activity.id = manager_team.activity_id
LEFT JOIN public.team managed_team
    ON managed_team.id = tmt.managed_team_id
LEFT JOIN public.activity managed_activity
    ON managed_activity.id = managed_team.activity_id
WHERE manager_activity.uid IN ('ukOZze4TzAU', 'XOfojOXGhhn', 'RXcOzWO4HhD')
   OR managed_activity.uid IN ('ukOZze4TzAU', 'XOfojOXGhhn', 'RXcOzWO4HhD')
GROUP BY
    manager_activity.uid,
    manager_activity.code,
    managed_activity.uid,
    managed_activity.code
ORDER BY relationship_rows DESC;

\echo '13) TFC assignment target org-unit admin/prefix profile'
WITH tfc_activity AS (
    SELECT id
    FROM public.activity
    WHERE uid = 'XOfojOXGhhn'
),
tfc_assignment AS (
    SELECT
        ass.uid AS assignment_uid,
        t.uid AS tfc_team_uid,
        t.code AS tfc_team_code,
        CASE
            WHEN regexp_replace(t.code::text, '[^0-9]', '', 'g') LIKE '9%'
                THEN substr(regexp_replace(t.code::text, '[^0-9]', '', 'g'), 2)
            ELSE regexp_replace(t.code::text, '[^0-9]', '', 'g')
        END AS tfc_team_code_norm,
        ou.uid AS target_org_unit_uid,
        ou.code AS target_org_unit_code,
        ou.level AS target_org_unit_level,
        CASE
            WHEN regexp_replace(ou.code::text, '[^0-9]', '', 'g') LIKE '9%'
                THEN substr(regexp_replace(ou.code::text, '[^0-9]', '', 'g'), 2)
            ELSE regexp_replace(ou.code::text, '[^0-9]', '', 'g')
        END AS target_chv_code_norm,
        p1.level AS parent_level,
        p2.level AS grandparent_level,
        CASE
            WHEN ou.level = 3 THEN ou.code
            WHEN p1.level = 3 THEN p1.code
            WHEN p2.level = 3 THEN p2.code
        END AS target_parent_district_code
    FROM public.assignment ass
    JOIN tfc_activity a
        ON a.id = ass.activity_id
    LEFT JOIN public.team t
        ON t.id = ass.team_id
    LEFT JOIN public.org_unit ou
        ON ou.id = ass.org_unit_id
    LEFT JOIN public.org_unit p1
        ON p1.id = ou.parent_id
    LEFT JOIN public.org_unit p2
        ON p2.id = p1.parent_id
    WHERE NOT COALESCE(ass.deleted, false)
      AND NOT COALESCE(t.disabled, false)
)
SELECT
    target_org_unit_level,
    parent_level,
    grandparent_level,
    count(*) AS assignment_rows,
    count(DISTINCT tfc_team_uid) AS tfc_teams,
    count(DISTINCT target_org_unit_uid) AS target_org_units,
    count(*) FILTER (
        WHERE left(target_chv_code_norm, 4) = target_parent_district_code
    ) AS target_code_prefix_matches_parent_district,
    count(*) FILTER (
        WHERE target_parent_district_code IS NULL
    ) AS target_parent_district_missing,
    count(*) FILTER (
        WHERE left(tfc_team_code_norm, 4) = left(target_chv_code_norm, 4)
    ) AS tfc_prefix_matches_target_chv_prefix
FROM tfc_assignment
GROUP BY
    target_org_unit_level,
    parent_level,
    grandparent_level
ORDER BY assignment_rows DESC;

\echo '14) CHV active assignment district-prefix profile'
WITH chv_activity AS (
    SELECT id
    FROM public.activity
    WHERE uid = 'ukOZze4TzAU'
),
chv_assignment AS (
    SELECT
        t.uid AS chv_team_uid,
        t.code AS chv_team_code,
        NULLIF(regexp_replace(t.code::text, '[^0-9]', '', 'g'), '') AS chv_code_norm,
        ass.uid AS assignment_uid,
        CASE
            WHEN ou.level = 3 THEN ou.code
            WHEN p1.level = 3 THEN p1.code
            WHEN p2.level = 3 THEN p2.code
        END AS assignment_district_code
    FROM public.team t
    JOIN chv_activity a
        ON a.id = t.activity_id
    LEFT JOIN public.assignment ass
        ON ass.team_id = t.id
       AND ass.activity_id = a.id
    LEFT JOIN public.org_unit ou
        ON ou.id = ass.org_unit_id
    LEFT JOIN public.org_unit p1
        ON p1.id = ou.parent_id
    LEFT JOIN public.org_unit p2
        ON p2.id = p1.parent_id
    WHERE NOT COALESCE(t.disabled, false)
      AND ass.uid IS NOT NULL
      AND NOT COALESCE(ass.deleted, false)
),
by_team AS (
    SELECT
        chv_team_uid,
        min(chv_team_code) AS chv_team_code,
        min(chv_code_norm) AS chv_code_norm,
        count(DISTINCT assignment_uid) AS active_assignment_count,
        count(DISTINCT assignment_district_code) AS active_district_count,
        min(assignment_district_code) AS min_assignment_district_code,
        max(assignment_district_code) AS max_assignment_district_code
    FROM chv_assignment
    GROUP BY chv_team_uid
)
SELECT
    CASE
        WHEN active_district_count = 0 THEN 'no_assignment_district'
        WHEN active_district_count = 1
         AND left(chv_code_norm, 4) = min_assignment_district_code
            THEN 'one_district_code_prefix_matches'
        WHEN active_district_count = 1
            THEN 'one_district_code_prefix_mismatch'
        WHEN active_district_count > 1
         AND left(chv_code_norm, 4) IN (
             min_assignment_district_code,
             max_assignment_district_code
         )
            THEN 'multiple_districts_prefix_matches_one'
        ELSE 'multiple_districts_prefix_mismatch'
    END AS chv_admin_prefix_status,
    count(*) AS chv_teams,
    sum(active_assignment_count) AS active_assignment_rows
FROM by_team
GROUP BY
    CASE
        WHEN active_district_count = 0 THEN 'no_assignment_district'
        WHEN active_district_count = 1
         AND left(chv_code_norm, 4) = min_assignment_district_code
            THEN 'one_district_code_prefix_matches'
        WHEN active_district_count = 1
            THEN 'one_district_code_prefix_mismatch'
        WHEN active_district_count > 1
         AND left(chv_code_norm, 4) IN (
             min_assignment_district_code,
             max_assignment_district_code
         )
            THEN 'multiple_districts_prefix_matches_one'
        ELSE 'multiple_districts_prefix_mismatch'
    END
ORDER BY chv_teams DESC;

\echo '15) Legacy monthly CHV code coverage'
WITH legacy AS (
    SELECT
        NULLIF(regexp_replace(chv_code::text, '[^0-9]', '', 'g'), '') AS chv_code_norm,
        min(period_start_date) AS min_period_start,
        max(period_start_date) AS max_period_start,
        count(*) AS monthly_rows,
        count(DISTINCT district_code) AS legacy_district_codes
    FROM iccm.chv_malaria_data
    GROUP BY NULLIF(regexp_replace(chv_code::text, '[^0-9]', '', 'g'), '')
),
chv_team AS (
    SELECT
        NULLIF(regexp_replace(t.code::text, '[^0-9]', '', 'g'), '') AS chv_code_norm,
        count(DISTINCT t.uid) AS chv_team_count
    FROM public.team t
    JOIN public.activity a
        ON a.id = t.activity_id
       AND a.uid = 'ukOZze4TzAU'
    WHERE NOT COALESCE(t.disabled, false)
    GROUP BY NULLIF(regexp_replace(t.code::text, '[^0-9]', '', 'g'), '')
),
tfc_target AS (
    SELECT
        CASE
            WHEN regexp_replace(ou.code::text, '[^0-9]', '', 'g') LIKE '9%'
                THEN substr(regexp_replace(ou.code::text, '[^0-9]', '', 'g'), 2)
            ELSE regexp_replace(ou.code::text, '[^0-9]', '', 'g')
        END AS chv_code_norm,
        count(DISTINCT ass.uid) AS tfc_assignment_count
    FROM public.assignment ass
    JOIN public.activity a
        ON a.id = ass.activity_id
       AND a.uid = 'XOfojOXGhhn'
    LEFT JOIN public.org_unit ou
        ON ou.id = ass.org_unit_id
    WHERE NOT COALESCE(ass.deleted, false)
    GROUP BY
        CASE
            WHEN regexp_replace(ou.code::text, '[^0-9]', '', 'g') LIKE '9%'
                THEN substr(regexp_replace(ou.code::text, '[^0-9]', '', 'g'), 2)
            ELSE regexp_replace(ou.code::text, '[^0-9]', '', 'g')
        END
)
SELECT
    count(*) AS legacy_chv_codes,
    count(*) FILTER (WHERE ct.chv_code_norm IS NOT NULL) AS overlap_current_chv_teams,
    count(*) FILTER (WHERE tt.chv_code_norm IS NOT NULL) AS overlap_current_tfc_targets,
    count(*) FILTER (
        WHERE ct.chv_code_norm IS NOT NULL
          AND tt.chv_code_norm IS NOT NULL
    ) AS overlap_current_chv_and_tfc_target,
    min(l.min_period_start) AS min_legacy_period,
    max(l.max_period_start) AS max_legacy_period,
    count(*) FILTER (WHERE l.legacy_district_codes > 1)
        AS legacy_codes_with_multiple_district_codes
FROM legacy l
LEFT JOIN chv_team ct
    ON ct.chv_code_norm = l.chv_code_norm
LEFT JOIN tfc_target tt
    ON tt.chv_code_norm = l.chv_code_norm;

\echo '16) Candidate unresolved/exception queues by source'
WITH chv_activity AS (
    SELECT id
    FROM public.activity
    WHERE uid = 'ukOZze4TzAU'
),
tfc_activity AS (
    SELECT id
    FROM public.activity
    WHERE uid = 'XOfojOXGhhn'
),
chv_team AS (
    SELECT
        t.uid AS chv_team_uid,
        t.code AS chv_team_code,
        NULLIF(regexp_replace(t.code::text, '[^0-9]', '', 'g'), '') AS chv_code_norm,
        count(DISTINCT ass.uid) FILTER (WHERE NOT COALESCE(ass.deleted, false))
            AS active_assignment_count,
        count(DISTINCT CASE
            WHEN ou.level = 3 THEN ou.uid
            WHEN p1.level = 3 THEN p1.uid
            WHEN p2.level = 3 THEN p2.uid
        END) FILTER (WHERE NOT COALESCE(ass.deleted, false)) AS active_district_count
    FROM public.team t
    JOIN chv_activity a
        ON a.id = t.activity_id
    LEFT JOIN public.assignment ass
        ON ass.team_id = t.id
       AND ass.activity_id = a.id
    LEFT JOIN public.org_unit ou
        ON ou.id = ass.org_unit_id
    LEFT JOIN public.org_unit p1
        ON p1.id = ou.parent_id
    LEFT JOIN public.org_unit p2
        ON p2.id = p1.parent_id
    WHERE NOT COALESCE(t.disabled, false)
    GROUP BY t.uid, t.code
),
tfc_target AS (
    SELECT
        ass.uid AS tfc_assignment_uid,
        CASE
            WHEN regexp_replace(ou.code::text, '[^0-9]', '', 'g') LIKE '9%'
                THEN substr(regexp_replace(ou.code::text, '[^0-9]', '', 'g'), 2)
            ELSE regexp_replace(ou.code::text, '[^0-9]', '', 'g')
        END AS target_chv_code_norm
    FROM public.assignment ass
    JOIN tfc_activity a
        ON a.id = ass.activity_id
    LEFT JOIN public.org_unit ou
        ON ou.id = ass.org_unit_id
    WHERE NOT COALESCE(ass.deleted, false)
),
tfc_bridge AS (
    SELECT
        tt.tfc_assignment_uid,
        count(ct.chv_team_uid) AS matched_chv_team_count,
        max(ct.active_assignment_count) AS matched_active_assignment_count,
        max(ct.active_district_count) AS matched_active_district_count
    FROM tfc_target tt
    LEFT JOIN chv_team ct
        ON ct.chv_code_norm = tt.target_chv_code_norm
    GROUP BY tt.tfc_assignment_uid
)
SELECT
    'chv_registry_without_active_assignment' AS queue_name,
    count(*) AS rows
FROM chv_team
WHERE active_assignment_count = 0
UNION ALL
SELECT
    'chv_registry_multiple_assignment_districts',
    count(*)
FROM chv_team
WHERE active_district_count > 1
UNION ALL
SELECT
    'tfc_target_without_chv_team_match',
    count(*)
FROM tfc_bridge
WHERE matched_chv_team_count = 0
UNION ALL
SELECT
    'tfc_target_to_chv_multiple_district_warning',
    count(*)
FROM tfc_bridge
WHERE matched_chv_team_count = 1
  AND matched_active_district_count > 1
ORDER BY queue_name;
