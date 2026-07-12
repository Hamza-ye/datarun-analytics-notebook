-- Build the AMDD/routine boundary reporting projection, source trace, and
-- issue queue.
--
-- Grain:
-- - reporting projection: one row per Task36 activity + holder/product/base +
--   previous/current routine business month window.
-- - source trace: many source handoff rows per reporting projection row.
-- - issue queue: one row per reporting issue class per projection row.
--
-- This is a BI/investigation surface. It does not mutate routine inference,
-- AMDD campaign-boundary inputs, or future corrective-action templates.

CREATE SCHEMA IF NOT EXISTS supply_work;

DROP TABLE IF EXISTS supply_work.supply_amdd_routine_boundary_issue_queue;
DROP TABLE IF EXISTS supply_work.supply_amdd_routine_boundary_source_trace;
DROP TABLE IF EXISTS
    supply_work.supply_amdd_routine_boundary_reporting_projection;

CREATE TABLE
    supply_work.supply_amdd_routine_boundary_reporting_projection AS
WITH base AS (
    SELECT
        i.*,
        CASE
            WHEN i.amdd_match_status = 'holder_product_match'
                THEN COALESCE(
                    i.amdd_campaign_boundary_available_quantity,
                    0
                ) + COALESCE(
                    i.routine_receipt_window_base_unit_quantity,
                    0
                )
        END AS boundary_available_base_unit_quantity
    FROM supply_work.supply_amdd_routine_campaign_boundary_interface i
),
calculated AS (
    SELECT
        b.*,
        CASE
            WHEN b.boundary_available_base_unit_quantity IS NOT NULL
                THEN b.boundary_available_base_unit_quantity
                   - b.current_snapshot_base_unit_quantity
        END AS boundary_adjusted_apparent_consumption_base_unit_quantity,
        CASE
            WHEN b.boundary_available_base_unit_quantity IS NOT NULL
             AND b.current_snapshot_base_unit_quantity >
                    b.boundary_available_base_unit_quantity
                THEN b.current_snapshot_base_unit_quantity
                   - b.boundary_available_base_unit_quantity
            ELSE 0::numeric
        END AS unexplained_current_above_boundary_quantity,
        COALESCE(b.routine_receipt_window_base_unit_quantity, 0) > 0
            AS routine_topup_after_campaign_flag,
        b.current_snapshot_base_unit_quantity <= 0
            AS zero_stock_candidate_flag
    FROM base b
),
classified AS (
    SELECT
        c.*,
        EXISTS (
            SELECT 1
            FROM unnest(
                COALESCE(c.amdd_component_warning_reasons, ARRAY[]::text[])
                || COALESCE(
                    c.amdd_selected_stocktake_warning_reasons,
                    ARRAY[]::text[]
                )
            ) AS reason
            WHERE reason IN (
                'ready_with_warning_product_gate',
                'amdd_stocktake_unit_confirmation'
            )
        ) AS stocktake_unit_gate_context_flag,
        EXISTS (
            SELECT 1
            FROM unnest(
                COALESCE(c.amdd_component_warning_reasons, ARRAY[]::text[])
                || COALESCE(
                    c.amdd_selected_stocktake_warning_reasons,
                    ARRAY[]::text[]
                )
            ) AS reason
            WHERE reason NOT IN (
                'ready_with_warning_product_gate',
                'amdd_stocktake_unit_confirmation',
                'selected_snapshot_with_warning'
            )
        ) AS source_component_review_needed_flag,
        COALESCE((
            c.current_snapshot_base_unit_quantity > 0
            AND c.boundary_adjusted_apparent_consumption_base_unit_quantity > 0
            AND c.current_snapshot_base_unit_quantity <=
                c.boundary_adjusted_apparent_consumption_base_unit_quantity
        ), false) AS near_stockout_one_period_candidate_flag,
        CASE
            WHEN c.amdd_match_status = 'no_amdd_target_holder_match'
                THEN 'boundary_model_not_applicable_no_holder_match'
            WHEN c.amdd_match_status = 'holder_match_product_missing'
                THEN 'boundary_model_not_applicable_product_missing'
            WHEN c.boundary_available_base_unit_quantity IS NULL
                THEN 'boundary_model_not_assessed'
            WHEN c.current_snapshot_base_unit_quantity >
                    c.boundary_available_base_unit_quantity
                THEN 'boundary_model_current_exceeds_boundary_available'
            WHEN c.current_snapshot_base_unit_quantity <= 0
                THEN 'boundary_model_zero_stock_candidate'
            WHEN c.current_snapshot_base_unit_quantity > 0
             AND c.boundary_adjusted_apparent_consumption_base_unit_quantity > 0
             AND c.current_snapshot_base_unit_quantity <=
                    c.boundary_adjusted_apparent_consumption_base_unit_quantity
                THEN 'boundary_model_near_stockout_one_period_candidate'
            WHEN c.boundary_adjusted_apparent_consumption_base_unit_quantity > 0
                THEN 'boundary_model_positive_apparent_consumption'
            WHEN c.boundary_adjusted_apparent_consumption_base_unit_quantity = 0
                THEN 'boundary_model_zero_apparent_consumption'
            ELSE 'boundary_model_not_assessed'
        END AS boundary_model_status,
        CASE
            WHEN NOT c.routine_negative_inference_flag
                THEN 'routine_not_negative'
            WHEN c.amdd_match_status = 'no_amdd_target_holder_match'
                THEN 'routine_negative_no_amdd_holder_match'
            WHEN c.amdd_match_status = 'holder_match_product_missing'
                THEN 'routine_negative_no_amdd_product_match'
            WHEN c.negative_coverage_band IN (
                'target_receipt_covers_negative_magnitude',
                'campaign_boundary_available_covers_negative_magnitude',
                'on_arrival_snapshot_covers_negative_magnitude'
            )
                THEN 'boundary_model_covers_routine_negative'
            ELSE 'boundary_model_gap_remains_for_routine_negative'
        END AS routine_negative_boundary_status,
        CASE
            WHEN c.current_snapshot_base_unit_quantity <= 0
                THEN 'stockout_candidate'
            WHEN c.current_snapshot_base_unit_quantity > 0
             AND c.boundary_adjusted_apparent_consumption_base_unit_quantity > 0
             AND c.current_snapshot_base_unit_quantity <=
                    c.boundary_adjusted_apparent_consumption_base_unit_quantity
                THEN 'near_stockout_one_period_candidate'
            WHEN c.boundary_available_base_unit_quantity IS NOT NULL
                THEN 'not_near_stockout_by_boundary_model'
            ELSE 'stock_risk_not_assessed'
        END AS stock_risk_status,
        EXISTS (
            SELECT 1
            FROM unnest(
                COALESCE(c.amdd_component_warning_reasons, ARRAY[]::text[])
                || COALESCE(
                    c.amdd_selected_stocktake_warning_reasons,
                    ARRAY[]::text[]
                )
            ) AS reason
            WHERE reason IN (
                'unmapped_source_category',
                'unexpected_source_quantity_context',
                'unusable_quantity'
            )
        ) AS product_or_uom_review_needed_flag
    FROM calculated c
),
issue_classified AS (
    SELECT
        c.*,
        array_remove(ARRAY[
            CASE
                WHEN c.stock_risk_status = 'stockout_candidate'
                    THEN 'stockout_candidate'
            END,
            CASE
                WHEN c.stock_risk_status =
                        'near_stockout_one_period_candidate'
                    THEN 'near_stockout_one_period_candidate'
            END,
            CASE
                WHEN c.routine_negative_boundary_status =
                        'boundary_model_gap_remains_for_routine_negative'
                    THEN 'routine_negative_boundary_gap_remaining'
            END,
            CASE
                WHEN c.routine_negative_boundary_status =
                        'boundary_model_covers_routine_negative'
                    THEN 'routine_negative_covered_by_boundary_model'
            END,
            CASE
                WHEN c.boundary_model_status =
                        'boundary_model_current_exceeds_boundary_available'
                    THEN 'current_snapshot_exceeds_boundary_available'
            END,
            CASE
                WHEN c.amdd_match_status = 'no_amdd_target_holder_match'
                    THEN 'no_amdd_target_holder_match'
            END,
            CASE
                WHEN c.amdd_match_status = 'holder_match_product_missing'
                    THEN 'amdd_holder_match_product_missing'
            END,
            CASE
                WHEN c.product_or_uom_review_needed_flag
                    THEN 'product_or_uom_review_needed'
            END,
            CASE
                WHEN c.source_component_review_needed_flag
                    THEN 'amdd_source_component_review_needed'
            END,
            CASE
                WHEN c.stocktake_unit_gate_context_flag
                    THEN 'stocktake_unit_gate_context'
            END,
            CASE
                WHEN c.routine_topup_after_campaign_flag
                    THEN 'routine_topup_after_campaign'
            END,
            CASE
                WHEN COALESCE(c.amdd_damaged_expired_removed_quantity, 0) > 0
                    THEN 'damaged_expired_side_evidence_present'
            END
        ], NULL) AS reporting_issue_classes,
        array_remove(ARRAY[
            CASE
                WHEN c.stock_risk_status IN (
                    'stockout_candidate',
                    'near_stockout_one_period_candidate'
                )
                    THEN 'contact_hf_or_mu_for_stock_risk'
            END,
            CASE
                WHEN c.routine_negative_boundary_status =
                        'boundary_model_gap_remains_for_routine_negative'
                  OR c.boundary_model_status =
                        'boundary_model_current_exceeds_boundary_available'
                    THEN 'investigate_boundary_gap_or_unmodeled_inflow'
            END,
            CASE
                WHEN c.amdd_match_status IN (
                    'no_amdd_target_holder_match',
                    'holder_match_product_missing'
                )
                    THEN 'review_holder_product_reference_match'
            END,
            CASE
                WHEN c.product_or_uom_review_needed_flag
                    THEN 'review_product_or_uom_mapping'
            END,
            CASE
                WHEN c.source_component_review_needed_flag
                    THEN 'review_amdd_source_components'
            END,
            CASE
                WHEN c.stocktake_unit_gate_context_flag
                    THEN 'stocktake_unit_gate_context'
            END,
            CASE
                WHEN c.routine_topup_after_campaign_flag
                    THEN 'routine_topup_context'
            END,
            CASE
                WHEN COALESCE(c.amdd_damaged_expired_removed_quantity, 0) > 0
                    THEN 'legacy_stock_cleanup_context'
            END
        ], NULL) AS recommended_investigation_lanes
    FROM classified c
)
SELECT
    md5(
        concat_ws(
            '|',
            'supply_amdd_routine_boundary_reporting_projection',
            amdd_routine_campaign_boundary_interface_key
        )
    ) AS reporting_projection_key,
    amdd_routine_campaign_boundary_interface_key,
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
    routine_inventory_period_inference_key,
    previous_snapshot_base_unit_quantity,
    routine_receipt_window_base_unit_quantity,
    current_snapshot_base_unit_quantity,
    routine_inferred_consumption_base_unit_quantity,
    routine_receipt_handoff_row_count,
    routine_receipt_window_status,
    routine_negative_inference_flag,
    routine_inference_sign_class,
    previous_stocktake_handoff_status,
    current_stocktake_handoff_status,
    routine_receipt_warning_row_count,
    routine_inference_status,
    previous_stocktake_handoff_key,
    current_stocktake_handoff_key,
    routine_receipt_handoff_keys,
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
    interface_status,
    interface_review_reasons,
    boundary_available_base_unit_quantity,
    boundary_adjusted_apparent_consumption_base_unit_quantity,
    unexplained_current_above_boundary_quantity,
    routine_topup_after_campaign_flag,
    zero_stock_candidate_flag,
    near_stockout_one_period_candidate_flag,
    boundary_model_status,
    routine_negative_boundary_status,
    stock_risk_status,
    stocktake_unit_gate_context_flag,
    source_component_review_needed_flag,
    product_or_uom_review_needed_flag,
    reporting_issue_classes,
    recommended_investigation_lanes,
    now() AS boundary_reporting_projection_build_timestamp
FROM issue_classified;

CREATE UNIQUE INDEX supply_amdd_routine_boundary_reporting_key_idx
    ON supply_work.supply_amdd_routine_boundary_reporting_projection (
        reporting_projection_key
    );

CREATE UNIQUE INDEX supply_amdd_routine_boundary_reporting_grain_idx
    ON supply_work.supply_amdd_routine_boundary_reporting_projection (
        activity_uid,
        stock_org_unit_uid,
        target_hf_code,
        product_key,
        base_unit_key,
        previous_business_month,
        business_month
    );

CREATE INDEX supply_amdd_routine_boundary_reporting_status_idx
    ON supply_work.supply_amdd_routine_boundary_reporting_projection (
        boundary_model_status,
        routine_negative_boundary_status,
        stock_risk_status,
        amdd_match_status
    );

CREATE INDEX supply_amdd_routine_boundary_reporting_holder_product_idx
    ON supply_work.supply_amdd_routine_boundary_reporting_projection (
        stock_org_unit_uid,
        product_key,
        base_unit_key,
        business_month
    );

CREATE TABLE supply_work.supply_amdd_routine_boundary_source_trace AS
WITH projection AS (
    SELECT *
    FROM supply_work.supply_amdd_routine_boundary_reporting_projection
),
routine_single_trace AS (
    SELECT
        p.reporting_projection_key,
        p.activity_uid,
        p.stock_org_unit_uid,
        p.target_hf_code,
        p.product_key,
        p.base_unit_key,
        p.previous_business_month,
        p.business_month,
        v.source_role,
        v.source_handoff_key
    FROM projection p
    CROSS JOIN LATERAL (
        VALUES
            (
                'routine_previous_stocktake'::text,
                p.previous_stocktake_handoff_key
            ),
            (
                'routine_current_stocktake'::text,
                p.current_stocktake_handoff_key
            )
    ) AS v(source_role, source_handoff_key)
    WHERE v.source_handoff_key IS NOT NULL
),
routine_receipt_trace AS (
    SELECT
        p.reporting_projection_key,
        p.activity_uid,
        p.stock_org_unit_uid,
        p.target_hf_code,
        p.product_key,
        p.base_unit_key,
        p.previous_business_month,
        p.business_month,
        'routine_receipt_window'::text AS source_role,
        source_key AS source_handoff_key
    FROM projection p
    CROSS JOIN LATERAL unnest(
        COALESCE(p.routine_receipt_handoff_keys, ARRAY[]::text[])
    ) AS source_key
),
routine_trace AS (
    SELECT *
    FROM routine_single_trace
    UNION ALL
    SELECT *
    FROM routine_receipt_trace
),
amdd_trace_keys AS (
    SELECT
        p.reporting_projection_key,
        p.activity_uid,
        p.stock_org_unit_uid,
        p.target_hf_code,
        p.product_key,
        p.base_unit_key,
        p.previous_business_month,
        p.business_month,
        v.source_role,
        source_key AS source_handoff_key
    FROM projection p
    CROSS JOIN LATERAL (
        VALUES
            (
                'amdd_target_receipt'::text,
                COALESCE(p.amdd_target_receipt_handoff_keys, ARRAY[]::text[])
            ),
            (
                'amdd_on_arrival_stocktake'::text,
                COALESCE(
                    p.amdd_selected_snapshot_source_handoff_keys,
                    ARRAY[]::text[]
                )
            ),
            (
                'amdd_damaged_expired_side_evidence'::text,
                COALESCE(
                    p.amdd_damaged_expired_removal_handoff_keys,
                    ARRAY[]::text[]
                )
            )
    ) AS v(source_role, source_keys)
    CROSS JOIN LATERAL unnest(v.source_keys) AS source_key
)
SELECT
    md5(
        concat_ws(
            '|',
            'supply_amdd_routine_boundary_source_trace',
            rt.reporting_projection_key,
            rt.source_role,
            rt.source_handoff_key
        )
    ) AS boundary_source_trace_key,
    rt.reporting_projection_key,
    rt.activity_uid,
    rt.stock_org_unit_uid,
    rt.target_hf_code,
    rt.product_key,
    rt.base_unit_key,
    rt.previous_business_month,
    rt.business_month,
    rt.source_role,
    'supply_work.supply_routine_inventory_movement_handoff'::text
        AS source_handoff_surface,
    rt.source_handoff_key,
    rh.source_surface AS source_origin_surface,
    rh.source_row_key AS source_origin_key,
    rh.source_submission_uid,
    rh.source_event_id,
    rh.business_date AS source_business_date,
    CASE
        WHEN rt.source_role IN (
            'routine_previous_stocktake',
            'routine_current_stocktake'
        )
            THEN rh.snapshot_base_unit_quantity
        ELSE rh.movement_base_unit_quantity
    END AS source_quantity,
    rh.handoff_status AS source_status,
    NULL::text AS source_template_code,
    rh.stock_org_unit_uid AS source_holder_uid,
    now() AS boundary_source_trace_build_timestamp
FROM routine_trace rt
JOIN supply_work.supply_routine_inventory_movement_handoff rh
    ON rh.inventory_movement_handoff_key = rt.source_handoff_key
UNION ALL
SELECT
    md5(
        concat_ws(
            '|',
            'supply_amdd_routine_boundary_source_trace',
            at.reporting_projection_key,
            at.source_role,
            at.source_handoff_key
        )
    ) AS boundary_source_trace_key,
    at.reporting_projection_key,
    at.activity_uid,
    at.stock_org_unit_uid,
    at.target_hf_code,
    at.product_key,
    at.base_unit_key,
    at.previous_business_month,
    at.business_month,
    at.source_role,
    'supply_work.supply_amdd_inventory_accountability_handoff'::text
        AS source_handoff_surface,
    at.source_handoff_key,
    ah.source_surface AS source_origin_surface,
    ah.source_row_key AS source_origin_key,
    ah.submission_uid AS source_submission_uid,
    ah.event_id AS source_event_id,
    CASE
        WHEN ah.source_business_date_text ~ '^[0-9]{4}-[0-9]{2}-[0-9]{2}$'
            THEN ah.source_business_date_text::date
    END AS source_business_date,
    CASE
        WHEN at.source_role = 'amdd_on_arrival_stocktake'
            THEN ah.snapshot_base_unit_quantity
        WHEN at.source_role = 'amdd_damaged_expired_side_evidence'
            THEN abs(
                ah.movement_base_unit_quantity
                * COALESCE(ah.movement_sign, -1)
            )
        ELSE ah.movement_base_unit_quantity
    END AS source_quantity,
    ah.inventory_effect_status AS source_status,
    ah.template_code AS source_template_code,
    COALESCE(
        ah.effect_holder_uid,
        ah.snapshot_holder_uid,
        ah.source_holder_uid,
        ah.destination_holder_uid
    ) AS source_holder_uid,
    now() AS boundary_source_trace_build_timestamp
FROM amdd_trace_keys at
JOIN supply_work.supply_amdd_inventory_accountability_handoff ah
    ON ah.inventory_accountability_handoff_key = at.source_handoff_key;

CREATE UNIQUE INDEX supply_amdd_routine_boundary_source_trace_key_idx
    ON supply_work.supply_amdd_routine_boundary_source_trace (
        boundary_source_trace_key
    );

CREATE INDEX supply_amdd_routine_boundary_source_trace_projection_idx
    ON supply_work.supply_amdd_routine_boundary_source_trace (
        reporting_projection_key,
        source_role
    );

CREATE INDEX supply_amdd_routine_boundary_source_trace_handoff_idx
    ON supply_work.supply_amdd_routine_boundary_source_trace (
        source_handoff_surface,
        source_handoff_key
    );

CREATE TABLE supply_work.supply_amdd_routine_boundary_issue_queue AS
WITH issue_source AS (
    SELECT
        p.*,
        issue_class
    FROM supply_work.supply_amdd_routine_boundary_reporting_projection p
    CROSS JOIN LATERAL unnest(
        COALESCE(p.reporting_issue_classes, ARRAY[]::text[])
    ) AS issue_class
),
trace_count AS (
    SELECT
        reporting_projection_key,
        count(*) AS source_trace_row_count
    FROM supply_work.supply_amdd_routine_boundary_source_trace
    GROUP BY reporting_projection_key
)
SELECT
    md5(
        concat_ws(
            '|',
            'supply_amdd_routine_boundary_issue_queue',
            i.reporting_projection_key,
            i.issue_class
        )
    ) AS issue_scope_key,
    i.reporting_projection_key,
    i.amdd_routine_campaign_boundary_interface_key,
    i.activity_uid,
    i.stock_org_unit_uid,
    i.target_hf_code,
    i.target_hf_name,
    i.stock_org_unit_code,
    i.stock_org_unit_name,
    i.product_key,
    i.product_family,
    i.base_unit_key,
    i.previous_business_month,
    i.business_month,
    i.campaign_period_relation,
    i.issue_class,
    CASE
        WHEN i.issue_class = 'stockout_candidate'
            THEN 'critical'
        WHEN i.issue_class IN (
            'near_stockout_one_period_candidate',
            'routine_negative_boundary_gap_remaining',
            'current_snapshot_exceeds_boundary_available'
        )
            THEN 'warning'
        WHEN i.issue_class IN (
            'no_amdd_target_holder_match',
            'amdd_holder_match_product_missing',
            'product_or_uom_review_needed',
            'amdd_source_component_review_needed'
        )
            THEN 'review'
        ELSE 'info'
    END AS issue_severity,
    CASE
        WHEN i.issue_class IN (
            'stockout_candidate',
            'near_stockout_one_period_candidate'
        )
            THEN 'contact_hf_or_mu_for_stock_risk'
        WHEN i.issue_class IN (
            'routine_negative_boundary_gap_remaining',
            'current_snapshot_exceeds_boundary_available'
        )
            THEN 'investigate_boundary_gap_or_unmodeled_inflow'
        WHEN i.issue_class IN (
            'no_amdd_target_holder_match',
            'amdd_holder_match_product_missing'
        )
            THEN 'review_holder_product_reference_match'
        WHEN i.issue_class = 'product_or_uom_review_needed'
            THEN 'review_product_or_uom_mapping'
        WHEN i.issue_class = 'amdd_source_component_review_needed'
            THEN 'review_amdd_source_components'
        WHEN i.issue_class = 'stocktake_unit_gate_context'
            THEN 'stocktake_unit_gate_context'
        WHEN i.issue_class = 'routine_topup_after_campaign'
            THEN 'routine_topup_context'
        WHEN i.issue_class = 'damaged_expired_side_evidence_present'
            THEN 'legacy_stock_cleanup_context'
        ELSE 'analytics_review'
    END AS suggested_investigation_lane,
    CASE
        WHEN i.issue_class IN (
            'routine_negative_covered_by_boundary_model',
            'stocktake_unit_gate_context',
            'routine_topup_after_campaign',
            'damaged_expired_side_evidence_present'
        )
            THEN 'context_visible'
        ELSE 'open_analytics_issue'
    END AS issue_workflow_status,
    'activity_uid + stock_org_unit_uid + product_key + base_unit_key + business_month + issue_class'::text
        AS future_corrective_action_join_grain,
    i.boundary_model_status,
    i.routine_negative_boundary_status,
    i.stock_risk_status,
    i.amdd_match_status,
    i.boundary_available_base_unit_quantity,
    i.boundary_adjusted_apparent_consumption_base_unit_quantity,
    i.unexplained_current_above_boundary_quantity,
    i.current_snapshot_base_unit_quantity,
    i.routine_receipt_window_base_unit_quantity,
    i.routine_inferred_consumption_base_unit_quantity,
    i.amdd_target_receipt_quantity,
    i.amdd_selected_on_arrival_quantity,
    i.amdd_campaign_boundary_available_quantity,
    i.amdd_damaged_expired_removed_quantity,
    COALESCE(t.source_trace_row_count, 0) AS source_trace_row_count,
    now() AS boundary_issue_queue_build_timestamp
FROM issue_source i
LEFT JOIN trace_count t
    ON t.reporting_projection_key = i.reporting_projection_key;

CREATE UNIQUE INDEX supply_amdd_routine_boundary_issue_queue_key_idx
    ON supply_work.supply_amdd_routine_boundary_issue_queue (
        issue_scope_key
    );

CREATE INDEX supply_amdd_routine_boundary_issue_queue_status_idx
    ON supply_work.supply_amdd_routine_boundary_issue_queue (
        issue_class,
        issue_severity,
        issue_workflow_status
    );

CREATE INDEX supply_amdd_routine_boundary_issue_queue_holder_product_idx
    ON supply_work.supply_amdd_routine_boundary_issue_queue (
        stock_org_unit_uid,
        product_key,
        base_unit_key,
        business_month
    );

COMMENT ON TABLE
    supply_work.supply_amdd_routine_boundary_reporting_projection IS
    'BI-ready AMDD/routine boundary reporting projection. Calculates boundary-adjusted reporting quantities and investigation classes without mutating routine or AMDD source surfaces.';

COMMENT ON TABLE supply_work.supply_amdd_routine_boundary_source_trace IS
    'Drilldown companion for the AMDD/routine boundary reporting projection, linking reported values back to routine and AMDD handoff source rows.';

COMMENT ON TABLE supply_work.supply_amdd_routine_boundary_issue_queue IS
    'Analytics issue/action queue seed from the AMDD/routine boundary reporting projection. Not a DataRun corrective-action source.';
