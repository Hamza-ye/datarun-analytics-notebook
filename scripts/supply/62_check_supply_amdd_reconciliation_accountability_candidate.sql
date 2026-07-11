-- Check the AMDD reconciliation/accountability candidate.

\pset null 'NULL'
\pset pager off

\echo '1) Candidate lane/status summary'
SELECT
    reconciliation_lane,
    component_status,
    count(*) AS candidate_rows,
    count(DISTINCT accountability_holder_uid) AS holders,
    count(DISTINCT product_key) AS products,
    sum(target_balance_difference_quantity)
        AS target_balance_difference_quantity,
    sum(team_accountability_difference_quantity)
        AS team_accountability_difference_quantity,
    sum(store_net_team_outflow_quantity)
        AS store_net_team_outflow_quantity,
    sum(component_warning_row_count) AS component_warning_row_count,
    count(*) FILTER (
        WHERE selected_stocktake_snapshot_status = 'selected_with_warning'
    ) AS rows_with_warning_selected_snapshot
FROM supply_work.supply_amdd_reconciliation_accountability_candidate
GROUP BY
    reconciliation_lane,
    component_status
ORDER BY
    reconciliation_lane,
    component_status;

\echo '2) Component conservation summary'
WITH ready_handoff AS (
    SELECT *
    FROM supply_work.supply_amdd_inventory_accountability_handoff
    WHERE source_row_grain = 'detail'
      AND inventory_effect_ready_flag
      AND inventory_effect_status IN ('ready', 'ready_with_warning')
      AND product_key IS NOT NULL
      AND base_unit_key IS NOT NULL
),
source_components AS (
    SELECT
        'target_receipt_to_target'::text AS component_name,
        count(*)::bigint AS source_rows,
        COALESCE(sum(movement_base_unit_quantity), 0)::numeric
            AS source_quantity
    FROM ready_handoff
    WHERE inventory_row_type = 'target_holder_receipt_movement'
      AND effect_holder_uid IS NOT NULL
      AND movement_base_unit_quantity IS NOT NULL
    UNION ALL
    SELECT
        'damaged_expired_removal',
        count(*)::bigint,
        COALESCE(sum(abs(movement_base_unit_quantity * movement_sign)), 0)
    FROM ready_handoff
    WHERE inventory_row_type = 'target_holder_damaged_expired_removal'
      AND effect_holder_uid IS NOT NULL
      AND movement_base_unit_quantity IS NOT NULL
      AND movement_sign = -1
    UNION ALL
    SELECT
        'target_selected_snapshot',
        count(*)::bigint,
        COALESCE(sum(selected_snapshot_base_unit_quantity), 0)
    FROM supply_work.supply_amdd_stocktake_snapshot_selection
    WHERE stocktake_holder_role = 'target_holder'
    UNION ALL
    SELECT
        'issued_to_team',
        count(*)::bigint,
        COALESCE(sum(movement_base_unit_quantity), 0)
    FROM ready_handoff
    WHERE inventory_row_type = 'store_team_issue_movement'
      AND destination_holder_uid IS NOT NULL
      AND movement_base_unit_quantity IS NOT NULL
    UNION ALL
    SELECT
        'returned_from_team',
        count(*)::bigint,
        COALESCE(sum(movement_base_unit_quantity), 0)
    FROM ready_handoff
    WHERE inventory_row_type = 'store_team_return_movement'
      AND source_holder_uid IS NOT NULL
      AND movement_base_unit_quantity IS NOT NULL
    UNION ALL
    SELECT
        'target_receipt_by_team',
        count(*)::bigint,
        COALESCE(sum(movement_base_unit_quantity), 0)
    FROM ready_handoff
    WHERE inventory_row_type = 'target_holder_receipt_movement'
      AND submitting_team_uid IS NOT NULL
      AND movement_base_unit_quantity IS NOT NULL
    UNION ALL
    SELECT
        'issued_from_store',
        count(*)::bigint,
        COALESCE(sum(movement_base_unit_quantity), 0)
    FROM ready_handoff
    WHERE inventory_row_type = 'store_team_issue_movement'
      AND source_holder_uid IS NOT NULL
      AND movement_base_unit_quantity IS NOT NULL
    UNION ALL
    SELECT
        'returned_to_store',
        count(*)::bigint,
        COALESCE(sum(movement_base_unit_quantity), 0)
    FROM ready_handoff
    WHERE inventory_row_type = 'store_team_return_movement'
      AND destination_holder_uid IS NOT NULL
      AND movement_base_unit_quantity IS NOT NULL
    UNION ALL
    SELECT
        'store_selected_snapshot',
        count(*)::bigint,
        COALESCE(sum(selected_snapshot_base_unit_quantity), 0)
    FROM supply_work.supply_amdd_stocktake_snapshot_selection
    WHERE stocktake_holder_role = 'store_point'
),
output_components AS (
    SELECT
        'target_receipt_to_target'::text AS component_name,
        COALESCE(sum(target_receipt_row_count), 0)::bigint AS output_rows,
        COALESCE(sum(target_receipt_quantity), 0)::numeric AS output_quantity
    FROM supply_work.supply_amdd_reconciliation_accountability_candidate
    WHERE reconciliation_lane = 'target_holder_balance_comparison'
    UNION ALL
    SELECT
        'damaged_expired_removal',
        COALESCE(sum(damaged_expired_removal_row_count), 0)::bigint,
        COALESCE(sum(damaged_expired_removed_quantity), 0)
    FROM supply_work.supply_amdd_reconciliation_accountability_candidate
    WHERE reconciliation_lane = 'target_holder_balance_comparison'
    UNION ALL
    SELECT
        'target_selected_snapshot',
        (count(*) FILTER (
            WHERE selected_stocktake_snapshot_key IS NOT NULL
        ))::bigint,
        COALESCE(sum(selected_target_snapshot_quantity), 0)
    FROM supply_work.supply_amdd_reconciliation_accountability_candidate
    WHERE reconciliation_lane = 'target_holder_balance_comparison'
    UNION ALL
    SELECT
        'issued_to_team',
        COALESCE(sum(issued_to_team_row_count), 0)::bigint,
        COALESCE(sum(issued_to_team_quantity), 0)
    FROM supply_work.supply_amdd_reconciliation_accountability_candidate
    WHERE reconciliation_lane = 'distribution_team_accountability_comparison'
    UNION ALL
    SELECT
        'returned_from_team',
        COALESCE(sum(returned_from_team_row_count), 0)::bigint,
        COALESCE(sum(returned_from_team_quantity), 0)
    FROM supply_work.supply_amdd_reconciliation_accountability_candidate
    WHERE reconciliation_lane = 'distribution_team_accountability_comparison'
    UNION ALL
    SELECT
        'target_receipt_by_team',
        COALESCE(sum(target_receipt_submitted_by_team_row_count), 0)::bigint,
        COALESCE(sum(target_receipt_submitted_by_team_quantity), 0)
    FROM supply_work.supply_amdd_reconciliation_accountability_candidate
    WHERE reconciliation_lane = 'distribution_team_accountability_comparison'
    UNION ALL
    SELECT
        'issued_from_store',
        COALESCE(sum(issued_from_store_row_count), 0)::bigint,
        COALESCE(sum(issued_from_store_quantity), 0)
    FROM supply_work.supply_amdd_reconciliation_accountability_candidate
    WHERE reconciliation_lane = 'store_point_component_status'
    UNION ALL
    SELECT
        'returned_to_store',
        COALESCE(sum(returned_to_store_row_count), 0)::bigint,
        COALESCE(sum(returned_to_store_quantity), 0)
    FROM supply_work.supply_amdd_reconciliation_accountability_candidate
    WHERE reconciliation_lane = 'store_point_component_status'
    UNION ALL
    SELECT
        'store_selected_snapshot',
        (count(*) FILTER (
            WHERE selected_stocktake_snapshot_key IS NOT NULL
        ))::bigint,
        COALESCE(sum(selected_store_snapshot_quantity), 0)
    FROM supply_work.supply_amdd_reconciliation_accountability_candidate
    WHERE reconciliation_lane = 'store_point_component_status'
)
SELECT
    s.component_name,
    s.source_rows,
    o.output_rows,
    s.source_quantity,
    o.output_quantity,
    s.source_rows = o.output_rows
      AND s.source_quantity = o.output_quantity AS conserved
FROM source_components s
JOIN output_components o USING (component_name)
ORDER BY s.component_name;

\echo '3) Issue/status rows remain outside calculation'
SELECT
    inventory_row_type,
    inventory_effect_status,
    template_code,
    count(*) AS rows,
    count(DISTINCT submission_uid) AS submissions
FROM supply_work.supply_amdd_inventory_accountability_handoff
WHERE inventory_effect_status IN (
    'reference_issue',
    'product_issue',
    'status_only_no_detail'
)
GROUP BY
    inventory_row_type,
    inventory_effect_status,
    template_code
ORDER BY
    inventory_effect_status,
    inventory_row_type,
    template_code;

\echo '4) Check findings'
DROP TABLE IF EXISTS pg_temp.supply_amdd_reconciliation_accountability_check_findings;
CREATE TEMP TABLE supply_amdd_reconciliation_accountability_check_findings (
    severity text NOT NULL,
    check_name text NOT NULL,
    issue_count bigint NOT NULL,
    details text NOT NULL
);

WITH grain AS (
    SELECT
        count(*) AS rows,
        count(DISTINCT amdd_reconciliation_accountability_key) AS distinct_keys,
        count(DISTINCT (
            activity_uid,
            reconciliation_lane,
            accountability_holder_role,
            accountability_holder_uid,
            product_key,
            base_unit_key
        )) AS distinct_grain
    FROM supply_work.supply_amdd_reconciliation_accountability_candidate
)
INSERT INTO supply_amdd_reconciliation_accountability_check_findings
SELECT
    'error',
    'duplicate_candidate_key_or_grain',
    rows - LEAST(distinct_keys, distinct_grain),
    'Task35 output key and comparison grain must be unique.'
FROM grain
WHERE rows <> distinct_keys
   OR rows <> distinct_grain;

WITH invalid_values AS (
    SELECT count(*) AS rows
    FROM supply_work.supply_amdd_reconciliation_accountability_candidate
    WHERE reconciliation_lane NOT IN (
        'target_holder_balance_comparison',
        'distribution_team_accountability_comparison',
        'store_point_component_status'
    )
       OR component_status NOT IN (
        'comparison_ready',
        'comparison_ready_with_warning',
        'component_only',
        'missing_selected_snapshot',
        'missing_movement_component',
        'issue_only'
    )
)
INSERT INTO supply_amdd_reconciliation_accountability_check_findings
SELECT
    'error',
    'invalid_lane_or_component_status',
    rows,
    'Task35 output must use the accepted lane and component-status vocabulary.'
FROM invalid_values
WHERE rows > 0;

WITH ready_handoff AS (
    SELECT *
    FROM supply_work.supply_amdd_inventory_accountability_handoff
    WHERE source_row_grain = 'detail'
      AND inventory_effect_ready_flag
      AND inventory_effect_status IN ('ready', 'ready_with_warning')
      AND product_key IS NOT NULL
      AND base_unit_key IS NOT NULL
),
expected_grain_source AS (
    SELECT
        activity_uid,
        'target_holder_balance_comparison'::text AS reconciliation_lane,
        'campaign_target_holder'::text AS accountability_holder_role,
        effect_holder_uid AS accountability_holder_uid,
        product_key,
        base_unit_key
    FROM ready_handoff
    WHERE inventory_row_type = 'target_holder_receipt_movement'
      AND effect_holder_uid IS NOT NULL
      AND movement_base_unit_quantity IS NOT NULL
    UNION ALL
    SELECT
        activity_uid,
        'target_holder_balance_comparison',
        'campaign_target_holder',
        effect_holder_uid,
        product_key,
        base_unit_key
    FROM ready_handoff
    WHERE inventory_row_type = 'target_holder_damaged_expired_removal'
      AND effect_holder_uid IS NOT NULL
      AND movement_base_unit_quantity IS NOT NULL
      AND movement_sign = -1
    UNION ALL
    SELECT
        activity_uid,
        'target_holder_balance_comparison',
        'campaign_target_holder',
        stocktake_holder_uid,
        product_key,
        base_unit_key
    FROM supply_work.supply_amdd_stocktake_snapshot_selection
    WHERE stocktake_holder_role = 'target_holder'
    UNION ALL
    SELECT
        activity_uid,
        'distribution_team_accountability_comparison',
        'selected_distribution_team',
        destination_holder_uid,
        product_key,
        base_unit_key
    FROM ready_handoff
    WHERE inventory_row_type = 'store_team_issue_movement'
      AND destination_holder_uid IS NOT NULL
      AND movement_base_unit_quantity IS NOT NULL
    UNION ALL
    SELECT
        activity_uid,
        'distribution_team_accountability_comparison',
        'selected_distribution_team',
        source_holder_uid,
        product_key,
        base_unit_key
    FROM ready_handoff
    WHERE inventory_row_type = 'store_team_return_movement'
      AND source_holder_uid IS NOT NULL
      AND movement_base_unit_quantity IS NOT NULL
    UNION ALL
    SELECT
        activity_uid,
        'distribution_team_accountability_comparison',
        'selected_distribution_team',
        submitting_team_uid,
        product_key,
        base_unit_key
    FROM ready_handoff
    WHERE inventory_row_type = 'target_holder_receipt_movement'
      AND submitting_team_uid IS NOT NULL
      AND movement_base_unit_quantity IS NOT NULL
    UNION ALL
    SELECT
        activity_uid,
        'store_point_component_status',
        'store_point',
        source_holder_uid,
        product_key,
        base_unit_key
    FROM ready_handoff
    WHERE inventory_row_type = 'store_team_issue_movement'
      AND source_holder_uid IS NOT NULL
      AND movement_base_unit_quantity IS NOT NULL
    UNION ALL
    SELECT
        activity_uid,
        'store_point_component_status',
        'store_point',
        destination_holder_uid,
        product_key,
        base_unit_key
    FROM ready_handoff
    WHERE inventory_row_type = 'store_team_return_movement'
      AND destination_holder_uid IS NOT NULL
      AND movement_base_unit_quantity IS NOT NULL
    UNION ALL
    SELECT
        activity_uid,
        'store_point_component_status',
        'store_point',
        stocktake_holder_uid,
        product_key,
        base_unit_key
    FROM supply_work.supply_amdd_stocktake_snapshot_selection
    WHERE stocktake_holder_role = 'store_point'
),
expected_grain AS (
    SELECT DISTINCT *
    FROM expected_grain_source
),
missing_output AS (
    SELECT count(*) AS rows
    FROM expected_grain e
    LEFT JOIN supply_work.supply_amdd_reconciliation_accountability_candidate a
        ON a.activity_uid = e.activity_uid
       AND a.reconciliation_lane = e.reconciliation_lane
       AND a.accountability_holder_role = e.accountability_holder_role
       AND a.accountability_holder_uid = e.accountability_holder_uid
       AND a.product_key = e.product_key
       AND a.base_unit_key = e.base_unit_key
    WHERE a.amdd_reconciliation_accountability_key IS NULL
),
extra_output AS (
    SELECT count(*) AS rows
    FROM supply_work.supply_amdd_reconciliation_accountability_candidate a
    LEFT JOIN expected_grain e
        ON a.activity_uid = e.activity_uid
       AND a.reconciliation_lane = e.reconciliation_lane
       AND a.accountability_holder_role = e.accountability_holder_role
       AND a.accountability_holder_uid = e.accountability_holder_uid
       AND a.product_key = e.product_key
       AND a.base_unit_key = e.base_unit_key
    WHERE e.activity_uid IS NULL
),
bad AS (
    SELECT missing_output.rows + extra_output.rows AS rows
    FROM missing_output
    CROSS JOIN extra_output
)
INSERT INTO supply_amdd_reconciliation_accountability_check_findings
SELECT
    'error',
    'candidate_grain_mismatch',
    rows,
    'Task35 rows must equal the distinct aggregate lane/holder/product/base-unit groups from accepted inputs.'
FROM bad
WHERE rows > 0;

WITH ready_handoff AS (
    SELECT *
    FROM supply_work.supply_amdd_inventory_accountability_handoff
    WHERE source_row_grain = 'detail'
      AND inventory_effect_ready_flag
      AND inventory_effect_status IN ('ready', 'ready_with_warning')
      AND product_key IS NOT NULL
      AND base_unit_key IS NOT NULL
),
source_components AS (
    SELECT
        'target_receipt_to_target'::text AS component_name,
        count(*)::bigint AS source_rows,
        COALESCE(sum(movement_base_unit_quantity), 0)::numeric
            AS source_quantity
    FROM ready_handoff
    WHERE inventory_row_type = 'target_holder_receipt_movement'
      AND effect_holder_uid IS NOT NULL
      AND movement_base_unit_quantity IS NOT NULL
    UNION ALL
    SELECT
        'damaged_expired_removal',
        count(*)::bigint,
        COALESCE(sum(abs(movement_base_unit_quantity * movement_sign)), 0)
    FROM ready_handoff
    WHERE inventory_row_type = 'target_holder_damaged_expired_removal'
      AND effect_holder_uid IS NOT NULL
      AND movement_base_unit_quantity IS NOT NULL
      AND movement_sign = -1
    UNION ALL
    SELECT
        'target_selected_snapshot',
        count(*)::bigint,
        COALESCE(sum(selected_snapshot_base_unit_quantity), 0)
    FROM supply_work.supply_amdd_stocktake_snapshot_selection
    WHERE stocktake_holder_role = 'target_holder'
    UNION ALL
    SELECT
        'issued_to_team',
        count(*)::bigint,
        COALESCE(sum(movement_base_unit_quantity), 0)
    FROM ready_handoff
    WHERE inventory_row_type = 'store_team_issue_movement'
      AND destination_holder_uid IS NOT NULL
      AND movement_base_unit_quantity IS NOT NULL
    UNION ALL
    SELECT
        'returned_from_team',
        count(*)::bigint,
        COALESCE(sum(movement_base_unit_quantity), 0)
    FROM ready_handoff
    WHERE inventory_row_type = 'store_team_return_movement'
      AND source_holder_uid IS NOT NULL
      AND movement_base_unit_quantity IS NOT NULL
    UNION ALL
    SELECT
        'target_receipt_by_team',
        count(*)::bigint,
        COALESCE(sum(movement_base_unit_quantity), 0)
    FROM ready_handoff
    WHERE inventory_row_type = 'target_holder_receipt_movement'
      AND submitting_team_uid IS NOT NULL
      AND movement_base_unit_quantity IS NOT NULL
    UNION ALL
    SELECT
        'issued_from_store',
        count(*)::bigint,
        COALESCE(sum(movement_base_unit_quantity), 0)
    FROM ready_handoff
    WHERE inventory_row_type = 'store_team_issue_movement'
      AND source_holder_uid IS NOT NULL
      AND movement_base_unit_quantity IS NOT NULL
    UNION ALL
    SELECT
        'returned_to_store',
        count(*)::bigint,
        COALESCE(sum(movement_base_unit_quantity), 0)
    FROM ready_handoff
    WHERE inventory_row_type = 'store_team_return_movement'
      AND destination_holder_uid IS NOT NULL
      AND movement_base_unit_quantity IS NOT NULL
    UNION ALL
    SELECT
        'store_selected_snapshot',
        count(*)::bigint,
        COALESCE(sum(selected_snapshot_base_unit_quantity), 0)
    FROM supply_work.supply_amdd_stocktake_snapshot_selection
    WHERE stocktake_holder_role = 'store_point'
),
output_components AS (
    SELECT
        'target_receipt_to_target'::text AS component_name,
        COALESCE(sum(target_receipt_row_count), 0)::bigint AS output_rows,
        COALESCE(sum(target_receipt_quantity), 0)::numeric AS output_quantity
    FROM supply_work.supply_amdd_reconciliation_accountability_candidate
    WHERE reconciliation_lane = 'target_holder_balance_comparison'
    UNION ALL
    SELECT
        'damaged_expired_removal',
        COALESCE(sum(damaged_expired_removal_row_count), 0)::bigint,
        COALESCE(sum(damaged_expired_removed_quantity), 0)
    FROM supply_work.supply_amdd_reconciliation_accountability_candidate
    WHERE reconciliation_lane = 'target_holder_balance_comparison'
    UNION ALL
    SELECT
        'target_selected_snapshot',
        (count(*) FILTER (
            WHERE selected_stocktake_snapshot_key IS NOT NULL
        ))::bigint,
        COALESCE(sum(selected_target_snapshot_quantity), 0)
    FROM supply_work.supply_amdd_reconciliation_accountability_candidate
    WHERE reconciliation_lane = 'target_holder_balance_comparison'
    UNION ALL
    SELECT
        'issued_to_team',
        COALESCE(sum(issued_to_team_row_count), 0)::bigint,
        COALESCE(sum(issued_to_team_quantity), 0)
    FROM supply_work.supply_amdd_reconciliation_accountability_candidate
    WHERE reconciliation_lane = 'distribution_team_accountability_comparison'
    UNION ALL
    SELECT
        'returned_from_team',
        COALESCE(sum(returned_from_team_row_count), 0)::bigint,
        COALESCE(sum(returned_from_team_quantity), 0)
    FROM supply_work.supply_amdd_reconciliation_accountability_candidate
    WHERE reconciliation_lane = 'distribution_team_accountability_comparison'
    UNION ALL
    SELECT
        'target_receipt_by_team',
        COALESCE(sum(target_receipt_submitted_by_team_row_count), 0)::bigint,
        COALESCE(sum(target_receipt_submitted_by_team_quantity), 0)
    FROM supply_work.supply_amdd_reconciliation_accountability_candidate
    WHERE reconciliation_lane = 'distribution_team_accountability_comparison'
    UNION ALL
    SELECT
        'issued_from_store',
        COALESCE(sum(issued_from_store_row_count), 0)::bigint,
        COALESCE(sum(issued_from_store_quantity), 0)
    FROM supply_work.supply_amdd_reconciliation_accountability_candidate
    WHERE reconciliation_lane = 'store_point_component_status'
    UNION ALL
    SELECT
        'returned_to_store',
        COALESCE(sum(returned_to_store_row_count), 0)::bigint,
        COALESCE(sum(returned_to_store_quantity), 0)
    FROM supply_work.supply_amdd_reconciliation_accountability_candidate
    WHERE reconciliation_lane = 'store_point_component_status'
    UNION ALL
    SELECT
        'store_selected_snapshot',
        (count(*) FILTER (
            WHERE selected_stocktake_snapshot_key IS NOT NULL
        ))::bigint,
        COALESCE(sum(selected_store_snapshot_quantity), 0)
    FROM supply_work.supply_amdd_reconciliation_accountability_candidate
    WHERE reconciliation_lane = 'store_point_component_status'
),
mismatch AS (
    SELECT count(*) AS rows
    FROM source_components s
    JOIN output_components o USING (component_name)
    WHERE s.source_rows <> o.output_rows
       OR s.source_quantity <> o.output_quantity
)
INSERT INTO supply_amdd_reconciliation_accountability_check_findings
SELECT
    'error',
    'component_conservation_mismatch',
    rows,
    'Task35 component row counts and quantities must conserve accepted input components.'
FROM mismatch
WHERE rows > 0;

WITH formula_mismatch AS (
    SELECT count(*) AS rows
    FROM supply_work.supply_amdd_reconciliation_accountability_candidate
    WHERE (
        reconciliation_lane = 'target_holder_balance_comparison'
        AND target_receipt_row_count > 0
        AND target_net_effect_quantity IS DISTINCT FROM
            target_receipt_quantity - COALESCE(damaged_expired_removed_quantity, 0)
    )
       OR (
        reconciliation_lane = 'target_holder_balance_comparison'
        AND target_receipt_row_count > 0
        AND selected_stocktake_snapshot_key IS NOT NULL
        AND target_balance_difference_quantity IS DISTINCT FROM
            target_receipt_quantity
            - COALESCE(damaged_expired_removed_quantity, 0)
            - selected_target_snapshot_quantity
    )
       OR (
        reconciliation_lane = 'distribution_team_accountability_comparison'
        AND issued_to_team_row_count > 0
        AND target_receipt_submitted_by_team_row_count > 0
        AND team_accountability_difference_quantity IS DISTINCT FROM
            issued_to_team_quantity
            - COALESCE(returned_from_team_quantity, 0)
            - target_receipt_submitted_by_team_quantity
    )
       OR (
        reconciliation_lane = 'store_point_component_status'
        AND (issued_from_store_row_count > 0 OR returned_to_store_row_count > 0)
        AND store_net_team_outflow_quantity IS DISTINCT FROM
            COALESCE(issued_from_store_quantity, 0)
            - COALESCE(returned_to_store_quantity, 0)
    )
)
INSERT INTO supply_amdd_reconciliation_accountability_check_findings
SELECT
    'error',
    'accepted_arithmetic_mismatch',
    rows,
    'Task35 comparison quantities must match the accepted arithmetic.'
FROM formula_mismatch
WHERE rows > 0;

WITH invalid_source_keys AS (
    SELECT count(*) AS rows
    FROM supply_work.supply_amdd_reconciliation_accountability_candidate a
    CROSS JOIN LATERAL unnest(a.source_handoff_keys) AS key(source_key)
    JOIN supply_work.supply_amdd_inventory_accountability_handoff h
        ON h.inventory_accountability_handoff_key = key.source_key
    WHERE h.source_row_grain <> 'detail'
       OR NOT h.inventory_effect_ready_flag
       OR h.inventory_effect_status NOT IN ('ready', 'ready_with_warning')
)
INSERT INTO supply_amdd_reconciliation_accountability_check_findings
SELECT
    'error',
    'non_ready_or_status_only_source_key_used',
    rows,
    'Task35 source handoff keys must point only to ready accepted calculation components.'
FROM invalid_source_keys
WHERE rows > 0;

WITH missing_snapshot_source AS (
    SELECT count(*) AS rows
    FROM supply_work.supply_amdd_reconciliation_accountability_candidate a
    LEFT JOIN supply_work.supply_amdd_stocktake_snapshot_selection s
        ON s.stocktake_snapshot_selection_key =
            a.selected_stocktake_snapshot_key
    WHERE a.selected_stocktake_snapshot_key IS NOT NULL
      AND s.stocktake_snapshot_selection_key IS NULL
)
INSERT INTO supply_amdd_reconciliation_accountability_check_findings
SELECT
    'error',
    'selected_snapshot_key_not_from_task34',
    rows,
    'Task35 selected snapshot keys must come from the Task34 selected snapshot surface.'
FROM missing_snapshot_source
WHERE rows > 0;

WITH warning_not_visible AS (
    SELECT count(*) AS rows
    FROM supply_work.supply_amdd_reconciliation_accountability_candidate
    WHERE (
        selected_stocktake_snapshot_status = 'selected_with_warning'
        AND NOT ('selected_snapshot_with_warning' = ANY(component_warning_reasons))
    )
       OR (
        component_warning_row_count > 0
        AND NOT ('ready_with_warning_component_rows' = ANY(component_warning_reasons))
    )
)
INSERT INTO supply_amdd_reconciliation_accountability_check_findings
SELECT
    'error',
    'warning_conditions_not_visible',
    rows,
    'Task35 warning-bearing components and selected snapshots must stay visible.'
FROM warning_not_visible
WHERE rows > 0;

WITH store_status_issue AS (
    SELECT count(*) AS rows
    FROM supply_work.supply_amdd_reconciliation_accountability_candidate
    WHERE reconciliation_lane = 'store_point_component_status'
      AND component_status <> 'component_only'
)
INSERT INTO supply_amdd_reconciliation_accountability_check_findings
SELECT
    'error',
    'store_point_final_closeout_not_parked',
    rows,
    'Store-point Task35 rows must remain component_only until opening/inbound/transfer components are accepted.'
FROM store_status_issue
WHERE rows > 0;

WITH routine_column AS (
    SELECT count(*) AS rows
    FROM information_schema.columns
    WHERE table_schema = 'supply_work'
      AND table_name = 'supply_amdd_reconciliation_accountability_candidate'
      AND column_name ILIKE 'routine%'
)
INSERT INTO supply_amdd_reconciliation_accountability_check_findings
SELECT
    'error',
    'routine_interface_leaked_into_task35',
    rows,
    'Task35 must not add routine-interface columns or perform routine adjustment.'
FROM routine_column
WHERE rows > 0;

WITH issue_counts AS (
    SELECT
        'review'::text AS severity,
        'product_issue_rows_outside_calculation'::text AS check_name,
        count(*) AS issue_count,
        'Product issue rows remain visible in the handoff and outside Task35 calculations.'
            AS details
    FROM supply_work.supply_amdd_inventory_accountability_handoff
    WHERE inventory_effect_status = 'product_issue'
    HAVING count(*) > 0
    UNION ALL
    SELECT
        'review',
        'reference_issue_rows_outside_calculation',
        count(*),
        'Reference issue rows remain visible in the handoff and outside Task35 calculations.'
    FROM supply_work.supply_amdd_inventory_accountability_handoff
    WHERE inventory_effect_status = 'reference_issue'
    HAVING count(*) > 0
    UNION ALL
    SELECT
        'review',
        'status_only_no_detail_rows_outside_calculation',
        count(*),
        'No-detail submissions remain status-only and outside Task35 calculations.'
    FROM supply_work.supply_amdd_inventory_accountability_handoff
    WHERE inventory_effect_status = 'status_only_no_detail'
    HAVING count(*) > 0
    UNION ALL
    SELECT
        'review',
        'candidate_rows_with_warnings',
        count(*),
        'Task35 candidate rows with component or selected-snapshot warnings remain calculation-visible.'
    FROM supply_work.supply_amdd_reconciliation_accountability_candidate
    WHERE cardinality(component_warning_reasons) > 0
    HAVING count(*) > 0
)
INSERT INTO supply_amdd_reconciliation_accountability_check_findings
SELECT *
FROM issue_counts;

SELECT
    severity,
    check_name,
    issue_count,
    details
FROM supply_amdd_reconciliation_accountability_check_findings
ORDER BY
    CASE severity WHEN 'error' THEN 1 WHEN 'review' THEN 2 ELSE 3 END,
    check_name;

DO $$
BEGIN
    IF EXISTS (
        SELECT 1
        FROM supply_amdd_reconciliation_accountability_check_findings
        WHERE severity = 'error'
    ) THEN
        RAISE EXCEPTION 'AMDD reconciliation/accountability candidate check failed';
    END IF;
END $$;
