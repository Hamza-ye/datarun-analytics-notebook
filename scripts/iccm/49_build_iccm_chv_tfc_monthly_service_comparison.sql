-- Build the ICCM direct CHV vs TFC monthly service comparison candidate.
--
-- Grain:
-- - one CHV / report month row when either direct CHV service metrics or
--   TFC-reported monthly support metrics exist for that CHV/month.
--
-- Source role:
-- - comparison/QA only.
-- - Not a single source of truth.
-- - Not reporting completeness/readiness.
-- - Not stock ledger/custody.

\set ON_ERROR_STOP on

CREATE SCHEMA IF NOT EXISTS iccm_work;

DROP TABLE IF EXISTS iccm_work.iccm_chv_tfc_monthly_service_comparison;

CREATE TABLE iccm_work.iccm_chv_tfc_monthly_service_comparison AS
WITH direct_prepared AS (
    SELECT
        date_trunc('month', period_start_date)::date AS report_month_start_date,
        CASE
            WHEN observed_chv_team_uid IS NOT NULL
                THEN 'team:' || observed_chv_team_uid
            WHEN observed_chv_code_norm IS NOT NULL
                THEN 'code:' || observed_chv_code_norm
        END AS chv_join_key,
        *
    FROM iccm_work.iccm_service_metric_period
    WHERE period_start_date IS NOT NULL
),
direct_month AS (
    SELECT
        report_month_start_date AS direct_period_start_date,
        (report_month_start_date + INTERVAL '1 month - 1 day')::date
            AS direct_period_end_date,
        chv_join_key AS direct_chv_join_key,
        min(observed_chv_team_uid) AS direct_observed_chv_team_uid,
        min(observed_chv_team_code) AS direct_observed_chv_team_code,
        min(observed_chv_code_norm) AS direct_observed_chv_code_norm,
        min(observed_chv_team_name) AS direct_observed_chv_team_name,
        min(observed_chv_app_user_first_names)
            AS direct_observed_chv_app_user_first_names,
        count(DISTINCT observed_chv_team_uid) FILTER (
            WHERE observed_chv_team_uid IS NOT NULL
        )::integer AS direct_observed_chv_team_count,
        count(DISTINCT observed_chv_code_norm) FILTER (
            WHERE observed_chv_code_norm IS NOT NULL
        )::integer AS direct_observed_chv_code_count,
        min(assignment_uid) AS direct_assignment_uid,
        min(observed_chv_catchment_org_unit_uid)
            AS direct_observed_chv_catchment_org_unit_uid,
        min(observed_chv_catchment_org_unit_code)
            AS direct_observed_chv_catchment_org_unit_code,
        min(observed_chv_catchment_org_unit_name)
            AS direct_observed_chv_catchment_org_unit_name,
        count(DISTINCT assignment_uid) FILTER (
            WHERE assignment_uid IS NOT NULL
        )::integer AS direct_assignment_count,
        count(DISTINCT observed_chv_catchment_org_unit_uid) FILTER (
            WHERE observed_chv_catchment_org_unit_uid IS NOT NULL
        )::integer AS direct_catchment_count,
        min(observed_assignment_district_code)
            AS direct_observed_assignment_district_code,
        min(observed_assignment_district_name)
            AS direct_observed_assignment_district_name,
        min(assignment_district_org_unit_uid)
            AS direct_assignment_district_org_unit_uid,
        min(assignment_governorate_org_unit_uid)
            AS direct_assignment_governorate_org_unit_uid,
        min(assignment_governorate_code)
            AS direct_assignment_governorate_code,
        min(assignment_governorate_name)
            AS direct_assignment_governorate_name,
        count(DISTINCT observed_assignment_district_code) FILTER (
            WHERE observed_assignment_district_code IS NOT NULL
        )::integer AS direct_assignment_district_count,
        min(observed_chv_admin_district_code)
            AS direct_observed_chv_admin_district_code,
        min(observed_chv_admin_district_name)
            AS direct_observed_chv_admin_district_name,
        count(DISTINCT observed_chv_admin_district_code) FILTER (
            WHERE observed_chv_admin_district_code IS NOT NULL
        )::integer AS direct_observed_chv_admin_district_count,
        min(tfc_authority_input_key) AS direct_tfc_authority_input_key,
        min(tfc_responsibility_status) AS direct_tfc_responsibility_status,
        min(tfc_responsibility_quality_status)
            AS direct_tfc_responsibility_quality_status,
        min(tfc_team_uid) AS direct_tfc_team_uid,
        min(tfc_team_code) AS direct_tfc_team_code,
        min(tfc_team_name) AS direct_tfc_team_name,
        min(tfc_app_user_first_names) AS direct_tfc_app_user_first_names,
        count(DISTINCT tfc_team_uid) FILTER (
            WHERE tfc_team_uid IS NOT NULL
        )::integer AS direct_tfc_team_count,
        min(tfc_target_chv_org_unit_uid)
            AS direct_tfc_target_chv_org_unit_uid,
        min(tfc_target_chv_org_unit_code)
            AS direct_tfc_target_chv_org_unit_code,
        min(tfc_target_chv_org_unit_name)
            AS direct_tfc_target_chv_org_unit_name,
        min(tfc_target_parent_district_code)
            AS direct_tfc_target_parent_district_code,
        min(tfc_target_parent_district_name)
            AS direct_tfc_target_parent_district_name,
        sum(tfc_responsibility_rows)::integer
            AS direct_tfc_responsibility_rows,
        max(tfc_responsibility_team_count)::integer
            AS direct_tfc_responsibility_team_count,
        sum(source_work_item_count)::integer
            AS direct_source_work_item_count,
        sum(source_submission_count)::integer
            AS direct_source_submission_count,
        sum(metric_value_work_item_count)::integer
            AS direct_metric_value_work_item_count,
        sum(unresolved_work_item_count)::integer
            AS direct_unresolved_work_item_count,
        sum(warning_work_item_count)::integer
            AS direct_warning_work_item_count,
        sum(metric_date_after_build_date_count)::integer
            AS direct_metric_date_after_build_date_count,
        sum(metric_date_entry_start_diff_gt_31_day_count)::integer
            AS direct_metric_date_entry_start_diff_gt_31_day_count,
        sum(metric_date_before_entry_start_count)::integer
            AS direct_metric_date_before_entry_start_count,
        sum(metric_date_after_entry_start_count)::integer
            AS direct_metric_date_after_entry_start_count,
        sum(awareness_event_count)::integer
            AS direct_awareness_event_count,
        sum(awareness_submission_count)::integer
            AS direct_awareness_submission_count,
        sum(awareness_session_count)::integer
            AS direct_awareness_session_count,
        sum(awareness_lsm_session_count)::integer
            AS direct_awareness_lsm_session_count,
        sum(awareness_itns_usage_session_count)::integer
            AS direct_awareness_itns_usage_session_count,
        sum(awareness_malaria_transmission_session_count)::integer
            AS direct_awareness_malaria_transmission_session_count,
        COALESCE(sum(awareness_beneficiaries_total), 0)::numeric
            AS direct_awareness_beneficiaries_total,
        COALESCE(sum(awareness_beneficiaries_lsm), 0)::numeric
            AS direct_awareness_beneficiaries_lsm,
        COALESCE(sum(awareness_beneficiaries_itns_usage), 0)::numeric
            AS direct_awareness_beneficiaries_itns_usage,
        COALESCE(sum(awareness_beneficiaries_malaria_transmission), 0)::numeric
            AS direct_awareness_beneficiaries_malaria_transmission,
        sum(case_event_count)::integer AS direct_case_event_count,
        sum(case_submission_count)::integer AS direct_case_submission_count,
        sum(case_row_count)::integer AS direct_case_row_count,
        sum(case_tested_count)::integer AS direct_case_tested_count,
        sum(case_not_tested_count)::integer AS direct_case_not_tested_count,
        sum(case_test_negative_count)::integer
            AS direct_case_test_negative_count,
        sum(case_positive_count)::integer AS direct_case_positive_count,
        sum(case_positive_pf_count)::integer AS direct_case_positive_pf_count,
        sum(case_positive_pv_count)::integer AS direct_case_positive_pv_count,
        sum(case_positive_mixed_count)::integer
            AS direct_case_positive_mixed_count,
        sum(case_simple_count)::integer AS direct_case_simple_count,
        sum(case_severe_count)::integer AS direct_case_severe_count,
        sum(case_detection_active_count)::integer
            AS direct_case_detection_active_count,
        sum(case_detection_reactive_count)::integer
            AS direct_case_detection_reactive_count,
        sum(case_managed_treatment_count)::integer
            AS direct_case_managed_treatment_count,
        sum(case_referral_count)::integer AS direct_case_referral_count,
        sum(case_referral_with_first_dose_count)::integer
            AS direct_case_referral_with_first_dose_count,
        sum(case_medicine_given_count)::integer
            AS direct_case_medicine_given_count,
        sum(case_treatment_stockout_count)::integer
            AS direct_case_treatment_stockout_count,
        COALESCE(sum(case_prescribed_quantity), 0)::numeric
            AS direct_case_prescribed_quantity,
        sum(case_pregnant_count)::integer AS direct_case_pregnant_count,
        sum(case_female_count)::integer AS direct_case_female_count,
        sum(case_male_count)::integer AS direct_case_male_count,
        sum(case_age_valid_count)::integer AS direct_case_age_valid_count,
        sum(case_age_quality_issue_count)::integer
            AS direct_case_age_quality_issue_count,
        sum(case_under_5_count)::integer AS direct_case_under_5_count,
        sum(case_age_lt_1_count)::integer AS direct_case_age_lt_1_count,
        sum(case_age_1_4_count)::integer AS direct_case_age_1_4_count,
        sum(case_age_5_14_count)::integer AS direct_case_age_5_14_count,
        sum(case_age_15_49_count)::integer AS direct_case_age_15_49_count,
        sum(case_age_50_plus_count)::integer
            AS direct_case_age_50_plus_count,
        CASE
            WHEN sum(unresolved_work_item_count) > 0 THEN 'unresolved'
            WHEN sum(warning_work_item_count) > 0 THEN 'valid_with_warning'
            ELSE 'valid'
        END AS direct_rollup_status,
        CASE
            WHEN sum(unresolved_work_item_count) > 0
                THEN 'rollup_contains_unresolved_items'
            WHEN sum(warning_work_item_count) > 0
                THEN 'rollup_contains_warning_items'
            ELSE 'valid'
        END AS direct_rollup_quality_status,
        min(min_metric_date) AS direct_min_metric_date,
        max(max_metric_date) AS direct_max_metric_date,
        min(min_submission_created_date)
            AS direct_min_submission_created_date,
        max(max_submission_created_date)
            AS direct_max_submission_created_date,
        min(min_submission_last_modified_date)
            AS direct_min_submission_last_modified_date,
        max(max_submission_last_modified_date)
            AS direct_max_submission_last_modified_date
    FROM direct_prepared
    WHERE chv_join_key IS NOT NULL
    GROUP BY report_month_start_date, chv_join_key
),
tfc_prepared AS (
    SELECT
        CASE
            WHEN target_chv_team_uid IS NOT NULL
                THEN 'team:' || target_chv_team_uid
            WHEN target_chv_code_norm IS NOT NULL
                THEN 'code:' || target_chv_code_norm
            WHEN target_chv_org_unit_uid IS NOT NULL
                THEN 'target_org:' || target_chv_org_unit_uid
        END AS chv_join_key,
        *
    FROM iccm_work.iccm_tfc_monthly_support_metric_period
    WHERE period_start_date IS NOT NULL
),
tfc_month AS (
    SELECT
        period_start_date AS tfc_period_start_date,
        (period_start_date + INTERVAL '1 month - 1 day')::date
            AS tfc_period_end_date,
        chv_join_key AS tfc_chv_join_key,
        min(tfc_authority_input_key) AS tfc_authority_input_key,
        min(tfc_authority_status) AS tfc_authority_status,
        min(tfc_bridge_quality_status) AS tfc_bridge_quality_status,
        min(tfc_team_uid) AS tfc_team_uid,
        min(tfc_team_code) AS tfc_team_code,
        min(tfc_team_name) AS tfc_team_name,
        min(tfc_app_user_first_names) AS tfc_app_user_first_names,
        count(DISTINCT tfc_team_uid) FILTER (
            WHERE tfc_team_uid IS NOT NULL
        )::integer AS tfc_team_count,
        min(target_chv_org_unit_uid) AS tfc_target_chv_org_unit_uid,
        min(target_chv_org_unit_code) AS tfc_target_chv_org_unit_code,
        min(target_chv_org_unit_name) AS tfc_target_chv_org_unit_name,
        min(target_chv_code_norm) AS tfc_target_chv_code_norm,
        min(target_chv_team_uid) AS tfc_target_chv_team_uid,
        min(target_chv_team_code) AS tfc_target_chv_team_code,
        min(target_chv_team_name) AS tfc_target_chv_team_name,
        count(DISTINCT target_chv_team_uid) FILTER (
            WHERE target_chv_team_uid IS NOT NULL
        )::integer AS tfc_target_chv_team_count,
        count(DISTINCT target_chv_code_norm) FILTER (
            WHERE target_chv_code_norm IS NOT NULL
        )::integer AS tfc_target_chv_code_count,
        min(target_chv_admin_district_code)
            AS tfc_target_chv_admin_district_code,
        min(target_chv_admin_district_name)
            AS tfc_target_chv_admin_district_name,
        min(target_chv_admin_status) AS tfc_target_chv_admin_status,
        min(target_chv_admin_quality_status)
            AS tfc_target_chv_admin_quality_status,
        min(target_chv_admin_identity_evidence_status)
            AS tfc_target_chv_admin_identity_evidence_status,
        min(target_parent_district_org_unit_uid)
            AS tfc_target_parent_district_org_unit_uid,
        min(target_parent_district_org_unit_code)
            AS tfc_target_parent_district_org_unit_code,
        min(target_parent_district_org_unit_name)
            AS tfc_target_parent_district_org_unit_name,
        count(DISTINCT target_parent_district_org_unit_code) FILTER (
            WHERE target_parent_district_org_unit_code IS NOT NULL
        )::integer AS tfc_target_parent_district_count,
        min(target_governorate_org_unit_uid)
            AS tfc_target_governorate_org_unit_uid,
        min(target_governorate_code) AS tfc_target_governorate_code,
        min(target_governorate_name) AS tfc_target_governorate_name,
        sum(source_work_item_count)::integer
            AS tfc_source_work_item_count,
        sum(source_submission_count)::integer
            AS tfc_source_submission_count,
        sum(metric_value_work_item_count)::integer
            AS tfc_metric_value_work_item_count,
        sum(unresolved_work_item_count)::integer
            AS tfc_unresolved_work_item_count,
        sum(warning_work_item_count)::integer
            AS tfc_warning_work_item_count,
        sum(report_month_after_current_month_count)::integer
            AS tfc_report_month_after_current_month_count,
        COALESCE(sum(tfc_reported_probable_cases), 0)::numeric
            AS tfc_reported_probable_cases,
        COALESCE(sum(tfc_reported_mrdt_tested_cases), 0)::numeric
            AS tfc_reported_mrdt_tested_cases,
        COALESCE(sum(tfc_reported_pf_cases), 0)::numeric
            AS tfc_reported_pf_cases,
        COALESCE(sum(tfc_reported_pv_cases), 0)::numeric
            AS tfc_reported_pv_cases,
        COALESCE(sum(tfc_reported_mixed_cases), 0)::numeric
            AS tfc_reported_mixed_cases,
        COALESCE(sum(tfc_reported_confirmed_positive_cases), 0)::numeric
            AS tfc_reported_confirmed_positive_cases,
        COALESCE(sum(tfc_reported_simple_malaria_cases), 0)::numeric
            AS tfc_reported_simple_malaria_cases,
        COALESCE(sum(tfc_reported_severe_malaria_cases), 0)::numeric
            AS tfc_reported_severe_malaria_cases,
        COALESCE(sum(tfc_reported_treated_cases), 0)::numeric
            AS tfc_reported_treated_cases,
        COALESCE(sum(tfc_reported_referred_cases), 0)::numeric
            AS tfc_reported_referred_cases,
        COALESCE(sum(tfc_reported_mrdt_opening), 0)::numeric
            AS tfc_reported_mrdt_opening,
        COALESCE(sum(tfc_reported_mrdt_received), 0)::numeric
            AS tfc_reported_mrdt_received,
        COALESCE(sum(tfc_reported_mrdt_consumed), 0)::numeric
            AS tfc_reported_mrdt_consumed,
        COALESCE(sum(tfc_reported_mrdt_discarded), 0)::numeric
            AS tfc_reported_mrdt_discarded,
        COALESCE(sum(tfc_reported_mrdt_redistributed), 0)::numeric
            AS tfc_reported_mrdt_redistributed,
        COALESCE(sum(tfc_reported_mrdt_closing), 0)::numeric
            AS tfc_reported_mrdt_closing,
        sum(tfc_reported_mrdt_stockout_reports)::integer
            AS tfc_reported_mrdt_stockout_reports,
        bool_or(tfc_reported_mrdt_stockout_any)
            AS tfc_reported_mrdt_stockout_any,
        COALESCE(sum(tfc_reported_act_opening), 0)::numeric
            AS tfc_reported_act_opening,
        COALESCE(sum(tfc_reported_act_received), 0)::numeric
            AS tfc_reported_act_received,
        COALESCE(sum(tfc_reported_act_consumed), 0)::numeric
            AS tfc_reported_act_consumed,
        COALESCE(sum(tfc_reported_act_discarded), 0)::numeric
            AS tfc_reported_act_discarded,
        COALESCE(sum(tfc_reported_act_redistributed), 0)::numeric
            AS tfc_reported_act_redistributed,
        COALESCE(sum(tfc_reported_act_closing), 0)::numeric
            AS tfc_reported_act_closing,
        sum(tfc_reported_act_stockout_reports)::integer
            AS tfc_reported_act_stockout_reports,
        bool_or(tfc_reported_act_stockout_any)
            AS tfc_reported_act_stockout_any,
        COALESCE(sum(tfc_reported_lsm_education_sessions), 0)::numeric
            AS tfc_reported_lsm_education_sessions,
        COALESCE(sum(tfc_reported_lsm_education_beneficiaries), 0)::numeric
            AS tfc_reported_lsm_education_beneficiaries,
        COALESCE(sum(tfc_reported_itns_usage_education_sessions), 0)::numeric
            AS tfc_reported_itns_usage_education_sessions,
        COALESCE(sum(tfc_reported_itns_usage_education_beneficiaries), 0)::numeric
            AS tfc_reported_itns_usage_education_beneficiaries,
        COALESCE(sum(tfc_reported_malaria_transmission_education_sessions), 0)::numeric
            AS tfc_reported_malaria_transmission_education_sessions,
        COALESCE(sum(tfc_reported_malaria_transmission_education_beneficiaries), 0)::numeric
            AS tfc_reported_malaria_transmission_education_beneficiaries,
        COALESCE(sum(
            COALESCE(tfc_reported_lsm_education_sessions, 0)
            + COALESCE(tfc_reported_itns_usage_education_sessions, 0)
            + COALESCE(tfc_reported_malaria_transmission_education_sessions, 0)
        ), 0)::numeric AS tfc_reported_education_sessions_total,
        COALESCE(sum(
            COALESCE(tfc_reported_lsm_education_beneficiaries, 0)
            + COALESCE(tfc_reported_itns_usage_education_beneficiaries, 0)
            + COALESCE(tfc_reported_malaria_transmission_education_beneficiaries, 0)
        ), 0)::numeric AS tfc_reported_education_beneficiaries_total,
        CASE
            WHEN sum(unresolved_work_item_count) > 0 THEN 'unresolved'
            WHEN sum(warning_work_item_count) > 0 THEN 'valid_with_warning'
            ELSE 'valid'
        END AS tfc_rollup_status,
        CASE
            WHEN sum(unresolved_work_item_count) > 0
                THEN 'rollup_contains_unresolved_items'
            WHEN sum(warning_work_item_count) > 0
                THEN 'rollup_contains_warning_items'
            ELSE 'valid'
        END AS tfc_rollup_quality_status,
        min(min_report_month) AS tfc_min_report_month,
        max(max_report_month) AS tfc_max_report_month,
        min(min_submission_created_date) AS tfc_min_submission_created_date,
        max(max_submission_created_date) AS tfc_max_submission_created_date,
        min(min_submission_last_modified_date)
            AS tfc_min_submission_last_modified_date,
        max(max_submission_last_modified_date)
            AS tfc_max_submission_last_modified_date
    FROM tfc_prepared
    WHERE chv_join_key IS NOT NULL
    GROUP BY period_start_date, chv_join_key
),
joined AS (
    SELECT
        COALESCE(d.direct_period_start_date, t.tfc_period_start_date)
            AS period_start_date,
        COALESCE(d.direct_period_end_date, t.tfc_period_end_date)
            AS period_end_date,
        COALESCE(d.direct_chv_join_key, t.tfc_chv_join_key)
            AS comparison_chv_join_key,
        d.direct_chv_join_key IS NOT NULL AS direct_source_present,
        t.tfc_chv_join_key IS NOT NULL AS tfc_source_present,
        CASE
            WHEN d.direct_chv_join_key IS NOT NULL
             AND t.tfc_chv_join_key IS NOT NULL
                THEN 'both_sources'
            WHEN d.direct_chv_join_key IS NOT NULL THEN 'direct_chv_only'
            ELSE 'tfc_monthly_only'
        END AS source_presence_status,
        d.*,
        t.*
    FROM direct_month d
    FULL JOIN tfc_month t
        ON t.tfc_chv_join_key = d.direct_chv_join_key
       AND t.tfc_period_start_date = d.direct_period_start_date
),
compared AS (
    SELECT
        'month'::text AS period_type,
        period_start_date,
        period_end_date,
        comparison_chv_join_key,
        md5(
            concat_ws(
                '|',
                'iccm_chv_tfc_monthly_service_comparison',
                COALESCE(period_start_date::text, '__NULL__'),
                COALESCE(comparison_chv_join_key, '__NULL__')
            )
        ) AS comparison_key,
        source_presence_status,
        direct_source_present,
        tfc_source_present,
        COALESCE(
            direct_observed_chv_team_uid,
            tfc_target_chv_team_uid
        ) AS comparison_chv_team_uid,
        COALESCE(
            direct_observed_chv_team_code,
            tfc_target_chv_team_code
        ) AS comparison_chv_team_code,
        COALESCE(
            direct_observed_chv_code_norm,
            tfc_target_chv_code_norm
        ) AS comparison_chv_code_norm,
        COALESCE(
            direct_observed_chv_team_name,
            tfc_target_chv_team_name
        ) AS comparison_chv_name,
        COALESCE(
            direct_observed_chv_app_user_first_names,
            tfc_target_chv_team_name
        ) AS comparison_chv_user_or_team_name,
        COALESCE(tfc_team_uid, direct_tfc_team_uid)
            AS comparison_tfc_team_uid,
        COALESCE(tfc_team_code, direct_tfc_team_code)
            AS comparison_tfc_team_code,
        COALESCE(tfc_team_name, direct_tfc_team_name)
            AS comparison_tfc_team_name,
        COALESCE(
            tfc_target_parent_district_org_unit_code,
            direct_tfc_target_parent_district_code,
            direct_observed_assignment_district_code,
            direct_observed_chv_admin_district_code
        ) AS comparison_district_code,
        COALESCE(
            tfc_target_parent_district_org_unit_name,
            direct_tfc_target_parent_district_name,
            direct_observed_assignment_district_name,
            direct_observed_chv_admin_district_name
        ) AS comparison_district_name,
        COALESCE(
            tfc_target_governorate_code,
            direct_assignment_governorate_code
        ) AS comparison_governorate_code,
        COALESCE(
            tfc_target_governorate_name,
            direct_assignment_governorate_name
        ) AS comparison_governorate_name,
        direct_observed_chv_team_uid,
        direct_observed_chv_team_code,
        direct_observed_chv_code_norm,
        direct_observed_chv_team_name,
        direct_observed_chv_app_user_first_names,
        direct_observed_chv_team_count,
        direct_observed_chv_code_count,
        direct_assignment_uid,
        direct_observed_chv_catchment_org_unit_uid,
        direct_observed_chv_catchment_org_unit_code,
        direct_observed_chv_catchment_org_unit_name,
        direct_assignment_count,
        direct_catchment_count,
        direct_observed_assignment_district_code,
        direct_observed_assignment_district_name,
        direct_assignment_district_org_unit_uid,
        direct_assignment_governorate_org_unit_uid,
        direct_assignment_governorate_code,
        direct_assignment_governorate_name,
        direct_assignment_district_count,
        direct_observed_chv_admin_district_code,
        direct_observed_chv_admin_district_name,
        direct_observed_chv_admin_district_count,
        direct_tfc_authority_input_key,
        direct_tfc_responsibility_status,
        direct_tfc_responsibility_quality_status,
        direct_tfc_team_uid,
        direct_tfc_team_code,
        direct_tfc_team_name,
        direct_tfc_app_user_first_names,
        direct_tfc_team_count,
        direct_tfc_target_chv_org_unit_uid,
        direct_tfc_target_chv_org_unit_code,
        direct_tfc_target_chv_org_unit_name,
        direct_tfc_target_parent_district_code,
        direct_tfc_target_parent_district_name,
        direct_tfc_responsibility_rows,
        direct_tfc_responsibility_team_count,
        direct_source_work_item_count,
        direct_source_submission_count,
        direct_metric_value_work_item_count,
        direct_unresolved_work_item_count,
        direct_warning_work_item_count,
        direct_metric_date_after_build_date_count,
        direct_metric_date_entry_start_diff_gt_31_day_count,
        direct_metric_date_before_entry_start_count,
        direct_metric_date_after_entry_start_count,
        direct_awareness_event_count,
        direct_awareness_submission_count,
        direct_awareness_session_count,
        direct_awareness_lsm_session_count,
        direct_awareness_itns_usage_session_count,
        direct_awareness_malaria_transmission_session_count,
        direct_awareness_beneficiaries_total,
        direct_awareness_beneficiaries_lsm,
        direct_awareness_beneficiaries_itns_usage,
        direct_awareness_beneficiaries_malaria_transmission,
        direct_case_event_count,
        direct_case_submission_count,
        direct_case_row_count,
        direct_case_tested_count,
        direct_case_not_tested_count,
        direct_case_test_negative_count,
        direct_case_positive_count,
        direct_case_positive_pf_count,
        direct_case_positive_pv_count,
        direct_case_positive_mixed_count,
        direct_case_simple_count,
        direct_case_severe_count,
        direct_case_detection_active_count,
        direct_case_detection_reactive_count,
        direct_case_managed_treatment_count,
        direct_case_referral_count,
        direct_case_referral_with_first_dose_count,
        direct_case_medicine_given_count,
        direct_case_treatment_stockout_count,
        direct_case_prescribed_quantity,
        direct_case_pregnant_count,
        direct_case_female_count,
        direct_case_male_count,
        direct_case_age_valid_count,
        direct_case_age_quality_issue_count,
        direct_case_under_5_count,
        direct_case_age_lt_1_count,
        direct_case_age_1_4_count,
        direct_case_age_5_14_count,
        direct_case_age_15_49_count,
        direct_case_age_50_plus_count,
        direct_rollup_status,
        direct_rollup_quality_status,
        direct_min_metric_date,
        direct_max_metric_date,
        direct_min_submission_created_date,
        direct_max_submission_created_date,
        direct_min_submission_last_modified_date,
        direct_max_submission_last_modified_date,
        tfc_authority_input_key,
        tfc_authority_status,
        tfc_bridge_quality_status,
        tfc_team_uid,
        tfc_team_code,
        tfc_team_name,
        tfc_app_user_first_names,
        tfc_team_count,
        tfc_target_chv_org_unit_uid,
        tfc_target_chv_org_unit_code,
        tfc_target_chv_org_unit_name,
        tfc_target_chv_code_norm,
        tfc_target_chv_team_uid,
        tfc_target_chv_team_code,
        tfc_target_chv_team_name,
        tfc_target_chv_team_count,
        tfc_target_chv_code_count,
        tfc_target_chv_admin_district_code,
        tfc_target_chv_admin_district_name,
        tfc_target_chv_admin_status,
        tfc_target_chv_admin_quality_status,
        tfc_target_chv_admin_identity_evidence_status,
        tfc_target_parent_district_org_unit_uid,
        tfc_target_parent_district_org_unit_code,
        tfc_target_parent_district_org_unit_name,
        tfc_target_parent_district_count,
        tfc_target_governorate_org_unit_uid,
        tfc_target_governorate_code,
        tfc_target_governorate_name,
        tfc_source_work_item_count,
        tfc_source_submission_count,
        tfc_metric_value_work_item_count,
        tfc_unresolved_work_item_count,
        tfc_warning_work_item_count,
        tfc_report_month_after_current_month_count,
        tfc_reported_probable_cases,
        tfc_reported_mrdt_tested_cases,
        tfc_reported_pf_cases,
        tfc_reported_pv_cases,
        tfc_reported_mixed_cases,
        tfc_reported_confirmed_positive_cases,
        tfc_reported_simple_malaria_cases,
        tfc_reported_severe_malaria_cases,
        tfc_reported_treated_cases,
        tfc_reported_referred_cases,
        tfc_reported_mrdt_opening,
        tfc_reported_mrdt_received,
        tfc_reported_mrdt_consumed,
        tfc_reported_mrdt_discarded,
        tfc_reported_mrdt_redistributed,
        tfc_reported_mrdt_closing,
        tfc_reported_mrdt_stockout_reports,
        tfc_reported_mrdt_stockout_any,
        tfc_reported_act_opening,
        tfc_reported_act_received,
        tfc_reported_act_consumed,
        tfc_reported_act_discarded,
        tfc_reported_act_redistributed,
        tfc_reported_act_closing,
        tfc_reported_act_stockout_reports,
        tfc_reported_act_stockout_any,
        tfc_reported_lsm_education_sessions,
        tfc_reported_lsm_education_beneficiaries,
        tfc_reported_itns_usage_education_sessions,
        tfc_reported_itns_usage_education_beneficiaries,
        tfc_reported_malaria_transmission_education_sessions,
        tfc_reported_malaria_transmission_education_beneficiaries,
        tfc_reported_education_sessions_total,
        tfc_reported_education_beneficiaries_total,
        tfc_rollup_status,
        tfc_rollup_quality_status,
        tfc_min_report_month,
        tfc_max_report_month,
        tfc_min_submission_created_date,
        tfc_max_submission_created_date,
        tfc_min_submission_last_modified_date,
        tfc_max_submission_last_modified_date,
        CASE
            WHEN source_presence_status = 'both_sources'
                THEN direct_case_row_count - tfc_reported_probable_cases
        END AS delta_case_rows_vs_tfc_probable_cases,
        CASE
            WHEN source_presence_status = 'both_sources'
                THEN direct_case_tested_count - tfc_reported_mrdt_tested_cases
        END AS delta_tested_cases,
        CASE
            WHEN source_presence_status = 'both_sources'
                THEN direct_case_positive_count
                   - tfc_reported_confirmed_positive_cases
        END AS delta_confirmed_positive_cases,
        CASE
            WHEN source_presence_status = 'both_sources'
                THEN direct_case_positive_pf_count - tfc_reported_pf_cases
        END AS delta_pf_cases,
        CASE
            WHEN source_presence_status = 'both_sources'
                THEN direct_case_positive_pv_count - tfc_reported_pv_cases
        END AS delta_pv_cases,
        CASE
            WHEN source_presence_status = 'both_sources'
                THEN direct_case_positive_mixed_count - tfc_reported_mixed_cases
        END AS delta_mixed_cases,
        CASE
            WHEN source_presence_status = 'both_sources'
                THEN direct_case_simple_count - tfc_reported_simple_malaria_cases
        END AS delta_simple_malaria_cases,
        CASE
            WHEN source_presence_status = 'both_sources'
                THEN direct_case_severe_count - tfc_reported_severe_malaria_cases
        END AS delta_severe_malaria_cases,
        CASE
            WHEN source_presence_status = 'both_sources'
                THEN direct_case_managed_treatment_count
                   - tfc_reported_treated_cases
        END AS delta_treated_cases,
        CASE
            WHEN source_presence_status = 'both_sources'
                THEN direct_case_referral_count - tfc_reported_referred_cases
        END AS delta_referred_cases,
        CASE
            WHEN source_presence_status = 'both_sources'
                THEN direct_awareness_session_count
                   - tfc_reported_education_sessions_total
        END AS delta_awareness_vs_tfc_education_sessions,
        CASE
            WHEN source_presence_status = 'both_sources'
                THEN direct_awareness_beneficiaries_total
                   - tfc_reported_education_beneficiaries_total
        END AS delta_awareness_vs_tfc_education_beneficiaries
    FROM joined
),
statused AS (
    SELECT
        c.*,
        (
            CASE
                WHEN COALESCE(delta_case_rows_vs_tfc_probable_cases, 0) <> 0
                    THEN 1 ELSE 0
            END
            + CASE WHEN COALESCE(delta_tested_cases, 0) <> 0 THEN 1 ELSE 0 END
            + CASE
                WHEN COALESCE(delta_confirmed_positive_cases, 0) <> 0
                    THEN 1 ELSE 0
            END
            + CASE WHEN COALESCE(delta_pf_cases, 0) <> 0 THEN 1 ELSE 0 END
            + CASE WHEN COALESCE(delta_pv_cases, 0) <> 0 THEN 1 ELSE 0 END
            + CASE WHEN COALESCE(delta_mixed_cases, 0) <> 0 THEN 1 ELSE 0 END
            + CASE
                WHEN COALESCE(delta_simple_malaria_cases, 0) <> 0
                    THEN 1 ELSE 0
            END
            + CASE
                WHEN COALESCE(delta_severe_malaria_cases, 0) <> 0
                    THEN 1 ELSE 0
            END
            + CASE WHEN COALESCE(delta_treated_cases, 0) <> 0 THEN 1 ELSE 0 END
            + CASE WHEN COALESCE(delta_referred_cases, 0) <> 0 THEN 1 ELSE 0 END
            + CASE
                WHEN COALESCE(delta_awareness_vs_tfc_education_sessions, 0)
                     <> 0
                    THEN 1 ELSE 0
            END
            + CASE
                WHEN COALESCE(delta_awareness_vs_tfc_education_beneficiaries, 0)
                     <> 0
                    THEN 1 ELSE 0
            END
        )::integer AS comparable_metric_difference_count,
        (
            COALESCE(direct_warning_work_item_count, 0) > 0
            OR COALESCE(tfc_warning_work_item_count, 0) > 0
            OR COALESCE(direct_assignment_count, 0) > 1
            OR COALESCE(direct_catchment_count, 0) > 1
            OR COALESCE(direct_assignment_district_count, 0) > 1
            OR COALESCE(direct_tfc_team_count, 0) > 1
            OR COALESCE(tfc_team_count, 0) > 1
            OR COALESCE(tfc_target_parent_district_count, 0) > 1
        ) AS has_source_warning_context,
        (
            COALESCE(direct_unresolved_work_item_count, 0) > 0
            OR COALESCE(tfc_unresolved_work_item_count, 0) > 0
        ) AS has_source_unresolved_context
    FROM compared c
)
SELECT
    comparison_key,
    period_type,
    period_start_date,
    period_end_date,
    comparison_chv_join_key,
    comparison_chv_team_uid,
    comparison_chv_team_code,
    comparison_chv_code_norm,
    comparison_chv_name,
    comparison_chv_user_or_team_name,
    comparison_tfc_team_uid,
    comparison_tfc_team_code,
    comparison_tfc_team_name,
    comparison_district_code,
    comparison_district_name,
    comparison_governorate_code,
    comparison_governorate_name,
    source_presence_status,
    direct_source_present,
    tfc_source_present,
    CASE
        WHEN source_presence_status <> 'both_sources'
            THEN source_presence_status
        WHEN has_source_unresolved_context
            THEN 'both_sources_with_unresolved_items'
        WHEN comparable_metric_difference_count > 0
            THEN 'both_sources_with_reported_value_difference'
        WHEN has_source_warning_context
            THEN 'both_sources_with_source_warning'
        ELSE 'both_sources_reported_values_equal'
    END AS comparison_status,
    CASE
        WHEN source_presence_status <> 'both_sources'
            THEN 'source_presence_gap'
        WHEN has_source_unresolved_context
            THEN 'source_rollup_contains_unresolved_items'
        WHEN comparable_metric_difference_count > 0
            THEN 'reported_values_differ_between_sources'
        WHEN has_source_warning_context
            THEN 'source_rollup_or_context_warning'
        ELSE 'reported_values_equal'
    END AS comparison_quality_status,
    comparable_metric_difference_count,
    comparable_metric_difference_count > 0
        AS has_comparable_metric_difference,
    has_source_warning_context,
    has_source_unresolved_context,
    direct_observed_chv_team_uid,
    direct_observed_chv_team_code,
    direct_observed_chv_code_norm,
    direct_observed_chv_team_name,
    direct_observed_chv_app_user_first_names,
    direct_observed_chv_team_count,
    direct_observed_chv_code_count,
    direct_assignment_uid,
    direct_observed_chv_catchment_org_unit_uid,
    direct_observed_chv_catchment_org_unit_code,
    direct_observed_chv_catchment_org_unit_name,
    direct_assignment_count,
    direct_catchment_count,
    direct_observed_assignment_district_code,
    direct_observed_assignment_district_name,
    direct_assignment_district_org_unit_uid,
    direct_assignment_governorate_org_unit_uid,
    direct_assignment_governorate_code,
    direct_assignment_governorate_name,
    direct_assignment_district_count,
    direct_observed_chv_admin_district_code,
    direct_observed_chv_admin_district_name,
    direct_observed_chv_admin_district_count,
    direct_tfc_authority_input_key,
    direct_tfc_responsibility_status,
    direct_tfc_responsibility_quality_status,
    direct_tfc_team_uid,
    direct_tfc_team_code,
    direct_tfc_team_name,
    direct_tfc_app_user_first_names,
    direct_tfc_team_count,
    direct_tfc_target_chv_org_unit_uid,
    direct_tfc_target_chv_org_unit_code,
    direct_tfc_target_chv_org_unit_name,
    direct_tfc_target_parent_district_code,
    direct_tfc_target_parent_district_name,
    direct_tfc_responsibility_rows,
    direct_tfc_responsibility_team_count,
    direct_source_work_item_count,
    direct_source_submission_count,
    direct_metric_value_work_item_count,
    direct_unresolved_work_item_count,
    direct_warning_work_item_count,
    direct_metric_date_after_build_date_count,
    direct_metric_date_entry_start_diff_gt_31_day_count,
    direct_metric_date_before_entry_start_count,
    direct_metric_date_after_entry_start_count,
    direct_awareness_event_count,
    direct_awareness_submission_count,
    direct_awareness_session_count,
    direct_awareness_lsm_session_count,
    direct_awareness_itns_usage_session_count,
    direct_awareness_malaria_transmission_session_count,
    direct_awareness_beneficiaries_total,
    direct_awareness_beneficiaries_lsm,
    direct_awareness_beneficiaries_itns_usage,
    direct_awareness_beneficiaries_malaria_transmission,
    direct_case_event_count,
    direct_case_submission_count,
    direct_case_row_count,
    direct_case_tested_count,
    direct_case_not_tested_count,
    direct_case_test_negative_count,
    direct_case_positive_count,
    direct_case_positive_pf_count,
    direct_case_positive_pv_count,
    direct_case_positive_mixed_count,
    direct_case_simple_count,
    direct_case_severe_count,
    direct_case_detection_active_count,
    direct_case_detection_reactive_count,
    direct_case_managed_treatment_count,
    direct_case_referral_count,
    direct_case_referral_with_first_dose_count,
    direct_case_medicine_given_count,
    direct_case_treatment_stockout_count,
    direct_case_prescribed_quantity,
    direct_case_pregnant_count,
    direct_case_female_count,
    direct_case_male_count,
    direct_case_age_valid_count,
    direct_case_age_quality_issue_count,
    direct_case_under_5_count,
    direct_case_age_lt_1_count,
    direct_case_age_1_4_count,
    direct_case_age_5_14_count,
    direct_case_age_15_49_count,
    direct_case_age_50_plus_count,
    direct_rollup_status,
    direct_rollup_quality_status,
    direct_min_metric_date,
    direct_max_metric_date,
    direct_min_submission_created_date,
    direct_max_submission_created_date,
    direct_min_submission_last_modified_date,
    direct_max_submission_last_modified_date,
    tfc_authority_input_key,
    tfc_authority_status,
    tfc_bridge_quality_status,
    tfc_team_uid,
    tfc_team_code,
    tfc_team_name,
    tfc_app_user_first_names,
    tfc_team_count,
    tfc_target_chv_org_unit_uid,
    tfc_target_chv_org_unit_code,
    tfc_target_chv_org_unit_name,
    tfc_target_chv_code_norm,
    tfc_target_chv_team_uid,
    tfc_target_chv_team_code,
    tfc_target_chv_team_name,
    tfc_target_chv_team_count,
    tfc_target_chv_code_count,
    tfc_target_chv_admin_district_code,
    tfc_target_chv_admin_district_name,
    tfc_target_chv_admin_status,
    tfc_target_chv_admin_quality_status,
    tfc_target_chv_admin_identity_evidence_status,
    tfc_target_parent_district_org_unit_uid,
    tfc_target_parent_district_org_unit_code,
    tfc_target_parent_district_org_unit_name,
    tfc_target_parent_district_count,
    tfc_target_governorate_org_unit_uid,
    tfc_target_governorate_code,
    tfc_target_governorate_name,
    tfc_source_work_item_count,
    tfc_source_submission_count,
    tfc_metric_value_work_item_count,
    tfc_unresolved_work_item_count,
    tfc_warning_work_item_count,
    tfc_report_month_after_current_month_count,
    tfc_reported_probable_cases,
    tfc_reported_mrdt_tested_cases,
    tfc_reported_pf_cases,
    tfc_reported_pv_cases,
    tfc_reported_mixed_cases,
    tfc_reported_confirmed_positive_cases,
    tfc_reported_simple_malaria_cases,
    tfc_reported_severe_malaria_cases,
    tfc_reported_treated_cases,
    tfc_reported_referred_cases,
    tfc_reported_mrdt_opening,
    tfc_reported_mrdt_received,
    tfc_reported_mrdt_consumed,
    tfc_reported_mrdt_discarded,
    tfc_reported_mrdt_redistributed,
    tfc_reported_mrdt_closing,
    tfc_reported_mrdt_stockout_reports,
    tfc_reported_mrdt_stockout_any,
    tfc_reported_act_opening,
    tfc_reported_act_received,
    tfc_reported_act_consumed,
    tfc_reported_act_discarded,
    tfc_reported_act_redistributed,
    tfc_reported_act_closing,
    tfc_reported_act_stockout_reports,
    tfc_reported_act_stockout_any,
    tfc_reported_lsm_education_sessions,
    tfc_reported_lsm_education_beneficiaries,
    tfc_reported_itns_usage_education_sessions,
    tfc_reported_itns_usage_education_beneficiaries,
    tfc_reported_malaria_transmission_education_sessions,
    tfc_reported_malaria_transmission_education_beneficiaries,
    tfc_reported_education_sessions_total,
    tfc_reported_education_beneficiaries_total,
    tfc_rollup_status,
    tfc_rollup_quality_status,
    tfc_min_report_month,
    tfc_max_report_month,
    tfc_min_submission_created_date,
    tfc_max_submission_created_date,
    tfc_min_submission_last_modified_date,
    tfc_max_submission_last_modified_date,
    delta_case_rows_vs_tfc_probable_cases,
    delta_tested_cases,
    delta_confirmed_positive_cases,
    delta_pf_cases,
    delta_pv_cases,
    delta_mixed_cases,
    delta_simple_malaria_cases,
    delta_severe_malaria_cases,
    delta_treated_cases,
    delta_referred_cases,
    delta_awareness_vs_tfc_education_sessions,
    delta_awareness_vs_tfc_education_beneficiaries,
    cal.greg_year,
    cal.greg_month,
    cal.iso_year,
    cal.iso_week_no,
    cal.iso_week_start_date,
    cal.iso_week_end_date,
    now() AS built_at
FROM statused s
LEFT JOIN dims.dim_calendar cal
    ON cal.date_actual = s.period_start_date;

CREATE UNIQUE INDEX iccm_chv_tfc_monthly_service_comparison_key_idx
    ON iccm_work.iccm_chv_tfc_monthly_service_comparison (
        comparison_key
    );

CREATE UNIQUE INDEX iccm_chv_tfc_monthly_service_comparison_grain_idx
    ON iccm_work.iccm_chv_tfc_monthly_service_comparison (
        period_start_date,
        comparison_chv_join_key
    );

CREATE INDEX iccm_chv_tfc_monthly_service_comparison_status_idx
    ON iccm_work.iccm_chv_tfc_monthly_service_comparison (
        source_presence_status,
        comparison_status
    );

CREATE INDEX iccm_chv_tfc_monthly_service_comparison_chv_idx
    ON iccm_work.iccm_chv_tfc_monthly_service_comparison (
        comparison_chv_team_uid,
        period_start_date
    );

CREATE INDEX iccm_chv_tfc_monthly_service_comparison_tfc_idx
    ON iccm_work.iccm_chv_tfc_monthly_service_comparison (
        comparison_tfc_team_uid,
        period_start_date
    );

CREATE INDEX iccm_chv_tfc_monthly_service_comparison_district_idx
    ON iccm_work.iccm_chv_tfc_monthly_service_comparison (
        comparison_district_code,
        period_start_date
    );

COMMENT ON TABLE iccm_work.iccm_chv_tfc_monthly_service_comparison IS
    'Generated ICCM CHV/month source comparison candidate. It places direct CHV service monthly rollups beside TFC-reported monthly support values and exposes source presence, warning/unresolved context, and comparable metric deltas. It is QA/reconciliation only: not a single source of truth, reporting completeness/readiness, stock ledger/custody, denominator, or BI mart.';

ANALYZE iccm_work.iccm_chv_tfc_monthly_service_comparison;
