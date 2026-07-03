-- Check the routine stock product/quantity projection.

\pset null 'NULL'

\echo '1) Grain and movement counts'
SELECT
    movement_type,
    count(*) AS rows,
    count(DISTINCT product_quantity_projection_key) AS distinct_keys,
    count(DISTINCT submission_uid) AS submissions,
    count(DISTINCT assignment_uid) AS assignments,
    count(DISTINCT target_hf_code) AS target_hfs,
    count(DISTINCT product_key) AS products
FROM supply_work.supply_routine_stock_product_quantity_projection
GROUP BY movement_type
ORDER BY movement_type;

\echo '2) Product quantity status by movement'
SELECT
    movement_type,
    product_quantity_status,
    product_quantity_status_reason,
    authority_status,
    count(*) AS rows,
    count(DISTINCT target_hf_code) AS target_hfs,
    count(DISTINCT product_key) AS products,
    sum(base_unit_quantity) AS base_unit_quantity
FROM supply_work.supply_routine_stock_product_quantity_projection
GROUP BY
    movement_type,
    product_quantity_status,
    product_quantity_status_reason,
    authority_status
ORDER BY movement_type, product_quantity_status, authority_status;

\echo '3) Product quantities'
SELECT
    movement_type,
    product_family,
    product_key,
    base_unit_key,
    product_quantity_status,
    count(*) AS rows,
    count(DISTINCT submission_uid) AS submissions,
    sum(quantity_raw) AS source_quantity,
    sum(base_unit_quantity) AS base_unit_quantity,
    sum(stocktake_consumed_quantity_raw) AS source_reported_consumed_quantity
FROM supply_work.supply_routine_stock_product_quantity_projection
GROUP BY
    movement_type,
    product_family,
    product_key,
    base_unit_key,
    product_quantity_status
ORDER BY movement_type, product_family, product_key;

\echo '4) Check failures'
DROP TABLE IF EXISTS supply_routine_stock_product_qty_check_failures;
CREATE TEMP TABLE supply_routine_stock_product_qty_check_failures (
    severity text NOT NULL,
    check_name text NOT NULL,
    issue_count bigint NOT NULL,
    details text NOT NULL
);

WITH grain AS (
    SELECT
        count(*) AS rows,
        count(DISTINCT product_quantity_projection_key) AS distinct_keys
    FROM supply_work.supply_routine_stock_product_quantity_projection
)
INSERT INTO supply_routine_stock_product_qty_check_failures
SELECT
    'error',
    'duplicate_projection_key',
    rows - distinct_keys,
    'Projection grain must be one row per observed routine stock detail row.'
FROM grain
WHERE rows <> distinct_keys;

WITH observed_rows AS (
    SELECT count(*) AS rows
    FROM supply_work.supply_routine_stock_event_fact_canonical
    WHERE row_role = 'detail'
),
projection_rows AS (
    SELECT count(*) AS rows
    FROM supply_work.supply_routine_stock_product_quantity_projection
)
INSERT INTO supply_routine_stock_product_qty_check_failures
SELECT
    'error',
    'projection_row_count_mismatch',
    p.rows,
    'Projection row count must match active observed routine detail rows.'
FROM observed_rows o
CROSS JOIN projection_rows p
WHERE o.rows <> p.rows;

WITH missing_authority AS (
    SELECT count(*) AS rows
    FROM supply_work.supply_routine_stock_product_quantity_projection
    WHERE authority_projection_key IS NULL
)
INSERT INTO supply_routine_stock_product_qty_check_failures
SELECT
    'error',
    'missing_authority_projection_key',
    rows,
    'Every projected routine detail row should join the routine authority projection.'
FROM missing_authority
WHERE rows > 0;

WITH invalid_status AS (
    SELECT count(*) AS rows
    FROM supply_work.supply_routine_stock_product_quantity_projection
    WHERE product_quantity_status NOT IN (
        'valid',
        'valid_with_warning',
        'unmapped_source_category',
        'unexpected_source_quantity_context',
        'unusable_quantity'
    )
)
INSERT INTO supply_routine_stock_product_qty_check_failures
SELECT
    'error',
    'invalid_product_quantity_status',
    rows,
    'Projection status must use the product contract status vocabulary.'
FROM invalid_status
WHERE rows > 0;

WITH unresolved_product AS (
    SELECT count(*) AS rows
    FROM supply_work.supply_routine_stock_product_quantity_projection
    WHERE product_quantity_status NOT IN ('valid', 'valid_with_warning')
)
INSERT INTO supply_routine_stock_product_qty_check_failures
SELECT
    'error',
    'unresolved_product_quantity_rows',
    rows,
    'Current routine product rows should all resolve through the product bridge.'
FROM unresolved_product
WHERE rows > 0;

WITH missing_product_values AS (
    SELECT count(*) AS rows
    FROM supply_work.supply_routine_stock_product_quantity_projection
    WHERE product_quantity_status IN ('valid', 'valid_with_warning')
      AND (
          product_key IS NULL
          OR product_family IS NULL
          OR base_unit_key IS NULL
          OR base_unit_multiplier IS NULL
      )
)
INSERT INTO supply_routine_stock_product_qty_check_failures
SELECT
    'error',
    'valid_rows_missing_product_values',
    rows,
    'Valid product rows must carry product and unit bridge values.'
FROM missing_product_values
WHERE rows > 0;

WITH base_quantity_mismatch AS (
    SELECT count(*) AS rows
    FROM supply_work.supply_routine_stock_product_quantity_projection p
    WHERE p.product_quantity_status IN ('valid', 'valid_with_warning')
      AND p.base_unit_quantity IS DISTINCT FROM (
          p.quantity_raw * p.base_unit_multiplier
      )
)
INSERT INTO supply_routine_stock_product_qty_check_failures
SELECT
    'error',
    'base_quantity_formula_mismatch',
    rows,
    'Base-unit quantity must equal source quantity multiplied by bridge multiplier.'
FROM base_quantity_mismatch
WHERE rows > 0;

WITH old_mvp_parity AS (
    SELECT count(*) AS rows
    FROM supply_work.supply_routine_stock_product_quantity_projection p
    JOIN supply_work.supply_routine_stock_event_fact_canonical f
        ON f.source_row_id = p.observed_work_source_row_id
    WHERE p.base_unit_quantity IS DISTINCT FROM f.quantity_convention_units
)
INSERT INTO supply_routine_stock_product_qty_check_failures
SELECT
    'error',
    'old_mvp_quantity_parity_mismatch',
    rows,
    'Product bridge base quantity should match the previous MVP convention quantity for this transition.'
FROM old_mvp_parity
WHERE rows > 0;

WITH stale_product_labels AS (
    SELECT count(*) AS rows
    FROM supply_work.supply_routine_stock_product_quantity_projection
    WHERE product_key = 'primaquine_other_or_7_5mg'
)
INSERT INTO supply_routine_stock_product_qty_check_failures
SELECT
    'error',
    'stale_primaquine_product_key',
    rows,
    'PMQ 7.5 rows should use primaquine_7_5mg.'
FROM stale_product_labels
WHERE rows > 0;

WITH gate_rows AS (
    SELECT count(*) AS rows
    FROM supply_work.supply_routine_stock_product_quantity_projection
    WHERE decision_gate_id IS NOT NULL
)
INSERT INTO supply_routine_stock_product_qty_check_failures
SELECT
    'error',
    'unexpected_product_decision_gate_rows',
    rows,
    'Current supply product bridge has no open product/unit gates.'
FROM gate_rows
WHERE rows > 0;

SELECT
    severity,
    check_name,
    issue_count,
    details
FROM supply_routine_stock_product_qty_check_failures
ORDER BY severity, check_name;

DO $$
BEGIN
    IF EXISTS (
        SELECT 1
        FROM supply_routine_stock_product_qty_check_failures
        WHERE severity = 'error'
    ) THEN
        RAISE EXCEPTION 'Supply routine stock product quantity projection check failed';
    END IF;
END $$;
