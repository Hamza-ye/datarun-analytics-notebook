-- Check selected routine stocktake snapshots.

\pset null 'NULL'

\echo '1) Snapshot selection counts'
SELECT
    period_state,
    snapshot_selection_status,
    count(*) AS selected_snapshots,
    count(DISTINCT target_hf_code) AS target_hfs,
    count(DISTINCT product_key) AS products,
    min(business_month) AS min_business_month,
    max(business_month) AS max_business_month,
    sum(selected_snapshot_base_unit_quantity) AS selected_base_unit_quantity
FROM supply_work.supply_routine_stocktake_snapshot_selection
GROUP BY period_state, snapshot_selection_status
ORDER BY period_state, snapshot_selection_status;

\echo '2) Warning visibility'
SELECT
    authority_status,
    target_hf_status,
    business_date_quality_flag,
    duplicate_product_rows_in_submission_flag,
    competing_submission_count > 1 AS has_competing_submissions,
    created_order_disagreement_flag,
    period_state,
    snapshot_selection_status,
    count(*) AS selected_snapshots,
    count(DISTINCT target_hf_code) AS target_hfs
FROM supply_work.supply_routine_stocktake_snapshot_selection
WHERE snapshot_selection_status = 'selected_with_warning'
GROUP BY
    authority_status,
    target_hf_status,
    business_date_quality_flag,
    duplicate_product_rows_in_submission_flag,
    competing_submission_count > 1,
    created_order_disagreement_flag,
    period_state,
    snapshot_selection_status
ORDER BY selected_snapshots DESC;

\echo '3) Blocking stocktake input rows'
SELECT
    q.authority_status,
    q.product_quantity_status,
    q.product_quantity_eligible_flag,
    count(*) AS rows,
    count(DISTINCT q.submission_uid) AS submissions,
    count(DISTINCT q.target_hf_code) AS target_hfs
FROM supply_work.supply_routine_stock_product_quantity_projection q
WHERE q.movement_type = 'stocktake'
  AND (
      q.authority_status NOT IN ('valid', 'valid_with_warning')
      OR q.product_quantity_eligible_flag IS NOT TRUE
  )
GROUP BY
    q.authority_status,
    q.product_quantity_status,
    q.product_quantity_eligible_flag
ORDER BY rows DESC;

\echo '4) Check failures'
DROP TABLE IF EXISTS supply_routine_stocktake_snapshot_check_failures;
CREATE TEMP TABLE supply_routine_stocktake_snapshot_check_failures (
    severity text NOT NULL,
    check_name text NOT NULL,
    issue_count bigint NOT NULL,
    details text NOT NULL
);

WITH grain AS (
    SELECT
        count(*) AS rows,
        count(DISTINCT stocktake_snapshot_selection_key) AS distinct_keys,
        count(DISTINCT (target_hf_code, product_key, business_month))
            AS distinct_grain
    FROM supply_work.supply_routine_stocktake_snapshot_selection
)
INSERT INTO supply_routine_stocktake_snapshot_check_failures
SELECT
    'error',
    'duplicate_snapshot_selection_grain',
    rows - distinct_grain,
    'Selected snapshot grain must be target_hf_code + product_key + business_month.'
FROM grain
WHERE rows <> distinct_grain;

WITH grain AS (
    SELECT
        count(*) AS rows,
        count(DISTINCT stocktake_snapshot_selection_key) AS distinct_keys
    FROM supply_work.supply_routine_stocktake_snapshot_selection
)
INSERT INTO supply_routine_stocktake_snapshot_check_failures
SELECT
    'error',
    'duplicate_snapshot_selection_key',
    rows - distinct_keys,
    'Snapshot selection key must be unique.'
FROM grain
WHERE rows <> distinct_keys;

WITH eligible_groups AS (
    SELECT
        q.target_hf_code,
        q.product_key,
        q.business_month
    FROM supply_work.supply_routine_stock_product_quantity_projection q
    WHERE q.movement_type = 'stocktake'
      AND q.authority_status IN ('valid', 'valid_with_warning')
      AND q.product_quantity_eligible_flag = true
    GROUP BY
        q.target_hf_code,
        q.product_key,
        q.business_month
),
expected AS (
    SELECT count(*) AS rows
    FROM eligible_groups
),
actual AS (
    SELECT count(*) AS rows
    FROM supply_work.supply_routine_stocktake_snapshot_selection
)
INSERT INTO supply_routine_stocktake_snapshot_check_failures
SELECT
    'error',
    'selected_snapshot_row_count_mismatch',
    actual.rows,
    'Selected row count must equal eligible stocktake HF/product/month groups.'
FROM expected
CROSS JOIN actual
WHERE expected.rows <> actual.rows;

WITH missing_required AS (
    SELECT count(*) AS rows
    FROM supply_work.supply_routine_stocktake_snapshot_selection
    WHERE target_hf_code IS NULL
       OR product_key IS NULL
       OR business_month IS NULL
       OR selected_submission_uid IS NULL
       OR selected_root_event_id IS NULL
       OR submission_last_modified_date IS NULL
       OR root_event_created_at IS NULL
       OR selected_snapshot_base_unit_quantity IS NULL
)
INSERT INTO supply_routine_stocktake_snapshot_check_failures
SELECT
    'error',
    'selected_rows_missing_required_values',
    rows,
    'Selected snapshots must carry holder, product, month, selected submission, timestamps, and quantity.'
FROM missing_required
WHERE rows > 0;

WITH source_detail AS (
    SELECT
        q.target_hf_code,
        q.product_key,
        q.business_month,
        q.submission_uid,
        q.parent_event_id,
        q.product_quantity_projection_key,
        q.event_id,
        q.base_unit_quantity,
        o.submission_last_modified_date,
        root.created_at AS root_event_created_at
    FROM supply_work.supply_routine_stock_product_quantity_projection q
    JOIN supply_work.supply_routine_stock_movement_observed_detail o
        ON o.source_row_id = q.observed_work_source_row_id
    LEFT JOIN supply_work.supply_routine_stock_movement_observed_detail root
        ON root.event_id = o.root_event_id
       AND root.row_role = 'root'
    WHERE q.movement_type = 'stocktake'
      AND q.authority_status IN ('valid', 'valid_with_warning')
      AND q.product_quantity_eligible_flag = true
),
submission_snapshot AS (
    SELECT
        target_hf_code,
        product_key,
        business_month,
        submission_uid,
        min(parent_event_id) AS selected_root_event_id,
        sum(base_unit_quantity) AS snapshot_quantity,
        count(*) AS detail_rows,
        array_agg(event_id ORDER BY event_id) AS detail_event_ids,
        min(submission_last_modified_date) AS submission_last_modified_date,
        min(root_event_created_at) AS root_event_created_at
    FROM source_detail
    GROUP BY
        target_hf_code,
        product_key,
        business_month,
        submission_uid
),
ranked AS (
    SELECT
        s.*,
        row_number() OVER (
            PARTITION BY target_hf_code, product_key, business_month
            ORDER BY
                submission_last_modified_date DESC,
                root_event_created_at DESC,
                submission_uid DESC
        ) AS selection_rank
    FROM submission_snapshot s
),
expected AS (
    SELECT *
    FROM ranked
    WHERE selection_rank = 1
),
mismatch AS (
    SELECT count(*) AS rows
    FROM expected e
    JOIN supply_work.supply_routine_stocktake_snapshot_selection a
        ON a.target_hf_code = e.target_hf_code
       AND a.product_key = e.product_key
       AND a.business_month = e.business_month
    WHERE a.selected_submission_uid IS DISTINCT FROM e.submission_uid
       OR a.selected_root_event_id IS DISTINCT FROM e.selected_root_event_id
       OR a.selected_snapshot_base_unit_quantity IS DISTINCT FROM e.snapshot_quantity
       OR a.selected_submission_detail_row_count IS DISTINCT FROM e.detail_rows
       OR a.source_detail_event_ids IS DISTINCT FROM e.detail_event_ids
)
INSERT INTO supply_routine_stocktake_snapshot_check_failures
SELECT
    'error',
    'selected_snapshot_recomputation_mismatch',
    rows,
    'Built selected snapshots must match recomputed modified-date selection.'
FROM mismatch
WHERE rows > 0;

WITH invalid_status AS (
    SELECT count(*) AS rows
    FROM supply_work.supply_routine_stocktake_snapshot_selection
    WHERE snapshot_selection_status NOT IN (
        'selected',
        'selected_with_warning'
    )
)
INSERT INTO supply_routine_stocktake_snapshot_check_failures
SELECT
    'error',
    'invalid_snapshot_selection_status',
    rows,
    'Snapshot selection status must use the accepted vocabulary.'
FROM invalid_status
WHERE rows > 0;

WITH period_mismatch AS (
    SELECT count(*) AS rows
    FROM supply_work.supply_routine_stocktake_snapshot_selection
    WHERE period_state IS DISTINCT FROM (
        CASE
            WHEN business_month >= date_trunc('month', CURRENT_DATE)::date
                THEN 'open'
            ELSE 'closed'
        END
    )
)
INSERT INTO supply_routine_stocktake_snapshot_check_failures
SELECT
    'error',
    'period_state_mismatch',
    rows,
    'Period state must follow the accepted simple calendar rule.'
FROM period_mismatch
WHERE rows > 0;

WITH warning_not_visible AS (
    SELECT count(*) AS rows
    FROM supply_work.supply_routine_stocktake_snapshot_selection
    WHERE snapshot_selection_status <> 'selected_with_warning'
      AND (
          authority_status = 'valid_with_warning'
          OR target_hf_status = 'valid_with_warning'
          OR business_date_quality_flag <> 'OK'
          OR duplicate_product_rows_in_submission_flag
          OR competing_submission_count > 1
          OR created_order_disagreement_flag
          OR period_state = 'open'
      )
)
INSERT INTO supply_routine_stocktake_snapshot_check_failures
SELECT
    'error',
    'warning_conditions_not_visible',
    rows,
    'Any selected snapshot with accepted warning/status conditions must be marked selected_with_warning.'
FROM warning_not_visible
WHERE rows > 0;

WITH blocking_rows AS (
    SELECT count(*) AS rows
    FROM supply_work.supply_routine_stock_product_quantity_projection q
    WHERE q.movement_type = 'stocktake'
      AND (
          q.authority_status NOT IN ('valid', 'valid_with_warning')
          OR q.product_quantity_eligible_flag IS NOT TRUE
          OR q.target_hf_code IS NULL
          OR q.product_key IS NULL
          OR q.base_unit_quantity IS NULL
      )
)
INSERT INTO supply_routine_stocktake_snapshot_check_failures
SELECT
    'error',
    'blocking_stocktake_input_rows',
    rows,
    'Blocking stocktake input rows must be resolved or explicitly decided before snapshot selection is accepted.'
FROM blocking_rows
WHERE rows > 0;

WITH missing_source_keys AS (
    SELECT count(*) AS rows
    FROM supply_work.supply_routine_stocktake_snapshot_selection
    WHERE source_detail_event_ids IS NULL
       OR array_length(source_detail_event_ids, 1) IS NULL
       OR array_length(source_detail_event_ids, 1) = 0
       OR source_product_quantity_projection_keys IS NULL
       OR array_length(source_product_quantity_projection_keys, 1) IS NULL
       OR array_length(source_product_quantity_projection_keys, 1) = 0
)
INSERT INTO supply_routine_stocktake_snapshot_check_failures
SELECT
    'error',
    'selected_rows_missing_source_keys',
    rows,
    'Selected snapshots must retain source event and product quantity projection keys.'
FROM missing_source_keys
WHERE rows > 0;

SELECT
    severity,
    check_name,
    issue_count,
    details
FROM supply_routine_stocktake_snapshot_check_failures
ORDER BY severity, check_name;

DO $$
BEGIN
    IF EXISTS (
        SELECT 1
        FROM supply_routine_stocktake_snapshot_check_failures
        WHERE severity = 'error'
    ) THEN
        RAISE EXCEPTION 'Supply routine stocktake snapshot selection check failed';
    END IF;
END $$;
