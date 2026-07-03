-- Build the routine stock product/quantity projection.
--
-- Grain:
-- - one detail row from supply_routine_stock_movement_observed_detail.
--
-- Separation of concerns:
-- - observed source values come from supply_routine_stock_movement_observed_detail;
-- - routine authority context comes from supply_routine_stock_movement_authority_projection;
-- - product/unit meaning comes from product_work.supply_product_unit_bridge.
--
-- This is not an inventory ledger, consumption method, completeness surface, or
-- BI mart.

CREATE SCHEMA IF NOT EXISTS supply_work;

DROP TABLE IF EXISTS supply_work.supply_routine_stock_product_quantity_projection;

CREATE TABLE supply_work.supply_routine_stock_product_quantity_projection AS
WITH bridge_category AS (
    SELECT
        source_system,
        source_category_value,
        count(DISTINCT source_quantity_context) AS supported_context_count
    FROM product_work.supply_product_unit_bridge
    GROUP BY source_system, source_category_value
),
observed_detail AS (
    SELECT
        f.*,
        CASE
            WHEN f.movement_type = 'receipt' THEN 'movement_quantity'
            WHEN f.movement_type = 'stocktake' THEN 'stocktake_balance'
            ELSE 'unsupported_source_quantity_context'
        END AS source_quantity_context
    FROM supply_work.supply_routine_stock_movement_observed_detail f
    WHERE f.row_role = 'detail'
),
joined AS (
    SELECT
        f.source_row_id AS product_quantity_projection_key,
        f.source_row_id AS observed_work_source_row_id,
        'supply_routine_stock_movement_observed_detail'::text
            AS observed_work_source_surface,
        a.movement_projection_key AS authority_projection_key,
        f.source_system,
        f.source_layer,
        f.movement_type,
        f.source_quantity_context,
        f.event_id,
        f.parent_event_id,
        f.submission_uid,
        f.assigned_assignment_uid AS assignment_uid,
        f.assigned_team_uid AS team_uid,
        a.actor_team_code,
        a.stock_org_unit_uid,
        a.stock_org_unit_code,
        a.stock_org_unit_name,
        a.source_mu_org_unit_uid,
        a.source_mu_org_unit_code,
        a.source_mu_org_unit_name,
        a.target_hf_code,
        a.target_hf_name,
        a.target_hf_match_method,
        a.target_hf_status,
        a.authority_status,
        a.route_context_status,
        f.business_date,
        f.business_month,
        f.commodity_raw_code::text AS source_category_value,
        f.commodity_value_ref_type AS source_category_ref_type,
        f.commodity_value_ref_uid AS source_category_ref_uid,
        f.commodity_option_code AS source_category_option_code,
        f.commodity_option_name AS source_category_option_name,
        f.quantity_raw_text,
        f.quantity_raw,
        f.stocktake_consumed_quantity_raw,
        f.detail_payload_quality_flag,
        f.quantity_quality_flag,
        f.commodity_quality_flag,
        f.quantity_metric_eligible_flag AS observed_quantity_eligible_flag,
        b.product_key,
        b.product_family,
        b.submitted_unit_key,
        b.base_unit_key,
        b.base_unit_multiplier,
        CASE
            WHEN b.source_category_value IS NULL OR f.quantity_raw IS NULL
                THEN NULL
            ELSE f.quantity_raw * b.base_unit_multiplier
        END AS base_unit_quantity,
        b.rule_status AS product_rule_status,
        b.rule_status_reason AS product_rule_status_reason,
        b.decision_gate_id,
        bc.supported_context_count IS NOT NULL AS source_category_known_flag
    FROM observed_detail f
    LEFT JOIN product_work.supply_product_unit_bridge b
        ON b.source_system = 'datarun_public'
       AND b.source_category_value = f.commodity_raw_code::text
       AND b.source_quantity_context = f.source_quantity_context
    LEFT JOIN bridge_category bc
        ON bc.source_system = 'datarun_public'
       AND bc.source_category_value = f.commodity_raw_code::text
    LEFT JOIN supply_work.supply_routine_stock_movement_authority_projection a
        ON a.movement_projection_key = f.source_row_id
),
statused AS (
    SELECT
        j.*,
        CASE
            WHEN j.quantity_quality_flag IS DISTINCT FROM 'OK'
                THEN 'unusable_quantity'
            WHEN j.product_rule_status IS NOT NULL THEN j.product_rule_status
            WHEN j.source_category_known_flag THEN 'unexpected_source_quantity_context'
            ELSE 'unmapped_source_category'
        END AS product_quantity_status,
        CASE
            WHEN j.quantity_quality_flag IS DISTINCT FROM 'OK'
                THEN coalesce(j.quantity_quality_flag, 'missing_quantity_quality')
            WHEN j.product_rule_status IS NOT NULL THEN j.product_rule_status_reason
            WHEN j.source_category_known_flag
                THEN 'source_category_supported_in_other_context'
            WHEN j.commodity_quality_flag IS DISTINCT FROM 'OK'
                THEN coalesce(j.commodity_quality_flag, 'missing_commodity_quality')
            ELSE 'source_category_not_in_bridge'
        END AS product_quantity_status_reason
    FROM joined j
)
SELECT
    product_quantity_projection_key,
    observed_work_source_row_id,
    observed_work_source_surface,
    authority_projection_key,
    source_system,
    source_layer,
    movement_type,
    source_quantity_context,
    event_id,
    parent_event_id,
    submission_uid,
    assignment_uid,
    team_uid,
    actor_team_code,
    stock_org_unit_uid,
    stock_org_unit_code,
    stock_org_unit_name,
    source_mu_org_unit_uid,
    source_mu_org_unit_code,
    source_mu_org_unit_name,
    target_hf_code,
    target_hf_name,
    target_hf_match_method,
    target_hf_status,
    authority_status,
    route_context_status,
    business_date,
    business_month,
    source_category_value,
    source_category_ref_type,
    source_category_ref_uid,
    source_category_option_code,
    source_category_option_name,
    quantity_raw_text,
    quantity_raw,
    stocktake_consumed_quantity_raw,
    product_key,
    product_family,
    submitted_unit_key,
    base_unit_key,
    base_unit_multiplier,
    base_unit_quantity,
    product_rule_status,
    product_rule_status_reason,
    decision_gate_id,
    product_quantity_status,
    product_quantity_status_reason,
    (
        observed_quantity_eligible_flag
        AND product_quantity_status IN ('valid', 'valid_with_warning')
    ) AS product_quantity_eligible_flag,
    detail_payload_quality_flag,
    quantity_quality_flag,
    commodity_quality_flag,
    observed_quantity_eligible_flag,
    now() AS projection_build_timestamp
FROM statused;

CREATE UNIQUE INDEX supply_routine_stock_product_qty_projection_key_idx
    ON supply_work.supply_routine_stock_product_quantity_projection (
        product_quantity_projection_key
    );

CREATE INDEX supply_routine_stock_product_qty_projection_month_idx
    ON supply_work.supply_routine_stock_product_quantity_projection (
        movement_type,
        business_month
    );

CREATE INDEX supply_routine_stock_product_qty_projection_product_idx
    ON supply_work.supply_routine_stock_product_quantity_projection (
        product_key,
        product_quantity_status
    );

CREATE INDEX supply_routine_stock_product_qty_projection_target_idx
    ON supply_work.supply_routine_stock_product_quantity_projection (
        target_hf_code,
        product_key,
        business_month
    );

COMMENT ON TABLE supply_work.supply_routine_stock_product_quantity_projection IS
    'Routine stock detail projection with product bridge and base-unit quantity. Not an inventory ledger, consumption method, completeness surface, or BI mart.';
