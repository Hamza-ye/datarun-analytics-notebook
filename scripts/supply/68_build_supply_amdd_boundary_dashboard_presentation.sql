-- Build the AMDD boundary dashboard presentation layer.
--
-- Grain:
-- - stock position dashboard: one row per Task37 projection row
--   (holder/product/base/month window).
-- - MU stock summary dashboard: one row per activity + MU context status +
--   product/base/month.
--
-- This layer is for BI presentation. It does not mutate Task37, routine
-- inference, AMDD campaign/accountability inputs, or corrective-action
-- sources.

CREATE SCHEMA IF NOT EXISTS supply_work;

DROP TABLE IF EXISTS
    supply_work.supply_amdd_boundary_mu_stock_summary_dashboard;
DROP TABLE IF EXISTS
    supply_work.supply_amdd_boundary_stock_position_dashboard;

CREATE TABLE supply_work.supply_amdd_boundary_stock_position_dashboard AS
WITH issue_agg AS (
    SELECT
        reporting_projection_key,
        count(*) AS issue_class_row_count,
        count(*) FILTER (
            WHERE issue_workflow_status = 'open_analytics_issue'
        ) AS open_issue_class_count,
        count(*) FILTER (WHERE issue_severity = 'critical')
            AS critical_issue_class_count,
        count(*) FILTER (WHERE issue_severity = 'warning')
            AS warning_issue_class_count,
        count(*) FILTER (WHERE issue_severity = 'review')
            AS review_issue_class_count,
        count(*) FILTER (
            WHERE issue_workflow_status = 'context_visible'
        ) AS context_issue_class_count,
        COALESCE(
            array_agg(issue_class ORDER BY issue_class) FILTER (
                WHERE issue_workflow_status = 'open_analytics_issue'
            ),
            ARRAY[]::text[]
        ) AS open_issue_classes,
        COALESCE(
            array_agg(issue_class ORDER BY issue_class) FILTER (
                WHERE issue_severity IN ('critical', 'warning')
                  AND issue_workflow_status = 'open_analytics_issue'
            ),
            ARRAY[]::text[]
        ) AS high_priority_issue_classes,
        COALESCE(
            array_agg(
                DISTINCT suggested_investigation_lane
                ORDER BY suggested_investigation_lane
            ) FILTER (WHERE issue_workflow_status = 'open_analytics_issue'),
            ARRAY[]::text[]
        ) AS open_investigation_lanes
    FROM supply_work.supply_amdd_routine_boundary_issue_queue
    GROUP BY reporting_projection_key
),
target_mu_context AS (
    SELECT
        r.left_entity_key AS stock_org_unit_uid,
        count(DISTINCT r.right_entity_key) FILTER (
            WHERE r.right_entity_key IS NOT NULL
        ) AS target_route_mu_count,
        min(r.relationship_key) FILTER (
            WHERE r.right_entity_key IS NOT NULL
        ) AS target_route_mu_relationship_key,
        min(r.target_org_unit_uid) FILTER (
            WHERE r.right_entity_key IS NOT NULL
        ) AS target_route_mu_org_unit_uid,
        min(r.target_org_unit_code) FILTER (
            WHERE r.right_entity_key IS NOT NULL
        ) AS target_route_mu_org_unit_code,
        min(r.target_org_unit_name) FILTER (
            WHERE r.right_entity_key IS NOT NULL
        ) AS target_route_mu_org_unit_name
    FROM ref_core.relationship r
    WHERE r.relationship_type = 'target_org_unit_mu_route_group_context'
      AND r.source_authority = 'supply_routine_receipt_target_mu_route_group'
      AND r.quality_status = 'valid'
    GROUP BY r.left_entity_key
),
base AS (
    SELECT
        p.*,
        COALESCE(i.issue_class_row_count, 0) AS issue_class_row_count,
        COALESCE(i.open_issue_class_count, 0) AS open_issue_class_count,
        COALESCE(i.critical_issue_class_count, 0)
            AS critical_issue_class_count,
        COALESCE(i.warning_issue_class_count, 0)
            AS warning_issue_class_count,
        COALESCE(i.review_issue_class_count, 0)
            AS review_issue_class_count,
        COALESCE(i.context_issue_class_count, 0)
            AS context_issue_class_count,
        COALESCE(i.open_issue_classes, ARRAY[]::text[])
            AS open_issue_classes,
        COALESCE(i.high_priority_issue_classes, ARRAY[]::text[])
            AS high_priority_issue_classes,
        COALESCE(i.open_investigation_lanes, ARRAY[]::text[])
            AS open_investigation_lanes,
        t.target_route_mu_relationship_key,
        t.target_route_mu_org_unit_uid,
        t.target_route_mu_org_unit_code,
        t.target_route_mu_org_unit_name,
        CASE
            WHEN COALESCE(t.target_route_mu_count, 0) = 0
                THEN 'no_target_mu_route_group'
            WHEN t.target_route_mu_count = 1
                THEN 'valid'
            ELSE 'ambiguous_target_mu_route_group'
        END AS target_route_mu_context_status,
        p.current_snapshot_base_unit_quantity
            - p.previous_snapshot_base_unit_quantity
            AS stock_change_from_previous_base_unit_quantity,
        CASE
            WHEN p.previous_snapshot_base_unit_quantity IS NULL
                THEN 'no_previous_stocktake'
            WHEN p.current_snapshot_base_unit_quantity >
                    p.previous_snapshot_base_unit_quantity
                THEN 'increased'
            WHEN p.current_snapshot_base_unit_quantity <
                    p.previous_snapshot_base_unit_quantity
                THEN 'decreased'
            ELSE 'unchanged'
        END AS stock_change_direction,
        CASE
            WHEN p.current_selected_business_date IS NOT NULL
                THEN GREATEST(
                    0,
                    CURRENT_DATE - p.current_selected_business_date
                )
        END AS days_since_current_stocktake
    FROM supply_work.supply_amdd_routine_boundary_reporting_projection p
    LEFT JOIN issue_agg i
        ON i.reporting_projection_key = p.reporting_projection_key
    LEFT JOIN target_mu_context t
        ON t.stock_org_unit_uid = p.stock_org_unit_uid
),
sequenced AS (
    SELECT
        b.*,
        sum(
            CASE
                WHEN b.current_snapshot_base_unit_quantity <= 0 THEN 0
                ELSE 1
            END
        ) OVER (
            PARTITION BY
                b.activity_uid,
                b.stock_org_unit_uid,
                b.product_key,
                b.base_unit_key
            ORDER BY b.business_month
            ROWS BETWEEN UNBOUNDED PRECEDING AND CURRENT ROW
        ) AS stockout_run_group
    FROM base b
),
run_labeled AS (
    SELECT
        s.*,
        CASE
            WHEN s.current_snapshot_base_unit_quantity <= 0
                THEN min(s.business_month) FILTER (
                    WHERE s.current_snapshot_base_unit_quantity <= 0
                ) OVER (
                    PARTITION BY
                        s.activity_uid,
                        s.stock_org_unit_uid,
                        s.product_key,
                        s.base_unit_key,
                        s.stockout_run_group
                )
        END AS stockout_since_business_month,
        CASE
            WHEN s.current_snapshot_base_unit_quantity <= 0
                THEN min(s.current_selected_business_date) FILTER (
                    WHERE s.current_snapshot_base_unit_quantity <= 0
                ) OVER (
                    PARTITION BY
                        s.activity_uid,
                        s.stock_org_unit_uid,
                        s.product_key,
                        s.base_unit_key,
                        s.stockout_run_group
                )
        END AS stockout_since_date,
        CASE
            WHEN s.current_snapshot_base_unit_quantity <= 0
                THEN count(*) FILTER (
                    WHERE s.current_snapshot_base_unit_quantity <= 0
                ) OVER (
                    PARTITION BY
                        s.activity_uid,
                        s.stock_org_unit_uid,
                        s.product_key,
                        s.base_unit_key,
                        s.stockout_run_group
                )
        END AS stockout_months_in_current_run
    FROM sequenced s
),
classified AS (
    SELECT
        r.*,
        CASE
            WHEN r.stock_risk_status = 'stockout_candidate'
                THEN 'stockout'
            WHEN r.stock_risk_status = 'near_stockout_one_period_candidate'
                THEN 'near_stockout'
            WHEN r.boundary_model_status =
                    'boundary_model_current_exceeds_boundary_available'
                THEN 'current_above_boundary'
            WHEN r.amdd_match_status = 'no_amdd_target_holder_match'
                THEN 'no_amdd_holder_match'
            WHEN r.amdd_match_status = 'holder_match_product_missing'
              OR r.product_or_uom_review_needed_flag
                THEN 'reference_or_product_review'
            WHEN r.boundary_available_base_unit_quantity IS NOT NULL
                THEN 'stock_available_boundary_modeled'
            ELSE 'not_assessed'
        END AS stock_position_status,
        CASE
            WHEN r.stock_risk_status IN (
                'stockout_candidate',
                'near_stockout_one_period_candidate'
            )
                THEN 'needs_stock_follow_up'
            WHEN r.boundary_model_status =
                    'boundary_model_current_exceeds_boundary_available'
              OR r.routine_negative_boundary_status =
                    'boundary_model_gap_remains_for_routine_negative'
                THEN 'needs_boundary_investigation'
            WHEN r.amdd_match_status IN (
                'no_amdd_target_holder_match',
                'holder_match_product_missing'
            )
              OR r.product_or_uom_review_needed_flag
                THEN 'needs_reference_product_review'
            WHEN r.boundary_available_base_unit_quantity IS NOT NULL
                THEN 'stock_position_visible'
            ELSE 'not_assessed'
        END AS dashboard_first_look_bucket,
        CASE
            WHEN r.stock_risk_status = 'stockout_candidate' THEN 1
            WHEN r.stock_risk_status = 'near_stockout_one_period_candidate'
                THEN 2
            WHEN r.boundary_model_status =
                    'boundary_model_current_exceeds_boundary_available'
              OR r.routine_negative_boundary_status =
                    'boundary_model_gap_remains_for_routine_negative'
                THEN 3
            WHEN r.amdd_match_status IN (
                'no_amdd_target_holder_match',
                'holder_match_product_missing'
            )
              OR r.product_or_uom_review_needed_flag
                THEN 4
            WHEN r.boundary_available_base_unit_quantity IS NOT NULL THEN 5
            ELSE 6
        END AS dashboard_priority_rank,
        CASE
            WHEN r.stock_risk_status = 'stockout_candidate'
                THEN 'Stockout candidate'
            WHEN r.stock_risk_status = 'near_stockout_one_period_candidate'
                THEN 'Near-stockout candidate'
            WHEN r.boundary_model_status =
                    'boundary_model_current_exceeds_boundary_available'
                THEN 'Current stock above modeled boundary'
            WHEN r.routine_negative_boundary_status =
                    'boundary_model_gap_remains_for_routine_negative'
                THEN 'Routine negative gap remains'
            WHEN r.amdd_match_status = 'no_amdd_target_holder_match'
                THEN 'No AMDD holder match'
            WHEN r.amdd_match_status = 'holder_match_product_missing'
                THEN 'AMDD product missing'
            WHEN r.product_or_uom_review_needed_flag
                THEN 'Product or UOM review'
            WHEN r.boundary_available_base_unit_quantity IS NOT NULL
                THEN 'Stock position modeled'
            ELSE 'Not assessed'
        END AS dashboard_first_look_label,
        CASE
            WHEN r.stock_risk_status IN (
                'stockout_candidate',
                'near_stockout_one_period_candidate'
            )
                THEN 'contact_hf_or_mu_for_stock_risk'
            WHEN r.boundary_model_status =
                    'boundary_model_current_exceeds_boundary_available'
              OR r.routine_negative_boundary_status =
                    'boundary_model_gap_remains_for_routine_negative'
                THEN 'investigate_boundary_gap_or_unmodeled_inflow'
            WHEN r.amdd_match_status IN (
                'no_amdd_target_holder_match',
                'holder_match_product_missing'
            )
                THEN 'review_holder_product_reference_match'
            WHEN r.product_or_uom_review_needed_flag
                THEN 'review_product_or_uom_mapping'
            ELSE 'read_stock_position_and_trace'
        END AS dashboard_drill_lane
    FROM run_labeled r
)
SELECT
    md5(
        concat_ws(
            '|',
            'supply_amdd_boundary_stock_position_dashboard',
            reporting_projection_key
        )
    ) AS stock_position_dashboard_key,
    reporting_projection_key,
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
    target_route_mu_relationship_key,
    target_route_mu_org_unit_uid,
    target_route_mu_org_unit_code,
    target_route_mu_org_unit_name,
    target_route_mu_context_status,
    COALESCE(
        target_route_mu_org_unit_name,
        'Unmapped MU route group'
    ) AS dashboard_mu_name,
    product_key,
    product_family,
    base_unit_key,
    previous_business_month,
    business_month,
    period_state,
    campaign_period_relation,
    previous_selected_business_date,
    current_selected_business_date,
    days_since_current_stocktake,
    stockout_since_business_month,
    stockout_since_date,
    stockout_months_in_current_run,
    previous_snapshot_base_unit_quantity,
    current_snapshot_base_unit_quantity,
    stock_change_from_previous_base_unit_quantity,
    stock_change_direction,
    routine_receipt_window_base_unit_quantity,
    routine_inferred_consumption_base_unit_quantity,
    boundary_available_base_unit_quantity,
    boundary_adjusted_apparent_consumption_base_unit_quantity,
    unexplained_current_above_boundary_quantity,
    amdd_campaign_boundary_available_quantity,
    amdd_target_receipt_quantity,
    amdd_selected_on_arrival_quantity,
    amdd_damaged_expired_removed_quantity,
    routine_topup_after_campaign_flag,
    zero_stock_candidate_flag,
    near_stockout_one_period_candidate_flag,
    stock_risk_status,
    stock_position_status,
    dashboard_first_look_bucket,
    dashboard_priority_rank,
    dashboard_first_look_label,
    dashboard_drill_lane,
    boundary_model_status,
    routine_negative_boundary_status,
    amdd_match_status,
    stocktake_unit_gate_context_flag,
    source_component_review_needed_flag,
    product_or_uom_review_needed_flag,
    issue_class_row_count,
    open_issue_class_count,
    critical_issue_class_count,
    warning_issue_class_count,
    review_issue_class_count,
    context_issue_class_count,
    open_issue_classes,
    high_priority_issue_classes,
    open_investigation_lanes,
    reporting_issue_classes,
    recommended_investigation_lanes,
    routine_inventory_period_inference_key,
    previous_stocktake_handoff_key,
    current_stocktake_handoff_key,
    routine_receipt_handoff_keys,
    amdd_reconciliation_accountability_key,
    amdd_selected_stocktake_snapshot_key,
    amdd_selected_stocktake_submission_uid,
    amdd_target_receipt_handoff_keys,
    amdd_damaged_expired_removal_handoff_keys,
    amdd_selected_snapshot_source_handoff_keys,
    interface_status,
    interface_review_reasons,
    now() AS stock_position_dashboard_build_timestamp
FROM classified;

CREATE UNIQUE INDEX supply_amdd_boundary_stock_position_key_idx
    ON supply_work.supply_amdd_boundary_stock_position_dashboard (
        stock_position_dashboard_key
    );

CREATE UNIQUE INDEX supply_amdd_boundary_stock_position_grain_idx
    ON supply_work.supply_amdd_boundary_stock_position_dashboard (
        activity_uid,
        stock_org_unit_uid,
        target_hf_code,
        product_key,
        base_unit_key,
        previous_business_month,
        business_month
    );

CREATE INDEX supply_amdd_boundary_stock_position_firstlook_idx
    ON supply_work.supply_amdd_boundary_stock_position_dashboard (
        dashboard_first_look_bucket,
        dashboard_priority_rank,
        stock_position_status
    );

CREATE INDEX supply_amdd_boundary_stock_position_mu_idx
    ON supply_work.supply_amdd_boundary_stock_position_dashboard (
        target_route_mu_org_unit_uid,
        target_route_mu_context_status,
        business_month,
        product_key
    );

CREATE INDEX supply_amdd_boundary_stock_position_holder_product_idx
    ON supply_work.supply_amdd_boundary_stock_position_dashboard (
        stock_org_unit_uid,
        product_key,
        base_unit_key,
        business_month
    );

CREATE TABLE supply_work.supply_amdd_boundary_mu_stock_summary_dashboard AS
SELECT
    md5(
        concat_ws(
            '|',
            'supply_amdd_boundary_mu_stock_summary_dashboard',
            activity_uid,
            COALESCE(target_route_mu_org_unit_uid, '<null>'),
            target_route_mu_context_status,
            product_key,
            base_unit_key,
            business_month::text
        )
    ) AS mu_stock_summary_dashboard_key,
    activity_uid,
    target_route_mu_org_unit_uid,
    target_route_mu_org_unit_code,
    target_route_mu_org_unit_name,
    target_route_mu_context_status,
    dashboard_mu_name,
    product_key,
    product_family,
    base_unit_key,
    business_month,
    count(*) AS stock_position_rows,
    count(DISTINCT stock_org_unit_uid) AS stock_holders,
    count(*) FILTER (WHERE stock_position_status = 'stockout')
        AS stockout_hf_product_rows,
    count(DISTINCT stock_org_unit_uid) FILTER (
        WHERE stock_position_status = 'stockout'
    ) AS stockout_holders,
    count(*) FILTER (WHERE stock_position_status = 'near_stockout')
        AS near_stockout_hf_product_rows,
    count(DISTINCT stock_org_unit_uid) FILTER (
        WHERE stock_position_status = 'near_stockout'
    ) AS near_stockout_holders,
    count(*) FILTER (
        WHERE dashboard_first_look_bucket = 'needs_boundary_investigation'
    ) AS boundary_investigation_rows,
    count(*) FILTER (
        WHERE dashboard_first_look_bucket = 'needs_reference_product_review'
    ) AS reference_product_review_rows,
    sum(current_snapshot_base_unit_quantity) AS current_stock_quantity,
    sum(boundary_available_base_unit_quantity) AS boundary_available_quantity,
    sum(boundary_adjusted_apparent_consumption_base_unit_quantity)
        AS boundary_apparent_consumption_quantity,
    sum(unexplained_current_above_boundary_quantity)
        AS current_above_boundary_quantity,
    min(stockout_since_business_month) FILTER (
        WHERE stock_position_status = 'stockout'
    ) AS earliest_stockout_since_business_month,
    min(stockout_since_date) FILTER (
        WHERE stock_position_status = 'stockout'
    ) AS earliest_stockout_since_date,
    sum(open_issue_class_count) AS open_issue_class_rows,
    sum(critical_issue_class_count) AS critical_issue_class_rows,
    sum(warning_issue_class_count) AS warning_issue_class_rows,
    sum(review_issue_class_count) AS review_issue_class_rows,
    now() AS mu_stock_summary_dashboard_build_timestamp
FROM supply_work.supply_amdd_boundary_stock_position_dashboard
GROUP BY
    activity_uid,
    target_route_mu_org_unit_uid,
    target_route_mu_org_unit_code,
    target_route_mu_org_unit_name,
    target_route_mu_context_status,
    dashboard_mu_name,
    product_key,
    product_family,
    base_unit_key,
    business_month;

CREATE UNIQUE INDEX supply_amdd_boundary_mu_stock_summary_key_idx
    ON supply_work.supply_amdd_boundary_mu_stock_summary_dashboard (
        mu_stock_summary_dashboard_key
    );

CREATE UNIQUE INDEX supply_amdd_boundary_mu_stock_summary_grain_idx
    ON supply_work.supply_amdd_boundary_mu_stock_summary_dashboard (
        activity_uid,
        COALESCE(target_route_mu_org_unit_uid, '<null>'),
        target_route_mu_context_status,
        product_key,
        base_unit_key,
        business_month
    );

CREATE INDEX supply_amdd_boundary_mu_stock_summary_month_idx
    ON supply_work.supply_amdd_boundary_mu_stock_summary_dashboard (
        business_month,
        target_route_mu_context_status,
        product_key
    );

COMMENT ON TABLE
    supply_work.supply_amdd_boundary_stock_position_dashboard IS
    'Task39 dashboard presentation table: one stock-position row per Task37 holder/product/month projection with first-look buckets, stockout-since context, issue counts, and optional MU route/group context.';

COMMENT ON TABLE
    supply_work.supply_amdd_boundary_mu_stock_summary_dashboard IS
    'Task39 dashboard presentation summary by MU route/group context, product, base unit, and business month. Derived only from supply_amdd_boundary_stock_position_dashboard.';
