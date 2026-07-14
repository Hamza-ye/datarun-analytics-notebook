-- Profile ITN Phase 3 campaign planned-scope metadata.
--
-- This is a read-only pressure test for the campaign movement boundary.
-- It does not build observed ITN movement, ledger, custody, closeout, or
-- balance surfaces. Public submissions/events/tall are not currently synced
-- for ITN, so this script only profiles metadata, assignment scope, form
-- eligibility, assignment target org units, and managed-team relationships.

\pset null 'NULL'

DROP TABLE IF EXISTS itn_phase3_template_scope;
CREATE TEMP TABLE itn_phase3_template_scope (
    template_uid text PRIMARY KEY,
    expected_role text NOT NULL
);

INSERT INTO itn_phase3_template_scope (template_uid, expected_role)
VALUES
    ('A3Ao5Dsxyac', 'manager_issue'),
    ('pBLU5LcKCVF', 'manager_review_reconciliation'),
    ('oHpNiSgUOT4', 'holder_team_receipt'),
    ('Tcf3Ks9ZRpB', 'field_distribution');

DROP TABLE IF EXISTS itn_phase3_eligible_assignment;
CREATE TEMP TABLE itn_phase3_eligible_assignment AS
WITH activity_scope AS (
    SELECT
        act.id AS activity_id,
        act.uid AS activity_uid,
        act.code AS activity_code,
        act.name AS activity_name,
        COALESCE(act.disabled, false) AS activity_disabled,
        act.start_date,
        act.end_date,
        act.created_date
    FROM public.activity act
    WHERE act.uid = 'fKKNnWExj5l'
),
assignment_template AS (
    SELECT
        act.activity_uid,
        act.activity_code,
        act.activity_name,
        act.activity_disabled,
        act.start_date,
        act.end_date,
        act.created_date AS activity_created_date,
        ts.expected_role,
        dt.uid AS template_uid,
        dt.code AS template_code,
        dt.name AS template_name,
        dt.version_number,
        COALESCE(dt.deleted, false) AS template_deleted,
        ass.uid AS assignment_uid,
        ass.org_unit_id AS assignment_target_org_unit_id,
        target_ou.uid AS target_org_unit_uid,
        target_ou.code AS target_org_unit_code,
        target_ou.name AS target_org_unit_name,
        target_ou.level AS target_org_unit_level,
        t.id AS team_id,
        t.uid AS team_uid,
        t.code AS team_code,
        t.name AS team_name,
        COALESCE(ass.deleted, false) AS assignment_deleted,
        ass.deleted_at AS assignment_deleted_at,
        COALESCE(t.disabled, false) AS team_disabled,
        ass.properties_map AS assignment_properties_map,
        t.properties_map AS team_properties_map,
        t.form_permissions AS team_form_permissions
    FROM activity_scope act
    JOIN public.assignment ass
        ON ass.activity_id = act.activity_id
    JOIN public.team t
        ON t.id = ass.team_id
    LEFT JOIN public.org_unit target_ou
        ON target_ou.id = ass.org_unit_id
    JOIN itn_phase3_template_scope ts
        ON COALESCE(NULLIF(ass.forms, '')::jsonb, '[]'::jsonb)
           ? ts.template_uid
    JOIN public.data_template dt
        ON dt.uid = ts.template_uid
),
eligible AS (
    SELECT
        at.*,
        EXISTS (
            SELECT 1
            FROM jsonb_array_elements(
                COALESCE(NULLIF(at.team_form_permissions, '')::jsonb, '[]'::jsonb)
            ) AS fp(form_permission)
            WHERE fp.form_permission ->> 'form' = at.template_uid
              AND COALESCE(fp.form_permission -> 'permissions', '[]'::jsonb)
                  ? 'ADD_SUBMISSIONS'
        ) AS team_can_add_submission
    FROM assignment_template at
)
SELECT *
FROM eligible
WHERE NOT assignment_deleted
  AND assignment_deleted_at IS NULL
  AND NOT team_disabled
  AND team_can_add_submission
  AND NOT template_deleted;

CREATE INDEX itn_phase3_eligible_assignment_template_idx
    ON itn_phase3_eligible_assignment (template_uid);

CREATE INDEX itn_phase3_eligible_assignment_team_idx
    ON itn_phase3_eligible_assignment (team_id);

CREATE INDEX itn_phase3_eligible_assignment_target_idx
    ON itn_phase3_eligible_assignment (target_org_unit_uid);

\echo '1) ITN Phase 3 activity and observed projection availability'
WITH observed AS (
    SELECT
        act.uid AS activity_uid,
        count(DISTINCT ds.uid) FILTER (
            WHERE COALESCE(ds.deleted, false) = false
              AND ds.deleted_at IS NULL
        ) AS active_submissions,
        count(DISTINCT e.event_id) FILTER (WHERE e.deleted_at IS NULL)
            AS active_events,
        count(tc.tall_id) FILTER (
            WHERE COALESCE(ds.deleted, false) = false
              AND ds.deleted_at IS NULL
              AND e.deleted_at IS NULL
        ) AS active_tall_rows
    FROM public.activity act
    LEFT JOIN public.data_submission ds
        ON ds.activity_uid = act.uid
    LEFT JOIN public.events e
        ON e.submission_uid = ds.uid
       AND e.activity_uid = ds.activity_uid
    LEFT JOIN public.tall_canonical tc
        ON tc.submission_uid = ds.uid
       AND tc.instance_key = e.event_id
    WHERE act.uid = 'fKKNnWExj5l'
    GROUP BY act.uid
)
SELECT
    e.activity_uid,
    max(e.activity_code) AS activity_code,
    max(e.activity_name) AS activity_name,
    bool_or(e.activity_disabled) AS activity_disabled,
    min(e.start_date) AS start_date,
    max(e.end_date) AS end_date,
    min(e.activity_created_date) AS activity_created_date,
    count(DISTINCT e.assignment_uid) AS eligible_assignment_rows,
    count(DISTINCT e.team_uid) AS eligible_teams,
    count(DISTINCT e.target_org_unit_uid) AS eligible_target_org_units,
    COALESCE(max(o.active_submissions), 0) AS active_submissions,
    COALESCE(max(o.active_events), 0) AS active_events,
    COALESCE(max(o.active_tall_rows), 0) AS active_tall_rows
FROM itn_phase3_eligible_assignment e
LEFT JOIN observed o
    ON o.activity_uid = e.activity_uid
GROUP BY e.activity_uid
ORDER BY e.activity_uid;

\echo '2) Template metadata and eligibility lanes'
WITH field_counts AS (
    SELECT
        ce.template_uid,
        count(*) AS fields,
        count(*) FILTER (WHERE ce.semantic_type = 'Team') AS team_fields,
        count(*) FILTER (WHERE ce.semantic_type = 'OrgUnit') AS org_unit_fields,
        count(*) FILTER (WHERE ce.semantic_type = 'Repeat') AS repeat_fields
    FROM public.canonical_element ce
    JOIN itn_phase3_template_scope ts
        ON ts.template_uid = ce.template_uid
    GROUP BY ce.template_uid
)
SELECT
    e.expected_role,
    e.template_code,
    e.template_uid,
    max(e.version_number) AS version_number,
    COALESCE(max(fc.fields), 0) AS fields,
    COALESCE(max(fc.team_fields), 0) AS team_fields,
    COALESCE(max(fc.org_unit_fields), 0) AS org_unit_fields,
    COALESCE(max(fc.repeat_fields), 0) AS repeat_fields,
    count(*) AS eligible_assignment_rows,
    count(DISTINCT e.team_uid) AS eligible_teams,
    count(DISTINCT e.target_org_unit_uid) AS eligible_target_org_units,
    count(*) FILTER (
        WHERE e.assignment_properties_map IS NOT NULL
          AND e.assignment_properties_map NOT IN ('', '{}')
    ) AS rows_with_assignment_properties_map,
    count(*) FILTER (
        WHERE e.team_properties_map IS NOT NULL
          AND e.team_properties_map NOT IN ('', '{}')
    ) AS rows_with_team_properties_map
FROM itn_phase3_eligible_assignment e
LEFT JOIN field_counts fc
    ON fc.template_uid = e.template_uid
GROUP BY e.expected_role, e.template_code, e.template_uid
ORDER BY e.expected_role, e.template_code;

\echo '3) Team reference fields'
SELECT
    ts.expected_role,
    dt.code AS template_code,
    ce.id AS canonical_element_id,
    ce.safe_name,
    ce.canonical_path,
    ce.display_label,
    ce.parent_repeat_id,
    COALESCE(cec.safe_name_override, cec.safe_name) AS output_name
FROM itn_phase3_template_scope ts
JOIN public.data_template dt
    ON dt.uid = ts.template_uid
JOIN public.canonical_element ce
    ON ce.template_uid = ts.template_uid
LEFT JOIN public.canonical_element_config cec
    ON cec.canonical_element_id = ce.id
   AND COALESCE(cec.disabled, false) = false
WHERE ce.semantic_type = 'Team'
ORDER BY ts.expected_role, ce.canonical_path;

\echo '4) Eligible target org-unit levels'
SELECT
    expected_role,
    template_code,
    target_org_unit_level,
    count(*) AS eligible_assignment_rows,
    count(DISTINCT team_uid) AS teams,
    count(DISTINCT target_org_unit_uid) AS target_org_units,
    min(target_org_unit_code) AS min_target_org_unit_code,
    max(target_org_unit_code) AS max_target_org_unit_code,
    count(*) FILTER (WHERE target_org_unit_uid IS NULL)
        AS rows_without_resolved_target_org_unit_uid
FROM itn_phase3_eligible_assignment
GROUP BY expected_role, template_code, target_org_unit_level
ORDER BY expected_role, template_code, target_org_unit_level NULLS LAST;

\echo '5) Managed-team coverage by lane'
SELECT
    e.expected_role,
    e.template_code,
    count(DISTINCT e.team_uid) AS eligible_teams,
    count(DISTINCT e.team_uid) FILTER (WHERE tmt.team_id IS NOT NULL)
        AS teams_with_managed_teams,
    count(DISTINCT tmt.managed_team_id) AS reachable_managed_teams,
    count(DISTINCT e.team_uid) FILTER (WHERE tmt.team_id IS NULL)
        AS teams_without_managed_teams
FROM itn_phase3_eligible_assignment e
LEFT JOIN public.team_managed_teams tmt
    ON tmt.team_id = e.team_id
GROUP BY e.expected_role, e.template_code
ORDER BY e.expected_role, e.template_code;

\echo '6) Manager-side managed-team overlap with field-side eligible teams'
WITH manager_lane AS (
    SELECT DISTINCT
        e.expected_role AS manager_role,
        e.template_code AS manager_template_code,
        e.team_id AS manager_team_id,
        tmt.managed_team_id
    FROM itn_phase3_eligible_assignment e
    JOIN public.team_managed_teams tmt
        ON tmt.team_id = e.team_id
    WHERE e.expected_role IN ('manager_issue', 'manager_review_reconciliation')
),
field_lane AS (
    SELECT DISTINCT
        expected_role AS field_role,
        template_code AS field_template_code,
        team_id AS field_team_id,
        team_uid AS field_team_uid,
        team_code AS field_team_code,
        team_name AS field_team_name
    FROM itn_phase3_eligible_assignment
    WHERE expected_role IN ('holder_team_receipt', 'field_distribution')
)
SELECT
    ml.manager_role,
    ml.manager_template_code,
    fl.field_role,
    fl.field_template_code,
    count(DISTINCT fl.field_team_id) AS field_eligible_teams,
    count(DISTINCT ml.managed_team_id) FILTER (
        WHERE fl.field_team_id = ml.managed_team_id
    ) AS field_eligible_teams_reachable_from_manager_lane,
    count(DISTINCT fl.field_team_id) FILTER (
        WHERE ml.managed_team_id IS NULL
    ) AS field_eligible_teams_not_reachable_from_manager_lane
FROM field_lane fl
LEFT JOIN manager_lane ml
    ON ml.managed_team_id = fl.field_team_id
GROUP BY
    ml.manager_role,
    ml.manager_template_code,
    fl.field_role,
    fl.field_template_code
ORDER BY
    ml.manager_role NULLS LAST,
    ml.manager_template_code NULLS LAST,
    fl.field_role,
    fl.field_template_code;

\echo '7) Field-side teams not reachable from any manager-side managed-team link'
WITH manager_reachable AS (
    SELECT DISTINCT
        tmt.managed_team_id AS team_id
    FROM itn_phase3_eligible_assignment e
    JOIN public.team_managed_teams tmt
        ON tmt.team_id = e.team_id
    WHERE e.expected_role IN ('manager_issue', 'manager_review_reconciliation')
),
field_lane AS (
    SELECT DISTINCT
        expected_role,
        template_code,
        team_id,
        team_uid,
        team_code,
        team_name
    FROM itn_phase3_eligible_assignment
    WHERE expected_role IN ('holder_team_receipt', 'field_distribution')
)
SELECT
    fl.expected_role,
    fl.template_code,
    fl.team_uid,
    fl.team_code,
    fl.team_name
FROM field_lane fl
LEFT JOIN manager_reachable mr
    ON mr.team_id = fl.team_id
WHERE mr.team_id IS NULL
ORDER BY fl.expected_role, fl.team_code
LIMIT 100;

\echo '8) AMDD versus ITN authority lane comparison'
WITH amdd AS (
    SELECT
        'amdd_observed_projection'::text AS slice,
        count(*) AS rows,
        count(DISTINCT template_code) AS templates,
        count(DISTINCT assignment_uid) AS assignments,
        count(DISTINCT submitting_team_uid) AS teams,
        count(DISTINCT assignment_target_org_unit_uid) AS target_org_units,
        count(DISTINCT selected_team_uid) AS selected_or_reachable_teams,
        count(*) FILTER (WHERE authority_status = 'valid') AS valid_rows,
        count(*) FILTER (WHERE authority_status = 'valid_with_warning')
            AS warning_rows,
        count(*) FILTER (WHERE authority_status = 'unresolved')
            AS unresolved_rows,
        count(*) FILTER (WHERE assignment_wh_org_unit_uid IS NOT NULL)
            AS rows_with_assignment_properties_map,
        count(*) FILTER (WHERE submitting_team_wh_org_unit_uid IS NOT NULL)
            AS rows_with_team_properties_map,
        count(*) FILTER (WHERE observed_store_org_unit_uid IS NOT NULL)
            AS rows_with_observed_store_context
    FROM supply_work.supply_campaign_team_movement_authority_projection
),
itn AS (
    SELECT
        'itn_phase3_planned_scope'::text AS slice,
        count(*) AS rows,
        count(DISTINCT template_code) AS templates,
        count(DISTINCT assignment_uid) AS assignments,
        count(DISTINCT team_uid) AS teams,
        count(DISTINCT target_org_unit_uid) AS target_org_units,
        NULL::bigint AS selected_or_reachable_teams,
        count(*) FILTER (WHERE target_org_unit_uid IS NOT NULL)
            AS valid_rows,
        0 AS warning_rows,
        count(*) FILTER (WHERE target_org_unit_uid IS NULL)
            AS unresolved_rows,
        count(*) FILTER (
            WHERE assignment_properties_map IS NOT NULL
              AND assignment_properties_map NOT IN ('', '{}')
        ) AS rows_with_assignment_properties_map,
        count(*) FILTER (
            WHERE team_properties_map IS NOT NULL
              AND team_properties_map NOT IN ('', '{}')
        ) AS rows_with_team_properties_map,
        0 AS rows_with_observed_store_context
    FROM itn_phase3_eligible_assignment
),
itn_managed AS (
    SELECT
        count(DISTINCT tmt.managed_team_id) AS reachable_managed_teams
    FROM itn_phase3_eligible_assignment e
    JOIN public.team_managed_teams tmt
        ON tmt.team_id = e.team_id
    WHERE e.expected_role IN (
        'manager_issue',
        'manager_review_reconciliation'
    )
)
SELECT *
FROM amdd
UNION ALL
SELECT
    itn.slice,
    itn.rows,
    itn.templates,
    itn.assignments,
    itn.teams,
    itn.target_org_units,
    itn_managed.reachable_managed_teams AS selected_or_reachable_teams,
    itn.valid_rows,
    itn.warning_rows,
    itn.unresolved_rows,
    itn.rows_with_assignment_properties_map,
    itn.rows_with_team_properties_map,
    itn.rows_with_observed_store_context
FROM itn
CROSS JOIN itn_managed
ORDER BY slice;

\echo '9) ITN Phase 3 activity-scoped team role grouping'
WITH team_roles AS (
    SELECT
        e.team_id,
        e.team_uid,
        e.team_code,
        e.team_name,
        bool_or(e.expected_role = 'manager_issue') AS can_issue,
        bool_or(e.expected_role = 'manager_review_reconciliation') AS can_review,
        bool_or(e.expected_role = 'holder_team_receipt') AS can_holder_receipt,
        bool_or(e.expected_role = 'field_distribution') AS can_distribution,
        count(DISTINCT e.assignment_uid) AS assignments,
        count(DISTINCT e.target_org_unit_uid) AS target_org_units
    FROM itn_phase3_eligible_assignment e
    GROUP BY e.team_id, e.team_uid, e.team_code, e.team_name
),
managed_count AS (
    SELECT
        tmt.team_id,
        count(DISTINCT tmt.managed_team_id) AS managed_teams
    FROM public.team_managed_teams tmt
    GROUP BY tmt.team_id
),
manager_reachable AS (
    SELECT DISTINCT
        tmt.managed_team_id AS team_id
    FROM team_roles tr
    JOIN public.team_managed_teams tmt
        ON tmt.team_id = tr.team_id
    WHERE tr.can_issue
       OR tr.can_review
)
SELECT
    CASE
        WHEN tr.team_name ILIKE 'dts%' THEN 'name_dts'
        ELSE 'name_other'
    END AS name_class,
    CASE
        WHEN tr.team_code ~ '^[0-9]+$' AND tr.team_code::int < 800
            THEN 'code_lt_800'
        WHEN tr.team_code ~ '^[0-9]+$' AND tr.team_code::int >= 800
            THEN 'code_gte_800'
        ELSE 'code_non_numeric'
    END AS code_class,
    CASE
        WHEN tr.can_issue OR tr.can_review THEN 'manager_side'
        WHEN tr.can_holder_receipt OR tr.can_distribution THEN 'field_side_only'
        ELSE 'other'
    END AS role_class,
    CASE
        WHEN mr.team_id IS NOT NULL THEN 'reachable_from_manager'
        ELSE 'not_reachable_from_manager'
    END AS manager_reachability,
    count(*) AS teams,
    sum(COALESCE(mc.managed_teams, 0)) AS managed_team_links,
    min(tr.team_code::int) FILTER (WHERE tr.team_code ~ '^[0-9]+$')
        AS min_numeric_team_code,
    max(tr.team_code::int) FILTER (WHERE tr.team_code ~ '^[0-9]+$')
        AS max_numeric_team_code
FROM team_roles tr
LEFT JOIN managed_count mc
    ON mc.team_id = tr.team_id
LEFT JOIN manager_reachable mr
    ON mr.team_id = tr.team_id
GROUP BY
    name_class,
    code_class,
    role_class,
    manager_reachability
ORDER BY
    name_class,
    code_class,
    role_class,
    manager_reachability;
