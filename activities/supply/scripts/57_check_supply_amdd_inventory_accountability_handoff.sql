-- Check the AMDD inventory/accountability handoff.

\pset null 'NULL'
\pset pager off

\echo '1) Handoff row-type summary'
SELECT
    source_row_grain,
    inventory_row_type,
    inventory_effect_status,
    template_code,
    reference_consumption_status,
    product_readiness_status,
    product_decision_gate_id,
    count(*) AS rows,
    count(DISTINCT submission_uid) AS submissions,
    count(DISTINCT event_id) FILTER (WHERE event_id IS NOT NULL) AS events,
    sum(quantity_raw) AS quantity_raw_sum,
    sum(base_unit_quantity) AS base_unit_quantity_sum,
    sum(movement_base_unit_quantity) AS movement_base_unit_quantity_sum,
    sum(snapshot_base_unit_quantity) AS snapshot_base_unit_quantity_sum
FROM supply_work.supply_amdd_inventory_accountability_handoff
GROUP BY
    source_row_grain,
    inventory_row_type,
    inventory_effect_status,
    template_code,
    reference_consumption_status,
    product_readiness_status,
    product_decision_gate_id
ORDER BY
    source_row_grain,
    template_code,
    inventory_row_type,
    inventory_effect_status,
    product_readiness_status;

\echo '2) Ready holder-side summary'
SELECT
    inventory_row_type,
    inventory_effect_status,
    effect_holder_type,
    snapshot_holder_type,
    source_holder_type,
    destination_holder_type,
    movement_sign,
    source_side_sign,
    destination_side_sign,
    count(*) AS rows,
    count(DISTINCT submission_uid) AS submissions,
    count(DISTINCT effect_holder_uid)
        FILTER (WHERE effect_holder_uid IS NOT NULL)
        AS effect_holders,
    count(DISTINCT snapshot_holder_uid)
        FILTER (WHERE snapshot_holder_uid IS NOT NULL)
        AS snapshot_holders,
    count(DISTINCT source_holder_uid)
        FILTER (WHERE source_holder_uid IS NOT NULL)
        AS source_holders,
    count(DISTINCT destination_holder_uid)
        FILTER (WHERE destination_holder_uid IS NOT NULL)
        AS destination_holders,
    sum(movement_base_unit_quantity) AS movement_base_unit_quantity_sum,
    sum(snapshot_base_unit_quantity) AS snapshot_base_unit_quantity_sum
FROM supply_work.supply_amdd_inventory_accountability_handoff
WHERE inventory_effect_ready_flag
GROUP BY
    inventory_row_type,
    inventory_effect_status,
    effect_holder_type,
    snapshot_holder_type,
    source_holder_type,
    destination_holder_type,
    movement_sign,
    source_side_sign,
    destination_side_sign
ORDER BY inventory_row_type, inventory_effect_status;

\echo '3) Visible issue and warning rows'
SELECT
    inventory_row_type,
    inventory_effect_status,
    template_code,
    reference_consumption_status,
    product_readiness_status,
    product_join_status,
    product_join_status_reason,
    product_decision_gate_id,
    source_category_value,
    count(*) AS rows,
    count(DISTINCT submission_uid) AS submissions,
    sum(quantity_raw) AS quantity_raw_sum
FROM supply_work.supply_amdd_inventory_accountability_handoff
WHERE inventory_effect_status IN (
        'product_issue',
        'reference_issue',
        'ready_with_warning',
        'status_only_no_detail'
    )
GROUP BY
    inventory_row_type,
    inventory_effect_status,
    template_code,
    reference_consumption_status,
    product_readiness_status,
    product_join_status,
    product_join_status_reason,
    product_decision_gate_id,
    source_category_value
ORDER BY
    inventory_effect_status,
    template_code,
    source_category_value;

\echo '4) Contract check findings'
DROP TABLE IF EXISTS supply_amdd_inventory_accountability_handoff_check_findings;
CREATE TEMP TABLE supply_amdd_inventory_accountability_handoff_check_findings (
    severity text NOT NULL,
    check_name text NOT NULL,
    issue_count bigint NOT NULL,
    details text NOT NULL
);

WITH grain AS (
    SELECT
        count(*) AS rows,
        count(DISTINCT inventory_accountability_handoff_key) AS distinct_keys
    FROM supply_work.supply_amdd_inventory_accountability_handoff
)
INSERT INTO supply_amdd_inventory_accountability_handoff_check_findings
SELECT
    'error',
    'duplicate_handoff_key',
    rows - distinct_keys,
    'Inventory/accountability handoff key must be unique.'
FROM grain
WHERE rows <> distinct_keys;

INSERT INTO supply_amdd_inventory_accountability_handoff_check_findings
SELECT
    'error',
    'invalid_source_row_grain',
    count(*),
    'Source row grain must distinguish detail rows from no-detail submission rows.'
FROM supply_work.supply_amdd_inventory_accountability_handoff
WHERE source_row_grain NOT IN ('detail', 'submission_status_only')
HAVING count(*) > 0;

INSERT INTO supply_amdd_inventory_accountability_handoff_check_findings
SELECT
    'error',
    'invalid_inventory_row_type',
    count(*),
    'Inventory row type must use the AMDD contract vocabulary.'
FROM supply_work.supply_amdd_inventory_accountability_handoff
WHERE inventory_row_type NOT IN (
    'target_holder_receipt_movement',
    'target_holder_damaged_expired_removal',
    'target_holder_stocktake_snapshot',
    'store_point_stocktake_snapshot',
    'store_team_issue_movement',
    'store_team_return_movement',
    'reference_issue_detail',
    'product_issue_detail',
    'submission_status_only'
)
HAVING count(*) > 0;

INSERT INTO supply_amdd_inventory_accountability_handoff_check_findings
SELECT
    'error',
    'invalid_inventory_effect_status',
    count(*),
    'Inventory effect status must use the AMDD handoff vocabulary.'
FROM supply_work.supply_amdd_inventory_accountability_handoff
WHERE inventory_effect_status NOT IN (
    'ready',
    'ready_with_warning',
    'reference_issue',
    'product_issue',
    'not_ready',
    'status_only_no_detail'
)
HAVING count(*) > 0;

INSERT INTO supply_amdd_inventory_accountability_handoff_check_findings
SELECT
    'error',
    'invalid_source_surface',
    count(*),
    'Handoff must consume only the accepted AMDD observed/detail status surfaces.'
FROM supply_work.supply_amdd_inventory_accountability_handoff
WHERE source_surface NOT IN (
    'supply_amdd_campaign_observed_detail',
    'supply_amdd_campaign_observed_submission_status'
)
HAVING count(*) > 0;

INSERT INTO supply_amdd_inventory_accountability_handoff_check_findings
SELECT
    'error',
    'parked_template_consumed',
    count(*),
    'Parked middle-chain templates and routine stocktake templates are not accepted AMDD inventory inputs.'
FROM supply_work.supply_amdd_inventory_accountability_handoff
WHERE template_code IN (
    'disbursement_invoice_903',
    'inbound_receipt_902',
    'stock_transfer_905',
    'wh_stocktake_hf_901'
)
HAVING count(*) > 0;

WITH expected AS (
    SELECT count(*) AS rows
    FROM supply_work.supply_amdd_campaign_observed_detail
),
actual AS (
    SELECT count(*) AS rows
    FROM supply_work.supply_amdd_inventory_accountability_handoff
    WHERE source_row_grain = 'detail'
)
INSERT INTO supply_amdd_inventory_accountability_handoff_check_findings
SELECT
    'error',
    'detail_row_count_mismatch',
    abs(expected.rows - actual.rows),
    'Every current AMDD observed detail row must be carried once.'
FROM expected
CROSS JOIN actual
WHERE expected.rows <> actual.rows;

WITH expected AS (
    SELECT amdd_observed_detail_key
    FROM supply_work.supply_amdd_campaign_observed_detail
),
actual AS (
    SELECT amdd_observed_detail_key, count(*) AS rows
    FROM supply_work.supply_amdd_inventory_accountability_handoff
    WHERE source_row_grain = 'detail'
    GROUP BY amdd_observed_detail_key
)
INSERT INTO supply_amdd_inventory_accountability_handoff_check_findings
SELECT
    'error',
    'detail_row_conservation_by_key',
    count(*),
    'Every observed detail key must appear exactly once in the handoff.'
FROM expected e
LEFT JOIN actual a
    ON a.amdd_observed_detail_key = e.amdd_observed_detail_key
WHERE COALESCE(a.rows, 0) <> 1
HAVING count(*) > 0;

WITH expected AS (
    SELECT count(*) AS rows
    FROM supply_work.supply_amdd_campaign_observed_submission_status
    WHERE observed_detail_presence_status = 'no_detail_rows'
),
actual AS (
    SELECT count(*) AS rows
    FROM supply_work.supply_amdd_inventory_accountability_handoff
    WHERE source_row_grain = 'submission_status_only'
)
INSERT INTO supply_amdd_inventory_accountability_handoff_check_findings
SELECT
    'error',
    'no_detail_status_row_count_mismatch',
    abs(expected.rows - actual.rows),
    'Every active no-detail AMDD submission must be carried once as status-only.'
FROM expected
CROSS JOIN actual
WHERE expected.rows <> actual.rows;

WITH expected AS (
    SELECT amdd_observed_submission_key
    FROM supply_work.supply_amdd_campaign_observed_submission_status
    WHERE observed_detail_presence_status = 'no_detail_rows'
),
actual AS (
    SELECT amdd_observed_submission_key, count(*) AS rows
    FROM supply_work.supply_amdd_inventory_accountability_handoff
    WHERE source_row_grain = 'submission_status_only'
    GROUP BY amdd_observed_submission_key
)
INSERT INTO supply_amdd_inventory_accountability_handoff_check_findings
SELECT
    'error',
    'no_detail_submission_conservation_by_key',
    count(*),
    'Every no-detail submission-status key must appear exactly once in the handoff.'
FROM expected e
LEFT JOIN actual a
    ON a.amdd_observed_submission_key = e.amdd_observed_submission_key
WHERE COALESCE(a.rows, 0) <> 1
HAVING count(*) > 0;

WITH expected_ready AS (
    SELECT
        d.amdd_observed_detail_key,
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
        END AS expected_row_type
    FROM supply_work.supply_amdd_campaign_observed_detail d
    WHERE d.reference_accepted_flag
      AND d.product_readiness_status IN ('valid', 'valid_with_warning')
      AND d.base_unit_quantity IS NOT NULL
),
actual_ready AS (
    SELECT amdd_observed_detail_key, inventory_row_type
    FROM supply_work.supply_amdd_inventory_accountability_handoff
    WHERE inventory_effect_ready_flag
)
INSERT INTO supply_amdd_inventory_accountability_handoff_check_findings
SELECT
    'error',
    'ready_row_policy_mismatch',
    count(*),
    'Stock-effect-ready rows must exactly match accepted reference and product-ready detail rows.'
FROM expected_ready e
FULL OUTER JOIN actual_ready a
    ON a.amdd_observed_detail_key = e.amdd_observed_detail_key
WHERE COALESCE(e.expected_row_type, '') <> 'unclassified_detail'
  AND (
      a.amdd_observed_detail_key IS NULL
      OR e.amdd_observed_detail_key IS NULL
      OR a.inventory_row_type IS DISTINCT FROM e.expected_row_type
  )
HAVING count(*) > 0;

INSERT INTO supply_amdd_inventory_accountability_handoff_check_findings
SELECT
    'error',
    'non_ready_rows_with_stock_effects',
    count(*),
    'Rows that are not inventory-effect-ready must not carry signs or effect/snapshot quantities.'
FROM supply_work.supply_amdd_inventory_accountability_handoff
WHERE NOT inventory_effect_ready_flag
  AND (
      movement_sign IS NOT NULL
      OR source_side_sign IS NOT NULL
      OR destination_side_sign IS NOT NULL
      OR movement_base_unit_quantity IS NOT NULL
      OR snapshot_base_unit_quantity IS NOT NULL
  )
HAVING count(*) > 0;

INSERT INTO supply_amdd_inventory_accountability_handoff_check_findings
SELECT
    'error',
    'ready_target_holder_receipt_bad_shape',
    count(*),
    'Ready hf_receipt_902 rows must be positive target-holder movements.'
FROM supply_work.supply_amdd_inventory_accountability_handoff
WHERE inventory_effect_ready_flag
  AND inventory_row_type = 'target_holder_receipt_movement'
  AND (
      template_code <> 'hf_receipt_902'
      OR effect_holder_type <> 'campaign_target_holder_org_unit'
      OR effect_holder_uid IS NULL
      OR movement_sign IS DISTINCT FROM 1
      OR movement_base_unit_quantity IS NULL
      OR snapshot_base_unit_quantity IS NOT NULL
  )
HAVING count(*) > 0;

INSERT INTO supply_amdd_inventory_accountability_handoff_check_findings
SELECT
    'error',
    'ready_target_holder_removal_bad_shape',
    count(*),
    'Ready hf_return_904 rows must be negative damaged/expired removals from the target holder, not warehouse returns.'
FROM supply_work.supply_amdd_inventory_accountability_handoff
WHERE inventory_effect_ready_flag
  AND inventory_row_type = 'target_holder_damaged_expired_removal'
  AND (
      template_code <> 'hf_return_904'
      OR effect_holder_type <> 'campaign_target_holder_org_unit'
      OR effect_holder_uid IS NULL
      OR destination_holder_type <> 'damaged_expired_sink'
      OR destination_holder_uid <> 'damaged_expired_sink'
      OR movement_sign IS DISTINCT FROM -1
      OR movement_base_unit_quantity IS NULL
      OR snapshot_base_unit_quantity IS NOT NULL
  )
HAVING count(*) > 0;

INSERT INTO supply_amdd_inventory_accountability_handoff_check_findings
SELECT
    'error',
    'ready_stocktake_bad_shape',
    count(*),
    'Ready stocktake rows must carry snapshot quantity, snapshot holder, and no movement signs.'
FROM supply_work.supply_amdd_inventory_accountability_handoff
WHERE inventory_effect_ready_flag
  AND inventory_row_type IN (
      'target_holder_stocktake_snapshot',
      'store_point_stocktake_snapshot'
  )
  AND (
      template_code <> 'wh_stocktake_901'
      OR snapshot_holder_type NOT IN (
          'campaign_target_holder_org_unit',
          'store_point_org_unit'
      )
      OR snapshot_holder_uid IS NULL
      OR movement_sign IS NOT NULL
      OR source_side_sign IS NOT NULL
      OR destination_side_sign IS NOT NULL
      OR movement_base_unit_quantity IS NOT NULL
      OR snapshot_base_unit_quantity IS NULL
  )
HAVING count(*) > 0;

INSERT INTO supply_amdd_inventory_accountability_handoff_check_findings
SELECT
    'error',
    'ready_store_team_edge_bad_shape',
    count(*),
    'Ready store/team movement rows must preserve source and destination sides with edge signs.'
FROM supply_work.supply_amdd_inventory_accountability_handoff
WHERE inventory_effect_ready_flag
  AND inventory_row_type IN (
      'store_team_issue_movement',
      'store_team_return_movement'
  )
  AND (
      movement_sign IS NOT NULL
      OR source_side_sign IS DISTINCT FROM -1
      OR destination_side_sign IS DISTINCT FROM 1
      OR source_holder_uid IS NULL
      OR destination_holder_uid IS NULL
      OR movement_base_unit_quantity IS NULL
      OR snapshot_base_unit_quantity IS NOT NULL
      OR (
          inventory_row_type = 'store_team_issue_movement'
          AND (
              template_code <> 'wh_team_receipt_902'
              OR source_holder_type <> 'store_point_org_unit'
              OR destination_holder_type <> 'selected_distribution_team'
          )
      )
      OR (
          inventory_row_type = 'store_team_return_movement'
          AND (
              template_code <> 'wh_team_returns_904'
              OR source_holder_type <> 'selected_distribution_team'
              OR destination_holder_type <> 'store_point_org_unit'
          )
      )
  )
HAVING count(*) > 0;

WITH expected AS (
    SELECT amdd_observed_detail_key
    FROM supply_work.supply_amdd_campaign_observed_detail
    WHERE reference_accepted_flag
      AND source_quantity_context = 'movement_quantity'
      AND source_category_value IN ('MRDT', 'DRDT', 'PMQ', 'DRDT25')
      AND product_readiness_status NOT IN ('valid', 'valid_with_warning')
),
actual AS (
    SELECT amdd_observed_detail_key
    FROM supply_work.supply_amdd_inventory_accountability_handoff
    WHERE inventory_row_type = 'product_issue_detail'
      AND inventory_effect_ready_flag = false
)
INSERT INTO supply_amdd_inventory_accountability_handoff_check_findings
SELECT
    'error',
    'direct_hf_alias_product_issue_not_visible',
    count(*),
    'Direct-HF movement aliases must remain visible as product issue rows and not stock-effect-ready.'
FROM expected e
LEFT JOIN actual a
    ON a.amdd_observed_detail_key = e.amdd_observed_detail_key
WHERE a.amdd_observed_detail_key IS NULL
HAVING count(*) > 0;

WITH expected AS (
    SELECT amdd_observed_detail_key
    FROM supply_work.supply_amdd_campaign_observed_detail
    WHERE reference_accepted_flag
      AND product_decision_gate_id = 'amdd_stocktake_unit_confirmation'
),
actual AS (
    SELECT amdd_observed_detail_key
    FROM supply_work.supply_amdd_inventory_accountability_handoff
    WHERE product_decision_gate_id = 'amdd_stocktake_unit_confirmation'
      AND inventory_effect_status = 'ready_with_warning'
      AND inventory_effect_ready_flag
)
INSERT INTO supply_amdd_inventory_accountability_handoff_check_findings
SELECT
    'error',
    'stocktake_warning_gate_not_visible',
    count(*),
    'AMDD stocktake unit-warning rows must remain ready-with-warning and visible.'
FROM expected e
LEFT JOIN actual a
    ON a.amdd_observed_detail_key = e.amdd_observed_detail_key
WHERE a.amdd_observed_detail_key IS NULL
HAVING count(*) > 0;

WITH expected AS (
    SELECT amdd_observed_detail_key
    FROM supply_work.supply_amdd_campaign_observed_detail
    WHERE NOT reference_accepted_flag
),
actual AS (
    SELECT amdd_observed_detail_key
    FROM supply_work.supply_amdd_inventory_accountability_handoff
    WHERE inventory_row_type = 'reference_issue_detail'
      AND inventory_effect_ready_flag = false
)
INSERT INTO supply_amdd_inventory_accountability_handoff_check_findings
SELECT
    'error',
    'reference_issue_not_visible',
    count(*),
    'Reference issue detail rows must remain visible and not stock-effect-ready.'
FROM expected e
LEFT JOIN actual a
    ON a.amdd_observed_detail_key = e.amdd_observed_detail_key
WHERE a.amdd_observed_detail_key IS NULL
HAVING count(*) > 0;

INSERT INTO supply_amdd_inventory_accountability_handoff_check_findings
SELECT
    'error',
    'status_only_rows_have_fake_detail_or_quantity',
    count(*),
    'No-detail submissions must remain status-only and must not become fake zero detail rows.'
FROM supply_work.supply_amdd_inventory_accountability_handoff
WHERE source_row_grain = 'submission_status_only'
  AND (
      event_id IS NOT NULL
      OR amdd_observed_detail_key IS NOT NULL
      OR source_category_value IS NOT NULL
      OR quantity_raw IS NOT NULL
      OR base_unit_quantity IS NOT NULL
      OR movement_base_unit_quantity IS NOT NULL
      OR snapshot_base_unit_quantity IS NOT NULL
      OR product_key IS NOT NULL
      OR base_unit_key IS NOT NULL
  )
HAVING count(*) > 0;

INSERT INTO supply_amdd_inventory_accountability_handoff_check_findings
SELECT
    'error',
    'required_values_missing',
    count(*),
    'Handoff rows must carry required contract identity, source, reference, and status columns.'
FROM supply_work.supply_amdd_inventory_accountability_handoff
WHERE inventory_accountability_handoff_key IS NULL
   OR source_row_grain IS NULL
   OR inventory_row_type IS NULL
   OR activity_uid IS NULL
   OR template_uid IS NULL
   OR template_code IS NULL
   OR submission_uid IS NULL
   OR amdd_observed_submission_key IS NULL
   OR reference_consumption_status IS NULL
   OR reference_accepted_flag IS NULL
   OR product_readiness_status IS NULL
   OR inventory_effect_ready_flag IS NULL
   OR inventory_effect_status IS NULL
   OR source_surface IS NULL
   OR source_status IS NULL
   OR source_row_key IS NULL
   OR (
       source_row_grain = 'detail'
       AND (
           event_id IS NULL
           OR amdd_observed_detail_key IS NULL
       )
   )
HAVING count(*) > 0;

INSERT INTO supply_amdd_inventory_accountability_handoff_check_findings
SELECT
    'review',
    'product_issue_detail_rows',
    count(*),
    'Product issue rows are carried but not stock-effect-ready.'
FROM supply_work.supply_amdd_inventory_accountability_handoff
WHERE inventory_row_type = 'product_issue_detail'
HAVING count(*) > 0;

INSERT INTO supply_amdd_inventory_accountability_handoff_check_findings
SELECT
    'review',
    'reference_issue_detail_rows',
    count(*),
    'Reference issue rows are carried but not stock-effect-ready.'
FROM supply_work.supply_amdd_inventory_accountability_handoff
WHERE inventory_row_type = 'reference_issue_detail'
HAVING count(*) > 0;

INSERT INTO supply_amdd_inventory_accountability_handoff_check_findings
SELECT
    'review',
    'warning_ready_rows',
    count(*),
    'Warning-gated rows are carried as ready-with-warning under the accepted contract.'
FROM supply_work.supply_amdd_inventory_accountability_handoff
WHERE inventory_effect_status = 'ready_with_warning'
HAVING count(*) > 0;

INSERT INTO supply_amdd_inventory_accountability_handoff_check_findings
SELECT
    'review',
    'no_detail_status_only_rows',
    count(*),
    'No-detail submissions are carried as status-only and not converted to zero quantities.'
FROM supply_work.supply_amdd_inventory_accountability_handoff
WHERE source_row_grain = 'submission_status_only'
HAVING count(*) > 0;

SELECT
    severity,
    check_name,
    issue_count,
    details
FROM supply_amdd_inventory_accountability_handoff_check_findings
ORDER BY severity, check_name;

DO $$
BEGIN
    IF EXISTS (
        SELECT 1
        FROM supply_amdd_inventory_accountability_handoff_check_findings
        WHERE severity = 'error'
    ) THEN
        RAISE EXCEPTION 'AMDD inventory/accountability handoff check failed';
    END IF;
END $$;
