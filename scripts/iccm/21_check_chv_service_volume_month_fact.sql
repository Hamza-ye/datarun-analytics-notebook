-- Check the ICCM/CHV monthly service-volume surface after running
-- 20_build_chv_service_volume_month_fact.sql.

\pset null 'NULL'

SELECT
    count(*) AS rows,
    count(DISTINCT chv_team_uid) AS chv_teams,
    count(DISTINCT assigned_assignment_uid) AS assignments,
    count(DISTINCT catchment_org_unit_uid) AS catchments,
    min(period_start_date) AS min_period_start,
    max(period_start_date) AS max_period_start,
    sum(submitted_event_count) AS submitted_events,
    sum(submission_count) AS submissions_additive_at_grain,
    sum(case_row_count) AS case_rows,
    sum(case_tested_count) AS tested_cases,
    sum(case_positive_count) AS positive_cases,
    sum(case_managed_treatment_count) AS managed_treatment_cases,
    sum(case_referral_count) AS referral_cases,
    sum(case_treatment_stockout_count) AS direct_treatment_stockout_cases,
    sum(awareness_session_count) AS awareness_sessions,
    sum(awareness_beneficiaries_total) AS awareness_beneficiaries
FROM iccm_work.chv_service_volume_month_fact;

WITH checks AS (
    SELECT 'duplicate_service_volume_month_fact_key' AS check_name, count(*) AS issue_count
    FROM (
        SELECT service_volume_month_fact_key
        FROM iccm_work.chv_service_volume_month_fact
        GROUP BY service_volume_month_fact_key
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
        FROM iccm_work.chv_service_volume_month_fact
        GROUP BY
            period_start_date,
            COALESCE(chv_team_uid, '__NULL__'),
            COALESCE(assigned_assignment_uid, '__NULL__'),
            COALESCE(catchment_org_unit_uid, '__NULL__')
        HAVING count(*) > 1
    ) d
    UNION ALL
    SELECT 'rows_without_calendar', count(*)
    FROM iccm_work.chv_service_volume_month_fact
    WHERE greg_year IS NULL
       OR greg_month IS NULL
    UNION ALL
    SELECT 'rows_without_service_activity', count(*)
    FROM iccm_work.chv_service_volume_month_fact
    WHERE case_row_count = 0
      AND awareness_session_count = 0
    UNION ALL
    SELECT 'rows_without_chv_first_name', count(*)
    FROM iccm_work.chv_service_volume_month_fact
    WHERE chv_app_user_first_names IS NULL
    UNION ALL
    SELECT 'rows_with_multiple_chv_first_names', count(*)
    FROM iccm_work.chv_service_volume_month_fact
    WHERE position(' | ' in chv_app_user_first_names) > 0
    UNION ALL
    SELECT 'stock_columns_present', count(*)
    FROM information_schema.columns
    WHERE table_schema = 'iccm_work'
      AND table_name = 'chv_service_volume_month_fact'
      AND column_name ILIKE 'stock%'
    UNION ALL
    SELECT 'expected_missing_complete_columns_present', count(*)
    FROM information_schema.columns
    WHERE table_schema = 'iccm_work'
      AND table_name = 'chv_service_volume_month_fact'
      AND (
          column_name ILIKE '%expected%'
          OR column_name ILIKE '%missing%'
          OR column_name ILIKE '%complete%'
      )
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
      AND f.work_type IN ('case_register', 'awareness')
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
        count(*) AS submitted_event_count,
        count(DISTINCT submission_uid) AS distinct_submission_count,
        sum(case_row_count) AS case_row_count,
        sum(CASE WHEN case_tested_flag THEN 1 ELSE 0 END) AS case_tested_count,
        sum(CASE WHEN case_positive_flag THEN 1 ELSE 0 END) AS case_positive_count,
        sum(CASE WHEN case_managed_treatment_flag THEN 1 ELSE 0 END) AS case_managed_treatment_count,
        sum(CASE WHEN case_referral_flag THEN 1 ELSE 0 END) AS case_referral_count,
        sum(CASE WHEN case_treatment_stockout_flag THEN 1 ELSE 0 END) AS case_treatment_stockout_count,
        sum(awareness_session_count) AS awareness_session_count,
        sum(awareness_beneficiaries_total) AS awareness_beneficiaries_total
    FROM submitted_month_rows
),
service_totals AS (
    SELECT
        count(*) AS rows,
        sum(submitted_event_count) AS submitted_event_count,
        sum(submission_count) AS submission_count_additive_at_grain,
        sum(case_row_count) AS case_row_count,
        sum(case_tested_count) AS case_tested_count,
        sum(case_positive_count) AS case_positive_count,
        sum(case_managed_treatment_count) AS case_managed_treatment_count,
        sum(case_referral_count) AS case_referral_count,
        sum(case_treatment_stockout_count) AS case_treatment_stockout_count,
        sum(awareness_session_count) AS awareness_session_count,
        sum(awareness_beneficiaries_total) AS awareness_beneficiaries_total
    FROM iccm_work.chv_service_volume_month_fact
)
SELECT
    st.rows AS submitted_grain_rows,
    sv.rows AS service_rows,
    sv.rows - st.rows AS row_delta,
    st.submitted_event_count AS submitted_event_count,
    sv.submitted_event_count AS service_submitted_event_count,
    sv.submitted_event_count - st.submitted_event_count AS submitted_event_delta,
    st.case_row_count AS submitted_case_row_count,
    sv.case_row_count AS service_case_row_count,
    sv.case_row_count - st.case_row_count AS case_row_delta,
    st.case_tested_count AS submitted_case_tested_count,
    sv.case_tested_count AS service_case_tested_count,
    sv.case_tested_count - st.case_tested_count AS case_tested_delta,
    st.case_positive_count AS submitted_case_positive_count,
    sv.case_positive_count AS service_case_positive_count,
    sv.case_positive_count - st.case_positive_count AS case_positive_delta,
    st.case_managed_treatment_count AS submitted_managed_treatment_count,
    sv.case_managed_treatment_count AS service_managed_treatment_count,
    sv.case_managed_treatment_count - st.case_managed_treatment_count AS managed_treatment_delta,
    st.case_referral_count AS submitted_referral_count,
    sv.case_referral_count AS service_referral_count,
    sv.case_referral_count - st.case_referral_count AS referral_delta,
    st.case_treatment_stockout_count AS submitted_treatment_stockout_count,
    sv.case_treatment_stockout_count AS service_treatment_stockout_count,
    sv.case_treatment_stockout_count - st.case_treatment_stockout_count AS treatment_stockout_delta,
    st.awareness_session_count AS submitted_awareness_session_count,
    sv.awareness_session_count AS service_awareness_session_count,
    sv.awareness_session_count - st.awareness_session_count AS awareness_session_delta,
    st.awareness_beneficiaries_total AS submitted_awareness_beneficiaries_total,
    sv.awareness_beneficiaries_total AS service_awareness_beneficiaries_total,
    sv.awareness_beneficiaries_total - st.awareness_beneficiaries_total
        AS awareness_beneficiaries_delta
FROM submitted_totals st
CROSS JOIN service_totals sv;

SELECT
    period_start_date,
    count(*) AS rows,
    count(DISTINCT chv_team_uid) AS chv_teams,
    sum(case_row_count) AS case_rows,
    sum(case_tested_count) AS tested_cases,
    sum(case_positive_count) AS positive_cases,
    sum(case_managed_treatment_count) AS managed_treatment_cases,
    sum(case_referral_count) AS referral_cases,
    sum(awareness_session_count) AS awareness_sessions,
    sum(awareness_beneficiaries_total) AS awareness_beneficiaries,
    sum(business_date_quality_issue_count) AS business_date_quality_issues,
    sum(case_age_quality_issue_count) AS case_age_quality_issues,
    sum(roster_unmatched_count) AS roster_unmatched_rows
FROM iccm_work.chv_service_volume_month_fact
GROUP BY period_start_date
ORDER BY period_start_date;

SELECT
    CASE
        WHEN active_service_day_count = 1 THEN '1 active day'
        WHEN active_service_day_count BETWEEN 2 AND 4 THEN '2-4 active days'
        WHEN active_service_day_count BETWEEN 5 AND 9 THEN '5-9 active days'
        ELSE '10+ active days'
    END AS active_service_day_band,
    count(*) AS chv_months,
    sum(case_row_count) AS case_rows,
    sum(awareness_session_count) AS awareness_sessions
FROM iccm_work.chv_service_volume_month_fact
GROUP BY
    CASE
        WHEN active_service_day_count = 1 THEN '1 active day'
        WHEN active_service_day_count BETWEEN 2 AND 4 THEN '2-4 active days'
        WHEN active_service_day_count BETWEEN 5 AND 9 THEN '5-9 active days'
        ELSE '10+ active days'
    END
ORDER BY active_service_day_band;

SELECT
    period_start_date,
    district_org_unit_name,
    catchment_org_unit_name,
    chv_team_code,
    chv_team_name,
    active_service_day_count,
    case_tested_count,
    case_positive_count,
    case_managed_treatment_count,
    case_referral_count,
    case_treatment_stockout_count,
    awareness_session_count,
    awareness_beneficiaries_total,
    business_date_quality_issue_count,
    case_age_quality_issue_count,
    roster_unmatched_count
FROM iccm_work.chv_service_volume_month_fact
ORDER BY
    period_start_date DESC,
    case_positive_count DESC,
    case_tested_count DESC,
    awareness_beneficiaries_total DESC
LIMIT 50;
