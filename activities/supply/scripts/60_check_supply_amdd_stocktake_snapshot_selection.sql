-- Check selected AMDD stocktake snapshots.

\pset null 'NULL'
\pset pager off

\echo '1) Selected snapshot summary'
SELECT
    stocktake_holder_role,
    snapshot_selection_status,
    count(*) AS selected_snapshots,
    count(DISTINCT stocktake_holder_uid) AS holders,
    count(DISTINCT product_key) AS products,
    sum(selected_snapshot_base_unit_quantity)
        AS selected_snapshot_base_unit_quantity,
    count(*) FILTER (WHERE competing_submission_warning_flag)
        AS selected_with_competing_submissions,
    count(*) FILTER (WHERE warning_ready_flag)
        AS selected_with_warning_ready_gate,
    count(*) FILTER (WHERE planned_window_warning_flag)
        AS selected_outside_planned_window,
    count(*) FILTER (WHERE repeated_target_holder_submission_flag)
        AS selected_with_repeated_target_holder
FROM supply_work.supply_amdd_stocktake_snapshot_selection
GROUP BY
    stocktake_holder_role,
    snapshot_selection_status
ORDER BY
    stocktake_holder_role,
    snapshot_selection_status;

\echo '2) Source evidence summary'
SELECT
    stocktake_holder_role,
    submission_selection_status,
    selected_snapshot_flag,
    count(*) AS submission_snapshots,
    count(DISTINCT stocktake_snapshot_selection_key) AS holder_product_groups,
    count(DISTINCT stocktake_holder_uid) AS holders,
    sum(submission_snapshot_base_unit_quantity)
        AS submission_snapshot_base_unit_quantity,
    count(*) FILTER (WHERE warning_ready_flag)
        AS warning_ready_submission_snapshots,
    count(*) FILTER (WHERE source_date_window_status <> 'in_planned_activity_window')
        AS outside_planned_window_submission_snapshots
FROM supply_work.supply_amdd_stocktake_snapshot_selection_source
GROUP BY
    stocktake_holder_role,
    submission_selection_status,
    selected_snapshot_flag
ORDER BY
    stocktake_holder_role,
    selected_snapshot_flag DESC,
    submission_selection_status;

\echo '3) No-detail stocktake submissions remain upstream status-only'
SELECT
    template_code,
    reference_consumption_status,
    product_readiness_status,
    count(*) AS status_only_rows,
    count(DISTINCT submission_uid) AS submissions
FROM supply_work.supply_amdd_inventory_accountability_handoff
WHERE source_row_grain = 'submission_status_only'
  AND template_code = 'wh_stocktake_901'
GROUP BY
    template_code,
    reference_consumption_status,
    product_readiness_status
ORDER BY
    reference_consumption_status,
    product_readiness_status;

\echo '4) Check findings'
DROP TABLE IF EXISTS pg_temp.supply_amdd_stocktake_snapshot_selection_check_findings;
CREATE TEMP TABLE supply_amdd_stocktake_snapshot_selection_check_findings (
    severity text NOT NULL,
    check_name text NOT NULL,
    issue_count bigint NOT NULL,
    details text NOT NULL
);

WITH grain AS (
    SELECT
        count(*) AS rows,
        count(DISTINCT stocktake_snapshot_selection_key) AS distinct_keys,
        count(DISTINCT (
            stocktake_holder_role,
            stocktake_holder_uid,
            product_key,
            base_unit_key
        )) AS distinct_grain
    FROM supply_work.supply_amdd_stocktake_snapshot_selection
)
INSERT INTO supply_amdd_stocktake_snapshot_selection_check_findings
SELECT
    'error',
    'duplicate_selected_snapshot_key_or_grain',
    rows - LEAST(distinct_keys, distinct_grain),
    'Selected AMDD stocktake grain and key must be unique.'
FROM grain
WHERE rows <> distinct_keys
   OR rows <> distinct_grain;

WITH source_grain AS (
    SELECT
        count(*) AS rows,
        count(DISTINCT stocktake_snapshot_selection_source_key) AS distinct_keys,
        count(DISTINCT (
            stocktake_holder_role,
            stocktake_holder_uid,
            product_key,
            base_unit_key,
            submission_uid
        )) AS distinct_grain
    FROM supply_work.supply_amdd_stocktake_snapshot_selection_source
)
INSERT INTO supply_amdd_stocktake_snapshot_selection_check_findings
SELECT
    'error',
    'duplicate_source_evidence_key_or_grain',
    rows - LEAST(distinct_keys, distinct_grain),
    'AMDD stocktake source evidence grain and key must be unique.'
FROM source_grain
WHERE rows <> distinct_keys
   OR rows <> distinct_grain;

WITH eligible_groups AS (
    SELECT
        CASE
            WHEN inventory_row_type = 'target_holder_stocktake_snapshot'
                THEN 'target_holder'
            WHEN inventory_row_type = 'store_point_stocktake_snapshot'
                THEN 'store_point'
        END AS stocktake_holder_role,
        snapshot_holder_uid AS stocktake_holder_uid,
        product_key,
        base_unit_key
    FROM supply_work.supply_amdd_inventory_accountability_handoff
    WHERE source_row_grain = 'detail'
      AND inventory_row_type IN (
          'target_holder_stocktake_snapshot',
          'store_point_stocktake_snapshot'
      )
      AND inventory_effect_ready_flag
      AND snapshot_base_unit_quantity IS NOT NULL
      AND snapshot_holder_uid IS NOT NULL
      AND product_key IS NOT NULL
      AND base_unit_key IS NOT NULL
    GROUP BY
        CASE
            WHEN inventory_row_type = 'target_holder_stocktake_snapshot'
                THEN 'target_holder'
            WHEN inventory_row_type = 'store_point_stocktake_snapshot'
                THEN 'store_point'
        END,
        snapshot_holder_uid,
        product_key,
        base_unit_key
),
expected AS (
    SELECT count(*) AS rows
    FROM eligible_groups
),
actual AS (
    SELECT count(*) AS rows
    FROM supply_work.supply_amdd_stocktake_snapshot_selection
)
INSERT INTO supply_amdd_stocktake_snapshot_selection_check_findings
SELECT
    'error',
    'selected_snapshot_row_count_mismatch',
    actual.rows,
    'Selected rows must equal eligible AMDD stocktake holder/product/base-unit groups.'
FROM expected
CROSS JOIN actual
WHERE expected.rows <> actual.rows;

WITH eligible_submissions AS (
    SELECT
        CASE
            WHEN inventory_row_type = 'target_holder_stocktake_snapshot'
                THEN 'target_holder'
            WHEN inventory_row_type = 'store_point_stocktake_snapshot'
                THEN 'store_point'
        END AS stocktake_holder_role,
        snapshot_holder_uid AS stocktake_holder_uid,
        product_key,
        base_unit_key,
        submission_uid
    FROM supply_work.supply_amdd_inventory_accountability_handoff
    WHERE source_row_grain = 'detail'
      AND inventory_row_type IN (
          'target_holder_stocktake_snapshot',
          'store_point_stocktake_snapshot'
      )
      AND inventory_effect_ready_flag
      AND snapshot_base_unit_quantity IS NOT NULL
      AND snapshot_holder_uid IS NOT NULL
      AND product_key IS NOT NULL
      AND base_unit_key IS NOT NULL
    GROUP BY
        CASE
            WHEN inventory_row_type = 'target_holder_stocktake_snapshot'
                THEN 'target_holder'
            WHEN inventory_row_type = 'store_point_stocktake_snapshot'
                THEN 'store_point'
        END,
        snapshot_holder_uid,
        product_key,
        base_unit_key,
        submission_uid
),
expected AS (
    SELECT count(*) AS rows
    FROM eligible_submissions
),
actual AS (
    SELECT count(*) AS rows
    FROM supply_work.supply_amdd_stocktake_snapshot_selection_source
)
INSERT INTO supply_amdd_stocktake_snapshot_selection_check_findings
SELECT
    'error',
    'source_evidence_row_count_mismatch',
    actual.rows,
    'Source evidence rows must equal eligible submission-level AMDD stocktake snapshots.'
FROM expected
CROSS JOIN actual
WHERE expected.rows <> actual.rows;

WITH detail AS (
    SELECT
        h.*,
        CASE
            WHEN h.inventory_row_type = 'target_holder_stocktake_snapshot'
                THEN 'target_holder'
            WHEN h.inventory_row_type = 'store_point_stocktake_snapshot'
                THEN 'store_point'
        END AS stocktake_holder_role,
        h.snapshot_holder_uid AS stocktake_holder_uid,
        NULLIF(btrim(h.source_business_date_text), '') AS source_business_date_clean,
        CASE
            WHEN NULLIF(btrim(h.source_business_date_text), '') IS NULL
                THEN NULL::date
            WHEN btrim(h.source_business_date_text) ~ '^[0-9]{4}-[0-9]{2}-[0-9]{2}$'
                THEN to_date(btrim(h.source_business_date_text), 'YYYY-MM-DD')
            WHEN btrim(h.source_business_date_text) ~ '^[0-9]{2}/[0-9]{2}/[0-9]{4}$'
                THEN to_date(btrim(h.source_business_date_text), 'DD/MM/YYYY')
            WHEN btrim(h.source_business_date_text) ~ '^[0-9]{2}-[0-9]{2}-[0-9]{4}$'
                THEN to_date(btrim(h.source_business_date_text), 'DD-MM-YYYY')
            ELSE NULL::date
        END AS source_business_date,
        CASE
            WHEN NULLIF(btrim(h.source_business_date_text), '') IS NULL
                THEN 'missing_source_business_date'
            WHEN btrim(h.source_business_date_text) ~ '^[0-9]{4}-[0-9]{2}-[0-9]{2}$'
                THEN 'parsed_yyyy_mm_dd'
            WHEN btrim(h.source_business_date_text) ~ '^[0-9]{2}/[0-9]{2}/[0-9]{4}$'
                THEN 'parsed_dd_mm_yyyy_slash'
            WHEN btrim(h.source_business_date_text) ~ '^[0-9]{2}-[0-9]{2}-[0-9]{4}$'
                THEN 'parsed_dd_mm_yyyy_dash'
            ELSE 'unparsed_source_business_date'
        END AS source_business_date_parse_status
    FROM supply_work.supply_amdd_inventory_accountability_handoff h
    WHERE h.source_row_grain = 'detail'
      AND h.inventory_row_type IN (
          'target_holder_stocktake_snapshot',
          'store_point_stocktake_snapshot'
      )
      AND h.inventory_effect_ready_flag
      AND h.snapshot_base_unit_quantity IS NOT NULL
      AND h.snapshot_holder_uid IS NOT NULL
      AND h.product_key IS NOT NULL
      AND h.base_unit_key IS NOT NULL
),
submission_snapshot AS (
    SELECT
        stocktake_holder_role,
        stocktake_holder_uid,
        product_key,
        base_unit_key,
        submission_uid,
        min(amdd_observed_submission_key) AS amdd_observed_submission_key,
        min(template_uid) AS template_uid,
        min(template_code) AS template_code,
        min(product_family) AS product_family,
        min(source_business_date_clean) AS min_source_business_date_text,
        max(source_business_date_clean) AS max_source_business_date_text,
        count(DISTINCT source_business_date_clean)
            FILTER (WHERE source_business_date_clean IS NOT NULL)
            AS source_business_date_text_count,
        min(source_business_date) AS min_source_business_date,
        max(source_business_date) AS max_source_business_date,
        count(DISTINCT source_business_date)
            FILTER (WHERE source_business_date IS NOT NULL)
            AS parsed_source_business_date_count,
        min(source_business_date_parse_status)
            FILTER (
                WHERE source_business_date_parse_status <> 'parsed_yyyy_mm_dd'
            ) AS source_business_date_warning_status,
        min(submission_created_date) AS submission_created_date,
        min(submission_last_modified_date) AS submission_last_modified_date,
        max(event_created_at) AS last_detail_event_created_at,
        count(*) AS detail_rows,
        count(DISTINCT event_id) AS detail_events,
        bool_or(inventory_effect_status = 'ready_with_warning')
            AS warning_ready_flag,
        count(*) FILTER (WHERE inventory_effect_status = 'ready_with_warning')
            AS warning_detail_rows,
        min(product_decision_gate_id) FILTER (
            WHERE product_decision_gate_id IS NOT NULL
        ) AS product_decision_gate_id,
        count(DISTINCT source_category_value) AS source_category_count,
        string_agg(DISTINCT source_category_value, ', '
            ORDER BY source_category_value) AS source_category_values,
        sum(snapshot_base_unit_quantity) AS submission_snapshot_base_unit_quantity,
        array_agg(inventory_accountability_handoff_key
            ORDER BY inventory_accountability_handoff_key)
            AS source_handoff_keys,
        array_agg(event_id ORDER BY event_id)
            FILTER (WHERE event_id IS NOT NULL) AS source_event_ids,
        array_agg(amdd_observed_detail_key ORDER BY amdd_observed_detail_key)
            FILTER (WHERE amdd_observed_detail_key IS NOT NULL)
            AS source_observed_detail_keys
    FROM detail
    GROUP BY
        stocktake_holder_role,
        stocktake_holder_uid,
        product_key,
        base_unit_key,
        submission_uid
),
ranked AS (
    SELECT
        s.*,
        count(*) OVER (
            PARTITION BY
                stocktake_holder_role,
                stocktake_holder_uid,
                product_key,
                base_unit_key
        ) AS competing_submission_count,
        row_number() OVER (
            PARTITION BY
                stocktake_holder_role,
                stocktake_holder_uid,
                product_key,
                base_unit_key
            ORDER BY
                max_source_business_date DESC NULLS LAST,
                submission_last_modified_date DESC NULLS LAST,
                last_detail_event_created_at DESC NULLS LAST,
                submission_uid DESC
        ) AS source_date_selection_rank,
        first_value(submission_uid) OVER (
            PARTITION BY
                stocktake_holder_role,
                stocktake_holder_uid,
                product_key,
                base_unit_key
            ORDER BY
                max_source_business_date DESC NULLS LAST,
                submission_last_modified_date DESC NULLS LAST,
                last_detail_event_created_at DESC NULLS LAST,
                submission_uid DESC
        ) AS selected_submission_uid
    FROM submission_snapshot s
),
expected AS (
    SELECT *
    FROM ranked
    WHERE source_date_selection_rank = 1
),
mismatch AS (
    SELECT count(*) AS rows
    FROM expected e
    JOIN supply_work.supply_amdd_stocktake_snapshot_selection a
        ON a.stocktake_holder_role = e.stocktake_holder_role
       AND a.stocktake_holder_uid = e.stocktake_holder_uid
       AND a.product_key = e.product_key
       AND a.base_unit_key = e.base_unit_key
    WHERE a.selected_submission_uid IS DISTINCT FROM e.submission_uid
       OR a.selected_amdd_observed_submission_key
            IS DISTINCT FROM e.amdd_observed_submission_key
       OR a.selected_snapshot_base_unit_quantity
            IS DISTINCT FROM e.submission_snapshot_base_unit_quantity
       OR a.selected_submission_detail_rows IS DISTINCT FROM e.detail_rows
       OR a.selected_submission_detail_events IS DISTINCT FROM e.detail_events
       OR a.selected_source_handoff_keys IS DISTINCT FROM e.source_handoff_keys
       OR a.selected_source_event_ids IS DISTINCT FROM e.source_event_ids
       OR a.selected_source_observed_detail_keys
            IS DISTINCT FROM e.source_observed_detail_keys
)
INSERT INTO supply_amdd_stocktake_snapshot_selection_check_findings
SELECT
    'error',
    'selected_snapshot_recomputation_mismatch',
    rows,
    'Built selected AMDD stocktake snapshots must match recomputed source-date selection.'
FROM mismatch
WHERE rows > 0;

WITH invalid_status AS (
    SELECT count(*) AS rows
    FROM supply_work.supply_amdd_stocktake_snapshot_selection
    WHERE snapshot_selection_status NOT IN (
        'selected',
        'selected_with_warning'
    )
)
INSERT INTO supply_amdd_stocktake_snapshot_selection_check_findings
SELECT
    'error',
    'invalid_snapshot_selection_status',
    rows,
    'Snapshot selection status must use the accepted vocabulary.'
FROM invalid_status
WHERE rows > 0;

WITH selected_source_count AS (
    SELECT
        stocktake_snapshot_selection_key,
        count(*) FILTER (WHERE selected_snapshot_flag) AS selected_sources
    FROM supply_work.supply_amdd_stocktake_snapshot_selection_source
    GROUP BY stocktake_snapshot_selection_key
),
bad AS (
    SELECT count(*) AS rows
    FROM selected_source_count
    WHERE selected_sources <> 1
)
INSERT INTO supply_amdd_stocktake_snapshot_selection_check_findings
SELECT
    'error',
    'source_evidence_missing_one_selected_submission',
    rows,
    'Every selected snapshot group must have exactly one selected source row.'
FROM bad
WHERE rows > 0;

WITH warning_not_visible AS (
    SELECT count(*) AS rows
    FROM supply_work.supply_amdd_stocktake_snapshot_selection
    WHERE snapshot_selection_status <> 'selected_with_warning'
      AND (
          warning_ready_flag
          OR product_decision_gate_id IS NOT NULL
          OR source_business_date_issue_flag
          OR competing_submission_warning_flag
          OR source_date_ordering_disagreement_flag
          OR duplicate_detail_rows_in_selected_submission_flag
          OR planned_window_warning_flag
          OR repeated_target_holder_submission_flag
      )
)
INSERT INTO supply_amdd_stocktake_snapshot_selection_check_findings
SELECT
    'error',
    'warning_conditions_not_visible',
    rows,
    'Selected snapshots with warning conditions must be selected_with_warning.'
FROM warning_not_visible
WHERE rows > 0;

WITH warning_detail AS (
    SELECT count(*) AS rows
    FROM supply_work.supply_amdd_inventory_accountability_handoff
    WHERE source_row_grain = 'detail'
      AND inventory_row_type IN (
          'target_holder_stocktake_snapshot',
          'store_point_stocktake_snapshot'
      )
      AND inventory_effect_ready_flag
      AND inventory_effect_status = 'ready_with_warning'
),
source_warning AS (
    SELECT COALESCE(sum(warning_detail_rows), 0)::bigint AS rows
    FROM supply_work.supply_amdd_stocktake_snapshot_selection_source
),
mismatch AS (
    SELECT source_warning.rows AS rows
    FROM warning_detail
    CROSS JOIN source_warning
    WHERE warning_detail.rows <> source_warning.rows
)
INSERT INTO supply_amdd_stocktake_snapshot_selection_check_findings
SELECT
    'error',
    'warning_ready_detail_rows_not_conserved',
    rows,
    'Warning-ready stocktake detail rows must remain eligible and visible in source evidence.'
FROM mismatch;

WITH competing AS (
    SELECT
        stocktake_holder_role,
        stocktake_holder_uid,
        product_key,
        base_unit_key,
        count(DISTINCT submission_uid) AS submissions
    FROM supply_work.supply_amdd_stocktake_snapshot_selection_source
    GROUP BY
        stocktake_holder_role,
        stocktake_holder_uid,
        product_key,
        base_unit_key
    HAVING count(DISTINCT submission_uid) > 1
),
not_visible AS (
    SELECT count(*) AS rows
    FROM competing c
    JOIN supply_work.supply_amdd_stocktake_snapshot_selection a
        ON a.stocktake_holder_role = c.stocktake_holder_role
       AND a.stocktake_holder_uid = c.stocktake_holder_uid
       AND a.product_key = c.product_key
       AND a.base_unit_key = c.base_unit_key
    WHERE NOT a.competing_submission_warning_flag
       OR a.snapshot_selection_status <> 'selected_with_warning'
       OR a.non_selected_submission_count <> c.submissions - 1
)
INSERT INTO supply_amdd_stocktake_snapshot_selection_check_findings
SELECT
    'error',
    'competing_submissions_not_visible',
    rows,
    'Competing holder/product submissions must be warning-visible and retain non-selected source evidence.'
FROM not_visible
WHERE rows > 0;

WITH source_no_detail AS (
    SELECT DISTINCT submission_uid
    FROM supply_work.supply_amdd_inventory_accountability_handoff
    WHERE source_row_grain = 'submission_status_only'
      AND template_code = 'wh_stocktake_901'
),
selected_match AS (
    SELECT count(*) AS rows
    FROM source_no_detail nd
    JOIN supply_work.supply_amdd_stocktake_snapshot_selection a
        ON a.selected_submission_uid = nd.submission_uid
),
source_match AS (
    SELECT count(*) AS rows
    FROM source_no_detail nd
    JOIN supply_work.supply_amdd_stocktake_snapshot_selection_source s
        ON s.submission_uid = nd.submission_uid
),
bad AS (
    SELECT selected_match.rows + source_match.rows AS rows
    FROM selected_match
    CROSS JOIN source_match
)
INSERT INTO supply_amdd_stocktake_snapshot_selection_check_findings
SELECT
    'error',
    'no_detail_stocktake_submissions_selected',
    rows,
    'No-detail stocktake submissions must remain status-only and must not become zero snapshots.'
FROM bad
WHERE rows > 0;

WITH role_collapse AS (
    SELECT count(*) AS rows
    FROM (
        SELECT
            stocktake_holder_uid,
            product_key,
            base_unit_key,
            count(DISTINCT stocktake_holder_role) AS role_count,
            count(*) AS rows
        FROM supply_work.supply_amdd_stocktake_snapshot_selection
        GROUP BY
            stocktake_holder_uid,
            product_key,
            base_unit_key
    ) g
    WHERE role_count > 1
      AND rows <> role_count
)
INSERT INTO supply_amdd_stocktake_snapshot_selection_check_findings
SELECT
    'error',
    'holder_roles_collapsed_or_duplicated',
    rows,
    'Target-holder and store-point snapshots must remain separate holder-role grains.'
FROM role_collapse
WHERE rows > 0;

WITH missing_required AS (
    SELECT count(*) AS rows
    FROM supply_work.supply_amdd_stocktake_snapshot_selection
    WHERE stocktake_holder_role IS NULL
       OR stocktake_holder_uid IS NULL
       OR product_key IS NULL
       OR base_unit_key IS NULL
       OR selected_submission_uid IS NULL
       OR selected_snapshot_base_unit_quantity IS NULL
       OR selected_source_handoff_keys IS NULL
       OR cardinality(selected_source_handoff_keys) = 0
)
INSERT INTO supply_amdd_stocktake_snapshot_selection_check_findings
SELECT
    'error',
    'selected_rows_missing_required_values',
    rows,
    'Selected snapshots must carry holder, product, selected submission, quantity, and source handoff lineage.'
FROM missing_required
WHERE rows > 0;

WITH source_status_issue AS (
    SELECT count(*) AS rows
    FROM supply_work.supply_amdd_stocktake_snapshot_selection_source
    WHERE submission_selection_status NOT IN (
        'selected_submission_snapshot',
        'non_selected_source_evidence'
    )
       OR selected_snapshot_flag IS DISTINCT FROM
          (submission_selection_status = 'selected_submission_snapshot')
)
INSERT INTO supply_amdd_stocktake_snapshot_selection_check_findings
SELECT
    'error',
    'invalid_source_selection_status',
    rows,
    'Source evidence status must identify selected versus non-selected submission snapshots.'
FROM source_status_issue
WHERE rows > 0;

WITH review_rows AS (
    SELECT
        'review'::text AS severity,
        'selected_with_warning_rows'::text AS check_name,
        count(*) AS issue_count,
        'Selected snapshots with warning conditions remain usable but visible.'
            AS details
    FROM supply_work.supply_amdd_stocktake_snapshot_selection
    WHERE snapshot_selection_status = 'selected_with_warning'
    HAVING count(*) > 0
    UNION ALL
    SELECT
        'review',
        'non_selected_source_evidence_rows',
        count(*),
        'Non-selected submission snapshots are retained as source evidence.'
    FROM supply_work.supply_amdd_stocktake_snapshot_selection_source
    WHERE NOT selected_snapshot_flag
    HAVING count(*) > 0
    UNION ALL
    SELECT
        'review',
        'stocktake_no_detail_status_only_rows',
        count(*),
        'No-detail stocktake submissions remain upstream status-only.'
    FROM supply_work.supply_amdd_inventory_accountability_handoff
    WHERE source_row_grain = 'submission_status_only'
      AND template_code = 'wh_stocktake_901'
    HAVING count(*) > 0
)
INSERT INTO supply_amdd_stocktake_snapshot_selection_check_findings
SELECT *
FROM review_rows;

SELECT
    severity,
    check_name,
    issue_count,
    details
FROM supply_amdd_stocktake_snapshot_selection_check_findings
ORDER BY
    CASE severity WHEN 'error' THEN 1 WHEN 'review' THEN 2 ELSE 3 END,
    check_name;

DO $$
BEGIN
    IF EXISTS (
        SELECT 1
        FROM supply_amdd_stocktake_snapshot_selection_check_findings
        WHERE severity = 'error'
    ) THEN
        RAISE EXCEPTION 'AMDD stocktake snapshot selection check failed';
    END IF;
END $$;
