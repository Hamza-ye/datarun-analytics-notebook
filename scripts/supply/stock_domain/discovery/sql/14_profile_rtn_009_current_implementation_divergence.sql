-- RTN-009 read-only standing profile for the current routine implementation.
--
-- Purpose: quantify freshness, semantic-risk cohorts, and downstream impact
-- while comparing current work with accepted ADR-001 through ADR-008.
-- Existing objects are evidence under review, not target authority.

\pset null 'NULL'
\pset pager off
\timing on

BEGIN;

\echo 'RTN009-01 exact routine source standing'
WITH source_scope AS (
    SELECT *
    FROM (VALUES
        ('receipt', 'OKP7MWeEEZe', 'z0xxGWenaov'),
        ('stocktake', 'c1bnCUk9Ywi', 'eKCIxhng48k')
    ) p(domain_role, activity_uid, template_uid)
)
SELECT
    p.domain_role,
    count(*) FILTER (
        WHERE NOT COALESCE(ds.deleted, false) AND ds.deleted_at IS NULL
    ) AS active_submissions,
    max(ds.created_date) FILTER (
        WHERE NOT COALESCE(ds.deleted, false) AND ds.deleted_at IS NULL
    ) AS latest_server_created_at,
    max(ds.last_modified_date) FILTER (
        WHERE NOT COALESCE(ds.deleted, false) AND ds.deleted_at IS NULL
    ) AS latest_server_modified_at
FROM source_scope p
JOIN public.data_submission ds
  ON ds.activity_uid = p.activity_uid
 AND ds.template_uid = p.template_uid
GROUP BY p.domain_role
ORDER BY p.domain_role;

\echo 'RTN009-02 materialized routine object standing and watermarks'
SELECT
    'product_quantity_projection' AS object_role,
    count(*) AS rows,
    count(DISTINCT submission_uid) AS source_submissions,
    min(projection_build_timestamp) AS built_at_min,
    max(projection_build_timestamp) AS built_at_max
FROM supply_work.supply_routine_stock_product_quantity_projection
UNION ALL
SELECT
    'stocktake_snapshot_selection',
    count(*),
    count(DISTINCT selected_submission_uid),
    min(snapshot_selection_build_timestamp),
    max(snapshot_selection_build_timestamp)
FROM supply_work.supply_routine_stocktake_snapshot_selection
UNION ALL
SELECT
    'inventory_movement_handoff',
    count(*),
    count(DISTINCT source_submission_uid),
    min(inventory_movement_handoff_build_timestamp),
    max(inventory_movement_handoff_build_timestamp)
FROM supply_work.supply_routine_inventory_movement_handoff
UNION ALL
SELECT
    'inventory_period_inference',
    count(*),
    NULL::bigint,
    min(inventory_period_inference_build_timestamp),
    max(inventory_period_inference_build_timestamp)
FROM supply_work.supply_routine_inventory_period_inference
UNION ALL
SELECT
    'hf_reporting_completeness_mvp',
    count(*),
    NULL::bigint,
    min(built_at),
    max(built_at)
FROM supply_work.supply_hf_reporting_completeness_month_mvp
ORDER BY object_role;

\echo 'RTN009-03 product/UOM effect standing'
SELECT
    movement_type,
    product_key,
    submitted_unit_key,
    base_unit_key,
    product_rule_status,
    product_quantity_eligible_flag,
    count(*) AS detail_rows,
    count(DISTINCT submission_uid) AS submissions,
    sum(base_unit_quantity) AS base_unit_quantity
FROM supply_work.supply_routine_stock_product_quantity_projection
GROUP BY
    movement_type,
    product_key,
    submitted_unit_key,
    base_unit_key,
    product_rule_status,
    product_quantity_eligible_flag
ORDER BY movement_type, product_key, product_rule_status;

SELECT
    count(*) FILTER (
        WHERE product_key IN ('primaquine_15mg', 'primaquine_7_5mg')
    ) AS primaquine_rows,
    count(*) FILTER (
        WHERE product_key IN ('primaquine_15mg', 'primaquine_7_5mg')
          AND product_quantity_eligible_flag
    ) AS primaquine_rows_currently_effect_eligible,
    count(*) FILTER (
        WHERE product_key LIKE 'act%'
          AND base_unit_key = 'current_convention_unit'
    ) AS act_rows_with_placeholder_base_unit,
    count(*) FILTER (
        WHERE product_key IN ('primaquine_15mg', 'primaquine_7_5mg')
          AND base_unit_key = 'current_convention_unit'
    ) AS primaquine_rows_with_placeholder_base_unit
FROM supply_work.supply_routine_stock_product_quantity_projection;

\echo 'RTN009-04 current monthly stocktake selector risk cohorts'
SELECT
    count(*) AS selected_hf_product_months,
    count(*) FILTER (WHERE duplicate_product_rows_in_submission_flag)
        AS selected_with_repeated_product_rows,
    count(*) FILTER (WHERE competing_submission_count > 1)
        AS selected_with_competing_submission_uids,
    count(*) FILTER (WHERE created_order_disagreement_flag)
        AS modified_vs_created_selector_disagreement,
    count(*) FILTER (WHERE period_state = 'open') AS open_period_rows,
    count(*) FILTER (WHERE business_month >= date_trunc('month', CURRENT_DATE)::date)
        AS current_or_future_period_rows,
    min(snapshot_selection_build_timestamp) AS built_at_min,
    max(snapshot_selection_build_timestamp) AS built_at_max
FROM supply_work.supply_routine_stocktake_snapshot_selection;

SELECT
    product_key,
    count(*) AS selected_rows,
    count(*) FILTER (WHERE duplicate_product_rows_in_submission_flag)
        AS repeated_product_rows,
    count(*) FILTER (WHERE competing_submission_count > 1)
        AS competing_submission_rows,
    count(*) FILTER (WHERE created_order_disagreement_flag)
        AS selector_disagreement_rows
FROM supply_work.supply_routine_stocktake_snapshot_selection
GROUP BY product_key
ORDER BY product_key;

\echo 'RTN009-05 movement handoff semantic standing'
SELECT
    handoff_row_type,
    period_state,
    handoff_status,
    count(*) AS rows,
    count(*) FILTER (WHERE product_key IN (
        'primaquine_15mg', 'primaquine_7_5mg'
    )) AS primaquine_rows,
    count(*) FILTER (WHERE handoff_row_type = 'receipt_movement'
                     AND movement_base_unit_quantity = 0)
        AS zero_effect_receipt_rows
FROM supply_work.supply_routine_inventory_movement_handoff
GROUP BY handoff_row_type, period_state, handoff_status
ORDER BY handoff_row_type, period_state, handoff_status;

\echo 'RTN009-06 legacy period inference standing'
SELECT
    count(*) AS inference_rows,
    count(*) FILTER (WHERE inferred_consumption_base_unit_quantity > 0)
        AS positive_rows,
    count(*) FILTER (WHERE inferred_consumption_base_unit_quantity = 0)
        AS zero_rows,
    count(*) FILTER (WHERE inferred_consumption_base_unit_quantity < 0)
        AS negative_rows,
    count(*) FILTER (WHERE receipt_window_status = 'has_receipt_rows')
        AS rows_with_receipt_rows,
    count(*) FILTER (WHERE receipt_window_status = 'no_receipt_rows')
        AS rows_without_receipt_rows,
    count(*) FILTER (WHERE product_key IN (
        'primaquine_15mg', 'primaquine_7_5mg'
    )) AS primaquine_inference_rows,
    min(inventory_period_inference_build_timestamp) AS built_at_min,
    max(inventory_period_inference_build_timestamp) AS built_at_max
FROM supply_work.supply_routine_inventory_period_inference;

SELECT
    product_key,
    base_unit_key,
    count(*) AS inference_rows,
    count(*) FILTER (WHERE negative_inference_flag) AS negative_rows,
    count(*) FILTER (WHERE receipt_window_status = 'has_receipt_rows')
        AS rows_with_receipt_rows
FROM supply_work.supply_routine_inventory_period_inference
GROUP BY product_key, base_unit_key
ORDER BY product_key;

\echo 'RTN009-07 parked completeness object standing'
SELECT
    as_of_date,
    period_start_date,
    period_complete_flag,
    reporting_completeness_status,
    count(*) AS rows,
    sum(actual_submission_count) AS additive_submission_count,
    count(*) FILTER (WHERE reported_flag) AS reported_rows,
    count(*) FILTER (WHERE missing_denominator_flag) AS missing_rows,
    count(*) FILTER (WHERE pending_current_period_flag) AS pending_rows,
    min(built_at) AS built_at_min,
    max(built_at) AS built_at_max
FROM supply_work.supply_hf_reporting_completeness_month_mvp
GROUP BY
    as_of_date,
    period_start_date,
    period_complete_flag,
    reporting_completeness_status
ORDER BY period_start_date, reporting_completeness_status;

\echo 'RTN009-08 downstream stored surfaces carrying legacy routine inference'
SELECT
    'amdd_routine_campaign_boundary_interface' AS downstream_role,
    count(*) AS rows,
    count(*) FILTER (WHERE routine_negative_inference_flag) AS negative_rows,
    min(amdd_routine_campaign_boundary_build_timestamp) AS built_at_min,
    max(amdd_routine_campaign_boundary_build_timestamp) AS built_at_max
FROM supply_work.supply_amdd_routine_campaign_boundary_interface
UNION ALL
SELECT
    'amdd_routine_boundary_reporting_projection',
    count(*),
    count(*) FILTER (WHERE routine_negative_inference_flag),
    min(boundary_reporting_projection_build_timestamp),
    max(boundary_reporting_projection_build_timestamp)
FROM supply_work.supply_amdd_routine_boundary_reporting_projection
ORDER BY downstream_role;

ROLLBACK;
