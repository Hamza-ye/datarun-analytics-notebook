-- Profile RDT product source-quantity-context assumptions.
--
-- This is the historical RDT-only proof for the first product/unit multiplier
-- mechanics. The active bridge now covers all profiled supply categories.
--
-- This is read-only for durable schemas. It creates temporary tables only.
--
-- The profile tests whether the routine observed stock fact supports this
-- narrow product rule:
-- - receipt category MRDT25 means mRDT pack of 25 cassettes;
-- - stocktake category mrdt_cassette means mRDT cassette/base unit;
-- - receipt category DRDT10 means dRDT pack of 10 cassettes;
-- - stocktake category drdt_cassette means dRDT cassette/base unit.
--
-- It does not define consumption, ledger balances, completeness, or BI metrics.

\pset null 'NULL'

DROP TABLE IF EXISTS product_rdt_candidate_bridge;
CREATE TEMP TABLE product_rdt_candidate_bridge (
    source_category_value text PRIMARY KEY,
    product_key text NOT NULL,
    product_family text NOT NULL,
    submitted_unit_label text NOT NULL,
    base_unit_label text NOT NULL,
    base_unit_multiplier numeric NOT NULL,
    expected_movement_type text NOT NULL,
    expected_source_quantity_context text NOT NULL,
    expected_existing_normalization_status text NOT NULL
);

INSERT INTO product_rdt_candidate_bridge (
    source_category_value,
    product_key,
    product_family,
    submitted_unit_label,
    base_unit_label,
    base_unit_multiplier,
    expected_movement_type,
    expected_source_quantity_context,
    expected_existing_normalization_status
)
VALUES
    (
        'MRDT25',
        'mrdt',
        'mRDT',
        'pack_25_cassettes',
        'cassette',
        25,
        'receipt',
        'movement_quantity',
        'receipt_pack_count_converted_by_code_convention'
    ),
    (
        'mrdt_cassette',
        'mrdt',
        'mRDT',
        'cassette',
        'cassette',
        1,
        'stocktake',
        'stocktake_balance',
        'stocktake_cassette_or_test_units_by_convention'
    ),
    (
        'DRDT10',
        'drdt',
        'dRDT',
        'pack_10_cassettes',
        'cassette',
        10,
        'receipt',
        'movement_quantity',
        'receipt_pack_count_converted_by_code_convention'
    ),
    (
        'drdt_cassette',
        'drdt',
        'dRDT',
        'cassette',
        'cassette',
        1,
        'stocktake',
        'stocktake_balance',
        'stocktake_cassette_or_test_units_by_convention'
    );

DROP TABLE IF EXISTS product_rdt_observed_profile;
CREATE TEMP TABLE product_rdt_observed_profile AS
SELECT
    f.source_row_id,
    f.movement_type,
    f.row_role,
    f.activity_uid,
    f.template_uid,
    f.template_code,
    f.submission_uid,
    f.event_id,
    f.stock_org_unit_uid,
    f.stock_org_unit_code,
    f.business_month,
    f.business_date,
    f.commodity_raw_code,
    f.commodity_key AS existing_commodity_key,
    f.commodity_family AS existing_commodity_family,
    f.quantity_raw,
    f.quantity_convention_units AS existing_quantity_convention_units,
    f.quantity_normalization_status AS existing_quantity_normalization_status,
    f.stocktake_consumed_quantity_raw,
    f.quantity_quality_flag,
    f.commodity_quality_flag,
    b.product_key AS candidate_product_key,
    b.product_family AS candidate_product_family,
    b.submitted_unit_label AS candidate_submitted_unit_label,
    b.base_unit_label AS candidate_base_unit_label,
    b.base_unit_multiplier AS candidate_base_unit_multiplier,
    b.expected_movement_type,
    b.expected_source_quantity_context,
    b.expected_existing_normalization_status,
    CASE
        WHEN f.quantity_raw IS NULL THEN NULL
        ELSE f.quantity_raw * b.base_unit_multiplier
    END AS candidate_base_quantity,
    CASE
        WHEN f.movement_type = b.expected_movement_type
            THEN 'expected_source_context'
        ELSE 'unexpected_source_context'
    END AS source_context_status,
    f.commodity_key IS NOT DISTINCT FROM b.product_key AS product_key_parity_flag,
    f.quantity_convention_units IS NOT DISTINCT FROM (
        CASE
            WHEN f.quantity_raw IS NULL THEN NULL
            ELSE f.quantity_raw * b.base_unit_multiplier
        END
    ) AS base_quantity_parity_flag,
    f.quantity_normalization_status IS NOT DISTINCT FROM b.expected_existing_normalization_status
        AS normalization_status_parity_flag
FROM supply_work.supply_routine_stock_event_fact_canonical f
JOIN product_rdt_candidate_bridge b
    ON b.source_category_value = f.commodity_raw_code
WHERE f.row_role = 'detail';

\echo 'SECTION 1: RDT observed category/context and quantity summary'
SELECT
    movement_type,
    commodity_raw_code,
    expected_movement_type,
    expected_source_quantity_context,
    source_context_status,
    candidate_product_key,
    candidate_submitted_unit_label,
    candidate_base_unit_label,
    candidate_base_unit_multiplier,
    count(*) AS row_count,
    count(DISTINCT submission_uid) AS submission_count,
    count(DISTINCT stock_org_unit_uid) AS stock_org_unit_count,
    sum(quantity_raw) AS source_quantity_sum,
    sum(candidate_base_quantity) AS candidate_base_quantity_sum,
    sum(existing_quantity_convention_units) AS existing_convention_quantity_sum,
    bool_and(product_key_parity_flag) AS product_key_parity_all_rows,
    bool_and(base_quantity_parity_flag) AS base_quantity_parity_all_rows,
    bool_and(normalization_status_parity_flag) AS normalization_status_parity_all_rows
FROM product_rdt_observed_profile
GROUP BY
    movement_type,
    commodity_raw_code,
    expected_movement_type,
    expected_source_quantity_context,
    source_context_status,
    candidate_product_key,
    candidate_submitted_unit_label,
    candidate_base_unit_label,
    candidate_base_unit_multiplier
ORDER BY movement_type, candidate_product_key, commodity_raw_code;

\echo 'SECTION 2: RDT parity or context exceptions'
SELECT
    source_row_id,
    movement_type,
    expected_movement_type,
    source_context_status,
    submission_uid,
    event_id,
    stock_org_unit_code,
    business_month,
    commodity_raw_code,
    existing_commodity_key,
    candidate_product_key,
    quantity_raw,
    existing_quantity_convention_units,
    candidate_base_quantity,
    existing_quantity_normalization_status,
    expected_existing_normalization_status,
    quantity_quality_flag,
    commodity_quality_flag
FROM product_rdt_observed_profile
WHERE source_context_status <> 'expected_source_context'
   OR product_key_parity_flag IS NOT TRUE
   OR base_quantity_parity_flag IS NOT TRUE
   OR normalization_status_parity_flag IS NOT TRUE
ORDER BY movement_type, commodity_raw_code, submission_uid, event_id
LIMIT 50;

\echo 'SECTION 3: RDT observed quality/status profile'
SELECT
    movement_type,
    commodity_raw_code,
    quantity_quality_flag,
    commodity_quality_flag,
    existing_quantity_normalization_status,
    count(*) AS row_count,
    count(DISTINCT submission_uid) AS submission_count,
    sum(quantity_raw) AS source_quantity_sum,
    sum(candidate_base_quantity) AS candidate_base_quantity_sum
FROM product_rdt_observed_profile
GROUP BY
    movement_type,
    commodity_raw_code,
    quantity_quality_flag,
    commodity_quality_flag,
    existing_quantity_normalization_status
ORDER BY
    movement_type,
    commodity_raw_code,
    quantity_quality_flag,
    commodity_quality_flag,
    existing_quantity_normalization_status;

\echo 'SECTION 4: RDT stocktake reported consumed quantity profile'
SELECT
    movement_type,
    commodity_raw_code,
    count(*) AS row_count,
    count(stocktake_consumed_quantity_raw) AS rows_with_reported_consumed_quantity,
    sum(stocktake_consumed_quantity_raw) AS reported_consumed_quantity_sum,
    min(stocktake_consumed_quantity_raw) AS reported_consumed_quantity_min,
    max(stocktake_consumed_quantity_raw) AS reported_consumed_quantity_max
FROM product_rdt_observed_profile
GROUP BY movement_type, commodity_raw_code
ORDER BY movement_type, commodity_raw_code;

\echo 'SECTION 5: Routine RDT field metadata and explicit UOM field presence'
WITH template_scope AS (
    SELECT *
    FROM (
        VALUES
            ('receipt', 'OKP7MWeEEZe', 'z0xxGWenaov'),
            ('stocktake', 'c1bnCUk9Ywi', 'eKCIxhng48k')
    ) AS v(movement_type, activity_uid, template_uid)
)
SELECT
    ts.movement_type,
    ts.activity_uid,
    ts.template_uid,
    ce.safe_name,
    count(ce.id) AS element_count,
    string_agg(DISTINCT ce.data_type, ', ' ORDER BY ce.data_type) AS data_types,
    string_agg(DISTINCT COALESCE(ce.semantic_type, 'NULL'), ', ' ORDER BY COALESCE(ce.semantic_type, 'NULL')) AS semantic_types,
    min(ce.canonical_path) AS sample_canonical_path
FROM template_scope ts
LEFT JOIN public.canonical_element ce
    ON ce.template_uid = ts.template_uid
   AND ce.safe_name IN (
        'dateonly',
        'wh_vouchernumber',
        'wh_category',
        'wh_category_hf',
        'wh_quantity',
        'consumed_quantity',
        'wh_uom'
    )
GROUP BY ts.movement_type, ts.activity_uid, ts.template_uid, ce.safe_name
ORDER BY ts.movement_type, ce.safe_name;

\echo 'SECTION 6: Routine explicit UOM observed values'
WITH template_scope AS (
    SELECT *
    FROM (
        VALUES
            ('receipt', 'OKP7MWeEEZe', 'z0xxGWenaov'),
            ('stocktake', 'c1bnCUk9Ywi', 'eKCIxhng48k')
    ) AS v(movement_type, activity_uid, template_uid)
)
SELECT
    ts.movement_type,
    ts.activity_uid,
    ts.template_uid,
    count(DISTINCT ce.id) AS uom_element_count,
    count(tc.tall_id) AS observed_uom_value_rows,
    count(DISTINCT NULLIF(btrim(tc.value_text), '')) AS distinct_uom_text_count,
    count(DISTINCT tc.value_ref_uid) AS distinct_uom_ref_count,
    min(NULLIF(btrim(tc.value_text), '')) AS sample_uom_text,
    min(tc.value_ref_uid) AS sample_uom_ref_uid
FROM template_scope ts
LEFT JOIN public.canonical_element ce
    ON ce.template_uid = ts.template_uid
   AND ce.safe_name = 'wh_uom'
LEFT JOIN public.tall_canonical tc
    ON tc.canonical_element_id = ce.id
   AND tc.activity_uid = ts.activity_uid
   AND tc.template_uid = ts.template_uid
GROUP BY ts.movement_type, ts.activity_uid, ts.template_uid
ORDER BY ts.movement_type;

\echo 'SECTION 7: RDT contract-readiness summary'
SELECT
    count(*) AS rdt_detail_row_count,
    count(*) FILTER (WHERE source_context_status <> 'expected_source_context') AS unexpected_source_context_rows,
    count(*) FILTER (WHERE product_key_parity_flag IS NOT TRUE) AS product_key_mismatch_rows,
    count(*) FILTER (WHERE base_quantity_parity_flag IS NOT TRUE) AS base_quantity_mismatch_rows,
    count(*) FILTER (WHERE normalization_status_parity_flag IS NOT TRUE) AS normalization_status_mismatch_rows,
    count(*) FILTER (WHERE quantity_quality_flag <> 'OK') AS non_ok_quantity_rows,
    count(*) FILTER (WHERE commodity_quality_flag <> 'OK') AS non_ok_commodity_rows
FROM product_rdt_observed_profile;
