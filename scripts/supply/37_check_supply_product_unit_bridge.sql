-- Check the supply product/unit bridge for profiled routine and AMDD rows.
--
-- This check fails when current observed supply category rows stop joining the
-- bridge, when valid row definitions drift, or when explicit UOM values
-- appear and require a new product-boundary profile.
--
-- The active bridge includes warning-gated AMDD stocktake rows where the
-- provisional smallest-UOM convention must remain visible to downstream work.

\pset null 'NULL'

\echo 'SECTION 1: bridge rows'
SELECT
    source_system,
    source_category_value,
    source_quantity_context,
    product_key,
    product_family,
    submitted_unit_key,
    base_unit_key,
    base_unit_multiplier,
    rule_status,
    rule_status_reason,
    decision_gate_id
FROM supply_work.supply_product_unit_bridge
ORDER BY product_family, product_key, source_quantity_context, source_category_value;

DROP TABLE IF EXISTS product_supply_observed_category_rows;
CREATE TEMP TABLE product_supply_observed_category_rows AS
WITH campaign_template_scope AS (
    SELECT *
    FROM (
        VALUES
            ('amdd_campaign_team_receipt', 'JD0PHjVL1r5', 'KyX2QVNHAy5'),
            ('amdd_campaign_team_return', 'JD0PHjVL1r5', 'PBPpagrcHRm')
    ) AS v(source_slice, activity_uid, template_uid)
),
campaign_field_role AS (
    SELECT
        ts.source_slice,
        ts.activity_uid,
        ts.template_uid,
        ce.id AS canonical_element_id,
        CASE
            WHEN ce.safe_name = 'wh_category' THEN 'category'
            WHEN ce.safe_name = 'wh_quantity' THEN 'quantity'
            WHEN ce.safe_name = 'wh_uom' THEN 'uom'
        END AS field_role
    FROM campaign_template_scope ts
    JOIN public.canonical_element ce
        ON ce.template_uid = ts.template_uid
    WHERE ce.safe_name IN ('wh_category', 'wh_quantity', 'wh_uom')
),
campaign_active_event AS (
    SELECT
        ts.source_slice,
        ds.activity_uid,
        ds.template_uid,
        ds.uid AS submission_uid,
        ds.assignment_uid,
        ds.team_uid,
        ds.org_unit_uid,
        e.event_id,
        e.parent_event_id,
        CASE
            WHEN e.parent_event_id IS NULL THEN 'root'
            ELSE 'detail'
        END AS row_role
    FROM public.data_submission ds
    JOIN campaign_template_scope ts
        ON ts.activity_uid = ds.activity_uid
       AND ts.template_uid = ds.template_uid
    JOIN public.events e
        ON e.submission_uid = ds.uid
       AND e.activity_uid = ds.activity_uid
       AND e.template_uid = ds.template_uid
       AND e.deleted_at IS NULL
    WHERE COALESCE(ds.deleted, false) = false
      AND ds.deleted_at IS NULL
),
campaign_value AS (
    SELECT
        ae.source_slice,
        ae.submission_uid,
        ae.event_id,
        cfr.field_role,
        tc.value_text,
        tc.value_number,
        tc.value_ref_type,
        tc.value_ref_uid,
        ov.code AS option_code,
        ov.name AS option_name,
        row_number() OVER (
            PARTITION BY ae.submission_uid, ae.event_id, cfr.field_role
            ORDER BY tc.tall_id DESC
        ) AS value_rank,
        count(*) OVER (
            PARTITION BY ae.submission_uid, ae.event_id, cfr.field_role
        ) AS value_count
    FROM campaign_active_event ae
    JOIN campaign_field_role cfr
        ON cfr.activity_uid = ae.activity_uid
       AND cfr.template_uid = ae.template_uid
    JOIN public.tall_canonical tc
        ON tc.submission_uid = ae.submission_uid
       AND tc.activity_uid = ae.activity_uid
       AND tc.template_uid = ae.template_uid
       AND tc.instance_key = ae.event_id
       AND tc.canonical_element_id = cfr.canonical_element_id
    LEFT JOIN public.option_value ov
        ON tc.value_ref_type = 'Option'
       AND ov.uid = tc.value_ref_uid
),
campaign_pivot AS (
    SELECT
        ae.source_slice,
        ae.activity_uid,
        ae.template_uid,
        ae.submission_uid,
        ae.assignment_uid,
        ae.team_uid,
        ae.org_unit_uid,
        ae.event_id::text AS source_row_id,
        ae.row_role,
        max(cv.value_text) FILTER (WHERE cv.field_role = 'category')
            AS category_value_text,
        max(cv.value_ref_type) FILTER (WHERE cv.field_role = 'category')
            AS category_value_ref_type,
        max(cv.value_ref_uid) FILTER (WHERE cv.field_role = 'category')
            AS category_value_ref_uid,
        max(cv.option_code) FILTER (WHERE cv.field_role = 'category')
            AS category_option_code,
        max(cv.option_name) FILTER (WHERE cv.field_role = 'category')
            AS category_option_name,
        max(cv.value_number) FILTER (WHERE cv.field_role = 'quantity')
            AS quantity_raw,
        max(cv.value_text) FILTER (WHERE cv.field_role = 'quantity')
            AS quantity_raw_text,
        max(cv.value_text) FILTER (WHERE cv.field_role = 'uom')
            AS uom_value_text,
        max(cv.value_ref_uid) FILTER (WHERE cv.field_role = 'uom')
            AS uom_value_ref_uid,
        max(cv.option_code) FILTER (WHERE cv.field_role = 'uom')
            AS uom_option_code
    FROM campaign_active_event ae
    LEFT JOIN campaign_value cv
        ON cv.source_slice = ae.source_slice
       AND cv.submission_uid = ae.submission_uid
       AND cv.event_id = ae.event_id
       AND cv.value_rank = 1
    GROUP BY
        ae.source_slice,
        ae.activity_uid,
        ae.template_uid,
        ae.submission_uid,
        ae.assignment_uid,
        ae.team_uid,
        ae.org_unit_uid,
        ae.event_id,
        ae.row_role
),
routine_observed AS (
    SELECT
        'routine_' || f.movement_type AS source_slice,
        f.activity_uid,
        f.template_uid,
        f.submission_uid,
        f.assigned_assignment_uid AS assignment_uid,
        f.assigned_team_uid AS team_uid,
        f.assigned_org_unit_uid AS org_unit_uid,
        f.source_row_id,
        f.row_role,
        CASE
            WHEN f.movement_type = 'receipt' THEN 'movement_quantity'
            WHEN f.movement_type = 'stocktake' THEN 'stocktake_balance'
            ELSE 'unsupported_source_quantity_context'
        END AS source_quantity_context,
        f.commodity_raw_code AS category_value_text,
        f.commodity_value_ref_type AS category_value_ref_type,
        f.commodity_value_ref_uid AS category_value_ref_uid,
        f.commodity_option_code AS category_option_code,
        f.commodity_option_name AS category_option_name,
        f.quantity_raw,
        f.quantity_raw_text,
        NULL::text AS uom_value_text,
        NULL::text AS uom_value_ref_uid,
        NULL::text AS uom_option_code,
        f.quantity_quality_flag,
        f.commodity_quality_flag
    FROM supply_work.supply_routine_stock_movement_observed_detail f
    WHERE f.row_role = 'detail'
),
campaign_observed AS (
    SELECT
        cp.source_slice,
        cp.activity_uid,
        cp.template_uid,
        cp.submission_uid,
        cp.assignment_uid,
        cp.team_uid,
        cp.org_unit_uid,
        cp.source_row_id,
        cp.row_role,
        'movement_quantity'::text AS source_quantity_context,
        cp.category_value_text,
        cp.category_value_ref_type,
        cp.category_value_ref_uid,
        cp.category_option_code,
        cp.category_option_name,
        cp.quantity_raw,
        cp.quantity_raw_text,
        cp.uom_value_text,
        cp.uom_value_ref_uid,
        cp.uom_option_code,
        CASE
            WHEN cp.quantity_raw IS NULL THEN 'MISSING_CANONICAL_VALUE'
            ELSE 'OK'
        END AS quantity_quality_flag,
        CASE
            WHEN cp.category_value_text IS NULL OR btrim(cp.category_value_text) = ''
                THEN 'BLANK'
            ELSE 'OK'
        END AS commodity_quality_flag
    FROM campaign_pivot cp
    WHERE cp.row_role = 'detail'
      AND (cp.category_value_text IS NOT NULL OR cp.quantity_raw IS NOT NULL)
)
SELECT *
FROM routine_observed
UNION ALL
SELECT *
FROM campaign_observed;

CREATE INDEX product_supply_observed_category_rows_idx
    ON product_supply_observed_category_rows (
        source_slice,
        category_value_text,
        source_quantity_context
    );

DROP TABLE IF EXISTS product_supply_joined_category_rows;
CREATE TEMP TABLE product_supply_joined_category_rows AS
SELECT
    o.*,
    b.product_key,
    b.product_family,
    b.submitted_unit_key,
    b.base_unit_key,
    b.base_unit_multiplier,
    b.rule_status,
    b.rule_status_reason,
    b.decision_gate_id,
    CASE
        WHEN b.source_category_value IS NULL OR o.quantity_raw IS NULL THEN NULL
        ELSE o.quantity_raw * b.base_unit_multiplier
    END AS bridge_base_quantity
FROM product_supply_observed_category_rows o
LEFT JOIN supply_work.supply_product_unit_bridge b
    ON b.source_system = 'datarun_public'
   AND b.source_category_value = o.category_value_text
   AND b.source_quantity_context = o.source_quantity_context;

\echo 'SECTION 2: observed bridge join summary'
SELECT
    source_slice,
    category_value_text,
    source_quantity_context,
    product_key,
    product_family,
    submitted_unit_key,
    base_unit_key,
    base_unit_multiplier,
    rule_status,
    rule_status_reason,
    decision_gate_id,
    count(*) AS row_count,
    count(DISTINCT submission_uid) AS submission_count,
    sum(quantity_raw) AS source_quantity_sum,
    sum(bridge_base_quantity) AS bridge_base_quantity_sum
FROM product_supply_joined_category_rows
GROUP BY
    source_slice,
    category_value_text,
    source_quantity_context,
    product_key,
    product_family,
    submitted_unit_key,
    base_unit_key,
    base_unit_multiplier,
    rule_status,
    rule_status_reason,
    decision_gate_id
ORDER BY source_slice, product_family, product_key, category_value_text;

\echo 'SECTION 3: bridge status summary'
SELECT
    rule_status,
    rule_status_reason,
    COALESCE(decision_gate_id, 'NO_GATE') AS decision_gate_id,
    count(*) AS bridge_rows,
    string_agg(source_category_value || ':' || source_quantity_context, ', '
               ORDER BY source_category_value, source_quantity_context) AS bridge_keys
FROM supply_work.supply_product_unit_bridge
GROUP BY rule_status, rule_status_reason, COALESCE(decision_gate_id, 'NO_GATE')
ORDER BY rule_status, rule_status_reason, decision_gate_id;

DROP TABLE IF EXISTS product_unit_bridge_check_failures;
CREATE TEMP TABLE product_unit_bridge_check_failures (
    severity text NOT NULL,
    check_name text NOT NULL,
    issue_count bigint NOT NULL,
    details text NOT NULL
);

WITH bridge_count AS (
    SELECT count(*) AS row_count
    FROM supply_work.supply_product_unit_bridge
)
INSERT INTO product_unit_bridge_check_failures (
    severity,
    check_name,
    issue_count,
    details
)
SELECT
    'error',
    'bridge_row_count_not_thirty',
    row_count,
    'Current contract covers thirty profiled supply category/source-quantity-context rows, including provisional AMDD stocktake rows.'
FROM bridge_count
WHERE row_count <> 30;

WITH duplicate_grain AS (
    SELECT
        count(*) AS issue_count
    FROM (
        SELECT
            source_system,
            source_category_value,
            source_quantity_context
        FROM supply_work.supply_product_unit_bridge
        GROUP BY source_system, source_category_value, source_quantity_context
        HAVING count(*) > 1
    ) d
)
INSERT INTO product_unit_bridge_check_failures (
    severity,
    check_name,
    issue_count,
    details
)
SELECT
    'error',
    'duplicate_bridge_grain',
    issue_count,
    'Bridge grain is source_system + source_category_value + source_quantity_context.'
FROM duplicate_grain
WHERE issue_count > 0;

WITH expected_rows AS (
    SELECT *
    FROM (
        VALUES
            ('MRDT25', 'movement_quantity', 'mrdt', 'mRDT', 'pack_25_cassettes', 'cassette', 25::numeric, 'valid', 'reviewed_category_unit_rule', NULL::text),
            ('mrdt_cassette', 'stocktake_balance', 'mrdt', 'mRDT', 'cassette', 'cassette', 1::numeric, 'valid', 'reviewed_category_unit_rule', NULL::text),
            ('MRDT25', 'stocktake_balance', 'mrdt', 'mRDT', 'cassette', 'cassette', 1::numeric, 'valid_with_warning', 'provisional_smallest_uom_stocktake', 'amdd_stocktake_unit_confirmation'),
            ('MRDT', 'stocktake_balance', 'mrdt', 'mRDT', 'cassette', 'cassette', 1::numeric, 'valid_with_warning', 'provisional_smallest_uom_stocktake', 'amdd_stocktake_unit_confirmation'),
            ('DRDT10', 'movement_quantity', 'drdt', 'dRDT', 'pack_10_cassettes', 'cassette', 10::numeric, 'valid', 'reviewed_category_unit_rule', NULL::text),
            ('drdt_cassette', 'stocktake_balance', 'drdt', 'dRDT', 'cassette', 'cassette', 1::numeric, 'valid', 'reviewed_category_unit_rule', NULL::text),
            ('DRDT10', 'stocktake_balance', 'drdt', 'dRDT', 'cassette', 'cassette', 1::numeric, 'valid_with_warning', 'provisional_smallest_uom_stocktake', 'amdd_stocktake_unit_confirmation'),
            ('DRDT', 'stocktake_balance', 'drdt', 'dRDT', 'cassette', 'cassette', 1::numeric, 'valid_with_warning', 'provisional_smallest_uom_stocktake', 'amdd_stocktake_unit_confirmation'),
            ('ARTINJ', 'movement_quantity', 'artesunate_injection', 'artesunate_injection', 'ampoule', 'ampoule', 1::numeric, 'valid', 'reviewed_category_unit_rule', NULL::text),
            ('Artesunate_60_mg_ampoule', 'stocktake_balance', 'artesunate_injection', 'artesunate_injection', 'ampoule', 'ampoule', 1::numeric, 'valid', 'reviewed_category_unit_rule', NULL::text),
            ('ARTINJ', 'stocktake_balance', 'artesunate_injection', 'artesunate_injection', 'ampoule', 'ampoule', 1::numeric, 'valid', 'reviewed_category_unit_rule', NULL::text),
            ('ACT20', 'movement_quantity', 'act20', 'ACT', 'current_convention_unit', 'current_convention_unit', 1::numeric, 'valid', 'current_convention_unit', NULL::text),
            ('act20_tape', 'stocktake_balance', 'act20', 'ACT', 'current_convention_unit', 'current_convention_unit', 1::numeric, 'valid', 'current_convention_unit', NULL::text),
            ('ACT20', 'stocktake_balance', 'act20', 'ACT', 'current_convention_unit', 'current_convention_unit', 1::numeric, 'valid', 'current_convention_unit', NULL::text),
            ('ACT40', 'movement_quantity', 'act40', 'ACT', 'current_convention_unit', 'current_convention_unit', 1::numeric, 'valid', 'current_convention_unit', NULL::text),
            ('act40_tape', 'stocktake_balance', 'act40', 'ACT', 'current_convention_unit', 'current_convention_unit', 1::numeric, 'valid', 'current_convention_unit', NULL::text),
            ('ACT40', 'stocktake_balance', 'act40', 'ACT', 'current_convention_unit', 'current_convention_unit', 1::numeric, 'valid', 'current_convention_unit', NULL::text),
            ('ACT60', 'movement_quantity', 'act60', 'ACT', 'current_convention_unit', 'current_convention_unit', 1::numeric, 'valid', 'current_convention_unit', NULL::text),
            ('act60_tape', 'stocktake_balance', 'act60', 'ACT', 'current_convention_unit', 'current_convention_unit', 1::numeric, 'valid', 'current_convention_unit', NULL::text),
            ('ACT60', 'stocktake_balance', 'act60', 'ACT', 'current_convention_unit', 'current_convention_unit', 1::numeric, 'valid', 'current_convention_unit', NULL::text),
            ('ACT80', 'movement_quantity', 'act80', 'ACT', 'current_convention_unit', 'current_convention_unit', 1::numeric, 'valid', 'current_convention_unit', NULL::text),
            ('act80_tape', 'stocktake_balance', 'act80', 'ACT', 'current_convention_unit', 'current_convention_unit', 1::numeric, 'valid', 'current_convention_unit', NULL::text),
            ('ACT80', 'stocktake_balance', 'act80', 'ACT', 'current_convention_unit', 'current_convention_unit', 1::numeric, 'valid', 'current_convention_unit', NULL::text),
            ('PMQ15MGTape10Tablets', 'movement_quantity', 'primaquine_15mg', 'primaquine', 'current_convention_unit', 'current_convention_unit', 1::numeric, 'valid', 'current_convention_unit', NULL::text),
            ('Primaquin_15_mg_tablet', 'stocktake_balance', 'primaquine_15mg', 'primaquine', 'current_convention_unit', 'current_convention_unit', 1::numeric, 'valid', 'current_convention_unit', NULL::text),
            ('PMQ15MGTape10Tablets', 'stocktake_balance', 'primaquine_15mg', 'primaquine', 'current_convention_unit', 'current_convention_unit', 1::numeric, 'valid_with_warning', 'provisional_smallest_uom_stocktake', 'amdd_stocktake_unit_confirmation'),
            ('PMQTape10Tablets', 'movement_quantity', 'primaquine_7_5mg', 'primaquine', 'current_convention_unit', 'current_convention_unit', 1::numeric, 'valid', 'current_convention_unit', NULL::text),
            ('Primaquin_7.5_mg_tablet', 'stocktake_balance', 'primaquine_7_5mg', 'primaquine', 'current_convention_unit', 'current_convention_unit', 1::numeric, 'valid', 'current_convention_unit', NULL::text),
            ('PMQTape10Tablets', 'stocktake_balance', 'primaquine_7_5mg', 'primaquine', 'current_convention_unit', 'current_convention_unit', 1::numeric, 'valid_with_warning', 'provisional_smallest_uom_stocktake', 'amdd_stocktake_unit_confirmation'),
            ('PMQ', 'stocktake_balance', 'primaquine_7_5mg', 'primaquine', 'current_convention_unit', 'current_convention_unit', 1::numeric, 'valid_with_warning', 'provisional_smallest_uom_stocktake', 'amdd_stocktake_unit_confirmation')
    ) AS v(
        source_category_value,
        source_quantity_context,
        product_key,
        product_family,
        submitted_unit_key,
        base_unit_key,
        base_unit_multiplier,
        rule_status,
        rule_status_reason,
        decision_gate_id
    )
),
missing_or_changed AS (
    SELECT count(*) AS issue_count
    FROM expected_rows e
    LEFT JOIN supply_work.supply_product_unit_bridge b
        ON b.source_system = 'datarun_public'
       AND b.source_category_value = e.source_category_value
       AND b.source_quantity_context = e.source_quantity_context
       AND b.product_key = e.product_key
       AND b.product_family = e.product_family
       AND b.submitted_unit_key = e.submitted_unit_key
       AND b.base_unit_key = e.base_unit_key
       AND b.base_unit_multiplier = e.base_unit_multiplier
       AND b.rule_status = e.rule_status
       AND b.rule_status_reason = e.rule_status_reason
       AND b.decision_gate_id IS NOT DISTINCT FROM e.decision_gate_id
    WHERE b.source_category_value IS NULL
)
INSERT INTO product_unit_bridge_check_failures (
    severity,
    check_name,
    issue_count,
    details
)
SELECT
    'error',
    'missing_or_changed_contract_row',
    issue_count,
    'One or more supply product/unit contract rows is missing or changed.'
FROM missing_or_changed
WHERE issue_count > 0;

WITH invalid_bridge_rows AS (
    SELECT count(*) AS issue_count
    FROM supply_work.supply_product_unit_bridge
    WHERE source_system <> 'datarun_public'
       OR base_unit_multiplier <= 0
       OR rule_status NOT IN (
            'valid',
            'valid_with_warning'
       )
       OR (decision_gate_id IS NOT NULL AND rule_status <> 'valid_with_warning')
)
INSERT INTO product_unit_bridge_check_failures (
    severity,
    check_name,
    issue_count,
    details
)
SELECT
    'error',
    'invalid_bridge_row_values',
    issue_count,
    'Bridge rows are expected to use common valid status, positive multiplier, and gate only warning rows.'
FROM invalid_bridge_rows
WHERE issue_count > 0;

WITH observed_failures AS (
    SELECT
        count(*) FILTER (
            WHERE category_value_text IS NULL
               OR btrim(category_value_text) = ''
        ) AS missing_category_rows,
        count(*) FILTER (
            WHERE quantity_raw IS NULL
        ) AS missing_quantity_rows,
        count(*) FILTER (
            WHERE product_key IS NULL
        ) AS unjoined_rows,
        count(*) FILTER (
            WHERE quantity_quality_flag <> 'OK'
        ) AS non_ok_quantity_rows,
        count(*) FILTER (
            WHERE commodity_quality_flag <> 'OK'
        ) AS non_ok_commodity_rows,
        count(*) FILTER (
            WHERE uom_value_text IS NOT NULL
               OR uom_option_code IS NOT NULL
               OR uom_value_ref_uid IS NOT NULL
        ) AS explicit_uom_rows
    FROM product_supply_joined_category_rows
)
INSERT INTO product_unit_bridge_check_failures (
    severity,
    check_name,
    issue_count,
    details
)
SELECT
    'error',
    'observed_missing_category_rows',
    missing_category_rows,
    'Observed supply product rows must carry category values before joining product bridge.'
FROM observed_failures
WHERE missing_category_rows > 0
UNION ALL
SELECT
    'error',
    'observed_missing_quantity_rows',
    missing_quantity_rows,
    'Observed supply product rows must carry quantity values before joining product bridge.'
FROM observed_failures
WHERE missing_quantity_rows > 0
UNION ALL
SELECT
    'error',
    'observed_unjoined_rows',
    unjoined_rows,
    'Observed supply category/source-quantity-context rows must join the product bridge.'
FROM observed_failures
WHERE unjoined_rows > 0
UNION ALL
SELECT
    'error',
    'observed_non_ok_quantity_rows',
    non_ok_quantity_rows,
    'Joined observed rows should not include non-OK quantity rows.'
FROM observed_failures
WHERE non_ok_quantity_rows > 0
UNION ALL
SELECT
    'error',
    'observed_non_ok_commodity_rows',
    non_ok_commodity_rows,
    'Joined observed rows should not include non-OK commodity rows.'
FROM observed_failures
WHERE non_ok_commodity_rows > 0
UNION ALL
SELECT
    'error',
    'explicit_uom_values_require_reprofile',
    explicit_uom_rows,
    'Current contract relies on category/source-quantity-context units, not submitted UOM values.'
FROM observed_failures
WHERE explicit_uom_rows > 0;

\echo 'SECTION 4: valid_with_warning observed row summary'
SELECT
    source_slice,
    category_value_text,
    source_quantity_context,
    product_key,
    rule_status_reason,
    decision_gate_id,
    count(*) AS row_count,
    count(DISTINCT submission_uid) AS submission_count,
    sum(bridge_base_quantity) AS bridge_base_quantity_sum
FROM product_supply_joined_category_rows
WHERE decision_gate_id IS NOT NULL
GROUP BY
    source_slice,
    category_value_text,
    source_quantity_context,
    product_key,
    rule_status_reason,
    decision_gate_id
ORDER BY source_slice, product_key, category_value_text;

\echo 'SECTION 5: check failures'
SELECT
    severity,
    check_name,
    issue_count,
    details
FROM product_unit_bridge_check_failures
ORDER BY severity, check_name;

DO $$
BEGIN
    IF EXISTS (
        SELECT 1
        FROM product_unit_bridge_check_failures
        WHERE severity = 'error'
    ) THEN
        RAISE EXCEPTION 'Supply product/unit bridge check failed';
    END IF;
END $$;
