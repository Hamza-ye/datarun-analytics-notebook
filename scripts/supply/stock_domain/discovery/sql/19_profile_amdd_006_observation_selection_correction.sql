-- AMDD-006: stock-observation grain, competing submissions, selection, and
-- correction evidence.
--
-- This profile reconstructs source observations independently from the
-- current selected-stocktake objects.  Existing objects are compared only at
-- the end.  All work tables are session-local and the transaction rolls back.

\pset null 'NULL'
\pset pager off
\timing on

BEGIN TRANSACTION ISOLATION LEVEL REPEATABLE READ;

CREATE TEMP TABLE amdd006_template_scope (
    activity_uid text NOT NULL,
    template_uid text NOT NULL,
    template_code text NOT NULL,
    PRIMARY KEY (activity_uid, template_uid)
);

INSERT INTO amdd006_template_scope VALUES
    ('JD0PHjVL1r5', 'QBVcGxiko2q', 'wh_stocktake_901');

CREATE TEMP TABLE amdd006_bundle_template (
    template_uid text PRIMARY KEY,
    template_code text NOT NULL
);

INSERT INTO amdd006_bundle_template VALUES
    ('z0xxGWenaov', 'hf_receipt_902'),
    ('m47cGQCkrKC', 'hf_return_904'),
    ('QBVcGxiko2q', 'wh_stocktake_901'),
    ('KyX2QVNHAy5', 'wh_team_receipt_902'),
    ('PBPpagrcHRm', 'wh_team_returns_904'),
    ('TL8aYAW2SkP', 'disbursement_invoice_903'),
    ('c8cIacTgINs', 'inbound_receipt_902'),
    ('liQui5RJ2Lh', 'stock_transfer_905');

CREATE TEMP TABLE amdd006_assignment_template AS
WITH assignment_form AS (
    SELECT
        act.uid AS activity_uid,
        ass.id AS assignment_id,
        ass.uid AS assignment_uid,
        ou.uid AS org_unit_uid,
        team.uid AS assigned_team_uid,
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
    JOIN amdd006_bundle_template bt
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

CREATE TEMP TABLE amdd006_assignment_context AS
WITH bundle AS (
    SELECT
        activity_uid,
        assignment_id,
        assignment_uid,
        org_unit_uid,
        assigned_team_uid,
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
        ) AS current_middle_chain
    FROM amdd006_assignment_template
    GROUP BY
        activity_uid, assignment_id, assignment_uid,
        org_unit_uid, assigned_team_uid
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
            THEN 'target_holder'
        WHEN c.current_store_signature AND NOT c.current_target_signature
            THEN 'store_point'
        ELSE 'unresolved_holder_role'
    END AS stocktake_holder_role,
    CASE
        WHEN c.current_target_signature AND NOT c.current_store_signature
            THEN concat_ws('|', c.activity_uid, 'target_holder', c.org_unit_uid)
        WHEN c.current_store_signature AND NOT c.current_target_signature
            THEN concat_ws(
                '|', c.activity_uid, 'store_point', c.org_unit_uid,
                c.assigned_team_uid
            )
    END AS holder_context_key
FROM classified c;

CREATE UNIQUE INDEX amdd006_assignment_context_uid_idx
    ON amdd006_assignment_context (assignment_uid);

CREATE TEMP TABLE amdd006_field_role AS
SELECT
    ce.id AS canonical_element_id,
    ce.safe_name,
    ce.canonical_path,
    ce.parent_repeat_id,
    CASE
        WHEN ce.safe_name = 'wh_category' THEN 'product'
        WHEN ce.safe_name = 'wh_quantity' THEN 'quantity'
        WHEN ce.safe_name = 'wh_uom' THEN 'uom'
        WHEN ce.safe_name = 'dateonly' THEN 'business_date'
    END AS field_role
FROM public.canonical_element ce
WHERE ce.template_uid = 'QBVcGxiko2q'
  AND ce.safe_name IN ('wh_category', 'wh_quantity', 'wh_uom', 'dateonly');

CREATE TEMP TABLE amdd006_root_date_value AS
SELECT
    ds.uid AS submission_uid,
    tc.tall_id,
    tc.instance_key,
    tc.value_text,
    row_number() OVER (
        PARTITION BY ds.uid
        ORDER BY tc.tall_id DESC
    ) AS value_rank,
    count(*) OVER (PARTITION BY ds.uid) AS source_value_count
FROM public.data_submission ds
JOIN amdd006_template_scope ts
    ON ts.activity_uid = ds.activity_uid
   AND ts.template_uid = ds.template_uid
JOIN amdd006_field_role fr
    ON fr.field_role = 'business_date'
JOIN public.tall_canonical tc
    ON tc.submission_uid = ds.uid
   AND tc.activity_uid = ds.activity_uid
   AND tc.template_uid = ds.template_uid
   AND tc.canonical_element_id = fr.canonical_element_id
WHERE NOT COALESCE(ds.deleted, false)
  AND ds.deleted_at IS NULL;

CREATE TEMP TABLE amdd006_active_submission AS
SELECT
    ds.activity_uid,
    ds.template_uid,
    ds.template_version_uid,
    ds.template_version_no,
    ds.uid AS submission_uid,
    ds.assignment_uid,
    ds.team_uid AS submitting_team_uid,
    ds.org_unit_uid AS submitted_org_unit_uid,
    ds.created_by,
    ds.last_modified_by,
    ds.submission_version,
    ds.lock_version,
    ds.created_date AS submission_created_date,
    ds.last_modified_date AS submission_last_modified_date,
    ac.current_holder_context,
    ac.stocktake_holder_role,
    ac.org_unit_uid AS stocktake_holder_uid,
    ac.assigned_team_uid,
    ac.holder_context_key,
    rd.tall_id AS business_date_tall_id,
    rd.value_text AS source_business_date_text,
    rd.source_value_count AS business_date_source_value_count,
    CASE
        WHEN rd.value_text ~ '^[0-9]{4}-[0-9]{2}-[0-9]{2}$'
            THEN to_date(rd.value_text, 'YYYY-MM-DD')
    END AS source_business_date
FROM public.data_submission ds
JOIN amdd006_template_scope ts
    ON ts.activity_uid = ds.activity_uid
   AND ts.template_uid = ds.template_uid
LEFT JOIN amdd006_assignment_context ac
    ON ac.assignment_uid = ds.assignment_uid
LEFT JOIN amdd006_root_date_value rd
    ON rd.submission_uid = ds.uid
   AND rd.value_rank = 1
WHERE NOT COALESCE(ds.deleted, false)
  AND ds.deleted_at IS NULL;

CREATE UNIQUE INDEX amdd006_active_submission_uid_idx
    ON amdd006_active_submission (submission_uid);

CREATE TEMP TABLE amdd006_active_detail_event AS
SELECT
    s.*,
    e.event_id,
    e.parent_event_id,
    e.event_type
FROM amdd006_active_submission s
JOIN public.events e
    ON e.submission_uid = s.submission_uid
   AND e.activity_uid = s.activity_uid
   AND e.template_uid = s.template_uid
   AND e.deleted_at IS NULL
WHERE e.parent_event_id IS NOT NULL;

CREATE UNIQUE INDEX amdd006_active_detail_event_idx
    ON amdd006_active_detail_event (event_id);

CREATE TEMP TABLE amdd006_ranked_detail_value AS
SELECT
    de.submission_uid,
    de.event_id,
    fr.field_role,
    tc.tall_id,
    tc.value_text,
    tc.value_number,
    tc.value_ref_uid,
    ov.code AS option_code,
    row_number() OVER (
        PARTITION BY de.submission_uid, de.event_id, fr.field_role
        ORDER BY tc.tall_id DESC
    ) AS value_rank,
    count(*) OVER (
        PARTITION BY de.submission_uid, de.event_id, fr.field_role
    ) AS source_value_count
FROM amdd006_active_detail_event de
JOIN amdd006_field_role fr
    ON fr.field_role IN ('product', 'quantity', 'uom')
JOIN public.tall_canonical tc
    ON tc.submission_uid = de.submission_uid
   AND tc.activity_uid = de.activity_uid
   AND tc.template_uid = de.template_uid
   AND tc.instance_key = de.event_id
   AND tc.canonical_element_id = fr.canonical_element_id
LEFT JOIN public.option_value ov
    ON tc.value_ref_type = 'Option'
   AND ov.uid = tc.value_ref_uid;

CREATE TEMP TABLE amdd006_observed_detail AS
WITH pivoted AS (
    SELECT
        de.*,
        max(v.tall_id) FILTER (
            WHERE v.field_role = 'product' AND v.value_rank = 1
        ) AS product_tall_id,
        max(COALESCE(NULLIF(v.value_text, ''), v.option_code, v.value_ref_uid))
            FILTER (WHERE v.field_role = 'product' AND v.value_rank = 1)
            AS source_category_value,
        max(v.source_value_count) FILTER (
            WHERE v.field_role = 'product' AND v.value_rank = 1
        ) AS product_source_value_count,
        max(v.tall_id) FILTER (
            WHERE v.field_role = 'quantity' AND v.value_rank = 1
        ) AS quantity_tall_id,
        max(v.value_text) FILTER (
            WHERE v.field_role = 'quantity' AND v.value_rank = 1
        ) AS quantity_value_text,
        max(v.value_number) FILTER (
            WHERE v.field_role = 'quantity' AND v.value_rank = 1
        ) AS quantity_value_number,
        max(v.source_value_count) FILTER (
            WHERE v.field_role = 'quantity' AND v.value_rank = 1
        ) AS quantity_source_value_count,
        max(v.tall_id) FILTER (
            WHERE v.field_role = 'uom' AND v.value_rank = 1
        ) AS uom_tall_id,
        max(COALESCE(NULLIF(v.value_text, ''), v.option_code, v.value_ref_uid))
            FILTER (WHERE v.field_role = 'uom' AND v.value_rank = 1)
            AS source_uom_value,
        max(v.source_value_count) FILTER (
            WHERE v.field_role = 'uom' AND v.value_rank = 1
        ) AS uom_source_value_count
    FROM amdd006_active_detail_event de
    LEFT JOIN amdd006_ranked_detail_value v
        ON v.submission_uid = de.submission_uid
       AND v.event_id = de.event_id
    GROUP BY
        de.activity_uid, de.template_uid, de.template_version_uid,
        de.template_version_no, de.submission_uid, de.assignment_uid,
        de.submitting_team_uid, de.submitted_org_unit_uid,
        de.created_by, de.last_modified_by, de.submission_version,
        de.lock_version, de.submission_created_date,
        de.submission_last_modified_date, de.current_holder_context,
        de.stocktake_holder_role, de.stocktake_holder_uid,
        de.assigned_team_uid, de.holder_context_key,
        de.business_date_tall_id, de.source_business_date_text,
        de.business_date_source_value_count, de.source_business_date,
        de.event_id, de.parent_event_id, de.event_type
), parsed AS (
    SELECT
        p.*,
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
    CASE p.source_category_value
        WHEN 'MRDT25' THEN 'mrdt'
        WHEN 'MRDT' THEN 'mrdt'
        WHEN 'DRDT10' THEN 'drdt'
        WHEN 'DRDT' THEN 'drdt'
        WHEN 'ACT20' THEN 'act20'
        WHEN 'ACT40' THEN 'act40'
        WHEN 'ACT60' THEN 'act60'
        WHEN 'ACT80' THEN 'act80'
        WHEN 'ARTINJ' THEN 'artesunate_injection'
        WHEN 'PMQ15MGTape10Tablets' THEN 'primaquine_15mg'
        WHEN 'PMQTape10Tablets' THEN 'primaquine_7_5mg'
        WHEN 'PMQ' THEN 'primaquine_unresolved_strength'
    END AS product_identity,
    CASE p.source_category_value
        WHEN 'MRDT25' THEN 'pack_25'
        WHEN 'MRDT' THEN 'cassette'
        WHEN 'DRDT10' THEN 'pack_10'
        WHEN 'DRDT' THEN 'cassette'
        WHEN 'ACT20' THEN 'act20_course'
        WHEN 'ACT40' THEN 'act40_course'
        WHEN 'ACT60' THEN 'act60_course'
        WHEN 'ACT80' THEN 'act80_course'
        WHEN 'ARTINJ' THEN 'ampoule'
        WHEN 'PMQ15MGTape10Tablets' THEN 'unresolved_primaquine_unit'
        WHEN 'PMQTape10Tablets' THEN 'unresolved_primaquine_unit'
        WHEN 'PMQ' THEN 'unresolved_primaquine_unit'
    END AS submitted_unit_key,
    CASE p.source_category_value
        WHEN 'MRDT25' THEN 'cassette'
        WHEN 'MRDT' THEN 'cassette'
        WHEN 'DRDT10' THEN 'cassette'
        WHEN 'DRDT' THEN 'cassette'
        WHEN 'ACT20' THEN 'act20_course'
        WHEN 'ACT40' THEN 'act40_course'
        WHEN 'ACT60' THEN 'act60_course'
        WHEN 'ACT80' THEN 'act80_course'
        WHEN 'ARTINJ' THEN 'ampoule'
    END AS accepted_base_unit_key,
    CASE p.source_category_value
        WHEN 'MRDT25' THEN 25::numeric
        WHEN 'DRDT10' THEN 10::numeric
        WHEN 'MRDT' THEN 1::numeric
        WHEN 'DRDT' THEN 1::numeric
        WHEN 'ACT20' THEN 1::numeric
        WHEN 'ACT40' THEN 1::numeric
        WHEN 'ACT60' THEN 1::numeric
        WHEN 'ACT80' THEN 1::numeric
        WHEN 'ARTINJ' THEN 1::numeric
    END AS accepted_base_unit_multiplier,
    CASE
        WHEN p.source_category_value IN (
            'PMQ15MGTape10Tablets', 'PMQTape10Tablets', 'PMQ'
        ) THEN 'unit_unresolved'
        WHEN p.source_category_value IN ('MRDT', 'DRDT')
            THEN 'stale_shape_product_uom_review'
        WHEN p.source_category_value IN (
            'MRDT25', 'DRDT10', 'ACT20', 'ACT40', 'ACT60', 'ACT80',
            'ARTINJ'
        ) THEN 'unit_effect_ready'
        ELSE 'product_unresolved'
    END AS unit_readiness_status,
    p.source_uom_value IS NOT NULL AS stale_uom_value_warning_flag
FROM parsed p;

CREATE UNIQUE INDEX amdd006_observed_detail_event_idx
    ON amdd006_observed_detail (event_id);

CREATE TEMP TABLE amdd006_submission_product_candidate AS
SELECT
    activity_uid,
    stocktake_holder_role,
    stocktake_holder_uid,
    assigned_team_uid,
    holder_context_key,
    product_identity,
    source_category_value,
    submitted_unit_key,
    accepted_base_unit_key,
    min(accepted_base_unit_multiplier) AS accepted_base_unit_multiplier,
    min(unit_readiness_status) AS unit_readiness_status,
    submission_uid,
    assignment_uid,
    submitting_team_uid,
    created_by,
    last_modified_by,
    submission_version,
    lock_version,
    submission_created_date,
    submission_last_modified_date,
    source_business_date_text,
    source_business_date,
    business_date_source_value_count,
    count(*) AS detail_rows,
    count(DISTINCT event_id) AS detail_events,
    count(DISTINCT quantity_raw) AS distinct_quantity_values,
    min(quantity_raw) AS min_quantity_raw,
    max(quantity_raw) AS max_quantity_raw,
    sum(quantity_raw) AS current_sum_quantity_raw,
    CASE
        WHEN count(*) = 1 THEN min(quantity_raw)
        WHEN count(DISTINCT quantity_raw) = 1 THEN min(quantity_raw)
    END AS source_preserving_candidate_quantity_raw,
    CASE
        WHEN count(*) = 1 THEN 'single_detail'
        WHEN count(DISTINCT quantity_raw) = 1
            THEN 'repeated_identical_detail'
        ELSE 'repeated_differing_detail_review'
    END AS within_submission_detail_status,
    bool_or(stale_uom_value_warning_flag) AS stale_uom_value_warning_flag,
    array_agg(event_id ORDER BY event_id) AS source_event_ids
FROM amdd006_observed_detail
GROUP BY
    activity_uid, stocktake_holder_role, stocktake_holder_uid,
    assigned_team_uid, holder_context_key, product_identity,
    source_category_value, submitted_unit_key, accepted_base_unit_key,
    submission_uid, assignment_uid, submitting_team_uid,
    created_by, last_modified_by, submission_version, lock_version,
    submission_created_date, submission_last_modified_date,
    source_business_date_text, source_business_date,
    business_date_source_value_count;

CREATE TEMP TABLE amdd006_ranked_candidate AS
SELECT
    c.*,
    CASE
        WHEN c.unit_readiness_status = 'unit_effect_ready'
         AND c.within_submission_detail_status <>
             'repeated_differing_detail_review'
            THEN c.source_preserving_candidate_quantity_raw
               * c.accepted_base_unit_multiplier
    END AS accepted_candidate_base_quantity,
    count(*) OVER (
        PARTITION BY
            activity_uid, holder_context_key, product_identity,
            COALESCE(accepted_base_unit_key, submitted_unit_key)
    ) AS competing_submission_count,
    row_number() OVER (
        PARTITION BY
            activity_uid, holder_context_key, product_identity,
            COALESCE(accepted_base_unit_key, submitted_unit_key)
        ORDER BY
            source_business_date DESC NULLS LAST,
            submission_created_date DESC NULLS LAST,
            submission_uid DESC
    ) AS source_date_created_rank,
    row_number() OVER (
        PARTITION BY
            activity_uid, holder_context_key, product_identity,
            COALESCE(accepted_base_unit_key, submitted_unit_key)
        ORDER BY
            submission_created_date DESC NULLS LAST,
            submission_uid DESC
    ) AS created_rank,
    row_number() OVER (
        PARTITION BY
            activity_uid, holder_context_key, product_identity,
            COALESCE(accepted_base_unit_key, submitted_unit_key)
        ORDER BY
            submission_last_modified_date DESC NULLS LAST,
            submission_uid DESC
    ) AS modified_rank
FROM amdd006_submission_product_candidate c;

CREATE TEMP TABLE amdd006_competing_group AS
SELECT
    activity_uid,
    stocktake_holder_role,
    stocktake_holder_uid,
    holder_context_key,
    product_identity,
    COALESCE(accepted_base_unit_key, submitted_unit_key) AS comparison_unit_key,
    max(competing_submission_count) AS candidate_count,
    count(DISTINCT source_business_date) AS business_date_count,
    count(DISTINCT source_preserving_candidate_quantity_raw)
        AS raw_candidate_quantity_count,
    count(DISTINCT accepted_candidate_base_quantity)
        AS accepted_base_quantity_count,
    count(DISTINCT assignment_uid) AS assignment_count,
    count(DISTINCT submitting_team_uid) AS submitting_team_count,
    count(DISTINCT created_by) AS creator_count,
    bool_or(
        within_submission_detail_status = 'repeated_differing_detail_review'
    ) AS has_differing_repeat_detail,
    bool_or(unit_readiness_status <> 'unit_effect_ready')
        AS has_unit_readiness_issue,
    max(submission_uid) FILTER (WHERE source_date_created_rank = 1)
        AS source_date_selected_submission_uid,
    max(submission_uid) FILTER (WHERE created_rank = 1)
        AS created_selected_submission_uid,
    max(submission_uid) FILTER (WHERE modified_rank = 1)
        AS modified_selected_submission_uid,
    CASE
        WHEN max(competing_submission_count) = 1
            THEN 'single_candidate'
        WHEN bool_or(
            within_submission_detail_status =
                'repeated_differing_detail_review'
        ) THEN 'candidate_contains_differing_repeat_review'
        WHEN count(DISTINCT source_business_date) > 1
            THEN 'multiple_observation_dates'
        WHEN count(DISTINCT source_preserving_candidate_quantity_raw) = 1
            THEN 'same_date_same_raw_quantity'
        ELSE 'same_date_different_raw_quantity'
    END AS competition_status
FROM amdd006_ranked_candidate
GROUP BY
    activity_uid, stocktake_holder_role, stocktake_holder_uid,
    holder_context_key, product_identity,
    COALESCE(accepted_base_unit_key, submitted_unit_key);

CREATE UNIQUE INDEX amdd006_competing_group_idx
    ON amdd006_competing_group (
        activity_uid, holder_context_key, product_identity,
        comparison_unit_key
    );

\echo 'AMDD006-00 source watermark and profile identity'
SELECT
    current_database() AS database_name,
    current_user AS database_user,
    current_setting('TimeZone') AS session_timezone,
    now() AS profile_transaction_time,
    min(submission_created_date) AS submission_created_min,
    max(submission_created_date) AS submission_created_max,
    min(submission_last_modified_date) AS submission_modified_min,
    max(submission_last_modified_date) AS submission_modified_max
FROM amdd006_active_submission;

\echo 'AMDD006-01 submission version, modification, and deletion evidence'
SELECT
    submission_version,
    lock_version,
    submission_last_modified_date <> submission_created_date
        AS modified_after_create,
    last_modified_by IS DISTINCT FROM created_by AS different_modifier,
    count(*) AS submissions
FROM amdd006_active_submission
GROUP BY
    submission_version, lock_version,
    submission_last_modified_date <> submission_created_date,
    last_modified_by IS DISTINCT FROM created_by
ORDER BY submission_version, lock_version, modified_after_create;

SELECT
    submission_uid,
    assignment_uid,
    stocktake_holder_role,
    stocktake_holder_uid,
    created_by,
    last_modified_by,
    submission_version,
    lock_version,
    submission_created_date,
    submission_last_modified_date,
    source_business_date
FROM amdd006_active_submission
WHERE submission_last_modified_date <> submission_created_date
   OR lock_version <> 0
ORDER BY submission_last_modified_date, submission_uid;

SELECT
    COALESCE(deleted, false) AS source_deleted,
    deleted_at IS NOT NULL AS source_deleted_at_present,
    count(*) AS submissions
FROM public.data_submission
WHERE activity_uid = 'JD0PHjVL1r5'
  AND template_uid = 'QBVcGxiko2q'
GROUP BY COALESCE(deleted, false), deleted_at IS NOT NULL;

SELECT table_schema, table_name
FROM information_schema.tables
WHERE table_name ILIKE '%submission%'
  AND (
      table_name ILIKE '%history%'
      OR table_name ILIKE '%revision%'
      OR table_name ILIKE '%version%'
  )
ORDER BY table_schema, table_name;

\echo 'AMDD006-02 submission/detail/date/holder coverage'
SELECT
    s.template_version_no,
    s.stocktake_holder_role,
    s.current_holder_context,
    count(DISTINCT s.submission_uid) AS submissions,
    count(DISTINCT s.submission_uid) FILTER (
        WHERE d.submission_uid IS NULL
    ) AS no_detail_submissions,
    count(DISTINCT d.event_id) AS detail_events,
    count(DISTINCT s.submission_uid) FILTER (
        WHERE s.source_business_date IS NULL
    )
        AS submissions_without_parsed_business_date,
    min(s.source_business_date) AS source_business_date_min,
    max(s.source_business_date) AS source_business_date_max,
    count(DISTINCT s.submission_uid) FILTER (
        WHERE s.business_date_source_value_count <> 1
    )
        AS submissions_without_exactly_one_business_date_value
FROM amdd006_active_submission s
LEFT JOIN amdd006_observed_detail d
    ON d.submission_uid = s.submission_uid
GROUP BY
    s.template_version_no, s.stocktake_holder_role,
    s.current_holder_context
ORDER BY s.template_version_no, s.stocktake_holder_role;

\echo 'AMDD006-03 accepted product/unit readiness at raw detail grain'
SELECT
    stocktake_holder_role,
    source_category_value,
    product_identity,
    submitted_unit_key,
    accepted_base_unit_key,
    accepted_base_unit_multiplier,
    unit_readiness_status,
    stale_uom_value_warning_flag,
    count(*) AS detail_rows,
    count(DISTINCT submission_uid) AS submissions,
    min(quantity_raw) AS min_quantity_raw,
    max(quantity_raw) AS max_quantity_raw,
    count(*) FILTER (WHERE quantity_raw = 0) AS zero_quantity_rows
FROM amdd006_observed_detail
GROUP BY
    stocktake_holder_role, source_category_value, product_identity,
    submitted_unit_key, accepted_base_unit_key,
    accepted_base_unit_multiplier, unit_readiness_status,
    stale_uom_value_warning_flag
ORDER BY stocktake_holder_role, source_category_value;

\echo 'AMDD006-04 repeated product rows inside one submission'
SELECT
    stocktake_holder_role,
    within_submission_detail_status,
    count(*) AS submission_product_candidates,
    count(DISTINCT submission_uid) AS submissions,
    sum(detail_rows) AS source_detail_rows,
    sum(current_sum_quantity_raw) AS current_sum_quantity_raw,
    sum(source_preserving_candidate_quantity_raw)
        AS source_preserving_candidate_quantity_raw,
    sum(current_sum_quantity_raw)
      - sum(source_preserving_candidate_quantity_raw)
        AS sum_minus_single_value_quantity
FROM amdd006_submission_product_candidate
GROUP BY stocktake_holder_role, within_submission_detail_status
ORDER BY stocktake_holder_role, within_submission_detail_status;

SELECT
    stocktake_holder_role,
    source_category_value,
    within_submission_detail_status,
    count(*) AS submission_product_candidates,
    count(DISTINCT submission_uid) AS submissions,
    sum(detail_rows) AS source_detail_rows,
    sum(current_sum_quantity_raw) AS current_sum_quantity_raw,
    sum(source_preserving_candidate_quantity_raw)
        AS source_preserving_candidate_quantity_raw
FROM amdd006_submission_product_candidate
WHERE within_submission_detail_status <> 'single_detail'
GROUP BY
    stocktake_holder_role, source_category_value,
    within_submission_detail_status
ORDER BY
    stocktake_holder_role, source_category_value,
    within_submission_detail_status;

\echo 'AMDD006-05 candidate competition topology'
SELECT
    stocktake_holder_role,
    competition_status,
    count(*) AS holder_product_unit_groups,
    sum(candidate_count) AS submission_candidates,
    max(candidate_count) AS max_candidates,
    count(*) FILTER (WHERE assignment_count > 1) AS cross_assignment_groups,
    count(*) FILTER (WHERE submitting_team_count > 1)
        AS cross_submitting_team_groups,
    count(*) FILTER (WHERE creator_count > 1) AS cross_creator_groups,
    count(*) FILTER (WHERE has_unit_readiness_issue)
        AS unit_readiness_issue_groups
FROM amdd006_competing_group
GROUP BY stocktake_holder_role, competition_status
ORDER BY stocktake_holder_role, competition_status;

SELECT
    g.stocktake_holder_role,
    g.competition_status,
    count(DISTINCT g.holder_context_key) AS holder_contexts,
    count(DISTINCT (
        g.holder_context_key, g.product_identity, g.comparison_unit_key
    )) AS holder_product_unit_groups,
    min(r.source_preserving_candidate_quantity_raw)
        AS min_candidate_quantity_raw,
    max(r.source_preserving_candidate_quantity_raw)
        AS max_candidate_quantity_raw,
    count(*) FILTER (
        WHERE r.source_preserving_candidate_quantity_raw = 0
    ) AS zero_candidate_rows,
    count(DISTINCT r.submission_uid) AS candidate_submissions
FROM amdd006_competing_group g
JOIN amdd006_ranked_candidate r
    ON r.activity_uid = g.activity_uid
   AND r.holder_context_key = g.holder_context_key
   AND r.product_identity = g.product_identity
   AND COALESCE(r.accepted_base_unit_key, r.submitted_unit_key)
       = g.comparison_unit_key
WHERE g.candidate_count > 1
GROUP BY g.stocktake_holder_role, g.competition_status
ORDER BY g.stocktake_holder_role, g.competition_status;

\echo 'AMDD006-06 source-date/created/modified selector disagreements'
SELECT
    stocktake_holder_role,
    competition_status,
    count(*) FILTER (WHERE candidate_count > 1) AS competing_groups,
    count(*) FILTER (
        WHERE candidate_count > 1
          AND source_date_selected_submission_uid
              IS DISTINCT FROM created_selected_submission_uid
    ) AS source_date_vs_created_disagreements,
    count(*) FILTER (
        WHERE candidate_count > 1
          AND source_date_selected_submission_uid
              IS DISTINCT FROM modified_selected_submission_uid
    ) AS source_date_vs_modified_disagreements,
    count(*) FILTER (
        WHERE candidate_count > 1
          AND created_selected_submission_uid
              IS DISTINCT FROM modified_selected_submission_uid
    ) AS created_vs_modified_disagreements
FROM amdd006_competing_group
GROUP BY stocktake_holder_role, competition_status
ORDER BY stocktake_holder_role, competition_status;

\echo 'AMDD006-07 bounded competing/repeat source trace (maximum 100 rows)'
SELECT
    r.stocktake_holder_role,
    r.stocktake_holder_uid,
    r.assigned_team_uid,
    r.holder_context_key,
    r.product_identity,
    r.source_category_value,
    r.submitted_unit_key,
    r.unit_readiness_status,
    r.submission_uid,
    r.assignment_uid,
    r.submitting_team_uid,
    r.created_by,
    r.source_business_date,
    r.submission_created_date,
    r.submission_last_modified_date,
    r.within_submission_detail_status,
    r.source_preserving_candidate_quantity_raw,
    r.current_sum_quantity_raw,
    r.competing_submission_count,
    g.competition_status,
    r.source_event_ids
FROM amdd006_ranked_candidate r
JOIN amdd006_competing_group g
    ON g.activity_uid = r.activity_uid
   AND g.holder_context_key = r.holder_context_key
   AND g.product_identity = r.product_identity
   AND g.comparison_unit_key = COALESCE(
        r.accepted_base_unit_key, r.submitted_unit_key
   )
WHERE r.competing_submission_count > 1
   OR r.within_submission_detail_status <> 'single_detail'
ORDER BY
    r.stocktake_holder_role, r.holder_context_key,
    r.product_identity, r.source_business_date, r.submission_uid
LIMIT 100;

\echo 'AMDD006-08 current selector comparison only'
SELECT
    'current_selected_rows' AS measure,
    count(*)::bigint AS result
FROM supply_work.supply_amdd_stocktake_snapshot_selection
UNION ALL
SELECT
    'current_source_rows',
    count(*)::bigint
FROM supply_work.supply_amdd_stocktake_snapshot_selection_source
UNION ALL
SELECT
    'independent_holder_product_unit_groups',
    count(*)::bigint
FROM amdd006_competing_group
UNION ALL
SELECT
    'independent_submission_product_candidates',
    count(*)::bigint
FROM amdd006_submission_product_candidate;

SELECT
    COALESCE(i.stocktake_holder_role, c.stocktake_holder_role)
        AS stocktake_holder_role,
    i.independent_groups,
    c.current_selected_groups,
    i.independent_groups - c.current_selected_groups AS group_difference
FROM (
    SELECT stocktake_holder_role, count(*) AS independent_groups
    FROM amdd006_competing_group
    GROUP BY stocktake_holder_role
) i
FULL OUTER JOIN (
    SELECT stocktake_holder_role, count(*) AS current_selected_groups
    FROM supply_work.supply_amdd_stocktake_snapshot_selection
    GROUP BY stocktake_holder_role
) c
    ON c.stocktake_holder_role = i.stocktake_holder_role
ORDER BY stocktake_holder_role;

SELECT
    min(snapshot_selection_build_timestamp) AS current_build_timestamp_min,
    max(snapshot_selection_build_timestamp) AS current_build_timestamp_max,
    count(*) FILTER (
        WHERE selected_last_detail_event_created_at IS NOT NULL
    ) AS selected_rows_carrying_transformed_event_time,
    count(*) FILTER (
        WHERE selected_source_category_values IN ('MRDT25', 'DRDT10')
    ) AS selected_pack_category_rows_using_current_bridge
FROM supply_work.supply_amdd_stocktake_snapshot_selection;

\echo 'AMDD006-09 transformed-event fallback impact in current selector'
WITH ranked AS (
    SELECT
        s.*,
        row_number() OVER (
            PARTITION BY
                stocktake_holder_role, stocktake_holder_uid,
                product_key, base_unit_key
            ORDER BY
                source_business_date DESC NULLS LAST,
                submission_last_modified_date DESC NULLS LAST,
                last_detail_event_created_at DESC NULLS LAST,
                submission_uid DESC
        ) AS source_with_event_rank,
        row_number() OVER (
            PARTITION BY
                stocktake_holder_role, stocktake_holder_uid,
                product_key, base_unit_key
            ORDER BY
                source_business_date DESC NULLS LAST,
                submission_last_modified_date DESC NULLS LAST,
                submission_uid DESC
        ) AS source_without_event_rank,
        row_number() OVER (
            PARTITION BY
                stocktake_holder_role, stocktake_holder_uid,
                product_key, base_unit_key
            ORDER BY
                submission_last_modified_date DESC NULLS LAST,
                last_detail_event_created_at DESC NULLS LAST,
                submission_uid DESC
        ) AS modified_with_event_rank,
        row_number() OVER (
            PARTITION BY
                stocktake_holder_role, stocktake_holder_uid,
                product_key, base_unit_key
            ORDER BY
                submission_last_modified_date DESC NULLS LAST,
                submission_uid DESC
        ) AS modified_without_event_rank,
        row_number() OVER (
            PARTITION BY
                stocktake_holder_role, stocktake_holder_uid,
                product_key, base_unit_key
            ORDER BY
                submission_created_date DESC NULLS LAST,
                last_detail_event_created_at DESC NULLS LAST,
                submission_uid DESC
        ) AS created_with_event_rank,
        row_number() OVER (
            PARTITION BY
                stocktake_holder_role, stocktake_holder_uid,
                product_key, base_unit_key
            ORDER BY
                submission_created_date DESC NULLS LAST,
                submission_uid DESC
        ) AS created_without_event_rank
    FROM supply_work.supply_amdd_stocktake_snapshot_selection_source s
), selected AS (
    SELECT
        stocktake_holder_role, stocktake_holder_uid,
        product_key, base_unit_key,
        max(submission_uid) FILTER (
            WHERE source_with_event_rank = 1
        ) AS source_with_event_uid,
        max(submission_uid) FILTER (
            WHERE source_without_event_rank = 1
        ) AS source_without_event_uid,
        max(submission_uid) FILTER (
            WHERE modified_with_event_rank = 1
        ) AS modified_with_event_uid,
        max(submission_uid) FILTER (
            WHERE modified_without_event_rank = 1
        ) AS modified_without_event_uid,
        max(submission_uid) FILTER (
            WHERE created_with_event_rank = 1
        ) AS created_with_event_uid,
        max(submission_uid) FILTER (
            WHERE created_without_event_rank = 1
        ) AS created_without_event_uid
    FROM ranked
    GROUP BY
        stocktake_holder_role, stocktake_holder_uid,
        product_key, base_unit_key
)
SELECT
    count(*) AS current_groups,
    count(*) FILTER (
        WHERE source_with_event_uid IS DISTINCT FROM source_without_event_uid
    ) AS source_date_selections_changed_by_event_time,
    count(*) FILTER (
        WHERE modified_with_event_uid IS DISTINCT FROM modified_without_event_uid
    ) AS modified_selections_changed_by_event_time,
    count(*) FILTER (
        WHERE created_with_event_uid IS DISTINCT FROM created_without_event_uid
    ) AS created_selections_changed_by_event_time
FROM selected;

\echo 'AMDD006-10 technical stop checks; every issue_count must be zero'
WITH checks AS (
    SELECT
        'duplicate_active_submission_uid' AS check_name,
        count(*) AS issue_count
    FROM (
        SELECT submission_uid
        FROM amdd006_active_submission
        GROUP BY submission_uid
        HAVING count(*) > 1
    ) d

    UNION ALL

    SELECT
        'duplicate_detail_event_id',
        count(*)
    FROM (
        SELECT event_id
        FROM amdd006_observed_detail
        GROUP BY event_id
        HAVING count(*) > 1
    ) d

    UNION ALL

    SELECT
        'detail_event_not_conserved',
        abs(
            (SELECT count(*) FROM amdd006_active_detail_event)
            - (SELECT count(*) FROM amdd006_observed_detail)
        )

    UNION ALL

    SELECT
        'detail_missing_product_or_quantity',
        count(*)
    FROM amdd006_observed_detail
    WHERE source_category_value IS NULL
       OR quantity_raw IS NULL

    UNION ALL

    SELECT
        'unresolved_holder_context',
        count(*)
    FROM amdd006_active_submission
    WHERE holder_context_key IS NULL

    UNION ALL

    SELECT
        'submission_without_exactly_one_business_date',
        count(*)
    FROM amdd006_active_submission
    WHERE source_business_date IS NULL
       OR business_date_source_value_count <> 1

    UNION ALL

    SELECT
        'candidate_detail_not_conserved',
        abs(
            (SELECT count(*) FROM amdd006_observed_detail)
            - (
                SELECT COALESCE(sum(detail_rows), 0)
                FROM amdd006_submission_product_candidate
              )
        )

    UNION ALL

    SELECT
        'duplicate_competing_group_grain',
        count(*)
    FROM (
        SELECT
            activity_uid, holder_context_key,
            product_identity, comparison_unit_key
        FROM amdd006_competing_group
        GROUP BY
            activity_uid, holder_context_key,
            product_identity, comparison_unit_key
        HAVING count(*) > 1
    ) d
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
            FROM amdd006_active_submission
            GROUP BY submission_uid
            HAVING count(*) > 1
        ) d

        UNION ALL

        SELECT count(*)
        FROM (
            SELECT event_id
            FROM amdd006_observed_detail
            GROUP BY event_id
            HAVING count(*) > 1
        ) d

        UNION ALL

        SELECT abs(
            (SELECT count(*) FROM amdd006_active_detail_event)
            - (SELECT count(*) FROM amdd006_observed_detail)
        )

        UNION ALL

        SELECT count(*)
        FROM amdd006_observed_detail
        WHERE source_category_value IS NULL OR quantity_raw IS NULL

        UNION ALL

        SELECT count(*)
        FROM amdd006_active_submission
        WHERE holder_context_key IS NULL

        UNION ALL

        SELECT count(*)
        FROM amdd006_active_submission
        WHERE source_business_date IS NULL
           OR business_date_source_value_count <> 1

        UNION ALL

        SELECT abs(
            (SELECT count(*) FROM amdd006_observed_detail)
            - (
                SELECT COALESCE(sum(detail_rows), 0)
                FROM amdd006_submission_product_candidate
              )
        )
    )
    SELECT sum(issue_count) INTO issue_total FROM checks;

    IF issue_total <> 0 THEN
        RAISE EXCEPTION
            'AMDD-006 technical stop-condition failure: % total issues',
            issue_total;
    END IF;
END
$$;

ROLLBACK;
