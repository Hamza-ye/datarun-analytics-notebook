-- Profile whether the regular supply lane can support inferred consumption.
--
-- This script does not create database objects. It tests the path:
-- previous selected stocktake balance + receipts in period - current selected
-- stocktake balance.
--
-- Observed work source:
-- - supply_regular_stock_event_fact_canonical_trial.
-- - Do not use the legacy JSON-backed supply_regular_stock_event_fact.

\pset null NULL
\pset format aligned

\echo '1) Eligible stocktake rows and duplicate snapshot pressure'
WITH stocktake_detail AS (
    SELECT *
    FROM supply_work.supply_regular_stock_event_fact_canonical_trial
    WHERE movement_type = 'stocktake'
      AND row_role = 'detail'
      AND quantity_metric_eligible_flag
      AND business_month IS NOT NULL
      AND stock_org_unit_uid IS NOT NULL
      AND commodity_key IS NOT NULL
),
month_groups AS (
    SELECT
        stock_org_unit_uid,
        commodity_key,
        business_month,
        count(*) AS detail_rows,
        count(DISTINCT submission_uid) AS submissions,
        count(DISTINCT business_date) AS business_dates,
        sum(stocktake_balance_convention_units) AS summed_balance_units,
        min(stocktake_balance_convention_units) AS min_balance_units,
        max(stocktake_balance_convention_units) AS max_balance_units,
        max(submission_created_date) AS latest_submission_created_date,
        bool_or(business_date_quality_flag <> 'OK') AS has_date_quality_issue
    FROM stocktake_detail
    GROUP BY stock_org_unit_uid, commodity_key, business_month
)
SELECT
    count(*) AS stock_org_commodity_months,
    count(*) FILTER (WHERE submissions = 1) AS single_submission_months,
    count(*) FILTER (WHERE submissions > 1) AS multi_submission_months,
    count(*) FILTER (WHERE has_date_quality_issue) AS months_with_date_quality_issue,
    max(submissions) AS max_submissions_per_month,
    percentile_cont(0.5) WITHIN GROUP (ORDER BY submissions) AS median_submissions_per_month,
    percentile_cont(0.95) WITHIN GROUP (ORDER BY submissions) AS p95_submissions_per_month
FROM month_groups;

\echo '2) Duplicate stocktake rows within one submission/facility/commodity/month'
WITH stocktake_detail AS (
    SELECT *
    FROM supply_work.supply_regular_stock_event_fact_canonical_trial
    WHERE movement_type = 'stocktake'
      AND row_role = 'detail'
      AND quantity_metric_eligible_flag
      AND business_month IS NOT NULL
      AND stock_org_unit_uid IS NOT NULL
      AND commodity_key IS NOT NULL
),
submission_groups AS (
    SELECT
        stock_org_unit_uid,
        commodity_key,
        business_month,
        submission_uid,
        count(*) AS detail_rows
    FROM stocktake_detail
    GROUP BY stock_org_unit_uid, commodity_key, business_month, submission_uid
)
SELECT
    count(*) AS submission_commodity_months,
    count(*) FILTER (WHERE detail_rows = 1) AS single_detail_rows,
    count(*) FILTER (WHERE detail_rows > 1) AS duplicate_detail_rows,
    max(detail_rows) AS max_detail_rows_in_submission
FROM submission_groups;

\echo '3) Selected monthly stocktake snapshot coverage after submission-level aggregation'
WITH stocktake_detail AS (
    SELECT *
    FROM supply_work.supply_regular_stock_event_fact_canonical_trial
    WHERE movement_type = 'stocktake'
      AND row_role = 'detail'
      AND quantity_metric_eligible_flag
      AND business_month BETWEEN DATE '2026-01-01' AND date_trunc('month', CURRENT_DATE)::date
      AND stock_org_unit_uid IS NOT NULL
      AND commodity_key IS NOT NULL
),
submission_snapshots AS (
    SELECT
        stock_org_unit_uid,
        stock_org_unit_code,
        stock_org_unit_name,
        district_org_unit_uid,
        district_org_unit_code,
        district_org_unit_name,
        commodity_family,
        commodity_key,
        business_month,
        submission_uid,
        max(event_id) AS representative_event_id,
        max(submission_created_date) AS snapshot_submission_created_date,
        max(created_at) AS snapshot_event_created_at,
        sum(stocktake_balance_convention_units) AS snapshot_balance_units,
        count(*) AS detail_rows_in_snapshot,
        bool_or(business_date_quality_flag IN ('FUTURE_DATE', 'PRE_2025_DATE', 'BLANK', 'UNPARSEABLE'))
            AS has_unusable_business_month,
        bool_or(business_date_quality_flag = 'FAR_FROM_CREATED_DATE') AS has_late_entry_flag
    FROM stocktake_detail
    GROUP BY
        stock_org_unit_uid,
        stock_org_unit_code,
        stock_org_unit_name,
        district_org_unit_uid,
        district_org_unit_code,
        district_org_unit_name,
        commodity_family,
        commodity_key,
        business_month,
        submission_uid
),
ranked AS (
    SELECT
        ss.*,
        count(*) OVER (
            PARTITION BY stock_org_unit_uid, commodity_key, business_month
        ) AS stocktake_submissions_in_month,
        row_number() OVER (
            PARTITION BY stock_org_unit_uid, commodity_key, business_month
            ORDER BY snapshot_submission_created_date DESC NULLS LAST,
                     snapshot_event_created_at DESC NULLS LAST,
                     submission_uid DESC
        ) AS selected_rank
    FROM submission_snapshots ss
),
selected AS (
    SELECT *
    FROM ranked
    WHERE selected_rank = 1
)
SELECT
    commodity_family,
    commodity_key,
    count(*) AS selected_snapshots,
    count(DISTINCT stock_org_unit_uid) AS stock_org_units,
    min(business_month) AS min_month,
    max(business_month) AS max_month,
    count(*) FILTER (WHERE stocktake_submissions_in_month > 1) AS selected_from_multi_submission_months,
    count(*) FILTER (WHERE detail_rows_in_snapshot > 1) AS selected_with_duplicate_detail_rows,
    count(*) FILTER (WHERE has_unusable_business_month) AS selected_unusable_business_month_rows,
    count(*) FILTER (WHERE has_late_entry_flag) AS selected_late_entry_rows
FROM selected
GROUP BY commodity_family, commodity_key
ORDER BY commodity_family, commodity_key;

\echo '4) Consecutive selected stocktake pair coverage in 2026 current window'
WITH stocktake_detail AS (
    SELECT *
    FROM supply_work.supply_regular_stock_event_fact_canonical_trial
    WHERE movement_type = 'stocktake'
      AND row_role = 'detail'
      AND quantity_metric_eligible_flag
      AND business_month BETWEEN DATE '2026-01-01' AND date_trunc('month', CURRENT_DATE)::date
      AND stock_org_unit_uid IS NOT NULL
      AND commodity_key IS NOT NULL
),
submission_snapshots AS (
    SELECT
        stock_org_unit_uid,
        commodity_family,
        commodity_key,
        business_month,
        submission_uid,
        max(submission_created_date) AS snapshot_submission_created_date,
        max(created_at) AS snapshot_event_created_at,
        sum(stocktake_balance_convention_units) AS snapshot_balance_units,
        count(*) AS detail_rows_in_snapshot,
        bool_or(business_date_quality_flag IN ('FUTURE_DATE', 'PRE_2025_DATE', 'BLANK', 'UNPARSEABLE'))
            AS has_unusable_business_month,
        bool_or(business_date_quality_flag = 'FAR_FROM_CREATED_DATE') AS has_late_entry_flag
    FROM stocktake_detail
    GROUP BY stock_org_unit_uid, commodity_family, commodity_key, business_month, submission_uid
),
ranked AS (
    SELECT
        ss.*,
        count(*) OVER (
            PARTITION BY stock_org_unit_uid, commodity_key, business_month
        ) AS stocktake_submissions_in_month,
        row_number() OVER (
            PARTITION BY stock_org_unit_uid, commodity_key, business_month
            ORDER BY snapshot_submission_created_date DESC NULLS LAST,
                     snapshot_event_created_at DESC NULLS LAST,
                     submission_uid DESC
        ) AS selected_rank
    FROM submission_snapshots ss
),
selected AS (
    SELECT
        *,
        lag(business_month) OVER (
            PARTITION BY stock_org_unit_uid, commodity_key
            ORDER BY business_month
        ) AS previous_business_month,
        lag(snapshot_balance_units) OVER (
            PARTITION BY stock_org_unit_uid, commodity_key
            ORDER BY business_month
        ) AS previous_balance_units,
        lag(stocktake_submissions_in_month) OVER (
            PARTITION BY stock_org_unit_uid, commodity_key
            ORDER BY business_month
        ) AS previous_stocktake_submissions_in_month,
        lag(detail_rows_in_snapshot) OVER (
            PARTITION BY stock_org_unit_uid, commodity_key
            ORDER BY business_month
        ) AS previous_detail_rows_in_snapshot,
        lag(has_unusable_business_month) OVER (
            PARTITION BY stock_org_unit_uid, commodity_key
            ORDER BY business_month
        ) AS previous_has_unusable_business_month,
        lag(has_late_entry_flag) OVER (
            PARTITION BY stock_org_unit_uid, commodity_key
            ORDER BY business_month
        ) AS previous_has_late_entry_flag
    FROM ranked
    WHERE selected_rank = 1
),
pairs AS (
    SELECT
        *,
        ((date_part('year', business_month)::int * 12 + date_part('month', business_month)::int)
       - (date_part('year', previous_business_month)::int * 12 + date_part('month', previous_business_month)::int))
            AS month_gap
    FROM selected
    WHERE previous_business_month IS NOT NULL
)
SELECT
    commodity_family,
    commodity_key,
    count(*) AS stocktake_pairs,
    count(*) FILTER (WHERE month_gap = 1) AS consecutive_month_pairs,
    count(*) FILTER (WHERE month_gap > 1) AS gap_pairs,
    count(*) FILTER (
        WHERE month_gap = 1
          AND NOT has_unusable_business_month
          AND NOT previous_has_unusable_business_month
    ) AS usable_consecutive_pairs,
    count(*) FILTER (
        WHERE month_gap = 1
          AND (stocktake_submissions_in_month > 1 OR previous_stocktake_submissions_in_month > 1)
    ) AS consecutive_pairs_with_multiple_stocktakes,
    count(*) FILTER (
        WHERE month_gap = 1
          AND (detail_rows_in_snapshot > 1 OR previous_detail_rows_in_snapshot > 1)
    ) AS consecutive_pairs_with_duplicate_detail_rows,
    count(*) FILTER (
        WHERE month_gap = 1
          AND (has_late_entry_flag OR previous_has_late_entry_flag)
    ) AS consecutive_pairs_with_late_entry_flag,
    min(month_gap) AS min_month_gap,
    max(month_gap) AS max_month_gap
FROM pairs
GROUP BY commodity_family, commodity_key
ORDER BY commodity_family, commodity_key;

\echo '5) Inferred consumption feasibility for consecutive monthly pairs'
WITH stocktake_detail AS (
    SELECT *
    FROM supply_work.supply_regular_stock_event_fact_canonical_trial
    WHERE movement_type = 'stocktake'
      AND row_role = 'detail'
      AND quantity_metric_eligible_flag
      AND business_month BETWEEN DATE '2026-01-01' AND date_trunc('month', CURRENT_DATE)::date
      AND stock_org_unit_uid IS NOT NULL
      AND commodity_key IS NOT NULL
),
submission_snapshots AS (
    SELECT
        stock_org_unit_uid,
        stock_org_unit_code,
        stock_org_unit_name,
        district_org_unit_uid,
        district_org_unit_code,
        district_org_unit_name,
        commodity_family,
        commodity_key,
        business_month,
        submission_uid,
        max(submission_created_date) AS snapshot_submission_created_date,
        max(created_at) AS snapshot_event_created_at,
        sum(stocktake_balance_convention_units) AS snapshot_balance_units,
        count(*) AS detail_rows_in_snapshot,
        bool_or(business_date_quality_flag IN ('FUTURE_DATE', 'PRE_2025_DATE', 'BLANK', 'UNPARSEABLE'))
            AS has_unusable_business_month,
        bool_or(business_date_quality_flag = 'FAR_FROM_CREATED_DATE') AS has_late_entry_flag
    FROM stocktake_detail
    GROUP BY
        stock_org_unit_uid,
        stock_org_unit_code,
        stock_org_unit_name,
        district_org_unit_uid,
        district_org_unit_code,
        district_org_unit_name,
        commodity_family,
        commodity_key,
        business_month,
        submission_uid
),
ranked AS (
    SELECT
        ss.*,
        count(*) OVER (
            PARTITION BY stock_org_unit_uid, commodity_key, business_month
        ) AS stocktake_submissions_in_month,
        row_number() OVER (
            PARTITION BY stock_org_unit_uid, commodity_key, business_month
            ORDER BY snapshot_submission_created_date DESC NULLS LAST,
                     snapshot_event_created_at DESC NULLS LAST,
                     submission_uid DESC
        ) AS selected_rank
    FROM submission_snapshots ss
),
selected AS (
    SELECT
        *,
        lag(business_month) OVER (
            PARTITION BY stock_org_unit_uid, commodity_key
            ORDER BY business_month
        ) AS previous_business_month,
        lag(snapshot_balance_units) OVER (
            PARTITION BY stock_org_unit_uid, commodity_key
            ORDER BY business_month
        ) AS previous_balance_units,
        lag(stocktake_submissions_in_month) OVER (
            PARTITION BY stock_org_unit_uid, commodity_key
            ORDER BY business_month
        ) AS previous_stocktake_submissions_in_month,
        lag(detail_rows_in_snapshot) OVER (
            PARTITION BY stock_org_unit_uid, commodity_key
            ORDER BY business_month
        ) AS previous_detail_rows_in_snapshot,
        lag(has_unusable_business_month) OVER (
            PARTITION BY stock_org_unit_uid, commodity_key
            ORDER BY business_month
        ) AS previous_has_unusable_business_month,
        lag(has_late_entry_flag) OVER (
            PARTITION BY stock_org_unit_uid, commodity_key
            ORDER BY business_month
        ) AS previous_has_late_entry_flag
    FROM ranked
    WHERE selected_rank = 1
),
pairs AS (
    SELECT
        *,
        ((date_part('year', business_month)::int * 12 + date_part('month', business_month)::int)
       - (date_part('year', previous_business_month)::int * 12 + date_part('month', previous_business_month)::int))
            AS month_gap
    FROM selected
    WHERE previous_business_month IS NOT NULL
),
receipt_detail AS (
    SELECT *
    FROM supply_work.supply_regular_stock_event_fact_canonical_trial
    WHERE movement_type = 'receipt'
      AND row_role = 'detail'
      AND quantity_metric_eligible_flag
      AND business_month BETWEEN DATE '2026-01-01' AND date_trunc('month', CURRENT_DATE)::date
      AND stock_org_unit_uid IS NOT NULL
      AND commodity_key IS NOT NULL
),
with_receipts AS (
    SELECT
        p.stock_org_unit_uid,
        p.stock_org_unit_code,
        p.stock_org_unit_name,
        p.district_org_unit_uid,
        p.district_org_unit_code,
        p.district_org_unit_name,
        p.commodity_family,
        p.commodity_key,
        p.previous_business_month,
        p.business_month,
        p.month_gap,
        p.previous_balance_units,
        p.snapshot_balance_units AS current_balance_units,
        p.stocktake_submissions_in_month,
        p.previous_stocktake_submissions_in_month,
        p.detail_rows_in_snapshot,
        p.previous_detail_rows_in_snapshot,
        p.has_unusable_business_month,
        p.previous_has_unusable_business_month,
        p.has_late_entry_flag,
        p.previous_has_late_entry_flag,
        count(r.event_id) AS receipt_events_between_months,
        count(DISTINCT r.submission_uid) AS receipt_submissions_between_months,
        COALESCE(sum(r.receipt_quantity_convention_units), 0) AS receipt_units_between_months
    FROM pairs p
    LEFT JOIN receipt_detail r
        ON r.stock_org_unit_uid = p.stock_org_unit_uid
       AND r.commodity_key = p.commodity_key
       AND r.business_month > p.previous_business_month
       AND r.business_month <= p.business_month
    WHERE p.month_gap = 1
    GROUP BY
        p.stock_org_unit_uid,
        p.stock_org_unit_code,
        p.stock_org_unit_name,
        p.district_org_unit_uid,
        p.district_org_unit_code,
        p.district_org_unit_name,
        p.commodity_family,
        p.commodity_key,
        p.previous_business_month,
        p.business_month,
        p.month_gap,
        p.previous_balance_units,
        p.snapshot_balance_units,
        p.stocktake_submissions_in_month,
        p.previous_stocktake_submissions_in_month,
        p.detail_rows_in_snapshot,
        p.previous_detail_rows_in_snapshot,
        p.has_unusable_business_month,
        p.previous_has_unusable_business_month,
        p.has_late_entry_flag,
        p.previous_has_late_entry_flag
),
inferred AS (
    SELECT
        *,
        previous_balance_units
        + receipt_units_between_months
        - current_balance_units AS inferred_consumption_units,
        CASE
            WHEN has_unusable_business_month OR previous_has_unusable_business_month
                THEN 'UNUSABLE_BUSINESS_MONTH'
            WHEN stocktake_submissions_in_month > 1
              OR previous_stocktake_submissions_in_month > 1
                THEN 'MULTIPLE_STOCKTAKES_IN_PAIR'
            WHEN detail_rows_in_snapshot > 1
              OR previous_detail_rows_in_snapshot > 1
                THEN 'DUPLICATE_COMMODITY_ROWS_IN_SNAPSHOT'
            WHEN previous_balance_units + receipt_units_between_months - current_balance_units < 0
                THEN 'NEGATIVE_INFERRED_CONSUMPTION'
            WHEN has_late_entry_flag OR previous_has_late_entry_flag
                THEN 'OK_WITH_LATE_ENTRY_FLAG'
            ELSE 'OK'
        END AS inference_quality_flag
    FROM with_receipts
)
SELECT
    commodity_family,
    commodity_key,
    count(*) AS consecutive_pairs,
    count(*) FILTER (WHERE receipt_events_between_months > 0) AS pairs_with_receipts,
    count(*) FILTER (WHERE inference_quality_flag = 'OK') AS ok_inference_pairs,
    count(*) FILTER (WHERE inference_quality_flag = 'OK_WITH_LATE_ENTRY_FLAG') AS ok_with_late_entry_pairs,
    count(*) FILTER (WHERE inference_quality_flag = 'NEGATIVE_INFERRED_CONSUMPTION') AS negative_inference_pairs,
    count(*) FILTER (WHERE inference_quality_flag = 'MULTIPLE_STOCKTAKES_IN_PAIR') AS multiple_stocktake_pairs,
    count(*) FILTER (WHERE inference_quality_flag = 'DUPLICATE_COMMODITY_ROWS_IN_SNAPSHOT') AS duplicate_detail_snapshot_pairs,
    sum(receipt_units_between_months) AS receipt_units_between_months,
    sum(previous_balance_units) AS previous_balance_units,
    sum(current_balance_units) AS current_balance_units,
    sum(inferred_consumption_units) AS inferred_consumption_units
FROM inferred
GROUP BY commodity_family, commodity_key
ORDER BY commodity_family, commodity_key;

\echo '6) Inference quality flags overall'
WITH stocktake_detail AS (
    SELECT *
    FROM supply_work.supply_regular_stock_event_fact_canonical_trial
    WHERE movement_type = 'stocktake'
      AND row_role = 'detail'
      AND quantity_metric_eligible_flag
      AND business_month BETWEEN DATE '2026-01-01' AND date_trunc('month', CURRENT_DATE)::date
      AND stock_org_unit_uid IS NOT NULL
      AND commodity_key IS NOT NULL
),
submission_snapshots AS (
    SELECT
        stock_org_unit_uid,
        commodity_key,
        business_month,
        submission_uid,
        max(submission_created_date) AS snapshot_submission_created_date,
        max(created_at) AS snapshot_event_created_at,
        sum(stocktake_balance_convention_units) AS snapshot_balance_units,
        count(*) AS detail_rows_in_snapshot,
        bool_or(business_date_quality_flag IN ('FUTURE_DATE', 'PRE_2025_DATE', 'BLANK', 'UNPARSEABLE'))
            AS has_unusable_business_month,
        bool_or(business_date_quality_flag = 'FAR_FROM_CREATED_DATE') AS has_late_entry_flag
    FROM stocktake_detail
    GROUP BY stock_org_unit_uid, commodity_key, business_month, submission_uid
),
ranked AS (
    SELECT
        ss.*,
        count(*) OVER (
            PARTITION BY stock_org_unit_uid, commodity_key, business_month
        ) AS stocktake_submissions_in_month,
        row_number() OVER (
            PARTITION BY stock_org_unit_uid, commodity_key, business_month
            ORDER BY snapshot_submission_created_date DESC NULLS LAST,
                     snapshot_event_created_at DESC NULLS LAST,
                     submission_uid DESC
        ) AS selected_rank
    FROM submission_snapshots ss
),
selected AS (
    SELECT
        *,
        lag(business_month) OVER (
            PARTITION BY stock_org_unit_uid, commodity_key
            ORDER BY business_month
        ) AS previous_business_month,
        lag(snapshot_balance_units) OVER (
            PARTITION BY stock_org_unit_uid, commodity_key
            ORDER BY business_month
        ) AS previous_balance_units,
        lag(stocktake_submissions_in_month) OVER (
            PARTITION BY stock_org_unit_uid, commodity_key
            ORDER BY business_month
        ) AS previous_stocktake_submissions_in_month,
        lag(detail_rows_in_snapshot) OVER (
            PARTITION BY stock_org_unit_uid, commodity_key
            ORDER BY business_month
        ) AS previous_detail_rows_in_snapshot,
        lag(has_unusable_business_month) OVER (
            PARTITION BY stock_org_unit_uid, commodity_key
            ORDER BY business_month
        ) AS previous_has_unusable_business_month,
        lag(has_late_entry_flag) OVER (
            PARTITION BY stock_org_unit_uid, commodity_key
            ORDER BY business_month
        ) AS previous_has_late_entry_flag
    FROM ranked
    WHERE selected_rank = 1
),
pairs AS (
    SELECT
        *,
        ((date_part('year', business_month)::int * 12 + date_part('month', business_month)::int)
       - (date_part('year', previous_business_month)::int * 12 + date_part('month', previous_business_month)::int))
            AS month_gap
    FROM selected
    WHERE previous_business_month IS NOT NULL
),
receipt_detail AS (
    SELECT *
    FROM supply_work.supply_regular_stock_event_fact_canonical_trial
    WHERE movement_type = 'receipt'
      AND row_role = 'detail'
      AND quantity_metric_eligible_flag
      AND business_month BETWEEN DATE '2026-01-01' AND date_trunc('month', CURRENT_DATE)::date
      AND stock_org_unit_uid IS NOT NULL
      AND commodity_key IS NOT NULL
),
with_receipts AS (
    SELECT
        p.stock_org_unit_uid,
        p.commodity_key,
        p.previous_business_month,
        p.business_month,
        p.month_gap,
        p.previous_balance_units,
        p.snapshot_balance_units AS current_balance_units,
        p.stocktake_submissions_in_month,
        p.previous_stocktake_submissions_in_month,
        p.detail_rows_in_snapshot,
        p.previous_detail_rows_in_snapshot,
        p.has_unusable_business_month,
        p.previous_has_unusable_business_month,
        p.has_late_entry_flag,
        p.previous_has_late_entry_flag,
        COALESCE(sum(r.receipt_quantity_convention_units), 0) AS receipt_units_between_months
    FROM pairs p
    LEFT JOIN receipt_detail r
        ON r.stock_org_unit_uid = p.stock_org_unit_uid
       AND r.commodity_key = p.commodity_key
       AND r.business_month > p.previous_business_month
       AND r.business_month <= p.business_month
    WHERE p.month_gap = 1
    GROUP BY
        p.stock_org_unit_uid,
        p.commodity_key,
        p.previous_business_month,
        p.business_month,
        p.month_gap,
        p.previous_balance_units,
        p.snapshot_balance_units,
        p.stocktake_submissions_in_month,
        p.previous_stocktake_submissions_in_month,
        p.detail_rows_in_snapshot,
        p.previous_detail_rows_in_snapshot,
        p.has_unusable_business_month,
        p.previous_has_unusable_business_month,
        p.has_late_entry_flag,
        p.previous_has_late_entry_flag
),
inferred AS (
    SELECT
        *,
        previous_balance_units
        + receipt_units_between_months
        - current_balance_units AS inferred_consumption_units,
        CASE
            WHEN has_unusable_business_month OR previous_has_unusable_business_month
                THEN 'UNUSABLE_BUSINESS_MONTH'
            WHEN stocktake_submissions_in_month > 1
              OR previous_stocktake_submissions_in_month > 1
                THEN 'MULTIPLE_STOCKTAKES_IN_PAIR'
            WHEN detail_rows_in_snapshot > 1
              OR previous_detail_rows_in_snapshot > 1
                THEN 'DUPLICATE_COMMODITY_ROWS_IN_SNAPSHOT'
            WHEN previous_balance_units + receipt_units_between_months - current_balance_units < 0
                THEN 'NEGATIVE_INFERRED_CONSUMPTION'
            WHEN has_late_entry_flag OR previous_has_late_entry_flag
                THEN 'OK_WITH_LATE_ENTRY_FLAG'
            ELSE 'OK'
        END AS inference_quality_flag
    FROM with_receipts
)
SELECT
    inference_quality_flag,
    count(*) AS pairs,
    count(DISTINCT stock_org_unit_uid) AS stock_org_units,
    count(DISTINCT commodity_key) AS commodities,
    sum(receipt_units_between_months) AS receipt_units_between_months,
    sum(inferred_consumption_units) AS inferred_consumption_units
FROM inferred
GROUP BY inference_quality_flag
ORDER BY inference_quality_flag;
