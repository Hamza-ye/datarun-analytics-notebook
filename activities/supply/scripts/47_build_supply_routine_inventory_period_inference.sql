-- Build routine inferred/apparent inventory periods.
--
-- Grain:
-- - one row per target HF + product + current stocktake business month, where
--   the current and previous selected stocktake months are closed and
--   consecutive.
--
-- This surface calculates inferred/apparent consumption from the checked
-- movement handoff. It is not source-reported consumption, a balance ledger,
-- completeness/readiness output, BI mart, AMDD/campaign path, or ICCM path.

CREATE SCHEMA IF NOT EXISTS supply_work;

DROP TABLE IF EXISTS supply_work.supply_routine_inventory_period_inference;

CREATE TABLE supply_work.supply_routine_inventory_period_inference AS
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
        target_hf_name,
        stock_org_unit_uid,
        stock_org_unit_code,
        stock_org_unit_name,
        product_key,
        product_family,
        base_unit_key,
        previous_business_month,
        business_month,
        period_state,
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
receipt_window AS (
    SELECT
        p.target_hf_code,
        p.target_hf_name,
        p.stock_org_unit_uid,
        p.stock_org_unit_code,
        p.stock_org_unit_name,
        p.product_key,
        p.product_family,
        p.base_unit_key,
        p.previous_business_month,
        p.business_month,
        p.period_state,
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
        p.target_hf_name,
        p.stock_org_unit_uid,
        p.stock_org_unit_code,
        p.stock_org_unit_name,
        p.product_key,
        p.product_family,
        p.base_unit_key,
        p.previous_business_month,
        p.business_month,
        p.period_state,
        p.previous_snapshot_base_unit_quantity,
        p.current_snapshot_base_unit_quantity,
        p.previous_stocktake_handoff_key,
        p.current_stocktake_handoff_key,
        p.previous_stocktake_handoff_status,
        p.current_stocktake_handoff_status
),
calculated AS (
    SELECT
        *,
        previous_snapshot_base_unit_quantity
            + receipt_window_base_unit_quantity
            - current_snapshot_base_unit_quantity
            AS inferred_consumption_base_unit_quantity
    FROM receipt_window
)
SELECT
    md5(
        concat_ws(
            '|',
            'supply_routine_inventory_period_inference',
            target_hf_code,
            product_key,
            previous_business_month::text,
            business_month::text
        )
    ) AS inventory_period_inference_key,
    target_hf_code,
    target_hf_name,
    stock_org_unit_uid,
    stock_org_unit_code,
    stock_org_unit_name,
    product_key,
    product_family,
    base_unit_key,
    previous_business_month,
    business_month,
    period_state,
    previous_snapshot_base_unit_quantity,
    receipt_window_base_unit_quantity,
    current_snapshot_base_unit_quantity,
    inferred_consumption_base_unit_quantity,
    receipt_handoff_row_count,
    CASE
        WHEN receipt_handoff_row_count > 0 THEN 'has_receipt_rows'
        ELSE 'no_receipt_rows'
    END AS receipt_window_status,
    inferred_consumption_base_unit_quantity < 0 AS negative_inference_flag,
    previous_stocktake_handoff_status,
    current_stocktake_handoff_status,
    receipt_warning_row_count,
    CASE
        WHEN previous_stocktake_handoff_status = 'eligible_with_warning'
          OR current_stocktake_handoff_status = 'eligible_with_warning'
          OR receipt_warning_row_count > 0
          OR inferred_consumption_base_unit_quantity < 0
            THEN 'inferred_with_warning'
        ELSE 'inferred'
    END AS inference_status,
    previous_stocktake_handoff_key,
    current_stocktake_handoff_key,
    receipt_handoff_keys,
    now() AS inventory_period_inference_build_timestamp
FROM calculated;

CREATE UNIQUE INDEX supply_routine_inventory_period_inference_key_idx
    ON supply_work.supply_routine_inventory_period_inference (
        inventory_period_inference_key
    );

CREATE UNIQUE INDEX supply_routine_inventory_period_inference_grain_idx
    ON supply_work.supply_routine_inventory_period_inference (
        target_hf_code,
        product_key,
        business_month
    );

CREATE INDEX supply_routine_inventory_period_inference_status_idx
    ON supply_work.supply_routine_inventory_period_inference (
        inference_status,
        negative_inference_flag,
        receipt_window_status
    );

CREATE INDEX supply_routine_inventory_period_inference_month_idx
    ON supply_work.supply_routine_inventory_period_inference (
        business_month,
        previous_business_month
    );

COMMENT ON TABLE supply_work.supply_routine_inventory_period_inference IS
    'Routine-only inferred/apparent consumption periods from closed consecutive selected stocktakes and accepted receipt windows. Not source-reported consumption, a balance ledger, completeness, BI, AMDD/campaign, or ICCM surface.';
