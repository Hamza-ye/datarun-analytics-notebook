-- Build the ICCM/CHV monthly TFC support fact.
--
-- This is a support/reconciliation lane. It is not the source of current CHV
-- daily work activity.
-- Grain: monthly TFC submission + target CHV org unit.

CREATE SCHEMA IF NOT EXISTS iccm_work;

DROP TABLE IF EXISTS iccm_work.chv_monthly_tfc_support_fact;

CREATE TABLE iccm_work.chv_monthly_tfc_support_fact AS
WITH roster_by_code AS (
    SELECT
        chv_code_current AS target_chv_code_norm,
        min(team_user_first_names) AS chv_app_user_first_names,
        count(DISTINCT chv_team_uid) AS current_roster_team_count,
        count(DISTINCT assignment_uid) FILTER (WHERE assignment_uid IS NOT NULL) AS current_roster_assignment_count,
        count(DISTINCT catchment_org_unit_uid) FILTER (WHERE catchment_org_unit_uid IS NOT NULL) AS current_roster_catchment_count,
        min(chv_team_uid) AS current_chv_team_uid,
        min(chv_team_code) AS current_chv_team_code,
        min(chv_team_name) AS current_chv_team_name,
        string_agg(DISTINCT catchment_org_unit_code, ' | ' ORDER BY catchment_org_unit_code)
            FILTER (WHERE catchment_org_unit_code IS NOT NULL) AS current_catchment_org_unit_codes,
        string_agg(DISTINCT district_org_unit_code, ' | ' ORDER BY district_org_unit_code)
            FILTER (WHERE district_org_unit_code IS NOT NULL) AS current_district_org_unit_codes,
        string_agg(DISTINCT district_org_unit_name, ' | ' ORDER BY district_org_unit_name)
            FILTER (WHERE district_org_unit_name IS NOT NULL) AS current_district_org_unit_names
    FROM iccm_work.chv_assignment_roster
    WHERE chv_code_current IS NOT NULL
    GROUP BY chv_code_current
),
base AS (
    SELECT
        t.*,
        regexp_replace(t.assigned_org_unit_code, '[^0-9]', '', 'g') AS target_chv_code_digits,
        CASE
            WHEN regexp_replace(t.assigned_org_unit_code, '[^0-9]', '', 'g') LIKE '9%'
                THEN substr(regexp_replace(t.assigned_org_unit_code, '[^0-9]', '', 'g'), 2)
            ELSE regexp_replace(t.assigned_org_unit_code, '[^0-9]', '', 'g')
        END AS target_chv_code_norm,
        CASE
            WHEN t.month ~ '^\d{4}-\d{2}-\d{2}$' THEN t.month::date
        END AS business_date
    FROM pivot.fact_chv_monthly_data_tfc t
    WHERE t.activity_uid = 'XOfojOXGhhn'
),
parsed AS (
    SELECT
        b.*,
        date_trunc('month', b.business_date)::date AS business_month,
        CASE
            WHEN b.month IS NULL OR btrim(b.month) = '' THEN 'BLANK'
            WHEN b.business_date IS NULL THEN 'UNPARSEABLE'
            ELSE 'OK'
        END AS business_date_quality_flag,
        CASE
            WHEN b.business_date IS NOT NULL AND b.start_time IS NOT NULL
                THEN b.business_date - b.start_time::date
        END AS business_date_start_day_diff
    FROM base b
)
SELECT
    'pivot'::text AS source_system,
    'pivot.fact_chv_monthly_data_tfc'::text AS source_table,
    'pivot.fact_chv_monthly_data_tfc:' || p.submission_uid || ':' || p.assigned_org_unit_uid AS source_row_id,
    p.event_id,
    p.submission_uid,
    p.submission_serial,
    p.event_name,
    p.event_type,
    p.activity_uid,
    p.template_uid,
    p.activity_name,
    p.assigned_team_uid AS coordinator_team_uid,
    p.assigned_team_code AS coordinator_team_code,
    p.assigned_users AS coordinator_users,
    p.assigned_assignment_uid AS coordinator_assignment_uid,
    p.assigned_org_unit_uid AS target_chv_org_unit_uid,
    p.assigned_org_unit_code AS target_chv_org_unit_code,
    p.assigned_org_unit_name AS target_chv_org_unit_name,
    p.target_chv_code_norm,
    p.assigned_org_unit_district AS target_source_district_name,
    p.assigned_org_unit_gov AS target_source_governorate_name,
    r.chv_app_user_first_names as target_chv_app_user_first_names,
    r.current_chv_team_uid AS target_current_chv_team_uid,
    r.current_chv_team_code AS target_current_chv_team_code,
    r.current_chv_team_name AS target_current_chv_team_name,
    COALESCE(r.current_roster_team_count, 0) AS target_current_roster_team_count,
    COALESCE(r.current_roster_assignment_count, 0) AS target_current_roster_assignment_count,
    COALESCE(r.current_roster_catchment_count, 0) AS target_current_roster_catchment_count,
    r.current_catchment_org_unit_codes AS target_current_catchment_org_unit_codes,
    r.current_district_org_unit_codes AS target_current_district_org_unit_codes,
    r.current_district_org_unit_names AS target_current_district_org_unit_names,
    r.target_chv_code_norm IS NOT NULL AS target_current_roster_match_flag,
    p.business_date,
    p.business_month,
    'form:month'::text AS business_date_source,
    p.business_date_quality_flag,
    p.business_date_start_day_diff,
    cal.greg_year,
    cal.greg_month,
    cal.iso_year,
    cal.iso_week_no,
    cal.iso_week_start_date,
    p.start_time,
    p.created_at,
    p.updated_at,
    p.submission_creation_time,
    p.created_by_user,
    1::integer AS support_report_count,
    p.probable_cases,
    p.mrdt_tested_cases,
    p.pf_cases,
    p.pv_cases,
    p.mixed_cases,
    COALESCE(p.pf_cases, 0) + COALESCE(p.pv_cases, 0) + COALESCE(p.mixed_cases, 0)
        AS confirmed_positive_cases,
    p.simple_malaria_cases_tfc,
    p.severe_malaria_cases_tfc,
    p.treated_cases_tfc,
    p.referred_cases_tfc,
    p.mrdt_opening_tfc,
    p.mrdt_received_tfc,
    p.mrdt_consumed_tfc,
    p.mrdt_discarded_tfc,
    p.mrdt_redistributed_tfc,
    p.mrdt_closing_tfc,
    p.mrdt_stockout_tfc,
    p.act_opening_tfc,
    p.act_received_tfc,
    p.act_consumed_tfc,
    p.act_discarded_tfc,
    p.act_redistributed_tfc,
    p.act_closing_tfc,
    p.act_stockout_tfc,
    p.lsm_educ_sessions,
    p.lsm_educ_beneficiaries,
    p.itns_usage_educ_sessions,
    p.itns_usage_educ_beneficiaries,
    p.malaria_transmission_educ_sessions,
    p.malaria_transmission_educ_beneficiaries,
    COALESCE(p.lsm_educ_sessions, 0)
      + COALESCE(p.itns_usage_educ_sessions, 0)
      + COALESCE(p.malaria_transmission_educ_sessions, 0) AS education_sessions_total,
    COALESCE(p.lsm_educ_beneficiaries, 0)
      + COALESCE(p.itns_usage_educ_beneficiaries, 0)
      + COALESCE(p.malaria_transmission_educ_beneficiaries, 0) AS education_beneficiaries_total,
    now() AS built_at
FROM parsed p
LEFT JOIN roster_by_code r
    ON r.target_chv_code_norm = p.target_chv_code_norm
LEFT JOIN dims.dim_calendar cal
    ON cal.date_actual = p.business_date;

CREATE UNIQUE INDEX chv_monthly_tfc_support_fact_source_row_uidx
    ON iccm_work.chv_monthly_tfc_support_fact (source_row_id);

CREATE UNIQUE INDEX chv_monthly_tfc_support_fact_grain_uidx
    ON iccm_work.chv_monthly_tfc_support_fact (
        submission_uid,
        target_chv_org_unit_uid
    );

CREATE INDEX chv_monthly_tfc_support_fact_month_idx
    ON iccm_work.chv_monthly_tfc_support_fact (business_month);

CREATE INDEX chv_monthly_tfc_support_fact_target_idx
    ON iccm_work.chv_monthly_tfc_support_fact (target_chv_code_norm, business_month);

CREATE INDEX chv_monthly_tfc_support_fact_coordinator_idx
    ON iccm_work.chv_monthly_tfc_support_fact (coordinator_team_uid, business_month);

COMMENT ON TABLE iccm_work.chv_monthly_tfc_support_fact IS
    'ICCM/CHV monthly TFC district/coordinator support fact at submission + target CHV org-unit grain. Not the source of current CHV daily work activity.';

ANALYZE iccm_work.chv_monthly_tfc_support_fact;
