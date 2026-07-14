-- Profile the Task36 AMDD/routine campaign-boundary interface.
--
-- This script is read-only. It does not build or accept an interface table.
-- It validates candidate join assumptions before a Task36 contract is drafted:
-- - routine holder/product/month negative rows;
-- - routine holder/product/month rows overall;
-- - AMDD target-holder visit context at holder/product grain;
-- - holder UID and product/base-unit overlap;
-- - campaign-month and post-campaign-month timing evidence;
-- - negative magnitude compared with AMDD receipt/on-arrival/visit quantities.
-- - routine receipt scarcity after the AMDD campaign.

\pset null 'NULL'
\pset pager off

\echo '1) Accepted input standing'
WITH routine AS (
    SELECT
        count(*) AS rows,
        count(*) FILTER (WHERE negative_inference_flag) AS negative_rows,
        count(DISTINCT stock_org_unit_uid) AS holders,
        count(DISTINCT product_key) AS products,
        min(previous_business_month) AS min_previous_month,
        max(business_month) AS max_business_month
    FROM supply_work.supply_routine_inventory_period_inference
),
amdd_target AS (
    SELECT
        count(*) AS rows,
        count(DISTINCT accountability_holder_uid) AS holders,
        count(DISTINCT product_key) AS products,
        sum(target_receipt_quantity) AS target_receipt_quantity,
        sum(selected_target_on_arrival_snapshot_quantity)
            AS selected_target_on_arrival_snapshot_quantity,
        sum(target_visit_available_quantity) AS target_visit_available_quantity
    FROM supply_work.supply_amdd_reconciliation_accountability_candidate
    WHERE reconciliation_lane = 'target_holder_visit_stock_context'
),
amdd_window AS (
    SELECT
        min(planned_start_date) AS planned_start_date,
        max(planned_end_date) AS planned_end_date,
        date_trunc('month', min(planned_start_date))::date AS campaign_month
    FROM supply_work.supply_amdd_stocktake_snapshot_selection
)
SELECT
    'routine_period_inference' AS surface,
    rows,
    negative_rows,
    holders,
    products,
    min_previous_month,
    max_business_month,
    NULL::numeric AS target_receipt_quantity,
    NULL::numeric AS selected_target_on_arrival_snapshot_quantity,
    NULL::numeric AS target_visit_available_quantity,
    NULL::date AS planned_start_date,
    NULL::date AS planned_end_date,
    NULL::date AS campaign_month
FROM routine
UNION ALL
SELECT
    'amdd_target_visit_context',
    rows,
    NULL::bigint,
    holders,
    products,
    NULL::date,
    NULL::date,
    target_receipt_quantity,
    selected_target_on_arrival_snapshot_quantity,
    target_visit_available_quantity,
    planned_start_date,
    planned_end_date,
    campaign_month
FROM amdd_target
CROSS JOIN amdd_window;

\echo '2) Routine negative rows by business month and product'
SELECT
    business_month,
    product_key,
    count(*) AS negative_rows,
    count(DISTINCT stock_org_unit_uid) AS holders,
    sum(inferred_consumption_base_unit_quantity)
        AS negative_inferred_quantity,
    sum(abs(inferred_consumption_base_unit_quantity))
        AS negative_magnitude_quantity,
    min(inferred_consumption_base_unit_quantity)
        AS largest_single_negative_quantity
FROM supply_work.supply_routine_inventory_period_inference
WHERE negative_inference_flag
GROUP BY business_month, product_key
ORDER BY business_month, product_key;

\echo '3) Routine inference rows by business month'
SELECT
    business_month,
    count(*) AS inference_rows,
    count(*) FILTER (WHERE negative_inference_flag) AS negative_rows,
    count(*) FILTER (WHERE NOT negative_inference_flag) AS nonnegative_rows,
    count(DISTINCT stock_org_unit_uid) AS holders,
    count(DISTINCT product_key) AS products,
    sum(inferred_consumption_base_unit_quantity)
        AS inferred_consumption_quantity,
    sum(abs(inferred_consumption_base_unit_quantity))
        FILTER (WHERE negative_inference_flag)
        AS negative_magnitude_quantity
FROM supply_work.supply_routine_inventory_period_inference
GROUP BY business_month
ORDER BY business_month;

\echo '4) Routine negative period relation to the AMDD campaign month'
WITH amdd_window AS (
    SELECT
        min(planned_start_date) AS planned_start_date,
        max(planned_end_date) AS planned_end_date,
        date_trunc('month', min(planned_start_date))::date AS campaign_month
    FROM supply_work.supply_amdd_stocktake_snapshot_selection
),
classified AS (
    SELECT
        r.*,
        w.planned_start_date,
        w.planned_end_date,
        w.campaign_month,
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
        END AS campaign_period_relation
    FROM supply_work.supply_routine_inventory_period_inference r
    CROSS JOIN amdd_window w
    WHERE r.negative_inference_flag
)
SELECT
    campaign_period_relation,
    count(*) AS negative_rows,
    count(DISTINCT stock_org_unit_uid) AS holders,
    count(DISTINCT product_key) AS products,
    min(previous_business_month) AS min_previous_month,
    max(business_month) AS max_business_month,
    sum(inferred_consumption_base_unit_quantity)
        AS negative_inferred_quantity,
    sum(abs(inferred_consumption_base_unit_quantity))
        AS negative_magnitude_quantity
FROM classified
GROUP BY campaign_period_relation
ORDER BY campaign_period_relation;

\echo '5) AMDD target visit context by component status and product'
SELECT
    component_status,
    product_key,
    count(*) AS rows,
    count(DISTINCT accountability_holder_uid) AS holders,
    sum(target_receipt_quantity) AS target_receipt_quantity,
    sum(selected_target_on_arrival_snapshot_quantity)
        AS selected_target_on_arrival_snapshot_quantity,
    sum(target_visit_available_quantity) AS target_visit_available_quantity,
    sum(damaged_expired_removed_quantity) AS damaged_expired_removed_quantity
FROM supply_work.supply_amdd_reconciliation_accountability_candidate
WHERE reconciliation_lane = 'target_holder_visit_stock_context'
GROUP BY component_status, product_key
ORDER BY component_status, product_key;

\echo '6) Routine negative rows matched to AMDD target holders/products'
WITH amdd_window AS (
    SELECT date_trunc('month', min(planned_start_date))::date AS campaign_month
    FROM supply_work.supply_amdd_stocktake_snapshot_selection
),
routine_negative AS (
    SELECT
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
        END AS campaign_period_relation
    FROM supply_work.supply_routine_inventory_period_inference r
    CROSS JOIN amdd_window w
    WHERE r.negative_inference_flag
),
amdd_target AS (
    SELECT *
    FROM supply_work.supply_amdd_reconciliation_accountability_candidate
    WHERE reconciliation_lane = 'target_holder_visit_stock_context'
),
amdd_holder AS (
    SELECT DISTINCT accountability_holder_uid
    FROM amdd_target
)
SELECT
    r.campaign_period_relation,
    CASE
        WHEN a.amdd_reconciliation_accountability_key IS NOT NULL
            THEN 'holder_product_match'
        WHEN h.accountability_holder_uid IS NOT NULL
            THEN 'holder_match_product_missing'
        ELSE 'no_amdd_target_holder_match'
    END AS amdd_match_status,
    count(*) AS negative_rows,
    count(DISTINCT r.stock_org_unit_uid) AS routine_holders,
    count(DISTINCT r.product_key) AS products,
    sum(r.inferred_consumption_base_unit_quantity)
        AS negative_inferred_quantity,
    sum(abs(r.inferred_consumption_base_unit_quantity))
        AS negative_magnitude_quantity
FROM routine_negative r
LEFT JOIN amdd_target a
    ON a.accountability_holder_uid = r.stock_org_unit_uid
   AND a.product_key = r.product_key
   AND a.base_unit_key = r.base_unit_key
LEFT JOIN amdd_holder h
    ON h.accountability_holder_uid = r.stock_org_unit_uid
GROUP BY r.campaign_period_relation, amdd_match_status
ORDER BY r.campaign_period_relation, amdd_match_status;

\echo '7) All routine inference rows matched to AMDD target holders/products'
WITH amdd_window AS (
    SELECT date_trunc('month', min(planned_start_date))::date AS campaign_month
    FROM supply_work.supply_amdd_stocktake_snapshot_selection
),
routine_rows AS (
    SELECT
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
        END AS inference_sign_class
    FROM supply_work.supply_routine_inventory_period_inference r
    CROSS JOIN amdd_window w
),
amdd_target AS (
    SELECT *
    FROM supply_work.supply_amdd_reconciliation_accountability_candidate
    WHERE reconciliation_lane = 'target_holder_visit_stock_context'
),
amdd_holder AS (
    SELECT DISTINCT accountability_holder_uid
    FROM amdd_target
)
SELECT
    r.campaign_period_relation,
    r.inference_sign_class,
    CASE
        WHEN a.amdd_reconciliation_accountability_key IS NOT NULL
            THEN 'holder_product_match'
        WHEN h.accountability_holder_uid IS NOT NULL
            THEN 'holder_match_product_missing'
        ELSE 'no_amdd_target_holder_match'
    END AS amdd_match_status,
    count(*) AS inference_rows,
    count(DISTINCT r.stock_org_unit_uid) AS routine_holders,
    count(DISTINCT r.product_key) AS products,
    sum(r.inferred_consumption_base_unit_quantity)
        AS inferred_consumption_quantity
FROM routine_rows r
LEFT JOIN amdd_target a
    ON a.accountability_holder_uid = r.stock_org_unit_uid
   AND a.product_key = r.product_key
   AND a.base_unit_key = r.base_unit_key
LEFT JOIN amdd_holder h
    ON h.accountability_holder_uid = r.stock_org_unit_uid
GROUP BY
    r.campaign_period_relation,
    r.inference_sign_class,
    amdd_match_status
ORDER BY
    r.campaign_period_relation,
    r.inference_sign_class,
    amdd_match_status;

\echo '8) Routine receipt movement scarcity by month'
SELECT
    business_month,
    count(*) AS routine_receipt_rows,
    count(DISTINCT stock_org_unit_uid) AS receipt_holders,
    count(DISTINCT product_key) AS products,
    sum(movement_base_unit_quantity) AS routine_receipt_quantity
FROM supply_work.supply_routine_inventory_movement_handoff
WHERE handoff_row_type = 'receipt_movement'
GROUP BY business_month
ORDER BY business_month;

\echo '9) Routine receipt movements after campaign by AMDD holder/product match'
WITH amdd_window AS (
    SELECT date_trunc('month', min(planned_start_date))::date AS campaign_month
    FROM supply_work.supply_amdd_stocktake_snapshot_selection
),
routine_receipt AS (
    SELECT r.*
    FROM supply_work.supply_routine_inventory_movement_handoff r
    CROSS JOIN amdd_window w
    WHERE r.handoff_row_type = 'receipt_movement'
      AND r.business_month >= w.campaign_month
),
amdd_target AS (
    SELECT *
    FROM supply_work.supply_amdd_reconciliation_accountability_candidate
    WHERE reconciliation_lane = 'target_holder_visit_stock_context'
),
amdd_holder AS (
    SELECT DISTINCT accountability_holder_uid
    FROM amdd_target
)
SELECT
    r.business_month,
    CASE
        WHEN a.amdd_reconciliation_accountability_key IS NOT NULL
            THEN 'holder_product_match'
        WHEN h.accountability_holder_uid IS NOT NULL
            THEN 'holder_match_product_missing'
        ELSE 'no_amdd_target_holder_match'
    END AS amdd_match_status,
    count(*) AS routine_receipt_rows,
    count(DISTINCT r.stock_org_unit_uid) AS receipt_holders,
    count(DISTINCT r.product_key) AS products,
    sum(r.movement_base_unit_quantity) AS routine_receipt_quantity
FROM routine_receipt r
LEFT JOIN amdd_target a
    ON a.accountability_holder_uid = r.stock_org_unit_uid
   AND a.product_key = r.product_key
   AND a.base_unit_key = r.base_unit_key
LEFT JOIN amdd_holder h
    ON h.accountability_holder_uid = r.stock_org_unit_uid
GROUP BY r.business_month, amdd_match_status
ORDER BY r.business_month, amdd_match_status;

\echo '10) AMDD quantity coverage bands for matched routine negative rows'
WITH amdd_window AS (
    SELECT date_trunc('month', min(planned_start_date))::date AS campaign_month
    FROM supply_work.supply_amdd_stocktake_snapshot_selection
),
routine_negative AS (
    SELECT
        r.*,
        abs(r.inferred_consumption_base_unit_quantity)
            AS negative_magnitude_quantity,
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
        END AS campaign_period_relation
    FROM supply_work.supply_routine_inventory_period_inference r
    CROSS JOIN amdd_window w
    WHERE r.negative_inference_flag
),
amdd_target AS (
    SELECT *
    FROM supply_work.supply_amdd_reconciliation_accountability_candidate
    WHERE reconciliation_lane = 'target_holder_visit_stock_context'
)
SELECT
    r.campaign_period_relation,
    CASE
        WHEN COALESCE(a.target_receipt_quantity, 0)
                >= r.negative_magnitude_quantity
            THEN 'target_receipt_covers_negative_magnitude'
        WHEN COALESCE(a.target_visit_available_quantity, 0)
                >= r.negative_magnitude_quantity
            THEN 'visit_available_covers_negative_magnitude'
        WHEN COALESCE(a.selected_target_on_arrival_snapshot_quantity, 0)
                >= r.negative_magnitude_quantity
            THEN 'on_arrival_snapshot_covers_negative_magnitude'
        ELSE 'amdd_quantity_below_negative_magnitude'
    END AS coverage_band,
    count(*) AS matched_negative_rows,
    count(DISTINCT r.stock_org_unit_uid) AS routine_holders,
    count(DISTINCT r.product_key) AS products,
    sum(r.negative_magnitude_quantity) AS negative_magnitude_quantity,
    sum(a.target_receipt_quantity) AS amdd_target_receipt_quantity,
    sum(a.selected_target_on_arrival_snapshot_quantity)
        AS amdd_on_arrival_snapshot_quantity,
    sum(a.target_visit_available_quantity) AS amdd_target_visit_available_quantity
FROM routine_negative r
JOIN amdd_target a
    ON a.accountability_holder_uid = r.stock_org_unit_uid
   AND a.product_key = r.product_key
   AND a.base_unit_key = r.base_unit_key
GROUP BY r.campaign_period_relation, coverage_band
ORDER BY r.campaign_period_relation, coverage_band;

\echo '11) Routine stocktake timing evidence for negative rows'
WITH amdd_window AS (
    SELECT
        min(planned_start_date) AS planned_start_date,
        max(planned_end_date) AS planned_end_date,
        date_trunc('month', min(planned_start_date))::date AS campaign_month
    FROM supply_work.supply_amdd_stocktake_snapshot_selection
),
routine_negative AS (
    SELECT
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
        w.planned_start_date,
        w.planned_end_date
    FROM supply_work.supply_routine_inventory_period_inference r
    CROSS JOIN amdd_window w
    WHERE r.negative_inference_flag
),
with_stocktakes AS (
    SELECT
        r.*,
        previous_snapshot.business_date AS previous_selected_business_date,
        current_snapshot.business_date AS current_selected_business_date,
        previous_selection.submission_created_date
            AS previous_submission_created_date,
        current_selection.submission_created_date
            AS current_submission_created_date,
        previous_selection.submission_last_modified_date
            AS previous_submission_last_modified_date,
        current_selection.submission_last_modified_date
            AS current_submission_last_modified_date
    FROM routine_negative r
    JOIN supply_work.supply_routine_inventory_movement_handoff previous_snapshot
        ON previous_snapshot.inventory_movement_handoff_key =
            r.previous_stocktake_handoff_key
    JOIN supply_work.supply_routine_inventory_movement_handoff current_snapshot
        ON current_snapshot.inventory_movement_handoff_key =
            r.current_stocktake_handoff_key
    LEFT JOIN supply_work.supply_routine_stocktake_snapshot_selection
            previous_selection
        ON previous_selection.stocktake_snapshot_selection_key =
            previous_snapshot.source_row_key
    LEFT JOIN supply_work.supply_routine_stocktake_snapshot_selection
            current_selection
        ON current_selection.stocktake_snapshot_selection_key =
            current_snapshot.source_row_key
)
SELECT
    campaign_period_relation,
    CASE
        WHEN current_selected_business_date BETWEEN planned_start_date
             AND planned_end_date
            THEN 'current_business_date_inside_campaign_window'
        WHEN current_submission_created_date::date BETWEEN planned_start_date
             AND planned_end_date
            THEN 'current_submission_created_inside_campaign_window'
        WHEN current_submission_last_modified_date::date BETWEEN planned_start_date
             AND planned_end_date
            THEN 'current_submission_modified_inside_campaign_window'
        ELSE 'current_stocktake_timing_outside_campaign_window'
    END AS current_stocktake_timing_status,
    count(*) AS negative_rows,
    count(DISTINCT stock_org_unit_uid) AS holders,
    min(current_selected_business_date) AS min_current_business_date,
    max(current_selected_business_date) AS max_current_business_date,
    min(current_submission_created_date) AS min_current_submission_created_date,
    max(current_submission_created_date) AS max_current_submission_created_date,
    min(current_submission_last_modified_date)
        AS min_current_submission_last_modified_date,
    max(current_submission_last_modified_date)
        AS max_current_submission_last_modified_date
FROM with_stocktakes
GROUP BY campaign_period_relation, current_stocktake_timing_status
ORDER BY campaign_period_relation, current_stocktake_timing_status;

\echo '12) Matched campaign/post-campaign negative examples for review'
WITH amdd_window AS (
    SELECT date_trunc('month', min(planned_start_date))::date AS campaign_month
    FROM supply_work.supply_amdd_stocktake_snapshot_selection
),
routine_negative AS (
    SELECT
        r.*,
        abs(r.inferred_consumption_base_unit_quantity)
            AS negative_magnitude_quantity,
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
        END AS campaign_period_relation
    FROM supply_work.supply_routine_inventory_period_inference r
    CROSS JOIN amdd_window w
    WHERE r.negative_inference_flag
),
amdd_target AS (
    SELECT *
    FROM supply_work.supply_amdd_reconciliation_accountability_candidate
    WHERE reconciliation_lane = 'target_holder_visit_stock_context'
)
SELECT
    r.campaign_period_relation,
    r.target_hf_code,
    r.stock_org_unit_uid,
    r.product_key,
    r.previous_business_month,
    r.business_month,
    r.previous_snapshot_base_unit_quantity,
    r.receipt_window_base_unit_quantity,
    r.current_snapshot_base_unit_quantity,
    r.inferred_consumption_base_unit_quantity,
    a.component_status AS amdd_component_status,
    a.target_receipt_quantity AS amdd_target_receipt_quantity,
    a.selected_target_on_arrival_snapshot_quantity
        AS amdd_on_arrival_snapshot_quantity,
    a.target_visit_available_quantity AS amdd_target_visit_available_quantity,
    a.damaged_expired_removed_quantity AS amdd_damaged_expired_removed_quantity
FROM routine_negative r
JOIN amdd_target a
    ON a.accountability_holder_uid = r.stock_org_unit_uid
   AND a.product_key = r.product_key
   AND a.base_unit_key = r.base_unit_key
WHERE r.campaign_period_relation IN (
    'campaign_month_current_snapshot',
    'post_campaign_month_window'
)
ORDER BY
    r.campaign_period_relation,
    r.inferred_consumption_base_unit_quantity,
    r.target_hf_code,
    r.product_key
LIMIT 50;
