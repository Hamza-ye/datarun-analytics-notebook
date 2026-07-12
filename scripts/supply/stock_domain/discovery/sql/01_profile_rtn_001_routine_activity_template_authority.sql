-- RTN-001 read-only profile: routine activity/template authority.
--
-- Pass A discovers configured stock-like activity/template scope from generic
-- platform/reference evidence. Observed submissions are profiled separately as
-- participation evidence. Current routine declarations are compared only in
-- the final sections.

\pset null 'NULL'
\pset pager off
\timing on

BEGIN TRANSACTION READ ONLY;

\echo 'RTN001-01 mirror identity and source freshness'
SELECT
    current_database() AS database_name,
    current_user AS database_user,
    version() AS database_version,
    now() AS profiled_at;

SELECT 'activity' AS source_table, max(_airbyte_extracted_at) AS latest_extract
FROM public.activity
UNION ALL
SELECT 'assignment', max(_airbyte_extracted_at) FROM public.assignment
UNION ALL
SELECT 'team', max(_airbyte_extracted_at) FROM public.team
UNION ALL
SELECT 'data_template', max(_airbyte_extracted_at) FROM public.data_template
UNION ALL
SELECT 'data_submission', max(_airbyte_extracted_at) FROM public.data_submission
UNION ALL
SELECT 'events', max(_airbyte_extracted_at) FROM public.events
UNION ALL
SELECT 'tall_canonical', max(_airbyte_extracted_at) FROM public.tall_canonical
ORDER BY source_table;

\echo 'RTN001-02 stock-like template catalog independent of current routine objects'
SELECT
    dt.uid AS template_uid,
    dt.code AS template_code,
    dt.name AS template_name,
    dt.version_number,
    COALESCE(dt.deleted, false) AS template_deleted,
    count(ce.id) AS canonical_fields,
    count(*) FILTER (
        WHERE ce.safe_name IN ('wh_category', 'wh_category_hf')
    ) AS category_fields,
    count(*) FILTER (WHERE ce.safe_name = 'wh_quantity') AS quantity_fields,
    count(*) FILTER (WHERE ce.safe_name = 'consumed_quantity')
        AS consumed_quantity_fields,
    count(*) FILTER (WHERE ce.safe_name = 'dateonly') AS business_date_fields
FROM public.data_template dt
LEFT JOIN public.canonical_element ce
    ON ce.template_uid = dt.uid
WHERE lower(
    concat_ws(' ', dt.code, dt.name)
) ~ '(stock|stocktake|receipt|return|supply|warehouse|invoice|transfer)'
GROUP BY
    dt.uid,
    dt.code,
    dt.name,
    dt.version_number,
    COALESCE(dt.deleted, false)
ORDER BY dt.code, dt.version_number, dt.uid;

\echo 'RTN001-03 configured activity/template scope for stock-like templates'
SELECT
    ats.project_uid,
    ats.project_code,
    ats.project_name,
    ats.project_disabled_flag,
    ats.activity_uid,
    ats.activity_code,
    ats.activity_name,
    ats.activity_disabled_flag,
    ats.planned_start_date,
    ats.planned_end_date,
    ats.template_uid,
    ats.template_code,
    ats.template_name,
    ats.template_version_number,
    ats.template_deleted_flag,
    ats.active_assignments,
    ats.active_assignment_teams,
    ats.active_assignment_org_units,
    ats.team_add_permission_assignment_rows,
    ats.assignment_team_add_permission_teams,
    ats.team_add_permission_rows,
    ats.team_add_permission_teams,
    ats.activity_template_scope_status,
    ats.quality_status
FROM ref_core.activity_template_scope ats
WHERE lower(
    concat_ws(' ', ats.template_code, ats.template_name)
) ~ '(stock|stocktake|receipt|return|supply|warehouse|invoice|transfer)'
ORDER BY
    ats.activity_code,
    ats.template_code,
    ats.template_version_number,
    ats.template_uid;

\echo 'RTN001-03B complete configured template context for current routine candidate activities'
SELECT
    ats.project_uid,
    ats.project_code,
    ats.project_name,
    ats.activity_uid,
    ats.activity_code,
    ats.activity_name,
    ats.activity_disabled_flag,
    ats.template_uid,
    ats.template_code,
    ats.template_name,
    ats.template_version_number,
    ats.active_assignments,
    ats.active_assignment_teams,
    ats.active_assignment_org_units,
    ats.team_add_permission_assignment_rows,
    ats.assignment_team_add_permission_teams,
    ats.team_add_permission_rows,
    ats.team_add_permission_teams,
    ats.activity_template_scope_status,
    ats.quality_status
FROM ref_core.activity_template_scope ats
WHERE ats.activity_uid IN ('OKP7MWeEEZe', 'c1bnCUk9Ywi')
ORDER BY ats.activity_code, ats.template_code, ats.template_uid;

\echo 'RTN001-04 raw assignment-form and team-permission agreement for stock-like scope'
WITH assignment_form AS (
    SELECT
        p.uid AS project_uid,
        p.code AS project_code,
        a.uid AS activity_uid,
        a.code AS activity_code,
        ass.uid AS assignment_uid,
        ass.status AS assignment_status,
        COALESCE(ass.deleted, false) AS assignment_deleted,
        ass.deleted_at AS assignment_deleted_at,
        ass.created_date AS assignment_created_date,
        ass.start_day AS assignment_start_day,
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
    JOIN public.project p ON p.id = a.project_id
    JOIN public.team team ON team.id = ass.team_id
    JOIN public.org_unit ou ON ou.id = ass.org_unit_id
    CROSS JOIN LATERAL jsonb_array_elements_text(
        COALESCE(NULLIF(ass.forms::text, '')::jsonb, '[]'::jsonb)
    ) AS f(template_uid)
), candidate AS (
    SELECT af.*, dt.code AS template_code, dt.name AS template_name
    FROM assignment_form af
    JOIN public.data_template dt ON dt.uid = af.template_uid
    WHERE lower(concat_ws(' ', dt.code, dt.name))
        ~ '(stock|stocktake|receipt|return|supply|warehouse|invoice|transfer)'
)
SELECT
    project_uid,
    project_code,
    activity_uid,
    activity_code,
    template_uid,
    template_code,
    count(*) AS assignment_form_rows,
    count(*) FILTER (
        WHERE NOT assignment_deleted
          AND assignment_deleted_at IS NULL
    ) AS active_assignment_form_rows,
    count(*) FILTER (
        WHERE NOT assignment_deleted
          AND assignment_deleted_at IS NULL
          AND NOT team_disabled
          AND team_can_add_submission
    ) AS active_fully_eligible_rows,
    count(*) FILTER (
        WHERE NOT assignment_deleted
          AND assignment_deleted_at IS NULL
          AND team_disabled
    ) AS active_assignment_disabled_team_rows,
    count(*) FILTER (
        WHERE NOT assignment_deleted
          AND assignment_deleted_at IS NULL
          AND NOT team_can_add_submission
    ) AS active_assignment_without_add_permission_rows,
    count(DISTINCT team_uid) FILTER (
        WHERE NOT assignment_deleted
          AND assignment_deleted_at IS NULL
    ) AS active_teams,
    count(DISTINCT target_org_unit_uid) FILTER (
        WHERE NOT assignment_deleted
          AND assignment_deleted_at IS NULL
    ) AS active_target_org_units,
    min(assignment_created_date) AS min_assignment_created_date,
    max(assignment_created_date) AS max_assignment_created_date,
    min(assignment_start_day) AS min_assignment_start_day,
    max(assignment_start_day) AS max_assignment_start_day
FROM candidate
GROUP BY
    project_uid,
    project_code,
    activity_uid,
    activity_code,
    template_uid,
    template_code
ORDER BY activity_code, template_code, template_uid;

\echo 'RTN001-05 assignment lifecycle profile for independently discovered routine candidates'
SELECT
    a.uid AS activity_uid,
    a.code AS activity_code,
    COALESCE(a.disabled, false) AS activity_disabled,
    COALESCE(ass.status, 'NULL') AS assignment_status,
    COALESCE(ass.deleted, false) AS assignment_deleted,
    (ass.deleted_at IS NOT NULL) AS assignment_deleted_at_present,
    COALESCE(team.disabled, false) AS team_disabled,
    count(*) AS assignments,
    count(DISTINCT ass.team_id) AS teams,
    count(DISTINCT ass.org_unit_id) AS target_org_units,
    min(ass.created_date) AS min_created_date,
    max(ass.created_date) AS max_created_date,
    min(ass.start_day) AS min_start_day,
    max(ass.start_day) AS max_start_day
FROM public.assignment ass
JOIN public.activity a ON a.id = ass.activity_id
JOIN public.team team ON team.id = ass.team_id
WHERE a.uid IN ('OKP7MWeEEZe', 'c1bnCUk9Ywi')
GROUP BY
    a.uid,
    a.code,
    COALESCE(a.disabled, false),
    COALESCE(ass.status, 'NULL'),
    COALESCE(ass.deleted, false),
    (ass.deleted_at IS NOT NULL),
    COALESCE(team.disabled, false)
ORDER BY a.code, assignments DESC;

\echo 'RTN001-06 template versions and canonical field roles for current candidate templates'
SELECT
    dt.uid AS template_uid,
    dt.code AS template_code,
    dt.name AS template_name,
    dt.version_number AS current_template_version,
    COALESCE(dt.deleted, false) AS template_deleted,
    dtv.uid AS template_version_uid,
    dtv.version_number,
    count(ce.id) AS canonical_fields,
    array_agg(DISTINCT ce.safe_name ORDER BY ce.safe_name)
        FILTER (
            WHERE ce.safe_name IN (
                'dateonly',
                'wh_vouchernumber',
                'wh_category',
                'wh_category_hf',
                'wh_quantity',
                'consumed_quantity',
                'wh_uom',
                'wh_entry_type'
            )
        ) AS stock_relevant_safe_names
FROM public.data_template dt
LEFT JOIN public.data_template_version dtv
    ON dtv.template_uid = dt.uid
LEFT JOIN public.canonical_element ce
    ON ce.template_uid = dt.uid
WHERE dt.uid IN (
    'z0xxGWenaov',
    'eKCIxhng48k',
    'TL8aYAW2SkP',
    'M3fdtzBSpn8',
    'm47cGQCkrKC',
    'QBVcGxiko2q'
)
GROUP BY
    dt.uid,
    dt.code,
    dt.name,
    dt.version_number,
    COALESCE(dt.deleted, false),
    dtv.uid,
    dtv.version_number
ORDER BY dt.code, dtv.version_number, dtv.uid;

\echo 'RTN001-07 nondeleted observed stock-like participation, not current scope authority'
WITH observed AS (
    SELECT
        p.uid AS project_uid,
        p.code AS project_code,
        a.uid AS activity_uid,
        a.code AS activity_code,
        dt.uid AS template_uid,
        dt.code AS template_code,
        e.event_id,
        e.parent_event_id,
        e.submission_uid,
        e.assignment_uid,
        e.team_uid,
        e.org_unit_uid,
        e.created_at,
        ds.created_date AS submission_created_date,
        ds.last_modified_date AS submission_last_modified_date
    FROM public.events e
    JOIN public.data_submission ds
        ON ds.uid = e.submission_uid
       AND ds.activity_uid = e.activity_uid
       AND ds.template_uid = e.template_uid
    JOIN public.activity a ON a.uid = e.activity_uid
    JOIN public.project p ON p.id = a.project_id
    JOIN public.data_template dt ON dt.uid = e.template_uid
    WHERE e.deleted_at IS NULL
      AND NOT COALESCE(ds.deleted, false)
      AND ds.deleted_at IS NULL
      AND lower(concat_ws(' ', dt.code, dt.name))
          ~ '(stock|stocktake|receipt|return|supply|warehouse|invoice|transfer)'
)
SELECT
    project_uid,
    project_code,
    activity_uid,
    activity_code,
    template_uid,
    template_code,
    count(*) AS nondeleted_events,
    count(*) FILTER (WHERE parent_event_id IS NULL) AS nondeleted_root_events,
    count(*) FILTER (WHERE parent_event_id IS NOT NULL)
        AS nondeleted_detail_events,
    count(DISTINCT submission_uid) AS nondeleted_submissions,
    count(DISTINCT assignment_uid) AS observed_assignments,
    count(DISTINCT team_uid) AS observed_teams,
    count(DISTINCT org_unit_uid) AS observed_org_units,
    min(created_at) AS min_event_created_at,
    max(created_at) AS max_event_created_at,
    min(submission_created_date) AS min_submission_created_date,
    max(submission_created_date) AS max_submission_created_date,
    max(submission_last_modified_date) AS max_submission_last_modified_date
FROM observed
GROUP BY
    project_uid,
    project_code,
    activity_uid,
    activity_code,
    template_uid,
    template_code
ORDER BY activity_code, template_code, template_uid;

\echo 'RTN001-08 observed participation compared with configured operational scope'
WITH observed_pair AS (
    SELECT
        e.activity_uid,
        e.template_uid,
        count(*) FILTER (WHERE e.parent_event_id IS NULL)
            AS nondeleted_root_events,
        count(DISTINCT e.submission_uid) AS nondeleted_submissions
    FROM public.events e
    JOIN public.data_submission ds
        ON ds.uid = e.submission_uid
       AND ds.activity_uid = e.activity_uid
       AND ds.template_uid = e.template_uid
    JOIN public.data_template dt ON dt.uid = e.template_uid
    WHERE e.deleted_at IS NULL
      AND NOT COALESCE(ds.deleted, false)
      AND ds.deleted_at IS NULL
      AND lower(concat_ws(' ', dt.code, dt.name))
          ~ '(stock|stocktake|receipt|return|supply|warehouse|invoice|transfer)'
    GROUP BY e.activity_uid, e.template_uid
)
SELECT
    op.activity_uid,
    a.code AS activity_code,
    op.template_uid,
    dt.code AS template_code,
    op.nondeleted_root_events,
    op.nondeleted_submissions,
    COALESCE(ats.active_assignments, 0) AS active_assignments,
    COALESCE(ats.team_add_permission_assignment_rows, 0)
        AS team_add_permission_assignment_rows,
    COALESCE(
        ats.activity_template_scope_status,
        'no_configured_scope_row'
    ) AS activity_template_scope_status,
    COALESCE(ats.quality_status, 'unresolved') AS scope_quality_status
FROM observed_pair op
JOIN public.activity a ON a.uid = op.activity_uid
JOIN public.data_template dt ON dt.uid = op.template_uid
LEFT JOIN ref_core.activity_template_scope ats
    ON ats.activity_uid = op.activity_uid
   AND ats.template_uid = op.template_uid
ORDER BY a.code, dt.code, op.template_uid;

\echo 'RTN001-09 nondeleted root-event alignment to current assignment/form/permission scope'
WITH root_event AS (
    SELECT
        e.activity_uid,
        e.template_uid,
        e.event_id,
        e.submission_uid,
        e.assignment_uid,
        e.team_uid,
        e.org_unit_uid
    FROM public.events e
    JOIN public.data_submission ds
        ON ds.uid = e.submission_uid
       AND ds.activity_uid = e.activity_uid
       AND ds.template_uid = e.template_uid
    JOIN public.data_template dt ON dt.uid = e.template_uid
    WHERE e.parent_event_id IS NULL
      AND e.deleted_at IS NULL
      AND NOT COALESCE(ds.deleted, false)
      AND ds.deleted_at IS NULL
      AND e.activity_uid IN ('OKP7MWeEEZe', 'c1bnCUk9Ywi')
      AND lower(concat_ws(' ', dt.code, dt.name))
          ~ '(stock|stocktake|receipt|return|supply|warehouse|invoice|transfer)'
), aligned AS (
    SELECT
        re.*,
        ass.id AS matched_assignment_id,
        a.uid AS assignment_activity_uid,
        team.uid AS assignment_team_uid,
        ou.uid AS assignment_org_unit_uid,
        COALESCE(ass.deleted, false) AS assignment_deleted,
        ass.deleted_at AS assignment_deleted_at,
        COALESCE(team.disabled, false) AS team_disabled,
        COALESCE(NULLIF(ass.forms::text, '')::jsonb, '[]'::jsonb)
            ? re.template_uid AS assignment_has_template,
        EXISTS (
            SELECT 1
            FROM jsonb_array_elements(
                COALESCE(
                    NULLIF(team.form_permissions::text, '')::jsonb,
                    '[]'::jsonb
                )
            ) AS fp(form_permission)
            WHERE fp.form_permission ->> 'form' = re.template_uid
              AND COALESCE(
                    fp.form_permission -> 'permissions',
                    '[]'::jsonb
                  ) ? 'ADD_SUBMISSIONS'
        ) AS team_can_add_submission
    FROM root_event re
    LEFT JOIN public.assignment ass ON ass.uid = re.assignment_uid
    LEFT JOIN public.activity a ON a.id = ass.activity_id
    LEFT JOIN public.team team ON team.id = ass.team_id
    LEFT JOIN public.org_unit ou ON ou.id = ass.org_unit_id
)
SELECT
    activity_uid,
    template_uid,
    count(*) AS nondeleted_root_events,
    count(*) FILTER (WHERE matched_assignment_id IS NULL)
        AS missing_assignment_rows,
    count(*) FILTER (
        WHERE matched_assignment_id IS NOT NULL
          AND assignment_activity_uid IS DISTINCT FROM activity_uid
    ) AS assignment_activity_mismatch_rows,
    count(*) FILTER (
        WHERE matched_assignment_id IS NOT NULL
          AND assignment_team_uid IS DISTINCT FROM team_uid
    ) AS assignment_team_mismatch_rows,
    count(*) FILTER (
        WHERE matched_assignment_id IS NOT NULL
          AND assignment_org_unit_uid IS DISTINCT FROM org_unit_uid
    ) AS assignment_org_unit_mismatch_rows,
    count(*) FILTER (
        WHERE matched_assignment_id IS NOT NULL
          AND (assignment_deleted OR assignment_deleted_at IS NOT NULL)
    ) AS current_deleted_assignment_rows,
    count(*) FILTER (
        WHERE matched_assignment_id IS NOT NULL AND team_disabled
    ) AS current_disabled_team_rows,
    count(*) FILTER (
        WHERE matched_assignment_id IS NOT NULL AND NOT assignment_has_template
    ) AS current_assignment_missing_template_rows,
    count(*) FILTER (
        WHERE matched_assignment_id IS NOT NULL AND NOT team_can_add_submission
    ) AS current_team_missing_add_permission_rows
FROM aligned
GROUP BY activity_uid, template_uid
ORDER BY activity_uid, template_uid;

\echo 'RTN001-10 generic semantic-role coverage for current routine candidate activities'
SELECT
    a.uid AS activity_uid,
    a.code AS activity_code,
    ar.domain_area,
    ar.work_family_key,
    ar.activity_semantic_role,
    ar.activity_semantic_status,
    atr.template_uid,
    atr.template_code,
    atr.template_semantic_role,
    atr.template_semantic_status,
    atr.quality_status
FROM public.activity a
LEFT JOIN ref_core.activity_semantic_role ar
    ON ar.activity_uid = a.uid
LEFT JOIN ref_core.activity_template_semantic_role atr
    ON atr.activity_semantic_role_key = ar.activity_semantic_role_key
WHERE a.uid IN ('OKP7MWeEEZe', 'c1bnCUk9Ywi')
ORDER BY a.code, atr.template_code, atr.template_uid;

\echo 'RTN001-11 current source-authority and target-list coverage for routine candidates'
SELECT
    source_authority_key,
    authority_slice,
    domain_question,
    layer_role,
    primary_source_tables,
    source_filter_policy,
    implementation_status
FROM ref_core.source_authority_registry
WHERE source_authority_key IN (
    'supply_routine_receipt_scope',
    'supply_routine_receipt_source_mu_context',
    'supply_routine_receipt_target_mu_route_group',
    'supply_hf_stocktake_reporting_scope'
)
ORDER BY source_authority_key;

SELECT
    source_authority_key,
    activity_uid,
    template_uid,
    target_list_name,
    count(*) AS target_rows,
    count(DISTINCT assignment_uid) AS assignments,
    count(DISTINCT team_uid) AS teams,
    count(DISTINCT target_org_unit_uid) AS target_org_units,
    count(*) FILTER (WHERE quality_status = 'valid') AS valid_rows,
    count(*) FILTER (WHERE quality_status = 'valid_with_warning')
        AS warning_rows,
    count(*) FILTER (WHERE quality_status = 'unresolved') AS unresolved_rows
FROM ref_core.target_list
WHERE source_authority_key IN (
    'supply_routine_receipt_scope',
    'supply_hf_stocktake_reporting_scope'
)
GROUP BY
    source_authority_key,
    activity_uid,
    template_uid,
    target_list_name
ORDER BY source_authority_key;

ROLLBACK;
