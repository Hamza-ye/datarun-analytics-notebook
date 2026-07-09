-- Profile AMDD inventory/accountability handoff inputs.
--
-- Task32 read-only profile. This consumes the accepted AMDD
-- inventory/accountability handoff contract and the current 53/54
-- observed/status surfaces before any persistent inventory table is built.
--
-- Contract boundary:
-- - input surfaces are supply_amdd_campaign_observed_detail,
--   supply_amdd_campaign_observed_submission_status, and
--   supply_product_unit_bridge status already carried on observed detail rows;
-- - no source extraction, reference authority, product bridge, stocktake
--   selection, closeout, routine adjustment, BI, or parked middle-chain
--   semantics are created here;
-- - issue/warning/no-detail rows remain visible and do not define the
--   algorithm.

\pset null 'NULL'
\pset pager off

\echo '1) Accepted input surface counts'
SELECT
    'supply_amdd_campaign_observed_detail' AS input_surface,
    count(*) AS rows,
    count(DISTINCT submission_uid) AS submissions,
    count(DISTINCT event_id) AS events
FROM supply_work.supply_amdd_campaign_observed_detail
UNION ALL
SELECT
    'supply_amdd_campaign_observed_submission_status' AS input_surface,
    count(*) AS rows,
    count(DISTINCT submission_uid) AS submissions,
    NULL::bigint AS events
FROM supply_work.supply_amdd_campaign_observed_submission_status
UNION ALL
SELECT
    'no_detail_submission_status_rows' AS input_surface,
    count(*) AS rows,
    count(DISTINCT submission_uid) AS submissions,
    NULL::bigint AS events
FROM supply_work.supply_amdd_campaign_observed_submission_status
WHERE observed_detail_presence_status = 'no_detail_rows';

DROP TABLE IF EXISTS amdd_inventory_profile_detail;
CREATE TEMP TABLE amdd_inventory_profile_detail AS
WITH classified AS (
    SELECT
        d.*,
        s.stocktake_candidate_store_org_unit_uid AS stocktake_store_org_unit_uid,
        CASE
            WHEN NOT d.reference_accepted_flag
                THEN 'reference_issue_detail'
            WHEN d.product_readiness_status NOT IN ('valid', 'valid_with_warning')
              OR d.base_unit_quantity IS NULL
                THEN 'product_issue_detail'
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
        END AS inventory_row_type
    FROM supply_work.supply_amdd_campaign_observed_detail d
    LEFT JOIN supply_work.supply_amdd_campaign_observed_submission_status s
        ON s.amdd_observed_submission_key = d.amdd_observed_submission_key
),
statused AS (
    SELECT
        c.*,
        (
            c.reference_accepted_flag
            AND c.product_readiness_status IN ('valid', 'valid_with_warning')
            AND c.base_unit_quantity IS NOT NULL
            AND c.inventory_row_type NOT IN (
                'reference_issue_detail',
                'product_issue_detail',
                'unclassified_detail'
            )
        ) AS inventory_effect_ready_flag
    FROM classified c
)
SELECT
    'detail'::text AS source_row_grain,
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
        WHEN inventory_row_type IN (
            'target_holder_receipt_movement',
            'target_holder_damaged_expired_removal'
        ) THEN 'campaign_target_holder_org_unit'
        ELSE NULL::text
    END AS effect_holder_type,
    CASE
        WHEN inventory_row_type IN (
            'target_holder_receipt_movement',
            'target_holder_damaged_expired_removal'
        ) THEN target_holder_org_unit_uid
        ELSE NULL::text
    END AS effect_holder_uid,
    CASE
        WHEN inventory_row_type = 'target_holder_stocktake_snapshot'
            THEN 'campaign_target_holder_org_unit'
        WHEN inventory_row_type = 'store_point_stocktake_snapshot'
            THEN 'store_point_org_unit'
        ELSE NULL::text
    END AS snapshot_holder_type,
    CASE
        WHEN inventory_row_type = 'target_holder_stocktake_snapshot'
            THEN target_holder_org_unit_uid
        WHEN inventory_row_type = 'store_point_stocktake_snapshot'
            THEN COALESCE(
                store_org_unit_uid,
                stocktake_store_org_unit_uid,
                observed_org_unit_uid
            )
        ELSE NULL::text
    END AS snapshot_holder_uid,
    CASE
        WHEN inventory_row_type = 'store_team_issue_movement'
            THEN 'store_point_org_unit'
        WHEN inventory_row_type = 'store_team_return_movement'
            THEN 'selected_distribution_team'
        ELSE NULL::text
    END AS source_holder_type,
    CASE
        WHEN inventory_row_type = 'store_team_issue_movement'
            THEN store_org_unit_uid
        WHEN inventory_row_type = 'store_team_return_movement'
            THEN selected_team_uids
        ELSE NULL::text
    END AS source_holder_uid,
    CASE
        WHEN inventory_row_type = 'store_team_issue_movement'
            THEN 'selected_distribution_team'
        WHEN inventory_row_type = 'store_team_return_movement'
            THEN 'store_point_org_unit'
        WHEN inventory_row_type = 'target_holder_damaged_expired_removal'
            THEN 'damaged_expired_sink'
        ELSE NULL::text
    END AS destination_holder_type,
    CASE
        WHEN inventory_row_type = 'store_team_issue_movement'
            THEN selected_team_uids
        WHEN inventory_row_type = 'store_team_return_movement'
            THEN store_org_unit_uid
        WHEN inventory_row_type = 'target_holder_damaged_expired_removal'
            THEN 'damaged_expired_sink'
        ELSE NULL::text
    END AS destination_holder_uid,
    CASE
        WHEN inventory_row_type = 'target_holder_receipt_movement' THEN 1
        WHEN inventory_row_type = 'target_holder_damaged_expired_removal' THEN -1
        ELSE NULL::int
    END AS movement_sign,
    CASE
        WHEN inventory_row_type = 'store_team_issue_movement' THEN -1
        WHEN inventory_row_type = 'store_team_return_movement' THEN -1
        ELSE NULL::int
    END AS source_side_sign,
    CASE
        WHEN inventory_row_type = 'store_team_issue_movement' THEN 1
        WHEN inventory_row_type = 'store_team_return_movement' THEN 1
        ELSE NULL::int
    END AS destination_side_sign,
    CASE
        WHEN inventory_row_type IN (
            'target_holder_receipt_movement',
            'target_holder_damaged_expired_removal',
            'store_team_issue_movement',
            'store_team_return_movement'
        ) THEN base_unit_quantity
        ELSE NULL::numeric
    END AS movement_base_unit_quantity,
    CASE
        WHEN inventory_row_type IN (
            'target_holder_stocktake_snapshot',
            'store_point_stocktake_snapshot'
        ) THEN base_unit_quantity
        ELSE NULL::numeric
    END AS snapshot_base_unit_quantity,
    *
FROM statused;

CREATE INDEX amdd_inventory_profile_detail_type_idx
    ON amdd_inventory_profile_detail (inventory_row_type);

DROP TABLE IF EXISTS amdd_inventory_profile_submission_status_only;
CREATE TEMP TABLE amdd_inventory_profile_submission_status_only AS
SELECT
    'submission_status_only'::text AS source_row_grain,
    'submission_status_only'::text AS inventory_row_type,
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
    NULL::int AS movement_sign,
    NULL::int AS source_side_sign,
    NULL::int AS destination_side_sign,
    NULL::numeric AS movement_base_unit_quantity,
    NULL::numeric AS snapshot_base_unit_quantity,
    s.*
FROM supply_work.supply_amdd_campaign_observed_submission_status s
WHERE s.observed_detail_presence_status = 'no_detail_rows';

\echo '2) Contract row-type summary'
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
    count(DISTINCT event_id) AS events,
    sum(quantity_raw) AS quantity_raw_sum,
    sum(base_unit_quantity) AS base_unit_quantity_sum,
    sum(movement_base_unit_quantity) AS movement_base_unit_quantity_sum,
    sum(snapshot_base_unit_quantity) AS snapshot_base_unit_quantity_sum
FROM amdd_inventory_profile_detail
GROUP BY
    source_row_grain,
    inventory_row_type,
    inventory_effect_status,
    template_code,
    reference_consumption_status,
    product_readiness_status,
    product_decision_gate_id
UNION ALL
SELECT
    source_row_grain,
    inventory_row_type,
    inventory_effect_status,
    template_code,
    reference_consumption_status,
    product_readiness_status,
    NULL::text AS product_decision_gate_id,
    count(*) AS rows,
    count(DISTINCT submission_uid) AS submissions,
    NULL::bigint AS events,
    NULL::numeric AS quantity_raw_sum,
    NULL::numeric AS base_unit_quantity_sum,
    NULL::numeric AS movement_base_unit_quantity_sum,
    NULL::numeric AS snapshot_base_unit_quantity_sum
FROM amdd_inventory_profile_submission_status_only
GROUP BY
    source_row_grain,
    inventory_row_type,
    inventory_effect_status,
    template_code,
    reference_consumption_status,
    product_readiness_status
ORDER BY
    source_row_grain,
    template_code,
    inventory_row_type,
    inventory_effect_status,
    product_readiness_status;

\echo '3) Stock-effect and snapshot ready rows by contract side'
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
    count(DISTINCT COALESCE(
        effect_holder_uid,
        snapshot_holder_uid,
        source_holder_uid,
        destination_holder_uid
    )) AS distinct_primary_holders_or_edges,
    sum(movement_base_unit_quantity) AS movement_base_unit_quantity_sum,
    sum(snapshot_base_unit_quantity) AS snapshot_base_unit_quantity_sum
FROM amdd_inventory_profile_detail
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

\echo '4) Holder-side coverage for ready rows'
SELECT
    inventory_row_type,
    count(*) AS ready_rows,
    count(*) FILTER (
        WHERE inventory_row_type IN (
            'target_holder_receipt_movement',
            'target_holder_damaged_expired_removal'
        )
        AND effect_holder_uid IS NULL
    ) AS missing_effect_holder_rows,
    count(*) FILTER (
        WHERE inventory_row_type IN (
            'target_holder_stocktake_snapshot',
            'store_point_stocktake_snapshot'
        )
        AND snapshot_holder_uid IS NULL
    ) AS missing_snapshot_holder_rows,
    count(*) FILTER (
        WHERE inventory_row_type IN (
            'store_team_issue_movement',
            'store_team_return_movement'
        )
        AND source_holder_uid IS NULL
    ) AS missing_source_holder_rows,
    count(*) FILTER (
        WHERE inventory_row_type IN (
            'store_team_issue_movement',
            'store_team_return_movement'
        )
        AND destination_holder_uid IS NULL
    ) AS missing_destination_holder_rows,
    count(DISTINCT effect_holder_uid)
        FILTER (WHERE effect_holder_uid IS NOT NULL)
        AS distinct_effect_holders,
    count(DISTINCT snapshot_holder_uid)
        FILTER (WHERE snapshot_holder_uid IS NOT NULL)
        AS distinct_snapshot_holders,
    count(DISTINCT source_holder_uid)
        FILTER (WHERE source_holder_uid IS NOT NULL)
        AS distinct_source_holders,
    count(DISTINCT destination_holder_uid)
        FILTER (WHERE destination_holder_uid IS NOT NULL)
        AS distinct_destination_holders
FROM amdd_inventory_profile_detail
WHERE inventory_effect_ready_flag
GROUP BY inventory_row_type
ORDER BY inventory_row_type;

\echo '5) Product/reference issue rows carried forward'
SELECT
    inventory_row_type,
    template_code,
    reference_consumption_status,
    product_readiness_status,
    product_join_status,
    product_join_status_reason,
    source_category_value,
    count(*) AS rows,
    count(DISTINCT submission_uid) AS submissions,
    sum(quantity_raw) AS quantity_raw_sum
FROM amdd_inventory_profile_detail
WHERE inventory_row_type IN ('reference_issue_detail', 'product_issue_detail')
GROUP BY
    inventory_row_type,
    template_code,
    reference_consumption_status,
    product_readiness_status,
    product_join_status,
    product_join_status_reason,
    source_category_value
ORDER BY
    inventory_row_type,
    template_code,
    reference_consumption_status,
    product_join_status,
    source_category_value;

\echo '6) Warning-gated ready rows'
SELECT
    product_decision_gate_id,
    inventory_row_type,
    template_code,
    reference_consumption_status,
    product_join_status,
    product_join_status_reason,
    source_category_value,
    count(*) AS rows,
    count(DISTINCT submission_uid) AS submissions,
    sum(base_unit_quantity) AS base_unit_quantity_sum
FROM amdd_inventory_profile_detail
WHERE inventory_effect_ready_flag
  AND product_readiness_status = 'valid_with_warning'
GROUP BY
    product_decision_gate_id,
    inventory_row_type,
    template_code,
    reference_consumption_status,
    product_join_status,
    product_join_status_reason,
    source_category_value
ORDER BY
    product_decision_gate_id,
    inventory_row_type,
    source_category_value;

\echo '7) No-detail submissions carried as status-only'
SELECT
    template_code,
    observed_lane,
    reference_consumption_status,
    product_readiness_status,
    count(*) AS status_only_rows,
    count(DISTINCT assignment_uid) AS assignments,
    count(DISTINCT submitting_team_uid) AS teams,
    count(DISTINCT observed_org_unit_uid) AS observed_org_units
FROM amdd_inventory_profile_submission_status_only
GROUP BY
    template_code,
    observed_lane,
    reference_consumption_status,
    product_readiness_status
ORDER BY template_code, reference_consumption_status;

\echo '8) Store/team accountability edge profile'
SELECT
    inventory_row_type,
    source_holder_uid AS source_holder,
    destination_holder_uid AS destination_holder,
    count(*) AS rows,
    count(DISTINCT submission_uid) AS submissions,
    count(DISTINCT source_category_value) AS source_categories,
    sum(movement_base_unit_quantity) AS movement_base_unit_quantity_sum
FROM amdd_inventory_profile_detail
WHERE inventory_effect_ready_flag
  AND inventory_row_type IN (
      'store_team_issue_movement',
      'store_team_return_movement'
  )
GROUP BY inventory_row_type, source_holder_uid, destination_holder_uid
ORDER BY inventory_row_type, source_holder, destination_holder;

\echo '9) Contract profile findings'
DROP TABLE IF EXISTS amdd_inventory_profile_findings;
CREATE TEMP TABLE amdd_inventory_profile_findings (
    severity text NOT NULL,
    finding_name text NOT NULL,
    issue_count bigint NOT NULL,
    details text NOT NULL
);

WITH detail_counts AS (
    SELECT
        (SELECT count(*) FROM supply_work.supply_amdd_campaign_observed_detail)
            AS source_rows,
        (SELECT count(*) FROM amdd_inventory_profile_detail) AS profiled_rows
)
INSERT INTO amdd_inventory_profile_findings
SELECT
    'error',
    'detail_row_conservation',
    abs(source_rows - profiled_rows),
    'Every current AMDD observed detail row must be classified by the profile.'
FROM detail_counts
WHERE source_rows <> profiled_rows;

WITH no_detail_counts AS (
    SELECT
        (
            SELECT count(*)
            FROM supply_work.supply_amdd_campaign_observed_submission_status
            WHERE observed_detail_presence_status = 'no_detail_rows'
        ) AS source_rows,
        (
            SELECT count(*)
            FROM amdd_inventory_profile_submission_status_only
        ) AS profiled_rows
)
INSERT INTO amdd_inventory_profile_findings
SELECT
    'error',
    'no_detail_submission_conservation',
    abs(source_rows - profiled_rows),
    'Every no-detail AMDD submission must be carried as status-only.'
FROM no_detail_counts
WHERE source_rows <> profiled_rows;

INSERT INTO amdd_inventory_profile_findings
SELECT
    'error',
    'unclassified_detail_rows',
    count(*),
    'No detail rows should remain outside the accepted contract row types.'
FROM amdd_inventory_profile_detail
WHERE inventory_row_type = 'unclassified_detail'
HAVING count(*) > 0;

INSERT INTO amdd_inventory_profile_findings
SELECT
    'error',
    'ready_target_holder_movement_missing_holder',
    count(*),
    'Ready target-holder movements must have an effect holder.'
FROM amdd_inventory_profile_detail
WHERE inventory_effect_ready_flag
  AND inventory_row_type IN (
      'target_holder_receipt_movement',
      'target_holder_damaged_expired_removal'
  )
  AND effect_holder_uid IS NULL
HAVING count(*) > 0;

INSERT INTO amdd_inventory_profile_findings
SELECT
    'error',
    'ready_stocktake_missing_snapshot_holder',
    count(*),
    'Ready stocktake snapshots must have a snapshot holder.'
FROM amdd_inventory_profile_detail
WHERE inventory_effect_ready_flag
  AND inventory_row_type IN (
      'target_holder_stocktake_snapshot',
      'store_point_stocktake_snapshot'
  )
  AND snapshot_holder_uid IS NULL
HAVING count(*) > 0;

INSERT INTO amdd_inventory_profile_findings
SELECT
    'error',
    'ready_store_team_edge_missing_side',
    count(*),
    'Ready store/team movement edges must preserve source and destination sides.'
FROM amdd_inventory_profile_detail
WHERE inventory_effect_ready_flag
  AND inventory_row_type IN (
      'store_team_issue_movement',
      'store_team_return_movement'
  )
  AND (
      source_holder_uid IS NULL
      OR destination_holder_uid IS NULL
  )
HAVING count(*) > 0;

INSERT INTO amdd_inventory_profile_findings
SELECT
    'error',
    'target_holder_receipt_bad_sign',
    count(*),
    'Ready target-holder receipt movements must have movement_sign = 1.'
FROM amdd_inventory_profile_detail
WHERE inventory_effect_ready_flag
  AND inventory_row_type = 'target_holder_receipt_movement'
  AND movement_sign <> 1
HAVING count(*) > 0;

INSERT INTO amdd_inventory_profile_findings
SELECT
    'error',
    'target_holder_removal_bad_sign',
    count(*),
    'Ready damaged/expired removals must have movement_sign = -1.'
FROM amdd_inventory_profile_detail
WHERE inventory_effect_ready_flag
  AND inventory_row_type = 'target_holder_damaged_expired_removal'
  AND movement_sign <> -1
HAVING count(*) > 0;

INSERT INTO amdd_inventory_profile_findings
SELECT
    'error',
    'stocktake_has_movement_sign',
    count(*),
    'Stocktake snapshot rows must not carry a movement sign.'
FROM amdd_inventory_profile_detail
WHERE inventory_row_type IN (
      'target_holder_stocktake_snapshot',
      'store_point_stocktake_snapshot'
  )
  AND movement_sign IS NOT NULL
HAVING count(*) > 0;

INSERT INTO amdd_inventory_profile_findings
SELECT
    'review',
    'product_issue_detail_rows',
    count(*),
    'Accepted-reference rows with product issue status are carried but not effect-ready.'
FROM amdd_inventory_profile_detail
WHERE inventory_row_type = 'product_issue_detail'
HAVING count(*) > 0;

INSERT INTO amdd_inventory_profile_findings
SELECT
    'review',
    'reference_issue_detail_rows',
    count(*),
    'Reference issue detail rows are carried but not effect-ready.'
FROM amdd_inventory_profile_detail
WHERE inventory_row_type = 'reference_issue_detail'
HAVING count(*) > 0;

INSERT INTO amdd_inventory_profile_findings
SELECT
    'review',
    'warning_ready_rows',
    count(*),
    'valid_with_warning rows are effect/snapshot ready under the accepted contract and keep the warning visible.'
FROM amdd_inventory_profile_detail
WHERE inventory_effect_ready_flag
  AND product_readiness_status = 'valid_with_warning'
HAVING count(*) > 0;

INSERT INTO amdd_inventory_profile_findings
SELECT
    'review',
    'no_detail_status_only_rows',
    count(*),
    'No-detail submissions are carried as status-only and not converted to zero quantities.'
FROM amdd_inventory_profile_submission_status_only
HAVING count(*) > 0;

SELECT
    severity,
    finding_name,
    issue_count,
    details
FROM amdd_inventory_profile_findings
ORDER BY severity, finding_name;
