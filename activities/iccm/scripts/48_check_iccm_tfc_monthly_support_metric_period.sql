-- Check the ICCM TFC monthly support metric period candidate.
--
-- Read-only. This reconstructs expected values from the current path:
-- iccm_observed_participation_context + public.tall_canonical + active events.
-- It does not query archived or removal-bound ICCM chv_* objects.

\set ON_ERROR_STOP on

\pset null 'NULL'

\echo '1) Grain and row counts'
SELECT
    count(*) AS rows,
    count(DISTINCT tfc_monthly_support_metric_period_key) AS distinct_keys,
    count(DISTINCT tfc_team_uid) FILTER (
        WHERE tfc_team_uid IS NOT NULL
    ) AS tfc_teams,
    count(DISTINCT target_chv_code_norm) FILTER (
        WHERE target_chv_code_norm IS NOT NULL
    ) AS target_chv_codes,
    count(DISTINCT target_chv_team_uid) FILTER (
        WHERE target_chv_team_uid IS NOT NULL
    ) AS target_chv_teams,
    count(DISTINCT target_parent_district_org_unit_code) FILTER (
        WHERE target_parent_district_org_unit_code IS NOT NULL
    ) AS target_districts,
    min(period_start_date) AS min_period_start_date,
    max(period_start_date) AS max_period_start_date
FROM iccm_work.iccm_tfc_monthly_support_metric_period;

\echo '2) Source coverage by context/status'
WITH source_rows AS (
    SELECT
        observed_status,
        context_status,
        count(*) AS source_rows
    FROM iccm_work.iccm_observed_participation_context
    WHERE observed_lane = 'tfc_monthly_support'
      AND work_type = 'tfc_monthly_report'
    GROUP BY observed_status, context_status
),
surface_rows AS (
    SELECT
        observed_status,
        context_status,
        sum(source_work_item_count) AS surface_source_rows,
        sum(metric_value_work_item_count) AS metric_value_work_items,
        sum(unresolved_work_item_count) AS unresolved_work_items,
        sum(warning_work_item_count) AS warning_work_items
    FROM iccm_work.iccm_tfc_monthly_support_metric_period
    GROUP BY observed_status, context_status
)
SELECT
    COALESCE(s.observed_status, f.observed_status) AS observed_status,
    COALESCE(s.context_status, f.context_status) AS context_status,
    s.source_rows,
    f.surface_source_rows,
    COALESCE(f.surface_source_rows, 0) - COALESCE(s.source_rows, 0)
        AS source_row_delta,
    f.metric_value_work_items,
    f.unresolved_work_items,
    f.warning_work_items
FROM source_rows s
FULL JOIN surface_rows f
    ON f.observed_status = s.observed_status
   AND f.context_status = s.context_status
ORDER BY observed_status, context_status;

\echo '3) Accepted TFC reported totals versus current-path field extraction'
WITH config AS (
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
source_rows AS (
    SELECT *
    FROM iccm_work.iccm_observed_participation_context
    WHERE observed_lane = 'tfc_monthly_support'
      AND work_type = 'tfc_monthly_report'
),
field_rows AS (
    SELECT
        s.observed_participation_context_key,
        COALESCE(cfg.output_safe_name, ce.safe_name) AS output_safe_name,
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
    LEFT JOIN public.canonical_element ce
        ON ce.id = tc.canonical_element_id
    LEFT JOIN config cfg
        ON cfg.canonical_element_id = tc.canonical_element_id
),
field_pivot AS (
    SELECT
        observed_participation_context_key,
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
expected AS (
    SELECT
        COALESCE(sum(probable_cases), 0)::numeric AS probable_cases,
        COALESCE(sum(mrdt_tested_cases), 0)::numeric AS mrdt_tested_cases,
        COALESCE(sum(pf_cases), 0)::numeric AS pf_cases,
        COALESCE(sum(pv_cases), 0)::numeric AS pv_cases,
        COALESCE(sum(mixed_cases), 0)::numeric AS mixed_cases,
        COALESCE(sum(
            COALESCE(pf_cases, 0)
            + COALESCE(pv_cases, 0)
            + COALESCE(mixed_cases, 0)
        ), 0)::numeric AS confirmed_positive_cases,
        COALESCE(sum(simple_malaria_cases_tfc), 0)::numeric
            AS simple_malaria_cases,
        COALESCE(sum(severe_malaria_cases_tfc), 0)::numeric
            AS severe_malaria_cases,
        COALESCE(sum(treated_cases_tfc), 0)::numeric AS treated_cases,
        COALESCE(sum(referred_cases_tfc), 0)::numeric AS referred_cases,
        COALESCE(sum(mrdt_opening_tfc), 0)::numeric AS mrdt_opening,
        COALESCE(sum(mrdt_received_tfc), 0)::numeric AS mrdt_received,
        COALESCE(sum(mrdt_consumed_tfc), 0)::numeric AS mrdt_consumed,
        COALESCE(sum(mrdt_discarded_tfc), 0)::numeric AS mrdt_discarded,
        COALESCE(sum(mrdt_redistributed_tfc), 0)::numeric
            AS mrdt_redistributed,
        COALESCE(sum(mrdt_closing_tfc), 0)::numeric AS mrdt_closing,
        count(*) FILTER (WHERE COALESCE(mrdt_stockout_tfc, false))::numeric
            AS mrdt_stockout_reports,
        COALESCE(sum(act_opening_tfc), 0)::numeric AS act_opening,
        COALESCE(sum(act_received_tfc), 0)::numeric AS act_received,
        COALESCE(sum(act_consumed_tfc), 0)::numeric AS act_consumed,
        COALESCE(sum(act_discarded_tfc), 0)::numeric AS act_discarded,
        COALESCE(sum(act_redistributed_tfc), 0)::numeric
            AS act_redistributed,
        COALESCE(sum(act_closing_tfc), 0)::numeric AS act_closing,
        count(*) FILTER (WHERE COALESCE(act_stockout_tfc, false))::numeric
            AS act_stockout_reports,
        COALESCE(sum(lsm_educ_sessions), 0)::numeric AS lsm_sessions,
        COALESCE(sum(lsm_educ_beneficiaries), 0)::numeric
            AS lsm_beneficiaries,
        COALESCE(sum(itns_usage_educ_sessions), 0)::numeric
            AS itns_usage_sessions,
        COALESCE(sum(itns_usage_educ_beneficiaries), 0)::numeric
            AS itns_usage_beneficiaries,
        COALESCE(sum(malaria_transmission_educ_sessions), 0)::numeric
            AS malaria_transmission_sessions,
        COALESCE(sum(malaria_transmission_educ_beneficiaries), 0)::numeric
            AS malaria_transmission_beneficiaries
    FROM field_pivot
),
actual AS (
    SELECT
        sum(tfc_reported_probable_cases) AS probable_cases,
        sum(tfc_reported_mrdt_tested_cases) AS mrdt_tested_cases,
        sum(tfc_reported_pf_cases) AS pf_cases,
        sum(tfc_reported_pv_cases) AS pv_cases,
        sum(tfc_reported_mixed_cases) AS mixed_cases,
        sum(tfc_reported_confirmed_positive_cases)
            AS confirmed_positive_cases,
        sum(tfc_reported_simple_malaria_cases) AS simple_malaria_cases,
        sum(tfc_reported_severe_malaria_cases) AS severe_malaria_cases,
        sum(tfc_reported_treated_cases) AS treated_cases,
        sum(tfc_reported_referred_cases) AS referred_cases,
        sum(tfc_reported_mrdt_opening) AS mrdt_opening,
        sum(tfc_reported_mrdt_received) AS mrdt_received,
        sum(tfc_reported_mrdt_consumed) AS mrdt_consumed,
        sum(tfc_reported_mrdt_discarded) AS mrdt_discarded,
        sum(tfc_reported_mrdt_redistributed) AS mrdt_redistributed,
        sum(tfc_reported_mrdt_closing) AS mrdt_closing,
        sum(tfc_reported_mrdt_stockout_reports)::numeric
            AS mrdt_stockout_reports,
        sum(tfc_reported_act_opening) AS act_opening,
        sum(tfc_reported_act_received) AS act_received,
        sum(tfc_reported_act_consumed) AS act_consumed,
        sum(tfc_reported_act_discarded) AS act_discarded,
        sum(tfc_reported_act_redistributed) AS act_redistributed,
        sum(tfc_reported_act_closing) AS act_closing,
        sum(tfc_reported_act_stockout_reports)::numeric
            AS act_stockout_reports,
        sum(tfc_reported_lsm_education_sessions) AS lsm_sessions,
        sum(tfc_reported_lsm_education_beneficiaries) AS lsm_beneficiaries,
        sum(tfc_reported_itns_usage_education_sessions)
            AS itns_usage_sessions,
        sum(tfc_reported_itns_usage_education_beneficiaries)
            AS itns_usage_beneficiaries,
        sum(tfc_reported_malaria_transmission_education_sessions)
            AS malaria_transmission_sessions,
        sum(tfc_reported_malaria_transmission_education_beneficiaries)
            AS malaria_transmission_beneficiaries
    FROM iccm_work.iccm_tfc_monthly_support_metric_period
)
SELECT 'probable_cases' AS metric, e.probable_cases AS expected, a.probable_cases AS actual, a.probable_cases - e.probable_cases AS delta FROM expected e CROSS JOIN actual a
UNION ALL SELECT 'mrdt_tested_cases', e.mrdt_tested_cases, a.mrdt_tested_cases, a.mrdt_tested_cases - e.mrdt_tested_cases FROM expected e CROSS JOIN actual a
UNION ALL SELECT 'pf_cases', e.pf_cases, a.pf_cases, a.pf_cases - e.pf_cases FROM expected e CROSS JOIN actual a
UNION ALL SELECT 'pv_cases', e.pv_cases, a.pv_cases, a.pv_cases - e.pv_cases FROM expected e CROSS JOIN actual a
UNION ALL SELECT 'mixed_cases', e.mixed_cases, a.mixed_cases, a.mixed_cases - e.mixed_cases FROM expected e CROSS JOIN actual a
UNION ALL SELECT 'confirmed_positive_cases', e.confirmed_positive_cases, a.confirmed_positive_cases, a.confirmed_positive_cases - e.confirmed_positive_cases FROM expected e CROSS JOIN actual a
UNION ALL SELECT 'simple_malaria_cases', e.simple_malaria_cases, a.simple_malaria_cases, a.simple_malaria_cases - e.simple_malaria_cases FROM expected e CROSS JOIN actual a
UNION ALL SELECT 'severe_malaria_cases', e.severe_malaria_cases, a.severe_malaria_cases, a.severe_malaria_cases - e.severe_malaria_cases FROM expected e CROSS JOIN actual a
UNION ALL SELECT 'treated_cases', e.treated_cases, a.treated_cases, a.treated_cases - e.treated_cases FROM expected e CROSS JOIN actual a
UNION ALL SELECT 'referred_cases', e.referred_cases, a.referred_cases, a.referred_cases - e.referred_cases FROM expected e CROSS JOIN actual a
UNION ALL SELECT 'mrdt_opening', e.mrdt_opening, a.mrdt_opening, a.mrdt_opening - e.mrdt_opening FROM expected e CROSS JOIN actual a
UNION ALL SELECT 'mrdt_received', e.mrdt_received, a.mrdt_received, a.mrdt_received - e.mrdt_received FROM expected e CROSS JOIN actual a
UNION ALL SELECT 'mrdt_consumed', e.mrdt_consumed, a.mrdt_consumed, a.mrdt_consumed - e.mrdt_consumed FROM expected e CROSS JOIN actual a
UNION ALL SELECT 'mrdt_discarded', e.mrdt_discarded, a.mrdt_discarded, a.mrdt_discarded - e.mrdt_discarded FROM expected e CROSS JOIN actual a
UNION ALL SELECT 'mrdt_redistributed', e.mrdt_redistributed, a.mrdt_redistributed, a.mrdt_redistributed - e.mrdt_redistributed FROM expected e CROSS JOIN actual a
UNION ALL SELECT 'mrdt_closing', e.mrdt_closing, a.mrdt_closing, a.mrdt_closing - e.mrdt_closing FROM expected e CROSS JOIN actual a
UNION ALL SELECT 'mrdt_stockout_reports', e.mrdt_stockout_reports, a.mrdt_stockout_reports, a.mrdt_stockout_reports - e.mrdt_stockout_reports FROM expected e CROSS JOIN actual a
UNION ALL SELECT 'act_opening', e.act_opening, a.act_opening, a.act_opening - e.act_opening FROM expected e CROSS JOIN actual a
UNION ALL SELECT 'act_received', e.act_received, a.act_received, a.act_received - e.act_received FROM expected e CROSS JOIN actual a
UNION ALL SELECT 'act_consumed', e.act_consumed, a.act_consumed, a.act_consumed - e.act_consumed FROM expected e CROSS JOIN actual a
UNION ALL SELECT 'act_discarded', e.act_discarded, a.act_discarded, a.act_discarded - e.act_discarded FROM expected e CROSS JOIN actual a
UNION ALL SELECT 'act_redistributed', e.act_redistributed, a.act_redistributed, a.act_redistributed - e.act_redistributed FROM expected e CROSS JOIN actual a
UNION ALL SELECT 'act_closing', e.act_closing, a.act_closing, a.act_closing - e.act_closing FROM expected e CROSS JOIN actual a
UNION ALL SELECT 'act_stockout_reports', e.act_stockout_reports, a.act_stockout_reports, a.act_stockout_reports - e.act_stockout_reports FROM expected e CROSS JOIN actual a
UNION ALL SELECT 'lsm_sessions', e.lsm_sessions, a.lsm_sessions, a.lsm_sessions - e.lsm_sessions FROM expected e CROSS JOIN actual a
UNION ALL SELECT 'lsm_beneficiaries', e.lsm_beneficiaries, a.lsm_beneficiaries, a.lsm_beneficiaries - e.lsm_beneficiaries FROM expected e CROSS JOIN actual a
UNION ALL SELECT 'itns_usage_sessions', e.itns_usage_sessions, a.itns_usage_sessions, a.itns_usage_sessions - e.itns_usage_sessions FROM expected e CROSS JOIN actual a
UNION ALL SELECT 'itns_usage_beneficiaries', e.itns_usage_beneficiaries, a.itns_usage_beneficiaries, a.itns_usage_beneficiaries - e.itns_usage_beneficiaries FROM expected e CROSS JOIN actual a
UNION ALL SELECT 'malaria_transmission_sessions', e.malaria_transmission_sessions, a.malaria_transmission_sessions, a.malaria_transmission_sessions - e.malaria_transmission_sessions FROM expected e CROSS JOIN actual a
UNION ALL SELECT 'malaria_transmission_beneficiaries', e.malaria_transmission_beneficiaries, a.malaria_transmission_beneficiaries, a.malaria_transmission_beneficiaries - e.malaria_transmission_beneficiaries FROM expected e CROSS JOIN actual a
ORDER BY metric;

\echo '4) Support metric status profile'
SELECT
    support_metric_status,
    support_metric_quality_status,
    context_status,
    tfc_authority_status,
    tfc_bridge_quality_status,
    count(*) AS rows,
    sum(source_work_item_count) AS source_work_items,
    sum(metric_value_work_item_count) AS metric_value_work_items,
    sum(tfc_reported_probable_cases) AS probable_cases,
    sum(tfc_reported_mrdt_tested_cases) AS mrdt_tested_cases,
    sum(tfc_reported_confirmed_positive_cases) AS confirmed_positive_cases,
    sum(tfc_reported_treated_cases) AS treated_cases,
    sum(tfc_reported_referred_cases) AS referred_cases
FROM iccm_work.iccm_tfc_monthly_support_metric_period
GROUP BY
    support_metric_status,
    support_metric_quality_status,
    context_status,
    tfc_authority_status,
    tfc_bridge_quality_status
ORDER BY support_metric_status, source_work_items DESC;

\echo '5) Duplicate and invariant checks'
WITH checks AS (
    SELECT 'duplicate_tfc_monthly_support_metric_period_key' AS check_name, count(*) AS issue_count
    FROM (
        SELECT tfc_monthly_support_metric_period_key
        FROM iccm_work.iccm_tfc_monthly_support_metric_period
        GROUP BY tfc_monthly_support_metric_period_key
        HAVING count(*) > 1
    ) d
    UNION ALL
    SELECT 'duplicate_declared_grain', count(*)
    FROM (
        SELECT
            COALESCE(period_start_date, DATE '0001-01-01') AS period_start_date_key,
            COALESCE(tfc_authority_input_key, '__NULL__') AS tfc_authority_input_key,
            COALESCE(tfc_team_uid, '__NULL__') AS tfc_team_uid,
            COALESCE(target_chv_code_norm, '__NULL__') AS target_chv_code_norm,
            COALESCE(target_chv_team_uid, '__NULL__') AS target_chv_team_uid,
            observed_status,
            context_status,
            support_metric_status,
            support_metric_quality_status
        FROM iccm_work.iccm_tfc_monthly_support_metric_period
        GROUP BY
            COALESCE(period_start_date, DATE '0001-01-01'),
            COALESCE(tfc_authority_input_key, '__NULL__'),
            COALESCE(tfc_team_uid, '__NULL__'),
            COALESCE(target_chv_code_norm, '__NULL__'),
            COALESCE(target_chv_team_uid, '__NULL__'),
            observed_status,
            context_status,
            support_metric_status,
            support_metric_quality_status
        HAVING count(*) > 1
    ) d
    UNION ALL
    SELECT 'negative_reported_metrics', count(*)
    FROM iccm_work.iccm_tfc_monthly_support_metric_period
    WHERE tfc_reported_probable_cases < 0
       OR tfc_reported_mrdt_tested_cases < 0
       OR tfc_reported_confirmed_positive_cases < 0
       OR tfc_reported_treated_cases < 0
       OR tfc_reported_referred_cases < 0
       OR tfc_reported_mrdt_consumed < 0
       OR tfc_reported_act_consumed < 0
    UNION ALL
    SELECT 'positive_components_mismatch', count(*)
    FROM iccm_work.iccm_tfc_monthly_support_metric_period
    WHERE tfc_reported_confirmed_positive_cases
          <> tfc_reported_pf_cases
           + tfc_reported_pv_cases
           + tfc_reported_mixed_cases
    UNION ALL
    SELECT 'future_month_without_warning_status', count(*)
    FROM iccm_work.iccm_tfc_monthly_support_metric_period
    WHERE period_start_date > date_trunc('month', current_date)::date
      AND support_metric_status <> 'valid_with_warning'
    UNION ALL
    SELECT 'metric_value_count_exceeds_source_count', count(*)
    FROM iccm_work.iccm_tfc_monthly_support_metric_period
    WHERE metric_value_work_item_count > source_work_item_count
)
SELECT check_name, issue_count
FROM checks
ORDER BY check_name;

\echo '6) Warning and unresolved samples'
SELECT
    support_metric_status,
    support_metric_quality_status,
    context_status,
    context_quality_status,
    period_start_date,
    tfc_team_code,
    tfc_team_name,
    target_chv_code_norm,
    target_chv_team_code,
    target_chv_team_name,
    target_parent_district_org_unit_code,
    target_parent_district_org_unit_name,
    source_work_item_count,
    tfc_reported_probable_cases,
    tfc_reported_mrdt_tested_cases,
    tfc_reported_confirmed_positive_cases,
    tfc_reported_treated_cases,
    tfc_reported_referred_cases
FROM iccm_work.iccm_tfc_monthly_support_metric_period
WHERE support_metric_status <> 'valid'
   OR context_status <> 'valid'
ORDER BY
    support_metric_status,
    support_metric_quality_status,
    period_start_date DESC NULLS LAST,
    tfc_team_code,
    target_chv_code_norm
LIMIT 120;
