-- Build the ICCM/CHV monthly stock pressure surface.
--
-- This is not a completeness surface. It starts from observed submitted work
-- in iccm_work.chv_submitted_work_fact and carries forward the latest known
-- stock position from the same source as of month end.
--
-- Grain: one CHV assignment/catchment/month with observed case or stock
-- activity.

CREATE SCHEMA IF NOT EXISTS iccm_work;

DROP TABLE IF EXISTS iccm_work.chv_stock_pressure_month_fact;

CREATE TABLE iccm_work.chv_stock_pressure_month_fact AS
WITH submitted_month_rows AS (
    SELECT
        date_trunc('month', f.business_date)::date AS period_start_date,
        (date_trunc('month', f.business_date)::date + INTERVAL '1 month - 1 day')::date
            AS period_end_date,
        f.*
    FROM iccm_work.chv_submitted_work_fact f
    WHERE f.business_date IS NOT NULL
      AND f.work_type IN ('case_register', 'stock_consumption')
),
chv_user_names AS (
    SELECT
        r.chv_team_uid,
        min(r.team_user_first_names) AS chv_app_user_first_names
    FROM iccm_work.chv_assignment_roster r
    GROUP BY r.chv_team_uid
),
month_spine AS (
    SELECT
        md5(
            concat_ws('|',
                'stock_pressure_month',
                s.period_start_date::text,
                COALESCE(s.chv_team_uid, '__NULL__'),
                COALESCE(s.assigned_assignment_uid, '__NULL__'),
                COALESCE(s.catchment_org_unit_uid, '__NULL__')
            )
        ) AS stock_pressure_month_fact_key,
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
        count(*) FILTER (WHERE s.work_type = 'case_register')::integer AS case_event_count,
        count(DISTINCT s.submission_uid) FILTER (WHERE s.work_type = 'case_register')::integer
            AS case_submission_count,
        COALESCE(sum(s.case_row_count), 0)::integer AS case_row_count,
        COALESCE(sum(CASE WHEN s.case_tested_flag THEN 1 ELSE 0 END), 0)::integer AS case_tested_count,
        COALESCE(sum(CASE WHEN s.case_not_tested_flag THEN 1 ELSE 0 END), 0)::integer
            AS case_not_tested_count,
        COALESCE(sum(CASE WHEN s.case_test_negative_flag THEN 1 ELSE 0 END), 0)::integer
            AS case_test_negative_count,
        COALESCE(sum(CASE WHEN s.case_positive_flag THEN 1 ELSE 0 END), 0)::integer AS case_positive_count,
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
        count(*) FILTER (WHERE s.work_type = 'stock_consumption')::integer AS stock_event_count,
        count(DISTINCT s.submission_uid) FILTER (WHERE s.work_type = 'stock_consumption')::integer
            AS stock_submission_count,
        COALESCE(sum(s.stock_report_count), 0)::integer AS stock_report_count,
        COALESCE(sum(s.stock_root_row_count), 0)::integer AS stock_root_row_count,
        COALESCE(sum(s.stock_commodity_row_count), 0)::integer AS stock_commodity_row_count,
        COALESCE(sum(CASE WHEN s.stock_payload_quality_flag = 'MISSING_MOVEMENT_PAYLOAD' THEN 1 ELSE 0 END), 0)::integer
            AS stock_movement_payload_absent_count,
        COALESCE(sum(CASE
            WHEN s.stock_quantity_quality_flag <> 'OK'
             AND s.stock_quantity_quality_flag <> 'ROOT_ROW'
                THEN 1
            ELSE 0
        END), 0)::integer AS stock_quantity_quality_issue_count,
        COALESCE(sum(CASE WHEN s.stock_stocktake_extreme_flag THEN 1 ELSE 0 END), 0)::integer
            AS stock_stocktake_extreme_count,
        COALESCE(sum(s.stock_stocktake_quantity), 0)::numeric AS stock_stocktake_quantity,
        COALESCE(sum(CASE
            WHEN COALESCE(s.stock_stocktake_extreme_flag, false) THEN 0
            ELSE COALESCE(s.stock_stocktake_quantity, 0)
        END), 0)::numeric AS stock_stocktake_quantity_without_extreme,
        COALESCE(sum(s.stock_stocktake_quantity) FILTER (WHERE s.stock_is_rdt), 0)::numeric
            AS stock_rdt_stocktake_quantity,
        COALESCE(sum(s.stock_stocktake_quantity) FILTER (WHERE s.stock_is_act), 0)::numeric
            AS stock_act_stocktake_quantity,
        COALESCE(sum(CASE
            WHEN s.stock_is_act AND NOT COALESCE(s.stock_stocktake_extreme_flag, false)
                THEN COALESCE(s.stock_stocktake_quantity, 0)
            ELSE 0
        END), 0)::numeric AS stock_act_stocktake_quantity_without_extreme,
        COALESCE(sum(s.stock_stocktake_quantity) FILTER (WHERE s.stock_commodity_code = 'act20_tape'), 0)::numeric
            AS stock_act20_stocktake_quantity,
        COALESCE(sum(s.stock_stocktake_quantity) FILTER (WHERE s.stock_commodity_code = 'act40_tape'), 0)::numeric
            AS stock_act40_stocktake_quantity,
        COALESCE(sum(s.stock_stocktake_quantity) FILTER (WHERE s.stock_commodity_code = 'act60_tape'), 0)::numeric
            AS stock_act60_stocktake_quantity,
        COALESCE(sum(s.stock_stocktake_quantity) FILTER (WHERE s.stock_commodity_code = 'act80_tape'), 0)::numeric
            AS stock_act80_stocktake_quantity,
        COALESCE(sum(CASE
            WHEN s.stock_commodity_code = 'act80_tape'
             AND NOT COALESCE(s.stock_stocktake_extreme_flag, false)
                THEN COALESCE(s.stock_stocktake_quantity, 0)
            ELSE 0
        END), 0)::numeric AS stock_act80_stocktake_quantity_without_extreme,
        COALESCE(sum(s.stock_received) FILTER (WHERE s.stock_commodity_code = 'mrdt_cassette'), 0)::numeric
            AS stock_rdt_received,
        COALESCE(sum(s.stock_consumed) FILTER (WHERE s.stock_commodity_code = 'mrdt_cassette'), 0)::numeric
            AS stock_rdt_consumed,
        COALESCE(sum(s.stock_ending_balance) FILTER (WHERE s.stock_commodity_code = 'mrdt_cassette'), 0)::numeric
            AS stock_rdt_ending_balance,
        COALESCE(sum(s.stock_received) FILTER (WHERE s.stock_is_act), 0)::numeric AS stock_act_received,
        COALESCE(sum(s.stock_consumed) FILTER (WHERE s.stock_is_act), 0)::numeric AS stock_act_consumed,
        COALESCE(sum(s.stock_ending_balance) FILTER (WHERE s.stock_is_act), 0)::numeric
            AS stock_act_ending_balance,
        COALESCE(sum(s.stock_report_count), 0) > 1 AS stock_multiple_reports_flag,
        COALESCE(sum(CASE WHEN s.stock_stocktake_extreme_flag THEN 1 ELSE 0 END), 0) > 0
            AS stock_stocktake_extreme_flag,
        COALESCE(sum(CASE WHEN s.business_date_quality_flag <> 'OK' THEN 1 ELSE 0 END), 0)::integer
            AS business_date_quality_issue_count,
        COALESCE(sum(CASE WHEN s.business_date_quality_flag <> 'OK' THEN 1 ELSE 0 END), 0) > 0
            AS business_date_quality_issue_flag,
        COALESCE(sum(CASE WHEN s.case_age_quality_flag <> 'OK' THEN 1 ELSE 0 END), 0)::integer
            AS case_age_quality_issue_count,
        COALESCE(sum(CASE WHEN s.case_age_quality_flag <> 'OK' THEN 1 ELSE 0 END), 0) > 0
            AS case_age_quality_issue_flag,
        COALESCE(sum(CASE
            WHEN s.stock_quantity_quality_flag <> 'OK'
             AND s.stock_quantity_quality_flag <> 'ROOT_ROW'
                THEN 1
            ELSE 0
        END), 0) > 0 AS stock_quantity_quality_issue_flag,
        min(s.business_date) AS min_business_date,
        max(s.business_date) AS max_business_date,
        min(s.created_at) AS min_created_at,
        max(s.created_at) AS max_created_at
    FROM submitted_month_rows s
    LEFT JOIN dims.dim_calendar cal
        ON cal.date_actual = s.period_start_date
    GROUP BY
        s.period_start_date,
        s.period_end_date,
        s.chv_team_uid,
        s.assigned_assignment_uid,
        s.catchment_org_unit_uid
),
stock_observations AS (
    SELECT
        f.source_row_id,
        f.event_id,
        f.submission_uid,
        f.submission_serial,
        f.chv_team_uid,
        f.chv_team_code,
        f.assigned_assignment_uid,
        f.assignment_scope_key,
        f.catchment_org_unit_uid,
        f.catchment_org_unit_code,
        f.catchment_org_unit_name,
        f.district_org_unit_uid,
        f.district_org_unit_code,
        f.district_org_unit_name,
        f.governorate_org_unit_uid,
        f.governorate_org_unit_code,
        f.governorate_org_unit_name,
        f.business_date,
        f.business_month,
        f.business_date_quality_flag,
        f.created_at,
        f.submission_creation_time,
        f.submission_start_entry_time,
        f.submission_finished_entry_time,
        f.stock_commodity_code,
        f.stock_is_rdt,
        f.stock_is_act,
        f.stock_quantity_quality_flag,
        f.stock_stocktake_extreme_flag,
        f.stock_previous_balance,
        f.stock_received,
        f.stock_consumed,
        f.stock_redistributed,
        f.stock_lost_corrupt,
        f.stock_stocktake_quantity,
        f.stock_ending_balance
    FROM iccm_work.chv_submitted_work_fact f
    WHERE f.work_type = 'stock_consumption'
      AND f.source_event_type = 'repeat'
      AND f.stock_commodity_code IS NOT NULL
      AND f.business_date IS NOT NULL
),
candidate_stock_observations AS (
    SELECT
        ms.stock_pressure_month_fact_key,
        ms.assignment_scope_key AS month_assignment_scope_key,
        so.*,
        row_number() OVER (
            PARTITION BY
                ms.stock_pressure_month_fact_key,
                so.stock_commodity_code
            ORDER BY
                so.business_date DESC,
                so.submission_creation_time DESC NULLS LAST,
                so.created_at DESC NULLS LAST,
                so.event_id DESC
        ) AS commodity_position_rank
    FROM month_spine ms
    JOIN stock_observations so
        ON so.chv_team_uid = ms.chv_team_uid
       AND so.business_date <= ms.period_end_date
),
latest_stock_by_commodity AS (
    SELECT *
    FROM candidate_stock_observations
    WHERE commodity_position_rank = 1
),
stock_position AS (
    SELECT
        stock_pressure_month_fact_key,
        count(*)::integer AS latest_stock_commodity_count,
        count(*) FILTER (WHERE stock_is_act)::integer AS latest_act_commodity_count,
        count(*) FILTER (
            WHERE stock_is_act
              AND assignment_scope_key IS NOT DISTINCT FROM month_assignment_scope_key
        )::integer AS latest_act_same_assignment_scope_count,
        count(*) FILTER (WHERE stock_stocktake_quantity IS NOT NULL)::integer
            AS latest_stocktake_numeric_commodity_count,
        count(*) FILTER (WHERE stock_is_act AND stock_stocktake_quantity IS NOT NULL)::integer
            AS latest_act_stocktake_numeric_commodity_count,
        count(*) FILTER (WHERE stock_stocktake_extreme_flag)::integer
            AS latest_stocktake_extreme_commodity_count,
        count(*) FILTER (WHERE stock_is_act AND stock_stocktake_extreme_flag)::integer
            AS latest_act_stocktake_extreme_commodity_count,
        min(business_date) FILTER (WHERE stock_is_act) AS latest_act_oldest_stock_date,
        max(business_date) FILTER (WHERE stock_is_act) AS latest_act_newest_stock_date,
        min(submission_creation_time) FILTER (WHERE stock_is_act) AS latest_act_oldest_submission_time,
        max(submission_creation_time) FILTER (WHERE stock_is_act) AS latest_act_newest_submission_time,
        max(source_row_id) FILTER (WHERE stock_commodity_code = 'mrdt_cassette') AS latest_rdt_source_row_id,
        max(submission_uid) FILTER (WHERE stock_commodity_code = 'mrdt_cassette') AS latest_rdt_submission_uid,
        max(submission_serial) FILTER (WHERE stock_commodity_code = 'mrdt_cassette') AS latest_rdt_submission_serial,
        max(assigned_assignment_uid) FILTER (WHERE stock_commodity_code = 'mrdt_cassette')
            AS latest_rdt_assigned_assignment_uid,
        max(assignment_scope_key) FILTER (WHERE stock_commodity_code = 'mrdt_cassette')
            AS latest_rdt_assignment_scope_key,
        max(catchment_org_unit_uid) FILTER (WHERE stock_commodity_code = 'mrdt_cassette')
            AS latest_rdt_catchment_org_unit_uid,
        max(catchment_org_unit_code) FILTER (WHERE stock_commodity_code = 'mrdt_cassette')
            AS latest_rdt_catchment_org_unit_code,
        max(catchment_org_unit_name) FILTER (WHERE stock_commodity_code = 'mrdt_cassette')
            AS latest_rdt_catchment_org_unit_name,
        max(business_date) FILTER (WHERE stock_commodity_code = 'mrdt_cassette') AS latest_rdt_stock_date,
        max(submission_creation_time) FILTER (WHERE stock_commodity_code = 'mrdt_cassette')
            AS latest_rdt_submission_time,
        max(business_date_quality_flag) FILTER (WHERE stock_commodity_code = 'mrdt_cassette')
            AS latest_rdt_business_date_quality_flag,
        max(stock_quantity_quality_flag) FILTER (WHERE stock_commodity_code = 'mrdt_cassette')
            AS latest_rdt_quantity_quality_flag,
        bool_or(stock_stocktake_extreme_flag) FILTER (WHERE stock_commodity_code = 'mrdt_cassette')
            AS latest_rdt_stocktake_extreme_flag,
        max(stock_previous_balance) FILTER (WHERE stock_commodity_code = 'mrdt_cassette')
            AS latest_rdt_previous_balance,
        max(stock_received) FILTER (WHERE stock_commodity_code = 'mrdt_cassette') AS latest_rdt_received,
        max(stock_consumed) FILTER (WHERE stock_commodity_code = 'mrdt_cassette') AS latest_rdt_consumed,
        max(stock_stocktake_quantity) FILTER (WHERE stock_commodity_code = 'mrdt_cassette')
            AS latest_rdt_stocktake_quantity,
        max(stock_ending_balance) FILTER (WHERE stock_commodity_code = 'mrdt_cassette')
            AS latest_rdt_ending_balance,
        max(stock_stocktake_quantity) FILTER (WHERE stock_commodity_code = 'act20_tape')
            AS latest_act20_stocktake_quantity,
        max(stock_stocktake_quantity) FILTER (WHERE stock_commodity_code = 'act40_tape')
            AS latest_act40_stocktake_quantity,
        max(stock_stocktake_quantity) FILTER (WHERE stock_commodity_code = 'act60_tape')
            AS latest_act60_stocktake_quantity,
        max(stock_stocktake_quantity) FILTER (WHERE stock_commodity_code = 'act80_tape')
            AS latest_act80_stocktake_quantity,
        max(
            CASE
                WHEN stock_commodity_code = 'act80_tape'
                 AND NOT COALESCE(stock_stocktake_extreme_flag, false)
                    THEN stock_stocktake_quantity
            END
        ) AS latest_act80_stocktake_quantity_without_extreme,
        COALESCE(sum(stock_stocktake_quantity) FILTER (WHERE stock_is_act), 0)::numeric
            AS latest_act_stocktake_quantity,
        COALESCE(sum(CASE
            WHEN stock_is_act AND NOT COALESCE(stock_stocktake_extreme_flag, false)
                THEN COALESCE(stock_stocktake_quantity, 0)
            ELSE 0
        END), 0)::numeric AS latest_act_stocktake_quantity_without_extreme,
        max(business_date) FILTER (WHERE stock_commodity_code = 'act20_tape') AS latest_act20_stock_date,
        max(business_date) FILTER (WHERE stock_commodity_code = 'act40_tape') AS latest_act40_stock_date,
        max(business_date) FILTER (WHERE stock_commodity_code = 'act60_tape') AS latest_act60_stock_date,
        max(business_date) FILTER (WHERE stock_commodity_code = 'act80_tape') AS latest_act80_stock_date
    FROM latest_stock_by_commodity
    GROUP BY stock_pressure_month_fact_key
),
pressure_base AS (
    SELECT
        ms.*,
        cun.chv_app_user_first_names,
        (ms.case_row_count > 0) AS observed_case_activity_flag,
        (ms.stock_report_count > 0 OR ms.stock_commodity_row_count > 0) AS observed_stock_activity_flag,
        COALESCE(sp.latest_stock_commodity_count, 0) AS latest_stock_commodity_count,
        COALESCE(sp.latest_act_commodity_count, 0) AS latest_act_commodity_count,
        COALESCE(sp.latest_act_same_assignment_scope_count, 0) AS latest_act_same_assignment_scope_count,
        COALESCE(sp.latest_stocktake_numeric_commodity_count, 0) AS latest_stocktake_numeric_commodity_count,
        COALESCE(sp.latest_act_stocktake_numeric_commodity_count, 0)
            AS latest_act_stocktake_numeric_commodity_count,
        COALESCE(sp.latest_stocktake_extreme_commodity_count, 0) AS latest_stocktake_extreme_commodity_count,
        COALESCE(sp.latest_act_stocktake_extreme_commodity_count, 0)
            AS latest_act_stocktake_extreme_commodity_count,
        sp.latest_rdt_source_row_id,
        sp.latest_rdt_submission_uid,
        sp.latest_rdt_submission_serial,
        sp.latest_rdt_assigned_assignment_uid,
        sp.latest_rdt_assignment_scope_key,
        sp.latest_rdt_catchment_org_unit_uid,
        sp.latest_rdt_catchment_org_unit_code,
        sp.latest_rdt_catchment_org_unit_name,
        sp.latest_rdt_stock_date,
        sp.latest_rdt_submission_time,
        CASE
            WHEN sp.latest_rdt_stock_date IS NOT NULL
                THEN ms.period_end_date - sp.latest_rdt_stock_date
        END AS latest_rdt_stock_age_days,
        sp.latest_rdt_business_date_quality_flag,
        sp.latest_rdt_quantity_quality_flag,
        COALESCE(sp.latest_rdt_stocktake_extreme_flag, false) AS latest_rdt_stocktake_extreme_flag,
        sp.latest_rdt_previous_balance,
        sp.latest_rdt_received,
        sp.latest_rdt_consumed,
        sp.latest_rdt_stocktake_quantity,
        sp.latest_rdt_ending_balance,
        (sp.latest_rdt_stock_date IS NOT NULL) AS latest_rdt_observed_flag,
        (sp.latest_rdt_stocktake_quantity IS NOT NULL) AS latest_rdt_stocktake_numeric_flag,
        (
            sp.latest_rdt_stock_date IS NOT NULL
            AND
            sp.latest_rdt_assignment_scope_key
                IS NOT DISTINCT FROM ms.assignment_scope_key
        ) AS latest_rdt_same_assignment_scope_flag,
        (sp.latest_rdt_stock_date IS NOT NULL AND ms.period_end_date - sp.latest_rdt_stock_date > 31)
            AS latest_rdt_stale_31d_flag,
        (sp.latest_rdt_stock_date IS NOT NULL AND ms.period_end_date - sp.latest_rdt_stock_date > 62)
            AS latest_rdt_stale_62d_flag,
        COALESCE(sp.latest_rdt_stocktake_quantity = 0, false) AS latest_rdt_zero_stocktake_flag,
        sp.latest_act_oldest_stock_date,
        sp.latest_act_newest_stock_date,
        sp.latest_act_oldest_submission_time,
        sp.latest_act_newest_submission_time,
        CASE
            WHEN sp.latest_act_oldest_stock_date IS NOT NULL
                THEN ms.period_end_date - sp.latest_act_oldest_stock_date
        END AS latest_act_oldest_stock_age_days,
        CASE
            WHEN sp.latest_act_newest_stock_date IS NOT NULL
                THEN ms.period_end_date - sp.latest_act_newest_stock_date
        END AS latest_act_newest_stock_age_days,
        sp.latest_act20_stocktake_quantity,
        sp.latest_act40_stocktake_quantity,
        sp.latest_act60_stocktake_quantity,
        sp.latest_act80_stocktake_quantity,
        sp.latest_act80_stocktake_quantity_without_extreme,
        sp.latest_act_stocktake_quantity,
        sp.latest_act_stocktake_quantity_without_extreme,
        sp.latest_act20_stock_date,
        sp.latest_act40_stock_date,
        sp.latest_act60_stock_date,
        sp.latest_act80_stock_date,
        (COALESCE(sp.latest_act_commodity_count, 0) > 0) AS latest_act_observed_flag,
        (COALESCE(sp.latest_act_commodity_count, 0) = 4) AS latest_act_all_commodities_observed_flag,
        (
            COALESCE(sp.latest_act_commodity_count, 0) > 0
            AND COALESCE(sp.latest_act_commodity_count, 0) =
                COALESCE(sp.latest_act_same_assignment_scope_count, 0)
        ) AS latest_act_all_same_assignment_scope_flag,
        (
            COALESCE(sp.latest_act_commodity_count, 0) > 0
            AND COALESCE(sp.latest_act_commodity_count, 0) <>
                COALESCE(sp.latest_act_same_assignment_scope_count, 0)
        ) AS latest_act_any_cross_assignment_scope_flag,
        (
            sp.latest_act_oldest_stock_date IS NOT NULL
            AND ms.period_end_date - sp.latest_act_oldest_stock_date > 31
        ) AS latest_act_any_observed_stale_31d_flag,
        (
            sp.latest_act_newest_stock_date IS NOT NULL
            AND ms.period_end_date - sp.latest_act_newest_stock_date > 31
        ) AS latest_act_all_observed_stale_31d_flag,
        (
            sp.latest_act_oldest_stock_date IS NOT NULL
            AND ms.period_end_date - sp.latest_act_oldest_stock_date > 62
        ) AS latest_act_any_observed_stale_62d_flag,
        (
            sp.latest_act_newest_stock_date IS NOT NULL
            AND ms.period_end_date - sp.latest_act_newest_stock_date > 62
        ) AS latest_act_all_observed_stale_62d_flag,
        (
            COALESCE(sp.latest_act_stocktake_numeric_commodity_count, 0) > 0
            AND COALESCE(sp.latest_act_stocktake_quantity_without_extreme, 0) = 0
        ) AS latest_act_zero_stocktake_without_extreme_flag
    FROM month_spine ms
    LEFT JOIN stock_position sp
        ON sp.stock_pressure_month_fact_key = ms.stock_pressure_month_fact_key
    LEFT JOIN chv_user_names cun
        ON cun.chv_team_uid = ms.chv_team_uid
)
SELECT
    b.*,
    b.case_treatment_stockout_count > 0 AS direct_treatment_stockout_flag,
    b.case_tested_count > 0 AND NOT b.latest_rdt_observed_flag AS tested_with_no_prior_rdt_position_flag,
    b.case_tested_count > 0 AND b.latest_rdt_stale_31d_flag AS tested_with_stale_rdt_position_31d_flag,
    b.case_tested_count > 0 AND b.latest_rdt_stale_62d_flag AS tested_with_stale_rdt_position_62d_flag,
    b.case_tested_count > 0 AND b.latest_rdt_zero_stocktake_flag AS tested_with_zero_latest_rdt_flag,
    b.case_tested_count > 0
        AND (
            NOT b.latest_rdt_observed_flag
            OR b.latest_rdt_stale_31d_flag
            OR b.latest_rdt_zero_stocktake_flag
        ) AS tested_with_weak_rdt_position_flag,
    CASE WHEN b.case_tested_count > 0 AND NOT b.latest_rdt_observed_flag THEN b.case_tested_count ELSE 0 END
        AS tested_cases_no_prior_rdt_position,
    CASE WHEN b.case_tested_count > 0 AND b.latest_rdt_stale_31d_flag THEN b.case_tested_count ELSE 0 END
        AS tested_cases_stale_rdt_position_31d,
    CASE WHEN b.case_tested_count > 0 AND b.latest_rdt_zero_stocktake_flag THEN b.case_tested_count ELSE 0 END
        AS tested_cases_zero_latest_rdt,
    CASE
        WHEN b.latest_rdt_stocktake_quantity > 0
            THEN b.case_tested_count::numeric / b.latest_rdt_stocktake_quantity
    END AS tested_per_latest_rdt_stocktake,
    b.case_positive_count > 0 AND NOT b.latest_act_observed_flag AS positive_with_no_prior_act_position_flag,
    b.case_positive_count > 0
        AND b.latest_act_observed_flag
        AND NOT b.latest_act_all_commodities_observed_flag
        AS positive_with_partial_act_position_flag,
    b.case_positive_count > 0 AND b.latest_act_all_observed_stale_31d_flag
        AS positive_with_stale_act_position_31d_flag,
    b.case_positive_count > 0 AND b.latest_act_all_observed_stale_62d_flag
        AS positive_with_stale_act_position_62d_flag,
    b.case_positive_count > 0 AND b.latest_act_zero_stocktake_without_extreme_flag
        AS positive_with_zero_latest_act_flag,
    b.case_positive_count > 0
        AND (
            NOT b.latest_act_observed_flag
            OR (
                b.latest_act_observed_flag
                AND NOT b.latest_act_all_commodities_observed_flag
            )
            OR b.latest_act_all_observed_stale_31d_flag
            OR b.latest_act_zero_stocktake_without_extreme_flag
        ) AS positive_with_weak_or_partial_act_position_flag,
    CASE WHEN b.case_positive_count > 0 AND NOT b.latest_act_observed_flag THEN b.case_positive_count ELSE 0 END
        AS positive_cases_no_prior_act_position,
    CASE
        WHEN b.case_positive_count > 0
         AND b.latest_act_observed_flag
         AND NOT b.latest_act_all_commodities_observed_flag
            THEN b.case_positive_count
        ELSE 0
    END
        AS positive_cases_partial_act_position,
    CASE WHEN b.case_positive_count > 0 AND b.latest_act_all_observed_stale_31d_flag THEN b.case_positive_count ELSE 0 END
        AS positive_cases_stale_act_position_31d,
    CASE WHEN b.case_positive_count > 0 AND b.latest_act_zero_stocktake_without_extreme_flag THEN b.case_positive_count ELSE 0 END
        AS positive_cases_zero_latest_act,
    CASE
        WHEN b.latest_act_stocktake_quantity_without_extreme > 0
            THEN b.case_positive_count::numeric / b.latest_act_stocktake_quantity_without_extreme
    END AS positive_per_latest_act_stocktake_without_extreme,
    b.case_medicine_given_count > 0 AND NOT b.latest_act_observed_flag AS treated_with_no_prior_act_position_flag,
    b.case_medicine_given_count > 0
        AND b.latest_act_observed_flag
        AND NOT b.latest_act_all_commodities_observed_flag
        AS treated_with_partial_act_position_flag,
    b.case_medicine_given_count > 0 AND b.latest_act_all_observed_stale_31d_flag
        AS treated_with_stale_act_position_31d_flag,
    b.case_medicine_given_count > 0 AND b.latest_act_zero_stocktake_without_extreme_flag
        AS treated_with_zero_latest_act_flag,
    b.case_medicine_given_count > 0
        AND (
            NOT b.latest_act_observed_flag
            OR (
                b.latest_act_observed_flag
                AND NOT b.latest_act_all_commodities_observed_flag
            )
            OR b.latest_act_all_observed_stale_31d_flag
            OR b.latest_act_zero_stocktake_without_extreme_flag
        ) AS treated_with_weak_or_partial_act_position_flag,
    CASE WHEN b.case_medicine_given_count > 0 AND NOT b.latest_act_observed_flag THEN b.case_medicine_given_count ELSE 0 END
        AS treated_cases_no_prior_act_position,
    CASE
        WHEN b.case_medicine_given_count > 0
         AND b.latest_act_observed_flag
         AND NOT b.latest_act_all_commodities_observed_flag
            THEN b.case_medicine_given_count
        ELSE 0
    END
        AS treated_cases_partial_act_position,
    CASE WHEN b.case_medicine_given_count > 0 AND b.latest_act_all_observed_stale_31d_flag THEN b.case_medicine_given_count ELSE 0 END
        AS treated_cases_stale_act_position_31d,
    CASE WHEN b.case_medicine_given_count > 0 AND b.latest_act_zero_stocktake_without_extreme_flag THEN b.case_medicine_given_count ELSE 0 END
        AS treated_cases_zero_latest_act,
    CASE
        WHEN b.latest_act_stocktake_quantity_without_extreme > 0
            THEN b.case_medicine_given_count::numeric / b.latest_act_stocktake_quantity_without_extreme
    END AS treated_per_latest_act_stocktake_without_extreme,
    now() AS built_at
FROM pressure_base b;

CREATE UNIQUE INDEX chv_stock_pressure_month_fact_key_uidx
    ON iccm_work.chv_stock_pressure_month_fact (stock_pressure_month_fact_key);

CREATE UNIQUE INDEX chv_stock_pressure_month_fact_grain_uidx
    ON iccm_work.chv_stock_pressure_month_fact (
        period_start_date,
        (COALESCE(chv_team_uid, '__NULL__')),
        (COALESCE(assigned_assignment_uid, '__NULL__')),
        (COALESCE(catchment_org_unit_uid, '__NULL__'))
    );

CREATE INDEX chv_stock_pressure_month_fact_period_idx
    ON iccm_work.chv_stock_pressure_month_fact (period_start_date);

CREATE INDEX chv_stock_pressure_month_fact_team_idx
    ON iccm_work.chv_stock_pressure_month_fact (chv_team_uid, period_start_date);

CREATE INDEX chv_stock_pressure_month_fact_catchment_idx
    ON iccm_work.chv_stock_pressure_month_fact (catchment_org_unit_uid, period_start_date);

CREATE INDEX chv_stock_pressure_month_fact_district_idx
    ON iccm_work.chv_stock_pressure_month_fact (district_org_unit_uid, period_start_date);

CREATE INDEX chv_stock_pressure_month_fact_risk_idx
    ON iccm_work.chv_stock_pressure_month_fact (
        direct_treatment_stockout_flag,
        tested_with_weak_rdt_position_flag,
        positive_with_weak_or_partial_act_position_flag,
        treated_with_weak_or_partial_act_position_flag
    );

COMMENT ON TABLE iccm_work.chv_stock_pressure_month_fact IS
    'Observed ICCM/CHV monthly stock pressure surface. It carries forward latest known RDT/ACT stock position as of month end and does not generate reporting-obligation or inferred-stockout rows.';

ANALYZE iccm_work.chv_stock_pressure_month_fact;
