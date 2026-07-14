-- RTN-001 focused read-only follow-up for the two routine candidate activities
-- and surrounding stock-like template evidence found by profile 01.

\pset null 'NULL'
\pset pager off
\timing on

BEGIN TRANSACTION READ ONLY;

\echo 'RTN001F-01 activity and project metadata'
SELECT
    p.uid AS project_uid,
    p.code AS project_code,
    p.name AS project_name,
    COALESCE(p.disabled, false) AS project_disabled,
    a.uid AS activity_uid,
    a.code AS activity_code,
    a.name AS activity_name,
    COALESCE(a.disabled, false) AS activity_disabled,
    a.start_date,
    a.end_date,
    a.created_date,
    a.last_modified_date
FROM public.activity a
JOIN public.project p ON p.id = a.project_id
WHERE a.uid IN ('OKP7MWeEEZe', 'c1bnCUk9Ywi')
ORDER BY a.code;

\echo 'RTN001F-02 complete current assignment/form/permission scope'
SELECT
    ats.activity_uid,
    ats.activity_code,
    ats.template_uid,
    ats.template_code,
    ats.template_name,
    ats.template_version_number,
    ats.active_assignments,
    ats.active_assignment_teams,
    ats.active_assignment_org_units,
    ats.team_add_permission_assignment_rows,
    ats.assignment_team_add_permission_teams,
    ats.team_permission_rows,
    ats.team_add_permission_rows,
    ats.team_add_permission_teams,
    ats.activity_template_scope_status,
    ats.quality_status
FROM ref_core.activity_template_scope ats
WHERE ats.activity_uid IN ('OKP7MWeEEZe', 'c1bnCUk9Ywi')
ORDER BY ats.activity_code, ats.template_code, ats.template_uid;

\echo 'RTN001F-03 raw current assignment template coverage'
WITH assignment_form AS (
    SELECT
        a.uid AS activity_uid,
        a.code AS activity_code,
        ass.uid AS assignment_uid,
        ass.status AS assignment_status,
        ass.created_date,
        ass.start_day,
        COALESCE(ass.deleted, false) AS assignment_deleted,
        ass.deleted_at,
        team.uid AS team_uid,
        team.code AS team_code,
        COALESCE(team.disabled, false) AS team_disabled,
        ou.uid AS target_org_unit_uid,
        ou.code AS target_org_unit_code,
        f.template_uid,
        EXISTS (
            SELECT 1
            FROM jsonb_array_elements(
                COALESCE(
                    NULLIF(team.form_permissions::text, '')::jsonb,
                    '[]'::jsonb
                )
            ) AS fp(form_permission)
            WHERE fp.form_permission ->> 'form' = f.template_uid
              AND COALESCE(
                    fp.form_permission -> 'permissions',
                    '[]'::jsonb
                  ) ? 'ADD_SUBMISSIONS'
        ) AS team_can_add_submission
    FROM public.assignment ass
    JOIN public.activity a ON a.id = ass.activity_id
    JOIN public.team team ON team.id = ass.team_id
    JOIN public.org_unit ou ON ou.id = ass.org_unit_id
    CROSS JOIN LATERAL jsonb_array_elements_text(
        COALESCE(NULLIF(ass.forms::text, '')::jsonb, '[]'::jsonb)
    ) AS f(template_uid)
    WHERE a.uid IN ('OKP7MWeEEZe', 'c1bnCUk9Ywi')
)
SELECT
    af.activity_uid,
    af.activity_code,
    af.template_uid,
    dt.code AS template_code,
    count(*) AS assignment_form_rows,
    count(*) FILTER (
        WHERE NOT af.assignment_deleted AND af.deleted_at IS NULL
    ) AS active_assignment_rows,
    count(*) FILTER (
        WHERE NOT af.assignment_deleted
          AND af.deleted_at IS NULL
          AND NOT af.team_disabled
          AND af.team_can_add_submission
    ) AS active_fully_eligible_rows,
    count(DISTINCT af.team_uid) FILTER (
        WHERE NOT af.assignment_deleted AND af.deleted_at IS NULL
    ) AS active_teams,
    count(DISTINCT af.target_org_unit_uid) FILTER (
        WHERE NOT af.assignment_deleted AND af.deleted_at IS NULL
    ) AS active_target_org_units,
    min(af.created_date) FILTER (
        WHERE NOT af.assignment_deleted AND af.deleted_at IS NULL
    ) AS min_active_assignment_created,
    max(af.created_date) FILTER (
        WHERE NOT af.assignment_deleted AND af.deleted_at IS NULL
    ) AS max_active_assignment_created,
    min(af.start_day) FILTER (
        WHERE NOT af.assignment_deleted AND af.deleted_at IS NULL
    ) AS min_active_start_day,
    max(af.start_day) FILTER (
        WHERE NOT af.assignment_deleted AND af.deleted_at IS NULL
    ) AS max_active_start_day
FROM assignment_form af
LEFT JOIN public.data_template dt ON dt.uid = af.template_uid
GROUP BY af.activity_uid, af.activity_code, af.template_uid, dt.code
ORDER BY af.activity_code, dt.code, af.template_uid;

\echo 'RTN001F-04 team permission coverage independent of assignments'
WITH team_permission AS (
    SELECT
        a.uid AS activity_uid,
        a.code AS activity_code,
        team.uid AS team_uid,
        team.code AS team_code,
        COALESCE(team.disabled, false) AS team_disabled,
        fp.form_permission ->> 'form' AS template_uid,
        COALESCE(
            fp.form_permission -> 'permissions',
            '[]'::jsonb
        ) ? 'ADD_SUBMISSIONS' AS can_add_submission
    FROM public.team team
    JOIN public.activity a ON a.id = team.activity_id
    CROSS JOIN LATERAL jsonb_array_elements(
        COALESCE(
            NULLIF(team.form_permissions::text, '')::jsonb,
            '[]'::jsonb
        )
    ) AS fp(form_permission)
    WHERE a.uid IN ('OKP7MWeEEZe', 'c1bnCUk9Ywi')
)
SELECT
    tp.activity_uid,
    tp.activity_code,
    tp.template_uid,
    dt.code AS template_code,
    count(*) AS permission_rows,
    count(*) FILTER (
        WHERE NOT tp.team_disabled AND tp.can_add_submission
    ) AS enabled_add_permission_rows,
    count(DISTINCT tp.team_uid) AS teams,
    count(DISTINCT tp.team_uid) FILTER (
        WHERE NOT tp.team_disabled AND tp.can_add_submission
    ) AS enabled_add_permission_teams
FROM team_permission tp
LEFT JOIN public.data_template dt ON dt.uid = tp.template_uid
GROUP BY tp.activity_uid, tp.activity_code, tp.template_uid, dt.code
ORDER BY tp.activity_code, dt.code, tp.template_uid;

\echo 'RTN001F-05 canonical field dictionary for surrounding routine templates'
SELECT
    dt.uid AS template_uid,
    dt.code AS template_code,
    ce.id AS canonical_element_id,
    ce.safe_name,
    ce.canonical_path,
    ce.data_type,
    ce.semantic_type,
    ce.parent_repeat_id
FROM public.data_template dt
JOIN public.canonical_element ce ON ce.template_uid = dt.uid
WHERE dt.uid IN (
    'z0xxGWenaov',
    'eKCIxhng48k',
    'TL8aYAW2SkP',
    'M3fdtzBSpn8',
    'm47cGQCkrKC',
    'QBVcGxiko2q'
)
ORDER BY dt.code, ce.canonical_path, ce.id;

\echo 'RTN001F-06 nondeleted observed root evidence for surrounding routine pairs'
WITH root_event AS (
    SELECT
        e.activity_uid,
        a.code AS activity_code,
        e.template_uid,
        dt.code AS template_code,
        e.event_id,
        e.submission_uid,
        e.assignment_uid,
        e.team_uid,
        e.org_unit_uid,
        ds.template_version_no,
        ds.template_version_uid,
        ds.created_date AS submission_created_date,
        ds.last_modified_date AS submission_last_modified_date
    FROM public.events e
    JOIN public.data_submission ds
        ON ds.uid = e.submission_uid
       AND ds.activity_uid = e.activity_uid
       AND ds.template_uid = e.template_uid
    JOIN public.activity a ON a.uid = e.activity_uid
    JOIN public.data_template dt ON dt.uid = e.template_uid
    WHERE e.parent_event_id IS NULL
      AND e.deleted_at IS NULL
      AND NOT COALESCE(ds.deleted, false)
      AND ds.deleted_at IS NULL
      AND e.activity_uid IN ('OKP7MWeEEZe', 'c1bnCUk9Ywi')
      AND e.template_uid IN (
          'z0xxGWenaov',
          'eKCIxhng48k',
          'TL8aYAW2SkP',
          'M3fdtzBSpn8',
          'm47cGQCkrKC',
          'QBVcGxiko2q'
      )
), business_date AS (
    SELECT
        tc.activity_uid,
        tc.template_uid,
        tc.submission_uid,
        max(
            CASE
                WHEN left(tc.value_text, 10) ~ '^\d{4}-\d{2}-\d{2}$'
                    THEN left(tc.value_text, 10)::date
            END
        ) AS parsed_business_date
    FROM public.tall_canonical tc
    JOIN public.canonical_element ce
        ON ce.id = tc.canonical_element_id
       AND ce.template_uid = tc.template_uid
    WHERE tc.activity_uid IN ('OKP7MWeEEZe', 'c1bnCUk9Ywi')
      AND tc.template_uid IN (
          'z0xxGWenaov',
          'eKCIxhng48k',
          'TL8aYAW2SkP',
          'M3fdtzBSpn8',
          'm47cGQCkrKC',
          'QBVcGxiko2q'
      )
      AND ce.safe_name = 'dateonly'
    GROUP BY tc.activity_uid, tc.template_uid, tc.submission_uid
)
SELECT
    re.activity_uid,
    re.activity_code,
    re.template_uid,
    re.template_code,
    count(*) AS nondeleted_root_events,
    count(DISTINCT re.assignment_uid) AS assignments,
    count(DISTINCT re.team_uid) AS teams,
    count(DISTINCT re.org_unit_uid) AS org_units,
    min(re.submission_created_date) AS min_submission_created,
    max(re.submission_created_date) AS max_submission_created,
    max(re.submission_last_modified_date) AS max_submission_modified,
    min(bd.parsed_business_date) AS min_business_date,
    max(bd.parsed_business_date) AS max_business_date,
    count(*) FILTER (WHERE bd.parsed_business_date IS NULL)
        AS roots_without_parsed_business_date,
    array_agg(DISTINCT re.template_version_no ORDER BY re.template_version_no)
        AS submitted_template_versions
FROM root_event re
LEFT JOIN business_date bd
    ON bd.activity_uid = re.activity_uid
   AND bd.template_uid = re.template_uid
   AND bd.submission_uid = re.submission_uid
GROUP BY
    re.activity_uid,
    re.activity_code,
    re.template_uid,
    re.template_code
ORDER BY re.activity_code, re.template_code, re.template_uid;

\echo 'RTN001F-07 latest active receipt-scope assignments'
SELECT
    ass.uid AS assignment_uid,
    ass.created_date,
    ass.last_modified_date,
    ass.start_day,
    ass.status,
    team.uid AS team_uid,
    team.code AS team_code,
    ou.uid AS target_org_unit_uid,
    ou.code AS target_org_unit_code,
    ou.name AS target_org_unit_name,
    COALESCE(NULLIF(ass.forms::text, '')::jsonb, '[]'::jsonb) AS forms
FROM public.assignment ass
JOIN public.activity a ON a.id = ass.activity_id
JOIN public.team team ON team.id = ass.team_id
JOIN public.org_unit ou ON ou.id = ass.org_unit_id
WHERE a.uid = 'OKP7MWeEEZe'
  AND NOT COALESCE(ass.deleted, false)
  AND ass.deleted_at IS NULL
  AND COALESCE(NULLIF(ass.forms::text, '')::jsonb, '[]'::jsonb)
      ? 'z0xxGWenaov'
ORDER BY ass.created_date DESC, ass.uid DESC
LIMIT 10;

ROLLBACK;
