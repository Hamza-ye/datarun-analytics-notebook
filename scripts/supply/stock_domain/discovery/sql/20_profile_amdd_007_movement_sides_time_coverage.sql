-- AMDD-007: movement sides, movement-effective time, and source coverage.
--
-- This profile reconstructs the seven AMDD movement-template lanes directly
-- from current platform configuration and active source submissions. Existing
-- supply_work objects are compared only after the independent reconstruction.
--
-- It deliberately does not use:
-- - assignment/team properties_map for party or store identity;
-- - _airbyte_* columns;
-- - event/tall creation time as business chronology; or
-- - submission presence to create planned scope or completeness.
--
-- All work tables are session-local and the transaction ends with ROLLBACK.

\pset null 'NULL'
\pset pager off
\timing on

BEGIN TRANSACTION ISOLATION LEVEL REPEATABLE READ;

CREATE TEMP TABLE amdd007_template_scope (
    activity_uid text NOT NULL,
    template_uid text NOT NULL,
    template_code text NOT NULL,
    accepted_source_role text NOT NULL,
    PRIMARY KEY (activity_uid, template_uid)
);

INSERT INTO amdd007_template_scope VALUES
    ('JD0PHjVL1r5', 'z0xxGWenaov', 'hf_receipt_902',
        'target_holder_receipt'),
    ('JD0PHjVL1r5', 'm47cGQCkrKC', 'hf_return_904',
        'target_holder_damaged_expired_removal'),
    ('JD0PHjVL1r5', 'KyX2QVNHAy5', 'wh_team_receipt_902',
        'store_team_receipt_candidate'),
    ('JD0PHjVL1r5', 'PBPpagrcHRm', 'wh_team_returns_904',
        'store_team_return_candidate'),
    ('JD0PHjVL1r5', 'TL8aYAW2SkP', 'disbursement_invoice_903',
        'middle_chain_invoice_candidate'),
    ('JD0PHjVL1r5', 'c8cIacTgINs', 'inbound_receipt_902',
        'middle_chain_inbound_candidate'),
    ('JD0PHjVL1r5', 'liQui5RJ2Lh', 'stock_transfer_905',
        'middle_chain_transfer_candidate');

-- Stocktake participates only in assignment-bundle classification. It is not
-- a movement input to this profile.
CREATE TEMP TABLE amdd007_bundle_template (
    template_uid text PRIMARY KEY,
    template_code text NOT NULL
);

INSERT INTO amdd007_bundle_template VALUES
    ('z0xxGWenaov', 'hf_receipt_902'),
    ('m47cGQCkrKC', 'hf_return_904'),
    ('QBVcGxiko2q', 'wh_stocktake_901'),
    ('KyX2QVNHAy5', 'wh_team_receipt_902'),
    ('PBPpagrcHRm', 'wh_team_returns_904'),
    ('TL8aYAW2SkP', 'disbursement_invoice_903'),
    ('c8cIacTgINs', 'inbound_receipt_902'),
    ('liQui5RJ2Lh', 'stock_transfer_905');

CREATE TEMP TABLE amdd007_assignment_template AS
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
        bt.template_code
    FROM public.assignment ass
    JOIN public.activity act
        ON act.id = ass.activity_id
       AND act.uid = 'JD0PHjVL1r5'
    JOIN public.team team
        ON team.id = ass.team_id
    LEFT JOIN public.org_unit ou
        ON ou.id = ass.org_unit_id
    CROSS JOIN LATERAL jsonb_array_elements_text(
        COALESCE(NULLIF(ass.forms, '')::jsonb, '[]'::jsonb)
    ) AS f(template_uid)
    JOIN amdd007_bundle_template bt
        ON bt.template_uid = f.template_uid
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

CREATE INDEX amdd007_assignment_template_idx
    ON amdd007_assignment_template (assignment_uid, template_uid);

CREATE TEMP TABLE amdd007_assignment_bundle AS
WITH bundled AS (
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
    FROM amdd007_assignment_template
    GROUP BY
        activity_uid, assignment_id, assignment_uid,
        org_unit_id, org_unit_uid, org_unit_code, org_unit_name,
        assigned_team_id, assigned_team_uid,
        assigned_team_code, assigned_team_name
), classified AS (
    SELECT
        b.*,
        (b.current_hf_receipt OR b.current_hf_return)
            AS current_target_signature,
        (b.current_wh_team_receipt OR b.current_wh_team_return)
            AS current_store_signature
    FROM bundled b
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
    END AS current_bundle_context
FROM classified c;

CREATE UNIQUE INDEX amdd007_assignment_bundle_idx
    ON amdd007_assignment_bundle (assignment_uid);

-- Accepted AMDD-004 store identity is reconstructed from exact store-only
-- assignment bundles. A Team with one such context can carry that store
-- context into a separate cross-lane/middle-chain assignment without reading
-- properties_map.
CREATE TEMP TABLE amdd007_team_store_context AS
SELECT
    assigned_team_uid,
    count(*) AS store_context_count,
    min(assignment_uid) AS unique_store_assignment_uid,
    min(org_unit_uid) AS unique_store_org_unit_uid
FROM amdd007_assignment_bundle
WHERE current_bundle_context = 'store_only_bundle'
GROUP BY assigned_team_uid;

CREATE UNIQUE INDEX amdd007_team_store_context_idx
    ON amdd007_team_store_context (assigned_team_uid);

CREATE TEMP TABLE amdd007_active_submission AS
SELECT
    ds.activity_uid,
    ts.template_uid,
    ts.template_code,
    ts.accepted_source_role,
    ds.template_version_uid,
    ds.template_version_no,
    ds.uid AS submission_uid,
    ds.assignment_uid,
    ds.team_uid AS submitting_team_uid,
    ds.org_unit_uid AS submitted_org_unit_uid,
    ds.status AS submission_status,
    ds.created_by,
    ds.created_date AS submission_created_date,
    ds.last_modified_date AS submission_last_modified_date,
    ds.submission_version,
    ds.lock_version,
    ab.assignment_id,
    ab.org_unit_uid AS assignment_org_unit_uid,
    ab.org_unit_code AS assignment_org_unit_code,
    ab.org_unit_name AS assignment_org_unit_name,
    ab.assigned_team_id,
    ab.assigned_team_uid,
    ab.assigned_team_code,
    ab.assigned_team_name,
    COALESCE(ab.current_bundle_context, 'assignment_not_resolved')
        AS current_bundle_context,
    COALESCE(at.current_form_eligible, false) AS current_form_eligible,
    CASE
        WHEN ab.assignment_uid IS NULL THEN 'assignment_not_resolved'
        WHEN COALESCE(at.current_form_eligible, false)
            THEN 'current_configuration_aligned'
        ELSE 'historical_or_current_configuration_misaligned'
    END AS configuration_alignment_status,
    tsc.store_context_count AS assigned_team_store_context_count,
    tsc.unique_store_assignment_uid AS assigned_team_store_assignment_uid,
    tsc.unique_store_org_unit_uid AS assigned_team_store_org_unit_uid
FROM public.data_submission ds
JOIN amdd007_template_scope ts
    ON ts.activity_uid = ds.activity_uid
   AND ts.template_uid = ds.template_uid
LEFT JOIN amdd007_assignment_bundle ab
    ON ab.assignment_uid = ds.assignment_uid
LEFT JOIN amdd007_assignment_template at
    ON at.assignment_uid = ds.assignment_uid
   AND at.template_uid = ds.template_uid
LEFT JOIN amdd007_team_store_context tsc
    ON tsc.assigned_team_uid = ab.assigned_team_uid
WHERE NOT COALESCE(ds.deleted, false)
  AND ds.deleted_at IS NULL;

CREATE UNIQUE INDEX amdd007_active_submission_idx
    ON amdd007_active_submission (submission_uid);

CREATE TEMP TABLE amdd007_root_field AS
SELECT
    ts.template_uid,
    ce.id AS canonical_element_id,
    lower(ce.safe_name) AS safe_name,
    ce.display_label,
    ce.data_type
FROM amdd007_template_scope ts
JOIN public.canonical_element ce
    ON ce.template_uid = ts.template_uid
WHERE lower(ce.safe_name) IN (
    'dateonly', 'team', 'wh_vouchernumber',
    'wh_voucherdate', 'wh_recievedby'
);

CREATE TEMP TABLE amdd007_ranked_root_value AS
SELECT
    s.submission_uid,
    rf.safe_name,
    tc.tall_id,
    tc.value_text,
    tc.value_number,
    tc.value_ref_type,
    tc.value_ref_uid,
    row_number() OVER (
        PARTITION BY s.submission_uid, rf.safe_name
        ORDER BY tc.tall_id DESC
    ) AS value_rank,
    count(*) OVER (
        PARTITION BY s.submission_uid, rf.safe_name
    ) AS source_value_count
FROM amdd007_active_submission s
JOIN amdd007_root_field rf
    ON rf.template_uid = s.template_uid
JOIN public.tall_canonical tc
    ON tc.submission_uid = s.submission_uid
   AND tc.activity_uid = s.activity_uid
   AND tc.template_uid = s.template_uid
   AND tc.canonical_element_id = rf.canonical_element_id;

CREATE INDEX amdd007_ranked_root_value_idx
    ON amdd007_ranked_root_value (submission_uid, safe_name, value_rank);

CREATE TEMP TABLE amdd007_submission_root AS
WITH pivoted AS (
    SELECT
        s.*,
        max(rv.value_text) FILTER (
            WHERE rv.safe_name = 'dateonly' AND rv.value_rank = 1
        ) AS movement_date_text,
        max(rv.source_value_count) FILTER (
            WHERE rv.safe_name = 'dateonly' AND rv.value_rank = 1
        ) AS movement_date_source_value_count,
        max(rv.value_ref_uid) FILTER (
            WHERE rv.safe_name = 'team' AND rv.value_rank = 1
        ) AS selected_team_uid,
        max(rv.source_value_count) FILTER (
            WHERE rv.safe_name = 'team' AND rv.value_rank = 1
        ) AS selected_team_source_value_count,
        max(rv.value_text) FILTER (
            WHERE rv.safe_name = 'wh_vouchernumber' AND rv.value_rank = 1
        ) AS voucher_number_text,
        max(rv.value_number) FILTER (
            WHERE rv.safe_name = 'wh_vouchernumber' AND rv.value_rank = 1
        ) AS voucher_number,
        max(rv.value_text) FILTER (
            WHERE rv.safe_name = 'wh_voucherdate' AND rv.value_rank = 1
        ) AS voucher_date_text,
        max(rv.value_text) FILTER (
            WHERE rv.safe_name = 'wh_recievedby' AND rv.value_rank = 1
        ) AS received_by_name
    FROM amdd007_active_submission s
    LEFT JOIN amdd007_ranked_root_value rv
        ON rv.submission_uid = s.submission_uid
    GROUP BY
        s.activity_uid, s.template_uid, s.template_code,
        s.accepted_source_role, s.template_version_uid,
        s.template_version_no, s.submission_uid, s.assignment_uid,
        s.submitting_team_uid, s.submitted_org_unit_uid,
        s.submission_status, s.created_by, s.submission_created_date,
        s.submission_last_modified_date, s.submission_version,
        s.lock_version, s.assignment_id, s.assignment_org_unit_uid,
        s.assignment_org_unit_code, s.assignment_org_unit_name,
        s.assigned_team_id, s.assigned_team_uid,
        s.assigned_team_code, s.assigned_team_name,
        s.current_bundle_context, s.current_form_eligible,
        s.configuration_alignment_status,
        s.assigned_team_store_context_count,
        s.assigned_team_store_assignment_uid,
        s.assigned_team_store_org_unit_uid
)
SELECT
    p.*,
    CASE
        WHEN p.movement_date_text ~ '^\d{4}-\d{2}-\d{2}$'
            THEN p.movement_date_text::date
    END AS movement_effective_date,
    CASE
        WHEN p.voucher_date_text ~ '^\d{4}-\d{2}-\d{2}$'
            THEN p.voucher_date_text::date
    END AS voucher_date,
    st.code AS selected_team_code,
    st.name AS selected_team_name,
    (st.uid IS NOT NULL) AS selected_team_resolved_flag,
    EXISTS (
        SELECT 1
        FROM public.team_managed_teams tmt
        WHERE tmt.team_id = p.assigned_team_id
          AND tmt.managed_team_id = st.id
    ) AS selected_team_configured_selectable_flag,
    CASE
        WHEN p.movement_date_text !~ '^\d{4}-\d{2}-\d{2}$'
            THEN 'missing_or_unparseable_movement_date'
        WHEN p.movement_date_text::date < DATE '2026-01-09'
            THEN 'before_planned_campaign_window'
        WHEN p.movement_date_text::date > DATE '2026-01-15'
            THEN 'after_planned_campaign_window'
        ELSE 'within_planned_campaign_window'
    END AS movement_date_window_status
FROM pivoted p
LEFT JOIN public.team st
    ON st.uid = p.selected_team_uid;

CREATE UNIQUE INDEX amdd007_submission_root_idx
    ON amdd007_submission_root (submission_uid);

CREATE TEMP TABLE amdd007_detail_field AS
SELECT
    ts.template_uid,
    ce.id AS canonical_element_id,
    lower(ce.safe_name) AS safe_name,
    CASE
        WHEN lower(ce.safe_name) IN ('wh_category', 'wh_category_hf')
            THEN 'product'
        WHEN lower(ce.safe_name) = 'wh_quantity' THEN 'quantity'
        WHEN lower(ce.safe_name) = 'wh_uom' THEN 'uom'
        WHEN lower(ce.safe_name) = 'wh_batchlotnumber' THEN 'batch'
        WHEN lower(ce.safe_name) = 'wh_expirydate' THEN 'expiry_date'
    END AS field_role
FROM amdd007_template_scope ts
JOIN public.canonical_element ce
    ON ce.template_uid = ts.template_uid
WHERE lower(ce.safe_name) IN (
    'wh_category', 'wh_category_hf', 'wh_quantity', 'wh_uom',
    'wh_batchlotnumber', 'wh_expirydate'
);

CREATE TEMP TABLE amdd007_ranked_detail_value AS
SELECT
    s.submission_uid,
    tc.instance_key AS detail_event_id,
    df.field_role,
    tc.tall_id,
    tc.value_text,
    tc.value_number,
    tc.value_ref_type,
    tc.value_ref_uid,
    ov.code AS option_code,
    row_number() OVER (
        PARTITION BY s.submission_uid, tc.instance_key, df.field_role
        ORDER BY tc.tall_id DESC
    ) AS value_rank,
    count(*) OVER (
        PARTITION BY s.submission_uid, tc.instance_key, df.field_role
    ) AS source_value_count
FROM amdd007_active_submission s
JOIN amdd007_detail_field df
    ON df.template_uid = s.template_uid
JOIN public.tall_canonical tc
    ON tc.submission_uid = s.submission_uid
   AND tc.activity_uid = s.activity_uid
   AND tc.template_uid = s.template_uid
   AND tc.canonical_element_id = df.canonical_element_id
LEFT JOIN public.option_value ov
    ON tc.value_ref_type = 'Option'
   AND ov.uid = tc.value_ref_uid;

CREATE INDEX amdd007_ranked_detail_value_idx
    ON amdd007_ranked_detail_value (
        submission_uid, detail_event_id, field_role, value_rank
    );

CREATE TEMP TABLE amdd007_observed_detail AS
WITH pivoted AS (
    SELECT
        r.*,
        rv.detail_event_id,
        max(COALESCE(NULLIF(rv.value_text, ''), rv.option_code, rv.value_ref_uid))
            FILTER (WHERE rv.field_role = 'product' AND rv.value_rank = 1)
            AS source_category_value,
        max(rv.source_value_count)
            FILTER (WHERE rv.field_role = 'product' AND rv.value_rank = 1)
            AS product_source_value_count,
        max(rv.value_text)
            FILTER (WHERE rv.field_role = 'quantity' AND rv.value_rank = 1)
            AS quantity_text,
        max(rv.value_number)
            FILTER (WHERE rv.field_role = 'quantity' AND rv.value_rank = 1)
            AS quantity_number,
        max(rv.source_value_count)
            FILTER (WHERE rv.field_role = 'quantity' AND rv.value_rank = 1)
            AS quantity_source_value_count,
        max(COALESCE(NULLIF(rv.value_text, ''), rv.option_code, rv.value_ref_uid))
            FILTER (WHERE rv.field_role = 'uom' AND rv.value_rank = 1)
            AS source_uom_value,
        max(rv.value_text)
            FILTER (WHERE rv.field_role = 'batch' AND rv.value_rank = 1)
            AS batch_number,
        max(rv.value_text)
            FILTER (WHERE rv.field_role = 'expiry_date' AND rv.value_rank = 1)
            AS expiry_date_text
    FROM amdd007_submission_root r
    JOIN amdd007_ranked_detail_value rv
        ON rv.submission_uid = r.submission_uid
    GROUP BY
        r.activity_uid, r.template_uid, r.template_code,
        r.accepted_source_role, r.template_version_uid,
        r.template_version_no, r.submission_uid, r.assignment_uid,
        r.submitting_team_uid, r.submitted_org_unit_uid,
        r.submission_status, r.created_by, r.submission_created_date,
        r.submission_last_modified_date, r.submission_version,
        r.lock_version, r.assignment_id, r.assignment_org_unit_uid,
        r.assignment_org_unit_code, r.assignment_org_unit_name,
        r.assigned_team_id, r.assigned_team_uid,
        r.assigned_team_code, r.assigned_team_name,
        r.current_bundle_context, r.current_form_eligible,
        r.configuration_alignment_status,
        r.assigned_team_store_context_count,
        r.assigned_team_store_assignment_uid,
        r.assigned_team_store_org_unit_uid,
        r.movement_date_text, r.movement_date_source_value_count,
        r.selected_team_uid, r.selected_team_source_value_count,
        r.voucher_number_text, r.voucher_number,
        r.voucher_date_text, r.received_by_name,
        r.movement_effective_date, r.voucher_date,
        r.selected_team_code, r.selected_team_name,
        r.selected_team_resolved_flag,
        r.selected_team_configured_selectable_flag,
        r.movement_date_window_status,
        rv.detail_event_id
), parsed AS (
    SELECT
        p.*,
        CASE
            WHEN p.quantity_number IS NOT NULL THEN p.quantity_number
            WHEN p.quantity_text ~ '^-?[0-9]+(\.[0-9]+)?$'
                THEN p.quantity_text::numeric
        END AS quantity_raw
    FROM pivoted p
)
SELECT
    p.*,
    (e.event_id IS NOT NULL) AS detail_event_resolved_flag
FROM parsed p
LEFT JOIN public.events e
    ON e.event_id = p.detail_event_id
   AND e.submission_uid = p.submission_uid
   AND e.deleted_at IS NULL
WHERE p.source_category_value IS NOT NULL
   OR p.quantity_text IS NOT NULL
   OR p.quantity_number IS NOT NULL;

CREATE UNIQUE INDEX amdd007_observed_detail_idx
    ON amdd007_observed_detail (submission_uid, detail_event_id);

\echo 'AMDD007-00 source watermark and profile identity'
SELECT
    current_database() AS database_name,
    current_user AS database_user,
    current_setting('TimeZone') AS session_timezone,
    transaction_timestamp() AS profile_transaction_time,
    min(submission_created_date) AS submission_created_min,
    max(submission_created_date) AS submission_created_max,
    min(submission_last_modified_date) AS submission_modified_min,
    max(submission_last_modified_date) AS submission_modified_max
FROM amdd007_active_submission;

\echo 'AMDD007-01 exact submitted-version movement field shapes and labels'
WITH used_version AS (
    SELECT DISTINCT
        template_uid, template_code,
        template_version_uid, template_version_no
    FROM amdd007_active_submission
)
SELECT
    uv.template_code,
    uv.template_version_no,
    field.ordinality AS field_ordinal,
    field.value ->> 'code' AS field_code,
    field.value ->> 'type' AS field_type,
    field.value ->> 'parent' AS parent_repeat,
    field.value ->> 'optionSet' AS option_set_uid,
    field.value -> 'label' ->> 'en' AS label_en,
    field.value -> 'label' ->> 'ar' AS label_ar
FROM used_version uv
JOIN public.data_template_version v
    ON v.uid = uv.template_version_uid
CROSS JOIN LATERAL jsonb_array_elements(
    COALESCE(NULLIF(v.fields, '')::jsonb, '[]'::jsonb)
) WITH ORDINALITY AS field(value, ordinality)
ORDER BY uv.template_code, uv.template_version_no, field.ordinality;

\echo 'AMDD007-02 configured eligibility versus observed source coverage'
WITH configured AS (
    SELECT
        ts.template_code,
        count(*) FILTER (WHERE at.current_form_eligible)
            AS current_eligible_assignments
    FROM amdd007_template_scope ts
    LEFT JOIN amdd007_assignment_template at
        ON at.template_uid = ts.template_uid
    GROUP BY ts.template_code
), observed AS (
    SELECT
        r.template_code,
        count(DISTINCT r.submission_uid) AS active_submissions,
        count(DISTINCT r.assignment_uid) AS observed_assignments,
        count(DISTINCT r.submission_uid) FILTER (
            WHERE r.current_form_eligible
        )
            AS current_configuration_aligned_submissions,
        count(DISTINCT r.submission_uid) FILTER (
            WHERE NOT r.current_form_eligible
        )
            AS historical_or_misaligned_submissions,
        count(DISTINCT r.submission_uid) FILTER (
            WHERE d.submission_uid IS NULL
        )
            AS no_detail_submissions,
        count(d.detail_event_id) AS detail_rows,
        count(DISTINCT r.submitted_org_unit_uid) AS observed_org_units,
        count(DISTINCT r.submitting_team_uid) AS submitting_teams
    FROM amdd007_submission_root r
    LEFT JOIN amdd007_observed_detail d
        ON d.submission_uid = r.submission_uid
    GROUP BY r.template_code
)
SELECT
    c.template_code,
    c.current_eligible_assignments,
    o.active_submissions,
    o.observed_assignments,
    o.current_configuration_aligned_submissions,
    o.historical_or_misaligned_submissions,
    o.no_detail_submissions,
    o.detail_rows,
    o.observed_org_units,
    o.submitting_teams
FROM configured c
LEFT JOIN observed o USING (template_code)
ORDER BY c.template_code;

\echo 'AMDD007-03 movement-effective date and platform timing evidence'
SELECT
    template_code,
    count(*) AS submissions,
    count(*) FILTER (WHERE movement_effective_date IS NULL)
        AS missing_or_unparseable_movement_date,
    count(*) FILTER (
        WHERE COALESCE(movement_date_source_value_count, 0) <> 1
    ) AS movement_date_not_exactly_one_value,
    min(movement_effective_date) AS movement_date_min,
    max(movement_effective_date) AS movement_date_max,
    count(*) FILTER (
        WHERE movement_date_window_status = 'before_planned_campaign_window'
    ) AS before_window_submissions,
    count(*) FILTER (
        WHERE movement_date_window_status = 'within_planned_campaign_window'
    ) AS within_window_submissions,
    count(*) FILTER (
        WHERE movement_date_window_status = 'after_planned_campaign_window'
    ) AS after_window_submissions,
    min(submission_created_date::date - movement_effective_date)
        AS platform_created_minus_movement_min_days,
    max(submission_created_date::date - movement_effective_date)
        AS platform_created_minus_movement_max_days
FROM amdd007_submission_root
GROUP BY template_code
ORDER BY template_code;

SELECT
    template_code,
    movement_date_window_status,
    count(*) AS submissions,
    count(DISTINCT assignment_uid) AS assignments,
    count(DISTINCT submitted_org_unit_uid) AS org_units
FROM amdd007_submission_root
GROUP BY template_code, movement_date_window_status
ORDER BY template_code, movement_date_window_status;

\echo 'AMDD007-04 party-context fields and typed counterparty coverage'
SELECT
    template_code,
    current_bundle_context,
    configuration_alignment_status,
    count(*) AS submissions,
    count(*) FILTER (
        WHERE submitted_org_unit_uid = assignment_org_unit_uid
    ) AS submitted_org_matches_assignment,
    count(*) FILTER (
        WHERE submitted_org_unit_uid IS DISTINCT FROM assignment_org_unit_uid
    ) AS submitted_org_differs_or_unresolved,
    count(*) FILTER (WHERE submitting_team_uid = assigned_team_uid)
        AS submitting_team_matches_assigned_team,
    count(*) FILTER (
        WHERE EXISTS (
            SELECT 1
            FROM amdd007_assignment_bundle store_context
            JOIN public.team_managed_teams tmt
                ON tmt.team_id = store_context.assigned_team_id
            WHERE store_context.current_bundle_context = 'store_only_bundle'
              AND tmt.managed_team_id = r.assigned_team_id
        )
    ) AS assigned_team_selectable_from_store_context,
    count(*) FILTER (WHERE assigned_team_store_context_count = 1)
        AS assigned_team_has_unique_store_context,
    count(*) FILTER (WHERE selected_team_uid IS NOT NULL)
        AS selected_team_present,
    count(*) FILTER (WHERE selected_team_resolved_flag)
        AS selected_team_resolved,
    count(*) FILTER (WHERE selected_team_configured_selectable_flag)
        AS selected_team_configured_selectable,
    count(*) FILTER (WHERE selected_team_uid = assigned_team_uid)
        AS selected_team_is_assigned_team,
    count(DISTINCT received_by_name) FILTER (
        WHERE received_by_name IS NOT NULL
    ) AS distinct_free_text_receivers
FROM amdd007_submission_root r
GROUP BY
    template_code, current_bundle_context, configuration_alignment_status
ORDER BY template_code, current_bundle_context, configuration_alignment_status;

\echo 'AMDD007-05 detail grain, quantity, and optional batch/expiry evidence'
SELECT
    template_code,
    template_version_no,
    count(*) AS detail_rows,
    count(DISTINCT submission_uid) AS submissions_with_detail,
    count(*) FILTER (WHERE source_category_value IS NULL)
        AS missing_product_rows,
    count(*) FILTER (WHERE quantity_raw IS NULL)
        AS missing_or_unparseable_quantity_rows,
    count(*) FILTER (WHERE quantity_raw = 0) AS zero_quantity_rows,
    count(*) FILTER (WHERE quantity_raw < 0) AS negative_quantity_rows,
    min(quantity_raw) AS min_quantity_raw,
    max(quantity_raw) AS max_quantity_raw,
    count(*) FILTER (WHERE batch_number IS NOT NULL) AS batch_number_rows,
    count(*) FILTER (WHERE expiry_date_text IS NOT NULL) AS expiry_date_rows,
    count(*) FILTER (WHERE NOT detail_event_resolved_flag)
        AS detail_event_not_resolved
FROM amdd007_observed_detail
GROUP BY template_code, template_version_no
ORDER BY template_code, template_version_no;

\echo 'AMDD007-06 repeated product lines remain source details'
WITH repeated AS (
    SELECT
        template_code,
        submission_uid,
        source_category_value,
        count(*) AS detail_rows,
        count(DISTINCT quantity_raw) AS distinct_quantities,
        count(*) FILTER (WHERE batch_number IS NOT NULL)
            AS rows_with_batch,
        count(*) FILTER (WHERE expiry_date_text IS NOT NULL)
            AS rows_with_expiry
    FROM amdd007_observed_detail
    GROUP BY template_code, submission_uid, source_category_value
)
SELECT
    template_code,
    CASE
        WHEN detail_rows = 1 THEN 'single_product_detail'
        WHEN distinct_quantities = 1
         AND rows_with_batch = 0
         AND rows_with_expiry = 0
            THEN 'repeated_same_quantity_no_additive_subgrain'
        WHEN rows_with_batch > 0 OR rows_with_expiry > 0
            THEN 'repeated_with_batch_or_expiry_subgrain'
        ELSE 'repeated_different_quantity_no_additive_subgrain'
    END AS repeated_line_status,
    count(*) AS submission_product_groups,
    sum(detail_rows) AS detail_rows,
    max(detail_rows) AS max_details_in_group
FROM repeated
GROUP BY template_code, repeated_line_status
ORDER BY template_code, repeated_line_status;

\echo 'AMDD007-07 store/team receipt-return chronological corroboration'
WITH team_receipt AS (
    SELECT *
    FROM amdd007_observed_detail
    WHERE template_code = 'wh_team_receipt_902'
), team_return AS (
    SELECT *
    FROM amdd007_observed_detail
    WHERE template_code = 'wh_team_returns_904'
)
SELECT
    count(*) AS return_details,
    count(*) FILTER (
        WHERE EXISTS (
            SELECT 1
            FROM team_receipt rec
            WHERE rec.assignment_uid = ret.assignment_uid
              AND rec.selected_team_uid = ret.selected_team_uid
              AND rec.source_category_value = ret.source_category_value
        )
    ) AS matched_same_context_product_any_date,
    count(*) FILTER (
        WHERE EXISTS (
            SELECT 1
            FROM team_receipt rec
            WHERE rec.assignment_uid = ret.assignment_uid
              AND rec.selected_team_uid = ret.selected_team_uid
              AND rec.source_category_value = ret.source_category_value
              AND rec.movement_effective_date <= ret.movement_effective_date
        )
    ) AS matched_receipt_on_or_before_return,
    count(*) FILTER (
        WHERE NOT EXISTS (
            SELECT 1
            FROM team_receipt rec
            WHERE rec.assignment_uid = ret.assignment_uid
              AND rec.selected_team_uid = ret.selected_team_uid
              AND rec.source_category_value = ret.source_category_value
        )
    ) AS no_matching_receipt_context_product,
    count(DISTINCT ret.submission_uid) AS return_submissions,
    count(DISTINCT ret.selected_team_uid) AS selected_return_teams
FROM team_return ret;

\echo 'AMDD007-08 exact inbound-receipt/stock-transfer complement evidence'
WITH inbound AS (
    SELECT *
    FROM amdd007_observed_detail
    WHERE template_code = 'inbound_receipt_902'
), transfer AS (
    SELECT *
    FROM amdd007_observed_detail
    WHERE template_code = 'stock_transfer_905'
), exact_pair AS (
    SELECT
        i.submission_uid AS inbound_submission_uid,
        t.submission_uid AS transfer_submission_uid,
        i.movement_effective_date,
        i.source_category_value,
        i.quantity_raw,
        i.assigned_team_uid AS inbound_assigned_team_uid,
        i.assigned_team_store_org_unit_uid AS inbound_own_store_uid,
        i.assignment_org_unit_uid AS inbound_assignment_counterparty_uid,
        t.assigned_team_uid AS transfer_assigned_team_uid,
        t.assigned_team_store_org_unit_uid AS transfer_own_store_uid,
        t.assignment_org_unit_uid AS transfer_assignment_counterparty_uid
    FROM inbound i
    JOIN transfer t
        ON t.movement_effective_date = i.movement_effective_date
       AND t.source_category_value = i.source_category_value
       AND t.quantity_raw = i.quantity_raw
)
SELECT
    count(*) AS exact_date_product_quantity_detail_pairs,
    count(DISTINCT inbound_submission_uid) AS inbound_submissions,
    count(DISTINCT transfer_submission_uid) AS transfer_submissions,
    count(*) FILTER (
        WHERE inbound_own_store_uid = transfer_assignment_counterparty_uid
          AND transfer_own_store_uid = inbound_assignment_counterparty_uid
    ) AS complementary_store_context_pairs,
    min(movement_effective_date) AS movement_date_min,
    max(movement_effective_date) AS movement_date_max
FROM exact_pair;

SELECT
    i.template_code,
    i.submission_uid,
    i.assigned_team_code,
    i.assigned_team_store_org_unit_uid AS assigned_team_own_store_uid,
    i.assignment_org_unit_uid AS assignment_counterparty_org_unit_uid,
    i.movement_effective_date,
    i.voucher_number,
    i.source_category_value,
    i.quantity_raw
FROM amdd007_observed_detail i
WHERE i.template_code IN ('inbound_receipt_902', 'stock_transfer_905')
ORDER BY i.source_category_value, i.template_code;

\echo 'AMDD007-09 invoice/HF-receipt exact-overlap evidence'
WITH invoice AS (
    SELECT *
    FROM amdd007_observed_detail
    WHERE template_code = 'disbursement_invoice_903'
), hf_receipt AS (
    SELECT *
    FROM amdd007_observed_detail
    WHERE template_code = 'hf_receipt_902'
)
SELECT
    count(*) AS invoice_details,
    count(*) FILTER (
        WHERE EXISTS (
            SELECT 1
            FROM hf_receipt h
            WHERE h.assignment_org_unit_uid = i.assignment_org_unit_uid
              AND h.source_category_value = i.source_category_value
              AND h.quantity_raw = i.quantity_raw
              AND h.movement_effective_date = i.movement_effective_date
        )
    ) AS exact_same_target_date_product_quantity_match,
    count(*) FILTER (
        WHERE EXISTS (
            SELECT 1
            FROM hf_receipt h
            WHERE h.assignment_org_unit_uid = i.assignment_org_unit_uid
              AND h.source_category_value = i.source_category_value
              AND h.quantity_raw = i.quantity_raw
        )
    ) AS exact_same_target_product_quantity_any_date,
    count(DISTINCT i.submission_uid) FILTER (
        WHERE EXISTS (
            SELECT 1
            FROM hf_receipt h
            WHERE h.assignment_org_unit_uid = i.assignment_org_unit_uid
              AND h.source_category_value = i.source_category_value
              AND h.quantity_raw = i.quantity_raw
        )
    ) AS invoice_submissions_with_any_exact_match
FROM invoice i;

SELECT
    count(*) AS invoice_submissions,
    count(DISTINCT received_by_name) AS distinct_received_by_names,
    count(*) FILTER (WHERE voucher_date IS NULL) AS missing_voucher_date,
    count(*) FILTER (WHERE voucher_date = movement_effective_date)
        AS voucher_date_equals_movement_date,
    count(*) FILTER (WHERE voucher_date < movement_effective_date)
        AS voucher_date_before_movement_date,
    count(*) FILTER (WHERE voucher_date > movement_effective_date)
        AS voucher_date_after_movement_date,
    min(voucher_date) AS voucher_date_min,
    max(voucher_date) AS voucher_date_max
FROM amdd007_submission_root
WHERE template_code = 'disbursement_invoice_903';

\echo 'AMDD007-10 current physical handoff comparison only'
SELECT
    inventory_row_type,
    inventory_effect_status,
    count(*) AS current_rows,
    count(DISTINCT submission_uid) AS current_submissions,
    count(*) FILTER (WHERE event_created_at IS NOT NULL)
        AS rows_carrying_transformed_event_time
FROM supply_work.supply_amdd_inventory_accountability_handoff
WHERE template_code IN (
    'hf_receipt_902', 'hf_return_904',
    'wh_team_receipt_902', 'wh_team_returns_904',
    'disbursement_invoice_903', 'inbound_receipt_902', 'stock_transfer_905'
)
GROUP BY inventory_row_type, inventory_effect_status
ORDER BY inventory_row_type, inventory_effect_status;

SELECT
    (SELECT count(*) FROM amdd007_observed_detail)
        AS independent_movement_details,
    (SELECT count(*) FROM amdd007_observed_detail
        WHERE template_code IN (
            'disbursement_invoice_903',
            'inbound_receipt_902',
            'stock_transfer_905'
        )) AS independently_preserved_middle_chain_details,
    (SELECT count(*)
     FROM supply_work.supply_amdd_inventory_accountability_handoff
     WHERE source_row_grain = 'detail'
       AND template_code IN (
            'hf_receipt_902', 'hf_return_904',
            'wh_team_receipt_902', 'wh_team_returns_904',
            'disbursement_invoice_903',
            'inbound_receipt_902', 'stock_transfer_905'
       )) AS current_handoff_movement_details;

\echo 'AMDD007-11 technical stop checks; every issue_count must be zero'
WITH checks AS (
    SELECT 'duplicate_active_submission_uid' AS check_name, count(*) AS issue_count
    FROM (
        SELECT submission_uid
        FROM amdd007_active_submission
        GROUP BY submission_uid
        HAVING count(*) > 1
    ) d

    UNION ALL

    SELECT 'duplicate_detail_grain', count(*)
    FROM (
        SELECT submission_uid, detail_event_id
        FROM amdd007_observed_detail
        GROUP BY submission_uid, detail_event_id
        HAVING count(*) > 1
    ) d

    UNION ALL

    SELECT 'unresolved_assignment_context', count(*)
    FROM amdd007_active_submission
    WHERE assignment_id IS NULL

    UNION ALL

    SELECT 'submitted_org_differs_from_assignment_context', count(*)
    FROM amdd007_active_submission
    WHERE submitted_org_unit_uid IS DISTINCT FROM assignment_org_unit_uid

    UNION ALL

    SELECT 'movement_date_not_exactly_one_parseable_value', count(*)
    FROM amdd007_submission_root
    WHERE movement_effective_date IS NULL
       OR COALESCE(movement_date_source_value_count, 0) <> 1

    UNION ALL

    SELECT 'team_lane_selected_team_unresolved_or_unselectable', count(*)
    FROM amdd007_submission_root
    WHERE template_code IN ('wh_team_receipt_902', 'wh_team_returns_904')
      AND (
            selected_team_uid IS NULL
         OR NOT selected_team_resolved_flag
         OR NOT selected_team_configured_selectable_flag
      )

    UNION ALL

    SELECT 'detail_event_not_resolved', count(*)
    FROM amdd007_observed_detail
    WHERE NOT detail_event_resolved_flag

    UNION ALL

    SELECT 'detail_missing_product_or_quantity', count(*)
    FROM amdd007_observed_detail
    WHERE source_category_value IS NULL OR quantity_raw IS NULL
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
            FROM amdd007_active_submission
            GROUP BY submission_uid
            HAVING count(*) > 1
        ) d

        UNION ALL

        SELECT count(*)
        FROM (
            SELECT submission_uid, detail_event_id
            FROM amdd007_observed_detail
            GROUP BY submission_uid, detail_event_id
            HAVING count(*) > 1
        ) d

        UNION ALL

        SELECT count(*)
        FROM amdd007_active_submission
        WHERE assignment_id IS NULL

        UNION ALL

        SELECT count(*)
        FROM amdd007_active_submission
        WHERE submitted_org_unit_uid IS DISTINCT FROM assignment_org_unit_uid

        UNION ALL

        SELECT count(*)
        FROM amdd007_submission_root
        WHERE movement_effective_date IS NULL
           OR COALESCE(movement_date_source_value_count, 0) <> 1

        UNION ALL

        SELECT count(*)
        FROM amdd007_submission_root
        WHERE template_code IN ('wh_team_receipt_902', 'wh_team_returns_904')
          AND (
                selected_team_uid IS NULL
             OR NOT selected_team_resolved_flag
             OR NOT selected_team_configured_selectable_flag
          )

        UNION ALL

        SELECT count(*)
        FROM amdd007_observed_detail
        WHERE NOT detail_event_resolved_flag

        UNION ALL

        SELECT count(*)
        FROM amdd007_observed_detail
        WHERE source_category_value IS NULL OR quantity_raw IS NULL
    )
    SELECT sum(issue_count) INTO issue_total FROM checks;

    IF issue_total <> 0 THEN
        RAISE EXCEPTION
            'AMDD-007 technical stop-condition failure: % total issues',
            issue_total;
    END IF;
END
$$;

ROLLBACK;
