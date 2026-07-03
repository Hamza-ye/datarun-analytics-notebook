-- Check routine inferred/apparent inventory periods.

\pset null 'NULL'

\echo '1) Inference counts'
SELECT
    period_state,
    inference_status,
    receipt_window_status,
    negative_inference_flag,
    count(*) AS rows,
    count(DISTINCT target_hf_code) AS target_hfs,
    count(DISTINCT product_key) AS products,
    min(previous_business_month) AS min_previous_month,
    max(previous_business_month) AS max_previous_month,
    min(business_month) AS min_business_month,
    max(business_month) AS max_business_month,
    sum(receipt_window_base_unit_quantity) AS receipt_window_base_unit_quantity,
    sum(inferred_consumption_base_unit_quantity)
        AS inferred_consumption_base_unit_quantity
FROM supply_work.supply_routine_inventory_period_inference
GROUP BY
    period_state,
    inference_status,
    receipt_window_status,
    negative_inference_flag
ORDER BY
    period_state,
    inference_status,
    receipt_window_status,
    negative_inference_flag;

\echo '2) Stocktake pair classes from movement handoff'
WITH stocktake AS (
    SELECT
        target_hf_code,
        product_key,
        business_month,
        period_state,
        lag(business_month) OVER (
            PARTITION BY target_hf_code, product_key
            ORDER BY business_month
        ) AS previous_business_month,
        lag(period_state) OVER (
            PARTITION BY target_hf_code, product_key
            ORDER BY business_month
        ) AS previous_period_state
    FROM supply_work.supply_routine_inventory_movement_handoff
    WHERE handoff_row_type = 'stocktake_snapshot'
),
classified AS (
    SELECT
        *,
        CASE
            WHEN period_state = 'open' THEN 'current_open_nonfinal'
            WHEN previous_business_month IS NULL THEN 'no_previous_snapshot'
            WHEN previous_period_state = 'open' THEN 'previous_open_nonfinal'
            WHEN business_month = (
                previous_business_month + INTERVAL '1 month'
            )::date THEN 'closed_consecutive_pair'
            ELSE 'closed_nonconsecutive_gap'
        END AS pair_class
    FROM stocktake
)
SELECT
    pair_class,
    count(*) AS rows,
    count(DISTINCT target_hf_code) AS target_hfs,
    count(DISTINCT product_key) AS products,
    min(previous_business_month) AS min_previous_month,
    max(previous_business_month) AS max_previous_month,
    min(business_month) AS min_current_month,
    max(business_month) AS max_current_month
FROM classified
GROUP BY pair_class
ORDER BY pair_class;

\echo '3) Inference by product'
SELECT
    product_key,
    count(*) AS rows,
    count(*) FILTER (WHERE receipt_window_status = 'no_receipt_rows')
        AS rows_without_receipts,
    count(*) FILTER (WHERE receipt_window_status = 'has_receipt_rows')
        AS rows_with_receipts,
    count(*) FILTER (WHERE negative_inference_flag)
        AS negative_inference_rows,
    sum(receipt_window_base_unit_quantity) AS receipt_window_base_unit_quantity,
    sum(inferred_consumption_base_unit_quantity)
        AS inferred_consumption_base_unit_quantity
FROM supply_work.supply_routine_inventory_period_inference
GROUP BY product_key
ORDER BY product_key;

\echo '4) Check failures'
DROP TABLE IF EXISTS supply_routine_inventory_period_inference_check_failures;
CREATE TEMP TABLE supply_routine_inventory_period_inference_check_failures (
    severity text NOT NULL,
    check_name text NOT NULL,
    issue_count bigint NOT NULL,
    details text NOT NULL
);

WITH grain AS (
    SELECT
        count(*) AS rows,
        count(DISTINCT inventory_period_inference_key) AS distinct_keys,
        count(DISTINCT (target_hf_code, product_key, business_month))
            AS distinct_grain
    FROM supply_work.supply_routine_inventory_period_inference
)
INSERT INTO supply_routine_inventory_period_inference_check_failures
SELECT
    'error',
    'duplicate_inference_key',
    rows - distinct_keys,
    'Inventory period inference key must be unique.'
FROM grain
WHERE rows <> distinct_keys;

WITH grain AS (
    SELECT
        count(*) AS rows,
        count(DISTINCT (target_hf_code, product_key, business_month))
            AS distinct_grain
    FROM supply_work.supply_routine_inventory_period_inference
)
INSERT INTO supply_routine_inventory_period_inference_check_failures
SELECT
    'error',
    'duplicate_inference_grain',
    rows - distinct_grain,
    'Inference grain must be target_hf_code + product_key + business_month.'
FROM grain
WHERE rows <> distinct_grain;

WITH invalid_status AS (
    SELECT count(*) AS rows
    FROM supply_work.supply_routine_inventory_period_inference
    WHERE inference_status NOT IN (
        'inferred',
        'inferred_with_warning'
    )
)
INSERT INTO supply_routine_inventory_period_inference_check_failures
SELECT
    'error',
    'invalid_inference_status',
    rows,
    'Inference status must use the accepted vocabulary.'
FROM invalid_status
WHERE rows > 0;

WITH invalid_receipt_window_status AS (
    SELECT count(*) AS rows
    FROM supply_work.supply_routine_inventory_period_inference
    WHERE receipt_window_status NOT IN (
        'has_receipt_rows',
        'no_receipt_rows'
    )
)
INSERT INTO supply_routine_inventory_period_inference_check_failures
SELECT
    'error',
    'invalid_receipt_window_status',
    rows,
    'Receipt window status must use the accepted vocabulary.'
FROM invalid_receipt_window_status
WHERE rows > 0;

WITH stocktake AS (
    SELECT
        h.*,
        lag(business_month) OVER (
            PARTITION BY target_hf_code, product_key
            ORDER BY business_month
        ) AS previous_business_month,
        lag(period_state) OVER (
            PARTITION BY target_hf_code, product_key
            ORDER BY business_month
        ) AS previous_period_state
    FROM supply_work.supply_routine_inventory_movement_handoff h
    WHERE h.handoff_row_type = 'stocktake_snapshot'
),
expected AS (
    SELECT count(*) AS rows
    FROM stocktake
    WHERE period_state = 'closed'
      AND previous_period_state = 'closed'
      AND business_month = (
          previous_business_month + INTERVAL '1 month'
      )::date
),
actual AS (
    SELECT count(*) AS rows
    FROM supply_work.supply_routine_inventory_period_inference
)
INSERT INTO supply_routine_inventory_period_inference_check_failures
SELECT
    'error',
    'inference_row_count_mismatch',
    actual.rows,
    'Inference rows must equal closed consecutive stocktake pairs from the movement handoff.'
FROM expected
CROSS JOIN actual
WHERE expected.rows <> actual.rows;

WITH open_rows AS (
    SELECT count(*) AS rows
    FROM supply_work.supply_routine_inventory_period_inference
    WHERE period_state <> 'closed'
       OR business_month >= date_trunc('month', CURRENT_DATE)::date
)
INSERT INTO supply_routine_inventory_period_inference_check_failures
SELECT
    'error',
    'open_period_rows_in_final_inference',
    rows,
    'Finalized routine inference must exclude open calendar periods.'
FROM open_rows
WHERE rows > 0;

WITH missing_required AS (
    SELECT count(*) AS rows
    FROM supply_work.supply_routine_inventory_period_inference
    WHERE target_hf_code IS NULL
       OR product_key IS NULL
       OR base_unit_key IS NULL
       OR previous_business_month IS NULL
       OR business_month IS NULL
       OR period_state IS NULL
       OR previous_snapshot_base_unit_quantity IS NULL
       OR receipt_window_base_unit_quantity IS NULL
       OR current_snapshot_base_unit_quantity IS NULL
       OR inferred_consumption_base_unit_quantity IS NULL
       OR receipt_handoff_row_count IS NULL
       OR receipt_window_status IS NULL
       OR negative_inference_flag IS NULL
       OR previous_stocktake_handoff_status IS NULL
       OR current_stocktake_handoff_status IS NULL
       OR receipt_warning_row_count IS NULL
       OR inference_status IS NULL
       OR previous_stocktake_handoff_key IS NULL
       OR current_stocktake_handoff_key IS NULL
       OR receipt_handoff_keys IS NULL
)
INSERT INTO supply_routine_inventory_period_inference_check_failures
SELECT
    'error',
    'inference_rows_missing_required_values',
    rows,
    'Inference rows must carry holder, product, period, quantities, statuses, and source handoff keys.'
FROM missing_required
WHERE rows > 0;

WITH formula_mismatch AS (
    SELECT count(*) AS rows
    FROM supply_work.supply_routine_inventory_period_inference
    WHERE inferred_consumption_base_unit_quantity IS DISTINCT FROM (
        previous_snapshot_base_unit_quantity
            + receipt_window_base_unit_quantity
            - current_snapshot_base_unit_quantity
    )
)
INSERT INTO supply_routine_inventory_period_inference_check_failures
SELECT
    'error',
    'inference_formula_mismatch',
    rows,
    'Inferred consumption must equal previous balance + receipts - current balance.'
FROM formula_mismatch
WHERE rows > 0;

WITH stocktake AS (
    SELECT
        h.*,
        lag(business_month) OVER (
            PARTITION BY target_hf_code, product_key
            ORDER BY business_month
        ) AS previous_business_month,
        lag(period_state) OVER (
            PARTITION BY target_hf_code, product_key
            ORDER BY business_month
        ) AS previous_period_state,
        lag(snapshot_base_unit_quantity) OVER (
            PARTITION BY target_hf_code, product_key
            ORDER BY business_month
        ) AS previous_snapshot_base_unit_quantity,
        lag(inventory_movement_handoff_key) OVER (
            PARTITION BY target_hf_code, product_key
            ORDER BY business_month
        ) AS previous_stocktake_handoff_key,
        lag(handoff_status) OVER (
            PARTITION BY target_hf_code, product_key
            ORDER BY business_month
        ) AS previous_stocktake_handoff_status
    FROM supply_work.supply_routine_inventory_movement_handoff h
    WHERE h.handoff_row_type = 'stocktake_snapshot'
),
candidate_pair AS (
    SELECT
        target_hf_code,
        product_key,
        previous_business_month,
        business_month,
        previous_snapshot_base_unit_quantity,
        snapshot_base_unit_quantity AS current_snapshot_base_unit_quantity,
        previous_stocktake_handoff_key,
        inventory_movement_handoff_key AS current_stocktake_handoff_key,
        previous_stocktake_handoff_status,
        handoff_status AS current_stocktake_handoff_status
    FROM stocktake
    WHERE period_state = 'closed'
      AND previous_period_state = 'closed'
      AND business_month = (
          previous_business_month + INTERVAL '1 month'
      )::date
),
expected AS (
    SELECT
        p.target_hf_code,
        p.product_key,
        p.previous_business_month,
        p.business_month,
        p.previous_snapshot_base_unit_quantity,
        p.current_snapshot_base_unit_quantity,
        p.previous_stocktake_handoff_key,
        p.current_stocktake_handoff_key,
        p.previous_stocktake_handoff_status,
        p.current_stocktake_handoff_status,
        count(r.inventory_movement_handoff_key) AS receipt_handoff_row_count,
        COALESCE(sum(r.movement_base_unit_quantity), 0)
            AS receipt_window_base_unit_quantity,
        count(*) FILTER (
            WHERE r.handoff_status = 'eligible_with_warning'
        ) AS receipt_warning_row_count,
        COALESCE(
            array_agg(
                r.inventory_movement_handoff_key
                ORDER BY r.business_month, r.inventory_movement_handoff_key
            ) FILTER (WHERE r.inventory_movement_handoff_key IS NOT NULL),
            ARRAY[]::text[]
        ) AS receipt_handoff_keys
    FROM candidate_pair p
    LEFT JOIN supply_work.supply_routine_inventory_movement_handoff r
        ON r.handoff_row_type = 'receipt_movement'
       AND r.target_hf_code = p.target_hf_code
       AND r.product_key = p.product_key
       AND r.business_month > p.previous_business_month
       AND r.business_month <= p.business_month
    GROUP BY
        p.target_hf_code,
        p.product_key,
        p.previous_business_month,
        p.business_month,
        p.previous_snapshot_base_unit_quantity,
        p.current_snapshot_base_unit_quantity,
        p.previous_stocktake_handoff_key,
        p.current_stocktake_handoff_key,
        p.previous_stocktake_handoff_status,
        p.current_stocktake_handoff_status
),
mismatch AS (
    SELECT count(*) AS rows
    FROM expected e
    JOIN supply_work.supply_routine_inventory_period_inference a
        ON a.target_hf_code = e.target_hf_code
       AND a.product_key = e.product_key
       AND a.business_month = e.business_month
    WHERE a.previous_business_month IS DISTINCT FROM e.previous_business_month
       OR a.previous_snapshot_base_unit_quantity
            IS DISTINCT FROM e.previous_snapshot_base_unit_quantity
       OR a.current_snapshot_base_unit_quantity
            IS DISTINCT FROM e.current_snapshot_base_unit_quantity
       OR a.receipt_handoff_row_count
            IS DISTINCT FROM e.receipt_handoff_row_count
       OR a.receipt_window_base_unit_quantity
            IS DISTINCT FROM e.receipt_window_base_unit_quantity
       OR a.receipt_warning_row_count
            IS DISTINCT FROM e.receipt_warning_row_count
       OR a.previous_stocktake_handoff_key
            IS DISTINCT FROM e.previous_stocktake_handoff_key
       OR a.current_stocktake_handoff_key
            IS DISTINCT FROM e.current_stocktake_handoff_key
       OR a.previous_stocktake_handoff_status
            IS DISTINCT FROM e.previous_stocktake_handoff_status
       OR a.current_stocktake_handoff_status
            IS DISTINCT FROM e.current_stocktake_handoff_status
       OR a.receipt_handoff_keys IS DISTINCT FROM e.receipt_handoff_keys
)
INSERT INTO supply_routine_inventory_period_inference_check_failures
SELECT
    'error',
    'inference_source_recomputation_mismatch',
    rows,
    'Built inference rows must match recomputed closed consecutive stocktake pairs and receipt windows.'
FROM mismatch
WHERE rows > 0;

WITH warning_not_visible AS (
    SELECT count(*) AS rows
    FROM supply_work.supply_routine_inventory_period_inference
    WHERE inference_status <> 'inferred_with_warning'
      AND (
          previous_stocktake_handoff_status = 'eligible_with_warning'
          OR current_stocktake_handoff_status = 'eligible_with_warning'
          OR receipt_warning_row_count > 0
          OR negative_inference_flag
      )
)
INSERT INTO supply_routine_inventory_period_inference_check_failures
SELECT
    'error',
    'warning_conditions_not_visible',
    rows,
    'Warning-bearing inputs and negative inference rows must be marked inferred_with_warning.'
FROM warning_not_visible
WHERE rows > 0;

WITH negative_flag_mismatch AS (
    SELECT count(*) AS rows
    FROM supply_work.supply_routine_inventory_period_inference
    WHERE negative_inference_flag IS DISTINCT FROM (
        inferred_consumption_base_unit_quantity < 0
    )
)
INSERT INTO supply_routine_inventory_period_inference_check_failures
SELECT
    'error',
    'negative_inference_flag_mismatch',
    rows,
    'Negative inference flag must follow the calculated inferred quantity.'
FROM negative_flag_mismatch
WHERE rows > 0;

WITH receipt_status_mismatch AS (
    SELECT count(*) AS rows
    FROM supply_work.supply_routine_inventory_period_inference
    WHERE receipt_window_status IS DISTINCT FROM (
        CASE
            WHEN receipt_handoff_row_count > 0 THEN 'has_receipt_rows'
            ELSE 'no_receipt_rows'
        END
    )
)
INSERT INTO supply_routine_inventory_period_inference_check_failures
SELECT
    'error',
    'receipt_window_status_mismatch',
    rows,
    'Receipt window status must reflect whether receipt rows exist in the window.'
FROM receipt_status_mismatch
WHERE rows > 0;

WITH receipt_key_count_mismatch AS (
    SELECT count(*) AS rows
    FROM supply_work.supply_routine_inventory_period_inference
    WHERE receipt_handoff_row_count IS DISTINCT FROM
        COALESCE(array_length(receipt_handoff_keys, 1), 0)
)
INSERT INTO supply_routine_inventory_period_inference_check_failures
SELECT
    'error',
    'receipt_handoff_key_count_mismatch',
    rows,
    'Receipt handoff key array length must match receipt handoff row count.'
FROM receipt_key_count_mismatch
WHERE rows > 0;

WITH source_key AS (
    SELECT previous_stocktake_handoff_key AS handoff_key
    FROM supply_work.supply_routine_inventory_period_inference
    UNION ALL
    SELECT current_stocktake_handoff_key AS handoff_key
    FROM supply_work.supply_routine_inventory_period_inference
    UNION ALL
    SELECT unnest(receipt_handoff_keys) AS handoff_key
    FROM supply_work.supply_routine_inventory_period_inference
),
missing_source AS (
    SELECT count(*) AS rows
    FROM source_key sk
    LEFT JOIN supply_work.supply_routine_inventory_movement_handoff h
        ON h.inventory_movement_handoff_key = sk.handoff_key
    WHERE h.inventory_movement_handoff_key IS NULL
)
INSERT INTO supply_routine_inventory_period_inference_check_failures
SELECT
    'error',
    'missing_source_handoff_keys',
    rows,
    'Inference source handoff keys must resolve to the movement handoff.'
FROM missing_source
WHERE rows > 0;

SELECT
    severity,
    check_name,
    issue_count,
    details
FROM supply_routine_inventory_period_inference_check_failures
ORDER BY severity, check_name;

DO $$
BEGIN
    IF EXISTS (
        SELECT 1
        FROM supply_routine_inventory_period_inference_check_failures
        WHERE severity = 'error'
    ) THEN
        RAISE EXCEPTION 'Supply routine inventory period inference check failed';
    END IF;
END $$;
