-- Build the regular supply facility/commodity/month period mart.
--
-- This mart aggregates regular receipt and HF stocktake detail rows only. It is
-- not a complete inventory ledger and does not create zero rows for missing
-- stocktake reports.
--
-- Observed work source:
-- - supply_regular_stock_event_fact_canonical_trial.
-- - Do not use the legacy JSON-backed supply_regular_stock_event_fact.

CREATE SCHEMA IF NOT EXISTS supply_work;

DROP TABLE IF EXISTS supply_work.supply_facility_commodity_period_fact;

CREATE TABLE supply_work.supply_facility_commodity_period_fact AS
WITH eligible_detail AS (
    SELECT *
    FROM supply_work.supply_regular_stock_event_fact_canonical_trial
    WHERE row_role = 'detail'
      AND quantity_metric_eligible_flag
      AND business_month IS NOT NULL
      AND stock_org_unit_uid IS NOT NULL
      AND commodity_key IS NOT NULL
)
SELECT
    'month'::text AS period_type,
    business_month AS period_start_date,
    (business_month + INTERVAL '1 month - 1 day')::date AS period_end_date,
    stock_org_unit_uid,
    stock_org_unit_code,
    stock_org_unit_name,
    stock_org_unit_level,
    district_org_unit_uid,
    district_org_unit_code,
    district_org_unit_name,
    governorate_org_unit_uid,
    governorate_org_unit_code,
    governorate_org_unit_name,
    commodity_key,
    commodity_family,
    string_agg(DISTINCT commodity_raw_code, ' | ' ORDER BY commodity_raw_code) AS commodity_raw_codes,
    count(*) AS detail_rows,
    count(DISTINCT submission_uid) AS submissions,
    count(*) FILTER (WHERE movement_type = 'receipt') AS receipt_detail_rows,
    count(DISTINCT submission_uid) FILTER (WHERE movement_type = 'receipt') AS receipt_submissions,
    count(DISTINCT event_id) FILTER (WHERE movement_type = 'receipt') AS receipt_events,
    sum(receipt_quantity_raw) AS receipt_quantity_raw,
    sum(receipt_quantity_convention_units) AS receipt_quantity_convention_units,
    count(*) FILTER (WHERE movement_type = 'stocktake') AS stocktake_detail_rows,
    count(DISTINCT submission_uid) FILTER (WHERE movement_type = 'stocktake') AS stocktake_submissions,
    count(DISTINCT event_id) FILTER (WHERE movement_type = 'stocktake') AS stocktake_events,
    sum(stocktake_balance_raw) AS stocktake_balance_raw,
    sum(stocktake_balance_convention_units) AS stocktake_balance_convention_units,
    sum(stocktake_consumed_quantity_raw) AS stocktake_consumed_quantity_raw,
    min(business_date) AS min_business_date,
    max(business_date) AS max_business_date,
    min(created_at) AS min_event_created_at,
    max(created_at) AS max_event_created_at,
    count(*) FILTER (WHERE business_date_quality_flag <> 'OK') AS date_quality_issue_rows,
    count(*) FILTER (WHERE quantity_quality_flag <> 'OK') AS quantity_quality_issue_rows,
    count(*) FILTER (WHERE commodity_quality_flag <> 'OK') AS commodity_quality_issue_rows,
    count(*) FILTER (WHERE quantity_normalization_status = 'not_normalized_no_explicit_uom')
        AS not_normalized_quantity_rows,
    count(DISTINCT submission_uid) FILTER (WHERE movement_type = 'stocktake') > 1
        AS multiple_stocktake_submissions_flag,
    count(DISTINCT submission_uid) FILTER (WHERE movement_type = 'receipt') > 0
        AS has_receipt_flag,
    count(DISTINCT submission_uid) FILTER (WHERE movement_type = 'stocktake') > 0
        AS has_stocktake_flag
FROM eligible_detail
GROUP BY
    business_month,
    stock_org_unit_uid,
    stock_org_unit_code,
    stock_org_unit_name,
    stock_org_unit_level,
    district_org_unit_uid,
    district_org_unit_code,
    district_org_unit_name,
    governorate_org_unit_uid,
    governorate_org_unit_code,
    governorate_org_unit_name,
    commodity_key,
    commodity_family;

CREATE UNIQUE INDEX supply_facility_commodity_period_fact_key_idx
    ON supply_work.supply_facility_commodity_period_fact (
        period_type,
        period_start_date,
        stock_org_unit_uid,
        commodity_key
    );

CREATE INDEX supply_facility_commodity_period_fact_org_idx
    ON supply_work.supply_facility_commodity_period_fact (stock_org_unit_uid);

CREATE INDEX supply_facility_commodity_period_fact_district_idx
    ON supply_work.supply_facility_commodity_period_fact (district_org_unit_uid);

COMMENT ON TABLE supply_work.supply_facility_commodity_period_fact IS
    'Regular supply monthly mart at facility/org-unit + commodity grain. Aggregates eligible canonical receipt and HF stocktake detail rows; not a complete inventory ledger.';
