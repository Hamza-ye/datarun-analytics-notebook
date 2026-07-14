-- Build the regular HF stocktake monthly completeness surface.
--
-- This surface answers reporting compliance only. It compares the current
-- active regular HF stocktake assignment roster to actual stocktake root
-- submissions by month. Missing rows here are missing reports, not zero stock.
--
-- Observed work source:
-- - supply_regular_stock_event_fact_canonical_trial.
-- - Do not use the legacy JSON-backed supply_regular_stock_event_fact.

CREATE SCHEMA IF NOT EXISTS supply_work;

DROP TABLE IF EXISTS supply_work.supply_stocktake_completeness_fact;

CREATE TABLE supply_work.supply_stocktake_completeness_fact AS
WITH params AS (
    SELECT
        DATE '2026-01-01' AS data_start_month,
        date_trunc('month', CURRENT_DATE)::date AS data_end_month,
        CURRENT_DATE::date AS as_of_date,
        date_trunc('month', CURRENT_DATE)::date AS current_month
),
month_spine AS (
    SELECT
        gs.period_start_date::date,
        (gs.period_start_date + INTERVAL '1 month - 1 day')::date AS period_end_date
    FROM params p
    CROSS JOIN LATERAL generate_series(
        p.data_start_month,
        p.data_end_month,
        INTERVAL '1 month'
    ) AS gs(period_start_date)
),
expected_scope AS (
    SELECT
        r.*,
        p.data_start_month,
        p.data_end_month,
        p.as_of_date,
        p.current_month,
        'current_active_hf_msr_assignment'::text AS expectation_scope
    FROM supply_work.supply_regular_assignment_roster r
    CROSS JOIN params p
    WHERE r.activity_uid = 'c1bnCUk9Ywi'
      AND r.regular_lane_type = 'stocktake'
      AND r.assignment_active_flag
),
expected_rows AS (
    SELECT
        es.*,
        ms.period_start_date,
        ms.period_end_date,
        ms.period_start_date < es.current_month AS period_complete_flag,
        1::integer AS expected_submission_count
    FROM expected_scope es
    JOIN month_spine ms
        ON ms.period_start_date BETWEEN es.data_start_month AND es.data_end_month
),
root_submissions AS (
    SELECT
        root.assignment_scope_key,
        root.assigned_assignment_uid,
        root.stock_org_unit_uid,
        root.business_month AS period_start_date,
        root.submission_uid,
        root.event_id AS root_event_id,
        root.business_date,
        root.business_date_quality_flag,
        root.created_at AS root_event_created_at,
        root.submission_created_date,
        root.submission_finished_entry_time,
        count(detail.event_id)::integer AS detail_event_count,
        count(detail.event_id) FILTER (
            WHERE detail.detail_payload_quality_flag = 'OK'
        )::integer AS canonical_detail_event_count,
        count(detail.event_id) FILTER (
            WHERE detail.quantity_metric_eligible_flag
        )::integer AS quantity_metric_detail_event_count,
        count(DISTINCT detail.commodity_key) FILTER (
            WHERE detail.quantity_metric_eligible_flag
        )::integer AS quantity_metric_commodity_count
    FROM supply_work.supply_regular_stock_event_fact_canonical_trial root
    LEFT JOIN supply_work.supply_regular_stock_event_fact_canonical_trial detail
        ON detail.submission_uid = root.submission_uid
       AND detail.movement_type = 'stocktake'
       AND detail.row_role = 'detail'
    CROSS JOIN params p
    WHERE root.movement_type = 'stocktake'
      AND root.row_role = 'root'
      AND root.business_month BETWEEN p.data_start_month AND p.data_end_month
    GROUP BY
        root.assignment_scope_key,
        root.assigned_assignment_uid,
        root.stock_org_unit_uid,
        root.business_month,
        root.submission_uid,
        root.event_id,
        root.business_date,
        root.business_date_quality_flag,
        root.created_at,
        root.submission_created_date,
        root.submission_finished_entry_time
),
actual_month AS (
    SELECT
        rs.assignment_scope_key,
        rs.assigned_assignment_uid,
        rs.stock_org_unit_uid,
        rs.period_start_date,
        count(DISTINCT rs.submission_uid)::integer AS actual_submission_count,
        count(DISTINCT rs.root_event_id)::integer AS actual_root_event_count,
        COALESCE(sum(rs.detail_event_count), 0)::integer AS actual_detail_event_count,
        COALESCE(sum(rs.canonical_detail_event_count), 0)::integer
            AS actual_canonical_detail_event_count,
        COALESCE(sum(rs.quantity_metric_detail_event_count), 0)::integer
            AS actual_quantity_metric_detail_event_count,
        max(rs.quantity_metric_commodity_count)::integer AS max_quantity_metric_commodity_count,
        count(*) FILTER (
            WHERE rs.canonical_detail_event_count = 0
        )::integer AS root_only_or_missing_canonical_submission_count,
        count(*) FILTER (
            WHERE rs.business_date_quality_flag <> 'OK'
        )::integer AS business_date_quality_issue_submission_count,
        count(*) FILTER (
            WHERE rs.submission_created_date::date > rs.period_start_date + INTERVAL '1 month - 1 day'
        )::integer AS late_entry_submission_count,
        min(rs.business_date) AS first_reported_business_date,
        max(rs.business_date) AS last_reported_business_date,
        min(rs.submission_created_date) AS first_submission_created_date,
        max(rs.submission_created_date) AS last_submission_created_date,
        min(rs.root_event_created_at) AS first_root_event_created_at,
        max(rs.root_event_created_at) AS last_root_event_created_at
    FROM root_submissions rs
    GROUP BY
        rs.assignment_scope_key,
        rs.assigned_assignment_uid,
        rs.stock_org_unit_uid,
        rs.period_start_date
)
SELECT
    'month'::text AS period_type,
    er.period_start_date,
    er.period_end_date,
    dc.greg_year,
    dc.greg_month,
    dc.greg_month_name,
    dc.greg_quarter,
    dc.iso_year AS period_start_iso_year,
    dc.iso_week_start_date AS period_start_iso_week_start_date,
    dc.iso_week_end_date AS period_start_iso_week_end_date,
    er.as_of_date,
    er.expectation_scope,
    er.expected_submission_count,
    er.period_complete_flag,
    er.activity_uid,
    er.activity_code,
    er.activity_name,
    er.assignment_scope_key,
    er.assignment_id,
    er.assignment_uid,
    er.assignment_code,
    er.assignment_name,
    er.assignment_status,
    er.assignment_deleted,
    er.assignment_active_flag,
    er.assignment_created_date,
    er.assignment_last_modified_date,
    er.actor_team_uid,
    er.actor_team_code,
    er.actor_team_name,
    er.actor_team_disabled_flag,
    er.stock_org_unit_uid,
    er.stock_org_unit_code,
    er.stock_org_unit_name,
    er.stock_org_unit_level,
    er.stock_parent_org_unit_uid,
    er.stock_parent_org_unit_code,
    er.stock_parent_org_unit_name,
    er.stock_parent_org_unit_level,
    er.district_org_unit_uid,
    er.district_org_unit_code,
    er.district_org_unit_name,
    er.governorate_org_unit_uid,
    er.governorate_org_unit_code,
    er.governorate_org_unit_name,
    er.stock_org_unit_missing_flag,
    er.stock_org_unit_level_missing_flag,
    er.district_missing_flag,
    er.governorate_missing_flag,
    COALESCE(am.actual_submission_count, 0)::integer AS actual_submission_count,
    COALESCE(am.actual_root_event_count, 0)::integer AS actual_root_event_count,
    COALESCE(am.actual_detail_event_count, 0)::integer AS actual_detail_event_count,
    COALESCE(am.actual_canonical_detail_event_count, 0)::integer
        AS actual_canonical_detail_event_count,
    COALESCE(am.actual_quantity_metric_detail_event_count, 0)::integer
        AS actual_quantity_metric_detail_event_count,
    COALESCE(am.max_quantity_metric_commodity_count, 0)::integer
        AS max_quantity_metric_commodity_count,
    COALESCE(am.root_only_or_missing_canonical_submission_count, 0)::integer
        AS root_only_or_missing_canonical_submission_count,
    COALESCE(am.business_date_quality_issue_submission_count, 0)::integer
        AS business_date_quality_issue_submission_count,
    COALESCE(am.late_entry_submission_count, 0)::integer AS late_entry_submission_count,
    am.first_reported_business_date,
    am.last_reported_business_date,
    am.first_submission_created_date,
    am.last_submission_created_date,
    am.first_root_event_created_at,
    am.last_root_event_created_at,
    COALESCE(am.actual_submission_count, 0) > 0 AS reported_flag,
    COALESCE(am.actual_canonical_detail_event_count, 0) > 0
        AS reported_with_canonical_detail_flag,
    COALESCE(am.actual_quantity_metric_detail_event_count, 0) > 0
        AS reported_with_quantity_metric_detail_flag,
    COALESCE(am.actual_submission_count, 0) > 1 AS multiple_stocktake_submissions_flag,
    er.period_complete_flag
        AND COALESCE(am.actual_submission_count, 0) > 0 AS complete_flag,
    er.period_complete_flag
        AND COALESCE(am.actual_submission_count, 0) = 0 AS missing_flag,
    NOT er.period_complete_flag
        AND COALESCE(am.actual_submission_count, 0) = 0 AS pending_current_period_flag,
    er.period_complete_flag AS denominator_eligible_flag,
    CASE
        WHEN NOT er.period_complete_flag THEN 'CURRENT_PERIOD_INCOMPLETE'
        WHEN COALESCE(am.actual_submission_count, 0) = 0 THEN 'MISSING_STOCKTAKE'
        WHEN COALESCE(am.actual_canonical_detail_event_count, 0) = 0
            THEN 'REPORTED_ROOT_ONLY_OR_MISSING_CANONICAL_DETAIL'
        WHEN COALESCE(am.actual_submission_count, 0) > 1 THEN 'MULTIPLE_STOCKTAKES'
        WHEN COALESCE(am.business_date_quality_issue_submission_count, 0) > 0
            THEN 'REPORTED_DATE_QUALITY_ISSUE'
        ELSE 'REPORTED_OK'
    END AS completeness_quality_flag,
    md5(
        er.expectation_scope || ':' ||
        er.assignment_scope_key || ':' ||
        er.period_start_date::text
    ) AS stocktake_completeness_fact_key
FROM expected_rows er
LEFT JOIN actual_month am
    ON am.assignment_scope_key = er.assignment_scope_key
   AND am.period_start_date = er.period_start_date
LEFT JOIN dims.dim_calendar dc
    ON dc.date_actual = er.period_start_date;

CREATE UNIQUE INDEX supply_stocktake_completeness_fact_key_idx
    ON supply_work.supply_stocktake_completeness_fact (stocktake_completeness_fact_key);

CREATE UNIQUE INDEX supply_stocktake_completeness_fact_grain_idx
    ON supply_work.supply_stocktake_completeness_fact (
        expectation_scope,
        assignment_scope_key,
        period_start_date
    );

CREATE INDEX supply_stocktake_completeness_fact_period_idx
    ON supply_work.supply_stocktake_completeness_fact (period_start_date);

CREATE INDEX supply_stocktake_completeness_fact_org_idx
    ON supply_work.supply_stocktake_completeness_fact (stock_org_unit_uid);

CREATE INDEX supply_stocktake_completeness_fact_district_idx
    ON supply_work.supply_stocktake_completeness_fact (district_org_unit_uid);

COMMENT ON TABLE supply_work.supply_stocktake_completeness_fact IS
    'Monthly regular HF stocktake completeness surface from canonical observed work. Grain is current active HF stocktake assignment + month; missing rows are missing reports, not zero stock.';
