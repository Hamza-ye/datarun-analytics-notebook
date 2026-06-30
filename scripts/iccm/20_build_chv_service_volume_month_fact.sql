-- Build the ICCM/CHV monthly service-volume surface.
--
-- This is an observed service aggregate, not a reporting-completeness surface.
-- It starts from iccm_work.chv_submitted_work_fact and includes only CHV
-- case-register and awareness service activity.
--
-- Grain: one CHV assignment/catchment/month with observed case or awareness
-- activity.

CREATE SCHEMA IF NOT EXISTS iccm_work;

DROP TABLE IF EXISTS iccm_work.chv_service_volume_month_fact;

CREATE TABLE iccm_work.chv_service_volume_month_fact AS
WITH service_month_rows AS (
    SELECT
        date_trunc('month', f.business_date)::date AS period_start_date,
        (date_trunc('month', f.business_date)::date + INTERVAL '1 month - 1 day')::date
            AS period_end_date,
        f.*
    FROM iccm_work.chv_submitted_work_fact f
    WHERE f.business_date IS NOT NULL
      AND f.work_type IN ('case_register', 'awareness')
),
chv_user_names AS (
    SELECT
        r.chv_team_uid,
        min(r.team_user_first_names) AS chv_app_user_first_names
    FROM iccm_work.chv_assignment_roster r
    GROUP BY r.chv_team_uid
),
aggregated AS (
    SELECT
        md5(
            concat_ws('|',
                'service_volume_month',
                s.period_start_date::text,
                COALESCE(s.chv_team_uid, '__NULL__'),
                COALESCE(s.assigned_assignment_uid, '__NULL__'),
                COALESCE(s.catchment_org_unit_uid, '__NULL__')
            )
        ) AS service_volume_month_fact_key,
        s.period_start_date,
        s.period_end_date,
        s.chv_team_uid,
        min(s.chv_team_code) AS chv_team_code,
        min(s.chv_code_current) AS chv_code_current,
        min(s.chv_team_name) AS chv_team_name,
        bool_or(COALESCE(s.chv_team_disabled, false)) AS chv_team_disabled,
        max(s.team_user_count) AS team_user_count,
        max(s.team_activated_user_count) AS team_activated_user_count,
        bool_or(COALESCE(s.team_many_users_flag, false)) AS team_many_users_flag,
        s.assigned_assignment_uid,
        min(s.assignment_scope_key) AS assignment_scope_key,
        s.catchment_org_unit_uid,
        min(s.catchment_org_unit_code) AS catchment_org_unit_code,
        min(s.catchment_org_unit_name) AS catchment_org_unit_name,
        max(s.catchment_org_unit_level) AS catchment_org_unit_level,
        min(s.catchment_parent_org_unit_uid) AS catchment_parent_org_unit_uid,
        min(s.catchment_parent_org_unit_code) AS catchment_parent_org_unit_code,
        min(s.catchment_parent_org_unit_name) AS catchment_parent_org_unit_name,
        max(s.catchment_parent_org_unit_level) AS catchment_parent_org_unit_level,
        min(s.district_org_unit_uid) AS district_org_unit_uid,
        min(s.district_org_unit_code) AS district_org_unit_code,
        min(s.district_org_unit_name) AS district_org_unit_name,
        min(s.governorate_org_unit_uid) AS governorate_org_unit_uid,
        min(s.governorate_org_unit_code) AS governorate_org_unit_code,
        min(s.governorate_org_unit_name) AS governorate_org_unit_name,
        min(cal.greg_year) AS greg_year,
        min(cal.greg_month) AS greg_month,
        min(cal.iso_year) AS iso_year,
        min(cal.iso_week_no) AS iso_week_no,
        min(cal.iso_week_start_date) AS iso_week_start_date,
        min(cal.iso_week_end_date) AS iso_week_end_date,
        count(*)::integer AS submitted_event_count,
        count(DISTINCT s.submission_uid)::integer AS submission_count,
        count(DISTINCT s.business_date)::integer AS active_service_day_count,
        count(*) FILTER (WHERE s.work_type = 'case_register')::integer AS case_event_count,
        count(DISTINCT s.submission_uid) FILTER (WHERE s.work_type = 'case_register')::integer
            AS case_submission_count,
        COALESCE(sum(s.case_row_count), 0)::integer AS case_row_count,
        COALESCE(sum(CASE WHEN s.case_tested_flag THEN 1 ELSE 0 END), 0)::integer AS case_tested_count,
        COALESCE(sum(CASE WHEN s.case_not_tested_flag THEN 1 ELSE 0 END), 0)::integer
            AS case_not_tested_count,
        COALESCE(sum(CASE WHEN s.case_test_negative_flag THEN 1 ELSE 0 END), 0)::integer
            AS case_test_negative_count,
        COALESCE(sum(CASE WHEN s.case_positive_flag THEN 1 ELSE 0 END), 0)::integer
            AS case_positive_count,
        COALESCE(sum(CASE WHEN s.case_positive_pf_flag THEN 1 ELSE 0 END), 0)::integer
            AS case_positive_pf_count,
        COALESCE(sum(CASE WHEN s.case_positive_pv_flag THEN 1 ELSE 0 END), 0)::integer
            AS case_positive_pv_count,
        COALESCE(sum(CASE WHEN s.case_positive_mixed_flag THEN 1 ELSE 0 END), 0)::integer
            AS case_positive_mixed_count,
        COALESCE(sum(CASE WHEN s.case_simple_flag THEN 1 ELSE 0 END), 0)::integer AS case_simple_count,
        COALESCE(sum(CASE WHEN s.case_severe_flag THEN 1 ELSE 0 END), 0)::integer AS case_severe_count,
        COALESCE(sum(CASE WHEN s.case_detection_active_flag THEN 1 ELSE 0 END), 0)::integer
            AS case_detection_active_count,
        COALESCE(sum(CASE WHEN s.case_detection_reactive_flag THEN 1 ELSE 0 END), 0)::integer
            AS case_detection_reactive_count,
        COALESCE(sum(CASE WHEN s.case_managed_treatment_flag THEN 1 ELSE 0 END), 0)::integer
            AS case_managed_treatment_count,
        COALESCE(sum(CASE WHEN s.case_referral_flag THEN 1 ELSE 0 END), 0)::integer
            AS case_referral_count,
        COALESCE(sum(CASE WHEN s.case_referral_with_first_dose_flag THEN 1 ELSE 0 END), 0)::integer
            AS case_referral_with_first_dose_count,
        COALESCE(sum(CASE WHEN s.case_medicine_given_flag THEN 1 ELSE 0 END), 0)::integer
            AS case_medicine_given_count,
        COALESCE(sum(CASE WHEN s.case_treatment_stockout_flag THEN 1 ELSE 0 END), 0)::integer
            AS case_treatment_stockout_count,
        COALESCE(sum(s.case_prescribed_quantity), 0)::numeric AS case_prescribed_quantity,
        COALESCE(sum(CASE WHEN s.case_pregnant_flag THEN 1 ELSE 0 END), 0)::integer AS case_pregnant_count,
        COALESCE(sum(CASE WHEN s.case_under_5_flag THEN 1 ELSE 0 END), 0)::integer AS case_under_5_count,
        COALESCE(sum(CASE WHEN s.case_age_band = '<1y' THEN 1 ELSE 0 END), 0)::integer
            AS case_age_lt_1_count,
        COALESCE(sum(CASE WHEN s.case_age_band = '1-4y' THEN 1 ELSE 0 END), 0)::integer
            AS case_age_1_4_count,
        COALESCE(sum(CASE WHEN s.case_age_band = '5-14y' THEN 1 ELSE 0 END), 0)::integer
            AS case_age_5_14_count,
        COALESCE(sum(CASE WHEN s.case_age_band = '15-49y' THEN 1 ELSE 0 END), 0)::integer
            AS case_age_15_49_count,
        COALESCE(sum(CASE WHEN s.case_age_band = '50y+' THEN 1 ELSE 0 END), 0)::integer
            AS case_age_50_plus_count,
        count(*) FILTER (WHERE s.work_type = 'awareness')::integer AS awareness_event_count,
        count(DISTINCT s.submission_uid) FILTER (WHERE s.work_type = 'awareness')::integer
            AS awareness_submission_count,
        COALESCE(sum(s.awareness_session_count), 0)::integer AS awareness_session_count,
        COALESCE(sum(s.awareness_session_count) FILTER (WHERE s.awareness_topic_code = 'lsm'), 0)::integer
            AS awareness_lsm_session_count,
        COALESCE(sum(s.awareness_session_count) FILTER (WHERE s.awareness_topic_code = 'itns_usage'), 0)::integer
            AS awareness_itns_usage_session_count,
        COALESCE(sum(s.awareness_session_count) FILTER (WHERE s.awareness_topic_code = 'malarial_transmission'), 0)::integer
            AS awareness_malaria_transmission_session_count,
        COALESCE(sum(s.awareness_beneficiaries_total), 0)::numeric AS awareness_beneficiaries_total,
        COALESCE(sum(s.awareness_beneficiaries_lsm), 0)::numeric AS awareness_beneficiaries_lsm,
        COALESCE(sum(s.awareness_beneficiaries_itns_usage), 0)::numeric
            AS awareness_beneficiaries_itns_usage,
        COALESCE(sum(s.awareness_beneficiaries_malaria_transmission), 0)::numeric
            AS awareness_beneficiaries_malaria_transmission,
        COALESCE(sum(CASE WHEN s.business_date_quality_flag <> 'OK' THEN 1 ELSE 0 END), 0)::integer
            AS business_date_quality_issue_count,
        COALESCE(sum(CASE WHEN s.business_date_quality_flag <> 'OK' THEN 1 ELSE 0 END), 0) > 0
            AS business_date_quality_issue_flag,
        COALESCE(sum(CASE WHEN s.case_age_quality_flag = 'OK' THEN 1 ELSE 0 END), 0)::integer
            AS case_age_ok_count,
        COALESCE(sum(CASE WHEN s.case_age_quality_flag <> 'OK' THEN 1 ELSE 0 END), 0)::integer
            AS case_age_quality_issue_count,
        COALESCE(sum(CASE WHEN s.case_age_quality_flag <> 'OK' THEN 1 ELSE 0 END), 0) > 0
            AS case_age_quality_issue_flag,
        COALESCE(sum(CASE WHEN NOT s.roster_match_flag THEN 1 ELSE 0 END), 0)::integer
            AS roster_unmatched_count,
        COALESCE(sum(CASE WHEN NOT s.roster_match_flag THEN 1 ELSE 0 END), 0) > 0
            AS roster_unmatched_flag,
        min(s.business_date) AS min_business_date,
        max(s.business_date) AS max_business_date,
        min(s.created_at) AS min_created_at,
        max(s.created_at) AS max_created_at,
        min(s.submission_creation_time) AS min_submission_creation_time,
        max(s.submission_creation_time) AS max_submission_creation_time
    FROM service_month_rows s
    LEFT JOIN dims.dim_calendar cal
        ON cal.date_actual = s.period_start_date
    GROUP BY
        s.period_start_date,
        s.period_end_date,
        s.chv_team_uid,
        s.assigned_assignment_uid,
        s.catchment_org_unit_uid
)
SELECT
    a.*,
    cun.chv_app_user_first_names,
    (a.case_row_count > 0) AS observed_case_activity_flag,
    (a.awareness_session_count > 0) AS observed_awareness_activity_flag,
    (a.case_row_count > 0 OR a.awareness_session_count > 0) AS observed_service_activity_flag,
    now() AS built_at
FROM aggregated a
LEFT JOIN chv_user_names cun
    ON cun.chv_team_uid = a.chv_team_uid;

CREATE UNIQUE INDEX chv_service_volume_month_fact_key_uidx
    ON iccm_work.chv_service_volume_month_fact (service_volume_month_fact_key);

CREATE UNIQUE INDEX chv_service_volume_month_fact_grain_uidx
    ON iccm_work.chv_service_volume_month_fact (
        period_start_date,
        (COALESCE(chv_team_uid, '__NULL__')),
        (COALESCE(assigned_assignment_uid, '__NULL__')),
        (COALESCE(catchment_org_unit_uid, '__NULL__'))
    );

CREATE INDEX chv_service_volume_month_fact_period_idx
    ON iccm_work.chv_service_volume_month_fact (period_start_date);

CREATE INDEX chv_service_volume_month_fact_team_idx
    ON iccm_work.chv_service_volume_month_fact (chv_team_uid, period_start_date);

CREATE INDEX chv_service_volume_month_fact_catchment_idx
    ON iccm_work.chv_service_volume_month_fact (catchment_org_unit_uid, period_start_date);

CREATE INDEX chv_service_volume_month_fact_district_idx
    ON iccm_work.chv_service_volume_month_fact (district_org_unit_uid, period_start_date);

CREATE INDEX chv_service_volume_month_fact_quality_idx
    ON iccm_work.chv_service_volume_month_fact (
        business_date_quality_issue_flag,
        case_age_quality_issue_flag,
        roster_unmatched_flag
    );

COMMENT ON TABLE iccm_work.chv_service_volume_month_fact IS
    'Observed ICCM/CHV monthly service-volume surface for case-register and awareness activity. It is built directly from chv_submitted_work_fact and does not generate reporting-obligation or stock-pressure rows.';

ANALYZE iccm_work.chv_service_volume_month_fact;
