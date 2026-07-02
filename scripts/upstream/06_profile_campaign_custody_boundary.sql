-- Profile the campaign/custody movement boundary.
--
-- This is read-only except for temporary tables. It does not create durable
-- custody, ledger, reconciliation, or campaign-specific outputs.
--
-- Known movement templates and activity slices are selected by UID. Codes are
-- displayed as labels and used only in broad discovery sections.

\pset null 'NULL'

DROP TABLE IF EXISTS custody_relevant_template;
CREATE TEMP TABLE custody_relevant_template AS
SELECT
    dt.uid AS template_uid,
    dt.code AS template_code,
    dt.name AS template_name,
    dt.version_number,
    dt.deleted
FROM public.data_template dt
JOIN (
    VALUES
        ('TL8aYAW2SkP'),
        ('z0xxGWenaov'),
        ('m47cGQCkrKC'),
        ('c8cIacTgINs'),
        ('liQui5RJ2Lh'),
        ('QBVcGxiko2q'),
        ('eKCIxhng48k'),
        ('KyX2QVNHAy5'),
        ('PBPpagrcHRm')
) AS template_scope(template_uid)
    ON template_scope.template_uid = dt.uid;

CREATE INDEX custody_relevant_template_uid_idx
    ON custody_relevant_template (template_uid);

DROP TABLE IF EXISTS custody_active_submission;
CREATE TEMP TABLE custody_active_submission AS
SELECT
    ds.uid AS submission_uid,
    ds.activity_uid,
    act.code AS activity_code,
    act.name AS activity_name,
    ds.template_uid,
    rt.template_code,
    ds.template_version_uid,
    ds.assignment_uid,
    ds.team_uid,
    ds.team_code,
    ds.org_unit_uid,
    ds.org_unit_code,
    ds.org_unit_name,
    ds.status AS submission_status,
    ds.created_date,
    ds.last_modified_date
FROM public.data_submission ds
JOIN custody_relevant_template rt
    ON rt.template_uid = ds.template_uid
LEFT JOIN public.activity act
    ON act.uid = ds.activity_uid
WHERE COALESCE(ds.deleted, false) = false
  AND ds.deleted_at IS NULL;

CREATE INDEX custody_active_submission_uid_idx
    ON custody_active_submission (submission_uid);

CREATE INDEX custody_active_submission_activity_template_idx
    ON custody_active_submission (activity_uid, template_uid);

DROP TABLE IF EXISTS custody_active_event;
CREATE TEMP TABLE custody_active_event AS
SELECT
    e.event_id,
    e.parent_event_id,
    e.submission_uid,
    e.activity_uid,
    e.template_uid,
    e.assignment_uid,
    e.team_uid,
    e.org_unit_uid
FROM public.events e
JOIN custody_active_submission ds
    ON ds.submission_uid = e.submission_uid
WHERE e.deleted_at IS NULL;

CREATE INDEX custody_active_event_submission_idx
    ON custody_active_event (submission_uid);

CREATE INDEX custody_active_event_activity_template_idx
    ON custody_active_event (activity_uid, template_uid);

\echo '1) Movement template inventory'
SELECT
    rt.template_code,
    rt.template_uid,
    rt.template_name,
    rt.version_number,
    rt.deleted,
    count(DISTINCT ce.id) AS fields,
    count(DISTINCT ce.id) FILTER (WHERE ce.semantic_type = 'Team') AS team_fields,
    count(DISTINCT ce.id) FILTER (WHERE ce.semantic_type = 'OrgUnit') AS org_unit_fields,
    count(DISTINCT ce.id) FILTER (WHERE ce.semantic_type = 'Repeat') AS repeat_fields
FROM custody_relevant_template rt
LEFT JOIN public.canonical_element ce
    ON ce.template_uid = rt.template_uid
GROUP BY
    rt.template_code,
    rt.template_uid,
    rt.template_name,
    rt.version_number,
    rt.deleted
ORDER BY rt.template_code;

\echo '2) Team reference fields in movement templates'
WITH active_team_values AS (
    SELECT
        tc.canonical_element_id,
        count(*) AS active_value_rows,
        count(DISTINCT tc.value_ref_uid) AS distinct_ref_teams,
        count(*) FILTER (WHERE selected_team.uid IS NULL) AS unresolved_ref_rows
    FROM public.tall_canonical tc
    JOIN custody_active_submission ds
        ON ds.submission_uid = tc.submission_uid
    JOIN public.events e
        ON e.event_id = tc.instance_key
       AND e.submission_uid = tc.submission_uid
       AND e.deleted_at IS NULL
    LEFT JOIN public.team selected_team
        ON selected_team.uid = tc.value_ref_uid
    WHERE tc.value_ref_type = 'Team'
    GROUP BY tc.canonical_element_id
)
SELECT
    rt.template_code,
    ce.id AS canonical_element_id,
    ce.safe_name,
    ce.canonical_path,
    ce.display_label,
    ce.parent_repeat_id,
    COALESCE(cec.safe_name_override, cec.safe_name) AS pivot_output_name,
    COALESCE(atv.active_value_rows, 0) AS active_value_rows,
    COALESCE(atv.distinct_ref_teams, 0) AS distinct_ref_teams,
    COALESCE(atv.unresolved_ref_rows, 0) AS unresolved_ref_rows
FROM custody_relevant_template rt
JOIN public.canonical_element ce
    ON ce.template_uid = rt.template_uid
LEFT JOIN public.canonical_element_config cec
    ON cec.canonical_element_id = ce.id
   AND COALESCE(cec.disabled, false) = false
LEFT JOIN active_team_values atv
    ON atv.canonical_element_id = ce.id
WHERE ce.semantic_type = 'Team'
ORDER BY rt.template_code, ce.canonical_path;

\echo '3) Observed active submissions and events by activity/template'
SELECT
    ds.activity_code,
    ds.activity_uid,
    ds.template_code,
    ds.template_uid,
    count(DISTINCT ds.submission_uid) AS active_submissions,
    count(DISTINCT e.event_id) FILTER (WHERE e.parent_event_id IS NULL)
        AS root_events,
    count(DISTINCT e.event_id) FILTER (WHERE e.parent_event_id IS NOT NULL)
        AS detail_events,
    count(DISTINCT ds.assignment_uid) AS submission_assignments,
    count(DISTINCT ds.team_uid) AS submitting_teams,
    count(DISTINCT ds.org_unit_uid) AS submission_org_units,
    min(ds.created_date) AS first_submission_created,
    max(ds.created_date) AS last_submission_created
FROM custody_active_submission ds
LEFT JOIN custody_active_event e
    ON e.submission_uid = ds.submission_uid
GROUP BY
    ds.activity_code,
    ds.activity_uid,
    ds.template_code,
    ds.template_uid
ORDER BY ds.activity_code, ds.template_code;

\echo '4) Assignment/form eligibility by activity/template'
WITH assignment_template AS (
    SELECT
        act.uid AS activity_uid,
        act.code AS activity_code,
        rt.template_uid,
        rt.template_code,
        ass.uid AS assignment_uid,
        ass.org_unit_id AS target_org_unit_id,
        target_ou.uid AS target_org_unit_uid,
        t.uid AS team_uid,
        t.code AS team_code,
        COALESCE(ass.deleted, false) AS assignment_deleted,
        ass.deleted_at,
        COALESCE(t.disabled, false) AS team_disabled,
        ass.properties_map AS assignment_properties_map,
        t.properties_map AS team_properties_map,
        COALESCE(NULLIF(ass.forms, '')::jsonb, '[]'::jsonb) AS assignment_forms_json,
        COALESCE(NULLIF(t.form_permissions, '')::jsonb, '[]'::jsonb)
            AS team_form_permissions_json
    FROM public.assignment ass
    JOIN public.activity act
        ON act.id = ass.activity_id
    JOIN public.team t
        ON t.id = ass.team_id
    LEFT JOIN public.org_unit target_ou
        ON target_ou.id = ass.org_unit_id
    CROSS JOIN custody_relevant_template rt
    WHERE COALESCE(NULLIF(ass.forms, '')::jsonb, '[]'::jsonb)
          ? rt.template_uid
),
eligible AS (
    SELECT
        assignment_template.*,
        EXISTS (
            SELECT 1
            FROM jsonb_array_elements(
                COALESCE(team_form_permissions_json, '[]'::jsonb)
            ) AS fp(form_permission)
            WHERE fp.form_permission ->> 'form' = template_uid
              AND COALESCE(fp.form_permission -> 'permissions', '[]'::jsonb)
                  ? 'ADD_SUBMISSIONS'
        ) AS team_can_add_submission
    FROM assignment_template
)
SELECT
    e.activity_code,
    e.activity_uid,
    e.template_code,
    e.template_uid,
    count(*) AS assignment_form_rows,
    count(*) FILTER (
        WHERE NOT e.assignment_deleted
          AND e.deleted_at IS NULL
          AND NOT e.team_disabled
    ) AS active_assignment_form_rows,
    count(*) FILTER (
        WHERE NOT e.assignment_deleted
          AND e.deleted_at IS NULL
          AND NOT e.team_disabled
          AND e.team_can_add_submission
    ) AS form_eligible_assignment_rows,
    count(DISTINCT e.team_uid) FILTER (
        WHERE NOT e.assignment_deleted
          AND e.deleted_at IS NULL
          AND NOT e.team_disabled
          AND e.team_can_add_submission
    ) AS form_eligible_teams,
    count(DISTINCT e.target_org_unit_uid) FILTER (
        WHERE NOT e.assignment_deleted
          AND e.deleted_at IS NULL
          AND NOT e.team_disabled
          AND e.team_can_add_submission
    ) AS form_eligible_target_org_units,
    count(*) FILTER (
        WHERE NOT e.assignment_deleted
          AND e.deleted_at IS NULL
          AND NOT e.team_disabled
          AND e.team_can_add_submission
          AND e.target_org_unit_uid IS NULL
    ) AS form_eligible_rows_without_resolved_target_ou,
    count(*) FILTER (
        WHERE e.team_properties_map IS NOT NULL
          AND e.team_properties_map NOT IN ('', '{}')
    ) AS rows_with_team_properties_map,
    count(*) FILTER (
        WHERE e.assignment_properties_map IS NOT NULL
          AND e.assignment_properties_map NOT IN ('', '{}')
    ) AS rows_with_assignment_properties_map
FROM eligible e
GROUP BY
    e.activity_code,
    e.activity_uid,
    e.template_code,
    e.template_uid
ORDER BY e.activity_code, e.template_code;

\echo '5) Observed Team field selections and relation checks'
WITH team_field_values AS (
    SELECT
        ds.activity_uid,
        ds.activity_code,
        ds.template_uid,
        ds.template_code,
        ds.submission_uid,
        ds.assignment_uid,
        ds.team_uid AS submitting_team_uid,
        submit_team.id AS submitting_team_id,
        submit_team.code AS submitting_team_code,
        ce.id AS canonical_element_id,
        ce.safe_name,
        ce.canonical_path,
        tc.value_ref_uid AS selected_team_uid,
        selected_team.id AS selected_team_id,
        selected_team.code AS selected_team_code,
        selected_team.name AS selected_team_name,
        selected_activity.code AS selected_team_activity_code,
        COALESCE(selected_team.disabled, false) AS selected_team_disabled
    FROM public.tall_canonical tc
    JOIN custody_active_submission ds
        ON ds.submission_uid = tc.submission_uid
    JOIN public.events e
        ON e.event_id = tc.instance_key
       AND e.submission_uid = tc.submission_uid
       AND e.deleted_at IS NULL
    JOIN public.canonical_element ce
        ON ce.id = tc.canonical_element_id
    LEFT JOIN public.team submit_team
        ON submit_team.uid = ds.team_uid
    LEFT JOIN public.team selected_team
        ON selected_team.uid = tc.value_ref_uid
    LEFT JOIN public.activity selected_activity
        ON selected_activity.id = selected_team.activity_id
    WHERE ce.semantic_type = 'Team'
      AND tc.value_ref_type = 'Team'
)
SELECT
    tfv.activity_code,
    tfv.template_code,
    tfv.safe_name,
    tfv.canonical_path,
    count(*) AS selected_team_value_rows,
    count(DISTINCT tfv.selected_team_uid) AS selected_teams,
    count(*) FILTER (WHERE tfv.selected_team_uid IS NULL) AS blank_selected_team_rows,
    count(*) FILTER (
        WHERE tfv.selected_team_uid IS NOT NULL
          AND tfv.selected_team_id IS NULL
    ) AS unresolved_selected_team_rows,
    count(DISTINCT tfv.selected_team_activity_code) AS selected_team_activity_codes,
    string_agg(
        DISTINCT tfv.selected_team_activity_code,
        ', ' ORDER BY tfv.selected_team_activity_code
    ) AS selected_team_activity_code_list,
    count(*) FILTER (WHERE tfv.selected_team_disabled) AS disabled_selected_team_rows,
    count(*) FILTER (
        WHERE EXISTS (
            SELECT 1
            FROM public.team_managed_teams tmt
            WHERE tmt.team_id = tfv.submitting_team_id
              AND tmt.managed_team_id = tfv.selected_team_id
        )
    ) AS rows_with_team_managed_team_link,
    count(*) FILTER (
        WHERE EXISTS (
            SELECT 1
            FROM public.assignment ass
            JOIN public.activity act
                ON act.id = ass.activity_id
            WHERE ass.team_id = tfv.selected_team_id
              AND act.uid = tfv.activity_uid
              AND COALESCE(ass.deleted, false) = false
              AND ass.deleted_at IS NULL
        )
    ) AS rows_where_selected_team_has_assignment_same_activity
FROM team_field_values tfv
GROUP BY
    tfv.activity_code,
    tfv.template_code,
    tfv.safe_name,
    tfv.canonical_path
ORDER BY tfv.activity_code, tfv.template_code, tfv.safe_name;

\echo '6) team_managed_teams profile'
SELECT
    manager_activity.code AS manager_activity_code,
    managed_activity.code AS managed_activity_code,
    count(*) AS managed_team_rows,
    count(DISTINCT manager.uid) AS manager_teams,
    count(DISTINCT managed.uid) AS managed_teams
FROM public.team_managed_teams tmt
LEFT JOIN public.team manager
    ON manager.id = tmt.team_id
LEFT JOIN public.team managed
    ON managed.id = tmt.managed_team_id
LEFT JOIN public.activity manager_activity
    ON manager_activity.id = manager.activity_id
LEFT JOIN public.activity managed_activity
    ON managed_activity.id = managed.activity_id
GROUP BY manager_activity.code, managed_activity.code
ORDER BY managed_team_rows DESC, manager_activity.code, managed_activity.code;

\echo '7) properties_map keys in movement assignment/team scope'
WITH movement_assignment AS (
    SELECT DISTINCT
        ass.uid AS assignment_uid,
        ass.properties_map AS assignment_properties_map,
        t.uid AS team_uid,
        t.properties_map AS team_properties_map
    FROM public.assignment ass
    JOIN public.activity act
        ON act.id = ass.activity_id
    JOIN public.team t
        ON t.id = ass.team_id
    CROSS JOIN custody_relevant_template rt
    WHERE COALESCE(ass.deleted, false) = false
      AND ass.deleted_at IS NULL
      AND COALESCE(NULLIF(ass.forms, '')::jsonb, '[]'::jsonb) ? rt.template_uid
)
SELECT
    source_table,
    property_key,
    count(*) AS rows_with_key,
    count(DISTINCT source_uid) AS distinct_source_rows
FROM (
    SELECT
        'public.assignment'::text AS source_table,
        ma.assignment_uid AS source_uid,
        keys.key AS property_key
    FROM movement_assignment ma
    CROSS JOIN LATERAL jsonb_object_keys(
        COALESCE(NULLIF(ma.assignment_properties_map, '')::jsonb, '{}'::jsonb)
    ) AS keys(key)
    UNION ALL
    SELECT
        'public.team'::text AS source_table,
        ma.team_uid AS source_uid,
        keys.key AS property_key
    FROM movement_assignment ma
    CROSS JOIN LATERAL jsonb_object_keys(
        COALESCE(NULLIF(ma.team_properties_map, '')::jsonb, '{}'::jsonb)
    ) AS keys(key)
) property_keys
GROUP BY source_table, property_key
ORDER BY source_table, rows_with_key DESC, property_key;

\echo '8) Pivot context only: existence and count compared to active public events'
DROP TABLE IF EXISTS custody_pivot_context;
CREATE TEMP TABLE custody_pivot_context (
    pivot_table text PRIMARY KEY,
    pivot_exists boolean NOT NULL,
    pivot_rows bigint
);

DO $$
DECLARE
    pivot_name text;
BEGIN
    FOREACH pivot_name IN ARRAY ARRAY[
        'fact_wh_stocktake_901',
        'fact_wh_stocktake_hf_901',
        'fact_wh_team_receipt_902',
        'fact_wh_team_returns_904',
        'fact_hf_return_904'
    ]
    LOOP
        IF to_regclass(format('pivot.%I', pivot_name)) IS NULL THEN
            INSERT INTO custody_pivot_context
                (pivot_table, pivot_exists, pivot_rows)
            VALUES
                (pivot_name, false, NULL);
        ELSE
            EXECUTE format(
                'INSERT INTO custody_pivot_context '
                || '(pivot_table, pivot_exists, pivot_rows) '
                || 'SELECT %L, true, count(*) FROM pivot.%I',
                pivot_name,
                pivot_name
            );
        END IF;
    END LOOP;
END $$;

WITH pivot_map AS (
    SELECT *
    FROM (
        VALUES
            ('fact_wh_stocktake_901', 'QBVcGxiko2q', 'wh_stocktake_901'),
            ('fact_wh_stocktake_hf_901', 'eKCIxhng48k', 'wh_stocktake_hf_901'),
            ('fact_wh_team_receipt_902', 'KyX2QVNHAy5', 'wh_team_receipt_902'),
            ('fact_wh_team_returns_904', 'PBPpagrcHRm', 'wh_team_returns_904'),
            ('fact_hf_return_904', 'm47cGQCkrKC', 'hf_return_904')
    ) AS v(pivot_table, template_uid, template_code)
),
public_events AS (
    SELECT
        ds.template_uid,
        ds.template_code,
        count(DISTINCT e.event_id) AS active_public_events,
        count(DISTINCT e.event_id) FILTER (WHERE e.parent_event_id IS NULL)
            AS active_public_root_events,
        count(DISTINCT e.event_id) FILTER (WHERE e.parent_event_id IS NOT NULL)
            AS active_public_detail_events
    FROM custody_active_submission ds
    JOIN custody_active_event e
        ON e.submission_uid = ds.submission_uid
    GROUP BY ds.template_uid, ds.template_code
)
SELECT
    pm.pivot_table,
    pm.template_code,
    pc.pivot_exists,
    pc.pivot_rows,
    COALESCE(pe.active_public_events, 0) AS active_public_events,
    COALESCE(pe.active_public_root_events, 0) AS active_public_root_events,
    COALESCE(pe.active_public_detail_events, 0) AS active_public_detail_events,
    CASE
        WHEN NOT pc.pivot_exists THEN NULL
        ELSE COALESCE(pe.active_public_events, 0) - pc.pivot_rows
    END AS public_minus_pivot_rows
FROM pivot_map pm
LEFT JOIN custody_pivot_context pc
    ON pc.pivot_table = pm.pivot_table
LEFT JOIN public_events pe
    ON pe.template_uid = pm.template_uid
ORDER BY pm.pivot_table;

\echo '9) Team movement store/location alignment'
WITH team_field_values AS (
    SELECT
        ds.activity_uid,
        act.code AS activity_code,
        ds.template_uid,
        dt.code AS template_code,
        ds.uid AS submission_uid,
        ds.assignment_uid,
        ds.team_uid AS submitting_team_uid,
        submit_team.id AS submitting_team_id,
        submit_team.code AS submitting_team_code,
        submit_team.properties_map AS submitting_team_properties_map,
        ds.org_unit_uid AS submission_org_unit_uid,
        ass.org_unit_id AS assignment_target_org_unit_id,
        assignment_target_ou.uid AS assignment_target_org_unit_uid,
        ass.properties_map AS assignment_properties_map,
        tc.value_ref_uid AS selected_team_uid,
        selected_team.id AS selected_team_id,
        selected_team.code AS selected_team_code,
        selected_team.properties_map AS selected_team_properties_map
    FROM public.data_submission ds
    JOIN public.data_template dt
        ON dt.uid = ds.template_uid
    JOIN public.activity act
        ON act.uid = ds.activity_uid
    JOIN public.tall_canonical tc
        ON tc.submission_uid = ds.uid
       AND tc.template_uid = ds.template_uid
    JOIN public.events e
        ON e.event_id = tc.instance_key
       AND e.submission_uid = tc.submission_uid
       AND e.deleted_at IS NULL
    JOIN public.canonical_element ce
        ON ce.id = tc.canonical_element_id
    LEFT JOIN public.assignment ass
        ON ass.uid = ds.assignment_uid
    LEFT JOIN public.org_unit assignment_target_ou
        ON assignment_target_ou.id = ass.org_unit_id
    LEFT JOIN public.team submit_team
        ON submit_team.uid = ds.team_uid
    LEFT JOIN public.team selected_team
        ON selected_team.uid = tc.value_ref_uid
    WHERE COALESCE(ds.deleted, false) = false
      AND ds.deleted_at IS NULL
      AND ce.semantic_type = 'Team'
      AND tc.value_ref_type = 'Team'
      AND dt.uid IN ('KyX2QVNHAy5', 'PBPpagrcHRm')
),
enriched AS (
    SELECT
        tfv.*,
        NULLIF(tfv.assignment_properties_map, '')::jsonb AS assignment_props,
        NULLIF(tfv.submitting_team_properties_map, '')::jsonb
            AS submitting_team_props,
        NULLIF(tfv.selected_team_properties_map, '')::jsonb
            AS selected_team_props
    FROM team_field_values tfv
)
SELECT
    e.activity_code,
    e.template_code,
    count(*) AS selected_team_rows,
    count(DISTINCT e.submitting_team_uid) AS submitting_teams,
    count(DISTINCT e.selected_team_uid) AS selected_teams,
    count(*) FILTER (
        WHERE e.submission_org_unit_uid = e.assignment_target_org_unit_uid
    ) AS rows_submission_ou_matches_assignment_target_uid,
    count(*) FILTER (
        WHERE e.assignment_props ->> 'wh_org_unit_uid'
              = e.assignment_target_org_unit_uid
    ) AS rows_assignment_wh_uid_matches_assignment_target_uid,
    count(*) FILTER (
        WHERE e.assignment_props ->> 'wh_org_unit_uid'
              = e.submission_org_unit_uid
    ) AS rows_assignment_wh_uid_matches_submission_ou,
    count(*) FILTER (
        WHERE e.submitting_team_props ->> 'wh_org_unit_uid'
              = e.submission_org_unit_uid
    ) AS rows_submit_team_wh_uid_matches_submission_ou,
    count(*) FILTER (
        WHERE assignment_ou.uid IS NOT NULL
    ) AS rows_assignment_wh_uid_resolves_org_unit,
    count(*) FILTER (
        WHERE submit_team_ou.uid IS NOT NULL
    ) AS rows_submit_team_wh_uid_resolves_org_unit,
    count(*) FILTER (
        WHERE e.selected_team_props ->> 'managed_by_team_id'
              = e.submitting_team_id
    ) AS rows_selected_team_managed_by_submitter_property,
    count(*) FILTER (
        WHERE EXISTS (
            SELECT 1
            FROM public.team_managed_teams tmt
            WHERE tmt.team_id = e.submitting_team_id
              AND tmt.managed_team_id = e.selected_team_id
        )
    ) AS rows_with_team_managed_link
FROM enriched e
LEFT JOIN public.org_unit assignment_ou
    ON assignment_ou.uid = e.assignment_props ->> 'wh_org_unit_uid'
LEFT JOIN public.org_unit submit_team_ou
    ON submit_team_ou.uid = e.submitting_team_props ->> 'wh_org_unit_uid'
GROUP BY e.activity_code, e.template_code
ORDER BY e.activity_code, e.template_code;

\echo '10) ITN campaign activity scope and projection availability'
WITH itn_activity AS (
    SELECT id, uid, code, name
    FROM public.activity
    WHERE lower(code) LIKE '%itn%'
       OR lower(name) LIKE '%itn%'
),
itn_assignment AS (
    SELECT
        act.uid AS activity_uid,
        act.code AS activity_code,
        ass.uid AS assignment_uid,
        ass.forms,
        ass.org_unit_id,
        ass.properties_map AS assignment_properties_map,
        t.uid AS team_uid,
        t.id AS team_id,
        t.properties_map AS team_properties_map
    FROM itn_activity act
    JOIN public.assignment ass
        ON ass.activity_id = act.id
    JOIN public.team t
        ON t.id = ass.team_id
    WHERE COALESCE(ass.deleted, false) = false
      AND ass.deleted_at IS NULL
),
assignment_form_count AS (
    SELECT
        ia.activity_uid,
        count(*) AS active_assignment_form_rows,
        count(DISTINCT form_uid) AS form_uids
    FROM itn_assignment ia
    CROSS JOIN LATERAL jsonb_array_elements_text(
        COALESCE(NULLIF(ia.forms, '')::jsonb, '[]'::jsonb)
    ) AS f(form_uid)
    GROUP BY ia.activity_uid
),
submission_count AS (
    SELECT
        ds.activity_uid,
        count(*) FILTER (
            WHERE COALESCE(ds.deleted, false) = false
              AND ds.deleted_at IS NULL
        ) AS active_submissions,
        count(DISTINCT ds.template_uid) FILTER (
            WHERE COALESCE(ds.deleted, false) = false
              AND ds.deleted_at IS NULL
        ) AS submitted_templates
    FROM public.data_submission ds
    JOIN itn_activity act
        ON act.uid = ds.activity_uid
    GROUP BY ds.activity_uid
),
event_count AS (
    SELECT
        e.activity_uid,
        count(*) FILTER (WHERE e.deleted_at IS NULL) AS active_events
    FROM public.events e
    JOIN itn_activity act
        ON act.uid = e.activity_uid
    GROUP BY e.activity_uid
),
tall_count AS (
    SELECT
        tc.activity_uid,
        count(*) AS active_tall_rows,
        count(DISTINCT tc.instance_key) AS active_tall_instances
    FROM public.tall_canonical tc
    JOIN itn_activity act
        ON act.uid = tc.activity_uid
    JOIN public.data_submission ds
        ON ds.uid = tc.submission_uid
       AND COALESCE(ds.deleted, false) = false
       AND ds.deleted_at IS NULL
    GROUP BY tc.activity_uid
)
SELECT
    ia.activity_code,
    ia.activity_uid,
    count(DISTINCT ia.assignment_uid) AS active_assignments,
    count(DISTINCT ia.team_uid) AS teams,
    count(DISTINCT ia.org_unit_id) AS target_org_units,
    COALESCE(afc.active_assignment_form_rows, 0)
        AS active_assignment_form_rows,
    COALESCE(afc.form_uids, 0) AS form_uids,
    count(DISTINCT ia.assignment_uid) FILTER (
        WHERE ia.assignment_properties_map IS NOT NULL
          AND ia.assignment_properties_map NOT IN ('', '{}')
    ) AS assignments_with_properties,
    count(DISTINCT ia.team_uid) FILTER (
        WHERE ia.team_properties_map IS NOT NULL
          AND ia.team_properties_map NOT IN ('', '{}')
    ) AS teams_with_properties,
    count(DISTINCT tmt.managed_team_id) AS managed_team_ids_touched,
    COALESCE(sc.active_submissions, 0) AS active_submissions,
    COALESCE(sc.submitted_templates, 0) AS submitted_templates,
    COALESCE(ec.active_events, 0) AS active_events,
    COALESCE(tc.active_tall_rows, 0) AS active_tall_rows,
    COALESCE(tc.active_tall_instances, 0) AS active_tall_instances
FROM itn_assignment ia
LEFT JOIN assignment_form_count afc
    ON afc.activity_uid = ia.activity_uid
LEFT JOIN submission_count sc
    ON sc.activity_uid = ia.activity_uid
LEFT JOIN event_count ec
    ON ec.activity_uid = ia.activity_uid
LEFT JOIN tall_count tc
    ON tc.activity_uid = ia.activity_uid
LEFT JOIN public.team_managed_teams tmt
    ON tmt.managed_team_id = ia.team_id
GROUP BY
    ia.activity_code,
    ia.activity_uid,
    afc.active_assignment_form_rows,
    afc.form_uids,
    sc.active_submissions,
    sc.submitted_templates,
    ec.active_events,
    tc.active_tall_rows,
    tc.active_tall_instances
ORDER BY ia.activity_code;

\echo '11) ITN assignment form UID resolution'
WITH itn_form_uid AS (
    SELECT DISTINCT
        form_uid
    FROM public.activity act
    JOIN public.assignment ass
        ON ass.activity_id = act.id
    CROSS JOIN LATERAL jsonb_array_elements_text(
        COALESCE(NULLIF(ass.forms, '')::jsonb, '[]'::jsonb)
    ) AS f(form_uid)
    WHERE lower(act.code) LIKE '%itn%'
       OR lower(act.name) LIKE '%itn%'
),
field_counts AS (
    SELECT
        ce.template_uid,
        count(*) AS fields,
        count(*) FILTER (WHERE ce.semantic_type = 'Team') AS team_fields,
        count(*) FILTER (WHERE ce.semantic_type = 'OrgUnit') AS org_unit_fields,
        count(*) FILTER (WHERE ce.semantic_type = 'Repeat') AS repeat_fields
    FROM public.canonical_element ce
    JOIN itn_form_uid f
        ON f.form_uid = ce.template_uid
    GROUP BY ce.template_uid
)
SELECT
    f.form_uid,
    dt.code AS template_code,
    dt.name AS template_name,
    dt.deleted AS template_deleted,
    dt.version_number,
    COALESCE(fc.fields, 0) AS fields,
    COALESCE(fc.team_fields, 0) AS team_fields,
    COALESCE(fc.org_unit_fields, 0) AS org_unit_fields,
    COALESCE(fc.repeat_fields, 0) AS repeat_fields
FROM itn_form_uid f
LEFT JOIN public.data_template dt
    ON dt.uid = f.form_uid
LEFT JOIN field_counts fc
    ON fc.template_uid = f.form_uid
ORDER BY f.form_uid;

\echo '12) AMDD wh_org_unit_uid row-weighted classification'
WITH amdd_team_movement AS (
    SELECT
        dt.code AS template_code,
        ds.uid AS submission_uid,
        ds.org_unit_uid AS submission_org_unit_uid,
        ass.uid AS assignment_uid,
        NULLIF(ass.properties_map, '')::jsonb ->> 'wh_org_unit_uid'
            AS assignment_wh_org_unit_uid,
        t.uid AS submitting_team_uid,
        t.code AS submitting_team_code,
        NULLIF(t.properties_map, '')::jsonb ->> 'wh_org_unit_uid'
            AS team_wh_org_unit_uid
    FROM public.data_submission ds
    JOIN public.activity act
        ON act.uid = ds.activity_uid
    JOIN public.data_template dt
        ON dt.uid = ds.template_uid
    LEFT JOIN public.assignment ass
        ON ass.uid = ds.assignment_uid
    LEFT JOIN public.team t
        ON t.uid = ds.team_uid
    WHERE COALESCE(ds.deleted, false) = false
      AND ds.deleted_at IS NULL
      AND act.uid = 'JD0PHjVL1r5'
      AND dt.uid IN ('KyX2QVNHAy5', 'PBPpagrcHRm')
),
wh_rows AS (
    SELECT
        template_code,
        submission_uid,
        submitting_team_uid,
        submitting_team_code,
        submission_org_unit_uid AS wh_org_unit_uid,
        assignment_wh_org_unit_uid,
        team_wh_org_unit_uid
    FROM amdd_team_movement
),
mu_org_units AS (
    SELECT DISTINCT
        g.properties_map::jsonb ->> 'ou_uid' AS mu_org_unit_uid,
        g.code AS mu_group_code,
        g.name AS mu_group_name
    FROM public.org_unit_group g
    WHERE g.properties_map IS NOT NULL
      AND g.properties_map NOT IN ('', '{}')
      AND g.properties_map::jsonb ? 'ou_uid'
),
hf_bridge AS (
    SELECT DISTINCT
        source_identifier_value AS org_unit_uid
    FROM ref_core.identifier_bridge
    WHERE entity_type = 'health_facility'
      AND source_table = 'public.org_unit'
      AND source_identifier_type = 'org_unit_uid'
      AND quality_status IN ('valid', 'valid_with_warning')
),
classified AS (
    SELECT
        wr.*,
        ou.code AS wh_org_unit_code,
        ou.name AS wh_org_unit_name,
        ou.level AS wh_org_unit_level,
        mu.mu_group_code,
        CASE
            WHEN mu.mu_org_unit_uid IS NOT NULL
                THEN 'mu_group_match'
            WHEN ou.name ILIKE '%malaria%' OR ou.name LIKE '%ملاريا%'
                THEN 'name_suggests_mu_without_group'
            WHEN hf.org_unit_uid IS NOT NULL
                THEN 'health_facility_bridge'
            WHEN ou.level <= 2
                THEN 'admin_level_org_unit'
            WHEN ou.uid IS NOT NULL
                THEN 'other_platform_org_unit'
            ELSE 'unresolved_org_unit'
        END AS wh_org_unit_class
    FROM wh_rows wr
    LEFT JOIN public.org_unit ou
        ON ou.uid = wr.wh_org_unit_uid
    LEFT JOIN mu_org_units mu
        ON mu.mu_org_unit_uid = wr.wh_org_unit_uid
    LEFT JOIN hf_bridge hf
        ON hf.org_unit_uid = wr.wh_org_unit_uid
)
SELECT
    template_code,
    wh_org_unit_class,
    count(*) AS submission_rows,
    count(DISTINCT wh_org_unit_uid) AS wh_org_units,
    count(DISTINCT submitting_team_uid) AS submitting_teams,
    string_agg(
        DISTINCT wh_org_unit_code || ':' || wh_org_unit_name,
        ' | ' ORDER BY wh_org_unit_code || ':' || wh_org_unit_name
    ) AS org_unit_samples
FROM classified
GROUP BY template_code, wh_org_unit_class
ORDER BY template_code, submission_rows DESC, wh_org_unit_class;

\echo '13) ITN Phase 3 post-sync template metadata'
WITH target_template(template_uid) AS (
    VALUES
        ('oHpNiSgUOT4'),
        ('A3Ao5Dsxyac'),
        ('pBLU5LcKCVF'),
        ('Tcf3Ks9ZRpB')
),
field_counts AS (
    SELECT
        ce.template_uid,
        count(*) AS fields,
        count(*) FILTER (WHERE ce.semantic_type = 'Team') AS team_fields,
        count(*) FILTER (WHERE ce.semantic_type = 'OrgUnit') AS org_unit_fields,
        count(*) FILTER (WHERE ce.semantic_type = 'Repeat') AS repeat_fields
    FROM public.canonical_element ce
    JOIN target_template tt
        ON tt.template_uid = ce.template_uid
    GROUP BY ce.template_uid
),
config_counts AS (
    SELECT
        ce.template_uid,
        count(*) FILTER (WHERE COALESCE(cec.disabled, false) = false)
            AS active_config_rows
    FROM public.canonical_element ce
    JOIN target_template tt
        ON tt.template_uid = ce.template_uid
    LEFT JOIN public.canonical_element_config cec
        ON cec.canonical_element_id = ce.id
    GROUP BY ce.template_uid
)
SELECT
    dt.uid AS template_uid,
    dt.code AS template_code,
    dt.name AS template_name,
    dt.version_number,
    dt.deleted,
    COALESCE(fc.fields, 0) AS fields,
    COALESCE(fc.team_fields, 0) AS team_fields,
    COALESCE(fc.org_unit_fields, 0) AS org_unit_fields,
    COALESCE(fc.repeat_fields, 0) AS repeat_fields,
    COALESCE(cc.active_config_rows, 0) AS active_config_rows
FROM target_template tt
LEFT JOIN public.data_template dt
    ON dt.uid = tt.template_uid
LEFT JOIN field_counts fc
    ON fc.template_uid = tt.template_uid
LEFT JOIN config_counts cc
    ON cc.template_uid = tt.template_uid
ORDER BY dt.code;

\echo '14) ITN Phase 3 post-sync field dictionary'
WITH target_template(template_uid) AS (
    VALUES
        ('oHpNiSgUOT4'),
        ('A3Ao5Dsxyac'),
        ('pBLU5LcKCVF'),
        ('Tcf3Ks9ZRpB')
)
SELECT
    dt.code AS template_code,
    ce.id AS canonical_element_id,
    ce.safe_name,
    ce.canonical_path,
    ce.display_label,
    ce.data_type,
    ce.semantic_type,
    ce.parent_repeat_id,
    COALESCE(cec.safe_name_override, cec.safe_name) AS pivot_output_name
FROM target_template tt
JOIN public.data_template dt
    ON dt.uid = tt.template_uid
JOIN public.canonical_element ce
    ON ce.template_uid = dt.uid
LEFT JOIN public.canonical_element_config cec
    ON cec.canonical_element_id = ce.id
   AND COALESCE(cec.disabled, false) = false
ORDER BY dt.code, ce.parent_repeat_id NULLS FIRST, ce.canonical_path;

\echo '15) ITN Phase 3 assignment/form eligibility by template'
WITH target_activity AS (
    SELECT id, uid, code, name, disabled, start_date, end_date, created_date
    FROM public.activity
    WHERE uid = 'fKKNnWExj5l'
),
target_template(template_uid) AS (
    VALUES
        ('oHpNiSgUOT4'),
        ('A3Ao5Dsxyac'),
        ('pBLU5LcKCVF'),
        ('Tcf3Ks9ZRpB')
),
assignment_template AS (
    SELECT
        act.uid AS activity_uid,
        act.code AS activity_code,
        act.disabled AS activity_disabled,
        dt.uid AS template_uid,
        dt.code AS template_code,
        ass.uid AS assignment_uid,
        ass.org_unit_id AS assignment_target_org_unit_id,
        target_ou.uid AS target_org_unit_uid,
        target_ou.code AS target_org_unit_code,
        target_ou.name AS target_org_unit_name,
        target_ou.level AS target_org_unit_level,
        t.uid AS team_uid,
        t.id AS team_id,
        t.code AS team_code,
        COALESCE(ass.deleted, false) AS assignment_deleted,
        ass.deleted_at,
        COALESCE(t.disabled, false) AS team_disabled,
        ass.properties_map AS assignment_properties_map,
        t.properties_map AS team_properties_map,
        COALESCE(NULLIF(t.form_permissions, '')::jsonb, '[]'::jsonb)
            AS team_form_permissions_json
    FROM target_activity act
    JOIN public.assignment ass
        ON ass.activity_id = act.id
    JOIN public.team t
        ON t.id = ass.team_id
    LEFT JOIN public.org_unit target_ou
        ON target_ou.id = ass.org_unit_id
    JOIN target_template tt
        ON COALESCE(NULLIF(ass.forms, '')::jsonb, '[]'::jsonb)
           ? tt.template_uid
    LEFT JOIN public.data_template dt
        ON dt.uid = tt.template_uid
),
eligible AS (
    SELECT
        at.*,
        EXISTS (
            SELECT 1
            FROM jsonb_array_elements(
                COALESCE(team_form_permissions_json, '[]'::jsonb)
            ) AS fp(form_permission)
            WHERE fp.form_permission ->> 'form' = template_uid
              AND COALESCE(fp.form_permission -> 'permissions', '[]'::jsonb)
                  ? 'ADD_SUBMISSIONS'
        ) AS team_can_add_submission
    FROM assignment_template at
)
SELECT
    activity_code,
    activity_uid,
    activity_disabled,
    template_code,
    template_uid,
    count(*) AS assignment_form_rows,
    count(*) FILTER (
        WHERE NOT assignment_deleted
          AND deleted_at IS NULL
          AND NOT team_disabled
    ) AS active_assignment_form_rows,
    count(*) FILTER (
        WHERE NOT assignment_deleted
          AND deleted_at IS NULL
          AND NOT team_disabled
          AND team_can_add_submission
    ) AS form_eligible_assignment_rows,
    count(DISTINCT team_uid) FILTER (
        WHERE NOT assignment_deleted
          AND deleted_at IS NULL
          AND NOT team_disabled
          AND team_can_add_submission
    ) AS form_eligible_teams,
    count(DISTINCT target_org_unit_uid) FILTER (
        WHERE NOT assignment_deleted
          AND deleted_at IS NULL
          AND NOT team_disabled
          AND team_can_add_submission
    ) AS form_eligible_target_org_units,
    count(*) FILTER (
        WHERE NOT assignment_deleted
          AND deleted_at IS NULL
          AND NOT team_disabled
          AND team_can_add_submission
          AND target_org_unit_uid IS NULL
    ) AS form_eligible_rows_without_resolved_target_ou,
    string_agg(
        DISTINCT target_org_unit_level::text,
        ', ' ORDER BY target_org_unit_level::text
    ) FILTER (
        WHERE NOT assignment_deleted
          AND deleted_at IS NULL
          AND NOT team_disabled
          AND team_can_add_submission
    ) AS target_org_unit_levels,
    count(*) FILTER (
        WHERE assignment_properties_map IS NOT NULL
          AND assignment_properties_map NOT IN ('', '{}')
    ) AS rows_with_assignment_properties_map,
    count(*) FILTER (
        WHERE team_properties_map IS NOT NULL
          AND team_properties_map NOT IN ('', '{}')
    ) AS rows_with_team_properties_map
FROM eligible
GROUP BY
    activity_code,
    activity_uid,
    activity_disabled,
    template_code,
    template_uid
ORDER BY template_code;

\echo '16) ITN Phase 3 managed-team coverage by eligible template'
WITH target_activity AS (
    SELECT id, uid, code
    FROM public.activity
    WHERE uid = 'fKKNnWExj5l'
),
target_template(template_uid) AS (
    VALUES
        ('oHpNiSgUOT4'),
        ('A3Ao5Dsxyac'),
        ('pBLU5LcKCVF'),
        ('Tcf3Ks9ZRpB')
),
eligible AS (
    SELECT
        act.code AS activity_code,
        dt.uid AS template_uid,
        dt.code AS template_code,
        t.id AS team_id,
        t.uid AS team_uid,
        EXISTS (
            SELECT 1
            FROM jsonb_array_elements(
                COALESCE(NULLIF(t.form_permissions, '')::jsonb, '[]'::jsonb)
            ) AS fp(form_permission)
            WHERE fp.form_permission ->> 'form' = dt.uid
              AND COALESCE(fp.form_permission -> 'permissions', '[]'::jsonb)
                  ? 'ADD_SUBMISSIONS'
        ) AS team_can_add_submission
    FROM target_activity act
    JOIN public.assignment ass
        ON ass.activity_id = act.id
    JOIN public.team t
        ON t.id = ass.team_id
    JOIN target_template tt
        ON COALESCE(NULLIF(ass.forms, '')::jsonb, '[]'::jsonb)
           ? tt.template_uid
    JOIN public.data_template dt
        ON dt.uid = tt.template_uid
    WHERE COALESCE(ass.deleted, false) = false
      AND ass.deleted_at IS NULL
      AND COALESCE(t.disabled, false) = false
),
eligible_team AS (
    SELECT DISTINCT
        activity_code,
        template_uid,
        template_code,
        team_id,
        team_uid
    FROM eligible
    WHERE team_can_add_submission
)
SELECT
    et.activity_code,
    et.template_code,
    et.template_uid,
    count(DISTINCT et.team_uid) AS teams_can_add,
    count(DISTINCT et.team_uid) FILTER (
        WHERE tmt.team_id IS NOT NULL
    ) AS teams_with_managed_teams,
    count(DISTINCT tmt.managed_team_id) AS reachable_managed_teams,
    count(DISTINCT et.team_uid) FILTER (
        WHERE tmt.team_id IS NULL
    ) AS teams_without_managed_teams
FROM eligible_team et
LEFT JOIN public.team_managed_teams tmt
    ON tmt.team_id = et.team_id
GROUP BY et.activity_code, et.template_code, et.template_uid
ORDER BY et.template_code;

\echo '17) ITN Phase 3 eligible target org-unit levels'
WITH target_activity AS (
    SELECT id, uid, code
    FROM public.activity
    WHERE uid = 'fKKNnWExj5l'
),
target_template(template_uid) AS (
    VALUES
        ('oHpNiSgUOT4'),
        ('A3Ao5Dsxyac'),
        ('pBLU5LcKCVF'),
        ('Tcf3Ks9ZRpB')
),
eligible AS (
    SELECT
        act.code AS activity_code,
        dt.uid AS template_uid,
        dt.code AS template_code,
        ass.uid AS assignment_uid,
        t.uid AS team_uid,
        ou.uid AS target_org_unit_uid,
        ou.code AS target_org_unit_code,
        ou.name AS target_org_unit_name,
        ou.level AS target_org_unit_level,
        EXISTS (
            SELECT 1
            FROM jsonb_array_elements(
                COALESCE(NULLIF(t.form_permissions, '')::jsonb, '[]'::jsonb)
            ) AS fp(form_permission)
            WHERE fp.form_permission ->> 'form' = dt.uid
              AND COALESCE(fp.form_permission -> 'permissions', '[]'::jsonb)
                  ? 'ADD_SUBMISSIONS'
        ) AS team_can_add_submission
    FROM target_activity act
    JOIN public.assignment ass
        ON ass.activity_id = act.id
    JOIN public.team t
        ON t.id = ass.team_id
    LEFT JOIN public.org_unit ou
        ON ou.id = ass.org_unit_id
    JOIN target_template tt
        ON COALESCE(NULLIF(ass.forms, '')::jsonb, '[]'::jsonb)
           ? tt.template_uid
    JOIN public.data_template dt
        ON dt.uid = tt.template_uid
    WHERE COALESCE(ass.deleted, false) = false
      AND ass.deleted_at IS NULL
      AND COALESCE(t.disabled, false) = false
)
SELECT
    activity_code,
    template_code,
    template_uid,
    target_org_unit_level,
    count(*) AS eligible_assignment_rows,
    count(DISTINCT target_org_unit_uid) AS target_org_units,
    count(DISTINCT team_uid) AS teams,
    count(*) FILTER (WHERE target_org_unit_uid IS NULL)
        AS rows_without_resolved_target_ou,
    min(target_org_unit_code) AS min_target_org_unit_code,
    max(target_org_unit_code) AS max_target_org_unit_code
FROM eligible
WHERE team_can_add_submission
GROUP BY
    activity_code,
    template_code,
    template_uid,
    target_org_unit_level
ORDER BY template_code, target_org_unit_level NULLS LAST;

\echo '18) Assignment org-unit key resolution across current slices'
WITH slice(activity_uid, label) AS (
    VALUES
        ('JD0PHjVL1r5', 'amdd'),
        ('OKP7MWeEEZe', 'routine_supply'),
        ('c1bnCUk9Ywi', 'hf_stocktake'),
        ('XOfojOXGhhn', 'iccm'),
        ('ukOZze4TzAU', 'iccm_tfc'),
        ('fKKNnWExj5l', 'itn_phase_3')
),
assignment_rows AS (
    SELECT
        s.label,
        s.activity_uid,
        ass.uid AS assignment_uid,
        ass.org_unit_id
    FROM slice s
    JOIN public.activity act
        ON act.uid = s.activity_uid
    JOIN public.assignment ass
        ON ass.activity_id = act.id
    WHERE COALESCE(ass.deleted, false) = false
      AND ass.deleted_at IS NULL
)
SELECT
    label,
    activity_uid,
    count(*) AS active_assignments,
    count(*) FILTER (WHERE ou_id.id IS NOT NULL)
        AS rows_resolve_org_unit_id,
    count(*) FILTER (WHERE ou_uid.uid IS NOT NULL)
        AS rows_resolve_org_unit_uid,
    count(*) FILTER (
        WHERE ou_id.id IS NULL
          AND ou_uid.uid IS NULL
    ) AS rows_unresolved,
    count(DISTINCT ou_id.uid) AS resolved_target_org_unit_uids
FROM assignment_rows ar
LEFT JOIN public.org_unit ou_id
    ON ou_id.id = ar.org_unit_id
LEFT JOIN public.org_unit ou_uid
    ON ou_uid.uid = ar.org_unit_id
GROUP BY label, activity_uid
ORDER BY label;
