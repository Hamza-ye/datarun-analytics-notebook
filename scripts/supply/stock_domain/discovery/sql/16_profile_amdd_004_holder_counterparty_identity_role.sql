-- AMDD-004: independently profile holder and counterparty identity roles.
--
-- Source-read-only: all work tables are session-local and the transaction is
-- rolled back. No persistent object is created, changed, or dropped.
--
-- This profile intentionally keeps separate:
-- - assignment target org unit;
-- - submitted org unit;
-- - target-work assigned team;
-- - store-work assignment target/ceiling and assigned Team;
-- - selected Team counterparty;
-- - managed-team selectability/access;
-- - declared store UID from the January campaign properties; and
-- - org-unit group/type classification.
--
-- Assignment/template/form-permission configuration establishes planned
-- operational context. Submission presence or absence never establishes,
-- erases, or invalidates an identity, assignment, eligibility, or relationship.
-- Observed sections below measure coverage, lineage, and current-object impact
-- only.
--
-- Scope boundary: fields named store_org_unit in this script are
-- assignment-target/ceiling fields. They are not universally the physical
-- store identity. Profile 17 independently establishes the campaign + declared
-- store UID + store Team grain and classifies the property-less cross-lane
-- assignment.
--
-- It accepts no custody, ownership, movement sign, stocktake precedence,
-- product applicability, denominator, or accountability arithmetic.

\pset null 'NULL'
\pset pager off

BEGIN TRANSACTION ISOLATION LEVEL REPEATABLE READ;

CREATE TEMP TABLE amdd004_template_scope (
    activity_uid text NOT NULL,
    template_uid text NOT NULL,
    template_code text NOT NULL,
    coarse_source_role text NOT NULL,
    identity_lane text NOT NULL,
    PRIMARY KEY (activity_uid, template_uid)
);

INSERT INTO amdd004_template_scope VALUES
    ('JD0PHjVL1r5', 'z0xxGWenaov', 'hf_receipt_902',
     'target_holder_receipt', 'target_work'),
    ('JD0PHjVL1r5', 'm47cGQCkrKC', 'hf_return_904',
     'target_holder_damaged_expired_removal', 'target_work'),
    ('JD0PHjVL1r5', 'QBVcGxiko2q', 'wh_stocktake_901',
     'mixed_holder_stocktake_observation', 'mixed_stocktake'),
    ('JD0PHjVL1r5', 'KyX2QVNHAy5', 'wh_team_receipt_902',
     'store_team_receipt_candidate', 'store_team_work'),
    ('JD0PHjVL1r5', 'PBPpagrcHRm', 'wh_team_returns_904',
     'store_team_return_candidate', 'store_team_work'),
    ('JD0PHjVL1r5', 'TL8aYAW2SkP', 'disbursement_invoice_903',
     'middle_chain_invoice_candidate', 'middle_chain'),
    ('JD0PHjVL1r5', 'c8cIacTgINs', 'inbound_receipt_902',
     'middle_chain_inbound_candidate', 'middle_chain'),
    ('JD0PHjVL1r5', 'liQui5RJ2Lh', 'stock_transfer_905',
     'middle_chain_transfer_candidate', 'middle_chain');

CREATE TEMP TABLE amdd004_org_unit_context AS
SELECT
    ou.id AS org_unit_id,
    ou.uid AS org_unit_uid,
    ou.code AS org_unit_code,
    ou.name AS org_unit_name,
    ou.level AS org_unit_level,
    bool_or(lower(COALESCE(oug.code, '')) = 'amd_01_jan2026_hfs_target')
        AS amdd_hfs_target_group_flag,
    bool_or(lower(COALESCE(oug.code, '')) = 'amd_01_jan2026_chvs_target')
        AS amdd_chv_target_group_flag,
    bool_or(lower(COALESCE(oug.code, '')) = 'health_facilities')
        AS generic_hf_group_flag,
    bool_or(lower(COALESCE(oug.code, '')) = 'chvs')
        AS generic_chv_group_flag,
    bool_or(
        lower(COALESCE(oug.code, '')) = 'malaria_units'
        OR lower(COALESCE(oug.code, '')) LIKE 'oug_mu_%'
    ) AS malaria_unit_group_flag,
    string_agg(DISTINCT oug.code, ', ' ORDER BY oug.code)
        FILTER (WHERE oug.code IS NOT NULL) AS org_unit_group_codes
FROM public.org_unit ou
LEFT JOIN public.org_unit_group_members gm
    ON gm.org_unit_id = ou.id
LEFT JOIN public.org_unit_group oug
    ON oug.id = gm.group_id
GROUP BY ou.id, ou.uid, ou.code, ou.name, ou.level;

CREATE UNIQUE INDEX amdd004_org_unit_context_id_idx
    ON amdd004_org_unit_context (org_unit_id);
CREATE UNIQUE INDEX amdd004_org_unit_context_uid_idx
    ON amdd004_org_unit_context (org_unit_uid);

CREATE TEMP TABLE amdd004_assignment_template AS
WITH activity AS (
    SELECT id AS activity_id, uid AS activity_uid
    FROM public.activity
    WHERE uid = 'JD0PHjVL1r5'
),
assignment_form AS (
    SELECT DISTINCT
        ts.activity_uid,
        ts.template_uid,
        ts.template_code,
        ts.coarse_source_role,
        ts.identity_lane,
        ass.id AS assignment_id,
        ass.uid AS assignment_uid,
        ass.status AS assignment_status,
        COALESCE(ass.deleted, false) AS assignment_deleted,
        ass.deleted_at AS assignment_deleted_at,
        ass.org_unit_id AS assignment_target_org_unit_id,
        ou.org_unit_uid AS assignment_target_org_unit_uid,
        ou.org_unit_code AS assignment_target_org_unit_code,
        ou.org_unit_name AS assignment_target_org_unit_name,
        ou.org_unit_level AS assignment_target_org_unit_level,
        ou.amdd_hfs_target_group_flag,
        ou.amdd_chv_target_group_flag,
        ou.generic_hf_group_flag,
        ou.generic_chv_group_flag,
        ou.malaria_unit_group_flag,
        ou.org_unit_group_codes,
        ass.properties_map AS assignment_properties_map,
        NULLIF(ass.properties_map, '')::jsonb ->> 'wh_org_unit_uid'
            AS assignment_candidate_store_uid,
        team.id AS assigned_team_id,
        team.uid AS assigned_team_uid,
        team.code AS assigned_team_code,
        team.name AS assigned_team_name,
        COALESCE(team.disabled, false) AS assigned_team_disabled,
        team.form_permissions AS assigned_team_form_permissions,
        team.properties_map AS assigned_team_properties_map,
        NULLIF(team.properties_map, '')::jsonb ->> 'wh_org_unit_uid'
            AS team_candidate_store_uid
    FROM activity act
    JOIN public.assignment ass
        ON ass.activity_id = act.activity_id
    JOIN public.team team
        ON team.id = ass.team_id
    CROSS JOIN LATERAL jsonb_array_elements_text(
        COALESCE(NULLIF(ass.forms, '')::jsonb, '[]'::jsonb)
    ) AS f(template_uid)
    JOIN amdd004_template_scope ts
        ON ts.activity_uid = act.activity_uid
       AND ts.template_uid = f.template_uid
    LEFT JOIN amdd004_org_unit_context ou
        ON ou.org_unit_id = ass.org_unit_id
),
permission AS (
    SELECT
        af.*,
        EXISTS (
            SELECT 1
            FROM jsonb_array_elements(
                COALESCE(
                    NULLIF(af.assigned_team_form_permissions, '')::jsonb,
                    '[]'::jsonb
                )
            ) AS fp(form_permission)
            WHERE fp.form_permission ->> 'form' = af.template_uid
              AND COALESCE(
                    fp.form_permission -> 'permissions',
                    '[]'::jsonb
                  ) ? 'ADD_SUBMISSIONS'
        ) AS assigned_team_can_add
    FROM assignment_form af
)
SELECT
    p.*,
    NOT p.assignment_deleted
        AND p.assignment_deleted_at IS NULL
        AND NOT p.assigned_team_disabled AS current_assignment_team_active,
    NOT p.assignment_deleted
        AND p.assignment_deleted_at IS NULL
        AND NOT p.assigned_team_disabled
        AND p.assigned_team_can_add AS current_form_eligible,
    CASE
        WHEN p.assignment_target_org_unit_uid IS NULL
            THEN 'unresolved_org_unit'
        WHEN p.amdd_hfs_target_group_flag AND p.amdd_chv_target_group_flag
            THEN 'amdd_hf_and_chv_group_overlap'
        WHEN p.amdd_hfs_target_group_flag THEN 'amdd_hf_group'
        WHEN p.amdd_chv_target_group_flag THEN 'amdd_chv_group'
        WHEN p.generic_hf_group_flag THEN 'generic_hf_group'
        WHEN p.generic_chv_group_flag THEN 'generic_chv_group'
        WHEN p.malaria_unit_group_flag THEN 'malaria_unit_group'
        WHEN p.assignment_target_org_unit_level <= 2
            THEN 'admin_or_high_level_org_unit'
        ELSE 'other_platform_org_unit'
    END AS org_unit_context_class,
    COALESCE(
        p.assignment_candidate_store_uid,
        p.team_candidate_store_uid
    ) AS candidate_store_org_unit_uid,
    CASE
        WHEN p.assignment_candidate_store_uid IS NOT NULL
         AND p.team_candidate_store_uid IS NOT NULL
         AND p.assignment_candidate_store_uid <> p.team_candidate_store_uid
            THEN 'assignment_team_store_uid_conflict'
        WHEN p.assignment_candidate_store_uid IS NOT NULL
         AND p.team_candidate_store_uid IS NOT NULL
            THEN 'assignment_team_store_uid_agree'
        WHEN p.assignment_candidate_store_uid IS NOT NULL
            THEN 'assignment_store_uid_only'
        WHEN p.team_candidate_store_uid IS NOT NULL
            THEN 'team_store_uid_only'
        ELSE 'no_store_uid_property'
    END AS candidate_store_uid_source_status
FROM permission p;

CREATE INDEX amdd004_assignment_template_assignment_idx
    ON amdd004_assignment_template (assignment_uid, template_uid);
CREATE INDEX amdd004_assignment_template_team_idx
    ON amdd004_assignment_template (assigned_team_id);
CREATE INDEX amdd004_assignment_template_target_idx
    ON amdd004_assignment_template (assignment_target_org_unit_uid);

CREATE TEMP TABLE amdd004_assignment_role AS
SELECT
    activity_uid,
    assignment_id,
    assignment_uid,
    assignment_status,
    assignment_deleted,
    assignment_deleted_at,
    assignment_target_org_unit_id,
    assignment_target_org_unit_uid,
    assignment_target_org_unit_code,
    assignment_target_org_unit_name,
    assignment_target_org_unit_level,
    org_unit_context_class,
    org_unit_group_codes,
    assigned_team_id,
    assigned_team_uid,
    assigned_team_code,
    assigned_team_name,
    assigned_team_disabled,
    candidate_store_org_unit_uid,
    candidate_store_uid_source_status,
    bool_or(identity_lane = 'target_work') AS configured_target_work,
    bool_or(identity_lane = 'target_work' AND current_form_eligible)
        AS current_target_work,
    bool_or(identity_lane = 'mixed_stocktake') AS configured_stocktake,
    bool_or(identity_lane = 'mixed_stocktake' AND current_form_eligible)
        AS current_stocktake,
    bool_or(identity_lane = 'store_team_work') AS configured_store_team_work,
    bool_or(identity_lane = 'store_team_work' AND current_form_eligible)
        AS current_store_team_work,
    bool_or(identity_lane = 'middle_chain') AS configured_middle_chain,
    bool_or(identity_lane = 'middle_chain' AND current_form_eligible)
        AS current_middle_chain,
    string_agg(DISTINCT template_code, ', ' ORDER BY template_code)
        AS configured_templates,
    string_agg(DISTINCT template_code, ', ' ORDER BY template_code)
        FILTER (WHERE current_form_eligible) AS current_eligible_templates
FROM amdd004_assignment_template
GROUP BY
    activity_uid,
    assignment_id,
    assignment_uid,
    assignment_status,
    assignment_deleted,
    assignment_deleted_at,
    assignment_target_org_unit_id,
    assignment_target_org_unit_uid,
    assignment_target_org_unit_code,
    assignment_target_org_unit_name,
    assignment_target_org_unit_level,
    org_unit_context_class,
    org_unit_group_codes,
    assigned_team_id,
    assigned_team_uid,
    assigned_team_code,
    assigned_team_name,
    assigned_team_disabled,
    candidate_store_org_unit_uid,
    candidate_store_uid_source_status;

CREATE UNIQUE INDEX amdd004_assignment_role_uid_idx
    ON amdd004_assignment_role (assignment_uid);

CREATE TEMP TABLE amdd004_stocktake_role AS
SELECT
    ar.*,
    CASE
        WHEN ar.current_target_work AND ar.current_store_team_work
            THEN 'target_and_store_configuration_context'
        WHEN ar.current_target_work THEN 'target_holder_assignment_context'
        WHEN ar.current_store_team_work THEN 'store_point_assignment_context'
        WHEN ar.current_middle_chain THEN 'middle_chain_context'
        WHEN ar.configured_target_work THEN 'historical_target_context'
        WHEN ar.configured_store_team_work THEN 'historical_store_context'
        ELSE 'unresolved_mixed_stocktake_context'
    END AS stocktake_role_set
FROM amdd004_assignment_role ar
WHERE ar.configured_stocktake;

CREATE UNIQUE INDEX amdd004_stocktake_role_assignment_idx
    ON amdd004_stocktake_role (assignment_uid);

CREATE TEMP TABLE amdd004_active_submission AS
SELECT
    ds.uid AS submission_uid,
    ds.activity_uid,
    ds.template_uid,
    ts.template_code,
    ts.coarse_source_role,
    ts.identity_lane,
    ds.assignment_uid,
    ds.team_uid AS submitting_team_uid,
    ds.team_code AS submitting_team_code,
    ds.org_unit_uid AS submitted_org_unit_uid,
    ds.org_unit_code AS submitted_org_unit_code,
    ds.org_unit_name AS submitted_org_unit_name,
    ds.created_date AS submission_created_date,
    ds.last_modified_date AS submission_last_modified_date
FROM public.data_submission ds
JOIN amdd004_template_scope ts
    ON ts.activity_uid = ds.activity_uid
   AND ts.template_uid = ds.template_uid
WHERE COALESCE(ds.deleted, false) = false
  AND ds.deleted_at IS NULL;

CREATE UNIQUE INDEX amdd004_active_submission_uid_idx
    ON amdd004_active_submission (submission_uid);

CREATE TEMP TABLE amdd004_selected_team_value AS
SELECT DISTINCT
    s.submission_uid,
    s.template_uid,
    s.template_code,
    s.assignment_uid,
    submit_team.id AS submitting_team_id,
    submit_team.uid AS submitting_team_uid,
    selected_team.id AS selected_team_id,
    selected_team.uid AS selected_team_uid,
    selected_team.code AS selected_team_code,
    selected_team.name AS selected_team_name
FROM amdd004_active_submission s
JOIN public.tall_canonical tc
    ON tc.submission_uid = s.submission_uid
   AND tc.activity_uid = s.activity_uid
   AND tc.template_uid = s.template_uid
   AND tc.value_ref_type = 'Team'
JOIN public.canonical_element ce
    ON ce.id = tc.canonical_element_id
   AND ce.semantic_type = 'Team'
JOIN public.events e
    ON e.event_id = tc.instance_key
   AND e.submission_uid = tc.submission_uid
   AND e.deleted_at IS NULL
LEFT JOIN public.team submit_team
    ON submit_team.uid = s.submitting_team_uid
LEFT JOIN public.team selected_team
    ON selected_team.uid = tc.value_ref_uid
WHERE s.identity_lane = 'store_team_work';

CREATE INDEX amdd004_selected_team_pair_idx
    ON amdd004_selected_team_value (submitting_team_id, selected_team_id);

CREATE TEMP TABLE amdd004_current_store_assignment AS
SELECT DISTINCT
    assignment_uid,
    assignment_target_org_unit_uid AS store_org_unit_uid,
    assignment_target_org_unit_code AS store_org_unit_code,
    assignment_target_org_unit_name AS store_org_unit_name,
    assignment_target_org_unit_level AS store_org_unit_level,
    org_unit_context_class AS store_org_unit_context_class,
    assigned_team_id AS store_team_id,
    assigned_team_uid AS store_team_uid,
    assigned_team_code AS store_team_code,
    assigned_team_name AS store_team_name
FROM amdd004_assignment_role
WHERE current_store_team_work;

CREATE INDEX amdd004_current_store_assignment_ou_idx
    ON amdd004_current_store_assignment (store_org_unit_uid);
CREATE INDEX amdd004_current_store_assignment_team_idx
    ON amdd004_current_store_assignment (store_team_id);

CREATE TEMP TABLE amdd004_current_target_assignment AS
SELECT DISTINCT
    assignment_uid,
    assignment_target_org_unit_uid AS target_holder_org_unit_uid,
    assignment_target_org_unit_code AS target_holder_org_unit_code,
    assignment_target_org_unit_name AS target_holder_org_unit_name,
    assignment_target_org_unit_level AS target_holder_org_unit_level,
    org_unit_context_class AS target_holder_context_class,
    assigned_team_id AS target_work_team_id,
    assigned_team_uid AS target_work_team_uid,
    assigned_team_code AS target_work_team_code,
    assigned_team_name AS target_work_team_name,
    candidate_store_org_unit_uid,
    candidate_store_uid_source_status
FROM amdd004_assignment_role
WHERE current_target_work;

CREATE INDEX amdd004_current_target_assignment_ou_idx
    ON amdd004_current_target_assignment (target_holder_org_unit_uid);
CREATE INDEX amdd004_current_target_assignment_team_idx
    ON amdd004_current_target_assignment (target_work_team_id);

\echo '0) Profile boundary'
SELECT
    current_database() AS database_name,
    clock_timestamp() AS profile_executed_at,
    'source-read-only; temporary work rolled back; no Airbyte or transformed timestamps used as domain evidence'::text
        AS profile_rule;

\echo '1) Current target-holder org-unit role candidates by subtype'
SELECT
    target_holder_context_class,
    count(*) AS assignment_rows,
    count(DISTINCT assignment_uid) AS assignments,
    count(DISTINCT target_holder_org_unit_uid) AS target_holder_org_units,
    count(DISTINCT target_work_team_uid) AS target_work_teams,
    count(*) FILTER (WHERE candidate_store_org_unit_uid IS NOT NULL)
        AS rows_with_candidate_store_uid
FROM amdd004_current_target_assignment
GROUP BY target_holder_context_class
ORDER BY target_holder_context_class;

\echo '2) Current store-work assignment-ceiling and Team candidates by subtype'
SELECT
    store_org_unit_context_class,
    count(*) AS assignment_rows,
    count(DISTINCT assignment_uid) AS assignments,
    count(DISTINCT store_org_unit_uid) AS store_point_org_units,
    count(DISTINCT store_team_uid) AS store_point_teams
FROM amdd004_current_store_assignment
GROUP BY store_org_unit_context_class
ORDER BY store_org_unit_context_class;

\echo '2a) Exact current assignment/template eligibility patterns; no observation input'
SELECT
    current_target_work AS target_assignment_context,
    current_store_team_work AS store_assignment_context,
    current_stocktake AS stocktake_assignment_context,
    current_eligible_templates,
    count(*) AS assignments,
    count(DISTINCT assignment_target_org_unit_uid) AS org_units,
    count(DISTINCT assigned_team_uid) AS teams
FROM amdd004_assignment_role
WHERE current_target_work
   OR current_store_team_work
GROUP BY
    current_target_work,
    current_store_team_work,
    current_stocktake,
    current_eligible_templates
ORDER BY assignments DESC, current_eligible_templates;

\echo '2b) Referenced candidate stores versus store-work assignment-ceiling/Team context'
WITH referenced_store AS (
    SELECT
        candidate_store_org_unit_uid AS store_org_unit_uid,
        count(DISTINCT assignment_uid) AS target_assignments,
        count(DISTINCT target_work_team_id) AS target_context_teams
    FROM amdd004_current_target_assignment
    WHERE candidate_store_org_unit_uid IS NOT NULL
    GROUP BY candidate_store_org_unit_uid
),
store_assignment AS (
    SELECT
        store_org_unit_uid,
        count(DISTINCT assignment_uid) AS store_assignments,
        count(DISTINCT store_team_id) AS store_context_teams
    FROM amdd004_current_store_assignment
    GROUP BY store_org_unit_uid
),
store_universe AS (
    SELECT
        COALESCE(rs.store_org_unit_uid, sa.store_org_unit_uid)
            AS store_org_unit_uid,
        COALESCE(rs.target_assignments, 0) AS target_assignments,
        COALESCE(rs.target_context_teams, 0) AS target_context_teams,
        COALESCE(sa.store_assignments, 0) AS store_assignments,
        COALESCE(sa.store_context_teams, 0) AS store_context_teams
    FROM referenced_store rs
    FULL JOIN store_assignment sa
        ON sa.store_org_unit_uid = rs.store_org_unit_uid
)
SELECT
    CASE
        WHEN target_assignments > 0 AND store_assignments > 0
            THEN 'referenced_store_with_store_work_assignment'
        WHEN target_assignments > 0
            THEN 'referenced_store_without_store_work_assignment'
        ELSE 'store_work_assignment_without_target_reference'
    END AS store_context_status,
    count(*) AS store_org_units,
    sum(target_assignments) AS target_assignments,
    sum(target_context_teams) AS target_context_teams,
    sum(store_assignments) AS store_assignments,
    sum(store_context_teams) AS store_context_teams
FROM store_universe
GROUP BY store_context_status
ORDER BY store_context_status;

\echo '2c) Assignment-ceiling Team cardinality; not physical store cardinality'
SELECT
    store_org_unit_uid,
    count(DISTINCT assignment_uid) AS store_assignments,
    count(DISTINCT store_team_id) AS store_context_teams
FROM amdd004_current_store_assignment
GROUP BY store_org_unit_uid
HAVING count(DISTINCT store_team_id) <> 1
ORDER BY store_org_unit_uid;

\echo '3) Org units carrying current target-holder and/or store-point roles'
WITH org_role AS (
    SELECT
        ou_uid,
        bool_or(role = 'target_holder') AS target_holder_role,
        bool_or(role = 'store_point') AS store_point_role
    FROM (
        SELECT DISTINCT target_holder_org_unit_uid AS ou_uid,
               'target_holder'::text AS role
        FROM amdd004_current_target_assignment
        UNION ALL
        SELECT DISTINCT store_org_unit_uid, 'store_point'::text
        FROM amdd004_current_store_assignment
    ) r
    GROUP BY ou_uid
)
SELECT
    target_holder_role,
    store_point_role,
    count(*) AS org_units
FROM org_role
GROUP BY target_holder_role, store_point_role
ORDER BY target_holder_role DESC, store_point_role DESC;

\echo '4) Stocktake assignment-context classification and observed coverage'
WITH observed AS (
    SELECT assignment_uid, count(*) AS observed_submissions
    FROM amdd004_active_submission
    WHERE identity_lane = 'mixed_stocktake'
    GROUP BY assignment_uid
)
SELECT
    s.stocktake_role_set,
    s.org_unit_context_class,
    count(*) FILTER (WHERE s.current_stocktake) AS current_eligible_assignments,
    count(DISTINCT s.assigned_team_uid) FILTER (WHERE s.current_stocktake)
        AS teams,
    count(DISTINCT s.assignment_target_org_unit_uid)
        FILTER (WHERE s.current_stocktake) AS holder_org_units,
    COALESCE(sum(o.observed_submissions), 0) AS observed_submissions,
    count(*) FILTER (
        WHERE COALESCE(o.observed_submissions, 0) > 0
    ) AS assignments_with_observed_submissions
FROM amdd004_stocktake_role s
LEFT JOIN observed o
    ON o.assignment_uid = s.assignment_uid
GROUP BY s.stocktake_role_set, s.org_unit_context_class
ORDER BY s.stocktake_role_set, s.org_unit_context_class;

\echo '5) Platform Team UID configuration across assignment contexts; no observation input'
WITH team_context AS (
    SELECT
        assigned_team_id,
        assigned_team_uid,
        bool_or(current_target_work) AS used_by_target_work_assignment,
        bool_or(current_store_team_work) AS used_by_store_work_assignment,
        bool_or(current_stocktake) AS used_by_stocktake_assignment,
        bool_or(current_middle_chain) AS used_by_middle_chain_assignment
    FROM amdd004_assignment_role
    GROUP BY assigned_team_id, assigned_team_uid
)
SELECT
    tc.used_by_target_work_assignment,
    tc.used_by_store_work_assignment,
    tc.used_by_stocktake_assignment,
    tc.used_by_middle_chain_assignment,
    count(*) AS teams
FROM team_context tc
GROUP BY
    tc.used_by_target_work_assignment,
    tc.used_by_store_work_assignment,
    tc.used_by_stocktake_assignment,
    tc.used_by_middle_chain_assignment
ORDER BY teams DESC;

\echo '5a) Cross-lane Team UID configuration detail; no observation input'
WITH team_context AS (
    SELECT
        assigned_team_id,
        assigned_team_uid,
        assigned_team_code,
        assigned_team_name,
        bool_or(current_target_work) AS used_by_target_work_assignment,
        bool_or(current_store_team_work) AS used_by_store_work_assignment,
        count(DISTINCT assignment_uid) FILTER (
            WHERE current_target_work
        ) AS target_work_assignments,
        count(DISTINCT assignment_uid) FILTER (
            WHERE current_store_team_work
        ) AS store_work_assignments
    FROM amdd004_assignment_role
    GROUP BY
        assigned_team_id,
        assigned_team_uid,
        assigned_team_code,
        assigned_team_name
)
SELECT
    tc.assigned_team_uid,
    tc.assigned_team_code,
    tc.assigned_team_name,
    tc.target_work_assignments,
    tc.store_work_assignments
FROM team_context tc
WHERE tc.used_by_target_work_assignment
  AND tc.used_by_store_work_assignment
ORDER BY tc.assigned_team_code, tc.assigned_team_uid;

\echo '5b) Observed Team UID use overlays configuration but never defines it'
WITH team_context AS (
    SELECT
        assigned_team_uid,
        bool_or(current_target_work) AS used_by_target_work_assignment,
        bool_or(current_store_team_work) AS used_by_store_work_assignment
    FROM amdd004_assignment_role
    GROUP BY assigned_team_uid
),
observed_context AS (
    SELECT
        s.submitting_team_uid,
        bool_or(s.identity_lane = 'target_work') AS observed_target_work,
        bool_or(s.identity_lane = 'store_team_work') AS observed_store_work
    FROM amdd004_active_submission s
    GROUP BY s.submitting_team_uid
)
SELECT
    tc.used_by_target_work_assignment,
    tc.used_by_store_work_assignment,
    COALESCE(oc.observed_target_work, false) AS observed_target_work,
    COALESCE(oc.observed_store_work, false) AS observed_store_work,
    count(*) AS teams
FROM team_context tc
LEFT JOIN observed_context oc
    ON oc.submitting_team_uid = tc.assigned_team_uid
GROUP BY
    tc.used_by_target_work_assignment,
    tc.used_by_store_work_assignment,
    COALESCE(oc.observed_target_work, false),
    COALESCE(oc.observed_store_work, false)
ORDER BY teams DESC;

\echo '6) Store-team selectable-team access versus configured target context'
WITH store_team AS (
    SELECT DISTINCT
        store_team_id,
        store_team_uid,
        store_org_unit_uid
    FROM amdd004_current_store_assignment
),
target_team AS (
    SELECT
        target_work_team_id,
        target_work_team_uid,
        count(DISTINCT target_holder_org_unit_uid) AS target_holder_org_units
    FROM amdd004_current_target_assignment
    GROUP BY target_work_team_id, target_work_team_uid
),
managed AS (
    SELECT
        st.store_team_id,
        st.store_team_uid,
        st.store_org_unit_uid,
        mt.id AS managed_team_id,
        mt.uid AS managed_team_uid,
        tt.target_holder_org_units
    FROM store_team st
    JOIN public.team_managed_teams tmt
        ON tmt.team_id = st.store_team_id
    JOIN public.team mt
        ON mt.id = tmt.managed_team_id
    LEFT JOIN target_team tt
        ON tt.target_work_team_id = mt.id
)
SELECT
    CASE
        WHEN target_holder_org_units > 0
            THEN 'managed_team_with_current_target_work'
        ELSE 'managed_team_without_current_target_work'
    END AS selectable_team_context_status,
    count(*) AS managed_edges,
    count(DISTINCT store_team_uid) AS store_teams,
    count(DISTINCT store_org_unit_uid) AS store_points,
    count(DISTINCT managed_team_uid) AS managed_teams,
    sum(COALESCE(target_holder_org_units, 0)) AS linked_target_holder_org_units
FROM managed
GROUP BY selectable_team_context_status
ORDER BY selectable_team_context_status;

\echo '6a) Current target-context Team UID selectability from store-work teams'
WITH target_team AS (
    SELECT
        target_work_team_id,
        target_work_team_uid,
        count(DISTINCT target_holder_org_unit_uid) AS target_holder_org_units
    FROM amdd004_current_target_assignment
    GROUP BY target_work_team_id, target_work_team_uid
),
store_team AS (
    SELECT DISTINCT store_team_id
    FROM amdd004_current_store_assignment
)
SELECT
    CASE
        WHEN EXISTS (
            SELECT 1
            FROM store_team st
            JOIN public.team_managed_teams tmt
                ON tmt.team_id = st.store_team_id
            WHERE tmt.managed_team_id = tt.target_work_team_id
        ) THEN 'selectable_from_current_store_work_team'
        ELSE 'not_selectable_from_current_store_work_team'
    END AS selectability_status,
    count(*) AS target_work_teams,
    sum(target_holder_org_units) AS target_holder_org_units
FROM target_team tt
GROUP BY selectability_status
ORDER BY selectability_status;

\echo '6b) Store-reference/target-Team pairs versus selectable-team edges'
WITH reference_pair AS (
    SELECT DISTINCT
        candidate_store_org_unit_uid AS store_org_unit_uid,
        target_work_team_id AS target_context_team_id,
        target_work_team_uid AS target_context_team_uid
    FROM amdd004_current_target_assignment
    WHERE candidate_store_org_unit_uid IS NOT NULL
),
classified AS (
    SELECT
        rp.*,
        EXISTS (
            SELECT 1
            FROM amdd004_current_store_assignment sa
            JOIN public.team_managed_teams tmt
                ON tmt.team_id = sa.store_team_id
               AND tmt.managed_team_id = rp.target_context_team_id
            WHERE sa.store_org_unit_uid = rp.store_org_unit_uid
        ) AS has_selectable_team_edge
    FROM reference_pair rp
)
SELECT
    has_selectable_team_edge,
    count(*) AS store_target_team_pairs,
    count(DISTINCT store_org_unit_uid) AS store_org_units,
    count(DISTINCT target_context_team_uid) AS target_context_teams
FROM classified
GROUP BY has_selectable_team_edge
ORDER BY has_selectable_team_edge DESC;

\echo '7) Observed selected Team counterparties; observation is not topology authority'
WITH target_team AS (
    SELECT
        target_work_team_id,
        count(DISTINCT target_holder_org_unit_uid) AS target_holder_org_units
    FROM amdd004_current_target_assignment
    GROUP BY target_work_team_id
)
SELECT
    stv.template_code,
    count(*) AS selected_team_value_rows,
    count(DISTINCT stv.submission_uid) AS submissions,
    count(DISTINCT stv.submitting_team_uid) AS submitting_store_teams,
    count(DISTINCT stv.selected_team_uid) AS selected_counterparty_teams,
    count(*) FILTER (WHERE stv.selected_team_id IS NULL)
        AS unresolved_selected_team_rows,
    count(*) FILTER (
        WHERE EXISTS (
            SELECT 1
            FROM public.team_managed_teams tmt
            WHERE tmt.team_id = stv.submitting_team_id
              AND tmt.managed_team_id = stv.selected_team_id
        )
    ) AS selected_rows_with_managed_access,
    count(*) FILTER (
        WHERE COALESCE(tt.target_holder_org_units, 0) > 0
    ) AS selected_rows_with_current_target_work,
    count(*) FILTER (
        WHERE stv.submitting_team_id = stv.selected_team_id
    ) AS submitting_team_selected_itself
FROM amdd004_selected_team_value stv
LEFT JOIN target_team tt
    ON tt.target_work_team_id = stv.selected_team_id
GROUP BY stv.template_code
ORDER BY stv.template_code;

\echo '8) Target-work candidate store property relationship status'
WITH target_source AS (
    SELECT DISTINCT
        ta.assignment_uid,
        ta.target_work_team_id,
        ta.target_holder_org_unit_uid,
        ta.candidate_store_org_unit_uid,
        ta.candidate_store_uid_source_status
    FROM amdd004_current_target_assignment ta
),
classified AS (
    SELECT
        ts.*,
        store_ou.org_unit_uid IS NOT NULL AS store_uid_resolves,
        EXISTS (
            SELECT 1
            FROM amdd004_current_store_assignment sa
            WHERE sa.store_org_unit_uid = ts.candidate_store_org_unit_uid
        ) AS store_has_current_store_assignment,
        EXISTS (
            SELECT 1
            FROM amdd004_current_store_assignment sa
            JOIN public.team_managed_teams tmt
                ON tmt.team_id = sa.store_team_id
               AND tmt.managed_team_id = ts.target_work_team_id
            WHERE sa.store_org_unit_uid = ts.candidate_store_org_unit_uid
        ) AS store_team_can_select_target_context_team
    FROM target_source ts
    LEFT JOIN amdd004_org_unit_context store_ou
        ON store_ou.org_unit_uid = ts.candidate_store_org_unit_uid
)
SELECT
    candidate_store_uid_source_status,
    CASE
        WHEN candidate_store_org_unit_uid IS NULL THEN 'no_store_property'
        WHEN NOT store_uid_resolves THEN 'unresolved_store_uid'
        WHEN store_has_current_store_assignment
         AND store_team_can_select_target_context_team
            THEN 'store_assignment_and_selectability_link'
        WHEN store_has_current_store_assignment
            THEN 'store_assignment_without_selectability_link'
        ELSE 'referenced_store_without_store_work_assignment'
    END AS store_relationship_status,
    count(*) AS target_assignment_rows,
    count(DISTINCT target_holder_org_unit_uid) AS target_holder_org_units,
    count(DISTINCT target_work_team_id) AS target_work_teams,
    count(DISTINCT candidate_store_org_unit_uid)
        FILTER (WHERE candidate_store_org_unit_uid IS NOT NULL)
        AS store_org_units
FROM classified
GROUP BY candidate_store_uid_source_status, store_relationship_status
ORDER BY candidate_store_uid_source_status, store_relationship_status;

\echo '9) Observed direct target-work lineage against independently configured context'
SELECT
    s.template_code,
    CASE
        WHEN ar.assignment_uid IS NULL THEN 'assignment_unresolved'
        WHEN ar.assignment_target_org_unit_uid IS DISTINCT FROM
             s.submitted_org_unit_uid THEN 'submitted_org_unit_mismatch'
        WHEN ar.current_target_work THEN 'current_target_work_alignment'
        WHEN ar.configured_target_work THEN 'historical_target_work_alignment'
        ELSE 'target_role_configuration_missing'
    END AS target_identity_alignment_status,
    ar.org_unit_context_class,
    count(*) AS submissions,
    count(DISTINCT s.assignment_uid) AS assignments,
    count(DISTINCT s.submitted_org_unit_uid) AS target_holder_org_units,
    count(DISTINCT s.submitting_team_uid) AS submitting_teams
FROM amdd004_active_submission s
LEFT JOIN amdd004_assignment_role ar
    ON ar.assignment_uid = s.assignment_uid
WHERE s.identity_lane = 'target_work'
GROUP BY
    s.template_code,
    target_identity_alignment_status,
    ar.org_unit_context_class
ORDER BY s.template_code, target_identity_alignment_status,
         ar.org_unit_context_class;

\echo '10) User occupancy of distinct Team UIDs versus cross-lane Team UIDs'
WITH team_context AS (
    SELECT
        assigned_team_id,
        assigned_team_uid,
        bool_or(current_target_work) AS used_by_target_work_assignment,
        bool_or(current_store_team_work) AS used_by_store_work_assignment
    FROM amdd004_assignment_role
    GROUP BY assigned_team_id, assigned_team_uid
),
user_team AS (
    SELECT DISTINCT
        tu.user_id,
        tc.assigned_team_id,
        tc.assigned_team_uid,
        tc.used_by_target_work_assignment,
        tc.used_by_store_work_assignment
    FROM team_context tc
    JOIN public.team_user tu
        ON tu.team_id = tc.assigned_team_id
),
user_context AS (
    SELECT
        ut.user_id,
        bool_or(ut.used_by_target_work_assignment)
            AS occupies_target_context_team,
        bool_or(ut.used_by_store_work_assignment)
            AS occupies_store_context_team,
        count(DISTINCT ut.assigned_team_id) AS occupied_teams,
        count(DISTINCT ut.assigned_team_id) FILTER (
            WHERE ut.used_by_target_work_assignment
        ) AS target_context_teams,
        count(DISTINCT ut.assigned_team_id) FILTER (
            WHERE ut.used_by_store_work_assignment
        ) AS store_context_teams,
        count(DISTINCT ut.assigned_team_id) FILTER (
            WHERE ut.used_by_target_work_assignment
              AND ut.used_by_store_work_assignment
        ) AS cross_lane_team_uids,
        EXISTS (
            SELECT 1
            FROM user_team target_team
            JOIN user_team store_team
                ON store_team.user_id = target_team.user_id
               AND store_team.assigned_team_id <>
                   target_team.assigned_team_id
            WHERE target_team.user_id = ut.user_id
              AND target_team.used_by_target_work_assignment
              AND store_team.used_by_store_work_assignment
        ) AS has_distinct_target_store_team_pair
    FROM user_team ut
    GROUP BY ut.user_id
)
SELECT
    occupies_target_context_team,
    occupies_store_context_team,
    has_distinct_target_store_team_pair,
    (cross_lane_team_uids > 0) AS occupies_cross_lane_team_uid,
    count(*) AS users,
    sum(occupied_teams) AS occupied_teams,
    sum(target_context_teams) AS target_context_team_memberships,
    sum(store_context_teams) AS store_context_team_memberships,
    sum(cross_lane_team_uids) AS cross_lane_team_uid_memberships
FROM user_context
GROUP BY
    occupies_target_context_team,
    occupies_store_context_team,
    has_distinct_target_store_team_pair,
    (cross_lane_team_uids > 0)
ORDER BY users DESC;

\echo '11) Stop-condition checks'
WITH checks AS (
    SELECT 'active_target_submission_unresolved_assignment'::text AS check_name,
           count(*) AS issue_count
    FROM amdd004_active_submission s
    LEFT JOIN amdd004_assignment_role ar
        ON ar.assignment_uid = s.assignment_uid
    WHERE s.identity_lane = 'target_work'
      AND ar.assignment_uid IS NULL
    UNION ALL
    SELECT 'active_target_submission_org_unit_mismatch', count(*)
    FROM amdd004_active_submission s
    JOIN amdd004_assignment_role ar
        ON ar.assignment_uid = s.assignment_uid
    WHERE s.identity_lane = 'target_work'
      AND ar.assignment_target_org_unit_uid IS DISTINCT FROM
          s.submitted_org_unit_uid
    UNION ALL
    SELECT 'active_submission_team_differs_from_assignment_team', count(*)
    FROM amdd004_active_submission s
    JOIN amdd004_assignment_role ar
        ON ar.assignment_uid = s.assignment_uid
    WHERE s.submitting_team_uid IS DISTINCT FROM ar.assigned_team_uid
    UNION ALL
    SELECT 'observed_stocktake_unresolved_role_set', count(*)
    FROM amdd004_active_submission s
    JOIN amdd004_stocktake_role st ON st.assignment_uid = s.assignment_uid
    WHERE s.identity_lane = 'mixed_stocktake'
      AND st.stocktake_role_set = 'unresolved_mixed_stocktake_context'
    UNION ALL
    SELECT 'observed_selected_team_unresolved', count(*)
    FROM amdd004_selected_team_value
    WHERE selected_team_id IS NULL
    UNION ALL
    SELECT 'observed_selected_team_without_managed_access', count(*)
    FROM amdd004_selected_team_value stv
    WHERE NOT EXISTS (
        SELECT 1 FROM public.team_managed_teams tmt
        WHERE tmt.team_id = stv.submitting_team_id
          AND tmt.managed_team_id = stv.selected_team_id
    )
    UNION ALL
    SELECT 'target_assignment_store_uid_conflict', count(*)
    FROM amdd004_current_target_assignment
    WHERE candidate_store_uid_source_status =
          'assignment_team_store_uid_conflict'
)
SELECT
    check_name,
    issue_count,
    CASE WHEN issue_count = 0 THEN 'pass' ELSE 'review' END AS status
FROM checks
ORDER BY check_name;

\echo '12) Independent stocktake context set versus current investigative object'
WITH compared AS (
    SELECT
        s.submission_uid,
        s.assignment_uid,
        s.submitting_team_uid,
        s.submitted_org_unit_uid,
        st.assigned_team_uid,
        st.assigned_team_code,
        st.assignment_target_org_unit_code,
        st.assignment_target_org_unit_name,
        st.org_unit_context_class,
        st.current_target_work,
        st.current_store_team_work,
        st.stocktake_role_set,
        old.stocktake_holder_status AS current_object_holder_status
    FROM amdd004_active_submission s
    JOIN amdd004_stocktake_role st
        ON st.assignment_uid = s.assignment_uid
    LEFT JOIN supply_work.supply_amdd_campaign_observed_submission_status old
        ON old.submission_uid = s.submission_uid
    WHERE s.identity_lane = 'mixed_stocktake'
)
SELECT
    stocktake_role_set,
    COALESCE(current_object_holder_status, 'missing_current_object_row')
        AS current_object_holder_status,
    count(*) AS submissions,
    count(DISTINCT assignment_uid) AS assignments,
    count(DISTINCT submitted_org_unit_uid) AS holder_org_units,
    count(DISTINCT assigned_team_uid) AS assigned_teams
FROM compared
GROUP BY stocktake_role_set,
         COALESCE(current_object_holder_status, 'missing_current_object_row')
ORDER BY stocktake_role_set, current_object_holder_status;

WITH compared AS (
    SELECT
        s.submission_uid,
        s.assignment_uid,
        st.assigned_team_uid,
        st.assigned_team_code,
        st.assignment_target_org_unit_uid,
        st.assignment_target_org_unit_code,
        st.assignment_target_org_unit_name,
        st.org_unit_context_class,
        st.current_target_work,
        st.current_store_team_work,
        st.stocktake_role_set,
        old.stocktake_holder_status AS current_object_holder_status
    FROM amdd004_active_submission s
    JOIN amdd004_stocktake_role st
        ON st.assignment_uid = s.assignment_uid
    LEFT JOIN supply_work.supply_amdd_campaign_observed_submission_status old
        ON old.submission_uid = s.submission_uid
    WHERE s.identity_lane = 'mixed_stocktake'
)
SELECT
    submission_uid,
    assignment_uid,
    assigned_team_uid,
    assigned_team_code,
    assignment_target_org_unit_uid,
    assignment_target_org_unit_code,
    assignment_target_org_unit_name,
    org_unit_context_class,
    current_target_work,
    current_store_team_work,
    stocktake_role_set,
    current_object_holder_status
FROM compared
WHERE (stocktake_role_set = 'target_holder_assignment_context'
       AND current_object_holder_status IS DISTINCT FROM
           'target_holder_snapshot')
   OR (stocktake_role_set = 'store_point_assignment_context'
       AND current_object_holder_status IS DISTINCT FROM
           'store_point_snapshot')
   OR stocktake_role_set NOT IN (
        'target_holder_assignment_context',
        'store_point_assignment_context'
   )
ORDER BY assignment_uid, submission_uid;

\echo '13) Non-HF/CHV target-role subtype rows remain source-visible'
SELECT
    ta.target_holder_context_class,
    ta.assignment_uid,
    ta.target_work_team_uid,
    ta.target_work_team_code,
    ta.target_holder_org_unit_uid,
    ta.target_holder_org_unit_code,
    ta.target_holder_org_unit_name,
    ta.candidate_store_org_unit_uid,
    count(s.submission_uid) FILTER (
        WHERE s.identity_lane = 'target_work'
    ) AS active_target_work_submissions,
    string_agg(DISTINCT s.template_code, ', ' ORDER BY s.template_code)
        FILTER (WHERE s.identity_lane = 'target_work')
        AS observed_target_templates
FROM amdd004_current_target_assignment ta
LEFT JOIN amdd004_active_submission s
    ON s.assignment_uid = ta.assignment_uid
WHERE ta.target_holder_context_class NOT IN (
    'amdd_hf_group',
    'amdd_chv_group',
    'generic_hf_group',
    'generic_chv_group'
)
GROUP BY
    ta.target_holder_context_class,
    ta.assignment_uid,
    ta.target_work_team_uid,
    ta.target_work_team_code,
    ta.target_holder_org_unit_uid,
    ta.target_holder_org_unit_code,
    ta.target_holder_org_unit_name,
    ta.candidate_store_org_unit_uid
ORDER BY ta.target_holder_context_class, ta.assignment_uid;

\echo '14) Entity-global context overlap cannot override exact stocktake assignment'
WITH mismatched_assignment AS (
    SELECT DISTINCT
        st.assignment_uid,
        st.assigned_team_id,
        st.assigned_team_uid,
        st.assignment_target_org_unit_uid,
        st.stocktake_role_set,
        old.stocktake_holder_status AS current_object_holder_status
    FROM amdd004_active_submission s
    JOIN amdd004_stocktake_role st
        ON st.assignment_uid = s.assignment_uid
    JOIN supply_work.supply_amdd_campaign_observed_submission_status old
        ON old.submission_uid = s.submission_uid
    WHERE s.identity_lane = 'mixed_stocktake'
      AND st.stocktake_role_set = 'store_point_assignment_context'
      AND old.stocktake_holder_status = 'target_holder_snapshot'
)
SELECT
    ma.assignment_uid AS exact_stocktake_assignment_uid,
    ma.assigned_team_uid,
    ma.assignment_target_org_unit_uid,
    ma.stocktake_role_set AS exact_assignment_context_set,
    bool_or(other_ou.current_target_work) AS org_unit_has_target_role_elsewhere,
    bool_or(other_ou.current_store_team_work) AS org_unit_has_store_role,
    string_agg(DISTINCT other_ou.assignment_uid, ', '
        ORDER BY other_ou.assignment_uid) AS org_unit_assignment_uids,
    bool_or(other_team.current_target_work)
        AS team_uid_used_by_target_assignment_elsewhere,
    bool_or(other_team.current_store_team_work)
        AS team_uid_used_by_store_assignment,
    string_agg(DISTINCT other_team.assignment_uid, ', '
        ORDER BY other_team.assignment_uid) AS team_assignment_uids
FROM mismatched_assignment ma
JOIN amdd004_assignment_role other_ou
    ON other_ou.assignment_target_org_unit_uid =
       ma.assignment_target_org_unit_uid
JOIN amdd004_assignment_role other_team
    ON other_team.assigned_team_id = ma.assigned_team_id
GROUP BY
    ma.assignment_uid,
    ma.assigned_team_uid,
    ma.assignment_target_org_unit_uid,
    ma.stocktake_role_set
ORDER BY ma.assignment_uid;

ROLLBACK;
