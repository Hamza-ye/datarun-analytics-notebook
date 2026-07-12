-- Check the AMDD/routine boundary reporting projection, source trace, and
-- issue queue.

\pset null 'NULL'
\pset pager off

\echo '1) Reporting projection summary'
SELECT
    boundary_model_status,
    routine_negative_boundary_status,
    stock_risk_status,
    amdd_match_status,
    count(*) AS rows,
    count(DISTINCT stock_org_unit_uid) AS holders,
    count(DISTINCT product_key) AS products,
    sum(boundary_available_base_unit_quantity)
        AS boundary_available_base_unit_quantity,
    sum(boundary_adjusted_apparent_consumption_base_unit_quantity)
        AS boundary_adjusted_apparent_consumption_base_unit_quantity,
    sum(unexplained_current_above_boundary_quantity)
        AS unexplained_current_above_boundary_quantity
FROM supply_work.supply_amdd_routine_boundary_reporting_projection
GROUP BY
    boundary_model_status,
    routine_negative_boundary_status,
    stock_risk_status,
    amdd_match_status
ORDER BY
    boundary_model_status,
    routine_negative_boundary_status,
    stock_risk_status,
    amdd_match_status;

\echo '2) Issue queue summary'
SELECT
    issue_class,
    issue_severity,
    issue_workflow_status,
    suggested_investigation_lane,
    count(*) AS issue_rows,
    count(DISTINCT stock_org_unit_uid) AS holders,
    count(DISTINCT product_key) AS products
FROM supply_work.supply_amdd_routine_boundary_issue_queue
GROUP BY
    issue_class,
    issue_severity,
    issue_workflow_status,
    suggested_investigation_lane
ORDER BY
    issue_severity,
    issue_class,
    suggested_investigation_lane;

\echo '3) Source trace summary'
SELECT
    source_role,
    source_handoff_surface,
    count(*) AS trace_rows,
    count(DISTINCT reporting_projection_key) AS reporting_rows,
    count(DISTINCT source_handoff_key) AS source_handoff_keys,
    sum(source_quantity) AS source_quantity
FROM supply_work.supply_amdd_routine_boundary_source_trace
GROUP BY
    source_role,
    source_handoff_surface
ORDER BY
    source_role,
    source_handoff_surface;

\echo '4) Check findings'
DROP TABLE IF EXISTS pg_temp.supply_amdd_routine_boundary_reporting_findings;
CREATE TEMP TABLE supply_amdd_routine_boundary_reporting_findings (
    severity text NOT NULL,
    check_name text NOT NULL,
    issue_count bigint NOT NULL,
    details text NOT NULL
);

WITH grain AS (
    SELECT
        count(*) AS rows,
        count(DISTINCT reporting_projection_key) AS distinct_keys,
        count(DISTINCT (
            activity_uid,
            stock_org_unit_uid,
            target_hf_code,
            product_key,
            base_unit_key,
            previous_business_month,
            business_month
        )) AS distinct_grain
    FROM supply_work.supply_amdd_routine_boundary_reporting_projection
)
INSERT INTO supply_amdd_routine_boundary_reporting_findings
SELECT
    'error',
    'duplicate_projection_key_or_grain',
    rows - LEAST(distinct_keys, distinct_grain),
    'Task37 projection key and reporting grain must be unique.'
FROM grain
WHERE rows <> distinct_keys
   OR rows <> distinct_grain;

WITH expected AS (
    SELECT count(*) AS rows
    FROM supply_work.supply_amdd_routine_campaign_boundary_interface
),
actual AS (
    SELECT count(*) AS rows
    FROM supply_work.supply_amdd_routine_boundary_reporting_projection
)
INSERT INTO supply_amdd_routine_boundary_reporting_findings
SELECT
    'error',
    'task36_row_count_not_conserved',
    abs(expected.rows - actual.rows),
    'Task37 projection must preserve one row per Task36 interface row.'
FROM expected
CROSS JOIN actual
WHERE expected.rows <> actual.rows;

WITH copied_mismatch AS (
    SELECT count(*) AS rows
    FROM supply_work.supply_amdd_routine_boundary_reporting_projection p
    JOIN supply_work.supply_amdd_routine_campaign_boundary_interface i
        ON i.amdd_routine_campaign_boundary_interface_key =
            p.amdd_routine_campaign_boundary_interface_key
    WHERE p.activity_uid IS DISTINCT FROM i.activity_uid
       OR p.stock_org_unit_uid IS DISTINCT FROM i.stock_org_unit_uid
       OR p.target_hf_code IS DISTINCT FROM i.target_hf_code
       OR p.product_key IS DISTINCT FROM i.product_key
       OR p.base_unit_key IS DISTINCT FROM i.base_unit_key
       OR p.previous_business_month IS DISTINCT FROM i.previous_business_month
       OR p.business_month IS DISTINCT FROM i.business_month
       OR p.routine_inferred_consumption_base_unit_quantity IS DISTINCT FROM
            i.routine_inferred_consumption_base_unit_quantity
       OR p.current_snapshot_base_unit_quantity IS DISTINCT FROM
            i.current_snapshot_base_unit_quantity
       OR p.routine_receipt_window_base_unit_quantity IS DISTINCT FROM
            i.routine_receipt_window_base_unit_quantity
       OR p.amdd_campaign_boundary_available_quantity IS DISTINCT FROM
            i.amdd_campaign_boundary_available_quantity
       OR p.amdd_damaged_expired_removed_quantity IS DISTINCT FROM
            i.amdd_damaged_expired_removed_quantity
       OR p.amdd_match_status IS DISTINCT FROM i.amdd_match_status
       OR p.negative_coverage_band IS DISTINCT FROM i.negative_coverage_band
)
INSERT INTO supply_amdd_routine_boundary_reporting_findings
SELECT
    'error',
    'task36_values_mutated',
    rows,
    'Task37 projection must copy Task36 values unchanged before adding reporting calculations.'
FROM copied_mismatch
WHERE rows > 0;

WITH formula_mismatch AS (
    SELECT count(*) AS rows
    FROM supply_work.supply_amdd_routine_boundary_reporting_projection
    WHERE (
        amdd_match_status = 'holder_product_match'
        AND boundary_available_base_unit_quantity IS DISTINCT FROM
            COALESCE(amdd_campaign_boundary_available_quantity, 0)
            + COALESCE(routine_receipt_window_base_unit_quantity, 0)
    )
       OR (
        amdd_match_status <> 'holder_product_match'
        AND boundary_available_base_unit_quantity IS NOT NULL
    )
       OR (
        boundary_available_base_unit_quantity IS NOT NULL
        AND boundary_adjusted_apparent_consumption_base_unit_quantity
            IS DISTINCT FROM
            boundary_available_base_unit_quantity
            - current_snapshot_base_unit_quantity
    )
       OR (
        unexplained_current_above_boundary_quantity IS DISTINCT FROM
        CASE
            WHEN boundary_available_base_unit_quantity IS NOT NULL
             AND current_snapshot_base_unit_quantity >
                    boundary_available_base_unit_quantity
                THEN current_snapshot_base_unit_quantity
                   - boundary_available_base_unit_quantity
            ELSE 0::numeric
        END
    )
)
INSERT INTO supply_amdd_routine_boundary_reporting_findings
SELECT
    'error',
    'boundary_reporting_formula_mismatch',
    rows,
    'Task37 boundary reporting formulas must match the contract.'
FROM formula_mismatch
WHERE rows > 0;

WITH status_mismatch AS (
    SELECT count(*) AS rows
    FROM supply_work.supply_amdd_routine_boundary_reporting_projection
    WHERE reporting_issue_classes IS NULL
       OR recommended_investigation_lanes IS NULL
       OR boundary_model_status IS NULL
       OR routine_negative_boundary_status IS NULL
       OR stock_risk_status IS NULL
       OR zero_stock_candidate_flag IS DISTINCT FROM
            (current_snapshot_base_unit_quantity <= 0)
       OR near_stockout_one_period_candidate_flag IS DISTINCT FROM COALESCE((
            current_snapshot_base_unit_quantity > 0
            AND boundary_adjusted_apparent_consumption_base_unit_quantity > 0
            AND current_snapshot_base_unit_quantity <=
                boundary_adjusted_apparent_consumption_base_unit_quantity
       ), false)
)
INSERT INTO supply_amdd_routine_boundary_reporting_findings
SELECT
    'error',
    'projection_status_or_flag_mismatch',
    rows,
    'Task37 status arrays and stock-risk flags must be populated and deterministic.'
FROM status_mismatch
WHERE rows > 0;

WITH invalid_trace_projection AS (
    SELECT count(*) AS rows
    FROM supply_work.supply_amdd_routine_boundary_source_trace t
    LEFT JOIN supply_work.supply_amdd_routine_boundary_reporting_projection p
        ON p.reporting_projection_key = t.reporting_projection_key
    WHERE p.reporting_projection_key IS NULL
)
INSERT INTO supply_amdd_routine_boundary_reporting_findings
SELECT
    'error',
    'trace_projection_key_missing',
    rows,
    'Every source trace row must point to a reporting projection row.'
FROM invalid_trace_projection
WHERE rows > 0;

WITH invalid_routine_trace AS (
    SELECT count(*) AS rows
    FROM supply_work.supply_amdd_routine_boundary_source_trace t
    LEFT JOIN supply_work.supply_routine_inventory_movement_handoff h
        ON h.inventory_movement_handoff_key = t.source_handoff_key
    WHERE t.source_handoff_surface =
            'supply_work.supply_routine_inventory_movement_handoff'
      AND h.inventory_movement_handoff_key IS NULL
),
invalid_amdd_trace AS (
    SELECT count(*) AS rows
    FROM supply_work.supply_amdd_routine_boundary_source_trace t
    LEFT JOIN supply_work.supply_amdd_inventory_accountability_handoff h
        ON h.inventory_accountability_handoff_key = t.source_handoff_key
    WHERE t.source_handoff_surface =
            'supply_work.supply_amdd_inventory_accountability_handoff'
      AND h.inventory_accountability_handoff_key IS NULL
)
INSERT INTO supply_amdd_routine_boundary_reporting_findings
SELECT
    'error',
    'trace_source_handoff_key_missing',
    invalid_routine_trace.rows + invalid_amdd_trace.rows,
    'Every trace row must point to a valid routine or AMDD handoff row.'
FROM invalid_routine_trace
CROSS JOIN invalid_amdd_trace
WHERE invalid_routine_trace.rows + invalid_amdd_trace.rows > 0;

WITH expected AS (
    SELECT
        count(*) FILTER (WHERE previous_stocktake_handoff_key IS NOT NULL)
            AS routine_previous_stocktake,
        count(*) FILTER (WHERE current_stocktake_handoff_key IS NOT NULL)
            AS routine_current_stocktake,
        COALESCE(sum(cardinality(
            COALESCE(routine_receipt_handoff_keys, ARRAY[]::text[])
        )), 0) AS routine_receipt_window,
        COALESCE(sum(cardinality(
            COALESCE(amdd_target_receipt_handoff_keys, ARRAY[]::text[])
        )), 0) AS amdd_target_receipt,
        COALESCE(sum(cardinality(
            COALESCE(amdd_selected_snapshot_source_handoff_keys,
                ARRAY[]::text[])
        )), 0) AS amdd_on_arrival_stocktake,
        COALESCE(sum(cardinality(
            COALESCE(amdd_damaged_expired_removal_handoff_keys,
                ARRAY[]::text[])
        )), 0) AS amdd_damaged_expired_side_evidence
    FROM supply_work.supply_amdd_routine_boundary_reporting_projection
),
actual AS (
    SELECT
        count(*) FILTER (WHERE source_role = 'routine_previous_stocktake')
            AS routine_previous_stocktake,
        count(*) FILTER (WHERE source_role = 'routine_current_stocktake')
            AS routine_current_stocktake,
        count(*) FILTER (WHERE source_role = 'routine_receipt_window')
            AS routine_receipt_window,
        count(*) FILTER (WHERE source_role = 'amdd_target_receipt')
            AS amdd_target_receipt,
        count(*) FILTER (WHERE source_role = 'amdd_on_arrival_stocktake')
            AS amdd_on_arrival_stocktake,
        count(*) FILTER (
            WHERE source_role = 'amdd_damaged_expired_side_evidence'
        ) AS amdd_damaged_expired_side_evidence
    FROM supply_work.supply_amdd_routine_boundary_source_trace
),
diff AS (
    SELECT
        abs(expected.routine_previous_stocktake
            - actual.routine_previous_stocktake)
      + abs(expected.routine_current_stocktake
            - actual.routine_current_stocktake)
      + abs(expected.routine_receipt_window
            - actual.routine_receipt_window)
      + abs(expected.amdd_target_receipt
            - actual.amdd_target_receipt)
      + abs(expected.amdd_on_arrival_stocktake
            - actual.amdd_on_arrival_stocktake)
      + abs(expected.amdd_damaged_expired_side_evidence
            - actual.amdd_damaged_expired_side_evidence) AS rows
    FROM expected
    CROSS JOIN actual
)
INSERT INTO supply_amdd_routine_boundary_reporting_findings
SELECT
    'error',
    'trace_role_counts_not_conserved',
    rows,
    'Source trace row counts must match source keys carried by the projection.'
FROM diff
WHERE rows > 0;

WITH expected AS (
    SELECT COALESCE(sum(cardinality(reporting_issue_classes)), 0) AS rows
    FROM supply_work.supply_amdd_routine_boundary_reporting_projection
),
actual AS (
    SELECT count(*) AS rows
    FROM supply_work.supply_amdd_routine_boundary_issue_queue
)
INSERT INTO supply_amdd_routine_boundary_reporting_findings
SELECT
    'error',
    'issue_queue_count_not_conserved',
    abs(expected.rows - actual.rows),
    'Issue queue must contain one row per reporting issue class.'
FROM expected
CROSS JOIN actual
WHERE expected.rows <> actual.rows;

WITH invalid_issue_projection AS (
    SELECT count(*) AS rows
    FROM supply_work.supply_amdd_routine_boundary_issue_queue q
    LEFT JOIN supply_work.supply_amdd_routine_boundary_reporting_projection p
        ON p.reporting_projection_key = q.reporting_projection_key
    WHERE p.reporting_projection_key IS NULL
)
INSERT INTO supply_amdd_routine_boundary_reporting_findings
SELECT
    'error',
    'issue_queue_projection_key_missing',
    rows,
    'Every issue queue row must point to a reporting projection row.'
FROM invalid_issue_projection
WHERE rows > 0;

WITH damaged_projection AS (
    SELECT count(*) AS rows
    FROM supply_work.supply_amdd_routine_boundary_reporting_projection
    WHERE COALESCE(amdd_damaged_expired_removed_quantity, 0) > 0
),
damaged_trace AS (
    SELECT count(DISTINCT reporting_projection_key) AS rows
    FROM supply_work.supply_amdd_routine_boundary_source_trace
    WHERE source_role = 'amdd_damaged_expired_side_evidence'
),
damaged_issue AS (
    SELECT count(DISTINCT reporting_projection_key) AS rows
    FROM supply_work.supply_amdd_routine_boundary_issue_queue
    WHERE issue_class = 'damaged_expired_side_evidence_present'
)
INSERT INTO supply_amdd_routine_boundary_reporting_findings
SELECT
    'error',
    'damaged_expired_visibility_missing',
    abs(damaged_projection.rows - damaged_issue.rows),
    'Damaged/expired side evidence must remain visible in source trace and issue context.'
FROM damaged_projection
CROSS JOIN damaged_trace
CROSS JOIN damaged_issue
WHERE damaged_projection.rows <> damaged_issue.rows
   OR (damaged_projection.rows > 0 AND damaged_trace.rows = 0);

WITH review_counts AS (
    SELECT
        'review'::text AS severity,
        'projection_rows_with_open_analytics_issues'::text AS check_name,
        count(DISTINCT reporting_projection_key) AS issue_count,
        'Projection rows with actionable issue-queue entries remain visible.'
            AS details
    FROM supply_work.supply_amdd_routine_boundary_issue_queue
    WHERE issue_workflow_status = 'open_analytics_issue'
    HAVING count(DISTINCT reporting_projection_key) > 0
    UNION ALL
    SELECT
        'review',
        'projection_rows_with_context_only_entries',
        count(DISTINCT reporting_projection_key),
        'Projection rows with context-only issue entries remain visible.'
    FROM supply_work.supply_amdd_routine_boundary_issue_queue
    WHERE issue_workflow_status = 'context_visible'
    HAVING count(DISTINCT reporting_projection_key) > 0
    UNION ALL
    SELECT
        'review',
        'trace_rows_available',
        count(*),
        'Source trace rows are available for BI drilldown.'
    FROM supply_work.supply_amdd_routine_boundary_source_trace
    HAVING count(*) > 0
)
INSERT INTO supply_amdd_routine_boundary_reporting_findings
SELECT *
FROM review_counts;

SELECT
    severity,
    check_name,
    issue_count,
    details
FROM supply_amdd_routine_boundary_reporting_findings
ORDER BY
    CASE severity WHEN 'error' THEN 1 WHEN 'review' THEN 2 ELSE 3 END,
    check_name;

DO $$
BEGIN
    IF EXISTS (
        SELECT 1
        FROM supply_amdd_routine_boundary_reporting_findings
        WHERE severity = 'error'
    ) THEN
        RAISE EXCEPTION 'AMDD routine boundary reporting projection check failed';
    END IF;
END $$;
