-- Check the ICCM/CHV monthly stock pressure surface after running
-- 18_build_chv_stock_pressure_month_fact.sql.

\pset null 'NULL'

SELECT
    count(*) AS rows,
    count(DISTINCT chv_team_uid) AS chv_teams,
    count(DISTINCT assigned_assignment_uid) AS assignments,
    count(DISTINCT catchment_org_unit_uid) AS catchments,
    min(period_start_date) AS min_period_start,
    max(period_start_date) AS max_period_start,
    sum(case_row_count) AS case_rows,
    sum(case_tested_count) AS tested_cases,
    sum(case_positive_count) AS positive_cases,
    sum(case_medicine_given_count) AS treated_cases,
    sum(case_treatment_stockout_count) AS direct_treatment_stockout_cases,
    sum(stock_report_count) AS stock_reports,
    sum(stock_commodity_row_count) AS stock_commodity_rows
FROM iccm_work.chv_stock_pressure_month_fact;

WITH checks AS (
    SELECT 'duplicate_stock_pressure_month_fact_key' AS check_name, count(*) AS issue_count
    FROM (
        SELECT stock_pressure_month_fact_key
        FROM iccm_work.chv_stock_pressure_month_fact
        GROUP BY stock_pressure_month_fact_key
        HAVING count(*) > 1
    ) d
    UNION ALL
    SELECT 'duplicate_month_grain', count(*)
    FROM (
        SELECT
            period_start_date,
            COALESCE(chv_team_uid, '__NULL__') AS chv_team_uid_key,
            COALESCE(assigned_assignment_uid, '__NULL__') AS assigned_assignment_uid_key,
            COALESCE(catchment_org_unit_uid, '__NULL__') AS catchment_org_unit_uid_key
        FROM iccm_work.chv_stock_pressure_month_fact
        GROUP BY
            period_start_date,
            COALESCE(chv_team_uid, '__NULL__'),
            COALESCE(assigned_assignment_uid, '__NULL__'),
            COALESCE(catchment_org_unit_uid, '__NULL__')
        HAVING count(*) > 1
    ) d
    UNION ALL
    SELECT 'rows_without_calendar', count(*)
    FROM iccm_work.chv_stock_pressure_month_fact
    WHERE greg_year IS NULL
       OR greg_month IS NULL
    UNION ALL
    SELECT 'rows_without_case_or_stock_activity', count(*)
    FROM iccm_work.chv_stock_pressure_month_fact
    WHERE case_row_count = 0
      AND stock_report_count = 0
      AND stock_commodity_row_count = 0
    UNION ALL
    SELECT 'rows_without_chv_first_name', count(*)
    FROM iccm_work.chv_stock_pressure_month_fact
    WHERE chv_app_user_first_names IS NULL
    UNION ALL
    SELECT 'rows_with_multiple_chv_first_names', count(*)
    FROM iccm_work.chv_stock_pressure_month_fact
    WHERE position(' | ' in chv_app_user_first_names) > 0
    UNION ALL
    SELECT 'latest_rdt_after_period_end', count(*)
    FROM iccm_work.chv_stock_pressure_month_fact
    WHERE latest_rdt_stock_date > period_end_date
    UNION ALL
    SELECT 'latest_act_after_period_end', count(*)
    FROM iccm_work.chv_stock_pressure_month_fact
    WHERE latest_act_newest_stock_date > period_end_date
       OR latest_act_oldest_stock_date > period_end_date
)
SELECT check_name, issue_count
FROM checks
ORDER BY check_name;

WITH submitted_month_rows AS (
    SELECT
        date_trunc('month', f.business_date)::date AS period_start_date,
        f.*
    FROM iccm_work.chv_submitted_work_fact f
    WHERE f.business_date IS NOT NULL
      AND f.work_type IN ('case_register', 'stock_consumption')
),
submitted_grain AS (
    SELECT
        period_start_date,
        chv_team_uid,
        assigned_assignment_uid,
        catchment_org_unit_uid
    FROM submitted_month_rows
    GROUP BY
        period_start_date,
        chv_team_uid,
        assigned_assignment_uid,
        catchment_org_unit_uid
),
submitted_totals AS (
    SELECT
        (SELECT count(*) FROM submitted_grain) AS rows,
        sum(case_row_count) AS case_row_count,
        sum(CASE WHEN case_tested_flag THEN 1 ELSE 0 END) AS case_tested_count,
        sum(CASE WHEN case_positive_flag THEN 1 ELSE 0 END) AS case_positive_count,
        sum(CASE WHEN case_medicine_given_flag THEN 1 ELSE 0 END) AS case_medicine_given_count,
        sum(CASE WHEN case_treatment_stockout_flag THEN 1 ELSE 0 END) AS case_treatment_stockout_count,
        sum(stock_report_count) AS stock_report_count,
        sum(stock_commodity_row_count) AS stock_commodity_row_count,
        sum(CASE WHEN stock_stocktake_extreme_flag THEN 1 ELSE 0 END) AS stock_stocktake_extreme_count
    FROM submitted_month_rows
),
pressure_totals AS (
    SELECT
        count(*) AS rows,
        sum(case_row_count) AS case_row_count,
        sum(case_tested_count) AS case_tested_count,
        sum(case_positive_count) AS case_positive_count,
        sum(case_medicine_given_count) AS case_medicine_given_count,
        sum(case_treatment_stockout_count) AS case_treatment_stockout_count,
        sum(stock_report_count) AS stock_report_count,
        sum(stock_commodity_row_count) AS stock_commodity_row_count,
        sum(stock_stocktake_extreme_count) AS stock_stocktake_extreme_count
    FROM iccm_work.chv_stock_pressure_month_fact
)
SELECT
    st.rows AS submitted_grain_rows,
    pt.rows AS pressure_rows,
    pt.rows - st.rows AS row_delta,
    st.case_row_count AS submitted_case_row_count,
    pt.case_row_count AS pressure_case_row_count,
    pt.case_row_count - st.case_row_count AS case_row_delta,
    st.case_tested_count AS submitted_case_tested_count,
    pt.case_tested_count AS pressure_case_tested_count,
    pt.case_tested_count - st.case_tested_count AS case_tested_delta,
    st.case_positive_count AS submitted_case_positive_count,
    pt.case_positive_count AS pressure_case_positive_count,
    pt.case_positive_count - st.case_positive_count AS case_positive_delta,
    st.case_medicine_given_count AS submitted_case_medicine_given_count,
    pt.case_medicine_given_count AS pressure_case_medicine_given_count,
    pt.case_medicine_given_count - st.case_medicine_given_count AS case_medicine_given_delta,
    st.case_treatment_stockout_count AS submitted_case_treatment_stockout_count,
    pt.case_treatment_stockout_count AS pressure_case_treatment_stockout_count,
    pt.case_treatment_stockout_count - st.case_treatment_stockout_count AS case_treatment_stockout_delta,
    st.stock_report_count AS submitted_stock_report_count,
    pt.stock_report_count AS pressure_stock_report_count,
    pt.stock_report_count - st.stock_report_count AS stock_report_delta,
    st.stock_commodity_row_count AS submitted_stock_commodity_row_count,
    pt.stock_commodity_row_count AS pressure_stock_commodity_row_count,
    pt.stock_commodity_row_count - st.stock_commodity_row_count AS stock_commodity_row_delta,
    st.stock_stocktake_extreme_count AS submitted_stock_stocktake_extreme_count,
    pt.stock_stocktake_extreme_count AS pressure_stock_stocktake_extreme_count,
    pt.stock_stocktake_extreme_count - st.stock_stocktake_extreme_count AS stock_stocktake_extreme_delta
FROM submitted_totals st
CROSS JOIN pressure_totals pt;

SELECT
    period_start_date,
    count(*) AS rows,
    count(DISTINCT chv_team_uid) AS chv_teams,
    sum(case_tested_count) AS tested_cases,
    sum(tested_cases_no_prior_rdt_position) AS tested_cases_no_prior_rdt_position,
    sum(tested_cases_stale_rdt_position_31d) AS tested_cases_stale_rdt_position_31d,
    sum(tested_cases_zero_latest_rdt) AS tested_cases_zero_latest_rdt,
    sum(case_positive_count) AS positive_cases,
    sum(positive_cases_no_prior_act_position) AS positive_cases_no_prior_act_position,
    sum(positive_cases_partial_act_position) AS positive_cases_partial_act_position,
    sum(positive_cases_stale_act_position_31d) AS positive_cases_stale_act_position_31d,
    sum(positive_cases_zero_latest_act) AS positive_cases_zero_latest_act,
    sum(case_treatment_stockout_count) AS direct_treatment_stockout_cases,
    count(*) FILTER (WHERE latest_rdt_observed_flag) AS rows_with_latest_rdt,
    count(*) FILTER (WHERE latest_act_observed_flag) AS rows_with_latest_act,
    count(*) FILTER (WHERE latest_act_all_commodities_observed_flag) AS rows_with_all_latest_act_commodities
FROM iccm_work.chv_stock_pressure_month_fact
GROUP BY period_start_date
ORDER BY period_start_date;

SELECT
    period_start_date,
    count(*) FILTER (
        WHERE latest_rdt_observed_flag
          AND NOT latest_rdt_same_assignment_scope_flag
    ) AS rows_with_rdt_carried_from_other_assignment,
    count(*) FILTER (WHERE latest_act_any_cross_assignment_scope_flag)
        AS rows_with_act_carried_from_other_assignment,
    sum(case_tested_count) FILTER (
        WHERE latest_rdt_observed_flag
          AND NOT latest_rdt_same_assignment_scope_flag
    ) AS tested_cases_with_rdt_carried_from_other_assignment,
    sum(case_positive_count) FILTER (WHERE latest_act_any_cross_assignment_scope_flag)
        AS positive_cases_with_act_carried_from_other_assignment,
    sum(case_medicine_given_count) FILTER (WHERE latest_act_any_cross_assignment_scope_flag)
        AS treated_cases_with_act_carried_from_other_assignment
FROM iccm_work.chv_stock_pressure_month_fact
GROUP BY period_start_date
ORDER BY period_start_date;

SELECT
    CASE
        WHEN NOT latest_rdt_observed_flag THEN 'no_prior_rdt'
        WHEN latest_rdt_stock_age_days <= 31 THEN 'rdt_age_0_31d'
        WHEN latest_rdt_stock_age_days <= 62 THEN 'rdt_age_32_62d'
        ELSE 'rdt_age_gt_62d'
    END AS latest_rdt_age_band,
    CASE
        WHEN NOT latest_act_observed_flag THEN 'no_prior_act'
        WHEN latest_act_newest_stock_age_days <= 31 THEN 'act_newest_age_0_31d'
        WHEN latest_act_newest_stock_age_days <= 62 THEN 'act_newest_age_32_62d'
        ELSE 'act_newest_age_gt_62d'
    END AS latest_act_newest_age_band,
    count(*) AS rows,
    sum(case_tested_count) AS tested_cases,
    sum(case_positive_count) AS positive_cases,
    sum(case_medicine_given_count) AS treated_cases
FROM iccm_work.chv_stock_pressure_month_fact
GROUP BY
    CASE
        WHEN NOT latest_rdt_observed_flag THEN 'no_prior_rdt'
        WHEN latest_rdt_stock_age_days <= 31 THEN 'rdt_age_0_31d'
        WHEN latest_rdt_stock_age_days <= 62 THEN 'rdt_age_32_62d'
        ELSE 'rdt_age_gt_62d'
    END,
    CASE
        WHEN NOT latest_act_observed_flag THEN 'no_prior_act'
        WHEN latest_act_newest_stock_age_days <= 31 THEN 'act_newest_age_0_31d'
        WHEN latest_act_newest_stock_age_days <= 62 THEN 'act_newest_age_32_62d'
        ELSE 'act_newest_age_gt_62d'
    END
ORDER BY latest_rdt_age_band, latest_act_newest_age_band;

SELECT
    period_start_date,
    district_org_unit_name,
    catchment_org_unit_name,
    chv_team_code,
    chv_team_name,
    case_tested_count,
    case_positive_count,
    case_medicine_given_count,
    case_treatment_stockout_count,
    latest_rdt_stocktake_quantity,
    latest_rdt_stock_age_days,
    latest_act_stocktake_quantity_without_extreme,
    latest_act_commodity_count,
    latest_act_newest_stock_age_days,
    latest_act_oldest_stock_age_days,
    tested_with_weak_rdt_position_flag,
    positive_with_weak_or_partial_act_position_flag,
    treated_with_weak_or_partial_act_position_flag,
    direct_treatment_stockout_flag
FROM iccm_work.chv_stock_pressure_month_fact
WHERE direct_treatment_stockout_flag
   OR tested_with_weak_rdt_position_flag
   OR positive_with_weak_or_partial_act_position_flag
   OR treated_with_weak_or_partial_act_position_flag
ORDER BY
    period_start_date DESC,
    direct_treatment_stockout_flag DESC,
    case_positive_count DESC,
    case_tested_count DESC
LIMIT 50;
