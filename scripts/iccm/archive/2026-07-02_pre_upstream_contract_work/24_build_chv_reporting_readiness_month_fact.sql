-- Build the ICCM/CHV monthly reporting and readiness surface.
--
-- This table is a denominator/reporting-rate surface. It keeps CHV-submitted
-- work as the direct service truth and keeps TFC monthly reports as a separate
-- admin/support evidence lane.
--
-- Grain: one active current CHV team + one reporting month.

CREATE SCHEMA IF NOT EXISTS iccm_work;

DROP TABLE IF EXISTS iccm_work.chv_reporting_readiness_month_fact;

CREATE TABLE iccm_work.chv_reporting_readiness_month_fact AS
WITH source_months AS (
    SELECT business_month AS period_start_date
    FROM iccm_work.chv_submitted_work_fact
    WHERE business_month IS NOT NULL
    UNION ALL
    SELECT period_start_date
    FROM iccm_work.chv_service_volume_month_fact
    WHERE period_start_date IS NOT NULL
    UNION ALL
    SELECT period_start_date
    FROM iccm_work.chv_stock_pressure_month_fact
    WHERE period_start_date IS NOT NULL
    UNION ALL
    SELECT business_month AS period_start_date
    FROM iccm_work.chv_monthly_tfc_support_fact
    WHERE business_month IS NOT NULL
),
source_month_bounds AS (
    SELECT
        min(period_start_date) AS min_period_start_date,
        max(period_start_date) AS max_period_start_date
    FROM source_months
),
month_spine AS (
    SELECT
        gs.period_start_date::date AS period_start_date,
        (gs.period_start_date::date + INTERVAL '1 month - 1 day')::date
            AS period_end_date
    FROM source_month_bounds b
    CROSS JOIN LATERAL generate_series(
        b.min_period_start_date,
        b.max_period_start_date,
        INTERVAL '1 month'
    ) AS gs(period_start_date)
),
roster_geo AS (
    SELECT
        r.chv_team_uid,
        max(r.team_user_count)::integer AS team_user_count,
        max(r.team_activated_user_count)::integer AS team_activated_user_count,
        CASE
            WHEN count(DISTINCT r.district_org_unit_uid)
                    FILTER (WHERE r.district_org_unit_uid IS NOT NULL) = 1
                THEN min(r.district_org_unit_uid)
        END AS district_org_unit_uid,
        CASE
            WHEN count(DISTINCT r.district_org_unit_uid)
                    FILTER (WHERE r.district_org_unit_uid IS NOT NULL) = 1
                THEN min(r.district_org_unit_code)
        END AS district_org_unit_code,
        CASE
            WHEN count(DISTINCT r.district_org_unit_uid)
                    FILTER (WHERE r.district_org_unit_uid IS NOT NULL) = 1
                THEN min(r.district_org_unit_name)
        END AS district_org_unit_name,
        CASE
            WHEN count(DISTINCT r.governorate_org_unit_uid)
                    FILTER (WHERE r.governorate_org_unit_uid IS NOT NULL) = 1
                THEN min(r.governorate_org_unit_uid)
        END AS governorate_org_unit_uid,
        CASE
            WHEN count(DISTINCT r.governorate_org_unit_uid)
                    FILTER (WHERE r.governorate_org_unit_uid IS NOT NULL) = 1
                THEN min(r.governorate_org_unit_code)
        END AS governorate_org_unit_code,
        CASE
            WHEN count(DISTINCT r.governorate_org_unit_uid)
                    FILTER (WHERE r.governorate_org_unit_uid IS NOT NULL) = 1
                THEN min(r.governorate_org_unit_name)
        END AS governorate_org_unit_name,
        CASE
            WHEN count(DISTINCT r.governorate_org_unit_uid)
                    FILTER (WHERE r.governorate_org_unit_uid IS NOT NULL) = 0
              OR count(DISTINCT r.district_org_unit_uid)
                    FILTER (WHERE r.district_org_unit_uid IS NOT NULL) = 0
                THEN 'MISSING_ADMIN_GEO'
            WHEN count(DISTINCT r.governorate_org_unit_uid)
                    FILTER (WHERE r.governorate_org_unit_uid IS NOT NULL) > 1
                THEN 'MULTIPLE_GOVERNORATE_INFERRED'
            WHEN count(DISTINCT r.district_org_unit_uid)
                    FILTER (WHERE r.district_org_unit_uid IS NOT NULL) > 1
                THEN 'MULTIPLE_DISTRICT_INFERRED'
            ELSE 'CLEAN_ONE_DISTRICT'
        END AS admin_geo_relation_status
    FROM iccm_work.chv_assignment_roster r
    WHERE r.roster_active_flag
    GROUP BY r.chv_team_uid
),
chv_month_spine AS (
    SELECT
        md5(
            concat_ws('|',
                'reporting_readiness_month',
                m.period_start_date::text,
                ac.chv_team_uid
            )
        ) AS reporting_readiness_month_fact_key,
        m.period_start_date,
        m.period_end_date,
        ac.chv_team_uid,
        ac.chv_team_code,
        ac.chv_code_current,
        ac.chv_team_name,
        ac.chv_app_user_first_names,
        rg.team_user_count,
        rg.team_activated_user_count,
        ac.assignment_scope_count,
        ac.catchment_count,
        rg.district_org_unit_uid,
        rg.district_org_unit_code,
        rg.district_org_unit_name,
        rg.governorate_org_unit_uid,
        rg.governorate_org_unit_code,
        rg.governorate_org_unit_name,
        rg.admin_geo_relation_status,
        ac.admin_hf_relation_status,
        ac.admin_hf_code,
        ac.admin_hf_name,
        ac.admin_hf_type,
        ac.admin_hf_owner,
        ac.tfc_relation_status,
        ac.tfc_team_uid,
        ac.tfc_team_code,
        ac.tfc_team_name,
        ac.tfc_app_user_first_names,
        cal.greg_year,
        cal.greg_month,
        cal.iso_year,
        cal.iso_week_no,
        cal.iso_week_start_date,
        cal.iso_week_end_date
    FROM iccm_work.chv_admin_context ac
    CROSS JOIN month_spine m
    LEFT JOIN roster_geo rg
        ON rg.chv_team_uid = ac.chv_team_uid
    LEFT JOIN dims.dim_calendar cal
        ON cal.date_actual = m.period_start_date
),
direct_month AS (
    SELECT
        f.chv_team_uid,
        f.business_month AS period_start_date,
        count(*)::integer AS submitted_event_count,
        count(DISTINCT f.submission_uid)::integer AS submission_count,
        count(DISTINCT f.business_date)::integer AS active_submission_day_count,
        count(DISTINCT f.business_date)
            FILTER (WHERE f.work_type IN ('case_register', 'awareness'))::integer
            AS active_service_day_count,
        count(*) FILTER (WHERE f.work_type = 'case_register')::integer AS case_event_count,
        count(DISTINCT f.submission_uid)
            FILTER (WHERE f.work_type = 'case_register')::integer
            AS case_submission_count,
        COALESCE(sum(f.case_row_count), 0)::integer AS case_row_count,
        COALESCE(sum(CASE WHEN f.case_tested_flag THEN 1 ELSE 0 END), 0)::integer
            AS case_tested_count,
        COALESCE(sum(CASE WHEN f.case_not_tested_flag THEN 1 ELSE 0 END), 0)::integer
            AS case_not_tested_count,
        COALESCE(sum(CASE WHEN f.case_test_negative_flag THEN 1 ELSE 0 END), 0)::integer
            AS case_test_negative_count,
        COALESCE(sum(CASE WHEN f.case_positive_flag THEN 1 ELSE 0 END), 0)::integer
            AS case_positive_count,
        COALESCE(sum(CASE WHEN f.case_positive_pf_flag THEN 1 ELSE 0 END), 0)::integer
            AS case_positive_pf_count,
        COALESCE(sum(CASE WHEN f.case_positive_pv_flag THEN 1 ELSE 0 END), 0)::integer
            AS case_positive_pv_count,
        COALESCE(sum(CASE WHEN f.case_positive_mixed_flag THEN 1 ELSE 0 END), 0)::integer
            AS case_positive_mixed_count,
        COALESCE(sum(CASE WHEN f.case_simple_flag THEN 1 ELSE 0 END), 0)::integer
            AS case_simple_count,
        COALESCE(sum(CASE WHEN f.case_severe_flag THEN 1 ELSE 0 END), 0)::integer
            AS case_severe_count,
        COALESCE(sum(CASE WHEN f.case_detection_active_flag THEN 1 ELSE 0 END), 0)::integer
            AS case_detection_active_count,
        COALESCE(sum(CASE WHEN f.case_detection_reactive_flag THEN 1 ELSE 0 END), 0)::integer
            AS case_detection_reactive_count,
        COALESCE(sum(CASE WHEN f.case_managed_treatment_flag THEN 1 ELSE 0 END), 0)::integer
            AS case_managed_treatment_count,
        COALESCE(sum(CASE WHEN f.case_referral_flag THEN 1 ELSE 0 END), 0)::integer
            AS case_referral_count,
        COALESCE(sum(CASE WHEN f.case_referral_with_first_dose_flag THEN 1 ELSE 0 END), 0)::integer
            AS case_referral_with_first_dose_count,
        COALESCE(sum(CASE WHEN f.case_medicine_given_flag THEN 1 ELSE 0 END), 0)::integer
            AS case_medicine_given_count,
        COALESCE(sum(CASE WHEN f.case_treatment_stockout_flag THEN 1 ELSE 0 END), 0)::integer
            AS case_treatment_stockout_count,
        COALESCE(sum(f.case_prescribed_quantity), 0)::numeric AS case_prescribed_quantity,
        COALESCE(sum(CASE WHEN f.case_pregnant_flag THEN 1 ELSE 0 END), 0)::integer
            AS case_pregnant_count,
        COALESCE(sum(CASE WHEN f.case_under_5_flag THEN 1 ELSE 0 END), 0)::integer
            AS case_under_5_count,
        count(*) FILTER (WHERE f.work_type = 'awareness')::integer AS awareness_event_count,
        count(DISTINCT f.submission_uid)
            FILTER (WHERE f.work_type = 'awareness')::integer
            AS awareness_submission_count,
        COALESCE(sum(f.awareness_session_count), 0)::integer AS awareness_session_count,
        COALESCE(sum(f.awareness_session_count)
            FILTER (WHERE f.awareness_topic_code = 'lsm'), 0)::integer
            AS awareness_lsm_session_count,
        COALESCE(sum(f.awareness_session_count)
            FILTER (WHERE f.awareness_topic_code = 'itns_usage'), 0)::integer
            AS awareness_itns_usage_session_count,
        COALESCE(sum(f.awareness_session_count)
            FILTER (WHERE f.awareness_topic_code = 'malarial_transmission'), 0)::integer
            AS awareness_malaria_transmission_session_count,
        COALESCE(sum(f.awareness_beneficiaries_total), 0)::numeric
            AS awareness_beneficiaries_total,
        COALESCE(sum(f.awareness_beneficiaries_lsm), 0)::numeric
            AS awareness_beneficiaries_lsm,
        COALESCE(sum(f.awareness_beneficiaries_itns_usage), 0)::numeric
            AS awareness_beneficiaries_itns_usage,
        COALESCE(sum(f.awareness_beneficiaries_malaria_transmission), 0)::numeric
            AS awareness_beneficiaries_malaria_transmission,
        count(*) FILTER (WHERE f.work_type = 'stock_consumption')::integer
            AS stock_event_count,
        count(DISTINCT f.submission_uid)
            FILTER (WHERE f.work_type = 'stock_consumption')::integer
            AS stock_submission_count,
        COALESCE(sum(f.stock_report_count), 0)::integer AS stock_report_count,
        COALESCE(sum(f.stock_root_row_count), 0)::integer AS stock_root_row_count,
        COALESCE(sum(f.stock_commodity_row_count), 0)::integer AS stock_commodity_row_count
    FROM iccm_work.chv_submitted_work_fact f
    WHERE f.chv_team_uid IS NOT NULL
      AND f.business_month IS NOT NULL
    GROUP BY
        f.chv_team_uid,
        f.business_month
),
tfc_month AS (
    SELECT
        t.target_chv_code_norm AS chv_code_current,
        t.business_month AS period_start_date,
        count(*)::integer AS tfc_support_row_count,
        COALESCE(sum(t.support_report_count), 0)::integer AS tfc_support_report_count,
        COALESCE(sum(t.probable_cases), 0)::numeric AS tfc_probable_case_count,
        COALESCE(sum(t.mrdt_tested_cases), 0)::numeric AS tfc_mrdt_tested_count,
        COALESCE(sum(t.pf_cases), 0)::numeric AS tfc_pf_case_count,
        COALESCE(sum(t.pv_cases), 0)::numeric AS tfc_pv_case_count,
        COALESCE(sum(t.mixed_cases), 0)::numeric AS tfc_mixed_case_count,
        COALESCE(sum(t.confirmed_positive_cases), 0)::numeric
            AS tfc_confirmed_positive_count,
        COALESCE(sum(t.simple_malaria_cases_tfc), 0)::numeric
            AS tfc_simple_malaria_case_count,
        COALESCE(sum(t.severe_malaria_cases_tfc), 0)::numeric
            AS tfc_severe_malaria_case_count,
        COALESCE(sum(t.treated_cases_tfc), 0)::numeric AS tfc_treated_case_count,
        COALESCE(sum(t.referred_cases_tfc), 0)::numeric AS tfc_referred_case_count,
        COALESCE(sum(CASE WHEN t.mrdt_stockout_tfc THEN 1 ELSE 0 END), 0)::integer
            AS tfc_mrdt_stockout_report_count,
        COALESCE(sum(CASE WHEN t.act_stockout_tfc THEN 1 ELSE 0 END), 0)::integer
            AS tfc_act_stockout_report_count,
        COALESCE(sum(t.education_sessions_total), 0)::numeric
            AS tfc_education_session_count,
        COALESCE(sum(t.education_beneficiaries_total), 0)::numeric
            AS tfc_education_beneficiary_count
    FROM iccm_work.chv_monthly_tfc_support_fact t
    WHERE t.target_chv_code_norm IS NOT NULL
      AND t.business_month IS NOT NULL
    GROUP BY
        t.target_chv_code_norm,
        t.business_month
),
joined AS (
    SELECT
        s.*,
        CASE
            WHEN COALESCE(s.team_activated_user_count, 0) > 0
                THEN 'has_activated_user'
            WHEN COALESCE(s.team_user_count, 0) > 0
                THEN 'linked_user_not_activated'
            ELSE 'no_linked_user'
        END AS current_user_linkage_status,
        COALESCE(dm.submitted_event_count, 0) AS submitted_event_count,
        COALESCE(dm.submission_count, 0) AS submission_count,
        COALESCE(dm.active_submission_day_count, 0) AS active_submission_day_count,
        COALESCE(dm.active_service_day_count, 0) AS active_service_day_count,
        COALESCE(dm.case_event_count, 0) AS case_event_count,
        COALESCE(dm.case_submission_count, 0) AS case_submission_count,
        COALESCE(dm.case_row_count, 0) AS case_row_count,
        COALESCE(dm.case_tested_count, 0) AS case_tested_count,
        COALESCE(dm.case_not_tested_count, 0) AS case_not_tested_count,
        COALESCE(dm.case_test_negative_count, 0) AS case_test_negative_count,
        COALESCE(dm.case_positive_count, 0) AS case_positive_count,
        COALESCE(dm.case_positive_pf_count, 0) AS case_positive_pf_count,
        COALESCE(dm.case_positive_pv_count, 0) AS case_positive_pv_count,
        COALESCE(dm.case_positive_mixed_count, 0) AS case_positive_mixed_count,
        COALESCE(dm.case_simple_count, 0) AS case_simple_count,
        COALESCE(dm.case_severe_count, 0) AS case_severe_count,
        COALESCE(dm.case_detection_active_count, 0) AS case_detection_active_count,
        COALESCE(dm.case_detection_reactive_count, 0) AS case_detection_reactive_count,
        COALESCE(dm.case_managed_treatment_count, 0) AS case_managed_treatment_count,
        COALESCE(dm.case_referral_count, 0) AS case_referral_count,
        COALESCE(dm.case_referral_with_first_dose_count, 0)
            AS case_referral_with_first_dose_count,
        COALESCE(dm.case_medicine_given_count, 0) AS case_medicine_given_count,
        COALESCE(dm.case_treatment_stockout_count, 0) AS case_treatment_stockout_count,
        COALESCE(dm.case_prescribed_quantity, 0)::numeric AS case_prescribed_quantity,
        COALESCE(dm.case_pregnant_count, 0) AS case_pregnant_count,
        COALESCE(dm.case_under_5_count, 0) AS case_under_5_count,
        COALESCE(dm.awareness_event_count, 0) AS awareness_event_count,
        COALESCE(dm.awareness_submission_count, 0) AS awareness_submission_count,
        COALESCE(dm.awareness_session_count, 0) AS awareness_session_count,
        COALESCE(dm.awareness_lsm_session_count, 0) AS awareness_lsm_session_count,
        COALESCE(dm.awareness_itns_usage_session_count, 0)
            AS awareness_itns_usage_session_count,
        COALESCE(dm.awareness_malaria_transmission_session_count, 0)
            AS awareness_malaria_transmission_session_count,
        COALESCE(dm.awareness_beneficiaries_total, 0)::numeric
            AS awareness_beneficiaries_total,
        COALESCE(dm.awareness_beneficiaries_lsm, 0)::numeric
            AS awareness_beneficiaries_lsm,
        COALESCE(dm.awareness_beneficiaries_itns_usage, 0)::numeric
            AS awareness_beneficiaries_itns_usage,
        COALESCE(dm.awareness_beneficiaries_malaria_transmission, 0)::numeric
            AS awareness_beneficiaries_malaria_transmission,
        COALESCE(dm.stock_event_count, 0) AS stock_event_count,
        COALESCE(dm.stock_submission_count, 0) AS stock_submission_count,
        COALESCE(dm.stock_report_count, 0) AS stock_report_count,
        COALESCE(dm.stock_root_row_count, 0) AS stock_root_row_count,
        COALESCE(dm.stock_commodity_row_count, 0) AS stock_commodity_row_count,
        COALESCE(tm.tfc_support_row_count, 0) AS tfc_support_row_count,
        COALESCE(tm.tfc_support_report_count, 0) AS tfc_support_report_count,
        COALESCE(tm.tfc_probable_case_count, 0)::numeric AS tfc_probable_case_count,
        COALESCE(tm.tfc_mrdt_tested_count, 0)::numeric AS tfc_mrdt_tested_count,
        COALESCE(tm.tfc_pf_case_count, 0)::numeric AS tfc_pf_case_count,
        COALESCE(tm.tfc_pv_case_count, 0)::numeric AS tfc_pv_case_count,
        COALESCE(tm.tfc_mixed_case_count, 0)::numeric AS tfc_mixed_case_count,
        COALESCE(tm.tfc_confirmed_positive_count, 0)::numeric
            AS tfc_confirmed_positive_count,
        COALESCE(tm.tfc_simple_malaria_case_count, 0)::numeric
            AS tfc_simple_malaria_case_count,
        COALESCE(tm.tfc_severe_malaria_case_count, 0)::numeric
            AS tfc_severe_malaria_case_count,
        COALESCE(tm.tfc_treated_case_count, 0)::numeric AS tfc_treated_case_count,
        COALESCE(tm.tfc_referred_case_count, 0)::numeric AS tfc_referred_case_count,
        COALESCE(tm.tfc_mrdt_stockout_report_count, 0)
            AS tfc_mrdt_stockout_report_count,
        COALESCE(tm.tfc_act_stockout_report_count, 0)
            AS tfc_act_stockout_report_count,
        COALESCE(tm.tfc_education_session_count, 0)::numeric
            AS tfc_education_session_count,
        COALESCE(tm.tfc_education_beneficiary_count, 0)::numeric
            AS tfc_education_beneficiary_count
    FROM chv_month_spine s
    LEFT JOIN direct_month dm
        ON dm.chv_team_uid = s.chv_team_uid
        AND dm.period_start_date = s.period_start_date
    LEFT JOIN tfc_month tm
        ON tm.chv_code_current = s.chv_code_current
        AND tm.period_start_date = s.period_start_date
),
with_status AS (
    SELECT
        j.*,
        j.submitted_event_count > 0 AS direct_submission_flag,
        j.case_row_count > 0 AS direct_case_activity_flag,
        j.awareness_session_count > 0 AS direct_awareness_activity_flag,
        (j.case_row_count > 0 OR j.awareness_session_count > 0)
            AS direct_service_activity_flag,
        j.stock_report_count > 0 AS direct_stock_activity_flag,
        j.tfc_support_report_count > 0 AS tfc_support_evidence_flag,
        (j.submitted_event_count > 0 OR j.tfc_support_report_count > 0)
            AS direct_or_tfc_reporting_evidence_flag,
        (j.submitted_event_count = 0 AND j.tfc_support_report_count > 0)
            AS tfc_evidence_without_direct_submission_flag,
        CASE
            WHEN j.submitted_event_count > 0
             AND j.tfc_support_report_count > 0
                THEN 'direct_submission_and_tfc_evidence'
            WHEN j.submitted_event_count > 0 THEN 'direct_submission_only'
            WHEN j.tfc_support_report_count > 0
                THEN 'tfc_evidence_without_direct_submission'
            ELSE 'no_reporting_evidence'
        END AS reporting_evidence_status
    FROM joined j
),
with_history AS (
    SELECT
        ws.*,
        min(ws.period_start_date) FILTER (WHERE ws.direct_submission_flag)
            OVER (PARTITION BY ws.chv_team_uid) AS first_direct_submission_month,
        max(ws.period_start_date) FILTER (WHERE ws.direct_submission_flag)
            OVER (PARTITION BY ws.chv_team_uid) AS last_direct_submission_month,
        count(*) FILTER (WHERE ws.direct_submission_flag)
            OVER (PARTITION BY ws.chv_team_uid)::integer AS direct_submission_month_count,
        max(ws.period_start_date) FILTER (WHERE ws.direct_submission_flag)
            OVER (
                PARTITION BY ws.chv_team_uid
                ORDER BY ws.period_start_date
                ROWS BETWEEN UNBOUNDED PRECEDING AND CURRENT ROW
            ) AS last_direct_submission_month_to_date
    FROM with_status ws
)
SELECT
    wh.*,
    wh.first_direct_submission_month IS NULL AS direct_submission_never_observed_flag,
    (
        wh.last_direct_submission_month_to_date IS NOT NULL
        AND NOT wh.direct_submission_flag
    ) AS direct_submission_previously_observed_not_current_flag,
    CASE
        WHEN wh.last_direct_submission_month_to_date IS NOT NULL
            THEN (
                date_part('year', age(wh.period_start_date, wh.last_direct_submission_month_to_date)) * 12
              + date_part('month', age(wh.period_start_date, wh.last_direct_submission_month_to_date))
            )::integer
    END AS months_since_last_direct_submission,
    now() AS built_at
FROM with_history wh;

CREATE UNIQUE INDEX chv_reporting_readiness_month_fact_key_uidx
    ON iccm_work.chv_reporting_readiness_month_fact (reporting_readiness_month_fact_key);

CREATE UNIQUE INDEX chv_reporting_readiness_month_fact_grain_uidx
    ON iccm_work.chv_reporting_readiness_month_fact (period_start_date, chv_team_uid);

CREATE INDEX chv_reporting_readiness_month_fact_period_idx
    ON iccm_work.chv_reporting_readiness_month_fact (period_start_date);

CREATE INDEX chv_reporting_readiness_month_fact_team_idx
    ON iccm_work.chv_reporting_readiness_month_fact (chv_team_uid, period_start_date);

CREATE INDEX chv_reporting_readiness_month_fact_district_idx
    ON iccm_work.chv_reporting_readiness_month_fact (district_org_unit_uid, period_start_date);

CREATE INDEX chv_reporting_readiness_month_fact_hf_idx
    ON iccm_work.chv_reporting_readiness_month_fact (admin_hf_code, period_start_date);

CREATE INDEX chv_reporting_readiness_month_fact_tfc_idx
    ON iccm_work.chv_reporting_readiness_month_fact (tfc_team_uid, period_start_date);

CREATE INDEX chv_reporting_readiness_month_fact_status_idx
    ON iccm_work.chv_reporting_readiness_month_fact (
        current_user_linkage_status,
        reporting_evidence_status
    );

COMMENT ON TABLE iccm_work.chv_reporting_readiness_month_fact IS
    'One-row-per-active-CHV/month reporting readiness surface. Direct CHV-submitted counts keep the service-volume column names; TFC monthly reports are kept as a separate admin/support evidence lane with tfc_* columns.';

ANALYZE iccm_work.chv_reporting_readiness_month_fact;
