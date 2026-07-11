-- Build the AMDD reconciliation/accountability candidate.
--
-- Grain:
-- - one row per activity + reconciliation lane + accountability holder role +
--   accountability holder + product + base unit.
--
-- Separation of concerns:
-- - consumes only the accepted AMDD inventory/accountability handoff and
--   selected stocktake snapshot surfaces;
-- - aggregates component quantities to comparison grain;
-- - keeps warning and source evidence visible through lean status columns,
--   counts, and source key arrays.
--
-- This is not a detail-row copy, final closeout truth, routine adjustment,
-- routine negative-inventory interface, BI, completeness, product bridge work,
-- or parked middle-chain movement semantics.

CREATE SCHEMA IF NOT EXISTS supply_work;

DROP TABLE IF EXISTS supply_work.supply_amdd_reconciliation_accountability_candidate;

CREATE TABLE supply_work.supply_amdd_reconciliation_accountability_candidate AS
WITH ready_handoff AS (
    SELECT *
    FROM supply_work.supply_amdd_inventory_accountability_handoff
    WHERE source_row_grain = 'detail'
      AND inventory_effect_ready_flag
      AND inventory_effect_status IN ('ready', 'ready_with_warning')
      AND product_key IS NOT NULL
      AND base_unit_key IS NOT NULL
),
target_receipt AS (
    SELECT
        activity_uid,
        effect_holder_type AS holder_type,
        effect_holder_uid AS holder_uid,
        product_key,
        min(product_family) AS product_family,
        base_unit_key,
        sum(movement_base_unit_quantity) AS quantity,
        count(*) AS row_count,
        count(*) FILTER (WHERE inventory_effect_status = 'ready_with_warning')
            AS warning_row_count,
        array_agg(inventory_accountability_handoff_key
            ORDER BY inventory_accountability_handoff_key)
            AS source_handoff_keys
    FROM ready_handoff
    WHERE inventory_row_type = 'target_holder_receipt_movement'
      AND effect_holder_uid IS NOT NULL
      AND movement_base_unit_quantity IS NOT NULL
    GROUP BY
        activity_uid,
        effect_holder_type,
        effect_holder_uid,
        product_key,
        base_unit_key
),
damaged_expired_removal AS (
    SELECT
        activity_uid,
        effect_holder_type AS holder_type,
        effect_holder_uid AS holder_uid,
        product_key,
        min(product_family) AS product_family,
        base_unit_key,
        sum(abs(movement_base_unit_quantity * movement_sign))
            AS quantity,
        count(*) AS row_count,
        count(*) FILTER (WHERE inventory_effect_status = 'ready_with_warning')
            AS warning_row_count,
        array_agg(inventory_accountability_handoff_key
            ORDER BY inventory_accountability_handoff_key)
            AS source_handoff_keys
    FROM ready_handoff
    WHERE inventory_row_type = 'target_holder_damaged_expired_removal'
      AND effect_holder_uid IS NOT NULL
      AND movement_base_unit_quantity IS NOT NULL
      AND movement_sign = -1
    GROUP BY
        activity_uid,
        effect_holder_type,
        effect_holder_uid,
        product_key,
        base_unit_key
),
target_snapshot AS (
    SELECT
        activity_uid,
        stocktake_holder_type AS holder_type,
        stocktake_holder_uid AS holder_uid,
        product_key,
        product_family,
        base_unit_key,
        stocktake_snapshot_selection_key AS snapshot_key,
        selected_submission_uid,
        selected_snapshot_base_unit_quantity AS quantity,
        snapshot_selection_status,
        selection_warning_reasons,
        competing_submission_count,
        non_selected_submission_count,
        source_detail_rows,
        selected_source_handoff_keys AS source_handoff_keys
    FROM supply_work.supply_amdd_stocktake_snapshot_selection
    WHERE stocktake_holder_role = 'target_holder'
),
team_issue AS (
    SELECT
        activity_uid,
        destination_holder_type AS holder_type,
        destination_holder_uid AS holder_uid,
        product_key,
        min(product_family) AS product_family,
        base_unit_key,
        sum(movement_base_unit_quantity) AS quantity,
        count(*) AS row_count,
        count(*) FILTER (WHERE inventory_effect_status = 'ready_with_warning')
            AS warning_row_count,
        array_agg(inventory_accountability_handoff_key
            ORDER BY inventory_accountability_handoff_key)
            AS source_handoff_keys
    FROM ready_handoff
    WHERE inventory_row_type = 'store_team_issue_movement'
      AND destination_holder_uid IS NOT NULL
      AND movement_base_unit_quantity IS NOT NULL
    GROUP BY
        activity_uid,
        destination_holder_type,
        destination_holder_uid,
        product_key,
        base_unit_key
),
team_return AS (
    SELECT
        activity_uid,
        source_holder_type AS holder_type,
        source_holder_uid AS holder_uid,
        product_key,
        min(product_family) AS product_family,
        base_unit_key,
        sum(movement_base_unit_quantity) AS quantity,
        count(*) AS row_count,
        count(*) FILTER (WHERE inventory_effect_status = 'ready_with_warning')
            AS warning_row_count,
        array_agg(inventory_accountability_handoff_key
            ORDER BY inventory_accountability_handoff_key)
            AS source_handoff_keys
    FROM ready_handoff
    WHERE inventory_row_type = 'store_team_return_movement'
      AND source_holder_uid IS NOT NULL
      AND movement_base_unit_quantity IS NOT NULL
    GROUP BY
        activity_uid,
        source_holder_type,
        source_holder_uid,
        product_key,
        base_unit_key
),
target_receipt_by_team AS (
    SELECT
        activity_uid,
        'selected_distribution_team'::text AS holder_type,
        submitting_team_uid AS holder_uid,
        product_key,
        min(product_family) AS product_family,
        base_unit_key,
        sum(movement_base_unit_quantity) AS quantity,
        count(*) AS row_count,
        count(*) FILTER (WHERE inventory_effect_status = 'ready_with_warning')
            AS warning_row_count,
        array_agg(inventory_accountability_handoff_key
            ORDER BY inventory_accountability_handoff_key)
            AS source_handoff_keys
    FROM ready_handoff
    WHERE inventory_row_type = 'target_holder_receipt_movement'
      AND submitting_team_uid IS NOT NULL
      AND movement_base_unit_quantity IS NOT NULL
    GROUP BY
        activity_uid,
        submitting_team_uid,
        product_key,
        base_unit_key
),
store_issue AS (
    SELECT
        activity_uid,
        source_holder_type AS holder_type,
        source_holder_uid AS holder_uid,
        product_key,
        min(product_family) AS product_family,
        base_unit_key,
        sum(movement_base_unit_quantity) AS quantity,
        count(*) AS row_count,
        count(*) FILTER (WHERE inventory_effect_status = 'ready_with_warning')
            AS warning_row_count,
        array_agg(inventory_accountability_handoff_key
            ORDER BY inventory_accountability_handoff_key)
            AS source_handoff_keys
    FROM ready_handoff
    WHERE inventory_row_type = 'store_team_issue_movement'
      AND source_holder_uid IS NOT NULL
      AND movement_base_unit_quantity IS NOT NULL
    GROUP BY
        activity_uid,
        source_holder_type,
        source_holder_uid,
        product_key,
        base_unit_key
),
store_return AS (
    SELECT
        activity_uid,
        destination_holder_type AS holder_type,
        destination_holder_uid AS holder_uid,
        product_key,
        min(product_family) AS product_family,
        base_unit_key,
        sum(movement_base_unit_quantity) AS quantity,
        count(*) AS row_count,
        count(*) FILTER (WHERE inventory_effect_status = 'ready_with_warning')
            AS warning_row_count,
        array_agg(inventory_accountability_handoff_key
            ORDER BY inventory_accountability_handoff_key)
            AS source_handoff_keys
    FROM ready_handoff
    WHERE inventory_row_type = 'store_team_return_movement'
      AND destination_holder_uid IS NOT NULL
      AND movement_base_unit_quantity IS NOT NULL
    GROUP BY
        activity_uid,
        destination_holder_type,
        destination_holder_uid,
        product_key,
        base_unit_key
),
store_snapshot AS (
    SELECT
        activity_uid,
        stocktake_holder_type AS holder_type,
        stocktake_holder_uid AS holder_uid,
        product_key,
        product_family,
        base_unit_key,
        stocktake_snapshot_selection_key AS snapshot_key,
        selected_submission_uid,
        selected_snapshot_base_unit_quantity AS quantity,
        snapshot_selection_status,
        selection_warning_reasons,
        competing_submission_count,
        non_selected_submission_count,
        source_detail_rows,
        selected_source_handoff_keys AS source_handoff_keys
    FROM supply_work.supply_amdd_stocktake_snapshot_selection
    WHERE stocktake_holder_role = 'store_point'
),
grain_source AS (
    SELECT
        activity_uid,
        'target_holder_balance_comparison'::text AS reconciliation_lane,
        'campaign_target_holder'::text AS accountability_holder_role,
        holder_type AS accountability_holder_type,
        holder_uid AS accountability_holder_uid,
        product_key,
        product_family,
        base_unit_key
    FROM target_receipt
    UNION ALL
    SELECT
        activity_uid,
        'target_holder_balance_comparison',
        'campaign_target_holder',
        holder_type,
        holder_uid,
        product_key,
        product_family,
        base_unit_key
    FROM damaged_expired_removal
    UNION ALL
    SELECT
        activity_uid,
        'target_holder_balance_comparison',
        'campaign_target_holder',
        holder_type,
        holder_uid,
        product_key,
        product_family,
        base_unit_key
    FROM target_snapshot
    UNION ALL
    SELECT
        activity_uid,
        'distribution_team_accountability_comparison',
        'selected_distribution_team',
        holder_type,
        holder_uid,
        product_key,
        product_family,
        base_unit_key
    FROM team_issue
    UNION ALL
    SELECT
        activity_uid,
        'distribution_team_accountability_comparison',
        'selected_distribution_team',
        holder_type,
        holder_uid,
        product_key,
        product_family,
        base_unit_key
    FROM team_return
    UNION ALL
    SELECT
        activity_uid,
        'distribution_team_accountability_comparison',
        'selected_distribution_team',
        holder_type,
        holder_uid,
        product_key,
        product_family,
        base_unit_key
    FROM target_receipt_by_team
    UNION ALL
    SELECT
        activity_uid,
        'store_point_component_status',
        'store_point',
        holder_type,
        holder_uid,
        product_key,
        product_family,
        base_unit_key
    FROM store_issue
    UNION ALL
    SELECT
        activity_uid,
        'store_point_component_status',
        'store_point',
        holder_type,
        holder_uid,
        product_key,
        product_family,
        base_unit_key
    FROM store_return
    UNION ALL
    SELECT
        activity_uid,
        'store_point_component_status',
        'store_point',
        holder_type,
        holder_uid,
        product_key,
        product_family,
        base_unit_key
    FROM store_snapshot
),
grain AS (
    SELECT
        activity_uid,
        reconciliation_lane,
        accountability_holder_role,
        min(accountability_holder_type) AS accountability_holder_type,
        accountability_holder_uid,
        product_key,
        min(product_family) AS product_family,
        base_unit_key
    FROM grain_source
    GROUP BY
        activity_uid,
        reconciliation_lane,
        accountability_holder_role,
        accountability_holder_uid,
        product_key,
        base_unit_key
),
assembled AS (
    SELECT
        g.activity_uid,
        g.reconciliation_lane,
        g.accountability_holder_role,
        g.accountability_holder_type,
        g.accountability_holder_uid,
        g.product_key,
        g.product_family,
        g.base_unit_key,
        tr.quantity AS target_receipt_quantity,
        der.quantity AS damaged_expired_removed_quantity,
        ts.quantity AS selected_target_snapshot_quantity,
        CASE
            WHEN tr.row_count > 0
                THEN tr.quantity - COALESCE(der.quantity, 0)
        END AS target_net_effect_quantity,
        CASE
            WHEN tr.row_count > 0
             AND ts.snapshot_key IS NOT NULL
                THEN tr.quantity - COALESCE(der.quantity, 0) - ts.quantity
        END AS target_balance_difference_quantity,
        ti.quantity AS issued_to_team_quantity,
        tret.quantity AS returned_from_team_quantity,
        trbt.quantity AS target_receipt_submitted_by_team_quantity,
        CASE
            WHEN ti.row_count > 0
             AND trbt.row_count > 0
                THEN ti.quantity - COALESCE(tret.quantity, 0) - trbt.quantity
        END AS team_accountability_difference_quantity,
        si.quantity AS issued_from_store_quantity,
        sr.quantity AS returned_to_store_quantity,
        ss.quantity AS selected_store_snapshot_quantity,
        CASE
            WHEN COALESCE(si.row_count, 0) > 0
              OR COALESCE(sr.row_count, 0) > 0
                THEN COALESCE(si.quantity, 0) - COALESCE(sr.quantity, 0)
        END AS store_net_team_outflow_quantity,
        COALESCE(ts.snapshot_key, ss.snapshot_key)
            AS selected_stocktake_snapshot_key,
        COALESCE(ts.selected_submission_uid, ss.selected_submission_uid)
            AS selected_stocktake_submission_uid,
        COALESCE(ts.snapshot_selection_status, ss.snapshot_selection_status)
            AS selected_stocktake_snapshot_status,
        COALESCE(
            ts.selection_warning_reasons,
            ss.selection_warning_reasons,
            ARRAY[]::text[]
        ) AS selected_stocktake_warning_reasons,
        COALESCE(ts.competing_submission_count, ss.competing_submission_count)
            AS selected_stocktake_competing_submission_count,
        COALESCE(ts.non_selected_submission_count, ss.non_selected_submission_count)
            AS selected_stocktake_non_selected_submission_count,
        COALESCE(ts.source_detail_rows, ss.source_detail_rows)
            AS selected_stocktake_source_detail_rows,
        COALESCE(tr.row_count, 0) AS target_receipt_row_count,
        COALESCE(der.row_count, 0) AS damaged_expired_removal_row_count,
        COALESCE(ti.row_count, 0) AS issued_to_team_row_count,
        COALESCE(tret.row_count, 0) AS returned_from_team_row_count,
        COALESCE(trbt.row_count, 0) AS target_receipt_submitted_by_team_row_count,
        COALESCE(si.row_count, 0) AS issued_from_store_row_count,
        COALESCE(sr.row_count, 0) AS returned_to_store_row_count,
        (
            COALESCE(tr.warning_row_count, 0)
          + COALESCE(der.warning_row_count, 0)
          + COALESCE(ti.warning_row_count, 0)
          + COALESCE(tret.warning_row_count, 0)
          + COALESCE(trbt.warning_row_count, 0)
          + COALESCE(si.warning_row_count, 0)
          + COALESCE(sr.warning_row_count, 0)
        ) AS component_warning_row_count,
        COALESCE(tr.source_handoff_keys, ARRAY[]::text[])
            AS target_receipt_handoff_keys,
        COALESCE(der.source_handoff_keys, ARRAY[]::text[])
            AS damaged_expired_removal_handoff_keys,
        COALESCE(ti.source_handoff_keys, ARRAY[]::text[])
            AS issued_to_team_handoff_keys,
        COALESCE(tret.source_handoff_keys, ARRAY[]::text[])
            AS returned_from_team_handoff_keys,
        COALESCE(trbt.source_handoff_keys, ARRAY[]::text[])
            AS target_receipt_submitted_by_team_handoff_keys,
        COALESCE(si.source_handoff_keys, ARRAY[]::text[])
            AS issued_from_store_handoff_keys,
        COALESCE(sr.source_handoff_keys, ARRAY[]::text[])
            AS returned_to_store_handoff_keys,
        COALESCE(
            ts.source_handoff_keys,
            ss.source_handoff_keys,
            ARRAY[]::text[]
        ) AS selected_snapshot_source_handoff_keys
    FROM grain g
    LEFT JOIN target_receipt tr
        ON tr.activity_uid = g.activity_uid
       AND tr.holder_uid = g.accountability_holder_uid
       AND tr.product_key = g.product_key
       AND tr.base_unit_key = g.base_unit_key
       AND g.reconciliation_lane = 'target_holder_balance_comparison'
    LEFT JOIN damaged_expired_removal der
        ON der.activity_uid = g.activity_uid
       AND der.holder_uid = g.accountability_holder_uid
       AND der.product_key = g.product_key
       AND der.base_unit_key = g.base_unit_key
       AND g.reconciliation_lane = 'target_holder_balance_comparison'
    LEFT JOIN target_snapshot ts
        ON ts.activity_uid = g.activity_uid
       AND ts.holder_uid = g.accountability_holder_uid
       AND ts.product_key = g.product_key
       AND ts.base_unit_key = g.base_unit_key
       AND g.reconciliation_lane = 'target_holder_balance_comparison'
    LEFT JOIN team_issue ti
        ON ti.activity_uid = g.activity_uid
       AND ti.holder_uid = g.accountability_holder_uid
       AND ti.product_key = g.product_key
       AND ti.base_unit_key = g.base_unit_key
       AND g.reconciliation_lane = 'distribution_team_accountability_comparison'
    LEFT JOIN team_return tret
        ON tret.activity_uid = g.activity_uid
       AND tret.holder_uid = g.accountability_holder_uid
       AND tret.product_key = g.product_key
       AND tret.base_unit_key = g.base_unit_key
       AND g.reconciliation_lane = 'distribution_team_accountability_comparison'
    LEFT JOIN target_receipt_by_team trbt
        ON trbt.activity_uid = g.activity_uid
       AND trbt.holder_uid = g.accountability_holder_uid
       AND trbt.product_key = g.product_key
       AND trbt.base_unit_key = g.base_unit_key
       AND g.reconciliation_lane = 'distribution_team_accountability_comparison'
    LEFT JOIN store_issue si
        ON si.activity_uid = g.activity_uid
       AND si.holder_uid = g.accountability_holder_uid
       AND si.product_key = g.product_key
       AND si.base_unit_key = g.base_unit_key
       AND g.reconciliation_lane = 'store_point_component_status'
    LEFT JOIN store_return sr
        ON sr.activity_uid = g.activity_uid
       AND sr.holder_uid = g.accountability_holder_uid
       AND sr.product_key = g.product_key
       AND sr.base_unit_key = g.base_unit_key
       AND g.reconciliation_lane = 'store_point_component_status'
    LEFT JOIN store_snapshot ss
        ON ss.activity_uid = g.activity_uid
       AND ss.holder_uid = g.accountability_holder_uid
       AND ss.product_key = g.product_key
       AND ss.base_unit_key = g.base_unit_key
       AND g.reconciliation_lane = 'store_point_component_status'
),
statused AS (
    SELECT
        a.*,
        (
            a.component_warning_row_count > 0
         OR a.selected_stocktake_snapshot_status = 'selected_with_warning'
        ) AS warning_flag,
        CASE
            WHEN a.reconciliation_lane = 'store_point_component_status'
                THEN 'component_only'
            WHEN a.reconciliation_lane = 'target_holder_balance_comparison'
             AND a.target_receipt_row_count > 0
             AND a.selected_stocktake_snapshot_key IS NOT NULL
             AND (
                    a.component_warning_row_count > 0
                 OR a.selected_stocktake_snapshot_status = 'selected_with_warning'
                 )
                THEN 'comparison_ready_with_warning'
            WHEN a.reconciliation_lane = 'target_holder_balance_comparison'
             AND a.target_receipt_row_count > 0
             AND a.selected_stocktake_snapshot_key IS NOT NULL
                THEN 'comparison_ready'
            WHEN a.reconciliation_lane = 'target_holder_balance_comparison'
             AND a.selected_stocktake_snapshot_key IS NULL
                THEN 'missing_selected_snapshot'
            WHEN a.reconciliation_lane = 'target_holder_balance_comparison'
                THEN 'missing_movement_component'
            WHEN a.reconciliation_lane =
                    'distribution_team_accountability_comparison'
             AND a.issued_to_team_row_count > 0
             AND a.target_receipt_submitted_by_team_row_count > 0
             AND a.component_warning_row_count > 0
                THEN 'comparison_ready_with_warning'
            WHEN a.reconciliation_lane =
                    'distribution_team_accountability_comparison'
             AND a.issued_to_team_row_count > 0
             AND a.target_receipt_submitted_by_team_row_count > 0
                THEN 'comparison_ready'
            ELSE 'missing_movement_component'
        END AS component_status
    FROM assembled a
)
SELECT
    md5(
        concat_ws(
            '|',
            'supply_amdd_reconciliation_accountability_candidate',
            activity_uid,
            reconciliation_lane,
            accountability_holder_role,
            accountability_holder_uid,
            product_key,
            base_unit_key
        )
    ) AS amdd_reconciliation_accountability_key,
    activity_uid,
    reconciliation_lane,
    accountability_holder_role,
    accountability_holder_type,
    accountability_holder_uid,
    product_key,
    product_family,
    base_unit_key,
    target_receipt_quantity,
    damaged_expired_removed_quantity,
    selected_target_snapshot_quantity,
    target_net_effect_quantity,
    target_balance_difference_quantity,
    issued_to_team_quantity,
    returned_from_team_quantity,
    target_receipt_submitted_by_team_quantity,
    team_accountability_difference_quantity,
    issued_from_store_quantity,
    returned_to_store_quantity,
    selected_store_snapshot_quantity,
    store_net_team_outflow_quantity,
    component_status,
    (
        array_remove(ARRAY[
            CASE
                WHEN component_warning_row_count > 0
                    THEN 'ready_with_warning_component_rows'
            END,
            CASE
                WHEN selected_stocktake_snapshot_status = 'selected_with_warning'
                    THEN 'selected_snapshot_with_warning'
            END,
            CASE
                WHEN COALESCE(selected_stocktake_non_selected_submission_count, 0) > 0
                    THEN 'competing_snapshot_submissions'
            END,
            CASE
                WHEN component_status = 'missing_selected_snapshot'
                    THEN 'missing_selected_snapshot'
            END,
            CASE
                WHEN component_status = 'missing_movement_component'
                    THEN 'missing_movement_component'
            END,
            CASE
                WHEN reconciliation_lane = 'store_point_component_status'
                    THEN 'store_point_final_closeout_not_accepted'
            END
        ], NULL)
        || COALESCE(selected_stocktake_warning_reasons, ARRAY[]::text[])
    ) AS component_warning_reasons,
    selected_stocktake_snapshot_key,
    selected_stocktake_submission_uid,
    selected_stocktake_snapshot_status,
    selected_stocktake_warning_reasons,
    selected_stocktake_competing_submission_count,
    selected_stocktake_non_selected_submission_count,
    selected_stocktake_source_detail_rows,
    target_receipt_row_count,
    damaged_expired_removal_row_count,
    issued_to_team_row_count,
    returned_from_team_row_count,
    target_receipt_submitted_by_team_row_count,
    issued_from_store_row_count,
    returned_to_store_row_count,
    component_warning_row_count,
    target_receipt_handoff_keys,
    damaged_expired_removal_handoff_keys,
    issued_to_team_handoff_keys,
    returned_from_team_handoff_keys,
    target_receipt_submitted_by_team_handoff_keys,
    issued_from_store_handoff_keys,
    returned_to_store_handoff_keys,
    selected_snapshot_source_handoff_keys,
    (
        target_receipt_handoff_keys
     || damaged_expired_removal_handoff_keys
     || issued_to_team_handoff_keys
     || returned_from_team_handoff_keys
     || target_receipt_submitted_by_team_handoff_keys
     || issued_from_store_handoff_keys
     || returned_to_store_handoff_keys
     || selected_snapshot_source_handoff_keys
    ) AS source_handoff_keys,
    now() AS amdd_reconciliation_accountability_build_timestamp
FROM statused;

CREATE UNIQUE INDEX supply_amdd_reconciliation_accountability_key_idx
    ON supply_work.supply_amdd_reconciliation_accountability_candidate (
        amdd_reconciliation_accountability_key
    );

CREATE UNIQUE INDEX supply_amdd_reconciliation_accountability_grain_idx
    ON supply_work.supply_amdd_reconciliation_accountability_candidate (
        activity_uid,
        reconciliation_lane,
        accountability_holder_role,
        accountability_holder_uid,
        product_key,
        base_unit_key
    );

CREATE INDEX supply_amdd_reconciliation_accountability_status_idx
    ON supply_work.supply_amdd_reconciliation_accountability_candidate (
        reconciliation_lane,
        component_status
    );

CREATE INDEX supply_amdd_reconciliation_accountability_holder_idx
    ON supply_work.supply_amdd_reconciliation_accountability_candidate (
        accountability_holder_role,
        accountability_holder_uid
    );

COMMENT ON TABLE supply_work.supply_amdd_reconciliation_accountability_candidate IS
    'AMDD reconciliation/accountability candidate at lane + holder + product + base-unit comparison grain. Not detail-grain copy, final closeout, routine adjustment, BI, completeness, or AMDD/routine interface.';
