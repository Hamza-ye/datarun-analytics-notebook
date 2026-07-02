-- Build the canonical ICCM/CHV submitted-work fact.
--
-- The current pivot facts are stale relative to public.events, so this surface
-- uses public.events as the authoritative event grain and extracts only the
-- selected reporting fields from data_submission.form_data.

CREATE SCHEMA IF NOT EXISTS iccm_work;

DROP TABLE IF EXISTS iccm_work.chv_submitted_work_fact;

CREATE TABLE iccm_work.chv_submitted_work_fact AS
WITH selected_events AS (
    SELECT
        e.event_id,
        e.team_uid,
        e.created_at,
        e.created_by,
        e.deleted_at,
        e.event_type,
        e.start_time,
        e.updated_at,
        e.event_ce_id,
        e.activity_uid,
        e.org_unit_uid,
        e.template_uid,
        e.submission_id,
        e.assignment_uid,
        e.submission_uid,
        e.parent_event_id,
        e.last_modified_by,
        e.submission_serial,
        e.submission_creation_time,
        CASE e.template_uid
            WHEN 'RQlMiMcukid' THEN 'awareness'
            WHEN 'KcsA3KETRbY' THEN 'case_register'
            WHEN 'zglED4TsbTh' THEN 'stock_consumption'
        END AS work_type,
        CASE e.template_uid
            WHEN 'RQlMiMcukid' THEN 'pivot.fact_iccm_awarness_sessions'
            WHEN 'KcsA3KETRbY' THEN 'pivot.fact_iccm_cases_register'
            WHEN 'zglED4TsbTh' THEN 'pivot.fact_iccm_stock_consumption'
        END AS pivot_reference_table
    FROM public.events e
    WHERE e.activity_uid = 'ukOZze4TzAU'
      AND e.template_uid IN ('RQlMiMcukid', 'KcsA3KETRbY', 'zglED4TsbTh')
      AND e.deleted_at IS NULL
),
event_payload AS (
    SELECT
        se.*,
        ds.id AS data_submission_id,
        ds.status AS submission_status,
        COALESCE(ds.deleted, false) AS submission_deleted,
        ds.team_uid AS submission_team_uid,
        ds.team_code AS submission_team_code,
        ds.org_unit_uid AS submission_org_unit_uid,
        ds.org_unit_code AS submission_org_unit_code,
        ds.org_unit_name AS submission_org_unit_name,
        ds.created_date AS submission_created_date,
        ds.start_entry_time AS submission_start_entry_time,
        ds.finished_entry_time AS submission_finished_entry_time,
        ds.last_modified_date AS submission_last_modified_date,
        ds.template_version_no AS submission_template_version_no,
        ds.template_version_uid AS submission_template_version_uid,
        ds.form_data::jsonb AS form_data_json
    FROM selected_events se
    JOIN public.data_submission ds
        ON ds.uid = se.submission_uid
        AND ds.activity_uid = se.activity_uid
        AND ds.template_uid = se.template_uid
    WHERE COALESCE(ds.deleted, false) = false
),
stock_movements AS (
    SELECT
        ds.uid AS submission_uid,
        movement_json ->> '_id' AS movement_event_id,
        movement_json ->> '_parentId' AS movement_parent_event_id,
        movement_json ->> '_submissionUid' AS movement_submission_uid,
        movement_json ->> '_index' AS movement_index,
        movement_json
    FROM public.data_submission ds
    CROSS JOIN LATERAL jsonb_array_elements(
        COALESCE(ds.form_data::jsonb -> 'movements', '[]'::jsonb)
    ) AS movement(movement_json)
    WHERE ds.activity_uid = 'ukOZze4TzAU'
      AND ds.template_uid = 'zglED4TsbTh'
      AND COALESCE(ds.deleted, false) = false
),
form_values AS (
    SELECT
        ep.*,
        dt.code AS template_code,
        dt.name AS template_name,
        sm.movement_event_id,
        sm.movement_parent_event_id,
        sm.movement_submission_uid,
        sm.movement_index,
        CASE ep.work_type
            WHEN 'awareness' THEN ep.form_data_json #>> '{sessionInfo,sessiondate}'
            WHEN 'case_register' THEN ep.form_data_json #>> '{mcase,visitDate}'
            WHEN 'stock_consumption' THEN ep.form_data_json #>> '{month}'
        END AS business_date_raw,
        CASE ep.work_type
            WHEN 'awareness' THEN 'form:sessionInfo.sessiondate'
            WHEN 'case_register' THEN 'form:mcase.visitDate'
            WHEN 'stock_consumption' THEN 'form:month'
        END AS business_date_source,
        ep.form_data_json #>> '{sessionInfo,chv_session_type}' AS awareness_topic_code,
        ep.form_data_json #>> '{lsms,lsm_awareds}' AS awareness_lsm_raw,
        ep.form_data_json #>> '{itnusage,itns_usage_awareds}' AS awareness_itns_usage_raw,
        ep.form_data_json #>> '{malariaprevention,malaria_transmission_awareds}' AS awareness_malaria_transmission_raw,
        ep.form_data_json #>> '{mcase,age}' AS case_age_raw,
        ep.form_data_json #>> '{mcase,gender}' AS case_gender_code,
        ep.form_data_json #>> '{mcase,pregnant}' AS case_pregnant_raw,
        ep.form_data_json #>> '{mcase,is_test_preformed}' AS case_test_performed_code,
        ep.form_data_json #>> '{testDetails,testResult}' AS case_test_result_code,
        ep.form_data_json #>> '{testDetails,severity}' AS case_severity_code,
        ep.form_data_json #>> '{testDetails,detectionType}' AS case_detection_type_code,
        ep.form_data_json #>> '{cm,treatment}' AS case_treatment_code,
        ep.form_data_json #>> '{cm,chv_cm_type_no}' AS case_management_type_code,
        ep.form_data_json #>> '{cm,prescribed_quantity}' AS case_prescribed_quantity_raw,
        sm.movement_json #>> '{amd_iccm}' AS stock_commodity_code,
        sm.movement_json #>> '{quantity_from_previous_month}' AS stock_previous_balance_raw,
        sm.movement_json #>> '{newsupply}' AS stock_received_raw,
        sm.movement_json #>> '{qunatity_consumed}' AS stock_consumed_raw,
        sm.movement_json #>> '{redistributed_quantity}' AS stock_redistributed_raw,
        sm.movement_json #>> '{lostcorrupt}' AS stock_lost_corrupt_raw,
        sm.movement_json #>> '{stocktake_quantity}' AS stock_stocktake_quantity_raw,
        sm.movement_json #>> '{quantity_endOfMonth}' AS stock_ending_balance_raw
    FROM event_payload ep
    LEFT JOIN public.data_template dt
        ON dt.uid = ep.template_uid
    LEFT JOIN stock_movements sm
        ON ep.work_type = 'stock_consumption'
        AND ep.event_type = 'repeat'
        AND sm.movement_event_id = ep.event_id
),
parsed_values AS (
    SELECT
        fv.*,
        CASE
            WHEN fv.business_date_raw ~ '^\d{4}-\d{2}-\d{2}$'
                THEN fv.business_date_raw::date
        END AS business_date,
        CASE
            WHEN substring(fv.case_age_raw FROM 1 FOR 10) ~ '^\d{4}-\d{2}-\d{2}$'
                THEN substring(fv.case_age_raw FROM 1 FOR 10)::date
        END AS case_dob_date_for_derivation,
        CASE
            WHEN fv.awareness_lsm_raw ~ '^-?\d+(\.\d+)?$' THEN fv.awareness_lsm_raw::numeric
        END AS awareness_beneficiaries_lsm,
        CASE
            WHEN fv.awareness_itns_usage_raw ~ '^-?\d+(\.\d+)?$' THEN fv.awareness_itns_usage_raw::numeric
        END AS awareness_beneficiaries_itns_usage,
        CASE
            WHEN fv.awareness_malaria_transmission_raw ~ '^-?\d+(\.\d+)?$' THEN fv.awareness_malaria_transmission_raw::numeric
        END AS awareness_beneficiaries_malaria_transmission,
        CASE
            WHEN fv.case_prescribed_quantity_raw ~ '^-?\d+(\.\d+)?$' THEN fv.case_prescribed_quantity_raw::numeric
        END AS case_prescribed_quantity,
        CASE
            WHEN fv.stock_previous_balance_raw ~ '^-?\d+(\.\d+)?$' THEN fv.stock_previous_balance_raw::numeric
        END AS stock_previous_balance,
        CASE
            WHEN fv.stock_received_raw ~ '^-?\d+(\.\d+)?$' THEN fv.stock_received_raw::numeric
        END AS stock_received,
        CASE
            WHEN fv.stock_consumed_raw ~ '^-?\d+(\.\d+)?$' THEN fv.stock_consumed_raw::numeric
        END AS stock_consumed,
        CASE
            WHEN fv.stock_redistributed_raw ~ '^-?\d+(\.\d+)?$' THEN fv.stock_redistributed_raw::numeric
        END AS stock_redistributed,
        CASE
            WHEN fv.stock_lost_corrupt_raw ~ '^-?\d+(\.\d+)?$' THEN fv.stock_lost_corrupt_raw::numeric
        END AS stock_lost_corrupt,
        CASE
            WHEN fv.stock_stocktake_quantity_raw ~ '^-?\d+(\.\d+)?$' THEN fv.stock_stocktake_quantity_raw::numeric
        END AS stock_stocktake_quantity,
        CASE
            WHEN fv.stock_ending_balance_raw ~ '^-?\d+(\.\d+)?$' THEN fv.stock_ending_balance_raw::numeric
        END AS stock_ending_balance
    FROM form_values fv
),
quality_values AS (
    SELECT
        pv.*,
        CASE
            WHEN pv.business_date_raw IS NULL OR btrim(pv.business_date_raw) = '' THEN 'BLANK'
            WHEN pv.business_date IS NULL THEN 'UNPARSEABLE'
            WHEN pv.start_time IS NOT NULL
                 AND abs(pv.business_date - pv.start_time::date) > 31 THEN 'DATE_DIFF_GT_31D'
            WHEN pv.start_time IS NOT NULL
                 AND pv.business_date < pv.start_time::date THEN 'BEFORE_START_DATE'
            WHEN pv.start_time IS NOT NULL
                 AND pv.business_date > pv.start_time::date THEN 'AFTER_START_DATE'
            ELSE 'OK'
        END AS business_date_quality_flag,
        CASE
            WHEN pv.business_date IS NOT NULL AND pv.start_time IS NOT NULL
                THEN pv.business_date - pv.start_time::date
        END AS business_date_start_day_diff,
        CASE
            WHEN pv.work_type <> 'case_register' THEN NULL
            WHEN pv.case_age_raw IS NULL OR btrim(pv.case_age_raw) = '' THEN 'BLANK'
            WHEN pv.case_dob_date_for_derivation IS NULL THEN 'UNPARSEABLE_DOB'
            WHEN pv.business_date IS NULL THEN 'MISSING_VISIT_DATE'
            WHEN pv.case_dob_date_for_derivation > pv.business_date THEN 'DOB_AFTER_VISIT'
            WHEN pv.case_dob_date_for_derivation < DATE '1900-01-01' THEN 'DOB_BEFORE_1900'
            ELSE 'OK'
        END AS case_age_quality_flag,
        CASE
            WHEN pv.work_type = 'case_register'
             AND pv.case_dob_date_for_derivation IS NOT NULL
             AND pv.business_date IS NOT NULL
             AND pv.case_dob_date_for_derivation <= pv.business_date
             AND pv.case_dob_date_for_derivation >= DATE '1900-01-01'
                THEN date_part('year', age(pv.business_date, pv.case_dob_date_for_derivation))::integer
        END AS case_age_years_at_visit,
        CASE
            WHEN pv.work_type <> 'stock_consumption' THEN NULL
            WHEN pv.event_type = 'root' THEN 'ROOT_ROW'
            WHEN pv.event_type = 'repeat' AND pv.movement_event_id IS NULL THEN 'MISSING_MOVEMENT_PAYLOAD'
            WHEN pv.event_type = 'repeat' AND pv.movement_event_id IS NOT NULL THEN 'OK'
            ELSE 'UNEXPECTED_STOCK_EVENT_TYPE'
        END AS stock_payload_quality_flag,
        CASE
            WHEN pv.work_type <> 'stock_consumption' THEN NULL
            WHEN pv.event_type = 'root' THEN 'ROOT_ROW'
            WHEN pv.event_type = 'repeat' AND pv.movement_event_id IS NULL THEN 'MISSING_MOVEMENT_PAYLOAD'
            WHEN pv.stock_stocktake_quantity > 10000 THEN 'EXTREME_STOCKTAKE_GT_10000'
            ELSE 'OK'
        END AS stock_quantity_quality_flag,
        pv.work_type = 'stock_consumption'
            AND pv.stock_stocktake_quantity > 10000 AS stock_stocktake_extreme_flag
    FROM parsed_values pv
)
SELECT
    'datarun_public'::text AS source_system,
    'public.events'::text AS source_table,
    'public.events:' || qv.event_id AS source_row_id,
    qv.pivot_reference_table,
    qv.work_type,
    qv.event_type AS source_event_type,
    qv.event_id,
    qv.parent_event_id,
    qv.event_ce_id,
    qv.submission_id,
    qv.submission_uid,
    qv.submission_serial,
    qv.data_submission_id,
    qv.submission_status,
    qv.submission_deleted,
    qv.activity_uid,
    qv.template_uid,
    qv.template_code,
    qv.template_name,
    qv.submission_template_version_no,
    qv.submission_template_version_uid,
    qv.assignment_uid AS assigned_assignment_uid,
    r.assignment_scope_key,
    qv.team_uid AS chv_team_uid,
    COALESCE(r.chv_team_code, qv.submission_team_code, t.code) AS chv_team_code,
    COALESCE(r.chv_code_current, qv.submission_team_code, t.code) AS chv_code_current,
    r.chv_team_name,
    r.chv_team_disabled,
    r.team_user_count,
    r.team_activated_user_count,
    r.team_user_first_names AS chv_app_user_first_names,
    r.team_many_users_flag,
    qv.org_unit_uid AS catchment_org_unit_uid,
    COALESCE(r.catchment_org_unit_code, qv.submission_org_unit_code, ou.code) AS catchment_org_unit_code,
    COALESCE(r.catchment_org_unit_name, qv.submission_org_unit_name, ou.name) AS catchment_org_unit_name,
    r.catchment_org_unit_level,
    r.catchment_parent_org_unit_uid,
    r.catchment_parent_org_unit_code,
    r.catchment_parent_org_unit_name,
    r.catchment_parent_org_unit_level,
    r.district_org_unit_uid,
    r.district_org_unit_code,
    r.district_org_unit_name,
    r.governorate_org_unit_uid,
    r.governorate_org_unit_code,
    r.governorate_org_unit_name,
    qv.business_date,
    qv.business_date_source,
    qv.business_date_quality_flag,
    qv.business_date_start_day_diff,
    date_trunc('month', qv.business_date)::date AS business_month,
    cal.greg_year,
    cal.greg_month,
    cal.iso_year,
    cal.iso_week_no,
    cal.iso_week_start_date,
    cal.iso_week_end_date,
    qv.start_time,
    qv.created_at,
    qv.updated_at,
    qv.submission_creation_time,
    qv.submission_created_date,
    qv.submission_start_entry_time,
    qv.submission_finished_entry_time,
    qv.submission_last_modified_date,
    1::integer AS submitted_event_count,
    CASE WHEN qv.event_type = 'root' THEN 1 ELSE 0 END AS root_event_count,
    qv.work_type = 'awareness' AS awareness_row_flag,
    CASE WHEN qv.work_type = 'awareness' THEN 1 ELSE 0 END AS awareness_session_count,
    qv.awareness_topic_code,
    qv.awareness_beneficiaries_lsm,
    qv.awareness_beneficiaries_itns_usage,
    qv.awareness_beneficiaries_malaria_transmission,
    CASE
        WHEN qv.work_type = 'awareness' THEN
            COALESCE(qv.awareness_beneficiaries_lsm, 0)
          + COALESCE(qv.awareness_beneficiaries_itns_usage, 0)
          + COALESCE(qv.awareness_beneficiaries_malaria_transmission, 0)
    END AS awareness_beneficiaries_total,
    qv.work_type = 'case_register' AS case_row_flag,
    CASE WHEN qv.work_type = 'case_register' THEN 1 ELSE 0 END AS case_row_count,
    qv.case_gender_code,
    qv.case_pregnant_raw = 'true' AS case_pregnant_flag,
    qv.case_test_performed_code,
    qv.case_test_performed_code = 'yes' AS case_tested_flag,
    qv.case_test_performed_code = 'no' AS case_not_tested_flag,
    qv.case_test_result_code,
    qv.case_test_result_code = 'negative' AS case_test_negative_flag,
    qv.case_test_result_code IN ('pf', 'pv', 'mixed') AS case_positive_flag,
    qv.case_test_result_code = 'pf' AS case_positive_pf_flag,
    qv.case_test_result_code = 'pv' AS case_positive_pv_flag,
    qv.case_test_result_code = 'mixed' AS case_positive_mixed_flag,
    qv.case_severity_code,
    qv.case_severity_code = 'SIMPLE' AS case_simple_flag,
    qv.case_severity_code = 'SEVERE' AS case_severe_flag,
    qv.case_detection_type_code,
    qv.case_detection_type_code = 'ACTIVE' AS case_detection_active_flag,
    qv.case_detection_type_code = 'REACTIVE' AS case_detection_reactive_flag,
    qv.case_treatment_code,
    qv.case_management_type_code,
    qv.case_management_type_code = 'treatment' AS case_managed_treatment_flag,
    qv.case_management_type_code IN ('referral', 'referral_with_first_dose') AS case_referral_flag,
    qv.case_management_type_code = 'referral_with_first_dose' AS case_referral_with_first_dose_flag,
    qv.case_treatment_code IN ('act20', 'act40', 'act60', 'act80') AS case_medicine_given_flag,
    qv.case_treatment_code = 'stockout' AS case_treatment_stockout_flag,
    qv.case_prescribed_quantity,
    qv.case_age_quality_flag,
    qv.case_age_years_at_visit,
    CASE
        WHEN qv.case_age_years_at_visit < 1 THEN '<1y'
        WHEN qv.case_age_years_at_visit BETWEEN 1 AND 4 THEN '1-4y'
        WHEN qv.case_age_years_at_visit BETWEEN 5 AND 14 THEN '5-14y'
        WHEN qv.case_age_years_at_visit BETWEEN 15 AND 49 THEN '15-49y'
        WHEN qv.case_age_years_at_visit >= 50 THEN '50y+'
    END AS case_age_band,
    qv.case_age_years_at_visit < 5 AS case_under_5_flag,
    qv.work_type = 'stock_consumption' AS stock_row_flag,
    qv.work_type = 'stock_consumption' AND qv.event_type = 'root' AS stock_root_row_flag,
    qv.work_type = 'stock_consumption' AND qv.event_type = 'repeat' AS stock_repeat_row_flag,
    qv.work_type = 'stock_consumption' AND qv.event_type = 'root' AS stock_is_root_row,
    qv.work_type = 'stock_consumption' AND qv.event_type = 'repeat'
        AND qv.stock_commodity_code IS NOT NULL AS stock_is_commodity_row,
    CASE WHEN qv.work_type = 'stock_consumption' AND qv.event_type = 'root' THEN 1 ELSE 0 END AS stock_report_count,
    CASE WHEN qv.work_type = 'stock_consumption' AND qv.event_type = 'root' THEN 1 ELSE 0 END AS stock_root_row_count,
    CASE
        WHEN qv.work_type = 'stock_consumption'
         AND qv.event_type = 'repeat'
         AND qv.stock_commodity_code IS NOT NULL THEN 1
        ELSE 0
    END AS stock_commodity_row_count,
    qv.movement_event_id AS stock_movement_event_id,
    qv.movement_parent_event_id AS stock_movement_parent_event_id,
    qv.movement_index AS stock_movement_index,
    qv.stock_payload_quality_flag,
    qv.stock_quantity_quality_flag,
    qv.stock_stocktake_extreme_flag,
    qv.stock_commodity_code,
    qv.stock_commodity_code = 'mrdt_cassette' AS stock_is_rdt,
    qv.stock_commodity_code IN ('act20_tape', 'act40_tape', 'act60_tape', 'act80_tape') AS stock_is_act,
    qv.stock_previous_balance,
    qv.stock_received,
    qv.stock_consumed,
    qv.stock_redistributed,
    qv.stock_lost_corrupt,
    qv.stock_stocktake_quantity,
    qv.stock_ending_balance,
    date_trunc('month', qv.business_date)::date AS stock_report_month,
    r.assignment_scope_key IS NOT NULL AS roster_match_flag,
    qv.form_data_json IS NOT NULL AS data_submission_payload_present_flag,
    qv.work_type <> 'stock_consumption'
        OR qv.event_type = 'root'
        OR qv.movement_event_id IS NOT NULL AS stock_event_payload_match_flag,
    now() AS built_at
FROM quality_values qv
LEFT JOIN public.team t
    ON t.uid = qv.team_uid
LEFT JOIN public.org_unit ou
    ON ou.uid = qv.org_unit_uid
LEFT JOIN iccm_work.chv_assignment_roster r
    ON r.assignment_uid = qv.assignment_uid
    AND r.assignment_scope_type = 'assignment'
LEFT JOIN dims.dim_calendar cal
    ON cal.date_actual = qv.business_date;

CREATE UNIQUE INDEX chv_submitted_work_fact_event_uidx
    ON iccm_work.chv_submitted_work_fact (event_id);

CREATE UNIQUE INDEX chv_submitted_work_fact_source_row_uidx
    ON iccm_work.chv_submitted_work_fact (source_row_id);

CREATE INDEX chv_submitted_work_fact_work_date_idx
    ON iccm_work.chv_submitted_work_fact (work_type, business_date);

CREATE INDEX chv_submitted_work_fact_submission_idx
    ON iccm_work.chv_submitted_work_fact (submission_uid);

CREATE INDEX chv_submitted_work_fact_assignment_idx
    ON iccm_work.chv_submitted_work_fact (assigned_assignment_uid);

CREATE INDEX chv_submitted_work_fact_team_idx
    ON iccm_work.chv_submitted_work_fact (chv_team_uid);

CREATE INDEX chv_submitted_work_fact_catchment_idx
    ON iccm_work.chv_submitted_work_fact (catchment_org_unit_uid);

CREATE INDEX chv_submitted_work_fact_district_month_idx
    ON iccm_work.chv_submitted_work_fact (district_org_unit_uid, business_month);

CREATE INDEX chv_submitted_work_fact_quality_idx
    ON iccm_work.chv_submitted_work_fact (
        business_date_quality_flag,
        case_age_quality_flag,
        stock_payload_quality_flag,
        stock_quantity_quality_flag,
        roster_match_flag
    );

COMMENT ON TABLE iccm_work.chv_submitted_work_fact IS
    'Canonical ICCM/CHV submitted-work fact at public.events event grain, with selected case, awareness, and stock metrics extracted from data_submission.form_data.';

ANALYZE iccm_work.chv_submitted_work_fact;
