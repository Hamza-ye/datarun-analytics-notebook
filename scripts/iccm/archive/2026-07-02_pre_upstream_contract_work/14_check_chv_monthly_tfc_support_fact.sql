-- Check the ICCM/CHV monthly TFC support fact after running
-- 13_build_chv_monthly_tfc_support_fact.sql.

\pset null 'NULL'

WITH source_counts AS (
    SELECT
        count(*) AS source_rows,
        count(DISTINCT event_id) AS source_events,
        count(DISTINCT submission_uid) AS source_submissions,
        count(DISTINCT assigned_org_unit_uid) AS source_targets,
        count(DISTINCT assigned_team_uid) AS source_coordinator_teams
    FROM pivot.fact_chv_monthly_data_tfc
    WHERE activity_uid = 'XOfojOXGhhn'
),
fact_counts AS (
    SELECT
        count(*) AS fact_rows,
        count(DISTINCT event_id) AS fact_events,
        count(DISTINCT submission_uid) AS fact_submissions,
        count(DISTINCT target_chv_org_unit_uid) AS fact_targets,
        count(DISTINCT coordinator_team_uid) AS fact_coordinator_teams
    FROM iccm_work.chv_monthly_tfc_support_fact
)
SELECT
    sc.source_rows,
    fc.fact_rows,
    fc.fact_rows - sc.source_rows AS row_delta,
    sc.source_events,
    fc.fact_events,
    fc.fact_events - sc.source_events AS event_delta,
    sc.source_submissions,
    fc.fact_submissions,
    fc.fact_submissions - sc.source_submissions AS submission_delta,
    sc.source_targets,
    fc.fact_targets,
    sc.source_coordinator_teams,
    fc.fact_coordinator_teams
FROM source_counts sc
CROSS JOIN fact_counts fc;

WITH checks AS (
    SELECT 'duplicate_source_row_id' AS check_name, count(*) AS issue_count
    FROM (
        SELECT source_row_id
        FROM iccm_work.chv_monthly_tfc_support_fact
        GROUP BY source_row_id
        HAVING count(*) > 1
    ) d
    UNION ALL
    SELECT 'duplicate_submission_target_grain', count(*)
    FROM (
        SELECT submission_uid, target_chv_org_unit_uid
        FROM iccm_work.chv_monthly_tfc_support_fact
        GROUP BY submission_uid, target_chv_org_unit_uid
        HAVING count(*) > 1
    ) d
    UNION ALL
    SELECT 'rows_without_business_date', count(*)
    FROM iccm_work.chv_monthly_tfc_support_fact
    WHERE business_date IS NULL
    UNION ALL
    SELECT 'rows_without_calendar', count(*)
    FROM iccm_work.chv_monthly_tfc_support_fact
    WHERE greg_year IS NULL
       OR greg_month IS NULL
    UNION ALL
    SELECT 'rows_without_current_roster_match', count(*)
    FROM iccm_work.chv_monthly_tfc_support_fact
    WHERE NOT target_current_roster_match_flag
)
SELECT check_name, issue_count
FROM checks
ORDER BY check_name;

SELECT
    business_month,
    count(*) AS reports,
    count(DISTINCT target_chv_code_norm) AS target_chv_codes,
    count(DISTINCT coordinator_team_uid) AS coordinator_teams,
    sum(mrdt_tested_cases) AS mrdt_tested_cases,
    sum(confirmed_positive_cases) AS confirmed_positive_cases,
    sum(treated_cases_tfc) AS treated_cases,
    sum(referred_cases_tfc) AS referred_cases,
    sum(mrdt_consumed_tfc) AS mrdt_consumed,
    sum(act_consumed_tfc) AS act_consumed,
    sum(education_sessions_total) AS education_sessions_total,
    sum(education_beneficiaries_total) AS education_beneficiaries_total
FROM iccm_work.chv_monthly_tfc_support_fact
GROUP BY business_month
ORDER BY business_month;

SELECT
    business_date_quality_flag,
    count(*) AS rows,
    min(business_date_start_day_diff) AS min_start_day_diff,
    max(business_date_start_day_diff) AS max_start_day_diff
FROM iccm_work.chv_monthly_tfc_support_fact
GROUP BY business_date_quality_flag
ORDER BY business_date_quality_flag;

SELECT
    count(*) AS reports,
    count(*) FILTER (WHERE mrdt_stockout_tfc) AS mrdt_stockout_reports,
    count(*) FILTER (WHERE act_stockout_tfc) AS act_stockout_reports,
    count(*) FILTER (WHERE mrdt_stockout_tfc IS NULL) AS mrdt_stockout_null_reports,
    count(*) FILTER (WHERE act_stockout_tfc IS NULL) AS act_stockout_null_reports
FROM iccm_work.chv_monthly_tfc_support_fact;
