-- Check the routine inventory movement handoff.

\pset null 'NULL'

\echo '1) Handoff counts'
SELECT
    handoff_row_type,
    period_state,
    handoff_status,
    count(*) AS rows,
    count(DISTINCT target_hf_code) AS target_hfs,
    count(DISTINCT product_key) AS products,
    min(business_month) AS min_business_month,
    max(business_month) AS max_business_month,
    sum(movement_base_unit_quantity) AS movement_base_unit_quantity,
    sum(snapshot_base_unit_quantity) AS snapshot_base_unit_quantity
FROM supply_work.supply_routine_inventory_movement_handoff
GROUP BY
    handoff_row_type,
    period_state,
    handoff_status
ORDER BY
    handoff_row_type,
    period_state,
    handoff_status;

\echo '2) Source surfaces'
SELECT
    source_surface,
    handoff_row_type,
    source_status,
    authority_status,
    target_hf_status,
    product_quantity_status,
    count(*) AS rows
FROM supply_work.supply_routine_inventory_movement_handoff
GROUP BY
    source_surface,
    handoff_row_type,
    source_status,
    authority_status,
    target_hf_status,
    product_quantity_status
ORDER BY
    source_surface,
    rows DESC;

\echo '3) Blocking receipt input rows'
SELECT
    movement_type,
    authority_status,
    product_quantity_status,
    product_quantity_eligible_flag,
    count(*) AS rows,
    count(DISTINCT submission_uid) AS submissions,
    count(DISTINCT target_hf_code) AS target_hfs
FROM supply_work.supply_routine_stock_product_quantity_projection
WHERE movement_type = 'receipt'
  AND (
      authority_status NOT IN ('valid', 'valid_with_warning')
      OR product_quantity_eligible_flag IS NOT TRUE
      OR target_hf_code IS NULL
      OR product_key IS NULL
      OR base_unit_key IS NULL
      OR base_unit_quantity IS NULL
  )
GROUP BY
    movement_type,
    authority_status,
    product_quantity_status,
    product_quantity_eligible_flag
ORDER BY rows DESC;

\echo '4) Check failures'
DROP TABLE IF EXISTS supply_routine_inventory_movement_handoff_check_failures;
CREATE TEMP TABLE supply_routine_inventory_movement_handoff_check_failures (
    severity text NOT NULL,
    check_name text NOT NULL,
    issue_count bigint NOT NULL,
    details text NOT NULL
);

WITH grain AS (
    SELECT
        count(*) AS rows,
        count(DISTINCT inventory_movement_handoff_key) AS distinct_keys
    FROM supply_work.supply_routine_inventory_movement_handoff
)
INSERT INTO supply_routine_inventory_movement_handoff_check_failures
SELECT
    'error',
    'duplicate_handoff_key',
    rows - distinct_keys,
    'Inventory movement handoff key must be unique.'
FROM grain
WHERE rows <> distinct_keys;

WITH invalid_type AS (
    SELECT count(*) AS rows
    FROM supply_work.supply_routine_inventory_movement_handoff
    WHERE handoff_row_type NOT IN (
        'receipt_movement',
        'stocktake_snapshot'
    )
)
INSERT INTO supply_routine_inventory_movement_handoff_check_failures
SELECT
    'error',
    'invalid_handoff_row_type',
    rows,
    'Handoff row type must use the accepted vocabulary.'
FROM invalid_type
WHERE rows > 0;

WITH invalid_status AS (
    SELECT count(*) AS rows
    FROM supply_work.supply_routine_inventory_movement_handoff
    WHERE handoff_status NOT IN (
        'eligible',
        'eligible_with_warning'
    )
)
INSERT INTO supply_routine_inventory_movement_handoff_check_failures
SELECT
    'error',
    'invalid_handoff_status',
    rows,
    'Handoff status must use the accepted vocabulary.'
FROM invalid_status
WHERE rows > 0;

WITH expected AS (
    SELECT count(*) AS rows
    FROM supply_work.supply_routine_stock_product_quantity_projection
    WHERE movement_type = 'receipt'
      AND authority_status IN ('valid', 'valid_with_warning')
      AND product_quantity_eligible_flag = true
),
actual AS (
    SELECT count(*) AS rows
    FROM supply_work.supply_routine_inventory_movement_handoff
    WHERE handoff_row_type = 'receipt_movement'
)
INSERT INTO supply_routine_inventory_movement_handoff_check_failures
SELECT
    'error',
    'receipt_handoff_row_count_mismatch',
    actual.rows,
    'Receipt handoff rows must equal eligible routine receipt product rows.'
FROM expected
CROSS JOIN actual
WHERE expected.rows <> actual.rows;

WITH expected AS (
    SELECT count(*) AS rows
    FROM supply_work.supply_routine_stocktake_snapshot_selection
),
actual AS (
    SELECT count(*) AS rows
    FROM supply_work.supply_routine_inventory_movement_handoff
    WHERE handoff_row_type = 'stocktake_snapshot'
)
INSERT INTO supply_routine_inventory_movement_handoff_check_failures
SELECT
    'error',
    'stocktake_handoff_row_count_mismatch',
    actual.rows,
    'Stocktake handoff rows must equal selected stocktake snapshots.'
FROM expected
CROSS JOIN actual
WHERE expected.rows <> actual.rows;

WITH missing_required AS (
    SELECT count(*) AS rows
    FROM supply_work.supply_routine_inventory_movement_handoff
    WHERE target_hf_code IS NULL
       OR product_key IS NULL
       OR base_unit_key IS NULL
       OR business_month IS NULL
       OR period_state IS NULL
       OR source_submission_uid IS NULL
       OR source_event_id IS NULL
       OR authority_status IS NULL
       OR source_status IS NULL
       OR source_row_key IS NULL
       OR source_surface IS NULL
       OR handoff_status IS NULL
       OR (
           handoff_row_type = 'receipt_movement'
           AND movement_base_unit_quantity IS NULL
       )
       OR (
           handoff_row_type = 'stocktake_snapshot'
           AND snapshot_base_unit_quantity IS NULL
       )
)
INSERT INTO supply_routine_inventory_movement_handoff_check_failures
SELECT
    'error',
    'handoff_rows_missing_required_values',
    rows,
    'Handoff rows must carry holder, product, period, source, status, and the relevant quantity.'
FROM missing_required
WHERE rows > 0;

WITH receipt_mismatch AS (
    SELECT count(*) AS rows
    FROM supply_work.supply_routine_inventory_movement_handoff h
    JOIN supply_work.supply_routine_stock_product_quantity_projection q
        ON q.product_quantity_projection_key = h.source_row_key
    WHERE h.handoff_row_type = 'receipt_movement'
      AND (
          h.source_surface IS DISTINCT FROM
              'supply_routine_stock_product_quantity_projection'
          OR q.movement_type IS DISTINCT FROM 'receipt'
          OR h.movement_sign IS DISTINCT FROM 1
          OR h.movement_base_unit_quantity IS DISTINCT FROM q.base_unit_quantity
          OR h.snapshot_base_unit_quantity IS NOT NULL
          OR h.source_submission_uid IS DISTINCT FROM q.submission_uid
          OR h.source_event_id IS DISTINCT FROM q.event_id
      )
)
INSERT INTO supply_routine_inventory_movement_handoff_check_failures
SELECT
    'error',
    'receipt_quantity_or_lineage_mismatch',
    rows,
    'Receipt handoff rows must retain positive movement quantity and source lineage from the product projection.'
FROM receipt_mismatch
WHERE rows > 0;

WITH stocktake_mismatch AS (
    SELECT count(*) AS rows
    FROM supply_work.supply_routine_inventory_movement_handoff h
    JOIN supply_work.supply_routine_stocktake_snapshot_selection s
        ON s.stocktake_snapshot_selection_key = h.source_row_key
    WHERE h.handoff_row_type = 'stocktake_snapshot'
      AND (
          h.source_surface IS DISTINCT FROM
              'supply_routine_stocktake_snapshot_selection'
          OR h.movement_sign IS NOT NULL
          OR h.movement_base_unit_quantity IS NOT NULL
          OR h.snapshot_base_unit_quantity
                IS DISTINCT FROM s.selected_snapshot_base_unit_quantity
          OR h.source_submission_uid IS DISTINCT FROM s.selected_submission_uid
          OR h.source_event_id IS DISTINCT FROM s.selected_root_event_id
          OR h.source_detail_event_ids IS DISTINCT FROM s.source_detail_event_ids
          OR h.source_product_quantity_projection_keys
                IS DISTINCT FROM s.source_product_quantity_projection_keys
      )
)
INSERT INTO supply_routine_inventory_movement_handoff_check_failures
SELECT
    'error',
    'stocktake_quantity_or_lineage_mismatch',
    rows,
    'Stocktake handoff rows must retain stock-on-hand quantity and selected snapshot lineage.'
FROM stocktake_mismatch
WHERE rows > 0;

WITH period_mismatch AS (
    SELECT count(*) AS rows
    FROM supply_work.supply_routine_inventory_movement_handoff
    WHERE period_state IS DISTINCT FROM (
        CASE
            WHEN business_month >= date_trunc('month', CURRENT_DATE)::date
                THEN 'open'
            ELSE 'closed'
        END
    )
)
INSERT INTO supply_routine_inventory_movement_handoff_check_failures
SELECT
    'error',
    'period_state_mismatch',
    rows,
    'Period state must follow the accepted simple calendar rule.'
FROM period_mismatch
WHERE rows > 0;

WITH warning_not_visible AS (
    SELECT count(*) AS rows
    FROM supply_work.supply_routine_inventory_movement_handoff
    WHERE handoff_status <> 'eligible_with_warning'
      AND (
          authority_status = 'valid_with_warning'
          OR target_hf_status = 'valid_with_warning'
          OR source_status IN (
              'valid_with_warning',
              'selected_with_warning'
          )
          OR product_quantity_status = 'valid_with_warning'
          OR period_state = 'open'
      )
)
INSERT INTO supply_routine_inventory_movement_handoff_check_failures
SELECT
    'error',
    'warning_conditions_not_visible',
    rows,
    'Accepted warning/status conditions must be marked eligible_with_warning.'
FROM warning_not_visible
WHERE rows > 0;

WITH blocking_receipt_rows AS (
    SELECT count(*) AS rows
    FROM supply_work.supply_routine_stock_product_quantity_projection
    WHERE movement_type = 'receipt'
      AND (
          authority_status NOT IN ('valid', 'valid_with_warning')
          OR product_quantity_eligible_flag IS NOT TRUE
          OR target_hf_code IS NULL
          OR product_key IS NULL
          OR base_unit_key IS NULL
          OR base_unit_quantity IS NULL
      )
)
INSERT INTO supply_routine_inventory_movement_handoff_check_failures
SELECT
    'error',
    'blocking_receipt_input_rows',
    rows,
    'Blocking receipt input rows must be resolved or explicitly decided before this handoff is accepted.'
FROM blocking_receipt_rows
WHERE rows > 0;

WITH unexpected_source AS (
    SELECT count(*) AS rows
    FROM supply_work.supply_routine_inventory_movement_handoff
    WHERE source_surface NOT IN (
        'supply_routine_stock_product_quantity_projection',
        'supply_routine_stocktake_snapshot_selection'
    )
)
INSERT INTO supply_routine_inventory_movement_handoff_check_failures
SELECT
    'error',
    'unexpected_source_surface',
    rows,
    'Movement handoff must only expose accepted routine product quantity and selected stocktake sources.'
FROM unexpected_source
WHERE rows > 0;

WITH missing_source_keys AS (
    SELECT count(*) AS rows
    FROM supply_work.supply_routine_inventory_movement_handoff
    WHERE source_detail_event_ids IS NULL
       OR array_length(source_detail_event_ids, 1) IS NULL
       OR array_length(source_detail_event_ids, 1) = 0
       OR source_product_quantity_projection_keys IS NULL
       OR array_length(source_product_quantity_projection_keys, 1) IS NULL
       OR array_length(source_product_quantity_projection_keys, 1) = 0
)
INSERT INTO supply_routine_inventory_movement_handoff_check_failures
SELECT
    'error',
    'handoff_rows_missing_source_keys',
    rows,
    'Handoff rows must retain source event and product quantity projection keys.'
FROM missing_source_keys
WHERE rows > 0;

SELECT
    severity,
    check_name,
    issue_count,
    details
FROM supply_routine_inventory_movement_handoff_check_failures
ORDER BY severity, check_name;

DO $$
BEGIN
    IF EXISTS (
        SELECT 1
        FROM supply_routine_inventory_movement_handoff_check_failures
        WHERE severity = 'error'
    ) THEN
        RAISE EXCEPTION 'Supply routine inventory movement handoff check failed';
    END IF;
END $$;
