-- Build the ICCM TFC monthly support metric period candidate.
--
-- Grain:
-- - one TFC target CHV / report month / status row.
--
-- Source role:
-- - TFC-submitted monthly support/reconciliation values.
-- - Not direct CHV-submitted service values.
-- - Not reporting completeness/readiness.

\set ON_ERROR_STOP on

CREATE SCHEMA IF NOT EXISTS iccm_work;

DROP TABLE IF EXISTS iccm_work.iccm_tfc_monthly_support_metric_period;

CREATE TABLE iccm_work.iccm_tfc_monthly_support_metric_period AS
WITH source_rows AS (
    SELECT *
    FROM iccm_work.iccm_observed_participation_context
    WHERE observed_lane = 'tfc_monthly_support'
      AND work_type = 'tfc_monthly_report'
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
        tc.value_bool
    FROM source_rows s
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
        at.value_bool
    FROM active_tall at
    LEFT JOIN public.canonical_element ce
        ON ce.id = at.canonical_element_id
    LEFT JOIN config cfg
        ON cfg.canonical_element_id = at.canonical_element_id
),
field_pivot AS (
    SELECT
        observed_participation_context_key,
        max(value_text) FILTER (WHERE output_safe_name = 'month')
            AS report_month_raw,
        max(value_number) FILTER (WHERE output_safe_name = 'probable_cases')
            AS probable_cases,
        max(value_number) FILTER (WHERE output_safe_name = 'mrdt_tested_cases')
            AS mrdt_tested_cases,
        max(value_number) FILTER (WHERE output_safe_name = 'pf_cases')
            AS pf_cases,
        max(value_number) FILTER (WHERE output_safe_name = 'pv_cases')
            AS pv_cases,
        max(value_number) FILTER (WHERE output_safe_name = 'mixed_cases')
            AS mixed_cases,
        max(value_number) FILTER (
            WHERE output_safe_name = 'simple_malaria_cases_tfc'
        ) AS simple_malaria_cases_tfc,
        max(value_number) FILTER (
            WHERE output_safe_name = 'severe_malaria_cases_tfc'
        ) AS severe_malaria_cases_tfc,
        max(value_number) FILTER (WHERE output_safe_name = 'treated_cases_tfc')
            AS treated_cases_tfc,
        max(value_number) FILTER (WHERE output_safe_name = 'referred_cases_tfc')
            AS referred_cases_tfc,
        max(value_number) FILTER (WHERE output_safe_name = 'mrdt_opening_tfc')
            AS mrdt_opening_tfc,
        max(value_number) FILTER (WHERE output_safe_name = 'mrdt_received_tfc')
            AS mrdt_received_tfc,
        max(value_number) FILTER (WHERE output_safe_name = 'mrdt_consumed_tfc')
            AS mrdt_consumed_tfc,
        max(value_number) FILTER (WHERE output_safe_name = 'mrdt_discarded_tfc')
            AS mrdt_discarded_tfc,
        max(value_number) FILTER (
            WHERE output_safe_name = 'mrdt_redistributed_tfc'
        ) AS mrdt_redistributed_tfc,
        max(value_number) FILTER (WHERE output_safe_name = 'mrdt_closing_tfc')
            AS mrdt_closing_tfc,
        bool_or(COALESCE(value_bool, false)) FILTER (
            WHERE output_safe_name = 'mrdt_stockout_tfc'
        ) AS mrdt_stockout_tfc,
        max(value_number) FILTER (WHERE output_safe_name = 'act_opening_tfc')
            AS act_opening_tfc,
        max(value_number) FILTER (WHERE output_safe_name = 'act_received_tfc')
            AS act_received_tfc,
        max(value_number) FILTER (WHERE output_safe_name = 'act_consumed_tfc')
            AS act_consumed_tfc,
        max(value_number) FILTER (WHERE output_safe_name = 'act_discarded_tfc')
            AS act_discarded_tfc,
        max(value_number) FILTER (
            WHERE output_safe_name = 'act_redistributed_tfc'
        ) AS act_redistributed_tfc,
        max(value_number) FILTER (WHERE output_safe_name = 'act_closing_tfc')
            AS act_closing_tfc,
        bool_or(COALESCE(value_bool, false)) FILTER (
            WHERE output_safe_name = 'act_stockout_tfc'
        ) AS act_stockout_tfc,
        max(value_number) FILTER (
            WHERE output_safe_name = 'lsm_educ_sessions'
        ) AS lsm_educ_sessions,
        max(value_number) FILTER (
            WHERE output_safe_name = 'lsm_educ_beneficiaries'
        ) AS lsm_educ_beneficiaries,
        max(value_number) FILTER (
            WHERE output_safe_name = 'itns_usage_educ_sessions'
        ) AS itns_usage_educ_sessions,
        max(value_number) FILTER (
            WHERE output_safe_name = 'itns_usage_educ_beneficiaries'
        ) AS itns_usage_educ_beneficiaries,
        max(value_number) FILTER (
            WHERE output_safe_name = 'malaria_transmission_educ_sessions'
        ) AS malaria_transmission_educ_sessions,
        max(value_number) FILTER (
            WHERE output_safe_name = 'malaria_transmission_educ_beneficiaries'
        ) AS malaria_transmission_educ_beneficiaries
    FROM field_rows
    GROUP BY observed_participation_context_key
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
        fp.report_month_raw,
        NULLIF(btrim(fp.report_month_raw), '') AS report_month_raw_clean,
        CASE
            WHEN substring(NULLIF(btrim(fp.report_month_raw), '') FROM 1 FOR 10)
                 ~ '^\d{4}-\d{2}-\d{2}$'
                THEN date_trunc(
                    'month',
                    substring(NULLIF(btrim(fp.report_month_raw), '') FROM 1 FOR 10)::date
                )::date
        END AS period_start_date,
        fp.probable_cases,
        fp.mrdt_tested_cases,
        fp.pf_cases,
        fp.pv_cases,
        fp.mixed_cases,
        fp.simple_malaria_cases_tfc,
        fp.severe_malaria_cases_tfc,
        fp.treated_cases_tfc,
        fp.referred_cases_tfc,
        fp.mrdt_opening_tfc,
        fp.mrdt_received_tfc,
        fp.mrdt_consumed_tfc,
        fp.mrdt_discarded_tfc,
        fp.mrdt_redistributed_tfc,
        fp.mrdt_closing_tfc,
        COALESCE(fp.mrdt_stockout_tfc, false) AS mrdt_stockout_tfc,
        fp.act_opening_tfc,
        fp.act_received_tfc,
        fp.act_consumed_tfc,
        fp.act_discarded_tfc,
        fp.act_redistributed_tfc,
        fp.act_closing_tfc,
        COALESCE(fp.act_stockout_tfc, false) AS act_stockout_tfc,
        fp.lsm_educ_sessions,
        fp.lsm_educ_beneficiaries,
        fp.itns_usage_educ_sessions,
        fp.itns_usage_educ_beneficiaries,
        fp.malaria_transmission_educ_sessions,
        fp.malaria_transmission_educ_beneficiaries,
        dc.district_org_unit_uid AS target_parent_district_org_unit_uid,
        dc.governorate_org_unit_uid AS target_governorate_org_unit_uid,
        dc.governorate_code AS target_governorate_code,
        dc.governorate_name AS target_governorate_name
    FROM source_rows s
    LEFT JOIN field_pivot fp
        ON fp.observed_participation_context_key =
           s.observed_participation_context_key
    LEFT JOIN district_context dc
        ON dc.district_code = s.target_parent_district_org_unit_code
),
statused AS (
    SELECT
        p.*,
        CASE
            WHEN p.context_status = 'unresolved'
                THEN p.context_quality_status
            WHEN p.report_month_raw_clean IS NULL
                THEN 'unresolved_missing_report_month'
            WHEN p.period_start_date IS NULL
                THEN 'unresolved_unparseable_report_month'
            WHEN p.period_start_date > date_trunc('month', current_date)::date
                THEN 'valid_with_warning_report_month_after_current_month'
            WHEN p.context_status = 'valid_with_warning'
                THEN p.context_quality_status
            ELSE 'valid'
        END AS support_metric_quality_status,
        CASE
            WHEN p.context_status = 'unresolved'
              OR p.report_month_raw_clean IS NULL
              OR p.period_start_date IS NULL
                THEN 'unresolved'
            WHEN p.period_start_date > date_trunc('month', current_date)::date
              OR p.context_status = 'valid_with_warning'
                THEN 'valid_with_warning'
            ELSE 'valid'
        END AS support_metric_status
    FROM prepared p
),
aggregated AS (
    SELECT
        'month'::text AS period_type,
        period_start_date,
        (period_start_date + INTERVAL '1 month - 1 day')::date
            AS period_end_date,
        tfc_authority_input_key,
        tfc_authority_status,
        tfc_bridge_quality_status,
        tfc_team_uid,
        tfc_team_code,
        tfc_team_name,
        tfc_app_user_first_names,
        target_chv_org_unit_uid,
        target_chv_org_unit_code,
        target_chv_org_unit_name,
        target_chv_code_norm,
        target_chv_team_uid,
        target_chv_team_code,
        target_chv_team_name,
        target_chv_admin_district_code,
        target_chv_admin_district_name,
        target_chv_admin_status,
        target_chv_admin_quality_status,
        target_chv_admin_identity_evidence_status,
        target_parent_district_org_unit_uid,
        target_parent_district_org_unit_code,
        target_parent_district_org_unit_name,
        target_governorate_org_unit_uid,
        target_governorate_code,
        target_governorate_name,
        observed_status,
        observed_quality_status,
        context_status,
        context_quality_status,
        support_metric_status,
        support_metric_quality_status,
        'month'::text AS metric_date_source_field,
        'submitted_tfc_month_field'::text AS metric_date_source_policy,
        count(*)::integer AS source_work_item_count,
        count(DISTINCT submission_uid)::integer AS source_submission_count,
        count(*) FILTER (WHERE support_metric_status = 'unresolved')::integer
            AS unresolved_work_item_count,
        count(*) FILTER (
            WHERE support_metric_status = 'valid_with_warning'
        )::integer AS warning_work_item_count,
        count(*) FILTER (
            WHERE period_start_date IS NOT NULL
        )::integer AS metric_value_work_item_count,
        count(*) FILTER (
            WHERE period_start_date > date_trunc('month', current_date)::date
        )::integer AS report_month_after_current_month_count,
        COALESCE(sum(probable_cases), 0)::numeric
            AS tfc_reported_probable_cases,
        COALESCE(sum(mrdt_tested_cases), 0)::numeric
            AS tfc_reported_mrdt_tested_cases,
        COALESCE(sum(pf_cases), 0)::numeric AS tfc_reported_pf_cases,
        COALESCE(sum(pv_cases), 0)::numeric AS tfc_reported_pv_cases,
        COALESCE(sum(mixed_cases), 0)::numeric AS tfc_reported_mixed_cases,
        COALESCE(sum(
            COALESCE(pf_cases, 0)
            + COALESCE(pv_cases, 0)
            + COALESCE(mixed_cases, 0)
        ), 0)::numeric AS tfc_reported_confirmed_positive_cases,
        COALESCE(sum(simple_malaria_cases_tfc), 0)::numeric
            AS tfc_reported_simple_malaria_cases,
        COALESCE(sum(severe_malaria_cases_tfc), 0)::numeric
            AS tfc_reported_severe_malaria_cases,
        COALESCE(sum(treated_cases_tfc), 0)::numeric
            AS tfc_reported_treated_cases,
        COALESCE(sum(referred_cases_tfc), 0)::numeric
            AS tfc_reported_referred_cases,
        COALESCE(sum(mrdt_opening_tfc), 0)::numeric
            AS tfc_reported_mrdt_opening,
        COALESCE(sum(mrdt_received_tfc), 0)::numeric
            AS tfc_reported_mrdt_received,
        COALESCE(sum(mrdt_consumed_tfc), 0)::numeric
            AS tfc_reported_mrdt_consumed,
        COALESCE(sum(mrdt_discarded_tfc), 0)::numeric
            AS tfc_reported_mrdt_discarded,
        COALESCE(sum(mrdt_redistributed_tfc), 0)::numeric
            AS tfc_reported_mrdt_redistributed,
        COALESCE(sum(mrdt_closing_tfc), 0)::numeric
            AS tfc_reported_mrdt_closing,
        count(*) FILTER (WHERE mrdt_stockout_tfc)::integer
            AS tfc_reported_mrdt_stockout_reports,
        bool_or(mrdt_stockout_tfc) AS tfc_reported_mrdt_stockout_any,
        COALESCE(sum(act_opening_tfc), 0)::numeric
            AS tfc_reported_act_opening,
        COALESCE(sum(act_received_tfc), 0)::numeric
            AS tfc_reported_act_received,
        COALESCE(sum(act_consumed_tfc), 0)::numeric
            AS tfc_reported_act_consumed,
        COALESCE(sum(act_discarded_tfc), 0)::numeric
            AS tfc_reported_act_discarded,
        COALESCE(sum(act_redistributed_tfc), 0)::numeric
            AS tfc_reported_act_redistributed,
        COALESCE(sum(act_closing_tfc), 0)::numeric
            AS tfc_reported_act_closing,
        count(*) FILTER (WHERE act_stockout_tfc)::integer
            AS tfc_reported_act_stockout_reports,
        bool_or(act_stockout_tfc) AS tfc_reported_act_stockout_any,
        COALESCE(sum(lsm_educ_sessions), 0)::numeric
            AS tfc_reported_lsm_education_sessions,
        COALESCE(sum(lsm_educ_beneficiaries), 0)::numeric
            AS tfc_reported_lsm_education_beneficiaries,
        COALESCE(sum(itns_usage_educ_sessions), 0)::numeric
            AS tfc_reported_itns_usage_education_sessions,
        COALESCE(sum(itns_usage_educ_beneficiaries), 0)::numeric
            AS tfc_reported_itns_usage_education_beneficiaries,
        COALESCE(sum(malaria_transmission_educ_sessions), 0)::numeric
            AS tfc_reported_malaria_transmission_education_sessions,
        COALESCE(sum(malaria_transmission_educ_beneficiaries), 0)::numeric
            AS tfc_reported_malaria_transmission_education_beneficiaries,
        min(period_start_date) AS min_report_month,
        max(period_start_date) AS max_report_month,
        min(root_event_start_time) AS min_root_event_start_time,
        max(root_event_start_time) AS max_root_event_start_time,
        min(submission_created_date) AS min_submission_created_date,
        max(submission_created_date) AS max_submission_created_date,
        min(submission_last_modified_date) AS min_submission_last_modified_date,
        max(submission_last_modified_date) AS max_submission_last_modified_date
    FROM statused
    GROUP BY
        period_start_date,
        tfc_authority_input_key,
        tfc_authority_status,
        tfc_bridge_quality_status,
        tfc_team_uid,
        tfc_team_code,
        tfc_team_name,
        tfc_app_user_first_names,
        target_chv_org_unit_uid,
        target_chv_org_unit_code,
        target_chv_org_unit_name,
        target_chv_code_norm,
        target_chv_team_uid,
        target_chv_team_code,
        target_chv_team_name,
        target_chv_admin_district_code,
        target_chv_admin_district_name,
        target_chv_admin_status,
        target_chv_admin_quality_status,
        target_chv_admin_identity_evidence_status,
        target_parent_district_org_unit_uid,
        target_parent_district_org_unit_code,
        target_parent_district_org_unit_name,
        target_governorate_org_unit_uid,
        target_governorate_code,
        target_governorate_name,
        observed_status,
        observed_quality_status,
        context_status,
        context_quality_status,
        support_metric_status,
        support_metric_quality_status
)
SELECT
    md5(
        concat_ws(
            '|',
            'iccm_tfc_monthly_support_metric_period',
            COALESCE(period_start_date::text, '__NULL__'),
            COALESCE(tfc_authority_input_key, '__NULL__'),
            COALESCE(tfc_team_uid, '__NULL__'),
            COALESCE(target_chv_code_norm, '__NULL__'),
            COALESCE(target_chv_team_uid, '__NULL__'),
            COALESCE(observed_status, '__NULL__'),
            COALESCE(context_status, '__NULL__'),
            COALESCE(support_metric_status, '__NULL__'),
            COALESCE(support_metric_quality_status, '__NULL__')
        )
    ) AS tfc_monthly_support_metric_period_key,
    a.*,
    cal.greg_year,
    cal.greg_month,
    cal.iso_year,
    cal.iso_week_no,
    cal.iso_week_start_date,
    cal.iso_week_end_date,
    now() AS built_at
FROM aggregated a
LEFT JOIN dims.dim_calendar cal
    ON cal.date_actual = a.period_start_date;

CREATE UNIQUE INDEX iccm_tfc_monthly_support_metric_period_key_idx
    ON iccm_work.iccm_tfc_monthly_support_metric_period (
        tfc_monthly_support_metric_period_key
    );

CREATE UNIQUE INDEX iccm_tfc_monthly_support_metric_period_grain_idx
    ON iccm_work.iccm_tfc_monthly_support_metric_period (
        COALESCE(period_start_date, DATE '0001-01-01'),
        COALESCE(tfc_authority_input_key, '__NULL__'),
        COALESCE(tfc_team_uid, '__NULL__'),
        COALESCE(target_chv_code_norm, '__NULL__'),
        COALESCE(target_chv_team_uid, '__NULL__'),
        observed_status,
        context_status,
        support_metric_status,
        support_metric_quality_status
    );

CREATE INDEX iccm_tfc_monthly_support_metric_period_month_idx
    ON iccm_work.iccm_tfc_monthly_support_metric_period (
        period_start_date,
        support_metric_status
    );

CREATE INDEX iccm_tfc_monthly_support_metric_period_tfc_idx
    ON iccm_work.iccm_tfc_monthly_support_metric_period (
        tfc_team_uid,
        period_start_date
    );

CREATE INDEX iccm_tfc_monthly_support_metric_period_target_idx
    ON iccm_work.iccm_tfc_monthly_support_metric_period (
        target_chv_team_uid,
        target_chv_code_norm,
        period_start_date
    );

CREATE INDEX iccm_tfc_monthly_support_metric_period_district_idx
    ON iccm_work.iccm_tfc_monthly_support_metric_period (
        target_parent_district_org_unit_code,
        period_start_date
    );

COMMENT ON TABLE iccm_work.iccm_tfc_monthly_support_metric_period IS
    'Generated ICCM TFC monthly support metric candidate at TFC target CHV and report-month grain. Values are TFC-reported support/reconciliation aggregates only; not direct CHV service metrics, completeness/readiness, stock ledger/custody, denominator, incidence, or BI mart.';

ANALYZE iccm_work.iccm_tfc_monthly_support_metric_period;
