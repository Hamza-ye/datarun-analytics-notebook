-- Build the routine inventory movement handoff.
--
-- Grain:
-- - one row per accepted routine receipt product quantity projection row;
-- - one row per selected routine stocktake snapshot.
--
-- Separation of concerns:
-- - receipt movement quantities come from
--   supply_routine_stock_product_quantity_projection;
-- - selected stock-on-hand snapshots come from
--   supply_routine_stocktake_snapshot_selection;
-- - this surface aligns accepted receipt and stocktake evidence for later
--   inference work.
--
-- This is not a balance table, inferred consumption surface, completeness
-- output, BI mart, AMDD/campaign path, or ICCM path.

CREATE SCHEMA IF NOT EXISTS supply_work;

DROP TABLE IF EXISTS supply_work.supply_routine_inventory_movement_handoff;

CREATE TABLE supply_work.supply_routine_inventory_movement_handoff AS
WITH receipt_source AS (
    SELECT
        q.*,
        CASE
            WHEN q.business_month >= date_trunc('month', CURRENT_DATE)::date
                THEN 'open'
            ELSE 'closed'
        END AS period_state
    FROM supply_work.supply_routine_stock_product_quantity_projection q
    WHERE q.movement_type = 'receipt'
      AND q.authority_status IN ('valid', 'valid_with_warning')
      AND q.product_quantity_eligible_flag = true
),
receipt_rows AS (
    SELECT
        md5(
            concat_ws(
                '|',
                'supply_routine_inventory_movement_handoff',
                'receipt_movement',
                product_quantity_projection_key
            )
        ) AS inventory_movement_handoff_key,
        'receipt_movement'::text AS handoff_row_type,
        target_hf_code,
        target_hf_name,
        stock_org_unit_uid,
        stock_org_unit_code,
        stock_org_unit_name,
        product_key,
        product_family,
        base_unit_key,
        business_date,
        business_month,
        period_state,
        submission_uid AS source_submission_uid,
        event_id AS source_event_id,
        authority_status,
        product_quantity_status AS source_status,
        target_hf_status,
        product_quantity_status,
        1::integer AS movement_sign,
        base_unit_quantity AS movement_base_unit_quantity,
        NULL::numeric AS snapshot_base_unit_quantity,
        product_quantity_projection_key AS source_row_key,
        'supply_routine_stock_product_quantity_projection'::text
            AS source_surface,
        ARRAY[event_id] AS source_detail_event_ids,
        ARRAY[product_quantity_projection_key]
            AS source_product_quantity_projection_keys,
        CASE
            WHEN authority_status = 'valid_with_warning'
              OR target_hf_status = 'valid_with_warning'
              OR product_quantity_status = 'valid_with_warning'
              OR detail_payload_quality_flag IS DISTINCT FROM 'OK'
              OR quantity_quality_flag IS DISTINCT FROM 'OK'
              OR commodity_quality_flag IS DISTINCT FROM 'OK'
              OR period_state = 'open'
                THEN 'eligible_with_warning'
            ELSE 'eligible'
        END AS handoff_status
    FROM receipt_source
),
stocktake_rows AS (
    SELECT
        md5(
            concat_ws(
                '|',
                'supply_routine_inventory_movement_handoff',
                'stocktake_snapshot',
                stocktake_snapshot_selection_key
            )
        ) AS inventory_movement_handoff_key,
        'stocktake_snapshot'::text AS handoff_row_type,
        target_hf_code,
        target_hf_name,
        stock_org_unit_uid,
        stock_org_unit_code,
        stock_org_unit_name,
        product_key,
        product_family,
        base_unit_key,
        selected_business_date AS business_date,
        business_month,
        period_state,
        selected_submission_uid AS source_submission_uid,
        selected_root_event_id AS source_event_id,
        authority_status,
        snapshot_selection_status AS source_status,
        target_hf_status,
        product_quantity_status,
        NULL::integer AS movement_sign,
        NULL::numeric AS movement_base_unit_quantity,
        selected_snapshot_base_unit_quantity AS snapshot_base_unit_quantity,
        stocktake_snapshot_selection_key AS source_row_key,
        'supply_routine_stocktake_snapshot_selection'::text AS source_surface,
        source_detail_event_ids,
        source_product_quantity_projection_keys,
        CASE
            WHEN snapshot_selection_status = 'selected_with_warning'
                THEN 'eligible_with_warning'
            ELSE 'eligible'
        END AS handoff_status
    FROM supply_work.supply_routine_stocktake_snapshot_selection
)
SELECT
    inventory_movement_handoff_key,
    handoff_row_type,
    target_hf_code,
    target_hf_name,
    stock_org_unit_uid,
    stock_org_unit_code,
    stock_org_unit_name,
    product_key,
    product_family,
    base_unit_key,
    business_date,
    business_month,
    period_state,
    source_submission_uid,
    source_event_id,
    authority_status,
    source_status,
    target_hf_status,
    product_quantity_status,
    movement_sign,
    movement_base_unit_quantity,
    snapshot_base_unit_quantity,
    source_row_key,
    source_surface,
    source_detail_event_ids,
    source_product_quantity_projection_keys,
    handoff_status,
    now() AS inventory_movement_handoff_build_timestamp
FROM receipt_rows
UNION ALL
SELECT
    inventory_movement_handoff_key,
    handoff_row_type,
    target_hf_code,
    target_hf_name,
    stock_org_unit_uid,
    stock_org_unit_code,
    stock_org_unit_name,
    product_key,
    product_family,
    base_unit_key,
    business_date,
    business_month,
    period_state,
    source_submission_uid,
    source_event_id,
    authority_status,
    source_status,
    target_hf_status,
    product_quantity_status,
    movement_sign,
    movement_base_unit_quantity,
    snapshot_base_unit_quantity,
    source_row_key,
    source_surface,
    source_detail_event_ids,
    source_product_quantity_projection_keys,
    handoff_status,
    now() AS inventory_movement_handoff_build_timestamp
FROM stocktake_rows;

CREATE UNIQUE INDEX supply_routine_inventory_movement_handoff_key_idx
    ON supply_work.supply_routine_inventory_movement_handoff (
        inventory_movement_handoff_key
    );

CREATE INDEX supply_routine_inventory_movement_handoff_type_month_idx
    ON supply_work.supply_routine_inventory_movement_handoff (
        handoff_row_type,
        business_month,
        period_state
    );

CREATE INDEX supply_routine_inventory_movement_handoff_holder_product_idx
    ON supply_work.supply_routine_inventory_movement_handoff (
        target_hf_code,
        product_key,
        business_month
    );

CREATE INDEX supply_routine_inventory_movement_handoff_source_idx
    ON supply_work.supply_routine_inventory_movement_handoff (
        source_surface,
        source_row_key
    );

COMMENT ON TABLE supply_work.supply_routine_inventory_movement_handoff IS
    'Routine-only inventory movement handoff combining accepted receipt movement rows and selected stocktake snapshots. Not a balance table, inferred consumption, completeness, BI, AMDD/campaign, or ICCM surface.';
