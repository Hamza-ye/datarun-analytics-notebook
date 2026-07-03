-- Profile routine inferred/apparent period inference inputs.
--
-- This profile reads only the checked routine inventory movement handoff. It
-- does not create an inference table and does not consume completeness, BI,
-- AMDD/campaign, ICCM, or parked downstream candidates.

\pset null 'NULL'

\echo '1) Movement handoff rows'
SELECT
    handoff_row_type,
    period_state,
    handoff_status,
    count(*) AS rows,
    count(DISTINCT target_hf_code) AS target_hfs,
    count(DISTINCT product_key) AS products,
    min(business_month) AS min_business_month,
    max(business_month) AS max_business_month
FROM supply_work.supply_routine_inventory_movement_handoff
GROUP BY
    handoff_row_type,
    period_state,
    handoff_status
ORDER BY
    handoff_row_type,
    period_state,
    handoff_status;

\echo '2) Stocktake pair classes'
WITH stocktake AS (
    SELECT
        target_hf_code,
        product_key,
        business_month,
        period_state,
        snapshot_base_unit_quantity,
        source_row_key,
        handoff_status,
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
        lag(source_row_key) OVER (
            PARTITION BY target_hf_code, product_key
            ORDER BY business_month
        ) AS previous_source_row_key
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

\echo '3) Closed consecutive inference profile'
WITH stocktake AS (
    SELECT
        target_hf_code,
        product_key,
        business_month,
        period_state,
        snapshot_base_unit_quantity,
        source_row_key,
        handoff_status,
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
        lag(source_row_key) OVER (
            PARTITION BY target_hf_code, product_key
            ORDER BY business_month
        ) AS previous_source_row_key
    FROM supply_work.supply_routine_inventory_movement_handoff
    WHERE handoff_row_type = 'stocktake_snapshot'
),
candidate_pair AS (
    SELECT *
    FROM stocktake
    WHERE period_state = 'closed'
      AND previous_period_state = 'closed'
      AND business_month = (
          previous_business_month + INTERVAL '1 month'
      )::date
),
windowed AS (
    SELECT
        p.target_hf_code,
        p.product_key,
        p.previous_business_month,
        p.business_month,
        p.previous_snapshot_base_unit_quantity,
        p.snapshot_base_unit_quantity,
        count(r.inventory_movement_handoff_key) AS receipt_rows,
        COALESCE(sum(r.movement_base_unit_quantity), 0) AS receipt_quantity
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
        p.snapshot_base_unit_quantity
),
inferred AS (
    SELECT
        *,
        previous_snapshot_base_unit_quantity
            + receipt_quantity
            - snapshot_base_unit_quantity AS inferred_consumption_quantity
    FROM windowed
)
SELECT
    count(*) AS inference_windows,
    count(*) FILTER (WHERE receipt_rows = 0) AS windows_without_receipts,
    count(*) FILTER (WHERE receipt_rows > 0) AS windows_with_receipts,
    count(*) FILTER (WHERE inferred_consumption_quantity < 0)
        AS negative_inference_windows,
    count(*) FILTER (WHERE inferred_consumption_quantity = 0)
        AS zero_inference_windows,
    count(*) FILTER (WHERE inferred_consumption_quantity > 0)
        AS positive_inference_windows,
    min(inferred_consumption_quantity) AS min_inferred_consumption_quantity,
    max(inferred_consumption_quantity) AS max_inferred_consumption_quantity,
    sum(receipt_quantity) AS receipt_quantity,
    sum(inferred_consumption_quantity) AS inferred_consumption_quantity
FROM inferred;

\echo '4) Closed consecutive inference profile by product'
WITH stocktake AS (
    SELECT
        target_hf_code,
        product_key,
        business_month,
        period_state,
        snapshot_base_unit_quantity,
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
        ) AS previous_snapshot_base_unit_quantity
    FROM supply_work.supply_routine_inventory_movement_handoff
    WHERE handoff_row_type = 'stocktake_snapshot'
),
candidate_pair AS (
    SELECT *
    FROM stocktake
    WHERE period_state = 'closed'
      AND previous_period_state = 'closed'
      AND business_month = (
          previous_business_month + INTERVAL '1 month'
      )::date
),
windowed AS (
    SELECT
        p.product_key,
        p.target_hf_code,
        p.previous_business_month,
        p.business_month,
        p.previous_snapshot_base_unit_quantity,
        p.snapshot_base_unit_quantity,
        count(r.inventory_movement_handoff_key) AS receipt_rows,
        COALESCE(sum(r.movement_base_unit_quantity), 0) AS receipt_quantity
    FROM candidate_pair p
    LEFT JOIN supply_work.supply_routine_inventory_movement_handoff r
        ON r.handoff_row_type = 'receipt_movement'
       AND r.target_hf_code = p.target_hf_code
       AND r.product_key = p.product_key
       AND r.business_month > p.previous_business_month
       AND r.business_month <= p.business_month
    GROUP BY
        p.product_key,
        p.target_hf_code,
        p.previous_business_month,
        p.business_month,
        p.previous_snapshot_base_unit_quantity,
        p.snapshot_base_unit_quantity
),
inferred AS (
    SELECT
        *,
        previous_snapshot_base_unit_quantity
            + receipt_quantity
            - snapshot_base_unit_quantity AS inferred_consumption_quantity
    FROM windowed
)
SELECT
    product_key,
    count(*) AS inference_windows,
    count(*) FILTER (WHERE receipt_rows = 0) AS windows_without_receipts,
    count(*) FILTER (WHERE receipt_rows > 0) AS windows_with_receipts,
    count(*) FILTER (WHERE inferred_consumption_quantity < 0)
        AS negative_inference_windows,
    sum(receipt_quantity) AS receipt_quantity,
    sum(inferred_consumption_quantity) AS inferred_consumption_quantity
FROM inferred
GROUP BY product_key
ORDER BY product_key;
