-- MARKED FOR REMOVAL.
--
-- Do not use this check for current dashboard work. It is retained temporarily
-- for old-design assessment only.
--
-- Check the old ICCM/CHV period reporting mart after running
-- 07_build_chv_period_fact.sql.

\pset null 'NULL'

SELECT
    period_type,
    count(*) AS rows,
    count(DISTINCT chv_team_uid) AS chv_teams,
    count(DISTINCT assigned_assignment_uid) AS assignments,
    count(DISTINCT catchment_org_unit_uid) AS catchments,
    min(period_start_date) AS min_period_start,
    max(period_start_date) AS max_period_start
FROM iccm_work.chv_period_fact
GROUP BY period_type
ORDER BY period_type;

WITH checks AS (
    SELECT 'duplicate_period_fact_key' AS check_name, count(*) AS issue_count
    FROM (
        SELECT period_fact_key
        FROM iccm_work.chv_period_fact
        GROUP BY period_fact_key
        HAVING count(*) > 1
    ) d
    UNION ALL
    SELECT 'duplicate_period_grain', count(*)
    FROM (
        SELECT
            period_type,
            period_start_date,
            chv_team_uid,
            assigned_assignment_uid,
            catchment_org_unit_uid
        FROM iccm_work.chv_period_fact
        GROUP BY
            period_type,
            period_start_date,
            chv_team_uid,
            assigned_assignment_uid,
            catchment_org_unit_uid
        HAVING count(*) > 1
    ) d
    UNION ALL
    SELECT 'rows_without_calendar', count(*)
    FROM iccm_work.chv_period_fact
    WHERE greg_year IS NULL
       OR greg_month IS NULL
    UNION ALL
    SELECT 'rows_without_roster', count(*)
    FROM iccm_work.chv_period_fact
    WHERE roster_unmatched_count > 0
)
SELECT check_name, issue_count
FROM checks
ORDER BY check_name;

WITH fact_totals AS (
    SELECT
        count(*) AS submitted_event_count,
        count(DISTINCT submission_uid) AS submission_count,
        sum(case_row_count) AS case_row_count,
        sum(awareness_session_count) AS awareness_session_count,
        sum(stock_report_count) AS stock_report_count,
        sum(stock_commodity_row_count) AS stock_commodity_row_count,
        sum(CASE WHEN stock_stocktake_extreme_flag THEN 1 ELSE 0 END) AS stock_stocktake_extreme_count
    FROM iccm_work.chv_submitted_work_fact
),
period_totals AS (
    SELECT
        period_type,
        sum(submitted_event_count) AS submitted_event_count,
        sum(submission_count) AS submission_count_additive_at_period_grain,
        sum(case_row_count) AS case_row_count,
        sum(awareness_session_count) AS awareness_session_count,
        sum(stock_report_count) AS stock_report_count,
        sum(stock_commodity_row_count) AS stock_commodity_row_count,
        sum(stock_stocktake_extreme_count) AS stock_stocktake_extreme_count
    FROM iccm_work.chv_period_fact
    GROUP BY period_type
)
SELECT
    pt.period_type,
    ft.submitted_event_count AS fact_submitted_event_count,
    pt.submitted_event_count AS period_submitted_event_count,
    pt.submitted_event_count - ft.submitted_event_count AS submitted_event_delta,
    ft.case_row_count AS fact_case_row_count,
    pt.case_row_count AS period_case_row_count,
    pt.case_row_count - ft.case_row_count AS case_row_delta,
    ft.awareness_session_count AS fact_awareness_session_count,
    pt.awareness_session_count AS period_awareness_session_count,
    pt.awareness_session_count - ft.awareness_session_count AS awareness_session_delta,
    ft.stock_report_count AS fact_stock_report_count,
    pt.stock_report_count AS period_stock_report_count,
    pt.stock_report_count - ft.stock_report_count AS stock_report_delta,
    ft.stock_commodity_row_count AS fact_stock_commodity_row_count,
    pt.stock_commodity_row_count AS period_stock_commodity_row_count,
    pt.stock_commodity_row_count - ft.stock_commodity_row_count AS stock_commodity_row_delta,
    ft.stock_stocktake_extreme_count AS fact_stock_stocktake_extreme_count,
    pt.stock_stocktake_extreme_count AS period_stock_stocktake_extreme_count,
    pt.stock_stocktake_extreme_count - ft.stock_stocktake_extreme_count AS stock_stocktake_extreme_delta
FROM period_totals pt
CROSS JOIN fact_totals ft
ORDER BY pt.period_type;

SELECT
    period_type,
    sum(case_tested_count) AS case_tested_count,
    sum(case_positive_count) AS case_positive_count,
    sum(case_referral_count) AS case_referral_count,
    sum(case_under_5_count) AS case_under_5_count,
    sum(case_age_quality_issue_count) AS case_age_quality_issue_count,
    sum(awareness_beneficiaries_total) AS awareness_beneficiaries_total,
    sum(stock_stocktake_quantity) AS stock_stocktake_quantity,
    sum(stock_stocktake_quantity_without_extreme) AS stock_stocktake_quantity_without_extreme,
    sum(stock_stocktake_extreme_count) AS stock_stocktake_extreme_count
FROM iccm_work.chv_period_fact
GROUP BY period_type
ORDER BY period_type;

SELECT
    period_type,
    business_date_quality_issue_flag,
    case_age_quality_issue_flag,
    stock_quantity_quality_issue_flag,
    count(*) AS rows
FROM iccm_work.chv_period_fact
GROUP BY
    period_type,
    business_date_quality_issue_flag,
    case_age_quality_issue_flag,
    stock_quantity_quality_issue_flag
ORDER BY
    period_type,
    business_date_quality_issue_flag,
    case_age_quality_issue_flag,
    stock_quantity_quality_issue_flag;

SELECT
    period_type,
    period_start_date,
    chv_team_code,
    catchment_org_unit_code,
    submitted_event_count,
    case_row_count,
    awareness_session_count,
    stock_report_count,
    stock_commodity_row_count,
    stock_stocktake_extreme_count
FROM iccm_work.chv_period_fact
ORDER BY submitted_event_count DESC, period_type, period_start_date
LIMIT 20;
