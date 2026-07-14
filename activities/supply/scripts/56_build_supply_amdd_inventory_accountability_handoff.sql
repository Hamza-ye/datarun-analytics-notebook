-- Build the AMDD inventory/accountability handoff.
--
-- Grain:
-- - one row per current AMDD observed detail row from 53/54;
-- - one status-only row per current AMDD active submission with no detail rows.
--
-- Separation of concerns:
-- - source/reference/product readiness comes from the current 53/54 AMDD
--   observed/status surfaces;
-- - product/base-unit meaning comes from the product bridge status already
--   carried on observed detail rows;
-- - this handoff assigns inventory/accountability row type, holder sides,
--   signs, and stock-effect readiness under the accepted AMDD contract.
--
-- This is not source extraction, reference authority, product bridge, selected
-- stocktake policy, closeout reconciliation, routine adjustment,
-- inferred consumption, completeness, BI, or generic campaign work.

CREATE SCHEMA IF NOT EXISTS supply_work;

DROP TABLE IF EXISTS supply_work.supply_amdd_inventory_accountability_handoff;

CREATE TABLE supply_work.supply_amdd_inventory_accountability_handoff AS
WITH detail_classified AS (
    SELECT
        d.*,
        s.stocktake_candidate_store_org_unit_uid
            AS stocktake_candidate_store_org_unit_uid,
        CASE
            WHEN d.template_code = 'hf_receipt_902'
                THEN 'target_holder_receipt_movement'
            WHEN d.template_code = 'hf_return_904'
                THEN 'target_holder_damaged_expired_removal'
            WHEN d.template_code = 'wh_stocktake_901'
             AND d.reference_consumption_status = 'target_holder_snapshot'
                THEN 'target_holder_stocktake_snapshot'
            WHEN d.template_code = 'wh_stocktake_901'
             AND d.reference_consumption_status = 'store_point_snapshot'
                THEN 'store_point_stocktake_snapshot'
            WHEN d.template_code = 'wh_team_receipt_902'
                THEN 'store_team_issue_movement'
            WHEN d.template_code = 'wh_team_returns_904'
                THEN 'store_team_return_movement'
            ELSE 'unclassified_detail'
        END AS candidate_inventory_row_type
    FROM supply_work.supply_amdd_campaign_observed_detail d
    LEFT JOIN supply_work.supply_amdd_campaign_observed_submission_status s
        ON s.amdd_observed_submission_key = d.amdd_observed_submission_key
),
detail_statused AS (
    SELECT
        dc.*,
        CASE
            WHEN NOT dc.reference_accepted_flag
                THEN 'reference_issue_detail'
            WHEN dc.product_readiness_status NOT IN ('valid', 'valid_with_warning')
              OR dc.base_unit_quantity IS NULL
                THEN 'product_issue_detail'
            ELSE dc.candidate_inventory_row_type
        END AS inventory_row_type,
        (
            dc.reference_accepted_flag
            AND dc.product_readiness_status IN ('valid', 'valid_with_warning')
            AND dc.base_unit_quantity IS NOT NULL
            AND dc.candidate_inventory_row_type <> 'unclassified_detail'
        ) AS inventory_effect_ready_flag
    FROM detail_classified dc
),
detail_handoff AS (
    SELECT
        md5(
            concat_ws(
                '|',
                'supply_amdd_inventory_accountability_handoff',
                'detail',
                amdd_observed_detail_key
            )
        ) AS inventory_accountability_handoff_key,
        'detail'::text AS source_row_grain,
        inventory_row_type,
        activity_uid,
        template_uid,
        template_code,
        submission_uid,
        event_id::text AS event_id,
        amdd_observed_detail_key,
        amdd_observed_submission_key,
        reference_consumption_status,
        reference_accepted_flag,
        product_readiness_status,
        product_decision_gate_id,
        inventory_effect_ready_flag,
        CASE
            WHEN inventory_effect_ready_flag
             AND product_readiness_status = 'valid_with_warning'
                THEN 'ready_with_warning'
            WHEN inventory_effect_ready_flag
                THEN 'ready'
            WHEN inventory_row_type = 'reference_issue_detail'
                THEN 'reference_issue'
            WHEN inventory_row_type = 'product_issue_detail'
                THEN 'product_issue'
            ELSE 'not_ready'
        END AS inventory_effect_status,
        CASE
            WHEN reference_accepted_flag
             AND candidate_inventory_row_type IN (
                    'target_holder_receipt_movement',
                    'target_holder_damaged_expired_removal'
                 )
                THEN 'campaign_target_holder_org_unit'
        END AS effect_holder_type,
        CASE
            WHEN reference_accepted_flag
             AND candidate_inventory_row_type IN (
                    'target_holder_receipt_movement',
                    'target_holder_damaged_expired_removal'
                 )
                THEN target_holder_org_unit_uid
        END AS effect_holder_uid,
        CASE
            WHEN reference_accepted_flag
             AND candidate_inventory_row_type = 'target_holder_stocktake_snapshot'
                THEN 'campaign_target_holder_org_unit'
            WHEN reference_accepted_flag
             AND candidate_inventory_row_type = 'store_point_stocktake_snapshot'
                THEN 'store_point_org_unit'
        END AS snapshot_holder_type,
        CASE
            WHEN reference_accepted_flag
             AND candidate_inventory_row_type = 'target_holder_stocktake_snapshot'
                THEN target_holder_org_unit_uid
            WHEN reference_accepted_flag
             AND candidate_inventory_row_type = 'store_point_stocktake_snapshot'
                THEN COALESCE(
                    store_org_unit_uid,
                    stocktake_candidate_store_org_unit_uid,
                    observed_org_unit_uid
                )
        END AS snapshot_holder_uid,
        CASE
            WHEN reference_accepted_flag
             AND candidate_inventory_row_type = 'store_team_issue_movement'
                THEN 'store_point_org_unit'
            WHEN reference_accepted_flag
             AND candidate_inventory_row_type = 'store_team_return_movement'
                THEN 'selected_distribution_team'
        END AS source_holder_type,
        CASE
            WHEN reference_accepted_flag
             AND candidate_inventory_row_type = 'store_team_issue_movement'
                THEN store_org_unit_uid
            WHEN reference_accepted_flag
             AND candidate_inventory_row_type = 'store_team_return_movement'
                THEN selected_team_uids
        END AS source_holder_uid,
        CASE
            WHEN reference_accepted_flag
             AND candidate_inventory_row_type = 'store_team_issue_movement'
                THEN 'selected_distribution_team'
            WHEN reference_accepted_flag
             AND candidate_inventory_row_type = 'store_team_return_movement'
                THEN 'store_point_org_unit'
            WHEN reference_accepted_flag
             AND candidate_inventory_row_type =
                    'target_holder_damaged_expired_removal'
                THEN 'damaged_expired_sink'
        END AS destination_holder_type,
        CASE
            WHEN reference_accepted_flag
             AND candidate_inventory_row_type = 'store_team_issue_movement'
                THEN selected_team_uids
            WHEN reference_accepted_flag
             AND candidate_inventory_row_type = 'store_team_return_movement'
                THEN store_org_unit_uid
            WHEN reference_accepted_flag
             AND candidate_inventory_row_type =
                    'target_holder_damaged_expired_removal'
                THEN 'damaged_expired_sink'
        END AS destination_holder_uid,
        CASE
            WHEN inventory_effect_ready_flag
             AND candidate_inventory_row_type = 'target_holder_receipt_movement'
                THEN 1
            WHEN inventory_effect_ready_flag
             AND candidate_inventory_row_type =
                    'target_holder_damaged_expired_removal'
                THEN -1
        END AS movement_sign,
        CASE
            WHEN inventory_effect_ready_flag
             AND candidate_inventory_row_type IN (
                    'store_team_issue_movement',
                    'store_team_return_movement'
                 )
                THEN -1
        END AS source_side_sign,
        CASE
            WHEN inventory_effect_ready_flag
             AND candidate_inventory_row_type IN (
                    'store_team_issue_movement',
                    'store_team_return_movement'
                 )
                THEN 1
        END AS destination_side_sign,
        CASE
            WHEN inventory_effect_ready_flag
             AND candidate_inventory_row_type IN (
                    'target_holder_receipt_movement',
                    'target_holder_damaged_expired_removal',
                    'store_team_issue_movement',
                    'store_team_return_movement'
                 )
                THEN base_unit_quantity
        END AS movement_base_unit_quantity,
        CASE
            WHEN inventory_effect_ready_flag
             AND candidate_inventory_row_type IN (
                    'target_holder_stocktake_snapshot',
                    'store_point_stocktake_snapshot'
                 )
                THEN base_unit_quantity
        END AS snapshot_base_unit_quantity,
        source_category_value,
        quantity_raw,
        base_unit_quantity,
        product_key,
        product_family,
        base_unit_key,
        source_business_date_text,
        submission_created_date,
        submission_last_modified_date,
        event_created_at,
        'supply_amdd_campaign_observed_detail'::text AS source_surface,
        CASE
            WHEN inventory_effect_ready_flag
             AND product_readiness_status = 'valid_with_warning'
                THEN 'ready_with_warning'
            WHEN inventory_effect_ready_flag
                THEN 'ready'
            WHEN inventory_row_type = 'reference_issue_detail'
                THEN 'reference_issue'
            WHEN inventory_row_type = 'product_issue_detail'
                THEN 'product_issue'
            ELSE 'not_ready'
        END AS source_status,
        amdd_observed_detail_key AS source_row_key,
        source_system,
        source_layer,
        observed_lane,
        source_quantity_context,
        product_join_status,
        product_join_status_reason,
        product_rule_status,
        product_rule_status_reason,
        source_category_option_code,
        source_category_option_name,
        category_quality_status,
        quantity_quality_status,
        uom_quality_status,
        consumed_quantity_raw,
        expiry_date_text,
        submitting_team_uid,
        submitting_team_code,
        observed_org_unit_uid,
        observed_org_unit_code,
        observed_org_unit_name,
        target_holder_org_unit_uid,
        target_holder_context_candidate,
        stocktake_holder_status,
        COALESCE(
            store_org_unit_uid,
            stocktake_candidate_store_org_unit_uid,
            observed_org_unit_uid
        ) AS stocktake_store_org_unit_uid,
        store_org_unit_uid,
        store_context_candidate,
        selected_team_uids
    FROM detail_statused
),
status_handoff AS (
    SELECT
        md5(
            concat_ws(
                '|',
                'supply_amdd_inventory_accountability_handoff',
                'submission_status_only',
                s.amdd_observed_submission_key
            )
        ) AS inventory_accountability_handoff_key,
        'submission_status_only'::text AS source_row_grain,
        'submission_status_only'::text AS inventory_row_type,
        s.activity_uid,
        s.template_uid,
        s.template_code,
        s.submission_uid,
        NULL::text AS event_id,
        NULL::text AS amdd_observed_detail_key,
        s.amdd_observed_submission_key,
        s.reference_consumption_status,
        s.reference_accepted_flag,
        s.product_readiness_status,
        NULL::text AS product_decision_gate_id,
        false AS inventory_effect_ready_flag,
        'status_only_no_detail'::text AS inventory_effect_status,
        'unknown_or_status_only'::text AS effect_holder_type,
        NULL::text AS effect_holder_uid,
        'unknown_or_status_only'::text AS snapshot_holder_type,
        NULL::text AS snapshot_holder_uid,
        'unknown_or_status_only'::text AS source_holder_type,
        NULL::text AS source_holder_uid,
        'unknown_or_status_only'::text AS destination_holder_type,
        NULL::text AS destination_holder_uid,
        NULL::integer AS movement_sign,
        NULL::integer AS source_side_sign,
        NULL::integer AS destination_side_sign,
        NULL::numeric AS movement_base_unit_quantity,
        NULL::numeric AS snapshot_base_unit_quantity,
        NULL::text AS source_category_value,
        NULL::numeric AS quantity_raw,
        NULL::numeric AS base_unit_quantity,
        NULL::text AS product_key,
        NULL::text AS product_family,
        NULL::text AS base_unit_key,
        NULL::text AS source_business_date_text,
        s.submission_created_date,
        s.submission_last_modified_date,
        NULL::timestamp AS event_created_at,
        'supply_amdd_campaign_observed_submission_status'::text AS source_surface,
        'status_only_no_detail'::text AS source_status,
        s.amdd_observed_submission_key AS source_row_key,
        s.source_system,
        s.source_layer,
        s.observed_lane,
        s.source_quantity_context,
        NULL::text AS product_join_status,
        NULL::text AS product_join_status_reason,
        NULL::text AS product_rule_status,
        NULL::text AS product_rule_status_reason,
        NULL::text AS source_category_option_code,
        NULL::text AS source_category_option_name,
        NULL::text AS category_quality_status,
        NULL::text AS quantity_quality_status,
        NULL::text AS uom_quality_status,
        NULL::numeric AS consumed_quantity_raw,
        NULL::text AS expiry_date_text,
        s.submitting_team_uid,
        s.submitting_team_code,
        s.observed_org_unit_uid,
        s.observed_org_unit_code,
        s.observed_org_unit_name,
        s.target_holder_org_unit_uid,
        s.target_holder_context_candidate,
        s.stocktake_holder_status,
        COALESCE(
            s.store_org_unit_uid,
            s.stocktake_candidate_store_org_unit_uid,
            s.observed_org_unit_uid
        ) AS stocktake_store_org_unit_uid,
        s.store_org_unit_uid,
        s.store_context_candidate,
        s.selected_team_uids
    FROM supply_work.supply_amdd_campaign_observed_submission_status s
    WHERE s.observed_detail_presence_status = 'no_detail_rows'
)
SELECT
    inventory_accountability_handoff_key,
    source_row_grain,
    inventory_row_type,
    activity_uid,
    template_uid,
    template_code,
    submission_uid,
    event_id,
    amdd_observed_detail_key,
    amdd_observed_submission_key,
    reference_consumption_status,
    reference_accepted_flag,
    product_readiness_status,
    product_decision_gate_id,
    inventory_effect_ready_flag,
    inventory_effect_status,
    effect_holder_type,
    effect_holder_uid,
    snapshot_holder_type,
    snapshot_holder_uid,
    source_holder_type,
    source_holder_uid,
    destination_holder_type,
    destination_holder_uid,
    movement_sign,
    source_side_sign,
    destination_side_sign,
    movement_base_unit_quantity,
    snapshot_base_unit_quantity,
    source_category_value,
    quantity_raw,
    base_unit_quantity,
    product_key,
    product_family,
    base_unit_key,
    source_business_date_text,
    submission_created_date,
    submission_last_modified_date,
    event_created_at,
    source_surface,
    source_status,
    source_row_key,
    source_system,
    source_layer,
    observed_lane,
    source_quantity_context,
    product_join_status,
    product_join_status_reason,
    product_rule_status,
    product_rule_status_reason,
    source_category_option_code,
    source_category_option_name,
    category_quality_status,
    quantity_quality_status,
    uom_quality_status,
    consumed_quantity_raw,
    expiry_date_text,
    submitting_team_uid,
    submitting_team_code,
    observed_org_unit_uid,
    observed_org_unit_code,
    observed_org_unit_name,
    target_holder_org_unit_uid,
    target_holder_context_candidate,
    stocktake_holder_status,
    stocktake_store_org_unit_uid,
    store_org_unit_uid,
    store_context_candidate,
    selected_team_uids,
    now() AS inventory_accountability_handoff_build_timestamp
FROM detail_handoff
UNION ALL
SELECT
    inventory_accountability_handoff_key,
    source_row_grain,
    inventory_row_type,
    activity_uid,
    template_uid,
    template_code,
    submission_uid,
    event_id,
    amdd_observed_detail_key,
    amdd_observed_submission_key,
    reference_consumption_status,
    reference_accepted_flag,
    product_readiness_status,
    product_decision_gate_id,
    inventory_effect_ready_flag,
    inventory_effect_status,
    effect_holder_type,
    effect_holder_uid,
    snapshot_holder_type,
    snapshot_holder_uid,
    source_holder_type,
    source_holder_uid,
    destination_holder_type,
    destination_holder_uid,
    movement_sign,
    source_side_sign,
    destination_side_sign,
    movement_base_unit_quantity,
    snapshot_base_unit_quantity,
    source_category_value,
    quantity_raw,
    base_unit_quantity,
    product_key,
    product_family,
    base_unit_key,
    source_business_date_text,
    submission_created_date,
    submission_last_modified_date,
    event_created_at,
    source_surface,
    source_status,
    source_row_key,
    source_system,
    source_layer,
    observed_lane,
    source_quantity_context,
    product_join_status,
    product_join_status_reason,
    product_rule_status,
    product_rule_status_reason,
    source_category_option_code,
    source_category_option_name,
    category_quality_status,
    quantity_quality_status,
    uom_quality_status,
    consumed_quantity_raw,
    expiry_date_text,
    submitting_team_uid,
    submitting_team_code,
    observed_org_unit_uid,
    observed_org_unit_code,
    observed_org_unit_name,
    target_holder_org_unit_uid,
    target_holder_context_candidate,
    stocktake_holder_status,
    stocktake_store_org_unit_uid,
    store_org_unit_uid,
    store_context_candidate,
    selected_team_uids,
    now() AS inventory_accountability_handoff_build_timestamp
FROM status_handoff;

CREATE UNIQUE INDEX supply_amdd_inventory_accountability_handoff_key_idx
    ON supply_work.supply_amdd_inventory_accountability_handoff (
        inventory_accountability_handoff_key
    );

CREATE INDEX supply_amdd_inventory_accountability_handoff_type_idx
    ON supply_work.supply_amdd_inventory_accountability_handoff (
        inventory_row_type,
        inventory_effect_status,
        template_code
    );

CREATE INDEX supply_amdd_inventory_accountability_handoff_submission_idx
    ON supply_work.supply_amdd_inventory_accountability_handoff (
        amdd_observed_submission_key,
        submission_uid
    );

CREATE INDEX supply_amdd_inventory_accountability_handoff_source_idx
    ON supply_work.supply_amdd_inventory_accountability_handoff (
        source_surface,
        source_row_key
    );

CREATE INDEX supply_amdd_inventory_accountability_handoff_holder_idx
    ON supply_work.supply_amdd_inventory_accountability_handoff (
        COALESCE(
            effect_holder_uid,
            snapshot_holder_uid,
            source_holder_uid,
            destination_holder_uid
        ),
        product_key
    );

COMMENT ON TABLE supply_work.supply_amdd_inventory_accountability_handoff IS
    'AMDD-only inventory/accountability handoff from current observed/status surfaces. Carries detail rows and no-detail status rows with holder sides, signs, readiness, warnings, and issue visibility; not final stock balance, closeout, routine adjustment, completeness, BI, or generic campaign work.';
