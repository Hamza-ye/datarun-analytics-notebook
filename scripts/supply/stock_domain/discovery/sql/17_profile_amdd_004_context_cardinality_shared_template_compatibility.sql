-- AMDD-004 context evidence: independently profile store/team cardinality,
-- templates reused across assignment/activity contexts, and structural
-- compatibility with the accepted routine handoff.
--
-- Source-read-only: all work tables are session-local and the transaction is
-- rolled back. No persistent object is created, changed, or dropped.
--
-- Evidence boundaries:
-- - current assignment forms plus assigned-team ADD_SUBMISSIONS permission
--   establish current configured eligibility;
-- - a submission measures observed use only;
-- - a store-work assignment identifies an assignment/team work context, not
--   a business claim that the team owns or has custody of the store;
-- - common fields or even an exactly reused template do not by themselves
--   establish equal party, time, movement, or stock-effect semantics; and
-- - product mapping, UOM readiness, movement sign, and shared fact acceptance
--   remain in their owning later gates.

\pset null 'NULL'
\pset pager off

BEGIN TRANSACTION ISOLATION LEVEL REPEATABLE READ;

CREATE TEMP TABLE amdd004a_template_scope (
    template_uid text PRIMARY KEY,
    expected_template_code text NOT NULL,
    candidate_fact_family text NOT NULL
);

INSERT INTO amdd004a_template_scope VALUES
    ('z0xxGWenaov', 'hf_receipt_902', 'movement_candidate'),
    ('m47cGQCkrKC', 'hf_return_904', 'movement_or_removal_candidate'),
    ('QBVcGxiko2q', 'wh_stocktake_901', 'stock_observation_candidate'),
    ('KyX2QVNHAy5', 'wh_team_receipt_902', 'movement_candidate'),
    ('PBPpagrcHRm', 'wh_team_returns_904', 'movement_candidate'),
    ('TL8aYAW2SkP', 'disbursement_invoice_903', 'parked_movement_candidate'),
    ('c8cIacTgINs', 'inbound_receipt_902', 'parked_middle_chain_candidate'),
    ('liQui5RJ2Lh', 'stock_transfer_905', 'parked_middle_chain_candidate'),
    ('eKCIxhng48k', 'wh_stocktake_hf_901', 'stock_observation_candidate');

CREATE TEMP TABLE amdd004a_assignment_template AS
WITH assignment_form AS (
    SELECT
        act.uid AS activity_uid,
        act.code AS activity_code,
        ass.id AS assignment_id,
        ass.uid AS assignment_uid,
        COALESCE(ass.deleted, false) AS assignment_deleted,
        ass.deleted_at AS assignment_deleted_at,
        ass.org_unit_id,
        ou.uid AS org_unit_uid,
        ou.code AS org_unit_code,
        ou.name AS org_unit_name,
        ass.properties_map AS assignment_properties_map,
        NULLIF(ass.properties_map, '')::jsonb ->> 'wh_org_unit_uid'
            AS assignment_candidate_store_uid,
        team.id AS assigned_team_id,
        team.uid AS assigned_team_uid,
        team.code AS assigned_team_code,
        team.name AS assigned_team_name,
        COALESCE(team.disabled, false) AS assigned_team_disabled,
        team.form_permissions,
        team.properties_map AS team_properties_map,
        NULLIF(team.properties_map, '')::jsonb ->> 'wh_org_unit_uid'
            AS team_candidate_store_uid,
        f.template_uid,
        dt.code AS template_code,
        scope.candidate_fact_family
    FROM public.assignment ass
    JOIN public.activity act
        ON act.id = ass.activity_id
    JOIN public.team team
        ON team.id = ass.team_id
    LEFT JOIN public.org_unit ou
        ON ou.id = ass.org_unit_id
    CROSS JOIN LATERAL jsonb_array_elements_text(
        COALESCE(NULLIF(ass.forms, '')::jsonb, '[]'::jsonb)
    ) AS f(template_uid)
    JOIN amdd004a_template_scope scope
        ON scope.template_uid = f.template_uid
    JOIN public.data_template dt
        ON dt.uid = f.template_uid
), permission AS (
    SELECT
        af.*,
        EXISTS (
            SELECT 1
            FROM jsonb_array_elements(
                COALESCE(NULLIF(af.form_permissions, '')::jsonb, '[]'::jsonb)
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
        AND NOT p.assigned_team_disabled
        AND p.assigned_team_can_add AS current_form_eligible,
    COALESCE(
        p.assignment_candidate_store_uid,
        p.team_candidate_store_uid
    ) AS candidate_store_org_unit_uid,
    CASE
        WHEN p.assignment_candidate_store_uid IS NOT NULL
         AND p.team_candidate_store_uid IS NOT NULL
         AND p.assignment_candidate_store_uid <>
             p.team_candidate_store_uid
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

CREATE INDEX amdd004a_assignment_template_assignment_idx
    ON amdd004a_assignment_template (activity_uid, assignment_uid);
CREATE INDEX amdd004a_assignment_template_template_idx
    ON amdd004a_assignment_template (template_uid, current_form_eligible);

CREATE TEMP TABLE amdd004a_amdd_assignment_bundle AS
SELECT
    activity_uid,
    assignment_id,
    assignment_uid,
    org_unit_id,
    org_unit_uid,
    org_unit_code,
    org_unit_name,
    assigned_team_id,
    assigned_team_uid,
    assigned_team_code,
    assigned_team_name,
    candidate_store_org_unit_uid,
    candidate_store_uid_source_status,
    bool_or(current_form_eligible AND template_code = 'hf_receipt_902')
        AS current_hf_receipt,
    bool_or(current_form_eligible AND template_code = 'hf_return_904')
        AS current_hf_return,
    bool_or(current_form_eligible AND template_code = 'wh_stocktake_901')
        AS current_stocktake,
    bool_or(current_form_eligible AND template_code = 'wh_team_receipt_902')
        AS current_wh_team_receipt,
    bool_or(current_form_eligible AND template_code = 'wh_team_returns_904')
        AS current_wh_team_return,
    bool_or(
        current_form_eligible
        AND template_code IN (
            'disbursement_invoice_903',
            'inbound_receipt_902',
            'stock_transfer_905'
        )
    ) AS current_middle_chain,
    string_agg(DISTINCT template_code, ', ' ORDER BY template_code)
        FILTER (WHERE current_form_eligible) AS current_eligible_templates
FROM amdd004a_assignment_template
WHERE activity_uid = 'JD0PHjVL1r5'
GROUP BY
    activity_uid,
    assignment_id,
    assignment_uid,
    org_unit_id,
    org_unit_uid,
    org_unit_code,
    org_unit_name,
    assigned_team_id,
    assigned_team_uid,
    assigned_team_code,
    assigned_team_name,
    candidate_store_org_unit_uid,
    candidate_store_uid_source_status;

ALTER TABLE amdd004a_amdd_assignment_bundle
    ADD COLUMN current_target_signature boolean;
ALTER TABLE amdd004a_amdd_assignment_bundle
    ADD COLUMN current_store_signature boolean;
ALTER TABLE amdd004a_amdd_assignment_bundle
    ADD COLUMN current_bundle_context text;

UPDATE amdd004a_amdd_assignment_bundle
SET
    current_target_signature = current_hf_receipt OR current_hf_return,
    current_store_signature =
        current_wh_team_receipt OR current_wh_team_return;

UPDATE amdd004a_amdd_assignment_bundle
SET current_bundle_context = CASE
    WHEN current_target_signature AND current_store_signature
        THEN 'target_and_store_bundle'
    WHEN current_target_signature THEN 'target_only_bundle'
    WHEN current_store_signature THEN 'store_only_bundle'
    WHEN current_middle_chain THEN 'middle_chain_only_bundle'
    WHEN current_stocktake THEN 'stocktake_only_unresolved_bundle'
    ELSE 'no_current_scoped_eligibility'
END;

CREATE UNIQUE INDEX amdd004a_amdd_assignment_bundle_uid_idx
    ON amdd004a_amdd_assignment_bundle (assignment_uid);

CREATE TEMP TABLE amdd004a_current_target_assignment AS
SELECT *
FROM amdd004a_amdd_assignment_bundle
WHERE current_target_signature;

CREATE TEMP TABLE amdd004a_current_store_assignment AS
SELECT *
FROM amdd004a_amdd_assignment_bundle
WHERE current_store_signature;

CREATE TEMP TABLE amdd004a_active_submission AS
SELECT
    ds.uid AS submission_uid,
    ds.activity_uid,
    act.code AS activity_code,
    ds.template_uid,
    dt.code AS template_code,
    ds.assignment_uid,
    ds.template_version_uid,
    ds.template_version_no,
    ds.created_date AS submission_created_date,
    ds.last_modified_date AS submission_last_modified_date
FROM public.data_submission ds
JOIN amdd004a_template_scope scope
    ON scope.template_uid = ds.template_uid
LEFT JOIN public.activity act
    ON act.uid = ds.activity_uid
JOIN public.data_template dt
    ON dt.uid = ds.template_uid
WHERE NOT COALESCE(ds.deleted, false)
  AND ds.deleted_at IS NULL;

CREATE INDEX amdd004a_active_submission_scope_idx
    ON amdd004a_active_submission (
        activity_uid,
        template_uid,
        assignment_uid
    );

\echo '0) Profile boundary'
SELECT
    current_database() AS database_name,
    clock_timestamp() AS profile_executed_at,
    'source-read-only; current configuration and observed use kept separate; no Airbyte/transformed time used as domain evidence'::text
        AS profile_rule;

\echo '1) Referenced AMDD candidate-store contexts by current store-work Team-context cardinality'
WITH referenced_store AS (
    SELECT DISTINCT candidate_store_org_unit_uid AS store_org_unit_uid
    FROM amdd004a_current_target_assignment
    WHERE candidate_store_org_unit_uid IS NOT NULL
), store_context AS (
    SELECT
        COALESCE(candidate_store_org_unit_uid, org_unit_uid)
            AS store_org_unit_uid,
        count(DISTINCT assignment_uid) AS store_work_assignments,
        count(DISTINCT assigned_team_id) AS store_work_team_contexts
    FROM amdd004a_current_store_assignment
    GROUP BY COALESCE(candidate_store_org_unit_uid, org_unit_uid)
), classified AS (
    SELECT
        rs.store_org_unit_uid,
        COALESCE(sc.store_work_assignments, 0) AS store_work_assignments,
        COALESCE(sc.store_work_team_contexts, 0) AS store_work_team_contexts,
        CASE
            WHEN COALESCE(sc.store_work_team_contexts, 0) = 0 THEN 'zero'
            WHEN sc.store_work_team_contexts = 1 THEN 'one'
            ELSE 'multiple'
        END AS cardinality_class
    FROM referenced_store rs
    LEFT JOIN store_context sc
        ON sc.store_org_unit_uid = rs.store_org_unit_uid
), cardinality_class(class_name, sort_order) AS (
    VALUES ('zero', 0), ('one', 1), ('multiple', 2)
)
SELECT
    cc.class_name AS current_store_work_team_context_cardinality,
    count(c.store_org_unit_uid) AS referenced_store_org_units,
    COALESCE(sum(c.store_work_assignments), 0) AS store_work_assignments,
    COALESCE(sum(c.store_work_team_contexts), 0)
        AS store_work_team_contexts
FROM cardinality_class cc
LEFT JOIN classified c
    ON c.cardinality_class = cc.class_name
GROUP BY cc.class_name, cc.sort_order
ORDER BY cc.sort_order;

\echo '1a) Candidate-store/Team contexts represented by more than one current assignment'
WITH referenced_store AS (
    SELECT DISTINCT candidate_store_org_unit_uid AS store_org_unit_uid
    FROM amdd004a_current_target_assignment
    WHERE candidate_store_org_unit_uid IS NOT NULL
), store_context AS (
    SELECT
        COALESCE(candidate_store_org_unit_uid, org_unit_uid)
            AS store_org_unit_uid,
        count(DISTINCT assignment_uid) AS store_work_assignments,
        count(DISTINCT assigned_team_id) AS store_work_team_contexts,
        string_agg(DISTINCT assignment_uid, ', ' ORDER BY assignment_uid)
            AS assignment_uids,
        string_agg(DISTINCT org_unit_uid, ', ' ORDER BY org_unit_uid)
            AS assignment_ceiling_org_unit_uids,
        string_agg(DISTINCT assigned_team_code, ', '
                   ORDER BY assigned_team_code) AS team_codes
    FROM amdd004a_current_store_assignment
    GROUP BY COALESCE(candidate_store_org_unit_uid, org_unit_uid)
)
SELECT
    rs.store_org_unit_uid,
    ou.code AS store_org_unit_code,
    ou.name AS store_org_unit_name,
    COALESCE(sc.store_work_assignments, 0) AS store_work_assignments,
    COALESCE(sc.store_work_team_contexts, 0) AS store_work_team_contexts,
    sc.assignment_uids,
    sc.assignment_ceiling_org_unit_uids,
    sc.team_codes
FROM referenced_store rs
LEFT JOIN store_context sc
    ON sc.store_org_unit_uid = rs.store_org_unit_uid
LEFT JOIN public.org_unit ou
    ON ou.uid = rs.store_org_unit_uid
WHERE COALESCE(sc.store_work_assignments, 0) <> 1
ORDER BY rs.store_org_unit_uid;

\echo '1b) Candidate-store reference resolution and current relationship coverage'
SELECT
    count(DISTINCT ta.candidate_store_org_unit_uid)
        AS referenced_store_org_units,
    count(DISTINCT ta.candidate_store_org_unit_uid) FILTER (
        WHERE ou.uid IS NULL
    ) AS unresolved_store_org_units,
    count(DISTINCT ta.candidate_store_org_unit_uid) FILTER (
        WHERE EXISTS (
            SELECT 1
            FROM amdd004a_current_store_assignment sa
            WHERE COALESCE(
                    sa.candidate_store_org_unit_uid,
                    sa.org_unit_uid
                  ) = ta.candidate_store_org_unit_uid
        )
    ) AS stores_with_current_store_work_assignment,
    count(DISTINCT ta.candidate_store_org_unit_uid) FILTER (
        WHERE NOT EXISTS (
            SELECT 1
            FROM amdd004a_current_store_assignment sa
            WHERE COALESCE(
                    sa.candidate_store_org_unit_uid,
                    sa.org_unit_uid
                  ) = ta.candidate_store_org_unit_uid
        )
    ) AS stores_without_current_store_work_assignment
FROM amdd004a_current_target_assignment ta
LEFT JOIN public.org_unit ou
    ON ou.uid = ta.candidate_store_org_unit_uid;

\echo '1b.1) Store-work assignment ceiling versus candidate-store context'
SELECT
    CASE
        WHEN candidate_store_org_unit_uid IS NULL
            THEN 'candidate_store_missing'
        WHEN candidate_store_org_unit_uid = org_unit_uid
            THEN 'candidate_store_matches_assignment_ceiling'
        ELSE 'candidate_store_differs_from_assignment_ceiling'
    END AS ceiling_candidate_relationship,
    count(*) AS store_work_assignments,
    count(DISTINCT org_unit_uid) AS assignment_ceiling_org_units,
    count(DISTINCT candidate_store_org_unit_uid)
        AS candidate_store_org_units,
    count(DISTINCT assigned_team_id) AS store_work_teams,
    count(DISTINCT (assigned_team_id, candidate_store_org_unit_uid))
        AS team_candidate_store_contexts
FROM amdd004a_current_store_assignment
GROUP BY ceiling_candidate_relationship
ORDER BY ceiling_candidate_relationship;

\echo '1c) Multi-assignment org-unit ceiling: store-team selectability versus target candidate-store reference'
WITH multi_store_org AS (
    SELECT org_unit_uid
    FROM amdd004a_current_store_assignment
    GROUP BY org_unit_uid
    HAVING count(DISTINCT assigned_team_id) > 1
), managed_target AS (
    SELECT
        sa.org_unit_uid AS assignment_ceiling_org_unit_uid,
        sa.assignment_uid AS store_assignment_uid,
        sa.assigned_team_id AS store_team_id,
        sa.assigned_team_uid AS store_team_uid,
        sa.assigned_team_code AS store_team_code,
        sa.current_bundle_context,
        sa.candidate_store_org_unit_uid AS assignment_candidate_store_uid,
        mt.id AS managed_target_team_id,
        mt.uid AS managed_target_team_uid,
        mt.code AS managed_target_team_code
    FROM amdd004a_current_store_assignment sa
    JOIN multi_store_org mso
        ON mso.org_unit_uid = sa.org_unit_uid
    LEFT JOIN public.team_managed_teams tmt
        ON tmt.team_id = sa.assigned_team_id
    LEFT JOIN public.team mt
        ON mt.id = tmt.managed_team_id
)
SELECT
    mt.assignment_ceiling_org_unit_uid,
    mt.store_assignment_uid,
    mt.store_team_uid,
    mt.store_team_code,
    mt.current_bundle_context,
    mt.assignment_candidate_store_uid,
    count(DISTINCT mt.managed_target_team_id) AS managed_target_teams,
    count(DISTINCT ta.assignment_uid) AS managed_target_assignments,
    count(DISTINCT ta.assignment_uid) FILTER (
        WHERE ta.candidate_store_org_unit_uid =
              mt.assignment_ceiling_org_unit_uid
    ) AS targets_referencing_assignment_ceiling,
    count(DISTINCT ta.assignment_uid) FILTER (
        WHERE ta.candidate_store_org_unit_uid IS DISTINCT FROM
              mt.assignment_ceiling_org_unit_uid
    ) AS targets_referencing_other_store,
    string_agg(DISTINCT ta.candidate_store_org_unit_uid, ', '
               ORDER BY ta.candidate_store_org_unit_uid)
        AS managed_target_candidate_store_uids
FROM managed_target mt
LEFT JOIN amdd004a_current_target_assignment ta
    ON ta.assigned_team_id = mt.managed_target_team_id
GROUP BY
    mt.assignment_ceiling_org_unit_uid,
    mt.store_assignment_uid,
    mt.store_team_uid,
    mt.store_team_code,
    mt.current_bundle_context,
    mt.assignment_candidate_store_uid
ORDER BY mt.assignment_ceiling_org_unit_uid, mt.store_team_code;

\echo '1d) Other current store-work assignments held by teams under the multi-assignment org-unit ceiling'
WITH multi_store_org AS (
    SELECT org_unit_uid
    FROM amdd004a_current_store_assignment
    GROUP BY org_unit_uid
    HAVING count(DISTINCT assigned_team_id) > 1
), ceiling_team AS (
    SELECT DISTINCT
        sa.org_unit_uid AS ceiling_org_unit_uid,
        sa.assigned_team_id
    FROM amdd004a_current_store_assignment sa
    JOIN multi_store_org mso
        ON mso.org_unit_uid = sa.org_unit_uid
)
SELECT
    ct.ceiling_org_unit_uid,
    sa.assigned_team_uid,
    sa.assigned_team_code,
    sa.assignment_uid AS store_assignment_uid,
    sa.org_unit_uid AS store_assignment_org_unit_uid,
    sa.org_unit_code AS store_assignment_org_unit_code,
    sa.current_bundle_context,
    sa.candidate_store_org_unit_uid AS assignment_candidate_store_uid
FROM ceiling_team ct
JOIN amdd004a_current_store_assignment sa
    ON sa.assigned_team_id = ct.assigned_team_id
ORDER BY
    ct.ceiling_org_unit_uid,
    sa.assigned_team_code,
    sa.org_unit_uid,
    sa.assignment_uid;

\echo '1e) Campaign-specific assignment manifest roles versus configured bundles'
WITH manifest AS (
    SELECT
        b.*,
        NULLIF(ass.properties_map, '')::jsonb AS properties,
        NULLIF(ass.properties_map, '')::jsonb ->> 'party_type'
            AS party_type,
        NULLIF(ass.properties_map, '')::jsonb ->> 'team_type'
            AS team_type,
        NULLIF(ass.properties_map, '')::jsonb ->> 'plan_id'
            AS plan_id,
        NULLIF(ass.properties_map, '')::jsonb ->> 'managed_by_team_id'
            AS managed_by_team_id,
        NULLIF(ass.properties_map, '')::jsonb ->> 'wh_org_unit_uid'
            AS manifest_store_org_unit_uid
    FROM amdd004a_amdd_assignment_bundle b
    JOIN public.assignment ass
        ON ass.id = b.assignment_id
)
SELECT
    current_bundle_context,
    COALESCE(party_type, '<missing>') AS party_type,
    COALESCE(team_type, '<missing>') AS team_type,
    count(*) AS assignments,
    count(DISTINCT org_unit_uid) AS assignment_ceiling_org_units,
    count(DISTINCT assigned_team_uid) AS assigned_teams,
    count(*) FILTER (WHERE manifest_store_org_unit_uid IS NOT NULL)
        AS with_assignment_manifest_store_uid,
    count(*) FILTER (WHERE plan_id IS NOT NULL)
        AS with_target_plan_id,
    count(*) FILTER (
        WHERE managed_by_team_id IS NOT NULL
          AND managed_by_team_id <> ''
    ) AS with_declared_manager_team
FROM manifest
WHERE current_eligible_templates IS NOT NULL
GROUP BY
    current_bundle_context,
    COALESCE(party_type, '<missing>'),
    COALESCE(team_type, '<missing>')
ORDER BY current_bundle_context, assignments DESC;

\echo '1f) Explicit store-manifest context versus assignment ceiling'
WITH explicit_store AS (
    SELECT
        b.assignment_uid,
        b.org_unit_uid AS assignment_ceiling_org_unit_uid,
        b.assigned_team_uid,
        b.assigned_team_code,
        NULLIF(ass.properties_map, '')::jsonb ->> 'wh_org_unit_uid'
            AS manifest_store_org_unit_uid
    FROM amdd004a_amdd_assignment_bundle b
    JOIN public.assignment ass
        ON ass.id = b.assignment_id
    WHERE b.current_store_signature
      AND NULLIF(ass.properties_map, '')::jsonb ->> 'party_type' = 'wh'
      AND NULLIF(ass.properties_map, '')::jsonb ->> 'team_type' =
          'wh_management'
)
SELECT
    CASE
        WHEN manifest_store_org_unit_uid = assignment_ceiling_org_unit_uid
            THEN 'manifest_store_matches_assignment_ceiling'
        ELSE 'manifest_store_differs_from_assignment_ceiling'
    END AS relationship_status,
    count(*) AS assignments,
    count(DISTINCT manifest_store_org_unit_uid) AS store_org_units,
    count(DISTINCT assigned_team_uid) AS store_teams,
    count(DISTINCT (manifest_store_org_unit_uid, assigned_team_uid))
        AS explicit_store_team_contexts
FROM explicit_store
GROUP BY relationship_status
ORDER BY relationship_status;

\echo '1g) Native normalized topology parity with the January assignment manifest'
WITH target_manifest AS (
    SELECT
        b.assignment_uid,
        b.assigned_team_id AS target_team_id,
        b.assigned_team_uid AS target_team_uid,
        b.org_unit_uid AS target_org_unit_uid,
        NULLIF(ass.properties_map, '')::jsonb ->> 'wh_org_unit_uid'
            AS declared_store_uid,
        NULLIF(ass.properties_map, '')::jsonb ->> 'managed_by_team_id'
            AS declared_manager_team_id
    FROM amdd004a_amdd_assignment_bundle b
    JOIN public.assignment ass
        ON ass.id = b.assignment_id
    WHERE b.current_bundle_context = 'target_only_bundle'
      AND NULLIF(ass.properties_map, '')::jsonb ->> 'party_type'
          IN ('hf', 'chv')
), store_manifest AS (
    SELECT
        b.assignment_uid AS store_assignment_uid,
        b.assigned_team_id AS store_team_id,
        b.assigned_team_uid AS store_team_uid,
        NULLIF(ass.properties_map, '')::jsonb ->> 'wh_org_unit_uid'
            AS store_uid
    FROM amdd004a_amdd_assignment_bundle b
    JOIN public.assignment ass
        ON ass.id = b.assignment_id
    WHERE b.current_bundle_context = 'store_only_bundle'
      AND NULLIF(ass.properties_map, '')::jsonb ->> 'party_type' = 'wh'
), native_candidate AS (
    SELECT
        tm.assignment_uid,
        count(DISTINCT sm.store_team_id) FILTER (
            WHERE sm.store_uid = tm.declared_store_uid
        ) AS matching_manager_teams,
        min(sm.store_team_id) FILTER (
            WHERE sm.store_uid = tm.declared_store_uid
        ) AS matching_manager_team_id
    FROM target_manifest tm
    LEFT JOIN public.team_managed_teams tmt
        ON tmt.managed_team_id = tm.target_team_id
    LEFT JOIN store_manifest sm
        ON sm.store_team_id = tmt.team_id
    GROUP BY tm.assignment_uid
), classified AS (
    SELECT tm.*, nc.matching_manager_teams, nc.matching_manager_team_id
    FROM target_manifest tm
    JOIN native_candidate nc
        ON nc.assignment_uid = tm.assignment_uid
)
SELECT
    CASE
        WHEN declared_manager_team_id IS NOT NULL
         AND declared_manager_team_id <> ''
         AND matching_manager_teams = 1
         AND matching_manager_team_id = declared_manager_team_id
            THEN 'manifest_and_native_match'
        WHEN (
            declared_manager_team_id IS NULL
            OR declared_manager_team_id = ''
        ) AND matching_manager_teams = 1
            THEN 'native_only_unique_match'
        WHEN (
            declared_manager_team_id IS NULL
            OR declared_manager_team_id = ''
        ) AND matching_manager_teams = 0
            THEN 'manifest_manager_missing_no_native_match'
        WHEN matching_manager_teams > 1
            THEN 'multiple_native_matching_managers'
        ELSE 'manifest_native_divergence'
    END AS topology_alignment_status,
    count(*) AS target_assignments,
    count(DISTINCT target_team_uid) AS target_teams,
    count(DISTINCT target_org_unit_uid) AS target_org_units,
    count(DISTINCT declared_store_uid) AS declared_stores
FROM classified
GROUP BY topology_alignment_status
ORDER BY topology_alignment_status;

\echo '1g.1) Explicit store Teams also assigned explicit target/distribution work'
WITH explicit_store AS (
    SELECT DISTINCT
        b.assigned_team_id,
        b.assigned_team_uid,
        b.assigned_team_code,
        b.assigned_team_name,
        NULLIF(ass.properties_map, '')::jsonb ->> 'wh_org_unit_uid'
            AS store_uid
    FROM amdd004a_amdd_assignment_bundle b
    JOIN public.assignment ass
        ON ass.id = b.assignment_id
    WHERE b.current_bundle_context = 'store_only_bundle'
      AND NULLIF(ass.properties_map, '')::jsonb ->> 'party_type' = 'wh'
      AND NULLIF(ass.properties_map, '')::jsonb ->> 'team_type' =
          'wh_management'
), explicit_target AS (
    SELECT
        b.assignment_uid,
        b.assigned_team_id,
        NULLIF(ass.properties_map, '')::jsonb ->> 'party_type'
            AS party_type,
        NULLIF(ass.properties_map, '')::jsonb ->> 'team_type'
            AS team_type
    FROM amdd004a_amdd_assignment_bundle b
    JOIN public.assignment ass
        ON ass.id = b.assignment_id
    WHERE b.current_bundle_context = 'target_only_bundle'
      AND NULLIF(ass.properties_map, '')::jsonb ->> 'party_type'
          IN ('hf', 'chv')
      AND NULLIF(ass.properties_map, '')::jsonb ->> 'team_type'
          IN ('hf_distribution', 'distribution_target')
)
SELECT
    es.assigned_team_uid,
    es.assigned_team_code,
    es.assigned_team_name,
    es.store_uid,
    string_agg(
        DISTINCT et.party_type || '/' || et.team_type,
        ', ' ORDER BY et.party_type || '/' || et.team_type
    ) AS explicit_target_roles,
    count(DISTINCT et.assignment_uid) AS explicit_target_assignments
FROM explicit_store es
JOIN explicit_target et
    ON et.assigned_team_id = es.assigned_team_id
GROUP BY
    es.assigned_team_uid,
    es.assigned_team_code,
    es.assigned_team_name,
    es.store_uid
ORDER BY es.assigned_team_code;

\echo '1g.2) Explicit store-Team self-selectability and observed use'
WITH explicit_store AS (
    SELECT
        b.assignment_uid AS store_assignment_uid,
        b.assigned_team_id,
        b.assigned_team_uid,
        b.assigned_team_code,
        b.assigned_team_name,
        NULLIF(ass.properties_map, '')::jsonb ->> 'wh_org_unit_uid'
            AS store_uid
    FROM amdd004a_amdd_assignment_bundle b
    JOIN public.assignment ass
        ON ass.id = b.assignment_id
    WHERE b.current_bundle_context = 'store_only_bundle'
      AND NULLIF(ass.properties_map, '')::jsonb ->> 'party_type' = 'wh'
      AND NULLIF(ass.properties_map, '')::jsonb ->> 'team_type' =
          'wh_management'
), self_selectable_store AS (
    SELECT es.*
    FROM explicit_store es
    JOIN public.team_managed_teams tmt
        ON tmt.team_id = es.assigned_team_id
       AND tmt.managed_team_id = es.assigned_team_id
)
SELECT
    ss.assigned_team_uid,
    ss.assigned_team_code,
    ss.assigned_team_name,
    ss.store_assignment_uid,
    ss.store_uid,
    (
        SELECT count(*)
        FROM public.team_managed_teams all_tmt
        WHERE all_tmt.team_id = ss.assigned_team_id
    ) AS selectable_team_edges,
    (
        SELECT count(*)
        FROM public.team_managed_teams all_self
        WHERE all_self.team_id = all_self.managed_team_id
    ) AS platform_self_edges,
    (
        SELECT count(*)
        FROM amdd004a_amdd_assignment_bundle target_b
        JOIN public.assignment target_ass
            ON target_ass.id = target_b.assignment_id
        WHERE target_b.current_bundle_context = 'target_only_bundle'
          AND target_b.assigned_team_id = ss.assigned_team_id
          AND NULLIF(target_ass.properties_map, '')::jsonb ->> 'party_type' =
              'hf'
          AND NULLIF(target_ass.properties_map, '')::jsonb ->> 'team_type' =
              'hf_distribution'
    ) AS explicit_hf_distribution_assignments,
    (
        SELECT count(*)
        FROM public.data_submission ds
        WHERE ds.activity_uid = 'JD0PHjVL1r5'
          AND ds.team_uid = ss.assigned_team_uid
          AND ds.template_uid IN ('KyX2QVNHAy5', 'PBPpagrcHRm')
          AND NOT COALESCE(ds.deleted, false)
          AND ds.deleted_at IS NULL
    ) AS active_store_team_movement_submissions,
    (
        SELECT count(*)
        FROM public.data_submission ds
        WHERE ds.activity_uid = 'JD0PHjVL1r5'
          AND ds.team_uid = ss.assigned_team_uid
          AND ds.template_uid IN ('KyX2QVNHAy5', 'PBPpagrcHRm')
          AND NOT COALESCE(ds.deleted, false)
          AND ds.deleted_at IS NULL
          AND EXISTS (
              SELECT 1
              FROM public.tall_canonical tc
              JOIN public.canonical_element ce
                  ON ce.id = tc.canonical_element_id
                 AND ce.semantic_type = 'Team'
              JOIN public.events e
                  ON e.event_id = tc.instance_key
                 AND e.submission_uid = tc.submission_uid
                 AND e.deleted_at IS NULL
              WHERE tc.submission_uid = ds.uid
                AND tc.activity_uid = ds.activity_uid
                AND tc.template_uid = ds.template_uid
                AND tc.value_ref_type = 'Team'
                AND tc.value_ref_uid = ds.team_uid
          )
    ) AS observed_self_selected_submissions
FROM self_selectable_store ss
ORDER BY ss.assigned_team_code;

\echo '1h) Assignment-level versus Team-level product-plan property authority'
WITH product_key(product_key) AS (
    VALUES
        ('MRDT25'),
        ('DRDT10'),
        ('ACT20'),
        ('ACT40'),
        ('ACT60'),
        ('ACT80'),
        ('ARTINJ'),
        ('PMQ15MGTape10Tablets')
), property_value AS (
    SELECT
        b.assignment_uid,
        b.current_bundle_context,
        pk.product_key,
        NULLIF(ass.properties_map, '')::jsonb ->> pk.product_key
            AS assignment_value,
        NULLIF(team.properties_map, '')::jsonb ->> pk.product_key
            AS team_value
    FROM amdd004a_amdd_assignment_bundle b
    JOIN public.assignment ass
        ON ass.id = b.assignment_id
    JOIN public.team team
        ON team.id = b.assigned_team_id
    CROSS JOIN product_key pk
    WHERE b.current_bundle_context IN (
        'target_only_bundle',
        'store_only_bundle',
        'target_and_store_bundle'
    )
)
SELECT
    current_bundle_context,
    count(DISTINCT assignment_uid) AS assignments,
    count(*) AS product_property_cells,
    count(*) FILTER (WHERE assignment_value IS NULL)
        AS missing_assignment_values,
    count(*) FILTER (WHERE team_value IS NULL)
        AS missing_team_values,
    count(*) FILTER (WHERE assignment_value = team_value)
        AS equal_values,
    count(*) FILTER (
        WHERE assignment_value IS DISTINCT FROM team_value
    ) AS differing_or_missing_values
FROM property_value
GROUP BY current_bundle_context
ORDER BY current_bundle_context;

\echo '2) Exact current AMDD assignment bundle patterns; no observation input'
SELECT
    current_bundle_context,
    current_eligible_templates,
    count(*) AS assignments,
    count(DISTINCT org_unit_uid) AS org_units,
    count(DISTINCT assigned_team_uid) AS teams
FROM amdd004a_amdd_assignment_bundle
WHERE current_eligible_templates IS NOT NULL
GROUP BY current_bundle_context, current_eligible_templates
ORDER BY assignments DESC, current_eligible_templates;

\echo '3) Each current AMDD template across independently retained assignment-bundle states'
SELECT
    at.template_code,
    at.template_uid,
    at.candidate_fact_family,
    count(DISTINCT at.assignment_uid) FILTER (
        WHERE b.current_bundle_context = 'target_only_bundle'
    ) AS target_only_assignments,
    count(DISTINCT at.assignment_uid) FILTER (
        WHERE b.current_bundle_context = 'store_only_bundle'
    ) AS store_only_assignments,
    count(DISTINCT at.assignment_uid) FILTER (
        WHERE b.current_bundle_context = 'target_and_store_bundle'
    ) AS target_and_store_assignments,
    count(DISTINCT at.assignment_uid) FILTER (
        WHERE b.current_bundle_context = 'middle_chain_only_bundle'
    ) AS middle_chain_only_assignments,
    count(DISTINCT at.assignment_uid) FILTER (
        WHERE b.current_bundle_context = 'stocktake_only_unresolved_bundle'
    ) AS stocktake_only_unresolved_assignments
FROM amdd004a_assignment_template at
JOIN amdd004a_amdd_assignment_bundle b
    ON b.assignment_uid = at.assignment_uid
WHERE at.activity_uid = 'JD0PHjVL1r5'
  AND at.current_form_eligible
GROUP BY at.template_code, at.template_uid, at.candidate_fact_family
ORDER BY at.template_code;

\echo '3a) Templates with current eligibility in both target-only and store-only bundles'
WITH template_context AS (
    SELECT
        at.template_code,
        at.template_uid,
        count(DISTINCT at.assignment_uid) FILTER (
            WHERE b.current_bundle_context = 'target_only_bundle'
        ) AS target_only_assignments,
        count(DISTINCT at.assignment_uid) FILTER (
            WHERE b.current_bundle_context = 'store_only_bundle'
        ) AS store_only_assignments,
        count(DISTINCT at.assignment_uid) FILTER (
            WHERE b.current_bundle_context = 'target_and_store_bundle'
        ) AS target_and_store_assignments
    FROM amdd004a_assignment_template at
    JOIN amdd004a_amdd_assignment_bundle b
        ON b.assignment_uid = at.assignment_uid
    WHERE at.activity_uid = 'JD0PHjVL1r5'
      AND at.current_form_eligible
    GROUP BY at.template_code, at.template_uid
)
SELECT *
FROM template_context
WHERE target_only_assignments > 0
  AND store_only_assignments > 0
ORDER BY template_code;

\echo '4) Shared wh_stocktake_901 holder-context evidence from companion template bundles'
WITH observation AS (
    SELECT assignment_uid, count(*) AS active_submissions
    FROM amdd004a_active_submission
    WHERE activity_uid = 'JD0PHjVL1r5'
      AND template_uid = 'QBVcGxiko2q'
    GROUP BY assignment_uid
)
SELECT
    b.current_bundle_context,
    count(*) AS current_stocktake_assignments,
    count(DISTINCT b.org_unit_uid) AS holder_org_units,
    count(DISTINCT b.assigned_team_uid) AS assigned_teams,
    COALESCE(sum(o.active_submissions), 0) AS active_submissions,
    count(*) FILTER (WHERE COALESCE(o.active_submissions, 0) > 0)
        AS assignments_with_observation
FROM amdd004a_amdd_assignment_bundle b
LEFT JOIN observation o
    ON o.assignment_uid = b.assignment_uid
WHERE b.current_stocktake
GROUP BY b.current_bundle_context
ORDER BY b.current_bundle_context;

\echo '4a) Observed wh_stocktake_901 versions by configured bundle context; use does not define context'
SELECT
    b.current_bundle_context,
    s.template_version_no,
    s.template_version_uid,
    count(*) AS active_submissions,
    count(DISTINCT s.assignment_uid) AS assignments
FROM amdd004a_active_submission s
JOIN amdd004a_amdd_assignment_bundle b
    ON b.assignment_uid = s.assignment_uid
WHERE s.activity_uid = 'JD0PHjVL1r5'
  AND s.template_uid = 'QBVcGxiko2q'
GROUP BY
    b.current_bundle_context,
    s.template_version_no,
    s.template_version_uid
ORDER BY b.current_bundle_context, s.template_version_no;

\echo '5) Exact template UID reuse across activities: configuration and observed-use layers kept separate'
WITH assignment_use AS (
    SELECT
        at.activity_uid,
        at.activity_code,
        at.template_uid,
        at.template_code,
        count(DISTINCT at.assignment_uid) AS configured_assignments,
        count(DISTINCT at.assignment_uid) FILTER (
            WHERE at.current_form_eligible
        ) AS current_eligible_assignments
    FROM amdd004a_assignment_template at
    GROUP BY
        at.activity_uid,
        at.activity_code,
        at.template_uid,
        at.template_code
), submission_use AS (
    SELECT
        s.activity_uid,
        s.activity_code,
        s.template_uid,
        s.template_code,
        count(*) AS active_submissions,
        min(s.submission_created_date) AS min_submission_created_date,
        max(s.submission_created_date) AS max_submission_created_date
    FROM amdd004a_active_submission s
    GROUP BY
        s.activity_uid,
        s.activity_code,
        s.template_uid,
        s.template_code
)
SELECT
    COALESCE(au.template_code, su.template_code) AS template_code,
    COALESCE(au.template_uid, su.template_uid) AS template_uid,
    COALESCE(au.activity_code, su.activity_code) AS activity_code,
    COALESCE(au.activity_uid, su.activity_uid) AS activity_uid,
    COALESCE(au.configured_assignments, 0) AS configured_assignments,
    COALESCE(au.current_eligible_assignments, 0)
        AS current_eligible_assignments,
    COALESCE(su.active_submissions, 0) AS active_submissions,
    su.min_submission_created_date,
    su.max_submission_created_date
FROM assignment_use au
FULL JOIN submission_use su
    ON su.activity_uid = au.activity_uid
   AND su.template_uid = au.template_uid
ORDER BY template_code, activity_code;

\echo '6) Canonical structural fact-shape signals for AMDD and routine comparison'
WITH element AS (
    SELECT
        scope.template_uid,
        scope.expected_template_code AS template_code,
        scope.candidate_fact_family,
        ce.id AS canonical_element_id,
        ce.safe_name,
        ce.data_type,
        ce.semantic_type,
        ce.parent_repeat_id,
        ce.option_set_uid
    FROM amdd004a_template_scope scope
    JOIN public.canonical_element ce
        ON ce.template_uid = scope.template_uid
)
SELECT
    template_code,
    template_uid,
    candidate_fact_family,
    count(DISTINCT canonical_element_id) AS canonical_elements,
    count(DISTINCT parent_repeat_id) FILTER (
        WHERE parent_repeat_id IS NOT NULL
    ) AS repeat_parents,
    bool_or(safe_name IN ('wh_category', 'wh_category_hf'))
        AS has_product_field,
    bool_or(safe_name = 'wh_quantity') AS has_quantity_field,
    bool_or(safe_name = 'dateonly') AS has_date_or_period_field,
    bool_or(safe_name = 'wh_uom') AS has_uom_field,
    bool_or(semantic_type = 'Team') AS has_selected_team_field,
    string_agg(DISTINCT option_set_uid, ', ' ORDER BY option_set_uid)
        FILTER (
            WHERE safe_name IN ('wh_category', 'wh_category_hf', 'wh_uom')
        ) AS product_and_uom_option_sets
FROM element
GROUP BY template_code, template_uid, candidate_fact_family
ORDER BY template_code;

\echo '6a) Product and quantity fields occupy one compatible repeating detail grain'
WITH detail_field AS (
    SELECT
        scope.expected_template_code AS template_code,
        scope.template_uid,
        max(ce.parent_repeat_id) FILTER (
            WHERE ce.safe_name IN ('wh_category', 'wh_category_hf')
        ) AS product_repeat_parent,
        max(ce.parent_repeat_id) FILTER (
            WHERE ce.safe_name = 'wh_quantity'
        ) AS quantity_repeat_parent
    FROM amdd004a_template_scope scope
    JOIN public.canonical_element ce
        ON ce.template_uid = scope.template_uid
    GROUP BY scope.expected_template_code, scope.template_uid
)
SELECT
    template_code,
    template_uid,
    product_repeat_parent,
    quantity_repeat_parent,
    product_repeat_parent IS NOT NULL
        AND product_repeat_parent = quantity_repeat_parent
        AS product_quantity_same_repeat_grain
FROM detail_field
ORDER BY template_code;

\echo '6b) Pairwise structural overlap does not establish equal semantics'
WITH pair(
    comparison,
    template_a_uid,
    template_b_uid
) AS (
    VALUES
        ('same exact hf_receipt_902 reused by AMDD and routine',
         'z0xxGWenaov', 'z0xxGWenaov'),
        ('AMDD wh_stocktake_901 vs current routine wh_stocktake_hf_901',
         'QBVcGxiko2q', 'eKCIxhng48k'),
        ('AMDD wh_team_receipt_902 vs routine/AMDD hf_receipt_902',
         'KyX2QVNHAy5', 'z0xxGWenaov'),
        ('AMDD wh_team_returns_904 vs AMDD hf_return_904',
         'PBPpagrcHRm', 'm47cGQCkrKC'),
        ('disbursement_invoice_903 vs hf_receipt_902',
         'TL8aYAW2SkP', 'z0xxGWenaov')
), element AS (
    SELECT template_uid, safe_name
    FROM public.canonical_element
    WHERE template_uid IN (
        SELECT template_a_uid FROM pair
        UNION
        SELECT template_b_uid FROM pair
    )
), field_count AS (
    SELECT template_uid, count(DISTINCT safe_name) AS field_count
    FROM element
    GROUP BY template_uid
)
SELECT
    p.comparison,
    dta.code AS template_a_code,
    p.template_a_uid,
    dtb.code AS template_b_code,
    p.template_b_uid,
    (p.template_a_uid = p.template_b_uid) AS exact_same_template_uid,
    fca.field_count AS template_a_fields,
    fcb.field_count AS template_b_fields,
    count(DISTINCT ea.safe_name) FILTER (
        WHERE eb.safe_name IS NOT NULL
    ) AS common_safe_names,
    string_agg(DISTINCT ea.safe_name, ', ' ORDER BY ea.safe_name)
        FILTER (WHERE eb.safe_name IS NOT NULL) AS common_field_names
FROM pair p
JOIN public.data_template dta
    ON dta.uid = p.template_a_uid
JOIN public.data_template dtb
    ON dtb.uid = p.template_b_uid
JOIN field_count fca
    ON fca.template_uid = p.template_a_uid
JOIN field_count fcb
    ON fcb.template_uid = p.template_b_uid
LEFT JOIN element ea
    ON ea.template_uid = p.template_a_uid
LEFT JOIN element eb
    ON eb.template_uid = p.template_b_uid
   AND eb.safe_name = ea.safe_name
GROUP BY
    p.comparison,
    dta.code,
    p.template_a_uid,
    dtb.code,
    p.template_b_uid,
    fca.field_count,
    fcb.field_count
ORDER BY p.comparison;

\echo '7) Stop-condition and evidence-level checks'
WITH referenced_store AS (
    SELECT DISTINCT candidate_store_org_unit_uid AS store_org_unit_uid
    FROM amdd004a_current_target_assignment
    WHERE candidate_store_org_unit_uid IS NOT NULL
), template_context AS (
    SELECT
        at.template_code,
        count(DISTINCT at.assignment_uid) FILTER (
            WHERE b.current_bundle_context = 'target_only_bundle'
        ) AS target_only_assignments,
        count(DISTINCT at.assignment_uid) FILTER (
            WHERE b.current_bundle_context = 'store_only_bundle'
        ) AS store_only_assignments
    FROM amdd004a_assignment_template at
    JOIN amdd004a_amdd_assignment_bundle b
        ON b.assignment_uid = at.assignment_uid
    WHERE at.activity_uid = 'JD0PHjVL1r5'
      AND at.current_form_eligible
    GROUP BY at.template_code
), checks AS (
    SELECT
        'current_candidate_store_uid_unresolved'::text AS check_name,
        count(*) AS issue_count
    FROM referenced_store rs
    LEFT JOIN public.org_unit ou
        ON ou.uid = rs.store_org_unit_uid
    WHERE ou.uid IS NULL

    UNION ALL

    SELECT
        'current_referenced_store_without_store_work_context',
        count(*)
    FROM referenced_store rs
    WHERE NOT EXISTS (
        SELECT 1
        FROM amdd004a_current_store_assignment sa
        WHERE COALESCE(
                sa.candidate_store_org_unit_uid,
                sa.org_unit_uid
              ) = rs.store_org_unit_uid
    )

    UNION ALL

    SELECT
        'current_stocktake_without_target_or_store_bundle',
        count(*)
    FROM amdd004a_amdd_assignment_bundle
    WHERE current_stocktake
      AND NOT current_target_signature
      AND NOT current_store_signature

    UNION ALL

    SELECT
        'non_stocktake_template_spans_target_only_and_store_only_bundles',
        count(*)
    FROM template_context
    WHERE template_code <> 'wh_stocktake_901'
      AND target_only_assignments > 0
      AND store_only_assignments > 0

    UNION ALL

    SELECT
        'wh_stocktake_missing_either_target_only_or_store_only_evidence',
        count(*)
    FROM template_context
    WHERE template_code = 'wh_stocktake_901'
      AND (target_only_assignments = 0 OR store_only_assignments = 0)

    UNION ALL

    SELECT
        'assignment_team_candidate_store_uid_conflict',
        count(*)
    FROM amdd004a_current_target_assignment
    WHERE candidate_store_uid_source_status =
          'assignment_team_store_uid_conflict'

    UNION ALL

    SELECT
        'explicit_store_manifest_context_duplicate',
        count(*)
    FROM (
        SELECT
            NULLIF(ass.properties_map, '')::jsonb ->> 'wh_org_unit_uid'
                AS store_uid,
            b.assigned_team_id
        FROM amdd004a_amdd_assignment_bundle b
        JOIN public.assignment ass
            ON ass.id = b.assignment_id
        WHERE b.current_store_signature
          AND NULLIF(ass.properties_map, '')::jsonb ->> 'party_type' = 'wh'
        GROUP BY
            NULLIF(ass.properties_map, '')::jsonb ->> 'wh_org_unit_uid',
            b.assigned_team_id
        HAVING count(*) > 1
    ) duplicate_store_context

    UNION ALL

    SELECT
        'cross_lane_assignment_has_explicit_party_manifest',
        count(*)
    FROM amdd004a_amdd_assignment_bundle b
    JOIN public.assignment ass
        ON ass.id = b.assignment_id
    WHERE b.current_bundle_context = 'target_and_store_bundle'
      AND NULLIF(ass.properties_map, '')::jsonb ->> 'party_type'
          IS NOT NULL
)
SELECT
    check_name,
    issue_count,
    CASE WHEN issue_count = 0 THEN 'pass' ELSE 'review' END AS status
FROM checks
ORDER BY check_name;

ROLLBACK;
