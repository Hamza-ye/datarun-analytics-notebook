-- Build the AMDD/routine campaign-boundary interface.
--
-- Grain:
-- - one row per AMDD activity + routine target holder + product/base-unit +
--   previous/current routine business month window.
--
-- Separation of concerns:
-- - routine inferred/apparent values are copied unchanged;
-- - AMDD target-holder visit context is carried beside routine windows;
-- - damaged/expired AMDD evidence remains visible as side evidence;
-- - no routine quantity is overwritten by AMDD quantities.
--
-- This is not a routine adjustment, official opening balance, final closeout,
-- BI mart, completeness output, generic campaign model, or parked middle-chain
-- stock-effect surface.

CREATE SCHEMA IF NOT EXISTS supply_work;

DROP TABLE IF EXISTS supply_work.supply_amdd_routine_campaign_boundary_interface;

CREATE TABLE supply_work.supply_amdd_routine_campaign_boundary_interface AS
WITH amdd_window AS (
    SELECT
        activity_uid,
        min(planned_start_date) AS planned_start_date,
        max(planned_end_date) AS planned_end_date,
        date_trunc('month', min(planned_start_date))::date AS campaign_month
    FROM supply_work.supply_amdd_stocktake_snapshot_selection
    GROUP BY activity_uid
),
routine_scoped AS (
    SELECT
        w.activity_uid,
        w.planned_start_date,
        w.planned_end_date,
        w.campaign_month,
        r.*,
        CASE
            WHEN r.business_month = w.campaign_month
                THEN 'campaign_month_current_snapshot'
            WHEN r.previous_business_month = w.campaign_month
                THEN 'post_campaign_month_window'
            WHEN r.business_month < w.campaign_month
                THEN 'pre_campaign_window'
            WHEN r.previous_business_month > w.campaign_month
                THEN 'after_campaign_window'
            ELSE 'crosses_campaign_month'
        END AS campaign_period_relation,
        CASE
            WHEN r.inferred_consumption_base_unit_quantity < 0
                THEN 'negative'
            WHEN r.inferred_consumption_base_unit_quantity = 0
                THEN 'zero'
            ELSE 'positive'
        END AS routine_inference_sign_class
    FROM supply_work.supply_routine_inventory_period_inference r
    JOIN amdd_window w
        ON r.business_month >= w.campaign_month
),
routine_timing AS (
    SELECT
        r.*,
        previous_handoff.business_date AS previous_selected_business_date,
        current_handoff.business_date AS current_selected_business_date,
        previous_selection.submission_created_date
            AS previous_submission_created_date,
        current_selection.submission_created_date
            AS current_submission_created_date,
        previous_selection.submission_last_modified_date
            AS previous_submission_last_modified_date,
        current_selection.submission_last_modified_date
            AS current_submission_last_modified_date
    FROM routine_scoped r
    LEFT JOIN supply_work.supply_routine_inventory_movement_handoff
            previous_handoff
        ON previous_handoff.inventory_movement_handoff_key =
            r.previous_stocktake_handoff_key
    LEFT JOIN supply_work.supply_routine_inventory_movement_handoff
            current_handoff
        ON current_handoff.inventory_movement_handoff_key =
            r.current_stocktake_handoff_key
    LEFT JOIN supply_work.supply_routine_stocktake_snapshot_selection
            previous_selection
        ON previous_selection.stocktake_snapshot_selection_key =
            previous_handoff.source_row_key
    LEFT JOIN supply_work.supply_routine_stocktake_snapshot_selection
            current_selection
        ON current_selection.stocktake_snapshot_selection_key =
            current_handoff.source_row_key
),
amdd_target AS (
    SELECT *
    FROM supply_work.supply_amdd_reconciliation_accountability_candidate
    WHERE reconciliation_lane = 'target_holder_visit_stock_context'
),
amdd_holder AS (
    SELECT DISTINCT
        activity_uid,
        accountability_holder_uid
    FROM amdd_target
),
joined AS (
    SELECT
        r.*,
        a.amdd_reconciliation_accountability_key,
        a.reconciliation_lane AS amdd_reconciliation_lane,
        a.accountability_holder_role AS amdd_accountability_holder_role,
        a.accountability_holder_type AS amdd_accountability_holder_type,
        a.accountability_holder_uid AS amdd_accountability_holder_uid,
        CASE
            WHEN a.amdd_reconciliation_accountability_key IS NOT NULL
                THEN 'holder_product_match'
            WHEN h.accountability_holder_uid IS NOT NULL
                THEN 'holder_match_product_missing'
            ELSE 'no_amdd_target_holder_match'
        END AS amdd_match_status,
        a.target_receipt_quantity AS amdd_target_receipt_quantity,
        a.selected_target_on_arrival_snapshot_quantity
            AS amdd_selected_on_arrival_quantity,
        a.target_visit_available_quantity
            AS amdd_campaign_boundary_available_quantity,
        a.damaged_expired_removed_quantity
            AS amdd_damaged_expired_removed_quantity,
        a.component_status AS amdd_component_status,
        COALESCE(a.component_warning_reasons, ARRAY[]::text[])
            AS amdd_component_warning_reasons,
        a.selected_stocktake_snapshot_key
            AS amdd_selected_stocktake_snapshot_key,
        a.selected_stocktake_submission_uid
            AS amdd_selected_stocktake_submission_uid,
        a.selected_stocktake_snapshot_status
            AS amdd_selected_stocktake_snapshot_status,
        COALESCE(a.selected_stocktake_warning_reasons, ARRAY[]::text[])
            AS amdd_selected_stocktake_warning_reasons,
        a.selected_stocktake_competing_submission_count
            AS amdd_selected_stocktake_competing_submission_count,
        a.selected_stocktake_non_selected_submission_count
            AS amdd_selected_stocktake_non_selected_submission_count,
        a.selected_stocktake_source_detail_rows
            AS amdd_selected_stocktake_source_detail_rows,
        a.target_receipt_row_count AS amdd_target_receipt_row_count,
        a.damaged_expired_removal_row_count
            AS amdd_damaged_expired_removal_row_count,
        a.component_warning_row_count AS amdd_component_warning_row_count,
        COALESCE(a.target_receipt_handoff_keys, ARRAY[]::text[])
            AS amdd_target_receipt_handoff_keys,
        COALESCE(a.damaged_expired_removal_handoff_keys, ARRAY[]::text[])
            AS amdd_damaged_expired_removal_handoff_keys,
        COALESCE(a.selected_snapshot_source_handoff_keys, ARRAY[]::text[])
            AS amdd_selected_snapshot_source_handoff_keys
    FROM routine_timing r
    LEFT JOIN amdd_target a
        ON a.activity_uid = r.activity_uid
       AND a.accountability_holder_uid = r.stock_org_unit_uid
       AND a.product_key = r.product_key
       AND a.base_unit_key = r.base_unit_key
    LEFT JOIN amdd_holder h
        ON h.activity_uid = r.activity_uid
       AND h.accountability_holder_uid = r.stock_org_unit_uid
),
statused AS (
    SELECT
        j.*,
        CASE
            WHEN j.routine_inference_sign_class <> 'negative'
              OR j.amdd_match_status <> 'holder_product_match'
                THEN 'not_negative_or_no_holder_product_match'
            WHEN COALESCE(j.amdd_target_receipt_quantity, 0)
                    >= abs(j.inferred_consumption_base_unit_quantity)
                THEN 'target_receipt_covers_negative_magnitude'
            WHEN COALESCE(j.amdd_campaign_boundary_available_quantity, 0)
                    >= abs(j.inferred_consumption_base_unit_quantity)
                THEN 'campaign_boundary_available_covers_negative_magnitude'
            WHEN COALESCE(j.amdd_selected_on_arrival_quantity, 0)
                    >= abs(j.inferred_consumption_base_unit_quantity)
                THEN 'on_arrival_snapshot_covers_negative_magnitude'
            ELSE 'amdd_quantity_below_negative_magnitude'
        END AS negative_coverage_band,
        array_remove(ARRAY[
            CASE
                WHEN j.negative_inference_flag
                    THEN 'routine_negative_inference'
            END,
            CASE
                WHEN j.inference_status = 'inferred_with_warning'
                    THEN 'routine_inference_with_warning'
            END,
            CASE
                WHEN j.receipt_window_status = 'no_receipt_rows'
                    THEN 'routine_no_receipt_window'
            END,
            CASE
                WHEN j.amdd_match_status = 'holder_match_product_missing'
                    THEN 'amdd_holder_match_product_missing'
            END,
            CASE
                WHEN j.amdd_match_status = 'no_amdd_target_holder_match'
                    THEN 'no_amdd_target_holder_match'
            END,
            CASE
                WHEN j.amdd_component_status LIKE '%warning%'
                    THEN 'amdd_component_status_with_warning'
            END,
            CASE
                WHEN j.amdd_selected_stocktake_snapshot_status =
                        'selected_with_warning'
                    THEN 'amdd_selected_stocktake_with_warning'
            END,
            CASE
                WHEN COALESCE(
                        j.amdd_selected_stocktake_non_selected_submission_count,
                        0
                    ) > 0
                    THEN 'amdd_competing_stocktake_submissions'
            END
        ], NULL) AS interface_review_reasons
    FROM joined j
)
SELECT
    md5(
        concat_ws(
            '|',
            'supply_amdd_routine_campaign_boundary_interface',
            activity_uid,
            COALESCE(target_hf_code, '<null>'),
            COALESCE(stock_org_unit_uid, '<null>'),
            COALESCE(product_key, '<null>'),
            COALESCE(base_unit_key, '<null>'),
            previous_business_month::text,
            business_month::text
        )
    ) AS amdd_routine_campaign_boundary_interface_key,
    activity_uid,
    planned_start_date,
    planned_end_date,
    campaign_month,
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
    campaign_period_relation,
    previous_selected_business_date,
    current_selected_business_date,
    previous_submission_created_date,
    current_submission_created_date,
    previous_submission_last_modified_date,
    current_submission_last_modified_date,
    inventory_period_inference_key AS routine_inventory_period_inference_key,
    previous_snapshot_base_unit_quantity,
    receipt_window_base_unit_quantity
        AS routine_receipt_window_base_unit_quantity,
    current_snapshot_base_unit_quantity,
    inferred_consumption_base_unit_quantity
        AS routine_inferred_consumption_base_unit_quantity,
    receipt_handoff_row_count AS routine_receipt_handoff_row_count,
    receipt_window_status AS routine_receipt_window_status,
    negative_inference_flag AS routine_negative_inference_flag,
    routine_inference_sign_class,
    previous_stocktake_handoff_status,
    current_stocktake_handoff_status,
    receipt_warning_row_count AS routine_receipt_warning_row_count,
    inference_status AS routine_inference_status,
    previous_stocktake_handoff_key,
    current_stocktake_handoff_key,
    receipt_handoff_keys AS routine_receipt_handoff_keys,
    amdd_match_status,
    amdd_reconciliation_accountability_key,
    amdd_reconciliation_lane,
    amdd_accountability_holder_role,
    amdd_accountability_holder_type,
    amdd_accountability_holder_uid,
    amdd_target_receipt_quantity,
    amdd_selected_on_arrival_quantity,
    amdd_campaign_boundary_available_quantity,
    amdd_damaged_expired_removed_quantity,
    amdd_component_status,
    amdd_component_warning_reasons,
    amdd_selected_stocktake_snapshot_key,
    amdd_selected_stocktake_submission_uid,
    amdd_selected_stocktake_snapshot_status,
    amdd_selected_stocktake_warning_reasons,
    amdd_selected_stocktake_competing_submission_count,
    amdd_selected_stocktake_non_selected_submission_count,
    amdd_selected_stocktake_source_detail_rows,
    amdd_target_receipt_row_count,
    amdd_damaged_expired_removal_row_count,
    amdd_component_warning_row_count,
    amdd_target_receipt_handoff_keys,
    amdd_damaged_expired_removal_handoff_keys,
    amdd_selected_snapshot_source_handoff_keys,
    negative_coverage_band,
    CASE
        WHEN amdd_match_status = 'holder_product_match'
         AND cardinality(interface_review_reasons) > 0
            THEN 'matched_context_with_review'
        WHEN amdd_match_status = 'holder_product_match'
            THEN 'matched_context'
        ELSE amdd_match_status
    END AS interface_status,
    interface_review_reasons,
    now() AS amdd_routine_campaign_boundary_build_timestamp
FROM statused;

CREATE UNIQUE INDEX supply_amdd_routine_campaign_boundary_key_idx
    ON supply_work.supply_amdd_routine_campaign_boundary_interface (
        amdd_routine_campaign_boundary_interface_key
    );

CREATE UNIQUE INDEX supply_amdd_routine_campaign_boundary_grain_idx
    ON supply_work.supply_amdd_routine_campaign_boundary_interface (
        activity_uid,
        stock_org_unit_uid,
        target_hf_code,
        product_key,
        base_unit_key,
        previous_business_month,
        business_month
    );

CREATE INDEX supply_amdd_routine_campaign_boundary_status_idx
    ON supply_work.supply_amdd_routine_campaign_boundary_interface (
        campaign_period_relation,
        amdd_match_status,
        routine_inference_sign_class,
        interface_status
    );

CREATE INDEX supply_amdd_routine_campaign_boundary_holder_product_idx
    ON supply_work.supply_amdd_routine_campaign_boundary_interface (
        stock_org_unit_uid,
        product_key,
        base_unit_key,
        business_month
    );

COMMENT ON TABLE
    supply_work.supply_amdd_routine_campaign_boundary_interface IS
    'AMDD/routine campaign-boundary interface carrying AMDD target visit context beside routine inferred windows. Not a routine adjustment, official opening balance, final closeout, BI, completeness, or generic campaign model.';
