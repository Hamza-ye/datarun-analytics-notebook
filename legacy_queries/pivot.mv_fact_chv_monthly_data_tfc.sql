-- pivot.mv_fact_chv_monthly_data_tfc source

CREATE MATERIALIZED VIEW pivot.mv_fact_chv_monthly_data_tfc
TABLESPACE pg_default
AS WITH assignments AS (
         SELECT DISTINCT ON (dim_assignment.org_unit_uid) dim_assignment.gov_uid,
            dim_assignment.gov_name,
            dim_assignment.district_uid,
            dim_assignment.district_name,
            dim_assignment.team_uid,
            dim_assignment.team_code,
            dim_assignment.org_unit_uid,
            SUBSTRING(dim_assignment.org_unit_code FROM 2) AS chv_code,
            dim_assignment.org_unit_name AS chv_name,
            dim_assignment.assigned_users AS assigned_user_name
           FROM dims.dim_assignment
          WHERE dim_assignment.activity_uid::text = 'XOfojOXGhhn'::text
          ORDER BY dim_assignment.org_unit_uid, dim_assignment.org_unit_name
        ), months AS (
         SELECT date_trunc('MONTH'::text, generate_series('2026-01-01'::date::timestamp with time zone, CURRENT_DATE::timestamp with time zone, '1 mon'::interval))::date AS month_date
        ), team_months AS (
         SELECT a.gov_uid,
            a.gov_name,
            a.district_uid,
            a.district_name,
            a.team_uid,
            a.team_code,
            a.org_unit_uid,
            a.chv_code,
            a.chv_name,
            a.assigned_user_name,
            m.month_date
           FROM assignments a
             CROSS JOIN months m
        ), tfc_chv_data AS (
         SELECT fact_chv_monthly_data_tfc.assigned_org_unit_uid,
            date_trunc('MONTH'::text, get_valid_date(fact_chv_monthly_data_tfc.month::text, fact_chv_monthly_data_tfc.submission_creation_time::timestamp with time zone))::date AS report_month,
            count(DISTINCT fact_chv_monthly_data_tfc.submission_uid) AS reports,
            sum(COALESCE(fact_chv_monthly_data_tfc.probable_cases, 0::numeric)) AS total_cases,
            sum(COALESCE(fact_chv_monthly_data_tfc.mrdt_tested_cases, 0::numeric)) AS tested_cases,
            sum(COALESCE(fact_chv_monthly_data_tfc.pf_cases, 0::numeric)) AS pf_cases,
            sum(COALESCE(fact_chv_monthly_data_tfc.pv_cases, 0::numeric)) AS pv_cases,
            sum(COALESCE(fact_chv_monthly_data_tfc.mixed_cases, 0::numeric)) AS mixed_cases,
            sum(COALESCE(fact_chv_monthly_data_tfc.simple_malaria_cases_tfc, 0::numeric)) AS simple_malaria_cases,
            sum(COALESCE(fact_chv_monthly_data_tfc.severe_malaria_cases_tfc, 0::numeric)) AS severe_malaria_cases,
            sum(COALESCE(fact_chv_monthly_data_tfc.treated_cases_tfc, 0::numeric)) AS treated_cases,
            sum(COALESCE(fact_chv_monthly_data_tfc.referred_cases_tfc, 0::numeric)) AS referred_cases,
            sum(COALESCE(fact_chv_monthly_data_tfc.lsm_educ_sessions, 0::numeric)) AS lsm_educ_sessions,
            sum(COALESCE(fact_chv_monthly_data_tfc.lsm_educ_beneficiaries, 0::numeric)) AS lsm_educ_beneficiaries,
            sum(COALESCE(fact_chv_monthly_data_tfc.itns_usage_educ_sessions, 0::numeric)) AS itns_usage_educ_sessions,
            sum(COALESCE(fact_chv_monthly_data_tfc.itns_usage_educ_beneficiaries, 0::numeric)) AS itns_usage_educ_beneficiaries,
            sum(COALESCE(fact_chv_monthly_data_tfc.malaria_transmission_educ_sessions, 0::numeric)) AS malaria_transmission_educ_sessions,
            sum(COALESCE(fact_chv_monthly_data_tfc.malaria_transmission_educ_beneficiaries, 0::numeric)) AS malaria_transmission_educ_beneficiaries,
            sum(COALESCE(fact_chv_monthly_data_tfc.act_closing_tfc, 0::numeric)) AS act_closing,
            sum(COALESCE(fact_chv_monthly_data_tfc.act_opening_tfc, 0::numeric)) AS act_opening,
            sum(COALESCE(fact_chv_monthly_data_tfc.act_consumed_tfc, 0::numeric)) AS act_consumed,
            sum(COALESCE(fact_chv_monthly_data_tfc.act_received_tfc, 0::numeric)) AS act_received,
            sum(COALESCE(fact_chv_monthly_data_tfc.act_redistributed_tfc, 0::numeric)) AS act_redistributed,
            sum(COALESCE(fact_chv_monthly_data_tfc.act_discarded_tfc, 0::numeric)) AS act_discarded,
            sum(
                CASE
                    WHEN fact_chv_monthly_data_tfc.act_stockout_tfc = true THEN 1
                    ELSE 0
                END) AS act_stockout,
            sum(COALESCE(fact_chv_monthly_data_tfc.mrdt_closing_tfc, 0::numeric)) AS mrdt_closing,
            sum(COALESCE(fact_chv_monthly_data_tfc.mrdt_opening_tfc, 0::numeric)) AS mrdt_opening,
            sum(COALESCE(fact_chv_monthly_data_tfc.mrdt_consumed_tfc, 0::numeric)) AS mrdt_consumed,
            sum(COALESCE(fact_chv_monthly_data_tfc.mrdt_received_tfc, 0::numeric)) AS mrdt_received,
            sum(COALESCE(fact_chv_monthly_data_tfc.mrdt_redistributed_tfc, 0::numeric)) AS mrdt_redistributed,
            sum(COALESCE(fact_chv_monthly_data_tfc.mrdt_discarded_tfc, 0::numeric)) AS mrdt_discarded,
            sum(
                CASE
                    WHEN fact_chv_monthly_data_tfc.mrdt_stockout_tfc = true THEN 1
                    ELSE 0
                END) AS mrdt_stockout
           FROM pivot.fact_chv_monthly_data_tfc
          GROUP BY fact_chv_monthly_data_tfc.assigned_org_unit_uid, (date_trunc('MONTH'::text, get_valid_date(fact_chv_monthly_data_tfc.month::text, fact_chv_monthly_data_tfc.submission_creation_time::timestamp with time zone))::date)
        )
 SELECT tm.team_uid,
    tm.gov_name,
    tm.district_name,
    tm.org_unit_uid,
    tm.team_code,
    tm.chv_code,
    tm.assigned_user_name,
    tm.month_date AS tx_month,
    tm.chv_name,
    COALESCE(c.reports, 0::bigint) AS total_reports,
    COALESCE(c.total_cases, 0::numeric) AS total_cases,
    COALESCE(c.tested_cases, 0::numeric) AS tested_cases,
    COALESCE(c.pf_cases, 0::numeric) AS pf_cases,
    COALESCE(c.pv_cases, 0::numeric) AS pv_cases,
    COALESCE(c.mixed_cases, 0::numeric) AS mixed_cases,
    COALESCE(c.simple_malaria_cases, 0::numeric) AS simple_malaria_cases,
    COALESCE(c.severe_malaria_cases, 0::numeric) AS severe_malaria_cases,
    COALESCE(c.treated_cases, 0::numeric) AS treated_cases,
    COALESCE(c.referred_cases, 0::numeric) AS referred_cases,
    COALESCE(c.itns_usage_educ_sessions, 0::numeric) AS itns_usage_sessions,
    COALESCE(c.itns_usage_educ_beneficiaries, 0::numeric) AS itns_usage_awareds,
    COALESCE(c.lsm_educ_sessions, 0::numeric) AS lsm_sessions,
    COALESCE(c.lsm_educ_beneficiaries, 0::numeric) AS lsm_awareds,
    COALESCE(c.malaria_transmission_educ_sessions, 0::numeric) AS malaria_transmission_sessions,
    COALESCE(c.malaria_transmission_educ_beneficiaries, 0::numeric) AS malaria_transmission_awareds,
    COALESCE(c.mrdt_closing, 0::numeric) AS mrdt_closing,
    COALESCE(c.mrdt_discarded, 0::numeric) AS mrdt_discarded,
    COALESCE(c.mrdt_consumed, 0::numeric) AS mrdt_consumed,
    COALESCE(c.mrdt_opening, 0::numeric) AS mrdt_opening,
    COALESCE(c.mrdt_received, 0::numeric) AS mrdt_received,
    COALESCE(c.mrdt_redistributed, 0::numeric) AS mrdt_redistributed,
    COALESCE(c.act_closing, 0::numeric) AS act_closing,
    COALESCE(c.act_discarded, 0::numeric) AS act_discarded,
    COALESCE(c.act_consumed, 0::numeric) AS act_consumed,
    COALESCE(c.act_opening, 0::numeric) AS act_opening,
    COALESCE(c.act_received, 0::numeric) AS act_received,
    COALESCE(c.act_redistributed, 0::numeric) AS act_redistributed,
    COALESCE(c.act_stockout, 0::bigint) AS act_stockout,
    COALESCE(c.mrdt_stockout, 0::bigint) AS mrdt_stockout
   FROM team_months tm
     LEFT JOIN tfc_chv_data c ON tm.org_unit_uid::text = c.assigned_org_unit_uid::text AND tm.month_date = c.report_month
WITH DATA;

-- View indexes:
CREATE INDEX idx_mv_fact_chv_monthly_data_tfc_cases ON pivot.mv_fact_chv_monthly_data_tfc USING btree (total_cases DESC);
CREATE INDEX idx_mv_fact_chv_monthly_data_tfc_coverage_metrics ON pivot.mv_fact_chv_monthly_data_tfc USING btree (tx_month, total_cases);
CREATE INDEX idx_mv_fact_chv_monthly_data_tfc_district ON pivot.mv_fact_chv_monthly_data_tfc USING btree (district_name);
CREATE INDEX idx_mv_fact_chv_monthly_data_tfc_district_month ON pivot.mv_fact_chv_monthly_data_tfc USING btree (district_name, tx_month);
CREATE INDEX idx_mv_fact_chv_monthly_data_tfc_district_month_composite ON pivot.mv_fact_chv_monthly_data_tfc USING btree (district_name, tx_month, chv_code);
CREATE INDEX idx_mv_fact_chv_monthly_data_tfc_gov ON pivot.mv_fact_chv_monthly_data_tfc USING btree (gov_name);
CREATE INDEX idx_mv_fact_chv_monthly_data_tfc_gov_month ON pivot.mv_fact_chv_monthly_data_tfc USING btree (gov_name, tx_month);
CREATE INDEX idx_mv_fact_chv_monthly_data_tfc_month ON pivot.mv_fact_chv_monthly_data_tfc USING btree (tx_month);
CREATE INDEX idx_mv_fact_chv_monthly_data_tfc_team ON pivot.mv_fact_chv_monthly_data_tfc USING btree (chv_code);
CREATE UNIQUE INDEX idx_mv_fact_chv_monthly_data_tfc_unique ON pivot.mv_fact_chv_monthly_data_tfc USING btree (org_unit_uid, tx_month);