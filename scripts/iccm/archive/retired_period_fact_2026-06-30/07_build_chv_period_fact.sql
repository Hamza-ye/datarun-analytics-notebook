-- MARKED FOR REMOVAL.
--
-- Do not use or rebuild this table for current dashboard work. It is retained
-- temporarily as an old design artifact while current dashboards move to
-- iccm_work.chv_service_volume_month_fact and
-- iccm_work.chv_stock_pressure_month_fact.
--
-- Build the old ICCM/CHV period reporting mart.
--
-- This surface aggregates only from iccm_work.chv_submitted_work_fact.
-- It does not create missing expected periods or reporting obligation rows.
-- Stock pressure and latest known stock position belong in a separate derived
-- monthly surface.

CREATE SCHEMA IF NOT EXISTS iccm_work;

DROP TABLE IF EXISTS iccm_work.chv_period_fact;

CREATE TABLE iccm_work.chv_period_fact AS
WITH periodized AS (
    SELECT
        'day'::text AS period_type,
        f.business_date AS period_start_date,
        f.business_date AS period_end_date,
        f.*
    FROM iccm_work.chv_submitted_work_fact f
    WHERE f.business_date IS NOT NULL

    UNION ALL

    SELECT
        'month'::text AS period_type,
        date_trunc('month', f.business_date)::date AS period_start_date,
        (date_trunc('month', f.business_date)::date + INTERVAL '1 month - 1 day')::date AS period_end_date,
        f.*
    FROM iccm_work.chv_submitted_work_fact f
    WHERE f.business_date IS NOT NULL
),
aggregated AS (
    SELECT
        p.period_type,
        p.period_start_date,
        p.period_end_date,
        p.chv_team_uid,
        p.chv_team_code,
        p.chv_code_current,
        p.chv_team_name,
        p.chv_team_disabled,
        p.team_user_count,
        p.team_activated_user_count,
        p.team_many_users_flag,
        p.assigned_assignment_uid,
        p.assignment_scope_key,
        p.catchment_org_unit_uid,
        p.catchment_org_unit_code,
        p.catchment_org_unit_name,
        p.catchment_org_unit_level,
        p.catchment_parent_org_unit_uid,
        p.catchment_parent_org_unit_code,
        p.catchment_parent_org_unit_name,
        p.catchment_parent_org_unit_level,
        p.district_org_unit_uid,
        p.district_org_unit_code,
        p.district_org_unit_name,
        p.governorate_org_unit_uid,
        p.governorate_org_unit_code,
        p.governorate_org_unit_name,
        count(*)::integer AS submitted_event_count,
        count(DISTINCT p.submission_uid)::integer AS submission_count,
        count(DISTINCT p.event_id)::integer AS distinct_event_count,
        (count(DISTINCT p.submission_uid) > 0) AS active_reporting_flag,
        sum(p.root_event_count)::integer AS root_event_count,
        count(*) FILTER (WHERE p.work_type = 'awareness')::integer AS awareness_event_count,
        count(DISTINCT p.submission_uid) FILTER (WHERE p.work_type = 'awareness')::integer AS awareness_submission_count,
        COALESCE(sum(p.awareness_session_count), 0)::integer AS awareness_session_count,
        COALESCE(sum(p.awareness_session_count) FILTER (WHERE p.awareness_topic_code = 'lsm'), 0)::integer
            AS awareness_lsm_session_count,
        COALESCE(sum(p.awareness_session_count) FILTER (WHERE p.awareness_topic_code = 'itns_usage'), 0)::integer
            AS awareness_itns_usage_session_count,
        COALESCE(sum(p.awareness_session_count) FILTER (WHERE p.awareness_topic_code = 'malarial_transmission'), 0)::integer
            AS awareness_malaria_transmission_session_count,
        COALESCE(sum(p.awareness_beneficiaries_total), 0)::numeric AS awareness_beneficiaries_total,
        COALESCE(sum(p.awareness_beneficiaries_lsm), 0)::numeric AS awareness_beneficiaries_lsm,
        COALESCE(sum(p.awareness_beneficiaries_itns_usage), 0)::numeric AS awareness_beneficiaries_itns_usage,
        COALESCE(sum(p.awareness_beneficiaries_malaria_transmission), 0)::numeric
            AS awareness_beneficiaries_malaria_transmission,
        count(*) FILTER (WHERE p.work_type = 'case_register')::integer AS case_event_count,
        count(DISTINCT p.submission_uid) FILTER (WHERE p.work_type = 'case_register')::integer AS case_submission_count,
        COALESCE(sum(p.case_row_count), 0)::integer AS case_row_count,
        COALESCE(sum(CASE WHEN p.case_tested_flag THEN 1 ELSE 0 END), 0)::integer AS case_tested_count,
        COALESCE(sum(CASE WHEN p.case_not_tested_flag THEN 1 ELSE 0 END), 0)::integer AS case_not_tested_count,
        COALESCE(sum(CASE WHEN p.case_test_negative_flag THEN 1 ELSE 0 END), 0)::integer AS case_test_negative_count,
        COALESCE(sum(CASE WHEN p.case_positive_flag THEN 1 ELSE 0 END), 0)::integer AS case_positive_count,
        COALESCE(sum(CASE WHEN p.case_positive_pf_flag THEN 1 ELSE 0 END), 0)::integer AS case_positive_pf_count,
        COALESCE(sum(CASE WHEN p.case_positive_pv_flag THEN 1 ELSE 0 END), 0)::integer AS case_positive_pv_count,
        COALESCE(sum(CASE WHEN p.case_positive_mixed_flag THEN 1 ELSE 0 END), 0)::integer AS case_positive_mixed_count,
        COALESCE(sum(CASE WHEN p.case_simple_flag THEN 1 ELSE 0 END), 0)::integer AS case_simple_count,
        COALESCE(sum(CASE WHEN p.case_severe_flag THEN 1 ELSE 0 END), 0)::integer AS case_severe_count,
        COALESCE(sum(CASE WHEN p.case_detection_active_flag THEN 1 ELSE 0 END), 0)::integer
            AS case_detection_active_count,
        COALESCE(sum(CASE WHEN p.case_detection_reactive_flag THEN 1 ELSE 0 END), 0)::integer
            AS case_detection_reactive_count,
        COALESCE(sum(CASE WHEN p.case_managed_treatment_flag THEN 1 ELSE 0 END), 0)::integer
            AS case_managed_treatment_count,
        COALESCE(sum(CASE WHEN p.case_referral_flag THEN 1 ELSE 0 END), 0)::integer AS case_referral_count,
        COALESCE(sum(CASE WHEN p.case_referral_with_first_dose_flag THEN 1 ELSE 0 END), 0)::integer
            AS case_referral_with_first_dose_count,
        COALESCE(sum(CASE WHEN p.case_medicine_given_flag THEN 1 ELSE 0 END), 0)::integer
            AS case_medicine_given_count,
        COALESCE(sum(CASE WHEN p.case_treatment_stockout_flag THEN 1 ELSE 0 END), 0)::integer
            AS case_treatment_stockout_count,
        COALESCE(sum(p.case_prescribed_quantity), 0)::numeric AS case_prescribed_quantity,
        COALESCE(sum(CASE WHEN p.case_pregnant_flag THEN 1 ELSE 0 END), 0)::integer AS case_pregnant_count,
        COALESCE(sum(CASE WHEN p.case_age_quality_flag = 'OK' THEN 1 ELSE 0 END), 0)::integer
            AS case_age_ok_count,
        COALESCE(sum(CASE WHEN p.case_age_quality_flag <> 'OK' THEN 1 ELSE 0 END), 0)::integer
            AS case_age_quality_issue_count,
        COALESCE(sum(CASE WHEN p.case_under_5_flag THEN 1 ELSE 0 END), 0)::integer AS case_under_5_count,
        COALESCE(sum(CASE WHEN p.case_age_band = '<1y' THEN 1 ELSE 0 END), 0)::integer AS case_age_lt_1_count,
        COALESCE(sum(CASE WHEN p.case_age_band = '1-4y' THEN 1 ELSE 0 END), 0)::integer AS case_age_1_4_count,
        COALESCE(sum(CASE WHEN p.case_age_band = '5-14y' THEN 1 ELSE 0 END), 0)::integer AS case_age_5_14_count,
        COALESCE(sum(CASE WHEN p.case_age_band = '15-49y' THEN 1 ELSE 0 END), 0)::integer AS case_age_15_49_count,
        COALESCE(sum(CASE WHEN p.case_age_band = '50y+' THEN 1 ELSE 0 END), 0)::integer AS case_age_50_plus_count,
        count(*) FILTER (WHERE p.work_type = 'stock_consumption')::integer AS stock_event_count,
        count(DISTINCT p.submission_uid) FILTER (WHERE p.work_type = 'stock_consumption')::integer AS stock_submission_count,
        COALESCE(sum(p.stock_report_count), 0)::integer AS stock_report_count,
        COALESCE(sum(p.stock_root_row_count), 0)::integer AS stock_root_row_count,
        COALESCE(sum(p.stock_commodity_row_count), 0)::integer AS stock_commodity_row_count,
        COALESCE(sum(CASE WHEN p.stock_payload_quality_flag = 'MISSING_MOVEMENT_PAYLOAD' THEN 1 ELSE 0 END), 0)::integer
            AS stock_missing_movement_payload_count,
        COALESCE(sum(CASE WHEN p.stock_quantity_quality_flag <> 'OK'
                           AND p.stock_quantity_quality_flag <> 'ROOT_ROW'
                          THEN 1 ELSE 0 END), 0)::integer AS stock_quantity_quality_issue_count,
        COALESCE(sum(CASE WHEN p.stock_stocktake_extreme_flag THEN 1 ELSE 0 END), 0)::integer
            AS stock_stocktake_extreme_count,
        COALESCE(sum(p.stock_previous_balance), 0)::numeric AS stock_previous_balance,
        COALESCE(sum(p.stock_received), 0)::numeric AS stock_received,
        COALESCE(sum(p.stock_consumed), 0)::numeric AS stock_consumed,
        COALESCE(sum(p.stock_redistributed), 0)::numeric AS stock_redistributed,
        COALESCE(sum(p.stock_lost_corrupt), 0)::numeric AS stock_lost_corrupt,
        COALESCE(sum(p.stock_stocktake_quantity), 0)::numeric AS stock_stocktake_quantity,
        COALESCE(sum(CASE
            WHEN COALESCE(p.stock_stocktake_extreme_flag, false) THEN 0
            ELSE COALESCE(p.stock_stocktake_quantity, 0)
        END), 0)::numeric AS stock_stocktake_quantity_without_extreme,
        COALESCE(sum(p.stock_ending_balance), 0)::numeric AS stock_ending_balance,
        COALESCE(sum(p.stock_stocktake_quantity) FILTER (WHERE p.stock_is_rdt), 0)::numeric
            AS stock_rdt_stocktake_quantity,
        COALESCE(sum(p.stock_stocktake_quantity) FILTER (WHERE p.stock_is_act), 0)::numeric
            AS stock_act_stocktake_quantity,
        COALESCE(sum(CASE
            WHEN p.stock_is_act AND NOT COALESCE(p.stock_stocktake_extreme_flag, false)
                THEN COALESCE(p.stock_stocktake_quantity, 0)
            ELSE 0
        END), 0)::numeric AS stock_act_stocktake_quantity_without_extreme,
        COALESCE(sum(p.stock_stocktake_quantity) FILTER (WHERE p.stock_commodity_code = 'act20_tape'), 0)::numeric
            AS stock_act20_stocktake_quantity,
        COALESCE(sum(p.stock_stocktake_quantity) FILTER (WHERE p.stock_commodity_code = 'act40_tape'), 0)::numeric
            AS stock_act40_stocktake_quantity,
        COALESCE(sum(p.stock_stocktake_quantity) FILTER (WHERE p.stock_commodity_code = 'act60_tape'), 0)::numeric
            AS stock_act60_stocktake_quantity,
        COALESCE(sum(p.stock_stocktake_quantity) FILTER (WHERE p.stock_commodity_code = 'act80_tape'), 0)::numeric
            AS stock_act80_stocktake_quantity,
        COALESCE(sum(CASE
            WHEN p.stock_commodity_code = 'act80_tape'
             AND NOT COALESCE(p.stock_stocktake_extreme_flag, false)
                THEN COALESCE(p.stock_stocktake_quantity, 0)
            ELSE 0
        END), 0)::numeric AS stock_act80_stocktake_quantity_without_extreme,
        COALESCE(sum(p.stock_received) FILTER (WHERE p.stock_commodity_code = 'mrdt_cassette'), 0)::numeric
            AS stock_rdt_received,
        COALESCE(sum(p.stock_consumed) FILTER (WHERE p.stock_commodity_code = 'mrdt_cassette'), 0)::numeric
            AS stock_rdt_consumed,
        COALESCE(sum(p.stock_ending_balance) FILTER (WHERE p.stock_commodity_code = 'mrdt_cassette'), 0)::numeric
            AS stock_rdt_ending_balance,
        COALESCE(sum(p.stock_received) FILTER (WHERE p.stock_is_act), 0)::numeric AS stock_act_received,
        COALESCE(sum(p.stock_consumed) FILTER (WHERE p.stock_is_act), 0)::numeric AS stock_act_consumed,
        COALESCE(sum(p.stock_ending_balance) FILTER (WHERE p.stock_is_act), 0)::numeric AS stock_act_ending_balance,
        COALESCE(sum(CASE WHEN p.business_date_quality_flag <> 'OK' THEN 1 ELSE 0 END), 0)::integer
            AS business_date_quality_issue_count,
        COALESCE(sum(CASE WHEN NOT p.roster_match_flag THEN 1 ELSE 0 END), 0)::integer AS roster_unmatched_count,
        min(p.business_date) AS min_business_date,
        max(p.business_date) AS max_business_date,
        min(p.created_at) AS min_created_at,
        max(p.created_at) AS max_created_at,
        now() AS built_at
    FROM periodized p
    GROUP BY
        p.period_type,
        p.period_start_date,
        p.period_end_date,
        p.chv_team_uid,
        p.chv_team_code,
        p.chv_code_current,
        p.chv_team_name,
        p.chv_team_disabled,
        p.team_user_count,
        p.team_activated_user_count,
        p.team_many_users_flag,
        p.assigned_assignment_uid,
        p.assignment_scope_key,
        p.catchment_org_unit_uid,
        p.catchment_org_unit_code,
        p.catchment_org_unit_name,
        p.catchment_org_unit_level,
        p.catchment_parent_org_unit_uid,
        p.catchment_parent_org_unit_code,
        p.catchment_parent_org_unit_name,
        p.catchment_parent_org_unit_level,
        p.district_org_unit_uid,
        p.district_org_unit_code,
        p.district_org_unit_name,
        p.governorate_org_unit_uid,
        p.governorate_org_unit_code,
        p.governorate_org_unit_name
)
SELECT
    md5(
        concat_ws('|',
            a.period_type,
            a.period_start_date::text,
            a.chv_team_uid,
            a.assigned_assignment_uid,
            a.catchment_org_unit_uid
        )
    ) AS period_fact_key,
    a.*,
    cal.greg_year,
    cal.greg_month,
    cal.iso_year,
    cal.iso_week_no,
    cal.iso_week_start_date,
    cal.iso_week_end_date,
    a.stock_report_count > 1 AS stock_multiple_reports_flag,
    a.stock_stocktake_extreme_count > 0 AS stock_stocktake_extreme_flag,
    a.business_date_quality_issue_count > 0 AS business_date_quality_issue_flag,
    a.case_age_quality_issue_count > 0 AS case_age_quality_issue_flag,
    a.stock_quantity_quality_issue_count > 0 AS stock_quantity_quality_issue_flag
FROM aggregated a
LEFT JOIN dims.dim_calendar cal
    ON cal.date_actual = a.period_start_date;

CREATE UNIQUE INDEX chv_period_fact_key_uidx
    ON iccm_work.chv_period_fact (period_fact_key);

CREATE UNIQUE INDEX chv_period_fact_grain_uidx
    ON iccm_work.chv_period_fact (
        period_type,
        period_start_date,
        chv_team_uid,
        assigned_assignment_uid,
        catchment_org_unit_uid
    );

CREATE INDEX chv_period_fact_period_idx
    ON iccm_work.chv_period_fact (period_type, period_start_date);

CREATE INDEX chv_period_fact_team_idx
    ON iccm_work.chv_period_fact (chv_team_uid, period_type, period_start_date);

CREATE INDEX chv_period_fact_catchment_idx
    ON iccm_work.chv_period_fact (catchment_org_unit_uid, period_type, period_start_date);

CREATE INDEX chv_period_fact_district_idx
    ON iccm_work.chv_period_fact (district_org_unit_uid, period_type, period_start_date);

CREATE INDEX chv_period_fact_quality_idx
    ON iccm_work.chv_period_fact (
        business_date_quality_issue_flag,
        case_age_quality_issue_flag,
        stock_quantity_quality_issue_flag
    );

COMMENT ON TABLE iccm_work.chv_period_fact IS
    'MARKED FOR REMOVAL: old ICCM/CHV generic day/month period mart. Do not use for current dashboard contracts; use chv_service_volume_month_fact and chv_stock_pressure_month_fact instead.';

ANALYZE iccm_work.chv_period_fact;
