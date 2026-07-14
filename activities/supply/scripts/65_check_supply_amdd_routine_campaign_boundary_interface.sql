-- Check the AMDD/routine campaign-boundary interface.

\pset null 'NULL'
\pset pager off

\echo '1) Interface summary by period relation, match, and sign'
SELECT
    campaign_period_relation,
    amdd_match_status,
    routine_inference_sign_class,
    count(*) AS interface_rows,
    count(DISTINCT stock_org_unit_uid) AS holders,
    count(DISTINCT product_key) AS products,
    sum(routine_inferred_consumption_base_unit_quantity)
        AS routine_inferred_consumption_quantity,
    sum(abs(routine_inferred_consumption_base_unit_quantity))
        FILTER (WHERE routine_negative_inference_flag)
        AS routine_negative_magnitude_quantity,
    sum(amdd_target_receipt_quantity) AS amdd_target_receipt_quantity,
    sum(amdd_campaign_boundary_available_quantity)
        AS amdd_campaign_boundary_available_quantity,
    sum(amdd_damaged_expired_removed_quantity)
        AS amdd_damaged_expired_removed_quantity
FROM supply_work.supply_amdd_routine_campaign_boundary_interface
GROUP BY
    campaign_period_relation,
    amdd_match_status,
    routine_inference_sign_class
ORDER BY
    campaign_period_relation,
    amdd_match_status,
    routine_inference_sign_class;

\echo '2) Negative coverage bands for matched rows'
SELECT
    campaign_period_relation,
    negative_coverage_band,
    count(*) AS rows,
    count(DISTINCT stock_org_unit_uid) AS holders,
    count(DISTINCT product_key) AS products,
    sum(abs(routine_inferred_consumption_base_unit_quantity))
        FILTER (WHERE routine_negative_inference_flag)
        AS routine_negative_magnitude_quantity,
    sum(amdd_target_receipt_quantity) AS amdd_target_receipt_quantity,
    sum(amdd_selected_on_arrival_quantity)
        AS amdd_selected_on_arrival_quantity,
    sum(amdd_campaign_boundary_available_quantity)
        AS amdd_campaign_boundary_available_quantity
FROM supply_work.supply_amdd_routine_campaign_boundary_interface
WHERE routine_negative_inference_flag
GROUP BY
    campaign_period_relation,
    negative_coverage_band
ORDER BY
    campaign_period_relation,
    negative_coverage_band;

\echo '3) Damaged/expired side evidence retained'
SELECT
    campaign_period_relation,
    amdd_match_status,
    count(*) FILTER (
        WHERE COALESCE(amdd_damaged_expired_removed_quantity, 0) > 0
    ) AS rows_with_damaged_expired_evidence,
    sum(amdd_damaged_expired_removed_quantity)
        AS amdd_damaged_expired_removed_quantity
FROM supply_work.supply_amdd_routine_campaign_boundary_interface
GROUP BY
    campaign_period_relation,
    amdd_match_status
ORDER BY
    campaign_period_relation,
    amdd_match_status;

\echo '4) Routine receipt scarcity remains visible'
SELECT
    business_month,
    routine_receipt_window_status,
    count(*) AS rows,
    count(DISTINCT stock_org_unit_uid) AS holders,
    sum(routine_receipt_window_base_unit_quantity)
        AS routine_receipt_window_base_unit_quantity
FROM supply_work.supply_amdd_routine_campaign_boundary_interface
GROUP BY
    business_month,
    routine_receipt_window_status
ORDER BY
    business_month,
    routine_receipt_window_status;

\echo '5) Check findings'
DROP TABLE IF EXISTS pg_temp.supply_amdd_routine_campaign_boundary_check_findings;
CREATE TEMP TABLE supply_amdd_routine_campaign_boundary_check_findings (
    severity text NOT NULL,
    check_name text NOT NULL,
    issue_count bigint NOT NULL,
    details text NOT NULL
);

WITH grain AS (
    SELECT
        count(*) AS rows,
        count(DISTINCT amdd_routine_campaign_boundary_interface_key)
            AS distinct_keys,
        count(DISTINCT (
            activity_uid,
            stock_org_unit_uid,
            target_hf_code,
            product_key,
            base_unit_key,
            previous_business_month,
            business_month
        )) AS distinct_grain
    FROM supply_work.supply_amdd_routine_campaign_boundary_interface
)
INSERT INTO supply_amdd_routine_campaign_boundary_check_findings
SELECT
    'error',
    'duplicate_interface_key_or_grain',
    rows - LEAST(distinct_keys, distinct_grain),
    'Task36 output key and activity/holder/product/month grain must be unique.'
FROM grain
WHERE rows <> distinct_keys
   OR rows <> distinct_grain;

WITH amdd_window AS (
    SELECT
        activity_uid,
        date_trunc('month', min(planned_start_date))::date AS campaign_month
    FROM supply_work.supply_amdd_stocktake_snapshot_selection
    GROUP BY activity_uid
),
expected AS (
    SELECT count(*) AS rows
    FROM supply_work.supply_routine_inventory_period_inference r
    JOIN amdd_window w
        ON r.business_month >= w.campaign_month
),
actual AS (
    SELECT count(*) AS rows
    FROM supply_work.supply_amdd_routine_campaign_boundary_interface
)
INSERT INTO supply_amdd_routine_campaign_boundary_check_findings
SELECT
    'error',
    'routine_inference_row_count_not_conserved',
    abs(expected.rows - actual.rows),
    'Task36 must keep all scoped routine inference rows for each accepted AMDD activity.'
FROM expected
CROSS JOIN actual
WHERE expected.rows <> actual.rows;

WITH invalid_source AS (
    SELECT count(*) AS rows
    FROM supply_work.supply_amdd_routine_campaign_boundary_interface o
    LEFT JOIN supply_work.supply_routine_inventory_period_inference r
        ON r.inventory_period_inference_key =
            o.routine_inventory_period_inference_key
    WHERE r.inventory_period_inference_key IS NULL
)
INSERT INTO supply_amdd_routine_campaign_boundary_check_findings
SELECT
    'error',
    'routine_inference_source_key_missing',
    rows,
    'Each Task36 row must point back to a routine inference source row.'
FROM invalid_source
WHERE rows > 0;

WITH routine_mismatch AS (
    SELECT count(*) AS rows
    FROM supply_work.supply_amdd_routine_campaign_boundary_interface o
    JOIN supply_work.supply_routine_inventory_period_inference r
        ON r.inventory_period_inference_key =
            o.routine_inventory_period_inference_key
    WHERE o.target_hf_code IS DISTINCT FROM r.target_hf_code
       OR o.target_hf_name IS DISTINCT FROM r.target_hf_name
       OR o.stock_org_unit_uid IS DISTINCT FROM r.stock_org_unit_uid
       OR o.stock_org_unit_code IS DISTINCT FROM r.stock_org_unit_code
       OR o.stock_org_unit_name IS DISTINCT FROM r.stock_org_unit_name
       OR o.product_key IS DISTINCT FROM r.product_key
       OR o.product_family IS DISTINCT FROM r.product_family
       OR o.base_unit_key IS DISTINCT FROM r.base_unit_key
       OR o.previous_business_month IS DISTINCT FROM r.previous_business_month
       OR o.business_month IS DISTINCT FROM r.business_month
       OR o.period_state IS DISTINCT FROM r.period_state
       OR o.previous_snapshot_base_unit_quantity IS DISTINCT FROM
            r.previous_snapshot_base_unit_quantity
       OR o.routine_receipt_window_base_unit_quantity IS DISTINCT FROM
            r.receipt_window_base_unit_quantity
       OR o.current_snapshot_base_unit_quantity IS DISTINCT FROM
            r.current_snapshot_base_unit_quantity
       OR o.routine_inferred_consumption_base_unit_quantity IS DISTINCT FROM
            r.inferred_consumption_base_unit_quantity
       OR o.routine_receipt_handoff_row_count IS DISTINCT FROM
            r.receipt_handoff_row_count
       OR o.routine_receipt_window_status IS DISTINCT FROM
            r.receipt_window_status
       OR o.routine_negative_inference_flag IS DISTINCT FROM
            r.negative_inference_flag
       OR o.previous_stocktake_handoff_status IS DISTINCT FROM
            r.previous_stocktake_handoff_status
       OR o.current_stocktake_handoff_status IS DISTINCT FROM
            r.current_stocktake_handoff_status
       OR o.routine_receipt_warning_row_count IS DISTINCT FROM
            r.receipt_warning_row_count
       OR o.routine_inference_status IS DISTINCT FROM r.inference_status
       OR o.previous_stocktake_handoff_key IS DISTINCT FROM
            r.previous_stocktake_handoff_key
       OR o.current_stocktake_handoff_key IS DISTINCT FROM
            r.current_stocktake_handoff_key
       OR o.routine_receipt_handoff_keys IS DISTINCT FROM r.receipt_handoff_keys
)
INSERT INTO supply_amdd_routine_campaign_boundary_check_findings
SELECT
    'error',
    'routine_values_mutated',
    rows,
    'Task36 must copy routine inference values unchanged.'
FROM routine_mismatch
WHERE rows > 0;

WITH sign_mismatch AS (
    SELECT count(*) AS rows
    FROM supply_work.supply_amdd_routine_campaign_boundary_interface
    WHERE routine_negative_inference_flag IS DISTINCT FROM
        (routine_inferred_consumption_base_unit_quantity < 0)
       OR routine_inference_sign_class IS DISTINCT FROM CASE
            WHEN routine_inferred_consumption_base_unit_quantity < 0
                THEN 'negative'
            WHEN routine_inferred_consumption_base_unit_quantity = 0
                THEN 'zero'
            ELSE 'positive'
        END
)
INSERT INTO supply_amdd_routine_campaign_boundary_check_findings
SELECT
    'error',
    'routine_sign_class_mismatch',
    rows,
    'Routine negative flags and sign classes must match copied signed values.'
FROM sign_mismatch
WHERE rows > 0;

WITH period_issue AS (
    SELECT count(*) AS rows
    FROM supply_work.supply_amdd_routine_campaign_boundary_interface
    WHERE campaign_period_relation NOT IN (
        'campaign_month_current_snapshot',
        'post_campaign_month_window',
        'after_campaign_window',
        'pre_campaign_window',
        'crosses_campaign_month'
    )
       OR campaign_period_relation = 'pre_campaign_window'
)
INSERT INTO supply_amdd_routine_campaign_boundary_check_findings
SELECT
    'error',
    'invalid_or_prescoped_period_relation',
    rows,
    'Task36 scoped output must not contain pre-campaign rows and must classify relation values.'
FROM period_issue
WHERE rows > 0;

WITH amdd_mismatch AS (
    SELECT count(*) AS rows
    FROM supply_work.supply_amdd_routine_campaign_boundary_interface o
    JOIN supply_work.supply_amdd_reconciliation_accountability_candidate a
        ON a.amdd_reconciliation_accountability_key =
            o.amdd_reconciliation_accountability_key
    WHERE o.amdd_match_status <> 'holder_product_match'
       OR a.reconciliation_lane <> 'target_holder_visit_stock_context'
       OR o.amdd_reconciliation_lane IS DISTINCT FROM a.reconciliation_lane
       OR o.amdd_accountability_holder_role IS DISTINCT FROM
            a.accountability_holder_role
       OR o.amdd_accountability_holder_type IS DISTINCT FROM
            a.accountability_holder_type
       OR o.amdd_accountability_holder_uid IS DISTINCT FROM
            a.accountability_holder_uid
       OR o.stock_org_unit_uid IS DISTINCT FROM a.accountability_holder_uid
       OR o.product_key IS DISTINCT FROM a.product_key
       OR o.base_unit_key IS DISTINCT FROM a.base_unit_key
       OR o.amdd_target_receipt_quantity IS DISTINCT FROM
            a.target_receipt_quantity
       OR o.amdd_selected_on_arrival_quantity IS DISTINCT FROM
            a.selected_target_on_arrival_snapshot_quantity
       OR o.amdd_campaign_boundary_available_quantity IS DISTINCT FROM
            a.target_visit_available_quantity
       OR o.amdd_damaged_expired_removed_quantity IS DISTINCT FROM
            a.damaged_expired_removed_quantity
       OR o.amdd_component_status IS DISTINCT FROM a.component_status
       OR o.amdd_component_warning_reasons IS DISTINCT FROM
            a.component_warning_reasons
       OR o.amdd_selected_stocktake_snapshot_key IS DISTINCT FROM
            a.selected_stocktake_snapshot_key
       OR o.amdd_selected_stocktake_snapshot_status IS DISTINCT FROM
            a.selected_stocktake_snapshot_status
       OR o.amdd_selected_stocktake_warning_reasons IS DISTINCT FROM
            a.selected_stocktake_warning_reasons
)
INSERT INTO supply_amdd_routine_campaign_boundary_check_findings
SELECT
    'error',
    'amdd_values_not_copied_from_task35',
    rows,
    'Matched Task36 AMDD quantities/statuses must be copied from Task35 target-holder context only.'
FROM amdd_mismatch
WHERE rows > 0;

WITH unmatched_has_quantities AS (
    SELECT count(*) AS rows
    FROM supply_work.supply_amdd_routine_campaign_boundary_interface
    WHERE amdd_match_status <> 'holder_product_match'
      AND (
            amdd_reconciliation_accountability_key IS NOT NULL
         OR amdd_target_receipt_quantity IS NOT NULL
         OR amdd_selected_on_arrival_quantity IS NOT NULL
         OR amdd_campaign_boundary_available_quantity IS NOT NULL
         OR amdd_damaged_expired_removed_quantity IS NOT NULL
      )
)
INSERT INTO supply_amdd_routine_campaign_boundary_check_findings
SELECT
    'error',
    'unmatched_rows_have_amdd_quantities',
    rows,
    'AMDD quantities may appear only on holder/product/base-unit matched rows.'
FROM unmatched_has_quantities
WHERE rows > 0;

WITH forbidden_lane AS (
    SELECT count(*) AS rows
    FROM supply_work.supply_amdd_routine_campaign_boundary_interface
    WHERE amdd_reconciliation_lane IS NOT NULL
      AND amdd_reconciliation_lane <> 'target_holder_visit_stock_context'
)
INSERT INTO supply_amdd_routine_campaign_boundary_check_findings
SELECT
    'error',
    'non_target_holder_amdd_lane_consumed',
    rows,
    'Task36 must not consume parked AMDD middle-chain/accountability lanes.'
FROM forbidden_lane
WHERE rows > 0;

WITH boundary_mismatch AS (
    SELECT count(*) AS rows
    FROM supply_work.supply_amdd_routine_campaign_boundary_interface
    WHERE amdd_match_status = 'holder_product_match'
      AND amdd_target_receipt_quantity IS NOT NULL
      AND amdd_selected_on_arrival_quantity IS NOT NULL
      AND amdd_campaign_boundary_available_quantity IS DISTINCT FROM
            amdd_target_receipt_quantity + amdd_selected_on_arrival_quantity
)
INSERT INTO supply_amdd_routine_campaign_boundary_check_findings
SELECT
    'error',
    'amdd_boundary_available_formula_mismatch',
    rows,
    'AMDD boundary available must equal receipt plus on-arrival/current consumable quantity.'
FROM boundary_mismatch
WHERE rows > 0;

WITH damaged_dropped AS (
    SELECT count(*) AS rows
    FROM supply_work.supply_amdd_reconciliation_accountability_candidate a
    JOIN supply_work.supply_amdd_routine_campaign_boundary_interface o
        ON o.amdd_reconciliation_accountability_key =
            a.amdd_reconciliation_accountability_key
    WHERE a.reconciliation_lane = 'target_holder_visit_stock_context'
      AND COALESCE(a.damaged_expired_removed_quantity, 0) > 0
      AND o.amdd_damaged_expired_removed_quantity IS DISTINCT FROM
            a.damaged_expired_removed_quantity
)
INSERT INTO supply_amdd_routine_campaign_boundary_check_findings
SELECT
    'error',
    'damaged_expired_side_evidence_dropped',
    rows,
    'Damaged/expired AMDD side evidence must remain visible when a holder/product match is present.'
FROM damaged_dropped
WHERE rows > 0;

WITH coverage_mismatch AS (
    SELECT count(*) AS rows
    FROM supply_work.supply_amdd_routine_campaign_boundary_interface
    WHERE negative_coverage_band IS DISTINCT FROM CASE
        WHEN routine_inference_sign_class <> 'negative'
          OR amdd_match_status <> 'holder_product_match'
            THEN 'not_negative_or_no_holder_product_match'
        WHEN COALESCE(amdd_target_receipt_quantity, 0)
                >= abs(routine_inferred_consumption_base_unit_quantity)
            THEN 'target_receipt_covers_negative_magnitude'
        WHEN COALESCE(amdd_campaign_boundary_available_quantity, 0)
                >= abs(routine_inferred_consumption_base_unit_quantity)
            THEN 'campaign_boundary_available_covers_negative_magnitude'
        WHEN COALESCE(amdd_selected_on_arrival_quantity, 0)
                >= abs(routine_inferred_consumption_base_unit_quantity)
            THEN 'on_arrival_snapshot_covers_negative_magnitude'
        ELSE 'amdd_quantity_below_negative_magnitude'
    END
)
INSERT INTO supply_amdd_routine_campaign_boundary_check_findings
SELECT
    'error',
    'negative_coverage_band_mismatch',
    rows,
    'Negative coverage band must remain a review classification from copied quantities only.'
FROM coverage_mismatch
WHERE rows > 0;

WITH status_issue AS (
    SELECT count(*) AS rows
    FROM supply_work.supply_amdd_routine_campaign_boundary_interface
    WHERE amdd_match_status NOT IN (
        'holder_product_match',
        'holder_match_product_missing',
        'no_amdd_target_holder_match'
    )
       OR routine_inference_sign_class NOT IN ('negative', 'zero', 'positive')
       OR negative_coverage_band NOT IN (
        'target_receipt_covers_negative_magnitude',
        'campaign_boundary_available_covers_negative_magnitude',
        'on_arrival_snapshot_covers_negative_magnitude',
        'amdd_quantity_below_negative_magnitude',
        'not_negative_or_no_holder_product_match'
    )
       OR interface_status IS NULL
       OR interface_review_reasons IS NULL
       OR amdd_component_warning_reasons IS NULL
       OR amdd_selected_stocktake_warning_reasons IS NULL
)
INSERT INTO supply_amdd_routine_campaign_boundary_check_findings
SELECT
    'error',
    'status_or_warning_visibility_missing',
    rows,
    'Task36 status and warning/review columns must retain issue visibility.'
FROM status_issue
WHERE rows > 0;

WITH review_counts AS (
    SELECT
        'review'::text AS severity,
        'negative_routine_inference_rows'::text AS check_name,
        count(*) AS issue_count,
        'Routine negative inferred/apparent rows remain visible and unmutated.'
            AS details
    FROM supply_work.supply_amdd_routine_campaign_boundary_interface
    WHERE routine_negative_inference_flag
    HAVING count(*) > 0
    UNION ALL
    SELECT
        'review',
        'no_amdd_target_holder_match_rows',
        count(*),
        'Routine rows without AMDD target-holder match remain visible.'
    FROM supply_work.supply_amdd_routine_campaign_boundary_interface
    WHERE amdd_match_status = 'no_amdd_target_holder_match'
    HAVING count(*) > 0
    UNION ALL
    SELECT
        'review',
        'holder_match_product_missing_rows',
        count(*),
        'Routine holder rows whose product/base-unit is missing from AMDD context remain visible.'
    FROM supply_work.supply_amdd_routine_campaign_boundary_interface
    WHERE amdd_match_status = 'holder_match_product_missing'
    HAVING count(*) > 0
    UNION ALL
    SELECT
        'review',
        'damaged_expired_side_evidence_rows',
        count(*),
        'Damaged/expired AMDD evidence remains side evidence for future boundary cleanup/reconciliation.'
    FROM supply_work.supply_amdd_routine_campaign_boundary_interface
    WHERE COALESCE(amdd_damaged_expired_removed_quantity, 0) > 0
    HAVING count(*) > 0
)
INSERT INTO supply_amdd_routine_campaign_boundary_check_findings
SELECT *
FROM review_counts;

SELECT
    severity,
    check_name,
    issue_count,
    details
FROM supply_amdd_routine_campaign_boundary_check_findings
ORDER BY
    CASE severity WHEN 'error' THEN 1 WHEN 'review' THEN 2 ELSE 3 END,
    check_name;

DO $$
BEGIN
    IF EXISTS (
        SELECT 1
        FROM supply_amdd_routine_campaign_boundary_check_findings
        WHERE severity = 'error'
    ) THEN
        RAISE EXCEPTION 'AMDD routine campaign-boundary interface check failed';
    END IF;
END $$;
