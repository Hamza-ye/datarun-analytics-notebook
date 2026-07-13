-- RTN-006 read-only evidence for routine receipt coverage, repeated movement
-- representation, period allocation, and multiple top-ups.
--
-- Exact routine scope:
--   activity  OKP7MWeEEZe / malariaunits_hfs
--   template  z0xxGWenaov / hf_receipt_902
--
-- Stocktake comparison scope:
--   activity  c1bnCUk9Ywi / hf_msr
--   template  eKCIxhng48k / wh_stocktake_hf_901
--
-- This script treats existing contracts/materializations as evidence only. It
-- reconstructs source-grain receipt and stocktake candidates from public and
-- accepted reference mappings. Airbyte and transformed-event timestamps are
-- not used as domain chronology. TEMP tables are dropped by ROLLBACK.

\pset null 'NULL'
\pset pager off
\timing on

BEGIN;

\echo 'RTN006-01 source scope, watermarks, and existing object freshness'
WITH source_scope AS (
    SELECT *
    FROM (VALUES
        ('receipt', 'OKP7MWeEEZe', 'z0xxGWenaov'),
        ('stocktake', 'c1bnCUk9Ywi', 'eKCIxhng48k')
    ) p(domain_role, activity_uid, template_uid)
), source_standing AS (
    SELECT
        p.domain_role,
        count(*) FILTER (
            WHERE NOT COALESCE(ds.deleted, false)
              AND ds.deleted_at IS NULL
        ) AS active_submissions,
        count(*) FILTER (
            WHERE COALESCE(ds.deleted, false)
               OR ds.deleted_at IS NOT NULL
        ) AS deleted_submissions,
        min(ds.created_date) FILTER (
            WHERE NOT COALESCE(ds.deleted, false)
              AND ds.deleted_at IS NULL
        ) AS first_server_created_at,
        max(ds.created_date) FILTER (
            WHERE NOT COALESCE(ds.deleted, false)
              AND ds.deleted_at IS NULL
        ) AS latest_server_created_at,
        max(ds.last_modified_date) FILTER (
            WHERE NOT COALESCE(ds.deleted, false)
              AND ds.deleted_at IS NULL
        ) AS latest_server_modified_at
    FROM source_scope p
    JOIN public.data_submission ds
      ON ds.activity_uid = p.activity_uid
     AND ds.template_uid = p.template_uid
    GROUP BY p.domain_role
)
SELECT *
FROM source_standing
ORDER BY domain_role;

SELECT
    (SELECT max(projection_build_timestamp)
     FROM supply_work.supply_routine_stock_product_quantity_projection)
        AS product_projection_built_at,
    (SELECT max(inventory_movement_handoff_build_timestamp)
     FROM supply_work.supply_routine_inventory_movement_handoff)
        AS movement_handoff_built_at,
    (SELECT max(inventory_period_inference_build_timestamp)
     FROM supply_work.supply_routine_inventory_period_inference)
        AS period_inference_built_at,
    (SELECT count(*)
     FROM supply_work.supply_routine_inventory_movement_handoff
     WHERE handoff_row_type = 'receipt_movement')
        AS existing_receipt_handoff_rows,
    (SELECT count(*)
     FROM supply_work.supply_routine_inventory_period_inference
     WHERE receipt_window_status = 'has_receipt_rows')
        AS existing_inference_windows_with_receipts;

CREATE TEMP TABLE rtn006_receipt_submission ON COMMIT DROP AS
WITH receipt_date AS (
    SELECT
        tc.submission_uid,
        max(left(tc.value_text, 10)::date) FILTER (
            WHERE left(tc.value_text, 10) ~ '^\d{4}-\d{2}-\d{2}$'
        ) AS movement_effective_date
    FROM public.tall_canonical tc
    JOIN public.canonical_element ce
      ON ce.id = tc.canonical_element_id
     AND ce.template_uid = tc.template_uid
     AND ce.safe_name = 'dateonly'
    WHERE tc.activity_uid = 'OKP7MWeEEZe'
      AND tc.template_uid = 'z0xxGWenaov'
    GROUP BY tc.submission_uid
), target AS (
    SELECT DISTINCT ON (assignment_uid)
        assignment_uid,
        target_entity_key,
        target_entity_code,
        target_entity_name,
        target_org_unit_code,
        target_org_unit_name
    FROM ref_core.target_list
    WHERE source_authority_key = 'supply_routine_receipt_scope'
    ORDER BY assignment_uid, target_list_key
), source_mu AS (
    SELECT DISTINCT ON (team_uid)
        team_uid,
        right_entity_key AS source_mu_key,
        target_org_unit_code AS source_mu_code,
        target_org_unit_name AS source_mu_name,
        quality_status AS source_mu_status
    FROM ref_core.relationship
    WHERE relationship_type = 'team_position_source_mu_context'
      AND source_authority = 'supply_routine_receipt_source_mu_context'
      AND activity_uid = 'OKP7MWeEEZe'
      AND template_uid = 'z0xxGWenaov'
    ORDER BY team_uid, relationship_key
)
SELECT
    ds.uid AS submission_uid,
    ds.assignment_uid,
    ds.team_uid,
    ds.team_code,
    ds.org_unit_uid,
    ds.org_unit_code,
    ds.org_unit_name,
    ds.created_by,
    ds.created_date,
    ds.last_modified_date,
    ds.start_entry_time,
    ds.finished_entry_time,
    extract(epoch FROM ds.finished_entry_time - ds.start_entry_time)
        AS entry_duration_seconds,
    ds.template_version_no,
    rd.movement_effective_date,
    date_trunc('month', rd.movement_effective_date)::date AS movement_month,
    t.target_entity_key AS target_hf_key,
    COALESCE(t.target_entity_code, t.target_org_unit_code) AS target_hf_code,
    COALESCE(t.target_entity_name, t.target_org_unit_name) AS target_hf_name,
    mu.source_mu_key,
    mu.source_mu_code,
    mu.source_mu_name,
    mu.source_mu_status,
    lower(concat_ws(
        ' ',
        ds.team_code,
        ds.org_unit_code,
        ds.org_unit_name,
        t.target_entity_code,
        t.target_entity_name,
        t.target_org_unit_code,
        t.target_org_unit_name
    )) ~ '(test|train|training|demo|dummy|تجرب|اختبار|تدريب)'
        AS test_training_name_signal
FROM public.data_submission ds
LEFT JOIN receipt_date rd ON rd.submission_uid = ds.uid
LEFT JOIN target t ON t.assignment_uid = ds.assignment_uid
LEFT JOIN source_mu mu ON mu.team_uid = ds.team_uid
WHERE ds.activity_uid = 'OKP7MWeEEZe'
  AND ds.template_uid = 'z0xxGWenaov'
  AND NOT COALESCE(ds.deleted, false)
  AND ds.deleted_at IS NULL;

CREATE TEMP TABLE rtn006_receipt_detail ON COMMIT DROP AS
WITH detail_value AS (
    SELECT
        s.submission_uid,
        s.target_hf_key,
        s.target_hf_code,
        s.target_hf_name,
        s.source_mu_key,
        s.source_mu_code,
        s.source_mu_name,
        s.created_by,
        s.created_date,
        s.last_modified_date,
        s.movement_effective_date,
        s.movement_month,
        e.event_id,
        max(COALESCE(ov.code, tc.value_text, tc.value_ref_uid)) FILTER (
            WHERE ce.safe_name = 'wh_category'
        ) AS source_category,
        max(tc.value_number) FILTER (
            WHERE ce.safe_name = 'wh_quantity'
        ) AS quantity_raw
    FROM rtn006_receipt_submission s
    JOIN public.events e
      ON e.submission_uid = s.submission_uid
     AND e.activity_uid = 'OKP7MWeEEZe'
     AND e.template_uid = 'z0xxGWenaov'
     AND e.parent_event_id IS NOT NULL
     AND e.deleted_at IS NULL
    LEFT JOIN public.tall_canonical tc
      ON tc.submission_uid = s.submission_uid
     AND tc.activity_uid = 'OKP7MWeEEZe'
     AND tc.template_uid = 'z0xxGWenaov'
     AND tc.instance_key = e.event_id
    LEFT JOIN public.canonical_element ce
      ON ce.id = tc.canonical_element_id
     AND ce.template_uid = tc.template_uid
    LEFT JOIN public.option_value ov
      ON ce.safe_name = 'wh_category'
     AND tc.value_ref_type = 'Option'
     AND ov.uid = tc.value_ref_uid
    GROUP BY
        s.submission_uid,
        s.target_hf_key,
        s.target_hf_code,
        s.target_hf_name,
        s.source_mu_key,
        s.source_mu_code,
        s.source_mu_name,
        s.created_by,
        s.created_date,
        s.last_modified_date,
        s.movement_effective_date,
        s.movement_month,
        e.event_id
)
SELECT
    d.*,
    b.product_key,
    b.product_family,
    CASE WHEN b.product_key IN ('primaquine_15mg', 'primaquine_7_5mg')
        THEN 'strip_10_tablets' ELSE b.submitted_unit_key END
        AS submitted_unit_key,
    CASE WHEN b.product_key IN ('primaquine_15mg', 'primaquine_7_5mg')
        THEN 'tablet' ELSE b.base_unit_key END AS base_unit_key,
    CASE WHEN b.product_key IN ('primaquine_15mg', 'primaquine_7_5mg')
        THEN 10::numeric ELSE b.base_unit_multiplier END
        AS base_unit_multiplier,
    b.rule_status AS bridge_rule_status,
    d.quantity_raw * CASE
        WHEN b.product_key IN ('primaquine_15mg', 'primaquine_7_5mg')
            THEN 10::numeric
        ELSE b.base_unit_multiplier
    END AS base_unit_quantity,
    CASE
        WHEN b.source_category_value IS NULL THEN 'unmapped_product'
        WHEN b.rule_status NOT IN ('valid', 'valid_with_warning')
            THEN 'bridge_not_eligible'
        WHEN d.quantity_raw IS NULL THEN 'missing_quantity'
        WHEN d.quantity_raw < 0 THEN 'negative_receipt_quantity'
        WHEN d.quantity_raw = 0 THEN 'zero_receipt_quantity_warning'
        ELSE 'eligible_positive_movement'
    END AS rtn006_quantity_status
FROM detail_value d
LEFT JOIN supply_work.supply_product_unit_bridge b
  ON b.source_system = 'datarun_public'
 AND b.source_category_value = d.source_category
 AND b.source_quantity_context = 'movement_quantity';

CREATE TEMP TABLE rtn006_receipt_product_submission ON COMMIT DROP AS
SELECT
    d.submission_uid,
    min(d.target_hf_key) AS target_hf_key,
    min(d.target_hf_code) AS target_hf_code,
    min(d.target_hf_name) AS target_hf_name,
    min(d.source_mu_key) AS source_mu_key,
    min(d.source_mu_code) AS source_mu_code,
    min(d.source_mu_name) AS source_mu_name,
    min(d.created_by) AS created_by,
    min(d.created_date) AS created_date,
    max(d.last_modified_date) AS last_modified_date,
    min(d.movement_effective_date) AS movement_effective_date,
    min(d.movement_month) AS movement_month,
    d.product_key,
    min(d.product_family) AS product_family,
    min(d.base_unit_key) AS base_unit_key,
    count(*) AS product_detail_rows,
    count(DISTINCT d.quantity_raw) AS distinct_raw_quantities,
    sum(d.quantity_raw) AS submission_product_raw_quantity,
    sum(d.base_unit_quantity) AS submission_product_base_unit_quantity,
    array_agg(d.event_id ORDER BY d.event_id) AS source_event_ids,
    CASE
        WHEN bool_and(d.rtn006_quantity_status = 'eligible_positive_movement')
            THEN 'eligible_positive_movement'
        WHEN bool_and(d.rtn006_quantity_status IN (
            'eligible_positive_movement',
            'zero_receipt_quantity_warning'
        )) THEN 'eligible_with_zero_warning'
        ELSE string_agg(DISTINCT d.rtn006_quantity_status, ','
            ORDER BY d.rtn006_quantity_status)
    END AS submission_product_status
FROM rtn006_receipt_detail d
GROUP BY d.submission_uid, d.product_key;

CREATE TEMP TABLE rtn006_receipt_submission_shape ON COMMIT DROP AS
SELECT
    s.*,
    count(p.product_key) AS product_count,
    count(*) FILTER (WHERE p.product_detail_rows > 1)
        AS products_with_repeated_lines,
    count(*) FILTER (
        WHERE p.submission_product_status = 'eligible_positive_movement'
    ) AS eligible_positive_products,
    count(*) FILTER (
        WHERE p.submission_product_status = 'eligible_with_zero_warning'
    ) AS zero_warning_products,
    count(*) FILTER (
        WHERE p.submission_product_status LIKE '%primaquine%'
    ) AS primaquine_products,
    string_agg(
        COALESCE(p.product_key, 'UNMAPPED') || ':' ||
        COALESCE(p.submission_product_raw_quantity::text, 'NULL'),
        '|' ORDER BY COALESCE(p.product_key, 'UNMAPPED')
    ) AS raw_quantity_fingerprint
FROM rtn006_receipt_submission s
LEFT JOIN rtn006_receipt_product_submission p
  ON p.submission_uid = s.submission_uid
GROUP BY
    s.submission_uid,
    s.assignment_uid,
    s.team_uid,
    s.team_code,
    s.org_unit_uid,
    s.org_unit_code,
    s.org_unit_name,
    s.created_by,
    s.created_date,
    s.last_modified_date,
    s.start_entry_time,
    s.finished_entry_time,
    s.entry_duration_seconds,
    s.template_version_no,
    s.movement_effective_date,
    s.movement_month,
    s.target_hf_key,
    s.target_hf_code,
    s.target_hf_name,
    s.source_mu_key,
    s.source_mu_code,
    s.source_mu_name,
    s.source_mu_status,
    s.test_training_name_signal;

\echo 'RTN006-02 configured receipt scope versus observed receipt participation'
WITH expected AS (
    SELECT
        count(DISTINCT assignment_uid) AS configured_assignments,
        count(DISTINCT target_entity_key) AS configured_target_hfs
    FROM ref_core.target_list
    WHERE source_authority_key = 'supply_routine_receipt_scope'
)
SELECT
    e.configured_assignments,
    e.configured_target_hfs,
    count(DISTINCT s.assignment_uid) AS assignments_with_any_receipt,
    count(DISTINCT s.target_hf_key) AS target_hfs_with_any_receipt,
    count(DISTINCT s.team_uid) AS submitting_teams,
    count(DISTINCT s.source_mu_key) AS source_mu_contexts,
    count(*) FILTER (WHERE s.target_hf_key IS NULL)
        AS submissions_missing_target_hf,
    count(*) FILTER (WHERE s.source_mu_key IS NULL)
        AS submissions_missing_source_mu,
    count(*) FILTER (WHERE s.movement_effective_date IS NULL)
        AS submissions_missing_movement_date
FROM expected e
CROSS JOIN rtn006_receipt_submission s
GROUP BY e.configured_assignments, e.configured_target_hfs;

SELECT
    submission_uid,
    assignment_uid,
    team_uid,
    org_unit_uid,
    org_unit_code,
    org_unit_name,
    movement_effective_date,
    created_date
FROM rtn006_receipt_submission
WHERE target_hf_key IS NULL
   OR source_mu_key IS NULL
   OR movement_effective_date IS NULL
ORDER BY created_date, submission_uid;

\echo 'RTN006-03 receipt submissions by movement month and entry latency'
SELECT
    movement_month,
    count(*) AS submissions,
    count(DISTINCT target_hf_key) AS target_hfs,
    count(DISTINCT source_mu_key) AS source_mus,
    min(movement_effective_date) AS first_movement_date,
    max(movement_effective_date) AS last_movement_date,
    count(*) FILTER (
        WHERE created_date::date < movement_effective_date
    ) AS entered_before_effective_date,
    count(*) FILTER (
        WHERE created_date::date = movement_effective_date
    ) AS entered_on_effective_date,
    count(*) FILTER (
        WHERE created_date::date > movement_effective_date
    ) AS entered_after_effective_date,
    percentile_cont(0.50) WITHIN GROUP (
        ORDER BY created_date::date - movement_effective_date
    ) AS median_entry_delay_days,
    max(created_date::date - movement_effective_date)
        AS max_entry_delay_days
FROM rtn006_receipt_submission
GROUP BY movement_month
ORDER BY movement_month;

\echo 'RTN006-04 product/unit/quantity standing from fresh source detail'
SELECT
    COALESCE(product_key, 'UNMAPPED') AS product_key,
    COALESCE(submitted_unit_key, 'UNMAPPED') AS submitted_unit_key,
    COALESCE(base_unit_key, 'UNMAPPED') AS base_unit_key,
    rtn006_quantity_status,
    count(*) AS detail_rows,
    count(DISTINCT submission_uid) AS submissions,
    count(DISTINCT target_hf_key) AS target_hfs,
    count(*) FILTER (WHERE quantity_raw = 0) AS zero_rows,
    count(*) FILTER (WHERE quantity_raw < 0) AS negative_rows,
    min(quantity_raw) AS min_raw_quantity,
    percentile_cont(0.50) WITHIN GROUP (ORDER BY quantity_raw)
        AS median_raw_quantity,
    percentile_cont(0.95) WITHIN GROUP (ORDER BY quantity_raw)
        AS p95_raw_quantity,
    max(quantity_raw) AS max_raw_quantity,
    sum(quantity_raw) AS raw_quantity
FROM rtn006_receipt_detail
GROUP BY
    COALESCE(product_key, 'UNMAPPED'),
    COALESCE(submitted_unit_key, 'UNMAPPED'),
    COALESCE(base_unit_key, 'UNMAPPED'),
    rtn006_quantity_status
ORDER BY product_key, rtn006_quantity_status;

\echo 'RTN006-05 repeated product lines inside one receipt submission'
SELECT
    count(*) AS submission_product_groups,
    count(*) FILTER (WHERE product_detail_rows = 1) AS one_line_groups,
    count(*) FILTER (WHERE product_detail_rows > 1) AS repeated_line_groups,
    count(*) FILTER (
        WHERE product_detail_rows > 1 AND distinct_raw_quantities = 1
    ) AS repeated_same_quantity_groups,
    count(*) FILTER (
        WHERE product_detail_rows > 1 AND distinct_raw_quantities > 1
    ) AS repeated_different_quantity_groups,
    max(product_detail_rows) AS max_lines_one_submission_product
FROM rtn006_receipt_product_submission;

SELECT
    submission_uid,
    movement_effective_date,
    target_hf_code,
    product_key,
    product_detail_rows,
    distinct_raw_quantities,
    submission_product_raw_quantity,
    source_event_ids
FROM rtn006_receipt_product_submission
WHERE product_detail_rows > 1
ORDER BY product_detail_rows DESC, submission_uid, product_key;

\echo 'RTN006-06 multiple receipt submissions/top-ups per HF and month'
WITH hf_month AS (
    SELECT
        target_hf_key,
        movement_month,
        count(*) AS submissions,
        count(DISTINCT movement_effective_date) AS movement_dates,
        count(DISTINCT source_mu_key) AS source_mus
    FROM rtn006_receipt_submission
    WHERE target_hf_key IS NOT NULL
      AND movement_month IS NOT NULL
    GROUP BY target_hf_key, movement_month
)
SELECT
    count(*) AS hf_months_with_receipts,
    count(*) FILTER (WHERE submissions = 1) AS hf_months_one_submission,
    count(*) FILTER (WHERE submissions > 1) AS hf_months_multiple_submissions,
    count(*) FILTER (
        WHERE submissions > 1 AND movement_dates > 1
    ) AS hf_months_multiple_movement_dates,
    count(*) FILTER (
        WHERE submissions > 1 AND movement_dates = 1
    ) AS hf_months_same_movement_date,
    count(*) FILTER (WHERE source_mus > 1) AS hf_months_multiple_source_mus,
    max(submissions) AS max_submissions_one_hf_month
FROM hf_month;

\echo 'RTN006-07 exact same-HF/date/payload collision candidates'
CREATE TEMP TABLE rtn006_collision ON COMMIT DROP AS
SELECT
    target_hf_key,
    movement_effective_date,
    raw_quantity_fingerprint,
    count(*) AS submissions,
    count(DISTINCT created_by) AS creators,
    min(created_date) AS first_created_at,
    max(created_date) AS last_created_at,
    array_agg(submission_uid ORDER BY created_date, submission_uid)
        AS submission_uids
FROM rtn006_receipt_submission_shape
WHERE target_hf_key IS NOT NULL
  AND movement_effective_date IS NOT NULL
  AND raw_quantity_fingerprint IS NOT NULL
GROUP BY
    target_hf_key,
    movement_effective_date,
    raw_quantity_fingerprint;

SELECT
    count(*) FILTER (WHERE submissions > 1) AS collision_groups,
    sum(submissions) FILTER (WHERE submissions > 1)
        AS submissions_in_collision_groups,
    count(*) FILTER (
        WHERE submissions > 1 AND creators = 1
    ) AS collision_groups_one_creator,
    max(submissions) AS max_submissions_one_collision,
    max(last_created_at - first_created_at) FILTER (WHERE submissions > 1)
        AS max_collision_creation_span
FROM rtn006_collision;

SELECT *
FROM (
    SELECT
        target_hf_key,
        movement_effective_date,
        raw_quantity_fingerprint,
        submissions,
        creators,
        first_created_at,
        last_created_at,
        submission_uids
    FROM rtn006_collision
    WHERE submissions > 1
    ORDER BY submissions DESC, movement_effective_date, target_hf_key
) c;

\echo 'RTN006-08 transparent testing/training and entry-shape signals'
SELECT
    count(*) AS submissions,
    count(*) FILTER (WHERE test_training_name_signal)
        AS test_training_name_signals,
    count(*) FILTER (WHERE entry_duration_seconds <= 60)
        AS entry_duration_le_60_seconds,
    count(*) FILTER (WHERE product_count = 0) AS no_product_submissions,
    count(*) FILTER (WHERE product_count = 1) AS one_product_submissions,
    count(*) FILTER (WHERE product_count > 1) AS multi_product_submissions,
    count(*) FILTER (WHERE products_with_repeated_lines > 0)
        AS submissions_with_repeated_product_lines,
    count(*) FILTER (
        WHERE EXISTS (
            SELECT 1
            FROM rtn006_receipt_product_submission p
            WHERE p.submission_uid =
                rtn006_receipt_submission_shape.submission_uid
              AND p.submission_product_raw_quantity = 1
        )
    ) AS submissions_containing_quantity_one,
    count(DISTINCT created_by) AS creators,
    count(DISTINCT target_hf_key) AS target_hfs
FROM rtn006_receipt_submission_shape;

-- Reconstruct an ADR-004/ADR-005-compatible stocktake comparison set. Only
-- products with accepted cross-context units enter receipt-window arithmetic.
CREATE TEMP TABLE rtn006_stocktake_candidate ON COMMIT DROP AS
WITH stocktake_date AS (
    SELECT
        tc.submission_uid,
        max(left(tc.value_text, 10)::date) FILTER (
            WHERE left(tc.value_text, 10) ~ '^\d{4}-\d{2}-\d{2}$'
        ) AS selected_period_date
    FROM public.tall_canonical tc
    JOIN public.canonical_element ce
      ON ce.id = tc.canonical_element_id
     AND ce.template_uid = tc.template_uid
     AND ce.safe_name = 'dateonly'
    WHERE tc.activity_uid = 'c1bnCUk9Ywi'
      AND tc.template_uid = 'eKCIxhng48k'
    GROUP BY tc.submission_uid
), target AS (
    SELECT DISTINCT ON (assignment_uid)
        assignment_uid,
        target_entity_key,
        target_entity_code,
        target_entity_name,
        target_org_unit_code,
        target_org_unit_name
    FROM ref_core.target_list
    WHERE source_authority_key = 'supply_hf_stocktake_reporting_scope'
    ORDER BY assignment_uid, target_list_key
), detail AS (
    SELECT
        ds.uid AS submission_uid,
        ds.created_date,
        t.target_entity_key AS target_hf_key,
        COALESCE(t.target_entity_code, t.target_org_unit_code)
            AS target_hf_code,
        date_trunc('month', sd.selected_period_date)::date
            AS business_month,
        e.event_id,
        max(COALESCE(ov.code, tc.value_text, tc.value_ref_uid)) FILTER (
            WHERE ce.safe_name = 'wh_category_hf'
        ) AS source_category,
        max(tc.value_number) FILTER (
            WHERE ce.safe_name = 'wh_quantity'
        ) AS quantity_raw
    FROM public.data_submission ds
    JOIN stocktake_date sd ON sd.submission_uid = ds.uid
    LEFT JOIN target t ON t.assignment_uid = ds.assignment_uid
    JOIN public.events e
      ON e.submission_uid = ds.uid
     AND e.activity_uid = 'c1bnCUk9Ywi'
     AND e.template_uid = 'eKCIxhng48k'
     AND e.parent_event_id IS NOT NULL
     AND e.deleted_at IS NULL
    LEFT JOIN public.tall_canonical tc
      ON tc.submission_uid = ds.uid
     AND tc.activity_uid = 'c1bnCUk9Ywi'
     AND tc.template_uid = 'eKCIxhng48k'
     AND tc.instance_key = e.event_id
    LEFT JOIN public.canonical_element ce
      ON ce.id = tc.canonical_element_id
     AND ce.template_uid = tc.template_uid
    LEFT JOIN public.option_value ov
      ON ce.safe_name = 'wh_category_hf'
     AND tc.value_ref_type = 'Option'
     AND ov.uid = tc.value_ref_uid
    WHERE ds.activity_uid = 'c1bnCUk9Ywi'
      AND ds.template_uid = 'eKCIxhng48k'
      AND NOT COALESCE(ds.deleted, false)
      AND ds.deleted_at IS NULL
    GROUP BY
        ds.uid,
        ds.created_date,
        t.target_entity_key,
        COALESCE(t.target_entity_code, t.target_org_unit_code),
        date_trunc('month', sd.selected_period_date)::date,
        e.event_id
), mapped AS (
    SELECT
        d.*,
        b.product_key,
        CASE WHEN b.product_key IN ('primaquine_15mg', 'primaquine_7_5mg')
            THEN 'tablet' ELSE b.base_unit_key END AS base_unit_key,
        d.quantity_raw * CASE
            WHEN b.product_key IN ('primaquine_15mg', 'primaquine_7_5mg')
                THEN 1::numeric
            ELSE b.base_unit_multiplier
        END AS base_unit_quantity
    FROM detail d
    LEFT JOIN supply_work.supply_product_unit_bridge b
      ON b.source_system = 'datarun_public'
     AND b.source_category_value = d.source_category
     AND b.source_quantity_context = 'stocktake_balance'
    WHERE b.product_key IS NOT NULL
), candidate AS (
    SELECT
        target_hf_key,
        min(target_hf_code) AS target_hf_code,
        product_key,
        min(base_unit_key) AS base_unit_key,
        business_month,
        submission_uid,
        min(created_date) AS created_date,
        count(*) AS product_detail_rows,
        count(DISTINCT base_unit_quantity) AS distinct_quantities,
        CASE
            WHEN count(DISTINCT base_unit_quantity) = 1
                THEN min(base_unit_quantity)
        END AS defensible_quantity
    FROM mapped
    WHERE target_hf_key IS NOT NULL
      AND product_key IS NOT NULL
      AND business_month IS NOT NULL
      AND base_unit_quantity IS NOT NULL
    GROUP BY
        target_hf_key,
        product_key,
        business_month,
        submission_uid
)
SELECT
    c.*,
    CASE
        WHEN c.business_month >= date_trunc('month', CURRENT_DATE)::date
            THEN 'future_or_in_progress_period'
        WHEN c.created_date <
            c.business_month::timestamp + interval '1 month - 1 day'
            THEN 'pre_final_day_excluded'
        WHEN c.defensible_quantity IS NULL
            THEN 'within_submission_ambiguous_excluded'
        ELSE 'time_and_within_submission_eligible'
    END AS candidate_status
FROM candidate c;

CREATE TEMP TABLE rtn006_stocktake_month ON COMMIT DROP AS
WITH eligible AS (
    SELECT *
    FROM rtn006_stocktake_candidate
    WHERE candidate_status = 'time_and_within_submission_eligible'
), grouped AS (
    SELECT
        target_hf_key,
        min(target_hf_code) AS target_hf_code,
        product_key,
        min(base_unit_key) AS base_unit_key,
        business_month,
        count(*) AS candidate_submissions,
        count(DISTINCT defensible_quantity) AS distinct_candidate_quantities,
        min(defensible_quantity) AS stable_quantity,
        array_agg(submission_uid ORDER BY created_date, submission_uid)
            AS submission_uids
    FROM eligible
    GROUP BY target_hf_key, product_key, business_month
)
SELECT
    *,
    CASE
        WHEN distinct_candidate_quantities = 1
            THEN 'eligible_stable_monthly_observation'
        ELSE 'competing_different_quantities_excluded'
    END AS monthly_status
FROM grouped;

CREATE TEMP TABLE rtn006_consecutive_pair ON COMMIT DROP AS
WITH eligible AS (
    SELECT *
    FROM rtn006_stocktake_month
    WHERE monthly_status = 'eligible_stable_monthly_observation'
), sequenced AS (
    SELECT
        e.*,
        lag(business_month) OVER (
            PARTITION BY target_hf_key, product_key
            ORDER BY business_month
        ) AS previous_business_month,
        lag(stable_quantity) OVER (
            PARTITION BY target_hf_key, product_key
            ORDER BY business_month
        ) AS previous_quantity
    FROM eligible e
)
SELECT *
FROM sequenced
WHERE business_month =
    (previous_business_month + interval '1 month')::date;

CREATE TEMP TABLE rtn006_window ON COMMIT DROP AS
SELECT
    p.target_hf_key,
    p.target_hf_code,
    p.product_key,
    p.base_unit_key,
    p.previous_business_month,
    p.business_month,
    p.previous_quantity,
    p.stable_quantity AS current_quantity,
    count(r.submission_uid) AS receipt_submission_products,
    count(DISTINCT r.submission_uid) AS receipt_submissions,
    count(DISTINCT r.submission_uid) FILTER (
        WHERE r.submission_product_base_unit_quantity > 0
    ) AS positive_receipt_submissions,
    count(r.submission_uid) FILTER (
        WHERE r.submission_product_base_unit_quantity = 0
    ) AS zero_effect_receipt_products,
    count(DISTINCT r.movement_effective_date) AS receipt_movement_dates,
    COALESCE(sum(r.submission_product_base_unit_quantity), 0)
        AS recorded_receipt_quantity,
    COALESCE(
        array_agg(r.submission_uid ORDER BY r.movement_effective_date,
            r.submission_uid) FILTER (WHERE r.submission_uid IS NOT NULL),
        ARRAY[]::text[]
    ) AS receipt_submission_uids
FROM rtn006_consecutive_pair p
LEFT JOIN rtn006_receipt_product_submission r
  ON r.target_hf_key = p.target_hf_key
 AND r.product_key = p.product_key
 AND r.movement_effective_date >
    (p.previous_business_month + interval '1 month - 1 day')::date
 AND r.movement_effective_date <=
    (p.business_month + interval '1 month - 1 day')::date
 AND r.submission_product_status IN (
    'eligible_positive_movement',
    'eligible_with_zero_warning'
 )
GROUP BY
    p.target_hf_key,
    p.target_hf_code,
    p.product_key,
    p.base_unit_key,
    p.previous_business_month,
    p.business_month,
    p.previous_quantity,
    p.stable_quantity;

\echo 'RTN006-09 fresh consecutive stocktake-window receipt coverage'
SELECT
    count(*) AS consecutive_windows,
    count(*) FILTER (WHERE receipt_submissions = 0)
        AS windows_without_recorded_receipt,
    count(*) FILTER (WHERE receipt_submissions > 0)
        AS windows_with_recorded_receipt,
    count(*) FILTER (WHERE positive_receipt_submissions > 0)
        AS windows_with_positive_receipt,
    count(*) FILTER (
        WHERE receipt_submissions > 0
          AND positive_receipt_submissions = 0
    ) AS windows_with_zero_effect_receipt_only,
    count(*) FILTER (WHERE receipt_submissions > 1)
        AS windows_with_multiple_receipt_submissions,
    count(*) FILTER (
        WHERE current_quantity > previous_quantity
          AND receipt_submissions = 0
    ) AS stock_increase_without_recorded_receipt,
    count(*) FILTER (
        WHERE previous_quantity + recorded_receipt_quantity
            < current_quantity
    ) AS negative_apparent_consumption_windows,
    sum(recorded_receipt_quantity) AS recorded_receipt_quantity
FROM rtn006_window;

SELECT
    product_key,
    count(*) AS consecutive_windows,
    count(*) FILTER (WHERE receipt_submissions = 0)
        AS windows_without_recorded_receipt,
    count(*) FILTER (WHERE receipt_submissions > 0)
        AS windows_with_recorded_receipt,
    count(*) FILTER (WHERE positive_receipt_submissions > 0)
        AS windows_with_positive_receipt,
    count(*) FILTER (
        WHERE receipt_submissions > 0
          AND positive_receipt_submissions = 0
    ) AS windows_with_zero_effect_receipt_only,
    count(*) FILTER (WHERE receipt_submissions > 1)
        AS windows_with_multiple_receipt_submissions,
    count(*) FILTER (
        WHERE current_quantity > previous_quantity
          AND receipt_submissions = 0
    ) AS stock_increase_without_recorded_receipt,
    count(*) FILTER (
        WHERE previous_quantity + recorded_receipt_quantity
            < current_quantity
    ) AS negative_apparent_consumption_windows,
    sum(recorded_receipt_quantity) AS recorded_receipt_quantity
FROM rtn006_window
GROUP BY product_key
ORDER BY product_key;

\echo 'RTN006-10 receipt product utilization by eligible consecutive window'
WITH eligible_receipt AS (
    SELECT *
    FROM rtn006_receipt_product_submission
    WHERE submission_product_status IN (
        'eligible_positive_movement',
        'eligible_with_zero_warning'
    )
), matched AS (
    SELECT
        r.*,
        m.target_hf_key IS NOT NULL AS has_current_monthly_observation,
        w.target_hf_key IS NOT NULL AS matched_consecutive_window,
        CASE
            WHEN r.target_hf_key IS NULL THEN 'unresolved_target_hf'
            WHEN r.movement_effective_date IS NULL THEN 'missing_movement_date'
            WHEN m.target_hf_key IS NULL
                THEN 'no_eligible_current_month_observation'
            WHEN w.target_hf_key IS NULL
                THEN 'no_eligible_consecutive_previous_observation'
            ELSE 'matched_eligible_consecutive_window'
        END AS allocation_status
    FROM eligible_receipt r
    LEFT JOIN rtn006_stocktake_month m
      ON m.target_hf_key = r.target_hf_key
     AND m.product_key = r.product_key
     AND m.business_month = r.movement_month
     AND m.monthly_status = 'eligible_stable_monthly_observation'
    LEFT JOIN rtn006_window w
      ON w.target_hf_key = r.target_hf_key
     AND w.product_key = r.product_key
     AND r.movement_effective_date >
        (w.previous_business_month + interval '1 month - 1 day')::date
     AND r.movement_effective_date <=
        (w.business_month + interval '1 month - 1 day')::date
)
SELECT
    count(*) AS eligible_receipt_submission_products,
    count(*) FILTER (WHERE matched_consecutive_window)
        AS matched_to_consecutive_window,
    count(*) FILTER (WHERE NOT matched_consecutive_window)
        AS not_matched_to_consecutive_window,
    count(DISTINCT submission_uid) AS eligible_receipt_submissions,
    count(DISTINCT submission_uid) FILTER (WHERE matched_consecutive_window)
        AS submissions_used_by_any_consecutive_window,
    sum(submission_product_base_unit_quantity)
        AS eligible_receipt_quantity,
    sum(submission_product_base_unit_quantity) FILTER (
        WHERE matched_consecutive_window
    ) AS quantity_used_by_consecutive_windows
FROM matched;

WITH eligible_receipt AS (
    SELECT *
    FROM rtn006_receipt_product_submission
    WHERE submission_product_status IN (
        'eligible_positive_movement',
        'eligible_with_zero_warning'
    )
), classified AS (
    SELECT
        r.*,
        CASE
            WHEN r.target_hf_key IS NULL THEN 'unresolved_target_hf'
            WHEN r.movement_effective_date IS NULL THEN 'missing_movement_date'
            WHEN m.target_hf_key IS NULL
                THEN 'no_eligible_current_month_observation'
            WHEN p.target_hf_key IS NULL
                THEN 'no_eligible_consecutive_previous_observation'
            ELSE 'matched_eligible_consecutive_window'
        END AS allocation_status
    FROM eligible_receipt r
    LEFT JOIN rtn006_stocktake_month m
      ON m.target_hf_key = r.target_hf_key
     AND m.product_key = r.product_key
     AND m.business_month = r.movement_month
     AND m.monthly_status = 'eligible_stable_monthly_observation'
    LEFT JOIN rtn006_consecutive_pair p
      ON p.target_hf_key = r.target_hf_key
     AND p.product_key = r.product_key
     AND p.business_month = r.movement_month
)
SELECT
    allocation_status,
    count(*) AS receipt_submission_products,
    count(DISTINCT submission_uid) AS receipt_submissions,
    count(DISTINCT target_hf_key) AS target_hfs,
    sum(submission_product_base_unit_quantity) AS base_unit_quantity
FROM classified
GROUP BY allocation_status
ORDER BY allocation_status;

\echo 'RTN006-11 allocation-boundary equivalence and collision impact'
SELECT
    count(*) AS windows,
    count(*) FILTER (
        WHERE receipt_submission_products <> (
            SELECT count(*)
            FROM rtn006_receipt_product_submission r
            WHERE r.target_hf_key = w.target_hf_key
              AND r.product_key = w.product_key
              AND r.movement_month = w.business_month
              AND r.submission_product_status IN (
                'eligible_positive_movement',
                'eligible_with_zero_warning'
              )
        )
    ) AS exact_date_vs_current_month_count_disagreements
FROM rtn006_window w;

\echo 'RTN006-12 can the one January AMDD campaign explain stock increases without routine receipts?'
WITH amdd_target_receipt AS (
    SELECT
        effect_holder_uid,
        product_key,
        CASE
            WHEN left(source_business_date_text, 10)
                ~ '^\d{4}-\d{2}-\d{2}$'
                THEN left(source_business_date_text, 10)::date
        END AS movement_effective_date,
        sum(movement_base_unit_quantity) AS movement_base_unit_quantity
    FROM supply_work.supply_amdd_inventory_accountability_handoff
    WHERE inventory_row_type = 'target_holder_receipt_movement'
      AND inventory_effect_ready_flag
      AND movement_base_unit_quantity IS NOT NULL
      AND product_key NOT IN ('primaquine_15mg', 'primaquine_7_5mg')
    GROUP BY
        effect_holder_uid,
        product_key,
        CASE
            WHEN left(source_business_date_text, 10)
                ~ '^\d{4}-\d{2}-\d{2}$'
                THEN left(source_business_date_text, 10)::date
        END
)
SELECT
    count(*) AS ready_amdd_holder_product_dates,
    count(DISTINCT effect_holder_uid) AS target_holders,
    count(DISTINCT product_key) AS products,
    min(movement_effective_date) AS first_movement_date,
    max(movement_effective_date) AS last_movement_date,
    sum(movement_base_unit_quantity) AS movement_base_unit_quantity
FROM amdd_target_receipt;

WITH holder_map AS (
    SELECT
        target_entity_key AS target_hf_key,
        min(target_org_unit_uid) AS target_org_unit_uid,
        count(DISTINCT target_org_unit_uid) AS target_org_unit_uids
    FROM ref_core.target_list
    WHERE source_authority_key = 'supply_hf_stocktake_reporting_scope'
    GROUP BY target_entity_key
), amdd_target_receipt AS (
    SELECT
        effect_holder_uid,
        product_key,
        CASE
            WHEN left(source_business_date_text, 10)
                ~ '^\d{4}-\d{2}-\d{2}$'
                THEN left(source_business_date_text, 10)::date
        END AS movement_effective_date,
        sum(movement_base_unit_quantity) AS movement_base_unit_quantity
    FROM supply_work.supply_amdd_inventory_accountability_handoff
    WHERE inventory_row_type = 'target_holder_receipt_movement'
      AND inventory_effect_ready_flag
      AND movement_base_unit_quantity IS NOT NULL
      AND product_key NOT IN ('primaquine_15mg', 'primaquine_7_5mg')
    GROUP BY
        effect_holder_uid,
        product_key,
        CASE
            WHEN left(source_business_date_text, 10)
                ~ '^\d{4}-\d{2}-\d{2}$'
                THEN left(source_business_date_text, 10)::date
        END
), increase_window AS (
    SELECT
        w.*,
        hm.target_org_unit_uid,
        hm.target_org_unit_uids,
        w.current_quantity - w.previous_quantity AS stock_increase_quantity,
        (w.previous_business_month + interval '1 month - 1 day')::date
            AS previous_month_end,
        (w.business_month + interval '1 month - 1 day')::date
            AS current_month_end
    FROM rtn006_window w
    LEFT JOIN holder_map hm USING (target_hf_key)
    WHERE w.current_quantity > w.previous_quantity
      AND w.receipt_submissions = 0
), correlated AS (
    SELECT
        w.*,
        COALESCE((
            SELECT sum(a.movement_base_unit_quantity)
            FROM amdd_target_receipt a
            WHERE a.effect_holder_uid = w.target_org_unit_uid
              AND a.product_key = w.product_key
              AND a.movement_effective_date > w.previous_month_end
              AND a.movement_effective_date <= w.current_month_end
        ), 0) AS campaign_receipt_inside_interval_quantity,
        EXISTS (
            SELECT 1
            FROM amdd_target_receipt a
            WHERE a.effect_holder_uid = w.target_org_unit_uid
              AND a.product_key = w.product_key
        ) AS any_campaign_receipt_same_holder_product
    FROM increase_window w
), classified AS (
    SELECT
        c.*,
        CASE
            WHEN target_org_unit_uid IS NULL
                THEN 'routine_holder_not_bridgeable_to_campaign_org_unit'
            WHEN target_org_unit_uids > 1
                THEN 'routine_holder_has_multiple_campaign_org_units'
            WHEN campaign_receipt_inside_interval_quantity
                    >= stock_increase_quantity
             AND campaign_receipt_inside_interval_quantity > 0
                THEN 'campaign_receipt_inside_interval_sufficient'
            WHEN campaign_receipt_inside_interval_quantity > 0
                THEN 'campaign_receipt_inside_interval_partial'
            WHEN any_campaign_receipt_same_holder_product
                THEN 'campaign_receipt_exists_but_outside_interval'
            ELSE 'no_ready_campaign_receipt_same_holder_product'
        END AS campaign_explanation_status
    FROM correlated c
)
SELECT
    business_month,
    campaign_explanation_status,
    count(*) AS stock_increase_windows,
    count(DISTINCT target_hf_key) AS target_hfs,
    count(DISTINCT product_key) AS products,
    sum(stock_increase_quantity) AS stock_increase_quantity,
    sum(campaign_receipt_inside_interval_quantity)
        AS campaign_receipt_inside_interval_quantity
FROM classified
GROUP BY business_month, campaign_explanation_status
ORDER BY business_month, campaign_explanation_status;

WITH holder_map AS (
    SELECT
        target_entity_key AS target_hf_key,
        min(target_org_unit_uid) AS target_org_unit_uid
    FROM ref_core.target_list
    WHERE source_authority_key = 'supply_hf_stocktake_reporting_scope'
    GROUP BY target_entity_key
), amdd_target_receipt AS (
    SELECT
        effect_holder_uid,
        product_key,
        CASE
            WHEN left(source_business_date_text, 10)
                ~ '^\d{4}-\d{2}-\d{2}$'
                THEN left(source_business_date_text, 10)::date
        END AS movement_effective_date,
        sum(movement_base_unit_quantity) AS movement_base_unit_quantity
    FROM supply_work.supply_amdd_inventory_accountability_handoff
    WHERE inventory_row_type = 'target_holder_receipt_movement'
      AND inventory_effect_ready_flag
      AND movement_base_unit_quantity IS NOT NULL
      AND product_key NOT IN ('primaquine_15mg', 'primaquine_7_5mg')
    GROUP BY
        effect_holder_uid,
        product_key,
        CASE
            WHEN left(source_business_date_text, 10)
                ~ '^\d{4}-\d{2}-\d{2}$'
                THEN left(source_business_date_text, 10)::date
        END
), increase_window AS (
    SELECT
        w.*,
        hm.target_org_unit_uid,
        w.current_quantity - w.previous_quantity AS stock_increase_quantity,
        (w.previous_business_month + interval '1 month - 1 day')::date
            AS previous_month_end,
        (w.business_month + interval '1 month - 1 day')::date
            AS current_month_end
    FROM rtn006_window w
    LEFT JOIN holder_map hm USING (target_hf_key)
    WHERE w.current_quantity > w.previous_quantity
      AND w.receipt_submissions = 0
), correlated AS (
    SELECT
        w.*,
        COALESCE((
            SELECT sum(a.movement_base_unit_quantity)
            FROM amdd_target_receipt a
            WHERE a.effect_holder_uid = w.target_org_unit_uid
              AND a.product_key = w.product_key
              AND a.movement_effective_date > w.previous_month_end
              AND a.movement_effective_date <= w.current_month_end
        ), 0) AS campaign_inside_quantity,
        EXISTS (
            SELECT 1
            FROM amdd_target_receipt a
            WHERE a.effect_holder_uid = w.target_org_unit_uid
              AND a.product_key = w.product_key
        ) AS any_campaign_match
    FROM increase_window w
)
SELECT
    count(*) AS stock_increase_windows_without_routine_receipt,
    count(*) FILTER (WHERE campaign_inside_quantity > 0)
        AS with_campaign_receipt_inside_interval,
    count(*) FILTER (
        WHERE campaign_inside_quantity >= stock_increase_quantity
          AND campaign_inside_quantity > 0
    ) AS campaign_quantity_sufficient_for_increase,
    count(*) FILTER (
        WHERE campaign_inside_quantity > 0
          AND campaign_inside_quantity < stock_increase_quantity
    ) AS campaign_quantity_partial_for_increase,
    count(*) FILTER (
        WHERE campaign_inside_quantity = 0 AND any_campaign_match
    ) AS campaign_match_only_outside_interval,
    count(*) FILTER (
        WHERE campaign_inside_quantity = 0 AND NOT any_campaign_match
    ) AS no_ready_campaign_holder_product_match
FROM correlated;

ROLLBACK;
