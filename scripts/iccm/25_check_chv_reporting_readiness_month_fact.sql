-- Check the ICCM/CHV monthly reporting and readiness surface after running
-- 24_build_chv_reporting_readiness_month_fact.sql.

\pset null 'NULL'

SELECT
    count(*) AS rows,
    count(DISTINCT chv_team_uid) AS chv_teams,
    min(period_start_date) AS min_period_start,
    max(period_start_date) AS max_period_start,
    count(*) FILTER (WHERE current_user_linkage_status = 'has_activated_user')
        AS chvs_with_activated_user_months,
    count(*) FILTER (
        WHERE current_user_linkage_status = 'linked_user_not_activated'
    ) AS chvs_with_linked_user_not_activated_months,
    count(*) FILTER (WHERE current_user_linkage_status = 'no_linked_user')
        AS chvs_without_linked_user_months,
    count(*) FILTER (
        WHERE reporting_evidence_status = 'direct_submission_only'
    ) AS direct_submission_only_chv_months,
    count(*) FILTER (
        WHERE reporting_evidence_status = 'direct_submission_and_tfc_evidence'
    ) AS direct_submission_and_tfc_evidence_chv_months,
    count(*) FILTER (
        WHERE reporting_evidence_status = 'tfc_evidence_without_direct_submission'
    ) AS tfc_evidence_without_direct_submission_chv_months,
    count(*) FILTER (
        WHERE reporting_evidence_status = 'no_reporting_evidence'
    ) AS no_reporting_evidence_chv_months,
    count(*) FILTER (WHERE direct_submission_never_observed_flag)
        AS direct_submission_never_observed_chv_months,
    count(*) FILTER (
        WHERE direct_submission_previously_observed_not_current_flag
    ) AS direct_submission_previously_observed_not_current_chv_months,
    sum(case_positive_count) AS direct_positive_cases,
    sum(case_tested_count) AS direct_tested_cases,
    sum(case_managed_treatment_count) AS direct_managed_treatment_cases,
    sum(case_referral_count) AS direct_referral_cases,
    sum(awareness_session_count) AS direct_awareness_sessions,
    sum(tfc_confirmed_positive_count) AS tfc_confirmed_positive_cases,
    sum(tfc_mrdt_tested_count) AS tfc_mrdt_tested_cases,
    sum(tfc_treated_case_count) AS tfc_treated_cases,
    sum(tfc_referred_case_count) AS tfc_referred_cases
FROM iccm_work.chv_reporting_readiness_month_fact;

WITH active_chv AS (
    SELECT count(*) AS chv_teams
    FROM iccm_work.chv_admin_context
),
months AS (
    SELECT count(DISTINCT period_start_date) AS months
    FROM iccm_work.chv_reporting_readiness_month_fact
),
surface AS (
    SELECT count(*) AS rows
    FROM iccm_work.chv_reporting_readiness_month_fact
)
SELECT
    active_chv.chv_teams,
    months.months,
    active_chv.chv_teams * months.months AS expected_rows,
    surface.rows,
    surface.rows - (active_chv.chv_teams * months.months) AS row_delta
FROM active_chv
CROSS JOIN months
CROSS JOIN surface;

WITH checks AS (
    SELECT 'duplicate_reporting_readiness_month_fact_key' AS check_name, count(*) AS issue_count
    FROM (
        SELECT reporting_readiness_month_fact_key
        FROM iccm_work.chv_reporting_readiness_month_fact
        GROUP BY reporting_readiness_month_fact_key
        HAVING count(*) > 1
    ) d
    UNION ALL
    SELECT 'duplicate_month_chv_grain', count(*)
    FROM (
        SELECT period_start_date, chv_team_uid
        FROM iccm_work.chv_reporting_readiness_month_fact
        GROUP BY period_start_date, chv_team_uid
        HAVING count(*) > 1
    ) d
    UNION ALL
    SELECT 'rows_without_calendar', count(*)
    FROM iccm_work.chv_reporting_readiness_month_fact
    WHERE greg_year IS NULL
       OR greg_month IS NULL
    UNION ALL
    SELECT 'rows_without_chv_first_name', count(*)
    FROM iccm_work.chv_reporting_readiness_month_fact
    WHERE chv_app_user_first_names IS NULL
    UNION ALL
    SELECT 'rows_with_multiple_chv_first_names', count(*)
    FROM iccm_work.chv_reporting_readiness_month_fact
    WHERE position(' | ' in chv_app_user_first_names) > 0
    UNION ALL
    SELECT 'clean_tfc_without_tfc_first_name', count(*)
    FROM iccm_work.chv_reporting_readiness_month_fact
    WHERE tfc_relation_status = 'CLEAN_ONE_TFC'
      AND tfc_app_user_first_names IS NULL
    UNION ALL
    SELECT 'clean_geo_without_district', count(*)
    FROM iccm_work.chv_reporting_readiness_month_fact
    WHERE admin_geo_relation_status = 'CLEAN_ONE_DISTRICT'
      AND district_org_unit_uid IS NULL
    UNION ALL
    SELECT 'nonclean_geo_with_district', count(*)
    FROM iccm_work.chv_reporting_readiness_month_fact
    WHERE admin_geo_relation_status <> 'CLEAN_ONE_DISTRICT'
      AND district_org_unit_uid IS NOT NULL
    UNION ALL
    SELECT 'tfc_evidence_without_direct_submission_rows_with_direct_submission', count(*)
    FROM iccm_work.chv_reporting_readiness_month_fact
    WHERE reporting_evidence_status = 'tfc_evidence_without_direct_submission'
      AND submitted_event_count > 0
    UNION ALL
    SELECT 'no_reporting_evidence_rows_with_reporting_evidence', count(*)
    FROM iccm_work.chv_reporting_readiness_month_fact
    WHERE reporting_evidence_status = 'no_reporting_evidence'
      AND (
          submitted_event_count > 0
          OR tfc_support_report_count > 0
      )
)
SELECT check_name, issue_count
FROM checks
ORDER BY check_name;

WITH source_direct AS (
    SELECT
        f.chv_team_uid,
        f.business_month AS period_start_date,
        count(*)::integer AS submitted_event_count,
        count(DISTINCT f.submission_uid)::integer AS submission_count,
        sum(f.case_row_count)::integer AS case_row_count,
        sum(CASE WHEN f.case_tested_flag THEN 1 ELSE 0 END)::integer AS case_tested_count,
        sum(CASE WHEN f.case_positive_flag THEN 1 ELSE 0 END)::integer AS case_positive_count,
        sum(CASE WHEN f.case_managed_treatment_flag THEN 1 ELSE 0 END)::integer
            AS case_managed_treatment_count,
        sum(CASE WHEN f.case_referral_flag THEN 1 ELSE 0 END)::integer
            AS case_referral_count,
        sum(CASE WHEN f.case_treatment_stockout_flag THEN 1 ELSE 0 END)::integer
            AS case_treatment_stockout_count,
        sum(f.awareness_session_count)::integer AS awareness_session_count,
        sum(f.awareness_beneficiaries_total)::numeric AS awareness_beneficiaries_total,
        sum(f.stock_report_count)::integer AS stock_report_count
    FROM iccm_work.chv_submitted_work_fact f
    JOIN iccm_work.chv_admin_context ac
        ON ac.chv_team_uid = f.chv_team_uid
    WHERE f.business_month IS NOT NULL
    GROUP BY
        f.chv_team_uid,
        f.business_month
),
surface_direct AS (
    SELECT
        chv_team_uid,
        period_start_date,
        submitted_event_count,
        submission_count,
        case_row_count,
        case_tested_count,
        case_positive_count,
        case_managed_treatment_count,
        case_referral_count,
        case_treatment_stockout_count,
        awareness_session_count,
        awareness_beneficiaries_total,
        stock_report_count
    FROM iccm_work.chv_reporting_readiness_month_fact
    WHERE submitted_event_count > 0
),
source_totals AS (
    SELECT
        count(*) AS chv_months,
        sum(submitted_event_count) AS submitted_event_count,
        sum(submission_count) AS submission_count,
        sum(case_row_count) AS case_row_count,
        sum(case_tested_count) AS case_tested_count,
        sum(case_positive_count) AS case_positive_count,
        sum(case_managed_treatment_count) AS case_managed_treatment_count,
        sum(case_referral_count) AS case_referral_count,
        sum(case_treatment_stockout_count) AS case_treatment_stockout_count,
        sum(awareness_session_count) AS awareness_session_count,
        sum(awareness_beneficiaries_total) AS awareness_beneficiaries_total,
        sum(stock_report_count) AS stock_report_count
    FROM source_direct
),
surface_totals AS (
    SELECT
        count(*) AS chv_months,
        sum(submitted_event_count) AS submitted_event_count,
        sum(submission_count) AS submission_count,
        sum(case_row_count) AS case_row_count,
        sum(case_tested_count) AS case_tested_count,
        sum(case_positive_count) AS case_positive_count,
        sum(case_managed_treatment_count) AS case_managed_treatment_count,
        sum(case_referral_count) AS case_referral_count,
        sum(case_treatment_stockout_count) AS case_treatment_stockout_count,
        sum(awareness_session_count) AS awareness_session_count,
        sum(awareness_beneficiaries_total) AS awareness_beneficiaries_total,
        sum(stock_report_count) AS stock_report_count
    FROM surface_direct
)
SELECT
    st.chv_months AS source_chv_months,
    sf.chv_months AS surface_chv_months,
    sf.chv_months - st.chv_months AS chv_month_delta,
    st.submitted_event_count AS source_submitted_event_count,
    sf.submitted_event_count AS surface_submitted_event_count,
    sf.submitted_event_count - st.submitted_event_count AS submitted_event_delta,
    st.submission_count AS source_submission_count,
    sf.submission_count AS surface_submission_count,
    sf.submission_count - st.submission_count AS submission_delta,
    st.case_row_count AS source_case_row_count,
    sf.case_row_count AS surface_case_row_count,
    sf.case_row_count - st.case_row_count AS case_row_delta,
    st.case_tested_count AS source_case_tested_count,
    sf.case_tested_count AS surface_case_tested_count,
    sf.case_tested_count - st.case_tested_count AS case_tested_delta,
    st.case_positive_count AS source_case_positive_count,
    sf.case_positive_count AS surface_case_positive_count,
    sf.case_positive_count - st.case_positive_count AS case_positive_delta,
    st.case_managed_treatment_count AS source_case_managed_treatment_count,
    sf.case_managed_treatment_count AS surface_case_managed_treatment_count,
    sf.case_managed_treatment_count - st.case_managed_treatment_count
        AS case_managed_treatment_delta,
    st.case_referral_count AS source_case_referral_count,
    sf.case_referral_count AS surface_case_referral_count,
    sf.case_referral_count - st.case_referral_count AS case_referral_delta,
    st.case_treatment_stockout_count AS source_case_treatment_stockout_count,
    sf.case_treatment_stockout_count AS surface_case_treatment_stockout_count,
    sf.case_treatment_stockout_count - st.case_treatment_stockout_count
        AS case_treatment_stockout_delta,
    st.awareness_session_count AS source_awareness_session_count,
    sf.awareness_session_count AS surface_awareness_session_count,
    sf.awareness_session_count - st.awareness_session_count AS awareness_session_delta,
    st.awareness_beneficiaries_total AS source_awareness_beneficiaries_total,
    sf.awareness_beneficiaries_total AS surface_awareness_beneficiaries_total,
    sf.awareness_beneficiaries_total - st.awareness_beneficiaries_total
        AS awareness_beneficiaries_delta,
    st.stock_report_count AS source_stock_report_count,
    sf.stock_report_count AS surface_stock_report_count,
    sf.stock_report_count - st.stock_report_count AS stock_report_delta
FROM source_totals st
CROSS JOIN surface_totals sf;

WITH source_service AS (
    SELECT
        s.chv_team_uid,
        s.period_start_date,
        sum(s.case_row_count) AS case_row_count,
        sum(s.case_tested_count) AS case_tested_count,
        sum(s.case_positive_count) AS case_positive_count,
        sum(s.case_managed_treatment_count) AS case_managed_treatment_count,
        sum(s.case_referral_count) AS case_referral_count,
        sum(s.case_treatment_stockout_count) AS case_treatment_stockout_count,
        sum(s.awareness_session_count) AS awareness_session_count,
        sum(s.awareness_beneficiaries_total) AS awareness_beneficiaries_total
    FROM iccm_work.chv_service_volume_month_fact s
    JOIN iccm_work.chv_admin_context ac
        ON ac.chv_team_uid = s.chv_team_uid
    GROUP BY
        s.chv_team_uid,
        s.period_start_date
),
surface_service AS (
    SELECT
        chv_team_uid,
        period_start_date,
        case_row_count,
        case_tested_count,
        case_positive_count,
        case_managed_treatment_count,
        case_referral_count,
        case_treatment_stockout_count,
        awareness_session_count,
        awareness_beneficiaries_total
    FROM iccm_work.chv_reporting_readiness_month_fact
    WHERE direct_service_activity_flag
),
source_totals AS (
    SELECT
        count(*) AS chv_months,
        sum(case_row_count) AS case_row_count,
        sum(case_tested_count) AS case_tested_count,
        sum(case_positive_count) AS case_positive_count,
        sum(case_managed_treatment_count) AS case_managed_treatment_count,
        sum(case_referral_count) AS case_referral_count,
        sum(case_treatment_stockout_count) AS case_treatment_stockout_count,
        sum(awareness_session_count) AS awareness_session_count,
        sum(awareness_beneficiaries_total) AS awareness_beneficiaries_total
    FROM source_service
),
surface_totals AS (
    SELECT
        count(*) AS chv_months,
        sum(case_row_count) AS case_row_count,
        sum(case_tested_count) AS case_tested_count,
        sum(case_positive_count) AS case_positive_count,
        sum(case_managed_treatment_count) AS case_managed_treatment_count,
        sum(case_referral_count) AS case_referral_count,
        sum(case_treatment_stockout_count) AS case_treatment_stockout_count,
        sum(awareness_session_count) AS awareness_session_count,
        sum(awareness_beneficiaries_total) AS awareness_beneficiaries_total
    FROM surface_service
)
SELECT
    st.chv_months AS service_chv_months,
    sf.chv_months AS surface_service_chv_months,
    sf.chv_months - st.chv_months AS chv_month_delta,
    st.case_row_count AS service_case_row_count,
    sf.case_row_count AS surface_case_row_count,
    sf.case_row_count - st.case_row_count AS case_row_delta,
    st.case_tested_count AS service_case_tested_count,
    sf.case_tested_count AS surface_case_tested_count,
    sf.case_tested_count - st.case_tested_count AS case_tested_delta,
    st.case_positive_count AS service_case_positive_count,
    sf.case_positive_count AS surface_case_positive_count,
    sf.case_positive_count - st.case_positive_count AS case_positive_delta,
    st.case_managed_treatment_count AS service_case_managed_treatment_count,
    sf.case_managed_treatment_count AS surface_case_managed_treatment_count,
    sf.case_managed_treatment_count - st.case_managed_treatment_count
        AS case_managed_treatment_delta,
    st.case_referral_count AS service_case_referral_count,
    sf.case_referral_count AS surface_case_referral_count,
    sf.case_referral_count - st.case_referral_count AS case_referral_delta,
    st.case_treatment_stockout_count AS service_case_treatment_stockout_count,
    sf.case_treatment_stockout_count AS surface_case_treatment_stockout_count,
    sf.case_treatment_stockout_count - st.case_treatment_stockout_count
        AS case_treatment_stockout_delta,
    st.awareness_session_count AS service_awareness_session_count,
    sf.awareness_session_count AS surface_awareness_session_count,
    sf.awareness_session_count - st.awareness_session_count AS awareness_session_delta,
    st.awareness_beneficiaries_total AS service_awareness_beneficiaries_total,
    sf.awareness_beneficiaries_total AS surface_awareness_beneficiaries_total,
    sf.awareness_beneficiaries_total - st.awareness_beneficiaries_total
        AS awareness_beneficiaries_delta
FROM source_totals st
CROSS JOIN surface_totals sf;

WITH source_tfc AS (
    SELECT
        t.target_chv_code_norm,
        t.business_month AS period_start_date,
        count(*) AS tfc_support_row_count,
        sum(t.support_report_count) AS tfc_support_report_count,
        sum(t.confirmed_positive_cases) AS tfc_confirmed_positive_count,
        sum(t.mrdt_tested_cases) AS tfc_mrdt_tested_count,
        sum(t.treated_cases_tfc) AS tfc_treated_case_count,
        sum(t.referred_cases_tfc) AS tfc_referred_case_count,
        sum(CASE WHEN t.mrdt_stockout_tfc THEN 1 ELSE 0 END) AS tfc_mrdt_stockout_report_count,
        sum(CASE WHEN t.act_stockout_tfc THEN 1 ELSE 0 END) AS tfc_act_stockout_report_count,
        sum(t.education_sessions_total) AS tfc_education_session_count,
        sum(t.education_beneficiaries_total) AS tfc_education_beneficiary_count
    FROM iccm_work.chv_monthly_tfc_support_fact t
    JOIN iccm_work.chv_admin_context ac
        ON ac.chv_code_current = t.target_chv_code_norm
    WHERE t.business_month IS NOT NULL
    GROUP BY
        t.target_chv_code_norm,
        t.business_month
),
surface_tfc AS (
    SELECT
        chv_code_current AS target_chv_code_norm,
        period_start_date,
        tfc_support_row_count,
        tfc_support_report_count,
        tfc_confirmed_positive_count,
        tfc_mrdt_tested_count,
        tfc_treated_case_count,
        tfc_referred_case_count,
        tfc_mrdt_stockout_report_count,
        tfc_act_stockout_report_count,
        tfc_education_session_count,
        tfc_education_beneficiary_count
    FROM iccm_work.chv_reporting_readiness_month_fact
    WHERE tfc_support_report_count > 0
),
source_totals AS (
    SELECT
        count(*) AS chv_months,
        sum(tfc_support_row_count) AS tfc_support_row_count,
        sum(tfc_support_report_count) AS tfc_support_report_count,
        sum(tfc_confirmed_positive_count) AS tfc_confirmed_positive_count,
        sum(tfc_mrdt_tested_count) AS tfc_mrdt_tested_count,
        sum(tfc_treated_case_count) AS tfc_treated_case_count,
        sum(tfc_referred_case_count) AS tfc_referred_case_count,
        sum(tfc_mrdt_stockout_report_count) AS tfc_mrdt_stockout_report_count,
        sum(tfc_act_stockout_report_count) AS tfc_act_stockout_report_count,
        sum(tfc_education_session_count) AS tfc_education_session_count,
        sum(tfc_education_beneficiary_count) AS tfc_education_beneficiary_count
    FROM source_tfc
),
surface_totals AS (
    SELECT
        count(*) AS chv_months,
        sum(tfc_support_row_count) AS tfc_support_row_count,
        sum(tfc_support_report_count) AS tfc_support_report_count,
        sum(tfc_confirmed_positive_count) AS tfc_confirmed_positive_count,
        sum(tfc_mrdt_tested_count) AS tfc_mrdt_tested_count,
        sum(tfc_treated_case_count) AS tfc_treated_case_count,
        sum(tfc_referred_case_count) AS tfc_referred_case_count,
        sum(tfc_mrdt_stockout_report_count) AS tfc_mrdt_stockout_report_count,
        sum(tfc_act_stockout_report_count) AS tfc_act_stockout_report_count,
        sum(tfc_education_session_count) AS tfc_education_session_count,
        sum(tfc_education_beneficiary_count) AS tfc_education_beneficiary_count
    FROM surface_tfc
)
SELECT
    st.chv_months AS source_tfc_chv_months,
    sf.chv_months AS surface_tfc_chv_months,
    sf.chv_months - st.chv_months AS chv_month_delta,
    st.tfc_support_row_count AS source_tfc_support_row_count,
    sf.tfc_support_row_count AS surface_tfc_support_row_count,
    sf.tfc_support_row_count - st.tfc_support_row_count AS tfc_support_row_delta,
    st.tfc_support_report_count AS source_tfc_support_report_count,
    sf.tfc_support_report_count AS surface_tfc_support_report_count,
    sf.tfc_support_report_count - st.tfc_support_report_count AS tfc_support_report_delta,
    st.tfc_confirmed_positive_count AS source_tfc_confirmed_positive_count,
    sf.tfc_confirmed_positive_count AS surface_tfc_confirmed_positive_count,
    sf.tfc_confirmed_positive_count - st.tfc_confirmed_positive_count
        AS tfc_confirmed_positive_delta,
    st.tfc_mrdt_tested_count AS source_tfc_mrdt_tested_count,
    sf.tfc_mrdt_tested_count AS surface_tfc_mrdt_tested_count,
    sf.tfc_mrdt_tested_count - st.tfc_mrdt_tested_count AS tfc_mrdt_tested_delta,
    st.tfc_treated_case_count AS source_tfc_treated_case_count,
    sf.tfc_treated_case_count AS surface_tfc_treated_case_count,
    sf.tfc_treated_case_count - st.tfc_treated_case_count AS tfc_treated_case_delta,
    st.tfc_referred_case_count AS source_tfc_referred_case_count,
    sf.tfc_referred_case_count AS surface_tfc_referred_case_count,
    sf.tfc_referred_case_count - st.tfc_referred_case_count AS tfc_referred_case_delta,
    st.tfc_mrdt_stockout_report_count AS source_tfc_mrdt_stockout_report_count,
    sf.tfc_mrdt_stockout_report_count AS surface_tfc_mrdt_stockout_report_count,
    sf.tfc_mrdt_stockout_report_count - st.tfc_mrdt_stockout_report_count
        AS tfc_mrdt_stockout_delta,
    st.tfc_act_stockout_report_count AS source_tfc_act_stockout_report_count,
    sf.tfc_act_stockout_report_count AS surface_tfc_act_stockout_report_count,
    sf.tfc_act_stockout_report_count - st.tfc_act_stockout_report_count
        AS tfc_act_stockout_delta,
    st.tfc_education_session_count AS source_tfc_education_session_count,
    sf.tfc_education_session_count AS surface_tfc_education_session_count,
    sf.tfc_education_session_count - st.tfc_education_session_count
        AS tfc_education_session_delta,
    st.tfc_education_beneficiary_count AS source_tfc_education_beneficiary_count,
    sf.tfc_education_beneficiary_count AS surface_tfc_education_beneficiary_count,
    sf.tfc_education_beneficiary_count - st.tfc_education_beneficiary_count
        AS tfc_education_beneficiary_delta
FROM source_totals st
CROSS JOIN surface_totals sf;

SELECT
    period_start_date,
    count(*) AS active_current_chvs,
    count(*) FILTER (
        WHERE current_user_linkage_status = 'has_activated_user'
    ) AS chvs_with_activated_user,
    count(*) FILTER (WHERE direct_submission_flag) AS direct_submission_chvs,
    count(*) FILTER (WHERE direct_service_activity_flag)
        AS direct_service_activity_chvs,
    count(*) FILTER (WHERE direct_stock_activity_flag)
        AS direct_stock_activity_chvs,
    count(*) FILTER (WHERE tfc_support_evidence_flag)
        AS tfc_support_evidence_chvs,
    count(*) FILTER (WHERE direct_or_tfc_reporting_evidence_flag)
        AS direct_or_tfc_reporting_evidence_chvs,
    count(*) FILTER (WHERE tfc_evidence_without_direct_submission_flag)
        AS tfc_evidence_without_direct_submission_chvs,
    count(*) FILTER (
        WHERE reporting_evidence_status = 'no_reporting_evidence'
    ) AS no_reporting_evidence_chvs,
    sum(case_positive_count) AS direct_positive_cases,
    sum(tfc_confirmed_positive_count) AS tfc_confirmed_positive_cases
FROM iccm_work.chv_reporting_readiness_month_fact
GROUP BY period_start_date
ORDER BY period_start_date;

SELECT
    admin_geo_relation_status,
    count(DISTINCT chv_team_uid) AS chv_teams,
    count(*) AS chv_months
FROM iccm_work.chv_reporting_readiness_month_fact
GROUP BY admin_geo_relation_status
ORDER BY admin_geo_relation_status;
