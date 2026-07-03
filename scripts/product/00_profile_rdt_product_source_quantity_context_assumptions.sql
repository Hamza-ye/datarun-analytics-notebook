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
    expected_source_quantity_context text NOT NULL
);

INSERT INTO product_rdt_candidate_bridge (
    source_category_value,
    product_key,
    product_family,
    submitted_unit_label,
    base_unit_label,
    base_unit_multiplier,
    expected_movement_type,
    expected_source_quantity_context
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
        'movement_quantity'
    ),
    (
        'mrdt_cassette',
        'mrdt',
        'mRDT',
        'cassette',
        'cassette',
        1,
        'stocktake',
        'stocktake_balance'
    ),
    (
        'DRDT10',
        'drdt',
        'dRDT',
        'pack_10_cassettes',
        'cassette',
        10,
        'receipt',
        'movement_quantity'
    ),
    (
        'drdt_cassette',
        'drdt',
        'dRDT',
        'cassette',
        'cassette',
        1,
        'stocktake',
        'stocktake_balance'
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
    a.stock_org_unit_uid,
    a.stock_org_unit_code,
    f.business_month,
    f.business_date,
    f.commodity_raw_code,
    CASE
        WHEN f.movement_type = 'receipt' THEN 'movement_quantity'
        WHEN f.movement_type = 'stocktake' THEN 'stocktake_balance'
        ELSE 'unsupported_source_quantity_context'
    END AS source_quantity_context,
    f.quantity_raw,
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
    CASE
        WHEN f.quantity_raw IS NULL THEN NULL
        ELSE f.quantity_raw * b.base_unit_multiplier
    END AS candidate_base_quantity,
    CASE
        WHEN f.movement_type = b.expected_movement_type
            THEN 'expected_source_context'
        ELSE 'unexpected_source_context'
    END AS source_context_status,
    CASE
        WHEN f.movement_type = b.expected_movement_type
         AND (
             CASE
                 WHEN f.movement_type = 'receipt' THEN 'movement_quantity'
                 WHEN f.movement_type = 'stocktake' THEN 'stocktake_balance'
                 ELSE 'unsupported_source_quantity_context'
             END
         ) = b.expected_source_quantity_context
            THEN true
        ELSE false
    END AS source_quantity_context_match_flag
FROM supply_work.supply_routine_stock_movement_observed_detail f
LEFT JOIN supply_work.supply_routine_stock_movement_authority_projection a
    ON a.movement_projection_key = f.source_row_id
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
    bool_and(source_quantity_context_match_flag) AS source_quantity_context_all_rows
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

\echo 'SECTION 2: RDT context or source-quality exceptions'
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
    candidate_product_key,
    source_quantity_context,
    expected_source_quantity_context,
    quantity_raw,
    candidate_base_quantity,
    quantity_quality_flag,
    commodity_quality_flag
FROM product_rdt_observed_profile
WHERE source_context_status <> 'expected_source_context'
   OR source_quantity_context_match_flag IS NOT TRUE
   OR quantity_quality_flag <> 'OK'
   OR commodity_quality_flag <> 'OK'
ORDER BY movement_type, commodity_raw_code, submission_uid, event_id
LIMIT 50;

\echo 'SECTION 3: RDT observed quality/status profile'
SELECT
    movement_type,
    commodity_raw_code,
    quantity_quality_flag,
    commodity_quality_flag,
    count(*) AS row_count,
    count(DISTINCT submission_uid) AS submission_count,
    sum(quantity_raw) AS source_quantity_sum,
    sum(candidate_base_quantity) AS candidate_base_quantity_sum
FROM product_rdt_observed_profile
GROUP BY
    movement_type,
    commodity_raw_code,
    quantity_quality_flag,
    commodity_quality_flag
ORDER BY
    movement_type,
    commodity_raw_code,
    quantity_quality_flag,
    commodity_quality_flag;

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
    count(*) FILTER (WHERE source_quantity_context_match_flag IS NOT TRUE)
        AS source_quantity_context_mismatch_rows,
    count(*) FILTER (WHERE quantity_quality_flag <> 'OK') AS non_ok_quantity_rows,
    count(*) FILTER (WHERE commodity_quality_flag <> 'OK') AS non_ok_commodity_rows
FROM product_rdt_observed_profile;
