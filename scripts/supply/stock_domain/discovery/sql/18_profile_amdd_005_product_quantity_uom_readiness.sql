-- AMDD-005: observed product identity, recorded quantity, and UOM readiness.
--
-- Owned inputs:
-- - AMDD-003 exact activity/template source scope;
-- - AMDD-004 eligibility-bundle holder contexts;
-- - active source submissions, detail events, and canonical values; and
-- - the current product/unit bridge as comparison evidence.
--
-- Owned outputs:
-- - exact source product/quantity/UOM fields and option metadata;
-- - source-preserving observed detail at submission + repeat-event grain;
-- - product/unit bridge coverage and unresolved combinations; and
-- - structural product/category compatibility with the routine handoff.
--
-- All work tables are session-local and the transaction ends with ROLLBACK.

\pset null 'NULL'
\pset pager off
\timing on

BEGIN TRANSACTION ISOLATION LEVEL REPEATABLE READ;

CREATE TEMP TABLE amdd005_template_scope (
    activity_uid text NOT NULL,
    template_uid text NOT NULL,
    expected_template_code text NOT NULL,
    source_role text NOT NULL,
    source_quantity_context text NOT NULL,
    PRIMARY KEY (activity_uid, template_uid)
);

INSERT INTO amdd005_template_scope VALUES
    ('JD0PHjVL1r5', 'z0xxGWenaov', 'hf_receipt_902',
        'target_holder_receipt', 'movement_quantity'),
    ('JD0PHjVL1r5', 'm47cGQCkrKC', 'hf_return_904',
        'target_holder_damaged_expired_removal', 'movement_quantity'),
    ('JD0PHjVL1r5', 'QBVcGxiko2q', 'wh_stocktake_901',
        'mixed_holder_stock_observation', 'stocktake_balance'),
    ('JD0PHjVL1r5', 'KyX2QVNHAy5', 'wh_team_receipt_902',
        'store_team_receipt_candidate', 'movement_quantity'),
    ('JD0PHjVL1r5', 'PBPpagrcHRm', 'wh_team_returns_904',
        'store_team_return_candidate', 'movement_quantity'),
    ('JD0PHjVL1r5', 'TL8aYAW2SkP', 'disbursement_invoice_903',
        'middle_chain_invoice_candidate', 'movement_quantity'),
    ('JD0PHjVL1r5', 'c8cIacTgINs', 'inbound_receipt_902',
        'middle_chain_inbound_candidate', 'movement_quantity'),
    ('JD0PHjVL1r5', 'liQui5RJ2Lh', 'stock_transfer_905',
        'middle_chain_transfer_candidate', 'movement_quantity');

CREATE TEMP TABLE amdd005_assignment_template AS
WITH assignment_form AS (
    SELECT
        act.uid AS activity_uid,
        ass.id AS assignment_id,
        ass.uid AS assignment_uid,
        ass.org_unit_id,
        ou.uid AS org_unit_uid,
        ou.code AS org_unit_code,
        ou.name AS org_unit_name,
        team.id AS assigned_team_id,
        team.uid AS assigned_team_uid,
        team.code AS assigned_team_code,
        team.name AS assigned_team_name,
        COALESCE(ass.deleted, false) AS assignment_deleted,
        ass.deleted_at AS assignment_deleted_at,
        COALESCE(team.disabled, false) AS assigned_team_disabled,
        team.form_permissions,
        f.template_uid,
        ts.expected_template_code AS template_code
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
    JOIN amdd005_template_scope ts
        ON ts.activity_uid = act.uid
       AND ts.template_uid = f.template_uid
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
                    fp.form_permission -> 'permissions', '[]'::jsonb
                  ) ? 'ADD_SUBMISSIONS'
        ) AS assigned_team_can_add
    FROM assignment_form af
)
SELECT
    p.*,
    NOT p.assignment_deleted
      AND p.assignment_deleted_at IS NULL
      AND NOT p.assigned_team_disabled
      AND p.assigned_team_can_add AS current_form_eligible
FROM permission p;

CREATE INDEX amdd005_assignment_template_assignment_idx
    ON amdd005_assignment_template (assignment_uid, template_uid);

CREATE TEMP TABLE amdd005_assignment_context AS
WITH bundle AS (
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
        bool_or(current_form_eligible AND template_code = 'hf_receipt_902')
            AS current_hf_receipt,
        bool_or(current_form_eligible AND template_code = 'hf_return_904')
            AS current_hf_return,
        bool_or(current_form_eligible AND template_code = 'wh_stocktake_901')
            AS current_stocktake,
        bool_or(
            current_form_eligible AND template_code = 'wh_team_receipt_902'
        ) AS current_wh_team_receipt,
        bool_or(
            current_form_eligible AND template_code = 'wh_team_returns_904'
        ) AS current_wh_team_return,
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
    FROM amdd005_assignment_template
    GROUP BY
        activity_uid, assignment_id, assignment_uid,
        org_unit_id, org_unit_uid, org_unit_code, org_unit_name,
        assigned_team_id, assigned_team_uid, assigned_team_code,
        assigned_team_name
), classified AS (
    SELECT
        b.*,
        (b.current_hf_receipt OR b.current_hf_return)
            AS current_target_signature,
        (b.current_wh_team_receipt OR b.current_wh_team_return)
            AS current_store_signature
    FROM bundle b
)
SELECT
    c.*,
    CASE
        WHEN c.current_target_signature AND c.current_store_signature
            THEN 'target_and_store_bundle'
        WHEN c.current_target_signature THEN 'target_only_bundle'
        WHEN c.current_store_signature THEN 'store_only_bundle'
        WHEN c.current_middle_chain THEN 'middle_chain_only_bundle'
        WHEN c.current_stocktake THEN 'stocktake_only_unresolved_bundle'
        ELSE 'no_current_scoped_eligibility'
    END AS current_holder_context,
    CASE
        WHEN c.current_target_signature AND NOT c.current_store_signature
            THEN c.org_unit_uid
        WHEN c.current_store_signature AND NOT c.current_target_signature
            THEN c.org_unit_uid
    END AS current_holder_org_unit_uid
FROM classified c;

CREATE UNIQUE INDEX amdd005_assignment_context_uid_idx
    ON amdd005_assignment_context (assignment_uid);

CREATE TEMP TABLE amdd005_field_role AS
SELECT
    ts.template_uid,
    ts.expected_template_code AS template_code,
    ts.source_role,
    ts.source_quantity_context,
    ce.id AS canonical_element_id,
    ce.safe_name,
    ce.canonical_path,
    ce.display_label,
    ce.data_type,
    ce.semantic_type,
    ce.parent_repeat_id,
    ce.option_set_id,
    ce.option_set_uid,
    CASE
        WHEN ce.safe_name IN ('wh_category', 'wh_category_hf') THEN 'product'
        WHEN ce.safe_name = 'wh_quantity' THEN 'quantity'
        WHEN ce.safe_name = 'wh_uom' THEN 'uom'
    END AS field_role
FROM amdd005_template_scope ts
JOIN public.canonical_element ce
    ON ce.template_uid = ts.template_uid
WHERE ce.safe_name IN (
    'wh_category', 'wh_category_hf', 'wh_quantity', 'wh_uom'
);

CREATE INDEX amdd005_field_role_idx
    ON amdd005_field_role (template_uid, canonical_element_id);

-- Canonical elements retain fields seen in older template versions.  Keep that
-- historical source inventory, but resolve the form shape declared by the
-- exact version stamped on each submission independently.
CREATE TEMP TABLE amdd005_version_field AS
SELECT
    ts.template_uid,
    ts.expected_template_code AS template_code,
    v.uid AS template_version_uid,
    v.version_number AS template_version_no,
    field.value ->> 'id' AS source_field_id,
    field.value ->> 'code' AS safe_name,
    field.value ->> 'path' AS source_path,
    field.value -> 'label' AS display_label,
    field.value ->> 'type' AS data_type,
    field.value ->> 'parent' AS parent_repeat,
    field.value ->> 'optionSet' AS option_set_uid,
    CASE
        WHEN field.value ->> 'code' IN (
            'wh_category', 'wh_category_hf'
        ) THEN 'product'
        WHEN field.value ->> 'code' = 'wh_quantity' THEN 'quantity'
        WHEN field.value ->> 'code' = 'wh_uom' THEN 'uom'
    END AS field_role
FROM amdd005_template_scope ts
JOIN public.data_template_version v
    ON v.template_uid = ts.template_uid
CROSS JOIN LATERAL jsonb_array_elements(
    COALESCE(NULLIF(v.fields, '')::jsonb, '[]'::jsonb)
) AS field(value)
WHERE field.value ->> 'code' IN (
    'wh_category', 'wh_category_hf', 'wh_quantity', 'wh_uom'
);

CREATE INDEX amdd005_version_field_idx
    ON amdd005_version_field (template_version_uid, field_role);

CREATE TEMP TABLE amdd005_active_submission AS
SELECT
    'datarun_public'::text AS source_system,
    ds.activity_uid,
    act.code AS activity_code,
    ds.template_uid,
    dt.code AS template_code,
    ts.source_role,
    ts.source_quantity_context,
    ds.template_version_uid,
    ds.template_version_no,
    EXISTS (
        SELECT 1
        FROM amdd005_version_field vf
        WHERE vf.template_version_uid = ds.template_version_uid
          AND vf.field_role = 'uom'
    ) AS version_has_uom_field,
    (
        SELECT max(vf.option_set_uid)
        FROM amdd005_version_field vf
        WHERE vf.template_version_uid = ds.template_version_uid
          AND vf.field_role = 'product'
    ) AS version_product_option_set_uid,
    ds.uid AS submission_uid,
    ds.assignment_uid,
    ds.team_uid AS submitting_team_uid,
    ds.org_unit_uid AS submitted_org_unit_uid,
    ds.status AS submission_status,
    ds.created_date AS submission_created_date,
    ds.last_modified_date AS submission_last_modified_date,
    COALESCE(ac.current_holder_context, 'assignment_not_resolved')
        AS current_holder_context,
    ac.current_holder_org_unit_uid,
    ac.assigned_team_uid,
    COALESCE(at.current_form_eligible, false) AS current_form_eligible,
    CASE
        WHEN ac.assignment_uid IS NULL THEN 'assignment_not_resolved'
        WHEN COALESCE(at.current_form_eligible, false)
            THEN 'current_configuration_aligned'
        ELSE 'historical_or_current_configuration_misaligned'
    END AS configuration_alignment_status
FROM public.data_submission ds
JOIN amdd005_template_scope ts
    ON ts.activity_uid = ds.activity_uid
   AND ts.template_uid = ds.template_uid
JOIN public.activity act
    ON act.uid = ds.activity_uid
JOIN public.data_template dt
    ON dt.uid = ds.template_uid
LEFT JOIN amdd005_assignment_context ac
    ON ac.assignment_uid = ds.assignment_uid
LEFT JOIN amdd005_assignment_template at
    ON at.assignment_uid = ds.assignment_uid
   AND at.template_uid = ds.template_uid
WHERE NOT COALESCE(ds.deleted, false)
  AND ds.deleted_at IS NULL;

CREATE UNIQUE INDEX amdd005_active_submission_uid_idx
    ON amdd005_active_submission (submission_uid);

CREATE TEMP TABLE amdd005_active_detail_event AS
SELECT
    s.*,
    e.event_id,
    e.parent_event_id,
    e.event_type
FROM amdd005_active_submission s
JOIN public.events e
    ON e.submission_uid = s.submission_uid
   AND e.activity_uid = s.activity_uid
   AND e.template_uid = s.template_uid
   AND e.deleted_at IS NULL
WHERE e.parent_event_id IS NOT NULL;

CREATE UNIQUE INDEX amdd005_active_detail_event_idx
    ON amdd005_active_detail_event (event_id);

CREATE TEMP TABLE amdd005_ranked_value AS
SELECT
    de.submission_uid,
    de.event_id,
    fr.field_role,
    fr.canonical_element_id,
    fr.canonical_path,
    fr.safe_name,
    tc.tall_id,
    tc.value_text,
    tc.value_number,
    tc.value_ref_type,
    tc.value_ref_uid,
    ov.code AS option_code,
    ov.name AS option_name,
    row_number() OVER (
        PARTITION BY de.submission_uid, de.event_id, fr.field_role
        ORDER BY tc.tall_id DESC
    ) AS value_rank,
    count(*) OVER (
        PARTITION BY de.submission_uid, de.event_id, fr.field_role
    ) AS source_value_count
FROM amdd005_active_detail_event de
JOIN amdd005_field_role fr
    ON fr.template_uid = de.template_uid
JOIN public.tall_canonical tc
    ON tc.submission_uid = de.submission_uid
   AND tc.activity_uid = de.activity_uid
   AND tc.template_uid = de.template_uid
   AND tc.instance_key = de.event_id
   AND tc.canonical_element_id = fr.canonical_element_id
LEFT JOIN public.option_value ov
    ON tc.value_ref_type = 'Option'
   AND ov.uid = tc.value_ref_uid;

CREATE INDEX amdd005_ranked_value_event_idx
    ON amdd005_ranked_value (event_id, field_role, value_rank);

CREATE TEMP TABLE amdd005_observed_detail AS
WITH pivoted AS (
    SELECT
        de.*,
        max(rv.tall_id) FILTER (
            WHERE rv.field_role = 'product' AND rv.value_rank = 1
        ) AS product_tall_id,
        max(rv.canonical_element_id) FILTER (
            WHERE rv.field_role = 'product' AND rv.value_rank = 1
        ) AS product_canonical_element_id,
        max(rv.value_text) FILTER (
            WHERE rv.field_role = 'product' AND rv.value_rank = 1
        ) AS product_value_text,
        max(rv.value_ref_uid) FILTER (
            WHERE rv.field_role = 'product' AND rv.value_rank = 1
        ) AS product_ref_uid,
        max(rv.option_code) FILTER (
            WHERE rv.field_role = 'product' AND rv.value_rank = 1
        ) AS product_option_code,
        max(rv.option_name) FILTER (
            WHERE rv.field_role = 'product' AND rv.value_rank = 1
        ) AS product_option_name,
        max(rv.source_value_count) FILTER (
            WHERE rv.field_role = 'product' AND rv.value_rank = 1
        ) AS product_source_value_count,
        max(rv.tall_id) FILTER (
            WHERE rv.field_role = 'quantity' AND rv.value_rank = 1
        ) AS quantity_tall_id,
        max(rv.canonical_element_id) FILTER (
            WHERE rv.field_role = 'quantity' AND rv.value_rank = 1
        ) AS quantity_canonical_element_id,
        max(rv.value_text) FILTER (
            WHERE rv.field_role = 'quantity' AND rv.value_rank = 1
        ) AS quantity_value_text,
        max(rv.value_number) FILTER (
            WHERE rv.field_role = 'quantity' AND rv.value_rank = 1
        ) AS quantity_value_number,
        max(rv.source_value_count) FILTER (
            WHERE rv.field_role = 'quantity' AND rv.value_rank = 1
        ) AS quantity_source_value_count,
        max(rv.tall_id) FILTER (
            WHERE rv.field_role = 'uom' AND rv.value_rank = 1
        ) AS uom_tall_id,
        max(rv.canonical_element_id) FILTER (
            WHERE rv.field_role = 'uom' AND rv.value_rank = 1
        ) AS uom_canonical_element_id,
        max(rv.value_text) FILTER (
            WHERE rv.field_role = 'uom' AND rv.value_rank = 1
        ) AS uom_value_text,
        max(rv.value_ref_uid) FILTER (
            WHERE rv.field_role = 'uom' AND rv.value_rank = 1
        ) AS uom_ref_uid,
        max(rv.option_code) FILTER (
            WHERE rv.field_role = 'uom' AND rv.value_rank = 1
        ) AS uom_option_code,
        max(rv.option_name) FILTER (
            WHERE rv.field_role = 'uom' AND rv.value_rank = 1
        ) AS uom_option_name,
        max(rv.source_value_count) FILTER (
            WHERE rv.field_role = 'uom' AND rv.value_rank = 1
        ) AS uom_source_value_count
    FROM amdd005_active_detail_event de
    LEFT JOIN amdd005_ranked_value rv
        ON rv.submission_uid = de.submission_uid
       AND rv.event_id = de.event_id
    GROUP BY
        de.source_system, de.activity_uid, de.activity_code,
        de.template_uid, de.template_code, de.source_role,
        de.source_quantity_context, de.template_version_uid,
        de.template_version_no, de.version_has_uom_field,
        de.version_product_option_set_uid,
        de.submission_uid, de.assignment_uid,
        de.submitting_team_uid, de.submitted_org_unit_uid,
        de.submission_status, de.submission_created_date,
        de.submission_last_modified_date, de.current_holder_context,
        de.current_holder_org_unit_uid, de.assigned_team_uid,
        de.current_form_eligible, de.configuration_alignment_status,
        de.event_id, de.parent_event_id, de.event_type
), parsed AS (
    SELECT
        p.*,
        COALESCE(
            NULLIF(p.product_value_text, ''),
            p.product_option_code,
            p.product_ref_uid
        ) AS source_category_value,
        COALESCE(
            NULLIF(p.uom_value_text, ''),
            p.uom_option_code,
            p.uom_ref_uid
        ) AS source_uom_value,
        CASE
            WHEN p.quantity_value_number IS NOT NULL
                THEN p.quantity_value_number
            WHEN p.quantity_value_text ~ '^-?[0-9]+(\.[0-9]+)?$'
                THEN p.quantity_value_text::numeric
        END AS quantity_raw
    FROM pivoted p
)
SELECT
    p.*,
    b.product_key AS current_bridge_product_key,
    b.product_family AS current_bridge_product_family,
    b.submitted_unit_key AS current_bridge_submitted_unit_key,
    b.base_unit_key AS current_bridge_base_unit_key,
    b.base_unit_multiplier AS current_bridge_base_unit_multiplier,
    b.rule_status AS current_bridge_rule_status,
    CASE
        WHEN p.source_category_value IS NULL THEN 'missing_product_value'
        WHEN b.source_category_value IS NULL THEN 'current_bridge_gap'
        ELSE 'current_bridge_row_present'
    END AS product_bridge_status,
    CASE
        WHEN p.quantity_tall_id IS NULL THEN 'missing_quantity_value'
        WHEN p.quantity_raw IS NULL THEN 'unparseable_quantity_value'
        ELSE 'raw_quantity_present'
    END AS raw_quantity_status,
    CASE
        WHEN p.source_uom_value IS NOT NULL
         AND NOT p.version_has_uom_field
            THEN 'recorded_uom_not_in_declared_version_shape'
        WHEN NOT p.version_has_uom_field
            THEN 'declared_version_has_no_uom_field'
        WHEN p.source_uom_value IS NULL THEN 'no_recorded_uom_value'
        ELSE 'recorded_uom_value_present'
    END AS source_uom_status,
    CASE
        WHEN p.version_product_option_set_uid IS NULL
            THEN 'declared_version_product_option_set_missing'
        WHEN EXISTS (
            SELECT 1
            FROM public.option_set os
            JOIN public.option_value ov
                ON ov.option_set_id = os.id
            WHERE os.uid = p.version_product_option_set_uid
              AND (
                    ov.uid = p.product_ref_uid
                 OR ov.code = p.source_category_value
                  )
              AND ov.deleted_at IS NULL
        ) THEN 'product_in_current_declared_option_set'
        ELSE 'product_not_in_current_declared_option_set'
    END AS product_option_membership_status,
    CASE
        WHEN p.source_category_value IS NULL
            THEN 'source_detail_incomplete'
        WHEN p.quantity_tall_id IS NULL OR p.quantity_raw IS NULL
            THEN 'source_detail_incomplete'
        WHEN COALESCE(p.product_source_value_count, 0) > 1
          OR COALESCE(p.quantity_source_value_count, 0) > 1
          OR COALESCE(p.uom_source_value_count, 0) > 1
            THEN 'multiple_source_values_review'
        WHEN p.source_uom_value IS NOT NULL
         AND NOT p.version_has_uom_field
            THEN 'source_version_shape_review'
        WHEN p.version_product_option_set_uid IS NOT NULL
         AND NOT EXISTS (
            SELECT 1
            FROM public.option_set os
            JOIN public.option_value ov
                ON ov.option_set_id = os.id
            WHERE os.uid = p.version_product_option_set_uid
              AND (
                    ov.uid = p.product_ref_uid
                 OR ov.code = p.source_category_value
                  )
              AND ov.deleted_at IS NULL
        ) THEN 'source_option_membership_review'
        WHEN b.source_category_value IS NULL
            THEN 'current_bridge_gap'
        WHEN p.source_uom_value IS NOT NULL
            THEN 'bridge_present_recorded_uom_requires_comparison'
        WHEN p.version_has_uom_field
            THEN 'bridge_present_without_recorded_uom'
        ELSE 'bridge_present_declared_version_without_uom_field'
    END AS product_uom_readiness_status
FROM parsed p
LEFT JOIN supply_work.supply_product_unit_bridge b
    ON b.source_system = p.source_system
   AND b.source_category_value = p.source_category_value
   AND b.source_quantity_context = p.source_quantity_context;

CREATE UNIQUE INDEX amdd005_observed_detail_event_idx
    ON amdd005_observed_detail (event_id);

CREATE TEMP TABLE amdd005_routine_scope (
    domain_role text NOT NULL,
    activity_uid text NOT NULL,
    template_uid text NOT NULL,
    category_field text NOT NULL,
    source_quantity_context text NOT NULL,
    PRIMARY KEY (activity_uid, template_uid)
);

INSERT INTO amdd005_routine_scope VALUES
    ('routine_receipt', 'OKP7MWeEEZe', 'z0xxGWenaov',
        'wh_category', 'movement_quantity'),
    ('routine_stocktake', 'c1bnCUk9Ywi', 'eKCIxhng48k',
        'wh_category_hf', 'stocktake_balance');

CREATE TEMP TABLE amdd005_routine_category AS
SELECT
    rs.domain_role,
    rs.source_quantity_context,
    COALESCE(ov.code, tc.value_text, tc.value_ref_uid)
        AS source_category_value,
    count(*) AS source_rows,
    count(DISTINCT ds.uid) AS submissions
FROM amdd005_routine_scope rs
JOIN public.data_submission ds
    ON ds.activity_uid = rs.activity_uid
   AND ds.template_uid = rs.template_uid
   AND NOT COALESCE(ds.deleted, false)
   AND ds.deleted_at IS NULL
JOIN public.tall_canonical tc
    ON tc.submission_uid = ds.uid
   AND tc.activity_uid = ds.activity_uid
   AND tc.template_uid = ds.template_uid
JOIN public.canonical_element ce
    ON ce.id = tc.canonical_element_id
   AND ce.template_uid = tc.template_uid
   AND ce.safe_name = rs.category_field
LEFT JOIN public.option_value ov
    ON tc.value_ref_type = 'Option'
   AND ov.uid = tc.value_ref_uid
GROUP BY
    rs.domain_role,
    rs.source_quantity_context,
    COALESCE(ov.code, tc.value_text, tc.value_ref_uid);

\echo 'AMDD005-00 local mirror identity and source watermark'
SELECT
    current_database() AS database_name,
    current_user AS database_user,
    current_setting('TimeZone') AS session_timezone,
    now() AS profile_transaction_time,
    min(ds.created_date) AS scoped_submission_created_min,
    max(ds.created_date) AS scoped_submission_created_max,
    min(ds.last_modified_date) AS scoped_submission_modified_min,
    max(ds.last_modified_date) AS scoped_submission_modified_max
FROM public.data_submission ds
JOIN amdd005_template_scope ts
    ON ts.activity_uid = ds.activity_uid
   AND ts.template_uid = ds.template_uid;

\echo 'AMDD005-01 canonical all-version product/quantity/UOM field inventory'
SELECT
    ts.expected_template_code AS template_code,
    ts.template_uid,
    dt.code AS actual_template_code,
    fr.field_role,
    fr.canonical_element_id,
    fr.safe_name,
    fr.canonical_path,
    fr.display_label,
    fr.data_type,
    fr.semantic_type,
    fr.parent_repeat_id,
    os.uid AS option_set_uid,
    os.code AS option_set_code,
    count(ov.id) FILTER (WHERE ov.deleted_at IS NULL) AS active_option_values
FROM amdd005_template_scope ts
JOIN public.data_template dt
    ON dt.uid = ts.template_uid
LEFT JOIN amdd005_field_role fr
    ON fr.template_uid = ts.template_uid
LEFT JOIN public.option_set os
    ON os.id = fr.option_set_id
LEFT JOIN public.option_value ov
    ON ov.option_set_id = os.id
GROUP BY
    ts.expected_template_code, ts.template_uid, dt.code,
    fr.field_role, fr.canonical_element_id, fr.safe_name,
    fr.canonical_path, fr.display_label, fr.data_type,
    fr.semantic_type, fr.parent_repeat_id, os.uid, os.code
ORDER BY template_code, fr.field_role;

\echo 'AMDD005-01A exact version-declared source fields'
SELECT
    vf.template_code,
    vf.template_uid,
    vf.template_version_no,
    vf.template_version_uid,
    vf.field_role,
    vf.source_field_id,
    vf.safe_name,
    vf.source_path,
    vf.display_label,
    vf.data_type,
    vf.parent_repeat,
    vf.option_set_uid
FROM amdd005_version_field vf
WHERE EXISTS (
    SELECT 1
    FROM amdd005_active_submission s
    WHERE s.template_version_uid = vf.template_version_uid
)
ORDER BY
    vf.template_code, vf.template_version_no, vf.field_role,
    vf.source_field_id;

\echo 'AMDD005-01B source option values for product and UOM fields'
SELECT
    fr.field_role,
    os.uid AS option_set_uid,
    os.code AS option_set_code,
    array_agg(DISTINCT fr.template_code ORDER BY fr.template_code)
        AS templates_using_option_set,
    ov.uid AS option_uid,
    ov.code AS option_code,
    ov.name AS option_name,
    ov.sort_order
FROM amdd005_field_role fr
JOIN public.option_set os
    ON os.id = fr.option_set_id
JOIN public.option_value ov
    ON ov.option_set_id = os.id
   AND ov.deleted_at IS NULL
WHERE fr.field_role IN ('product', 'uom')
GROUP BY
    fr.field_role, os.uid, os.code,
    ov.uid, ov.code, ov.name, ov.sort_order
ORDER BY fr.field_role, os.uid, ov.sort_order, ov.code;

\echo 'AMDD005-02 template-version and holder-context submission coverage'
SELECT
    template_code,
    template_uid,
    template_version_no,
    template_version_uid,
    current_holder_context,
    configuration_alignment_status,
    count(*) AS submissions,
    count(DISTINCT assignment_uid) AS assignments,
    min(submission_created_date) AS submission_created_min,
    max(submission_created_date) AS submission_created_max
FROM amdd005_active_submission
GROUP BY
    template_code, template_uid, template_version_no,
    template_version_uid, current_holder_context,
    configuration_alignment_status
ORDER BY template_code, template_version_no, current_holder_context;

\echo 'AMDD005-03 submission and repeat-detail coverage'
SELECT
    s.template_code,
    s.current_holder_context,
    count(DISTINCT s.submission_uid) AS submissions,
    count(DISTINCT s.submission_uid) FILTER (
        WHERE d.submission_uid IS NULL
    ) AS no_detail_submissions,
    count(DISTINCT d.event_id) AS detail_events,
    count(DISTINCT d.event_id) FILTER (
        WHERE d.product_tall_id IS NULL
    ) AS details_without_product,
    count(DISTINCT d.event_id) FILTER (
        WHERE d.quantity_tall_id IS NULL
    ) AS details_without_quantity
FROM amdd005_active_submission s
LEFT JOIN amdd005_observed_detail d
    ON d.submission_uid = s.submission_uid
GROUP BY s.template_code, s.current_holder_context
ORDER BY s.template_code, s.current_holder_context;

\echo 'AMDD005-04 observed product, quantity, and UOM readiness'
SELECT
    template_code,
    template_version_no,
    source_role,
    source_quantity_context,
    current_holder_context,
    source_category_value,
    product_option_name,
    source_uom_value,
    uom_option_name,
    product_bridge_status,
    raw_quantity_status,
    source_uom_status,
    product_option_membership_status,
    product_uom_readiness_status,
    current_bridge_product_key,
    current_bridge_submitted_unit_key,
    current_bridge_base_unit_key,
    current_bridge_base_unit_multiplier,
    count(*) AS detail_rows,
    count(DISTINCT submission_uid) AS submissions,
    count(DISTINCT assignment_uid) AS assignments,
    min(quantity_raw) AS min_quantity_raw,
    max(quantity_raw) AS max_quantity_raw,
    count(*) FILTER (WHERE quantity_raw = 0) AS zero_quantity_rows,
    count(*) FILTER (WHERE quantity_raw < 0) AS negative_quantity_rows
FROM amdd005_observed_detail
GROUP BY
    template_code, template_version_no, source_role,
    source_quantity_context, current_holder_context,
    source_category_value, product_option_name,
    source_uom_value, uom_option_name, product_bridge_status,
    raw_quantity_status, source_uom_status,
    product_option_membership_status,
    product_uom_readiness_status, current_bridge_product_key,
    current_bridge_submitted_unit_key, current_bridge_base_unit_key,
    current_bridge_base_unit_multiplier
ORDER BY
    template_code, current_holder_context, source_category_value,
    source_uom_value;

\echo 'AMDD005-05 bridge coverage totals'
SELECT
    source_quantity_context,
    product_bridge_status,
    product_uom_readiness_status,
    count(*) AS detail_rows,
    count(DISTINCT submission_uid) AS submissions,
    count(DISTINCT source_category_value) AS source_categories
FROM amdd005_observed_detail
GROUP BY
    source_quantity_context,
    product_bridge_status,
    product_uom_readiness_status
ORDER BY
    source_quantity_context,
    product_bridge_status,
    product_uom_readiness_status;

\echo 'AMDD005-06 recorded UOM combinations and current bridge comparison'
SELECT
    template_code,
    source_quantity_context,
    current_holder_context,
    source_category_value,
    source_uom_value,
    current_bridge_product_key,
    current_bridge_submitted_unit_key,
    current_bridge_base_unit_key,
    current_bridge_base_unit_multiplier,
    count(*) AS detail_rows,
    count(DISTINCT submission_uid) AS submissions
FROM amdd005_observed_detail
WHERE source_uom_value IS NOT NULL
GROUP BY
    template_code, source_quantity_context, current_holder_context,
    source_category_value, source_uom_value,
    current_bridge_product_key, current_bridge_submitted_unit_key,
    current_bridge_base_unit_key, current_bridge_base_unit_multiplier
ORDER BY
    template_code, current_holder_context,
    source_category_value, source_uom_value;

\echo 'AMDD005-07 source quantity quality by exact category/context'
SELECT
    template_code,
    source_quantity_context,
    current_holder_context,
    source_category_value,
    raw_quantity_status,
    count(*) AS detail_rows,
    min(quantity_raw) AS min_quantity_raw,
    max(quantity_raw) AS max_quantity_raw,
    sum(quantity_raw) AS quantity_raw_sum,
    count(*) FILTER (WHERE quantity_raw = 0) AS zero_quantity_rows,
    count(*) FILTER (WHERE quantity_raw < 0) AS negative_quantity_rows
FROM amdd005_observed_detail
GROUP BY
    template_code, source_quantity_context, current_holder_context,
    source_category_value, raw_quantity_status
ORDER BY template_code, current_holder_context, source_category_value;

\echo 'AMDD005-08 unresolved product/UOM combinations'
SELECT
    template_code,
    source_quantity_context,
    current_holder_context,
    source_category_value,
    source_uom_value,
    product_bridge_status,
    source_uom_status,
    product_option_membership_status,
    product_uom_readiness_status,
    count(*) AS detail_rows,
    count(DISTINCT submission_uid) AS submissions
FROM amdd005_observed_detail
WHERE product_uom_readiness_status <> 'bridge_present_without_recorded_uom'
  AND product_uom_readiness_status <>
      'bridge_present_declared_version_without_uom_field'
GROUP BY
    template_code, source_quantity_context, current_holder_context,
    source_category_value, source_uom_value, product_bridge_status,
    source_uom_status, product_option_membership_status,
    product_uom_readiness_status
ORDER BY template_code, current_holder_context, source_category_value;

\echo 'AMDD005-09 AMDD versus accepted routine source-category compatibility'
WITH amdd_category AS (
    SELECT
        source_quantity_context,
        source_category_value,
        count(*) AS detail_rows,
        count(DISTINCT submission_uid) AS submissions
    FROM amdd005_observed_detail
    WHERE source_category_value IS NOT NULL
    GROUP BY source_quantity_context, source_category_value
)
SELECT
    COALESCE(a.source_quantity_context, r.source_quantity_context)
        AS source_quantity_context,
    COALESCE(a.source_category_value, r.source_category_value)
        AS source_category_value,
    a.detail_rows AS amdd_detail_rows,
    a.submissions AS amdd_submissions,
    r.domain_role AS routine_domain_role,
    r.source_rows AS routine_source_rows,
    r.submissions AS routine_submissions,
    CASE
        WHEN a.source_category_value IS NOT NULL
         AND r.source_category_value IS NOT NULL
            THEN 'observed_in_both_domains'
        WHEN a.source_category_value IS NOT NULL THEN 'observed_in_amdd_only'
        ELSE 'observed_in_routine_only'
    END AS structural_compatibility_status
FROM amdd_category a
FULL OUTER JOIN amdd005_routine_category r
    ON r.source_quantity_context = a.source_quantity_context
   AND r.source_category_value = a.source_category_value
ORDER BY source_quantity_context, source_category_value;

\echo 'AMDD005-09B current-bridge product identity compatibility'
WITH amdd_product AS (
    SELECT
        d.source_quantity_context,
        d.current_bridge_product_key AS product_key,
        d.current_bridge_base_unit_key AS base_unit_key,
        count(*) AS detail_rows,
        count(DISTINCT d.submission_uid) AS submissions
    FROM amdd005_observed_detail d
    WHERE d.current_bridge_product_key IS NOT NULL
    GROUP BY
        d.source_quantity_context,
        d.current_bridge_product_key,
        d.current_bridge_base_unit_key
), routine_product AS (
    SELECT
        r.source_quantity_context,
        b.product_key,
        b.base_unit_key,
        sum(r.source_rows) AS source_rows,
        sum(r.submissions) AS submissions
    FROM amdd005_routine_category r
    JOIN supply_work.supply_product_unit_bridge b
        ON b.source_system = 'datarun_public'
       AND b.source_category_value = r.source_category_value
       AND b.source_quantity_context = r.source_quantity_context
    GROUP BY
        r.source_quantity_context,
        b.product_key,
        b.base_unit_key
)
SELECT
    COALESCE(a.source_quantity_context, r.source_quantity_context)
        AS source_quantity_context,
    COALESCE(a.product_key, r.product_key) AS current_bridge_product_key,
    COALESCE(a.base_unit_key, r.base_unit_key)
        AS current_bridge_base_unit_key,
    a.detail_rows AS amdd_detail_rows,
    a.submissions AS amdd_submissions,
    r.source_rows AS routine_source_rows,
    r.submissions AS routine_submissions,
    CASE
        WHEN a.product_key IS NOT NULL AND r.product_key IS NOT NULL
            THEN 'current_bridge_identity_in_both_domains'
        WHEN a.product_key IS NOT NULL
            THEN 'current_bridge_identity_in_amdd_only'
        ELSE 'current_bridge_identity_in_routine_only'
    END AS compatibility_status
FROM amdd_product a
FULL OUTER JOIN routine_product r
    ON r.source_quantity_context = a.source_quantity_context
   AND r.product_key = a.product_key
   AND r.base_unit_key = a.base_unit_key
ORDER BY source_quantity_context, current_bridge_product_key;

\echo 'AMDD005-10 bounded source-trace exceptions (maximum 100 rows)'
SELECT
    template_code,
    template_version_no,
    submission_uid,
    assignment_uid,
    event_id AS detail_event_id,
    product_tall_id,
    product_canonical_element_id,
    source_category_value,
    quantity_tall_id,
    quantity_canonical_element_id,
    quantity_value_text,
    quantity_raw,
    uom_tall_id,
    uom_canonical_element_id,
    source_uom_value,
    current_holder_context,
    configuration_alignment_status,
    product_bridge_status,
    raw_quantity_status,
    product_uom_readiness_status
FROM amdd005_observed_detail
WHERE product_uom_readiness_status IN (
    'source_detail_incomplete',
    'multiple_source_values_review',
    'source_version_shape_review',
    'source_option_membership_review',
    'current_bridge_gap'
)
ORDER BY template_code, submission_uid, event_id
LIMIT 100;

\echo 'AMDD005-11 technical stop checks; every issue_count must be zero'
WITH checks AS (
    SELECT
        'template_uid_code_mismatch' AS check_name,
        count(*) AS issue_count
    FROM amdd005_template_scope ts
    JOIN public.data_template dt
        ON dt.uid = ts.template_uid
    WHERE dt.code <> ts.expected_template_code

    UNION ALL

    SELECT
        'duplicate_active_submission_uid',
        count(*)
    FROM (
        SELECT submission_uid
        FROM amdd005_active_submission
        GROUP BY submission_uid
        HAVING count(*) > 1
    ) duplicate_submission

    UNION ALL

    SELECT
        'submission_version_without_declared_product_or_quantity',
        count(*)
    FROM amdd005_active_submission s
    WHERE NOT EXISTS (
        SELECT 1
        FROM amdd005_version_field vf
        WHERE vf.template_version_uid = s.template_version_uid
          AND vf.field_role = 'product'
    )
       OR NOT EXISTS (
        SELECT 1
        FROM amdd005_version_field vf
        WHERE vf.template_version_uid = s.template_version_uid
          AND vf.field_role = 'quantity'
    )

    UNION ALL

    SELECT
        'duplicate_observed_detail_event_id',
        count(*)
    FROM (
        SELECT event_id
        FROM amdd005_observed_detail
        GROUP BY event_id
        HAVING count(*) > 1
    ) duplicate_detail

    UNION ALL

    SELECT
        'observed_detail_event_not_conserved',
        abs(
            (SELECT count(*) FROM amdd005_active_detail_event)
            - (SELECT count(*) FROM amdd005_observed_detail)
        )

    UNION ALL

    SELECT
        'product_quantity_repeat_parent_mismatch',
        count(*)
    FROM (
        SELECT
            template_uid,
            min(parent_repeat_id) FILTER (WHERE field_role = 'product')
                AS product_parent,
            min(parent_repeat_id) FILTER (WHERE field_role = 'quantity')
                AS quantity_parent
        FROM amdd005_field_role
        GROUP BY template_uid
    ) field_parent
    WHERE product_parent IS DISTINCT FROM quantity_parent

    UNION ALL

    SELECT
        'bridge_status_without_bridge_key',
        count(*)
    FROM amdd005_observed_detail
    WHERE product_bridge_status = 'current_bridge_row_present'
      AND current_bridge_product_key IS NULL
)
SELECT check_name, issue_count
FROM checks
ORDER BY check_name;

DO $$
DECLARE
    issue_total bigint;
BEGIN
    WITH checks AS (
        SELECT count(*) AS issue_count
        FROM (
            SELECT submission_uid
            FROM amdd005_active_submission
            GROUP BY submission_uid
            HAVING count(*) > 1
        ) duplicate_submission

        UNION ALL

        SELECT count(*)
        FROM (
            SELECT event_id
            FROM amdd005_observed_detail
            GROUP BY event_id
            HAVING count(*) > 1
        ) duplicate_detail

        UNION ALL

        SELECT count(*)
        FROM amdd005_active_submission s
        WHERE NOT EXISTS (
            SELECT 1
            FROM amdd005_version_field vf
            WHERE vf.template_version_uid = s.template_version_uid
              AND vf.field_role = 'product'
        )
           OR NOT EXISTS (
            SELECT 1
            FROM amdd005_version_field vf
            WHERE vf.template_version_uid = s.template_version_uid
              AND vf.field_role = 'quantity'
        )

        UNION ALL

        SELECT abs(
            (SELECT count(*) FROM amdd005_active_detail_event)
            - (SELECT count(*) FROM amdd005_observed_detail)
        )

        UNION ALL

        SELECT count(*)
        FROM amdd005_observed_detail
        WHERE product_bridge_status = 'current_bridge_row_present'
          AND current_bridge_product_key IS NULL
    )
    SELECT sum(issue_count) INTO issue_total FROM checks;

    IF issue_total <> 0 THEN
        RAISE EXCEPTION
            'AMDD-005 technical stop-condition failure: % total issues',
            issue_total;
    END IF;
END
$$;

ROLLBACK;
