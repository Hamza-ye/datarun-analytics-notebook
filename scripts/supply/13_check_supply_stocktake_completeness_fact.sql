-- Check the regular HF stocktake monthly completeness surface after running
-- 12_build_supply_stocktake_completeness_fact.sql.

\pset null 'NULL'

SELECT
    period_type,
    expectation_scope,
    min(period_start_date) AS min_period_start,
    max(period_start_date) AS max_period_start,
    count(*) AS rows,
    sum(expected_submission_count) AS expected_submissions,
    sum(CASE WHEN denominator_eligible_flag THEN expected_submission_count ELSE 0 END)
        AS complete_period_expected_submissions,
    sum(actual_submission_count) AS actual_submissions_additive_at_expected_grain,
    sum(CASE WHEN reported_flag THEN 1 ELSE 0 END) AS reported_rows,
    sum(CASE WHEN complete_flag THEN 1 ELSE 0 END) AS complete_rows,
    sum(CASE WHEN missing_flag THEN 1 ELSE 0 END) AS missing_rows,
    sum(CASE WHEN pending_current_period_flag THEN 1 ELSE 0 END) AS pending_current_period_rows
FROM supply_work.supply_stocktake_completeness_fact
GROUP BY period_type, expectation_scope
ORDER BY period_type, expectation_scope;

WITH checks AS (
    SELECT 'duplicate_completeness_fact_key' AS check_name, count(*) AS issue_count
    FROM (
        SELECT stocktake_completeness_fact_key
        FROM supply_work.supply_stocktake_completeness_fact
        GROUP BY stocktake_completeness_fact_key
        HAVING count(*) > 1
    ) d
    UNION ALL
    SELECT 'duplicate_completeness_grain', count(*)
    FROM (
        SELECT expectation_scope, assignment_scope_key, period_start_date
        FROM supply_work.supply_stocktake_completeness_fact
        GROUP BY expectation_scope, assignment_scope_key, period_start_date
        HAVING count(*) > 1
    ) d
    UNION ALL
    SELECT 'rows_without_calendar', count(*)
    FROM supply_work.supply_stocktake_completeness_fact
    WHERE greg_year IS NULL
       OR greg_month IS NULL
    UNION ALL
    SELECT 'rows_without_stock_org_unit', count(*)
    FROM supply_work.supply_stocktake_completeness_fact
    WHERE stock_org_unit_uid IS NULL
    UNION ALL
    SELECT 'rows_without_district', count(*)
    FROM supply_work.supply_stocktake_completeness_fact
    WHERE district_org_unit_uid IS NULL
    UNION ALL
    SELECT 'rows_with_disabled_actor_team', count(*)
    FROM supply_work.supply_stocktake_completeness_fact
    WHERE actor_team_disabled_flag
)
SELECT check_name, issue_count
FROM checks
ORDER BY check_name;

SELECT
    period_start_date,
    period_complete_flag,
    count(*) AS expected_rows,
    sum(CASE WHEN reported_flag THEN 1 ELSE 0 END) AS reported_rows,
    sum(CASE WHEN missing_flag THEN 1 ELSE 0 END) AS missing_rows,
    sum(CASE WHEN pending_current_period_flag THEN 1 ELSE 0 END) AS pending_current_period_rows,
    round(
        100.0 * sum(CASE WHEN reported_flag AND denominator_eligible_flag THEN 1 ELSE 0 END)
        / NULLIF(sum(CASE WHEN denominator_eligible_flag THEN expected_submission_count ELSE 0 END), 0),
        2
    ) AS complete_period_reporting_percent,
    sum(actual_submission_count) AS actual_submissions,
    sum(CASE WHEN multiple_stocktake_submissions_flag THEN 1 ELSE 0 END)
        AS rows_with_multiple_stocktakes,
    sum(root_only_or_missing_canonical_submission_count) AS root_only_or_missing_canonical_submissions,
    sum(business_date_quality_issue_submission_count) AS business_date_quality_issue_submissions
FROM supply_work.supply_stocktake_completeness_fact
GROUP BY period_start_date, period_complete_flag
ORDER BY period_start_date;

SELECT
    completeness_quality_flag,
    count(*) AS rows,
    sum(actual_submission_count) AS actual_submissions,
    sum(actual_canonical_detail_event_count) AS canonical_detail_events
FROM supply_work.supply_stocktake_completeness_fact
GROUP BY completeness_quality_flag
ORDER BY completeness_quality_flag;

WITH source_roots AS (
    SELECT
        count(*) AS root_events,
        count(DISTINCT submission_uid) AS submissions
    FROM supply_work.supply_regular_stock_event_fact_canonical_trial f
    WHERE f.movement_type = 'stocktake'
      AND f.row_role = 'root'
      AND f.business_month BETWEEN DATE '2026-01-01' AND date_trunc('month', CURRENT_DATE)::date
),
active_scope_roots AS (
    SELECT
        count(*) AS root_events,
        count(DISTINCT submission_uid) AS submissions
    FROM supply_work.supply_regular_stock_event_fact_canonical_trial f
    WHERE f.movement_type = 'stocktake'
      AND f.row_role = 'root'
      AND f.roster_assignment_active_flag
      AND f.business_month BETWEEN DATE '2026-01-01' AND date_trunc('month', CURRENT_DATE)::date
),
outside_current_scope_roots AS (
    SELECT
        count(*) AS root_events,
        count(DISTINCT submission_uid) AS submissions
    FROM supply_work.supply_regular_stock_event_fact_canonical_trial f
    WHERE f.movement_type = 'stocktake'
      AND f.row_role = 'root'
      AND NOT f.roster_assignment_active_flag
      AND f.business_month BETWEEN DATE '2026-01-01' AND date_trunc('month', CURRENT_DATE)::date
),
covered_roots AS (
    SELECT
        sum(actual_root_event_count) AS root_events,
        sum(actual_submission_count) AS submissions
    FROM supply_work.supply_stocktake_completeness_fact
)
SELECT
    sr.root_events AS source_root_events_in_window,
    ar.root_events AS active_scope_root_events_in_window,
    cr.root_events AS completeness_covered_root_events,
    cr.root_events - ar.root_events AS active_scope_root_event_delta,
    osr.root_events AS outside_current_scope_root_events,
    sr.submissions AS source_submissions_in_window,
    ar.submissions AS active_scope_submissions_in_window,
    cr.submissions AS completeness_covered_submissions,
    cr.submissions - ar.submissions AS active_scope_submission_delta,
    osr.submissions AS outside_current_scope_submissions
FROM source_roots sr
CROSS JOIN active_scope_roots ar
CROSS JOIN outside_current_scope_roots osr
CROSS JOIN covered_roots cr;

SELECT
    district_org_unit_code,
    district_org_unit_name,
    count(*) AS expected_rows,
    sum(CASE WHEN denominator_eligible_flag THEN expected_submission_count ELSE 0 END)
        AS complete_period_expected_rows,
    sum(CASE WHEN complete_flag THEN 1 ELSE 0 END) AS complete_rows,
    sum(CASE WHEN missing_flag THEN 1 ELSE 0 END) AS missing_rows,
    round(
        100.0 * sum(CASE WHEN complete_flag THEN 1 ELSE 0 END)
        / NULLIF(sum(CASE WHEN denominator_eligible_flag THEN expected_submission_count ELSE 0 END), 0),
        2
    ) AS complete_period_reporting_percent
FROM supply_work.supply_stocktake_completeness_fact
WHERE denominator_eligible_flag
GROUP BY district_org_unit_code, district_org_unit_name
ORDER BY complete_period_reporting_percent NULLS LAST, missing_rows DESC
LIMIT 30;
