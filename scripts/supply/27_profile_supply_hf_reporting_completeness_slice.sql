-- Profile the HF reporting completeness denominator slice.
--
-- This is read-only. It checks the planned HF reporting scope from
-- public.assignment and the observed stocktake reporting evidence from
-- public.events/public.tall_canonical before building the parked candidate
-- surfaces.

\pset null 'NULL'

\echo '1) hf_msr / wh_stocktake_hf_901 scope and eligibility'
WITH scope AS (
    SELECT
        a.id AS activity_id,
        a.uid AS activity_uid,
        a.code AS activity_code,
        a.name AS activity_name,
        COALESCE(a.disabled, false) AS activity_disabled,
        dt.uid AS template_uid,
        dt.code AS template_code,
        dt.name AS template_name,
        COALESCE(dt.deleted, false) AS template_deleted
    FROM public.activity a
    JOIN public.data_template dt
        ON dt.uid = 'eKCIxhng48k'
    WHERE a.uid = 'c1bnCUk9Ywi'
),
assignment_scope AS (
    SELECT
        s.*,
        ass.uid AS assignment_uid,
        COALESCE(ass.deleted, false) AS assignment_deleted,
        ass.deleted_at AS assignment_deleted_at,
        t.uid AS team_uid,
        t.code AS team_code,
        COALESCE(t.disabled, false) AS team_disabled,
        ou.uid AS target_org_unit_uid,
        ou.code AS target_org_unit_code,
        ou.name AS target_org_unit_name,
        ou.level AS target_org_unit_level,
        COALESCE(NULLIF(ass.forms, '')::jsonb, '[]'::jsonb) ? s.template_uid
            AS assignment_allows_template,
        EXISTS (
            SELECT 1
            FROM jsonb_array_elements(
                COALESCE(NULLIF(t.form_permissions, '')::jsonb, '[]'::jsonb)
            ) AS fp(form_permission)
            WHERE fp.form_permission ->> 'form' = s.template_uid
              AND COALESCE(fp.form_permission -> 'permissions', '[]'::jsonb)
                    ? 'ADD_SUBMISSIONS'
        ) AS team_allows_template
    FROM scope s
    JOIN public.assignment ass
        ON ass.activity_id = s.activity_id
    LEFT JOIN public.team t
        ON t.id = ass.team_id
    LEFT JOIN public.org_unit ou
        ON ou.id = ass.org_unit_id
)
SELECT
    activity_code,
    template_code,
    count(*) AS assignments,
    count(*) FILTER (
        WHERE NOT assignment_deleted
          AND assignment_deleted_at IS NULL
    ) AS active_assignments,
    count(*) FILTER (
        WHERE NOT assignment_deleted
          AND assignment_deleted_at IS NULL
          AND NOT team_disabled
          AND assignment_allows_template
          AND team_allows_template
    ) AS eligible_assignments,
    count(DISTINCT team_uid) FILTER (
        WHERE NOT assignment_deleted
          AND assignment_deleted_at IS NULL
          AND NOT team_disabled
          AND assignment_allows_template
          AND team_allows_template
    ) AS eligible_teams,
    count(DISTINCT target_org_unit_uid) FILTER (
        WHERE NOT assignment_deleted
          AND assignment_deleted_at IS NULL
          AND NOT team_disabled
          AND assignment_allows_template
          AND team_allows_template
    ) AS eligible_target_org_units,
    count(*) FILTER (WHERE target_org_unit_uid IS NULL) AS rows_without_target_ou,
    count(*) FILTER (WHERE team_uid IS NULL) AS rows_without_team,
    count(*) FILTER (WHERE team_disabled) AS disabled_team_rows,
    count(*) FILTER (WHERE NOT assignment_allows_template) AS assignment_form_blocked_rows,
    count(*) FILTER (WHERE NOT team_allows_template) AS team_permission_blocked_rows
FROM assignment_scope
GROUP BY activity_code, template_code
ORDER BY activity_code, template_code;

\echo '2) eligible target org-unit bridge to dims.dim_health_facilities'
WITH hf_registry AS (
    SELECT hf_code::text AS hf_code, min(hf_name) AS hf_name
    FROM dims.dim_health_facilities
    GROUP BY hf_code::text
),
eligible_scope AS (
    SELECT
        ass.uid AS assignment_uid,
        t.uid AS team_uid,
        ou.uid AS target_org_unit_uid,
        ou.code AS target_org_unit_code,
        ou.name AS target_org_unit_name,
        ou.level AS target_org_unit_level,
        hfr.hf_code AS dim_hf_code
    FROM public.activity a
    JOIN public.data_template dt
        ON dt.uid = 'eKCIxhng48k'
    JOIN public.assignment ass
        ON ass.activity_id = a.id
    LEFT JOIN public.team t
        ON t.id = ass.team_id
    LEFT JOIN public.org_unit ou
        ON ou.id = ass.org_unit_id
    LEFT JOIN hf_registry hfr
        ON hfr.hf_code = ou.code::text
    WHERE a.uid = 'c1bnCUk9Ywi'
      AND NOT COALESCE(a.disabled, false)
      AND NOT COALESCE(dt.deleted, false)
      AND NOT COALESCE(ass.deleted, false)
      AND ass.deleted_at IS NULL
      AND NOT COALESCE(t.disabled, false)
      AND COALESCE(NULLIF(ass.forms, '')::jsonb, '[]'::jsonb) ? dt.uid
      AND EXISTS (
          SELECT 1
          FROM jsonb_array_elements(
              COALESCE(NULLIF(t.form_permissions, '')::jsonb, '[]'::jsonb)
          ) AS fp(form_permission)
          WHERE fp.form_permission ->> 'form' = dt.uid
            AND COALESCE(fp.form_permission -> 'permissions', '[]'::jsonb)
                ? 'ADD_SUBMISSIONS'
      )
)
SELECT
    CASE
        WHEN dim_hf_code IS NOT NULL THEN 'dims_hf_code'
        WHEN target_org_unit_code IS NOT NULL THEN 'platform_org_unit_code_warning_bridge'
        ELSE 'unresolved'
    END AS bridge_method,
    count(*) AS assignment_rows,
    count(DISTINCT team_uid) AS teams,
    count(DISTINCT target_org_unit_uid) AS target_org_units
FROM eligible_scope
GROUP BY bridge_method
ORDER BY bridge_method;

\echo '3) active stocktake submission participation before event projection'
SELECT
    count(DISTINCT ds.uid) AS active_submissions,
    count(DISTINCT ds.assignment_uid) AS observed_assignments,
    count(DISTINCT ds.team_uid) AS observed_teams,
    count(DISTINCT ds.org_unit_uid) AS observed_submission_org_units,
    min(ds.created_date) AS first_submission_created_date,
    max(ds.created_date) AS last_submission_created_date
FROM public.data_submission ds
WHERE ds.activity_uid = 'c1bnCUk9Ywi'
  AND ds.template_uid = 'eKCIxhng48k'
  AND NOT COALESCE(ds.deleted, false)
  AND ds.deleted_at IS NULL;

\echo '4) stocktake business-date canonical field metadata'
SELECT
    id AS canonical_element_id,
    safe_name,
    canonical_path,
    data_type,
    semantic_type,
    parent_repeat_id
FROM public.canonical_element
WHERE template_uid = 'eKCIxhng48k'
  AND safe_name = 'dateonly'
ORDER BY id;
