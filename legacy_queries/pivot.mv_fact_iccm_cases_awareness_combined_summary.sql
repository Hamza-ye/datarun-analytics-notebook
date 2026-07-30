-- pivot.mv_fact_iccm_cases_awareness_combined_summary source

CREATE MATERIALIZED VIEW pivot.mv_fact_iccm_cases_awareness_combined_summary
TABLESPACE pg_default
AS WITH assignments AS (
         SELECT DISTINCT ON (dim_assignment.team_uid) dim_assignment.gov_uid,
            dim_assignment.gov_name,
            dim_assignment.district_uid,
            dim_assignment.district_name,
            dim_assignment.team_uid,
            dim_assignment.team_code,
            dim_assignment.assigned_users AS assigned_user_name
           FROM dims.dim_assignment
          WHERE dim_assignment.activity_uid::text = 'ukOZze4TzAU'::text
          ORDER BY dim_assignment.team_uid, dim_assignment.assigned_users
        ), months AS (
         SELECT date_trunc('month'::text, generate_series('2026-01-01'::date::timestamp with time zone, CURRENT_DATE::timestamp with time zone, '1 mon'::interval))::date AS month_date
        ), case_data AS (
         SELECT fact_iccm_cases_register.assigned_team_uid,
            fact_iccm_cases_register.is_test_preformed,
            fact_iccm_cases_register.testresult,
            fact_iccm_cases_register.severity,
            fact_iccm_cases_register.chv_cm_type_no,
            fact_iccm_cases_register.prescribed_quantity,
            fact_iccm_cases_register.treatment,
            fact_iccm_cases_register.event_id AS case_id,
            date_trunc('month'::text, get_valid_date(fact_iccm_cases_register.visitdate::text, fact_iccm_cases_register.submission_creation_time::timestamp with time zone))::date AS visit_month
           FROM pivot.fact_iccm_cases_register
        ), awareness_data AS (
         SELECT fact_iccm_awarness_sessions.assigned_team_uid,
            fact_iccm_awarness_sessions.chv_session_type,
            fact_iccm_awarness_sessions.lsm_awareds,
            fact_iccm_awarness_sessions.itns_usage_awareds,
            fact_iccm_awarness_sessions.malaria_transmission_awareds,
            fact_iccm_awarness_sessions.event_id AS session_id,
            date_trunc('month'::text, get_valid_date(fact_iccm_awarness_sessions.sessiondate::text, fact_iccm_awarness_sessions.submission_creation_time::timestamp with time zone))::date AS session_month
           FROM pivot.fact_iccm_awarness_sessions
        ), stock_data AS (
         WITH ranked_stock AS (
                 SELECT fact_iccm_stock_consumption.assigned_team_uid,
                    date_trunc('month'::text, get_valid_date(fact_iccm_stock_consumption.month::text, fact_iccm_stock_consumption.submission_creation_time::timestamp with time zone))::date AS entry_month,
                    fact_iccm_stock_consumption.submission_uid,
                        CASE
                            WHEN fact_iccm_stock_consumption.amd_iccm::text ~~ 'act%'::text THEN 'ACT'::character varying
                            WHEN fact_iccm_stock_consumption.amd_iccm::text ~~ 'mrdt%'::text THEN 'MRDT'::character varying
                            WHEN fact_iccm_stock_consumption.amd_iccm IS NULL OR fact_iccm_stock_consumption.amd_iccm::text = ''::text THEN 'MISSING'::character varying
                            ELSE fact_iccm_stock_consumption.amd_iccm
                        END AS stock_category,
                        CASE
                            WHEN fact_iccm_stock_consumption.amd_iccm::text ~ '^act(20|40|60|80)'::text THEN upper("substring"(fact_iccm_stock_consumption.amd_iccm::text, 1, 5))::character varying
                            WHEN fact_iccm_stock_consumption.amd_iccm::text ~~ 'mrdt%'::text THEN 'MRDT'::character varying
                            WHEN fact_iccm_stock_consumption.amd_iccm IS NULL OR fact_iccm_stock_consumption.amd_iccm::text = ''::text THEN 'MISSING'::character varying
                            ELSE fact_iccm_stock_consumption.amd_iccm
                        END AS stock_item,
                    COALESCE(fact_iccm_stock_consumption.stocktake_quantity, 0::numeric) AS stocktake_quantity,
                    row_number() OVER (PARTITION BY fact_iccm_stock_consumption.assigned_team_uid, (date_trunc('month'::text, get_valid_date(fact_iccm_stock_consumption.month::text, fact_iccm_stock_consumption.submission_creation_time::timestamp with time zone))), fact_iccm_stock_consumption.amd_iccm ORDER BY fact_iccm_stock_consumption.submission_creation_time DESC) AS rn
                   FROM pivot.fact_iccm_stock_consumption
                )
         SELECT ranked_stock.assigned_team_uid,
            ranked_stock.entry_month,
            count(DISTINCT ranked_stock.submission_uid) AS stock_reports,
            sum(
                CASE
                    WHEN ranked_stock.stock_item::text = 'ACT20'::text AND ranked_stock.rn = 1 THEN ranked_stock.stocktake_quantity
                    ELSE 0::numeric
                END) AS act20_balance,
            sum(
                CASE
                    WHEN ranked_stock.stock_item::text = 'ACT40'::text AND ranked_stock.rn = 1 THEN ranked_stock.stocktake_quantity
                    ELSE 0::numeric
                END) AS act40_balance,
            sum(
                CASE
                    WHEN ranked_stock.stock_item::text = 'ACT60'::text AND ranked_stock.rn = 1 THEN ranked_stock.stocktake_quantity
                    ELSE 0::numeric
                END) AS act60_balance,
            sum(
                CASE
                    WHEN ranked_stock.stock_item::text = 'ACT80'::text AND ranked_stock.rn = 1 THEN ranked_stock.stocktake_quantity
                    ELSE 0::numeric
                END) AS act80_balance,
            sum(
                CASE
                    WHEN ranked_stock.stock_category::text = 'ACT'::text AND ranked_stock.rn = 1 THEN ranked_stock.stocktake_quantity
                    ELSE 0::numeric
                END) AS act_balance,
            sum(
                CASE
                    WHEN ranked_stock.stock_item::text = 'MRDT'::text AND ranked_stock.rn = 1 THEN ranked_stock.stocktake_quantity
                    ELSE 0::numeric
                END) AS mrdt_balance
           FROM ranked_stock
          GROUP BY ranked_stock.assigned_team_uid, ranked_stock.entry_month
        ), team_months AS (
         SELECT a.gov_uid,
            a.gov_name,
            a.district_uid,
            a.district_name,
            a.team_uid,
            a.team_code,
            a.assigned_user_name,
            m.month_date
           FROM assignments a
             CROSS JOIN months m
        ), case_monthly AS (
         SELECT case_data.assigned_team_uid,
            case_data.visit_month,
            count(DISTINCT case_data.case_id) AS total_cases,
            count(DISTINCT
                CASE
                    WHEN case_data.is_test_preformed::text = 'yes'::text THEN case_data.case_id
                    ELSE NULL::character varying
                END) AS cases_tested,
            count(DISTINCT
                CASE
                    WHEN case_data.is_test_preformed::text = 'no'::text THEN case_data.case_id
                    ELSE NULL::character varying
                END) AS cases_not_tested,
            count(DISTINCT
                CASE
                    WHEN case_data.testresult::text = 'negative'::text THEN case_data.case_id
                    ELSE NULL::character varying
                END) AS negative_results,
            count(DISTINCT
                CASE
                    WHEN case_data.testresult::text = 'pf'::text THEN case_data.case_id
                    ELSE NULL::character varying
                END) AS pf,
            count(DISTINCT
                CASE
                    WHEN case_data.testresult::text = 'pv'::text THEN case_data.case_id
                    ELSE NULL::character varying
                END) AS pv,
            count(DISTINCT
                CASE
                    WHEN case_data.testresult::text = 'mixed'::text THEN case_data.case_id
                    ELSE NULL::character varying
                END) AS mixed,
            count(DISTINCT
                CASE
                    WHEN case_data.severity::text = 'SEVERE'::text THEN case_data.case_id
                    ELSE NULL::character varying
                END) AS severe_cases,
            count(DISTINCT
                CASE
                    WHEN case_data.severity::text = 'SIMPLE'::text THEN case_data.case_id
                    ELSE NULL::character varying
                END) AS simple_cases,
            count(DISTINCT
                CASE
                    WHEN case_data.testresult::text = ANY (ARRAY['pf'::character varying, 'pv'::character varying, 'mixed'::character varying]::text[]) THEN case_data.case_id
                    ELSE NULL::character varying
                END) AS confirmed_cases,
            count(DISTINCT
                CASE
                    WHEN case_data.treatment::text ~~ 'act%'::text THEN case_data.case_id
                    ELSE NULL::character varying
                END) AS act_treated,
            sum(COALESCE(case_data.prescribed_quantity, 0::numeric)) AS act_consumed,
            count(DISTINCT
                CASE
                    WHEN case_data.chv_cm_type_no::text = 'treatment'::text THEN case_data.case_id
                    ELSE NULL::character varying
                END) AS treatment_only,
            count(DISTINCT
                CASE
                    WHEN case_data.chv_cm_type_no::text = ANY (ARRAY['referral'::character varying, 'referral_with_first_dose'::character varying]::text[]) THEN case_data.case_id
                    ELSE NULL::character varying
                END) AS referrals,
            count(DISTINCT
                CASE
                    WHEN case_data.chv_cm_type_no::text = 'referral_with_first_dose'::text THEN case_data.case_id
                    ELSE NULL::character varying
                END) AS referrals_with_dose,
            count(DISTINCT
                CASE
                    WHEN case_data.treatment::text = 'act20'::text THEN case_data.case_id
                    ELSE NULL::character varying
                END) AS act20_treated,
            count(DISTINCT
                CASE
                    WHEN case_data.treatment::text = 'act40'::text THEN case_data.case_id
                    ELSE NULL::character varying
                END) AS act40_treated,
            count(DISTINCT
                CASE
                    WHEN case_data.treatment::text = 'act60'::text THEN case_data.case_id
                    ELSE NULL::character varying
                END) AS act60_treated,
            count(DISTINCT
                CASE
                    WHEN case_data.treatment::text = 'act80'::text THEN case_data.case_id
                    ELSE NULL::character varying
                END) AS act80_treated,
            count(DISTINCT
                CASE
                    WHEN case_data.treatment::text = 'stockout'::text THEN case_data.case_id
                    ELSE NULL::character varying
                END) AS act_stockout
           FROM case_data
          GROUP BY case_data.assigned_team_uid, case_data.visit_month
        ), awareness_monthly AS (
         SELECT awareness_data.assigned_team_uid,
            awareness_data.session_month,
            count(DISTINCT awareness_data.session_id) AS total_sessions,
            count(DISTINCT
                CASE
                    WHEN awareness_data.chv_session_type::text = 'malarial_transmission'::text THEN awareness_data.session_id
                    ELSE NULL::character varying
                END) AS malarial_transmission_sessions,
            count(DISTINCT
                CASE
                    WHEN awareness_data.chv_session_type::text = 'itns_usage'::text THEN awareness_data.session_id
                    ELSE NULL::character varying
                END) AS itns_usage_sessions,
            count(DISTINCT
                CASE
                    WHEN awareness_data.chv_session_type::text = 'lsm'::text THEN awareness_data.session_id
                    ELSE NULL::character varying
                END) AS lsm_sessions,
            sum(COALESCE(awareness_data.lsm_awareds, 0::numeric)) AS lsm_awareds,
            sum(COALESCE(awareness_data.itns_usage_awareds, 0::numeric)) AS itns_usage_awareds,
            sum(COALESCE(awareness_data.malaria_transmission_awareds, 0::numeric)) AS malaria_transmission_awareds
           FROM awareness_data
          GROUP BY awareness_data.assigned_team_uid, awareness_data.session_month
        )
 SELECT tm.gov_name,
    tm.district_name,
    tm.team_code AS chv_code,
    tm.team_uid,
    tm.month_date AS tx_month,
    tm.assigned_user_name AS chv_name,
    COALESCE(c.total_cases, 0::bigint) AS total_cases,
    COALESCE(c.cases_tested, 0::bigint) AS tested_cases,
    COALESCE(c.pf, 0::bigint) AS pf_cases,
    COALESCE(c.pv, 0::bigint) AS pv_cases,
    COALESCE(c.mixed, 0::bigint) AS mixed_cases,
    COALESCE(c.simple_cases, 0::bigint) AS simple_malaria_cases,
    COALESCE(c.severe_cases, 0::bigint) AS severe_malaria_cases,
    COALESCE(c.act_treated, 0::bigint) AS treated_cases,
    COALESCE(c.referrals, 0::bigint) AS referred_cases,
    COALESCE(aw.total_sessions, 0::bigint) AS total_sessions,
    COALESCE(aw.itns_usage_awareds, 0::numeric) AS itns_usage_awareds,
    COALESCE(aw.malaria_transmission_awareds, 0::numeric) AS malaria_transmission_awareds,
    COALESCE(aw.lsm_sessions, 0::bigint) AS lsm_sessions,
    COALESCE(aw.lsm_awareds, 0::numeric) AS lsm_awareds,
    COALESCE(aw.malarial_transmission_sessions, 0::bigint) AS malarial_transmission_sessions,
    COALESCE(aw.itns_usage_sessions, 0::bigint) AS itns_usage_sessions,
    COALESCE(s.act_balance, 0::numeric) AS act_balance,
    COALESCE(s.mrdt_balance, 0::numeric) AS mrdt_balance,
    COALESCE(c.act_consumed, 0::numeric) AS act_consumed,
    COALESCE(c.confirmed_cases, 0::bigint) AS confirmed_malaria_cases,
    COALESCE(c.cases_not_tested, 0::bigint) AS not_tested_cases,
    COALESCE(c.negative_results, 0::bigint) AS negative_cases,
    COALESCE(c.act20_treated, 0::bigint) AS act20_treated,
    COALESCE(c.act40_treated, 0::bigint) AS act40_treated,
    COALESCE(c.act60_treated, 0::bigint) AS act60_treated,
    COALESCE(c.act80_treated, 0::bigint) AS act80_treated,
    COALESCE(c.act_stockout, 0::bigint) AS act_stockout,
    COALESCE(s.stock_reports, 0::bigint) AS stock_reports,
    COALESCE(s.act20_balance, 0::numeric) AS act20_balance,
    COALESCE(s.act40_balance, 0::numeric) AS act40_balance,
    COALESCE(s.act60_balance, 0::numeric) AS act60_balance,
    COALESCE(s.act80_balance, 0::numeric) AS act80_balance,
        CASE
            WHEN COALESCE(c.total_cases, 0::bigint) > 0 THEN round(100.0 * COALESCE(c.cases_tested, 0::bigint)::numeric / c.total_cases::numeric, 2)
            ELSE 0::numeric
        END AS testing_rate,
        CASE
            WHEN COALESCE(c.confirmed_cases, 0::bigint) > 0 THEN round(100.0 * COALESCE(c.act_treated, 0::bigint)::numeric / c.confirmed_cases::numeric, 2)
            ELSE 0::numeric
        END AS treatment_rate
   FROM team_months tm
     LEFT JOIN case_monthly c ON tm.team_uid::text = c.assigned_team_uid::text AND tm.month_date = c.visit_month
     LEFT JOIN awareness_monthly aw ON tm.team_uid::text = aw.assigned_team_uid::text AND tm.month_date = aw.session_month
     LEFT JOIN stock_data s ON tm.team_uid::text = s.assigned_team_uid::text AND tm.month_date = s.entry_month
WITH DATA;

-- View indexes:
CREATE INDEX idx_mv_iccm_awareness_cases ON pivot.mv_fact_iccm_cases_awareness_combined_summary USING btree (total_cases DESC);
CREATE INDEX idx_mv_iccm_awareness_district ON pivot.mv_fact_iccm_cases_awareness_combined_summary USING btree (district_name);
CREATE INDEX idx_mv_iccm_awareness_district_month ON pivot.mv_fact_iccm_cases_awareness_combined_summary USING btree (district_name, tx_month);
CREATE INDEX idx_mv_iccm_awareness_gov ON pivot.mv_fact_iccm_cases_awareness_combined_summary USING btree (gov_name);
CREATE INDEX idx_mv_iccm_awareness_gov_month ON pivot.mv_fact_iccm_cases_awareness_combined_summary USING btree (gov_name, tx_month);
CREATE INDEX idx_mv_iccm_awareness_month ON pivot.mv_fact_iccm_cases_awareness_combined_summary USING btree (tx_month);
CREATE INDEX idx_mv_iccm_awareness_team ON pivot.mv_fact_iccm_cases_awareness_combined_summary USING btree (chv_code);
CREATE UNIQUE INDEX idx_mv_iccm_awareness_unique ON pivot.mv_fact_iccm_cases_awareness_combined_summary USING btree (team_uid, tx_month);
CREATE INDEX idx_mv_iccm_coverage_metrics ON pivot.mv_fact_iccm_cases_awareness_combined_summary USING btree (tx_month, total_cases, total_sessions);
CREATE INDEX idx_mv_iccm_district_month_composite ON pivot.mv_fact_iccm_cases_awareness_combined_summary USING btree (district_name, tx_month, chv_code);