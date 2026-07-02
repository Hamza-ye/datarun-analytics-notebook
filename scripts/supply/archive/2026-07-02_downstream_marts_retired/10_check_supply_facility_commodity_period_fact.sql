-- Check the regular supply facility/commodity/month period mart after running
-- 09_build_supply_facility_commodity_period_fact.sql.

\pset null 'NULL'

WITH atomic AS (
    SELECT
        movement_type,
        count(*) AS detail_rows,
        count(DISTINCT event_id) AS events,
        count(DISTINCT submission_uid) AS submissions,
        sum(receipt_quantity_raw) AS receipt_quantity_raw,
        sum(receipt_quantity_convention_units) AS receipt_quantity_convention_units,
        sum(stocktake_balance_raw) AS stocktake_balance_raw,
        sum(stocktake_balance_convention_units) AS stocktake_balance_convention_units,
        sum(stocktake_consumed_quantity_raw) AS stocktake_consumed_quantity_raw
    FROM supply_work.supply_regular_stock_event_fact_canonical_trial
    WHERE row_role = 'detail'
      AND quantity_metric_eligible_flag
      AND business_month IS NOT NULL
      AND stock_org_unit_uid IS NOT NULL
      AND commodity_key IS NOT NULL
    GROUP BY movement_type
),
period AS (
    SELECT
        'receipt' AS movement_type,
        sum(receipt_detail_rows) AS detail_rows,
        sum(receipt_events) AS events,
        sum(receipt_submissions) AS submissions,
        sum(receipt_quantity_raw) AS receipt_quantity_raw,
        sum(receipt_quantity_convention_units) AS receipt_quantity_convention_units,
        NULL::numeric AS stocktake_balance_raw,
        NULL::numeric AS stocktake_balance_convention_units,
        NULL::numeric AS stocktake_consumed_quantity_raw
    FROM supply_work.supply_facility_commodity_period_fact
    UNION ALL
    SELECT
        'stocktake',
        sum(stocktake_detail_rows),
        sum(stocktake_events),
        sum(stocktake_submissions),
        NULL::numeric,
        NULL::numeric,
        sum(stocktake_balance_raw),
        sum(stocktake_balance_convention_units),
        sum(stocktake_consumed_quantity_raw)
    FROM supply_work.supply_facility_commodity_period_fact
)
SELECT
    a.movement_type,
    a.detail_rows AS atomic_detail_rows,
    p.detail_rows AS period_detail_rows,
    p.detail_rows - a.detail_rows AS detail_row_delta,
    a.events AS atomic_events,
    p.events AS period_events,
    p.events - a.events AS event_delta,
    a.receipt_quantity_raw AS atomic_receipt_quantity_raw,
    p.receipt_quantity_raw AS period_receipt_quantity_raw,
    a.receipt_quantity_convention_units AS atomic_receipt_quantity_convention_units,
    p.receipt_quantity_convention_units AS period_receipt_quantity_convention_units,
    a.stocktake_balance_raw AS atomic_stocktake_balance_raw,
    p.stocktake_balance_raw AS period_stocktake_balance_raw,
    a.stocktake_balance_convention_units AS atomic_stocktake_balance_convention_units,
    p.stocktake_balance_convention_units AS period_stocktake_balance_convention_units,
    a.stocktake_consumed_quantity_raw AS atomic_stocktake_consumed_quantity_raw,
    p.stocktake_consumed_quantity_raw AS period_stocktake_consumed_quantity_raw
FROM atomic a
JOIN period p
    ON p.movement_type = a.movement_type
ORDER BY a.movement_type;

WITH checks AS (
    SELECT 'period_rows' AS check_name, count(*) AS issue_count
    FROM supply_work.supply_facility_commodity_period_fact
    UNION ALL
    SELECT 'duplicate_period_key', count(*)
    FROM (
        SELECT period_type, period_start_date, stock_org_unit_uid, commodity_key
        FROM supply_work.supply_facility_commodity_period_fact
        GROUP BY period_type, period_start_date, stock_org_unit_uid, commodity_key
        HAVING count(*) > 1
    ) d
    UNION ALL
    SELECT 'rows_missing_stock_org_unit', count(*)
    FROM supply_work.supply_facility_commodity_period_fact
    WHERE stock_org_unit_uid IS NULL
    UNION ALL
    SELECT 'rows_missing_commodity', count(*)
    FROM supply_work.supply_facility_commodity_period_fact
    WHERE commodity_key IS NULL
    UNION ALL
    SELECT 'rows_with_date_quality_issues', count(*)
    FROM supply_work.supply_facility_commodity_period_fact
    WHERE date_quality_issue_rows > 0
    UNION ALL
    SELECT 'rows_with_multiple_stocktake_submissions', count(*)
    FROM supply_work.supply_facility_commodity_period_fact
    WHERE multiple_stocktake_submissions_flag
)
SELECT check_name, issue_count
FROM checks
ORDER BY check_name;

SELECT
    period_start_date,
    commodity_family,
    commodity_key,
    count(*) AS facility_commodity_rows,
    sum(receipt_quantity_convention_units) AS receipt_quantity_convention_units,
    sum(stocktake_balance_convention_units) AS stocktake_balance_convention_units,
    sum(stocktake_consumed_quantity_raw) AS stocktake_consumed_quantity_raw
FROM supply_work.supply_facility_commodity_period_fact
GROUP BY period_start_date, commodity_family, commodity_key
ORDER BY period_start_date, commodity_family, commodity_key;

SELECT
    period_start_date,
    count(DISTINCT stock_org_unit_uid) AS stock_org_units,
    count(DISTINCT district_org_unit_uid) AS districts,
    count(*) AS period_rows,
    sum(receipt_detail_rows) AS receipt_detail_rows,
    sum(stocktake_detail_rows) AS stocktake_detail_rows
FROM supply_work.supply_facility_commodity_period_fact
GROUP BY period_start_date
ORDER BY period_start_date;
