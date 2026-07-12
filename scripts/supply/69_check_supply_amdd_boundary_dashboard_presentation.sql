-- Check the AMDD boundary dashboard presentation layer.

\pset null 'NULL'
\pset pager off

\echo '1) First-look stock-position summary'
SELECT
    dashboard_first_look_bucket,
    stock_position_status,
    dashboard_first_look_label,
    count(*) AS rows,
    count(DISTINCT stock_org_unit_uid) AS holders,
    count(DISTINCT product_key) AS products,
    sum(current_snapshot_base_unit_quantity) AS current_stock_quantity,
    sum(boundary_available_base_unit_quantity) AS boundary_available_quantity,
    sum(open_issue_class_count) AS open_issue_class_rows
FROM supply_work.supply_amdd_boundary_stock_position_dashboard
GROUP BY
    dashboard_first_look_bucket,
    stock_position_status,
    dashboard_first_look_label
ORDER BY
    min(dashboard_priority_rank),
    dashboard_first_look_bucket,
    stock_position_status;

\echo '2) Monthly stock risk summary'
SELECT
    business_month,
    count(*) AS stock_position_rows,
    count(DISTINCT stock_org_unit_uid) AS holders,
    count(*) FILTER (WHERE stock_position_status = 'stockout')
        AS stockout_rows,
    count(DISTINCT stock_org_unit_uid) FILTER (
        WHERE stock_position_status = 'stockout'
    ) AS stockout_holders,
    count(*) FILTER (WHERE stock_position_status = 'near_stockout')
        AS near_stockout_rows,
    count(DISTINCT stock_org_unit_uid) FILTER (
        WHERE stock_position_status = 'near_stockout'
    ) AS near_stockout_holders,
    count(*) FILTER (
        WHERE dashboard_first_look_bucket = 'needs_boundary_investigation'
    ) AS boundary_investigation_rows,
    count(*) FILTER (
        WHERE dashboard_first_look_bucket = 'needs_reference_product_review'
    ) AS reference_product_review_rows
FROM supply_work.supply_amdd_boundary_stock_position_dashboard
GROUP BY business_month
ORDER BY business_month;

\echo '3) MU summary'
SELECT
    business_month,
    target_route_mu_context_status,
    dashboard_mu_name,
    count(*) AS mu_product_rows,
    sum(stock_holders) AS holder_product_rows,
    sum(stockout_holders) AS stockout_holders,
    sum(near_stockout_holders) AS near_stockout_holders,
    sum(current_stock_quantity) AS current_stock_quantity
FROM supply_work.supply_amdd_boundary_mu_stock_summary_dashboard
GROUP BY
    business_month,
    target_route_mu_context_status,
    dashboard_mu_name
ORDER BY
    business_month,
    target_route_mu_context_status,
    dashboard_mu_name;

\echo '4) Open issue rows vs first-look stock rows'
SELECT
    count(*) AS stock_position_rows,
    count(*) FILTER (WHERE open_issue_class_count > 0)
        AS stock_position_rows_with_open_issue,
    sum(open_issue_class_count) AS open_issue_class_rows,
    sum(critical_issue_class_count) AS critical_issue_class_rows,
    sum(warning_issue_class_count) AS warning_issue_class_rows,
    sum(review_issue_class_count) AS review_issue_class_rows
FROM supply_work.supply_amdd_boundary_stock_position_dashboard;

\echo '5) Check findings'
DROP TABLE IF EXISTS pg_temp.supply_amdd_boundary_dashboard_findings;
CREATE TEMP TABLE supply_amdd_boundary_dashboard_findings (
    severity text NOT NULL,
    check_name text NOT NULL,
    issue_count bigint NOT NULL,
    details text NOT NULL
);

WITH expected AS (
    SELECT count(*) AS rows
    FROM supply_work.supply_amdd_routine_boundary_reporting_projection
),
actual AS (
    SELECT count(*) AS rows
    FROM supply_work.supply_amdd_boundary_stock_position_dashboard
)
INSERT INTO supply_amdd_boundary_dashboard_findings
SELECT
    'error',
    'stock_position_row_count_not_conserved',
    abs(expected.rows - actual.rows),
    'Task39 stock-position rows must preserve one row per Task37 projection row.'
FROM expected
CROSS JOIN actual
WHERE expected.rows <> actual.rows;

WITH grain AS (
    SELECT
        count(*) AS rows,
        count(DISTINCT stock_position_dashboard_key) AS distinct_keys,
        count(DISTINCT (
            activity_uid,
            stock_org_unit_uid,
            target_hf_code,
            product_key,
            base_unit_key,
            previous_business_month,
            business_month
        )) AS distinct_grain
    FROM supply_work.supply_amdd_boundary_stock_position_dashboard
)
INSERT INTO supply_amdd_boundary_dashboard_findings
SELECT
    'error',
    'stock_position_duplicate_key_or_grain',
    rows - LEAST(distinct_keys, distinct_grain),
    'Task39 stock-position key and grain must be unique.'
FROM grain
WHERE rows <> distinct_keys
   OR rows <> distinct_grain;

WITH issue_expected AS (
    SELECT
        reporting_projection_key,
        count(*) AS issue_class_row_count,
        count(*) FILTER (
            WHERE issue_workflow_status = 'open_analytics_issue'
        ) AS open_issue_class_count,
        count(*) FILTER (WHERE issue_severity = 'critical')
            AS critical_issue_class_count,
        count(*) FILTER (WHERE issue_severity = 'warning')
            AS warning_issue_class_count,
        count(*) FILTER (WHERE issue_severity = 'review')
            AS review_issue_class_count,
        count(*) FILTER (
            WHERE issue_workflow_status = 'context_visible'
        ) AS context_issue_class_count
    FROM supply_work.supply_amdd_routine_boundary_issue_queue
    GROUP BY reporting_projection_key
),
issue_mismatch AS (
    SELECT count(*) AS rows
    FROM supply_work.supply_amdd_boundary_stock_position_dashboard p
    LEFT JOIN issue_expected e
        ON e.reporting_projection_key = p.reporting_projection_key
    WHERE p.issue_class_row_count IS DISTINCT FROM
            COALESCE(e.issue_class_row_count, 0)
       OR p.open_issue_class_count IS DISTINCT FROM
            COALESCE(e.open_issue_class_count, 0)
       OR p.critical_issue_class_count IS DISTINCT FROM
            COALESCE(e.critical_issue_class_count, 0)
       OR p.warning_issue_class_count IS DISTINCT FROM
            COALESCE(e.warning_issue_class_count, 0)
       OR p.review_issue_class_count IS DISTINCT FROM
            COALESCE(e.review_issue_class_count, 0)
       OR p.context_issue_class_count IS DISTINCT FROM
            COALESCE(e.context_issue_class_count, 0)
)
INSERT INTO supply_amdd_boundary_dashboard_findings
SELECT
    'error',
    'issue_counts_not_conserved',
    rows,
    'Task39 issue-class counts must match Task37 issue queue aggregated to projection grain.'
FROM issue_mismatch
WHERE rows > 0;

WITH stockout_since_mismatch AS (
    SELECT count(*) AS rows
    FROM supply_work.supply_amdd_boundary_stock_position_dashboard
    WHERE (
        stock_position_status = 'stockout'
        AND (
            stockout_since_business_month IS NULL
            OR stockout_months_in_current_run IS NULL
        )
    )
       OR (
        stock_position_status <> 'stockout'
        AND (
            stockout_since_business_month IS NOT NULL
            OR stockout_since_date IS NOT NULL
            OR stockout_months_in_current_run IS NOT NULL
        )
    )
)
INSERT INTO supply_amdd_boundary_dashboard_findings
SELECT
    'error',
    'stockout_since_status_mismatch',
    rows,
    'Stockout-since fields must be populated only for current stockout rows.'
FROM stockout_since_mismatch
WHERE rows > 0;

WITH firstlook_mismatch AS (
    SELECT count(*) AS rows
    FROM supply_work.supply_amdd_boundary_stock_position_dashboard
    WHERE dashboard_first_look_bucket IS NULL
       OR dashboard_priority_rank IS NULL
       OR dashboard_first_look_label IS NULL
       OR dashboard_drill_lane IS NULL
       OR stock_position_status IS NULL
)
INSERT INTO supply_amdd_boundary_dashboard_findings
SELECT
    'error',
    'firstlook_fields_missing',
    rows,
    'Task39 dashboard navigation fields must be populated.'
FROM firstlook_mismatch
WHERE rows > 0;

WITH grain AS (
    SELECT
        count(*) AS rows,
        count(DISTINCT mu_stock_summary_dashboard_key) AS distinct_keys,
        count(DISTINCT (
            activity_uid,
            COALESCE(target_route_mu_org_unit_uid, '<null>'),
            target_route_mu_context_status,
            product_key,
            base_unit_key,
            business_month
        )) AS distinct_grain
    FROM supply_work.supply_amdd_boundary_mu_stock_summary_dashboard
)
INSERT INTO supply_amdd_boundary_dashboard_findings
SELECT
    'error',
    'mu_summary_duplicate_key_or_grain',
    rows - LEAST(distinct_keys, distinct_grain),
    'Task39 MU summary key and grain must be unique.'
FROM grain
WHERE rows <> distinct_keys
   OR rows <> distinct_grain;

WITH expected AS (
    SELECT
        activity_uid,
        COALESCE(target_route_mu_org_unit_uid, '<null>')
            AS target_route_mu_org_unit_uid_key,
        target_route_mu_context_status,
        product_key,
        base_unit_key,
        business_month,
        count(*) AS rows
    FROM supply_work.supply_amdd_boundary_stock_position_dashboard
    GROUP BY
        activity_uid,
        COALESCE(target_route_mu_org_unit_uid, '<null>'),
        target_route_mu_context_status,
        product_key,
        base_unit_key,
        business_month
),
actual AS (
    SELECT
        activity_uid,
        COALESCE(target_route_mu_org_unit_uid, '<null>')
            AS target_route_mu_org_unit_uid_key,
        target_route_mu_context_status,
        product_key,
        base_unit_key,
        business_month,
        stock_position_rows AS rows
    FROM supply_work.supply_amdd_boundary_mu_stock_summary_dashboard
),
summary_mismatch AS (
    SELECT count(*) AS rows
    FROM expected e
    FULL OUTER JOIN actual a
        ON a.activity_uid = e.activity_uid
       AND a.target_route_mu_org_unit_uid_key =
            e.target_route_mu_org_unit_uid_key
       AND a.target_route_mu_context_status =
            e.target_route_mu_context_status
       AND a.product_key = e.product_key
       AND a.base_unit_key = e.base_unit_key
       AND a.business_month = e.business_month
    WHERE COALESCE(e.rows, -1) <> COALESCE(a.rows, -1)
)
INSERT INTO supply_amdd_boundary_dashboard_findings
SELECT
    'error',
    'mu_summary_rows_not_conserved',
    rows,
    'Task39 MU summary row counts must reconcile to stock-position rows.'
FROM summary_mismatch
WHERE rows > 0;

WITH trace_key_mismatch AS (
    SELECT count(*) AS rows
    FROM supply_work.supply_amdd_boundary_stock_position_dashboard p
    LEFT JOIN supply_work.supply_amdd_routine_boundary_reporting_projection r
        ON r.reporting_projection_key = p.reporting_projection_key
    WHERE r.reporting_projection_key IS NULL
)
INSERT INTO supply_amdd_boundary_dashboard_findings
SELECT
    'error',
    'task37_projection_key_missing',
    rows,
    'Every Task39 stock-position row must retain a valid Task37 projection key.'
FROM trace_key_mismatch
WHERE rows > 0;

\echo '6) Findings summary'
SELECT
    severity,
    check_name,
    issue_count,
    details
FROM supply_amdd_boundary_dashboard_findings
ORDER BY severity, check_name;

\echo '7) Error count'
SELECT COALESCE(sum(issue_count), 0) AS error_count
FROM supply_amdd_boundary_dashboard_findings
WHERE severity = 'error';
