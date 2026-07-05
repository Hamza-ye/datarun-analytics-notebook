-- Build the ICCM direct CHV service metric period candidate.
--
-- Grain:
-- - one direct CHV/context/day/status row for awareness and case-register
--   service values.
--
-- Period source:
-- - awareness: submitted `sessiondate`.
-- - case register: submitted `visitdate`.
--
-- TFC responsibility is carried as checked context where a current target
-- relationship exists. TFC monthly report values are not mixed into this
-- direct CHV service metric surface.

\set ON_ERROR_STOP on

CREATE SCHEMA IF NOT EXISTS iccm_work;

DROP TABLE IF EXISTS iccm_work.iccm_service_metric_period;

CREATE TABLE iccm_work.iccm_service_metric_period AS
WITH service_source AS (
    SELECT *
    FROM iccm_work.iccm_observed_participation_context
    WHERE observed_lane = 'chv_direct_work'
      AND work_type IN ('awareness', 'case_register')
),
config AS (
    SELECT
        cec.canonical_element_id,
        max(COALESCE(cec.safe_name_override, cec.safe_name))
            FILTER (
                WHERE NOT COALESCE(cec.disabled, false)
                  AND cec.valid_to IS NULL
            ) AS output_safe_name
    FROM public.canonical_element_config cec
    GROUP BY cec.canonical_element_id
),
active_tall AS (
    SELECT
        s.observed_participation_context_key,
        tc.submission_uid,
        tc.instance_key,
        tc.canonical_element_id,
        tc.value_text,
        tc.value_number,
        tc.value_bool,
        tc.value_ref_uid
    FROM service_source s
    JOIN public.tall_canonical tc
        ON tc.submission_uid = s.submission_uid
       AND tc.activity_uid = s.activity_uid
       AND tc.template_uid = s.template_uid
    JOIN public.events e
        ON e.event_id = tc.instance_key
       AND e.submission_uid = tc.submission_uid
       AND e.activity_uid = tc.activity_uid
       AND e.template_uid = tc.template_uid
       AND e.deleted_at IS NULL
),
field_rows AS (
    SELECT
        at.observed_participation_context_key,
        COALESCE(cfg.output_safe_name, ce.safe_name) AS output_safe_name,
        at.value_text,
        at.value_number,
        at.value_bool,
        ov.code AS option_code,
        ov.name AS option_name
    FROM active_tall at
    LEFT JOIN public.canonical_element ce
        ON ce.id = at.canonical_element_id
    LEFT JOIN config cfg
        ON cfg.canonical_element_id = at.canonical_element_id
    LEFT JOIN public.option_value ov
        ON ov.uid = at.value_ref_uid
),
field_pivot AS (
    SELECT
        observed_participation_context_key,
        max(value_text) FILTER (WHERE output_safe_name = 'sessiondate')
            AS sessiondate_raw,
        max(value_text) FILTER (WHERE output_safe_name = 'visitdate')
            AS visitdate_raw,
        max(option_code) FILTER (WHERE output_safe_name = 'chv_session_type')
            AS awareness_topic_code,
        max(option_name) FILTER (WHERE output_safe_name = 'chv_session_type')
            AS awareness_topic_name,
        max(value_number) FILTER (
            WHERE output_safe_name = 'malaria_transmission_awareds'
        ) AS awareness_beneficiaries_malaria_transmission,
        max(value_number) FILTER (
            WHERE output_safe_name = 'itns_usage_awareds'
        ) AS awareness_beneficiaries_itns_usage,
        max(value_number) FILTER (
            WHERE output_safe_name = 'lsm_awareds'
        ) AS awareness_beneficiaries_lsm,
        max(value_text) FILTER (WHERE output_safe_name = 'age')
            AS case_age_raw,
        max(option_code) FILTER (WHERE output_safe_name = 'gender')
            AS case_gender_code,
        bool_or(value_bool) FILTER (WHERE output_safe_name = 'pregnant')
            AS case_pregnant_bool,
        max(option_code) FILTER (WHERE output_safe_name = 'is_test_preformed')
            AS case_test_performed_code,
        max(option_code) FILTER (WHERE output_safe_name = 'testresult')
            AS case_test_result_code,
        max(option_code) FILTER (WHERE output_safe_name = 'severity')
            AS case_severity_code,
        max(option_code) FILTER (WHERE output_safe_name = 'detectiontype')
            AS case_detection_type_code,
        max(option_code) FILTER (WHERE output_safe_name = 'treatment')
            AS case_treatment_code,
        max(option_code) FILTER (WHERE output_safe_name = 'chv_cm_type_no')
            AS case_management_type_code,
        max(value_number) FILTER (WHERE output_safe_name = 'prescribed_quantity')
            AS case_prescribed_quantity
    FROM field_rows
    GROUP BY observed_participation_context_key
),
tfc_responsibility AS (
    SELECT
        ai.chv_team_uid,
        min(ai.authority_input_key) AS tfc_authority_input_key,
        min(ai.authority_status) AS tfc_responsibility_status,
        min(ai.bridge_quality_status) AS tfc_responsibility_quality_status,
        min(ai.tfc_team_uid) AS tfc_team_uid,
        min(ai.tfc_team_code) AS tfc_team_code,
        min(ai.tfc_team_name) AS tfc_team_name,
        min(ai.tfc_app_user_first_names) AS tfc_app_user_first_names,
        min(ai.target_chv_org_unit_uid) AS tfc_target_chv_org_unit_uid,
        min(ai.target_chv_org_unit_code) AS tfc_target_chv_org_unit_code,
        min(ai.target_chv_org_unit_name) AS tfc_target_chv_org_unit_name,
        min(ai.target_parent_district_org_unit_code)
            AS tfc_target_parent_district_code,
        min(ai.target_parent_district_org_unit_name)
            AS tfc_target_parent_district_name,
        count(*) AS tfc_responsibility_rows,
        count(DISTINCT ai.tfc_team_uid) AS tfc_responsibility_team_count
    FROM iccm_work.iccm_tfc_chv_authority_input ai
    WHERE ai.chv_team_uid IS NOT NULL
      AND ai.authority_status IN ('valid', 'valid_with_warning')
    GROUP BY ai.chv_team_uid
),
district_context AS (
    SELECT
        ou.code AS district_code,
        min(ou.uid) AS district_org_unit_uid,
        min(ou.name) AS district_name,
        min(parent.uid) AS governorate_org_unit_uid,
        min(parent.code) AS governorate_code,
        min(parent.name) AS governorate_name
    FROM public.org_unit ou
    LEFT JOIN public.org_unit parent
        ON parent.id = ou.parent_id
    WHERE ou.level = 3
    GROUP BY ou.code
),
prepared AS (
    SELECT
        s.*,
        fp.sessiondate_raw,
        fp.visitdate_raw,
        CASE
            WHEN s.work_type = 'awareness' THEN fp.sessiondate_raw
            WHEN s.work_type = 'case_register' THEN fp.visitdate_raw
        END AS metric_date_raw,
        CASE
            WHEN s.work_type = 'awareness' THEN 'sessiondate'
            WHEN s.work_type = 'case_register' THEN 'visitdate'
        END AS metric_date_source_field,
        fp.awareness_topic_code,
        fp.awareness_topic_name,
        fp.awareness_beneficiaries_malaria_transmission,
        fp.awareness_beneficiaries_itns_usage,
        fp.awareness_beneficiaries_lsm,
        (
            COALESCE(fp.awareness_beneficiaries_malaria_transmission, 0)
            + COALESCE(fp.awareness_beneficiaries_itns_usage, 0)
            + COALESCE(fp.awareness_beneficiaries_lsm, 0)
        ) AS awareness_beneficiaries_total,
        fp.case_age_raw,
        CASE
            WHEN substring(fp.case_age_raw FROM 1 FOR 10) ~ '^\d{4}-\d{2}-\d{2}$'
                THEN substring(fp.case_age_raw FROM 1 FOR 10)::date
        END AS case_dob_date_for_derivation,
        fp.case_gender_code,
        COALESCE(fp.case_pregnant_bool, false) AS case_pregnant_flag,
        fp.case_test_performed_code,
        fp.case_test_result_code,
        fp.case_severity_code,
        fp.case_detection_type_code,
        fp.case_treatment_code,
        fp.case_management_type_code,
        fp.case_prescribed_quantity,
        tr.tfc_authority_input_key AS responsibility_tfc_authority_input_key,
        COALESCE(tr.tfc_responsibility_status, 'unresolved')
            AS responsibility_tfc_responsibility_status,
        COALESCE(
            tr.tfc_responsibility_quality_status,
            'unresolved_no_current_tfc_target'
        ) AS responsibility_tfc_responsibility_quality_status,
        tr.tfc_team_uid AS responsibility_tfc_team_uid,
        tr.tfc_team_code AS responsibility_tfc_team_code,
        tr.tfc_team_name AS responsibility_tfc_team_name,
        tr.tfc_app_user_first_names AS responsibility_tfc_app_user_first_names,
        tr.tfc_target_chv_org_unit_uid
            AS responsibility_tfc_target_chv_org_unit_uid,
        tr.tfc_target_chv_org_unit_code
            AS responsibility_tfc_target_chv_org_unit_code,
        tr.tfc_target_chv_org_unit_name
            AS responsibility_tfc_target_chv_org_unit_name,
        tr.tfc_target_parent_district_code
            AS responsibility_tfc_target_parent_district_code,
        tr.tfc_target_parent_district_name
            AS responsibility_tfc_target_parent_district_name,
        COALESCE(tr.tfc_responsibility_rows, 0)
            AS responsibility_tfc_responsibility_rows,
        COALESCE(tr.tfc_responsibility_team_count, 0)
            AS responsibility_tfc_responsibility_team_count,
        dc.district_org_unit_uid AS assignment_district_org_unit_uid,
        dc.governorate_org_unit_uid AS assignment_governorate_org_unit_uid,
        dc.governorate_code AS assignment_governorate_code,
        dc.governorate_name AS assignment_governorate_name,
        CASE
            WHEN s.work_type = 'case_register'
             AND substring(fp.case_age_raw FROM 1 FOR 10) ~ '^\d{4}-\d{2}-\d{2}$'
             AND (
                 substring(fp.case_age_raw FROM 1 FOR 10)::date
             ) <= (
                 CASE
                     WHEN substring(fp.visitdate_raw FROM 1 FOR 10)
                          ~ '^\d{4}-\d{2}-\d{2}$'
                         THEN substring(fp.visitdate_raw FROM 1 FOR 10)::date
                 END
             )
                THEN date_part(
                    'year',
                    age(
                        substring(fp.visitdate_raw FROM 1 FOR 10)::date,
                        substring(fp.case_age_raw FROM 1 FOR 10)::date
                    )
                )::integer
        END AS case_age_years_at_visit
    FROM service_source s
    LEFT JOIN field_pivot fp
        ON fp.observed_participation_context_key =
           s.observed_participation_context_key
    LEFT JOIN tfc_responsibility tr
        ON tr.chv_team_uid = s.observed_chv_team_uid
    LEFT JOIN district_context dc
        ON dc.district_code = s.observed_assignment_district_code
),
classified AS (
    SELECT
        p.*,
        NULLIF(btrim(p.metric_date_raw), '') AS metric_date_raw_clean,
        CASE
            WHEN substring(NULLIF(btrim(p.metric_date_raw), '') FROM 1 FOR 10)
                 ~ '^\d{4}-\d{2}-\d{2}$'
                THEN substring(NULLIF(btrim(p.metric_date_raw), '') FROM 1 FOR 10)::date
        END AS metric_date,
        CASE
            WHEN p.work_type <> 'case_register' THEN NULL
            WHEN p.case_age_raw IS NULL OR btrim(p.case_age_raw) = ''
                THEN 'missing'
            WHEN p.case_dob_date_for_derivation IS NULL
                THEN 'unparseable_dob'
            WHEN substring(NULLIF(btrim(p.visitdate_raw), '') FROM 1 FOR 10)
                 !~ '^\d{4}-\d{2}-\d{2}$'
                THEN 'missing_visit_date'
            WHEN p.case_dob_date_for_derivation >
                 substring(NULLIF(btrim(p.visitdate_raw), '') FROM 1 FOR 10)::date
                THEN 'dob_after_visit'
            WHEN p.case_dob_date_for_derivation < DATE '1900-01-01'
                THEN 'dob_before_1900'
            ELSE 'valid'
        END AS case_age_quality_status,
        CASE
            WHEN p.case_age_years_at_visit < 1 THEN '<1y'
            WHEN p.case_age_years_at_visit BETWEEN 1 AND 4 THEN '1-4y'
            WHEN p.case_age_years_at_visit BETWEEN 5 AND 14 THEN '5-14y'
            WHEN p.case_age_years_at_visit BETWEEN 15 AND 49 THEN '15-49y'
            WHEN p.case_age_years_at_visit >= 50 THEN '50y+'
        END AS case_age_band
    FROM prepared p
),
statused AS (
    SELECT
        c.*,
        CASE
            WHEN c.context_status = 'unresolved' THEN c.context_quality_status
            WHEN c.metric_date_raw_clean IS NULL
                THEN 'unresolved_missing_metric_date'
            WHEN c.metric_date IS NULL
                THEN 'unresolved_unparseable_metric_date'
            WHEN c.metric_date > current_date
                THEN 'valid_with_warning_metric_date_after_build_date'
            WHEN c.context_status = 'valid_with_warning'
                THEN c.context_quality_status
            ELSE 'valid'
        END AS service_metric_quality_status,
        CASE
            WHEN c.context_status = 'unresolved'
              OR c.metric_date_raw_clean IS NULL
              OR c.metric_date IS NULL
                THEN 'unresolved'
            WHEN c.metric_date > current_date
              OR c.context_status = 'valid_with_warning'
                THEN 'valid_with_warning'
            ELSE 'valid'
        END AS service_metric_status
    FROM classified c
),
aggregated AS (
    SELECT
        'day'::text AS period_type,
        metric_date AS period_start_date,
        metric_date AS period_end_date,
        observed_chv_team_uid,
        observed_chv_team_code,
        observed_chv_code_norm,
        observed_chv_team_name,
        observed_chv_app_user_first_names,
        assignment_uid,
        observed_chv_catchment_org_unit_uid,
        observed_chv_catchment_org_unit_code,
        observed_chv_catchment_org_unit_name,
        observed_assignment_district_code,
        observed_assignment_district_name,
        assignment_district_org_unit_uid,
        assignment_governorate_org_unit_uid,
        assignment_governorate_code,
        assignment_governorate_name,
        observed_chv_admin_district_code,
        observed_chv_admin_district_name,
        responsibility_tfc_authority_input_key AS tfc_authority_input_key,
        responsibility_tfc_responsibility_status
            AS tfc_responsibility_status,
        responsibility_tfc_responsibility_quality_status
            AS tfc_responsibility_quality_status,
        responsibility_tfc_team_uid AS tfc_team_uid,
        responsibility_tfc_team_code AS tfc_team_code,
        responsibility_tfc_team_name AS tfc_team_name,
        responsibility_tfc_app_user_first_names AS tfc_app_user_first_names,
        responsibility_tfc_target_chv_org_unit_uid
            AS tfc_target_chv_org_unit_uid,
        responsibility_tfc_target_chv_org_unit_code
            AS tfc_target_chv_org_unit_code,
        responsibility_tfc_target_chv_org_unit_name
            AS tfc_target_chv_org_unit_name,
        responsibility_tfc_target_parent_district_code
            AS tfc_target_parent_district_code,
        responsibility_tfc_target_parent_district_name
            AS tfc_target_parent_district_name,
        max(responsibility_tfc_responsibility_rows)::integer
            AS tfc_responsibility_rows,
        max(responsibility_tfc_responsibility_team_count)::integer
            AS tfc_responsibility_team_count,
        observed_status,
        observed_quality_status,
        context_status,
        context_quality_status,
        service_metric_status,
        service_metric_quality_status,
        metric_date_source_field,
        'submitted_activity_date_by_work_type'::text
            AS metric_date_source_policy,
        count(*)::integer AS source_work_item_count,
        count(DISTINCT submission_uid)::integer AS source_submission_count,
        count(*) FILTER (WHERE service_metric_status = 'unresolved')::integer
            AS unresolved_work_item_count,
        count(*) FILTER (
            WHERE service_metric_status = 'valid_with_warning'
        )::integer AS warning_work_item_count,
        count(*) FILTER (
            WHERE metric_date > current_date
        )::integer AS metric_date_after_build_date_count,
        count(*) FILTER (
            WHERE root_event_start_time IS NOT NULL
              AND abs(metric_date - root_event_start_time::date) > 31
        )::integer AS metric_date_entry_start_diff_gt_31_day_count,
        count(*) FILTER (
            WHERE root_event_start_time IS NOT NULL
              AND metric_date < root_event_start_time::date
        )::integer AS metric_date_before_entry_start_count,
        count(*) FILTER (
            WHERE root_event_start_time IS NOT NULL
              AND metric_date > root_event_start_time::date
        )::integer AS metric_date_after_entry_start_count,
        count(*) FILTER (
            WHERE service_metric_status IN ('valid', 'valid_with_warning')
        )::integer AS metric_value_work_item_count,
        count(*) FILTER (
            WHERE work_type = 'awareness'
              AND service_metric_status IN ('valid', 'valid_with_warning')
        )::integer AS awareness_event_count,
        count(DISTINCT submission_uid) FILTER (
            WHERE work_type = 'awareness'
              AND service_metric_status IN ('valid', 'valid_with_warning')
        )::integer AS awareness_submission_count,
        count(*) FILTER (
            WHERE work_type = 'awareness'
              AND service_metric_status IN ('valid', 'valid_with_warning')
        )::integer AS awareness_session_count,
        count(*) FILTER (
            WHERE work_type = 'awareness'
              AND awareness_topic_code = 'lsm'
              AND service_metric_status IN ('valid', 'valid_with_warning')
        )::integer AS awareness_lsm_session_count,
        count(*) FILTER (
            WHERE work_type = 'awareness'
              AND awareness_topic_code = 'itns_usage'
              AND service_metric_status IN ('valid', 'valid_with_warning')
        )::integer AS awareness_itns_usage_session_count,
        count(*) FILTER (
            WHERE work_type = 'awareness'
              AND awareness_topic_code = 'malarial_transmission'
              AND service_metric_status IN ('valid', 'valid_with_warning')
        )::integer AS awareness_malaria_transmission_session_count,
        COALESCE(sum(awareness_beneficiaries_total) FILTER (
            WHERE work_type = 'awareness'
              AND service_metric_status IN ('valid', 'valid_with_warning')
        ), 0)::numeric AS awareness_beneficiaries_total,
        COALESCE(sum(awareness_beneficiaries_lsm) FILTER (
            WHERE work_type = 'awareness'
              AND service_metric_status IN ('valid', 'valid_with_warning')
        ), 0)::numeric AS awareness_beneficiaries_lsm,
        COALESCE(sum(awareness_beneficiaries_itns_usage) FILTER (
            WHERE work_type = 'awareness'
              AND service_metric_status IN ('valid', 'valid_with_warning')
        ), 0)::numeric AS awareness_beneficiaries_itns_usage,
        COALESCE(sum(awareness_beneficiaries_malaria_transmission) FILTER (
            WHERE work_type = 'awareness'
              AND service_metric_status IN ('valid', 'valid_with_warning')
        ), 0)::numeric AS awareness_beneficiaries_malaria_transmission,
        count(*) FILTER (
            WHERE work_type = 'case_register'
              AND service_metric_status IN ('valid', 'valid_with_warning')
        )::integer AS case_event_count,
        count(DISTINCT submission_uid) FILTER (
            WHERE work_type = 'case_register'
              AND service_metric_status IN ('valid', 'valid_with_warning')
        )::integer AS case_submission_count,
        count(*) FILTER (
            WHERE work_type = 'case_register'
              AND service_metric_status IN ('valid', 'valid_with_warning')
        )::integer AS case_row_count,
        count(*) FILTER (
            WHERE work_type = 'case_register'
              AND lower(case_test_performed_code) = 'yes'
              AND service_metric_status IN ('valid', 'valid_with_warning')
        )::integer AS case_tested_count,
        count(*) FILTER (
            WHERE work_type = 'case_register'
              AND lower(case_test_performed_code) = 'no'
              AND service_metric_status IN ('valid', 'valid_with_warning')
        )::integer AS case_not_tested_count,
        count(*) FILTER (
            WHERE work_type = 'case_register'
              AND lower(case_test_result_code) = 'negative'
              AND service_metric_status IN ('valid', 'valid_with_warning')
        )::integer AS case_test_negative_count,
        count(*) FILTER (
            WHERE work_type = 'case_register'
              AND lower(case_test_result_code) IN ('pf', 'pv', 'mixed')
              AND service_metric_status IN ('valid', 'valid_with_warning')
        )::integer AS case_positive_count,
        count(*) FILTER (
            WHERE work_type = 'case_register'
              AND lower(case_test_result_code) = 'pf'
              AND service_metric_status IN ('valid', 'valid_with_warning')
        )::integer AS case_positive_pf_count,
        count(*) FILTER (
            WHERE work_type = 'case_register'
              AND lower(case_test_result_code) = 'pv'
              AND service_metric_status IN ('valid', 'valid_with_warning')
        )::integer AS case_positive_pv_count,
        count(*) FILTER (
            WHERE work_type = 'case_register'
              AND lower(case_test_result_code) = 'mixed'
              AND service_metric_status IN ('valid', 'valid_with_warning')
        )::integer AS case_positive_mixed_count,
        count(*) FILTER (
            WHERE work_type = 'case_register'
              AND case_severity_code = 'SIMPLE'
              AND service_metric_status IN ('valid', 'valid_with_warning')
        )::integer AS case_simple_count,
        count(*) FILTER (
            WHERE work_type = 'case_register'
              AND case_severity_code = 'SEVERE'
              AND service_metric_status IN ('valid', 'valid_with_warning')
        )::integer AS case_severe_count,
        count(*) FILTER (
            WHERE work_type = 'case_register'
              AND case_detection_type_code = 'ACTIVE'
              AND service_metric_status IN ('valid', 'valid_with_warning')
        )::integer AS case_detection_active_count,
        count(*) FILTER (
            WHERE work_type = 'case_register'
              AND case_detection_type_code = 'REACTIVE'
              AND service_metric_status IN ('valid', 'valid_with_warning')
        )::integer AS case_detection_reactive_count,
        count(*) FILTER (
            WHERE work_type = 'case_register'
              AND case_management_type_code = 'treatment'
              AND service_metric_status IN ('valid', 'valid_with_warning')
        )::integer AS case_managed_treatment_count,
        count(*) FILTER (
            WHERE work_type = 'case_register'
              AND case_management_type_code IN (
                  'referral',
                  'referral_with_first_dose'
              )
              AND service_metric_status IN ('valid', 'valid_with_warning')
        )::integer AS case_referral_count,
        count(*) FILTER (
            WHERE work_type = 'case_register'
              AND case_management_type_code = 'referral_with_first_dose'
              AND service_metric_status IN ('valid', 'valid_with_warning')
        )::integer AS case_referral_with_first_dose_count,
        count(*) FILTER (
            WHERE work_type = 'case_register'
              AND case_treatment_code IN ('act20', 'act40', 'act60', 'act80')
              AND service_metric_status IN ('valid', 'valid_with_warning')
        )::integer AS case_medicine_given_count,
        count(*) FILTER (
            WHERE work_type = 'case_register'
              AND case_treatment_code = 'stockout'
              AND service_metric_status IN ('valid', 'valid_with_warning')
        )::integer AS case_treatment_stockout_count,
        COALESCE(sum(case_prescribed_quantity) FILTER (
            WHERE work_type = 'case_register'
              AND service_metric_status IN ('valid', 'valid_with_warning')
        ), 0)::numeric AS case_prescribed_quantity,
        count(*) FILTER (
            WHERE work_type = 'case_register'
              AND case_pregnant_flag
              AND service_metric_status IN ('valid', 'valid_with_warning')
        )::integer AS case_pregnant_count,
        count(*) FILTER (
            WHERE work_type = 'case_register'
              AND case_gender_code = 'FEMALE'
              AND service_metric_status IN ('valid', 'valid_with_warning')
        )::integer AS case_female_count,
        count(*) FILTER (
            WHERE work_type = 'case_register'
              AND case_gender_code = 'MALE'
              AND service_metric_status IN ('valid', 'valid_with_warning')
        )::integer AS case_male_count,
        count(*) FILTER (
            WHERE work_type = 'case_register'
              AND case_age_quality_status = 'valid'
              AND service_metric_status IN ('valid', 'valid_with_warning')
        )::integer AS case_age_valid_count,
        count(*) FILTER (
            WHERE work_type = 'case_register'
              AND case_age_quality_status <> 'valid'
              AND service_metric_status IN ('valid', 'valid_with_warning')
        )::integer AS case_age_quality_issue_count,
        count(*) FILTER (
            WHERE work_type = 'case_register'
              AND case_age_years_at_visit < 5
              AND service_metric_status IN ('valid', 'valid_with_warning')
        )::integer AS case_under_5_count,
        count(*) FILTER (
            WHERE work_type = 'case_register'
              AND case_age_band = '<1y'
              AND service_metric_status IN ('valid', 'valid_with_warning')
        )::integer AS case_age_lt_1_count,
        count(*) FILTER (
            WHERE work_type = 'case_register'
              AND case_age_band = '1-4y'
              AND service_metric_status IN ('valid', 'valid_with_warning')
        )::integer AS case_age_1_4_count,
        count(*) FILTER (
            WHERE work_type = 'case_register'
              AND case_age_band = '5-14y'
              AND service_metric_status IN ('valid', 'valid_with_warning')
        )::integer AS case_age_5_14_count,
        count(*) FILTER (
            WHERE work_type = 'case_register'
              AND case_age_band = '15-49y'
              AND service_metric_status IN ('valid', 'valid_with_warning')
        )::integer AS case_age_15_49_count,
        count(*) FILTER (
            WHERE work_type = 'case_register'
              AND case_age_band = '50y+'
              AND service_metric_status IN ('valid', 'valid_with_warning')
        )::integer AS case_age_50_plus_count,
        min(metric_date) AS min_metric_date,
        max(metric_date) AS max_metric_date,
        min(root_event_start_time) AS min_root_event_start_time,
        max(root_event_start_time) AS max_root_event_start_time,
        min(submission_created_date) AS min_submission_created_date,
        max(submission_created_date) AS max_submission_created_date,
        min(submission_last_modified_date) AS min_submission_last_modified_date,
        max(submission_last_modified_date) AS max_submission_last_modified_date
    FROM statused
    GROUP BY
        metric_date,
        observed_chv_team_uid,
        observed_chv_team_code,
        observed_chv_code_norm,
        observed_chv_team_name,
        observed_chv_app_user_first_names,
        assignment_uid,
        observed_chv_catchment_org_unit_uid,
        observed_chv_catchment_org_unit_code,
        observed_chv_catchment_org_unit_name,
        observed_assignment_district_code,
        observed_assignment_district_name,
        assignment_district_org_unit_uid,
        assignment_governorate_org_unit_uid,
        assignment_governorate_code,
        assignment_governorate_name,
        observed_chv_admin_district_code,
        observed_chv_admin_district_name,
        responsibility_tfc_authority_input_key,
        responsibility_tfc_responsibility_status,
        responsibility_tfc_responsibility_quality_status,
        responsibility_tfc_team_uid,
        responsibility_tfc_team_code,
        responsibility_tfc_team_name,
        responsibility_tfc_app_user_first_names,
        responsibility_tfc_target_chv_org_unit_uid,
        responsibility_tfc_target_chv_org_unit_code,
        responsibility_tfc_target_chv_org_unit_name,
        responsibility_tfc_target_parent_district_code,
        responsibility_tfc_target_parent_district_name,
        observed_status,
        observed_quality_status,
        context_status,
        context_quality_status,
        service_metric_status,
        service_metric_quality_status,
        metric_date_source_field
)
SELECT
    md5(
        concat_ws(
            '|',
            'iccm_service_metric_period',
            COALESCE(period_type, '__NULL__'),
            COALESCE(period_start_date::text, '__NULL__'),
            COALESCE(observed_chv_team_uid, '__NULL__'),
            COALESCE(assignment_uid, '__NULL__'),
            COALESCE(observed_chv_catchment_org_unit_uid, '__NULL__'),
            COALESCE(tfc_authority_input_key, '__NULL__'),
            COALESCE(observed_status, '__NULL__'),
            COALESCE(context_status, '__NULL__'),
            COALESCE(service_metric_status, '__NULL__'),
            COALESCE(service_metric_quality_status, '__NULL__'),
            COALESCE(metric_date_source_field, '__NULL__')
        )
    ) AS service_metric_period_key,
    a.*,
    cal.greg_year,
    cal.greg_month,
    cal.iso_year,
    cal.iso_week_no,
    cal.iso_week_start_date,
    cal.iso_week_end_date,
    (case_row_count > 0) AS observed_case_activity_flag,
    (awareness_session_count > 0) AS observed_awareness_activity_flag,
    (case_row_count > 0 OR awareness_session_count > 0)
        AS observed_service_activity_flag,
    now() AS built_at
FROM aggregated a
LEFT JOIN dims.dim_calendar cal
    ON cal.date_actual = a.period_start_date;

CREATE UNIQUE INDEX iccm_service_metric_period_key_idx
    ON iccm_work.iccm_service_metric_period (service_metric_period_key);

CREATE UNIQUE INDEX iccm_service_metric_period_grain_idx
    ON iccm_work.iccm_service_metric_period (
        period_type,
        COALESCE(period_start_date, DATE '0001-01-01'),
        COALESCE(observed_chv_team_uid, '__NULL__'),
        COALESCE(assignment_uid, '__NULL__'),
        COALESCE(observed_chv_catchment_org_unit_uid, '__NULL__'),
        COALESCE(tfc_authority_input_key, '__NULL__'),
        observed_status,
        context_status,
        service_metric_status,
        service_metric_quality_status,
        metric_date_source_field
    );

CREATE INDEX iccm_service_metric_period_date_idx
    ON iccm_work.iccm_service_metric_period (
        period_start_date,
        service_metric_status
    );

CREATE INDEX iccm_service_metric_period_chv_idx
    ON iccm_work.iccm_service_metric_period (
        observed_chv_team_uid,
        period_start_date
    );

CREATE INDEX iccm_service_metric_period_district_idx
    ON iccm_work.iccm_service_metric_period (
        observed_assignment_district_code,
        period_start_date
    );

CREATE INDEX iccm_service_metric_period_tfc_idx
    ON iccm_work.iccm_service_metric_period (
        tfc_team_uid,
        period_start_date
    );

CREATE INDEX iccm_service_metric_period_status_idx
    ON iccm_work.iccm_service_metric_period (
        service_metric_status,
        context_status,
        tfc_responsibility_status
    );

COMMENT ON TABLE iccm_work.iccm_service_metric_period IS
    'Generated ICCM direct CHV service metric period candidate at CHV/context/day grain for awareness and case-register values. Period comes from submitted sessiondate/visitdate. TFC responsibility is context only; TFC monthly values, stock, completeness, denominators, and BI mart semantics are excluded.';

ANALYZE iccm_work.iccm_service_metric_period;
