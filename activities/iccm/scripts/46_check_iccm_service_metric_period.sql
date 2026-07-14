-- Check the ICCM direct CHV service metric period candidate.
--
-- Read-only. This check reconstructs expected counts from the current path:
-- iccm_observed_participation_context + public.tall_canonical + active events.
-- It does not query archived or removal-bound ICCM chv_* objects.

\set ON_ERROR_STOP on

\pset null 'NULL'

\echo '1) Grain and row counts'
SELECT
    count(*) AS rows,
    count(DISTINCT service_metric_period_key) AS distinct_keys,
    count(DISTINCT observed_chv_team_uid) FILTER (
        WHERE observed_chv_team_uid IS NOT NULL
    ) AS chv_teams,
    count(DISTINCT assignment_uid) FILTER (
        WHERE assignment_uid IS NOT NULL
    ) AS assignments,
    count(DISTINCT observed_chv_catchment_org_unit_uid) FILTER (
        WHERE observed_chv_catchment_org_unit_uid IS NOT NULL
    ) AS catchments,
    count(DISTINCT observed_assignment_district_code) FILTER (
        WHERE observed_assignment_district_code IS NOT NULL
    ) AS assignment_districts,
    count(DISTINCT tfc_team_uid) FILTER (
        WHERE tfc_team_uid IS NOT NULL
    ) AS tfc_teams,
    min(period_start_date) AS min_period_start_date,
    max(period_start_date) AS max_period_start_date
FROM iccm_work.iccm_service_metric_period;

\echo '2) Source coverage by work/status'
WITH source_rows AS (
    SELECT
        work_type,
        context_status,
        count(*) AS source_rows,
        count(*) FILTER (
            WHERE context_status IN ('valid', 'valid_with_warning')
        ) AS source_context_accepted_rows
    FROM iccm_work.iccm_observed_participation_context
    WHERE observed_lane = 'chv_direct_work'
      AND work_type IN ('awareness', 'case_register')
    GROUP BY work_type, context_status
),
surface_rows AS (
    SELECT
        CASE
            WHEN awareness_event_count > 0 AND case_event_count = 0
                THEN 'awareness'
            WHEN case_event_count > 0 AND awareness_event_count = 0
                THEN 'case_register'
            WHEN source_work_item_count > 0
             AND awareness_event_count = 0
             AND case_event_count = 0
             AND metric_date_source_field = 'sessiondate'
                THEN 'awareness'
            WHEN source_work_item_count > 0
             AND awareness_event_count = 0
             AND case_event_count = 0
             AND metric_date_source_field = 'visitdate'
                THEN 'case_register'
            ELSE 'mixed_or_unknown'
        END AS work_type,
        context_status,
        sum(source_work_item_count) AS surface_source_rows,
        sum(metric_value_work_item_count) AS surface_metric_value_rows,
        sum(unresolved_work_item_count) AS unresolved_work_item_count,
        sum(warning_work_item_count) AS warning_work_item_count
    FROM iccm_work.iccm_service_metric_period
    GROUP BY
        CASE
            WHEN awareness_event_count > 0 AND case_event_count = 0
                THEN 'awareness'
            WHEN case_event_count > 0 AND awareness_event_count = 0
                THEN 'case_register'
            WHEN source_work_item_count > 0
             AND awareness_event_count = 0
             AND case_event_count = 0
             AND metric_date_source_field = 'sessiondate'
                THEN 'awareness'
            WHEN source_work_item_count > 0
             AND awareness_event_count = 0
             AND case_event_count = 0
             AND metric_date_source_field = 'visitdate'
                THEN 'case_register'
            ELSE 'mixed_or_unknown'
        END,
        context_status
)
SELECT
    COALESCE(s.work_type, f.work_type) AS work_type,
    COALESCE(s.context_status, f.context_status) AS context_status,
    s.source_rows,
    f.surface_source_rows,
    COALESCE(f.surface_source_rows, 0) - COALESCE(s.source_rows, 0)
        AS source_row_delta,
    s.source_context_accepted_rows,
    f.surface_metric_value_rows,
    f.unresolved_work_item_count,
    f.warning_work_item_count
FROM source_rows s
FULL JOIN surface_rows f
    ON f.work_type = s.work_type
   AND f.context_status = s.context_status
ORDER BY work_type, context_status;

\echo '3) Accepted metric totals versus current-path field extraction'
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
    WHERE observed_lane = 'chv_direct_work'
      AND work_type IN ('awareness', 'case_register')
      AND context_status IN ('valid', 'valid_with_warning')
),
field_rows AS (
    SELECT
        s.observed_participation_context_key,
        s.work_type,
        COALESCE(cfg.output_safe_name, ce.safe_name) AS output_safe_name,
        tc.value_text,
        tc.value_number,
        tc.value_bool,
        ov.code AS option_code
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
    LEFT JOIN public.option_value ov
        ON ov.uid = tc.value_ref_uid
),
field_pivot AS (
    SELECT
        observed_participation_context_key,
        max(work_type) AS work_type,
        max(value_text) FILTER (WHERE output_safe_name = 'sessiondate')
            AS sessiondate_raw,
        max(value_text) FILTER (WHERE output_safe_name = 'visitdate')
            AS visitdate_raw,
        max(option_code) FILTER (WHERE output_safe_name = 'chv_session_type')
            AS awareness_topic_code,
        max(value_number) FILTER (
            WHERE output_safe_name = 'malaria_transmission_awareds'
        ) AS awareness_beneficiaries_malaria_transmission,
        max(value_number) FILTER (
            WHERE output_safe_name = 'itns_usage_awareds'
        ) AS awareness_beneficiaries_itns_usage,
        max(value_number) FILTER (
            WHERE output_safe_name = 'lsm_awareds'
        ) AS awareness_beneficiaries_lsm,
        max(option_code) FILTER (WHERE output_safe_name = 'is_test_preformed')
            AS case_test_performed_code,
        max(option_code) FILTER (WHERE output_safe_name = 'testresult')
            AS case_test_result_code,
        max(option_code) FILTER (WHERE output_safe_name = 'severity')
            AS case_severity_code,
        max(option_code) FILTER (WHERE output_safe_name = 'detectiontype')
            AS case_detection_type_code,
        max(option_code) FILTER (WHERE output_safe_name = 'chv_cm_type_no')
            AS case_management_type_code,
        max(option_code) FILTER (WHERE output_safe_name = 'treatment')
            AS case_treatment_code,
        bool_or(value_bool) FILTER (WHERE output_safe_name = 'pregnant')
            AS case_pregnant_bool
    FROM field_rows
    GROUP BY observed_participation_context_key
),
expected AS (
    SELECT
        count(*) FILTER (WHERE work_type = 'awareness') AS awareness_sessions,
        count(*) FILTER (
            WHERE work_type = 'awareness'
              AND awareness_topic_code = 'lsm'
        ) AS awareness_lsm_sessions,
        count(*) FILTER (
            WHERE work_type = 'awareness'
              AND awareness_topic_code = 'itns_usage'
        ) AS awareness_itns_usage_sessions,
        count(*) FILTER (
            WHERE work_type = 'awareness'
              AND awareness_topic_code = 'malarial_transmission'
        ) AS awareness_malaria_transmission_sessions,
        COALESCE(sum(
            COALESCE(awareness_beneficiaries_malaria_transmission, 0)
            + COALESCE(awareness_beneficiaries_itns_usage, 0)
            + COALESCE(awareness_beneficiaries_lsm, 0)
        ) FILTER (WHERE work_type = 'awareness'), 0) AS awareness_beneficiaries,
        count(*) FILTER (WHERE work_type = 'case_register') AS case_rows,
        count(*) FILTER (
            WHERE work_type = 'case_register'
              AND lower(case_test_performed_code) = 'yes'
        ) AS tested_cases,
        count(*) FILTER (
            WHERE work_type = 'case_register'
              AND lower(case_test_performed_code) = 'no'
        ) AS not_tested_cases,
        count(*) FILTER (
            WHERE work_type = 'case_register'
              AND lower(case_test_result_code) = 'negative'
        ) AS negative_cases,
        count(*) FILTER (
            WHERE work_type = 'case_register'
              AND lower(case_test_result_code) IN ('pf', 'pv', 'mixed')
        ) AS positive_cases,
        count(*) FILTER (
            WHERE work_type = 'case_register'
              AND lower(case_test_result_code) = 'pf'
        ) AS pf_cases,
        count(*) FILTER (
            WHERE work_type = 'case_register'
              AND lower(case_test_result_code) = 'pv'
        ) AS pv_cases,
        count(*) FILTER (
            WHERE work_type = 'case_register'
              AND lower(case_test_result_code) = 'mixed'
        ) AS mixed_cases,
        count(*) FILTER (
            WHERE work_type = 'case_register'
              AND case_severity_code = 'SEVERE'
        ) AS severe_cases,
        count(*) FILTER (
            WHERE work_type = 'case_register'
              AND case_detection_type_code = 'ACTIVE'
        ) AS active_detection_cases,
        count(*) FILTER (
            WHERE work_type = 'case_register'
              AND case_detection_type_code = 'REACTIVE'
        ) AS reactive_detection_cases,
        count(*) FILTER (
            WHERE work_type = 'case_register'
              AND case_management_type_code = 'treatment'
        ) AS managed_treatment_cases,
        count(*) FILTER (
            WHERE work_type = 'case_register'
              AND case_management_type_code IN (
                  'referral',
                  'referral_with_first_dose'
              )
        ) AS referral_cases,
        count(*) FILTER (
            WHERE work_type = 'case_register'
              AND case_treatment_code = 'stockout'
        ) AS treatment_stockout_cases,
        count(*) FILTER (
            WHERE work_type = 'case_register'
              AND COALESCE(case_pregnant_bool, false)
        ) AS pregnant_cases
    FROM field_pivot
),
actual AS (
    SELECT
        sum(awareness_session_count) AS awareness_sessions,
        sum(awareness_lsm_session_count) AS awareness_lsm_sessions,
        sum(awareness_itns_usage_session_count) AS awareness_itns_usage_sessions,
        sum(awareness_malaria_transmission_session_count)
            AS awareness_malaria_transmission_sessions,
        sum(awareness_beneficiaries_total) AS awareness_beneficiaries,
        sum(case_row_count) AS case_rows,
        sum(case_tested_count) AS tested_cases,
        sum(case_not_tested_count) AS not_tested_cases,
        sum(case_test_negative_count) AS negative_cases,
        sum(case_positive_count) AS positive_cases,
        sum(case_positive_pf_count) AS pf_cases,
        sum(case_positive_pv_count) AS pv_cases,
        sum(case_positive_mixed_count) AS mixed_cases,
        sum(case_severe_count) AS severe_cases,
        sum(case_detection_active_count) AS active_detection_cases,
        sum(case_detection_reactive_count) AS reactive_detection_cases,
        sum(case_managed_treatment_count) AS managed_treatment_cases,
        sum(case_referral_count) AS referral_cases,
        sum(case_treatment_stockout_count) AS treatment_stockout_cases,
        sum(case_pregnant_count) AS pregnant_cases
    FROM iccm_work.iccm_service_metric_period
)
SELECT 'awareness_sessions' AS metric, e.awareness_sessions AS expected, a.awareness_sessions AS actual, a.awareness_sessions - e.awareness_sessions AS delta FROM expected e CROSS JOIN actual a
UNION ALL SELECT 'awareness_lsm_sessions', e.awareness_lsm_sessions, a.awareness_lsm_sessions, a.awareness_lsm_sessions - e.awareness_lsm_sessions FROM expected e CROSS JOIN actual a
UNION ALL SELECT 'awareness_itns_usage_sessions', e.awareness_itns_usage_sessions, a.awareness_itns_usage_sessions, a.awareness_itns_usage_sessions - e.awareness_itns_usage_sessions FROM expected e CROSS JOIN actual a
UNION ALL SELECT 'awareness_malaria_transmission_sessions', e.awareness_malaria_transmission_sessions, a.awareness_malaria_transmission_sessions, a.awareness_malaria_transmission_sessions - e.awareness_malaria_transmission_sessions FROM expected e CROSS JOIN actual a
UNION ALL SELECT 'awareness_beneficiaries', e.awareness_beneficiaries, a.awareness_beneficiaries, a.awareness_beneficiaries - e.awareness_beneficiaries FROM expected e CROSS JOIN actual a
UNION ALL SELECT 'case_rows', e.case_rows, a.case_rows, a.case_rows - e.case_rows FROM expected e CROSS JOIN actual a
UNION ALL SELECT 'tested_cases', e.tested_cases, a.tested_cases, a.tested_cases - e.tested_cases FROM expected e CROSS JOIN actual a
UNION ALL SELECT 'not_tested_cases', e.not_tested_cases, a.not_tested_cases, a.not_tested_cases - e.not_tested_cases FROM expected e CROSS JOIN actual a
UNION ALL SELECT 'negative_cases', e.negative_cases, a.negative_cases, a.negative_cases - e.negative_cases FROM expected e CROSS JOIN actual a
UNION ALL SELECT 'positive_cases', e.positive_cases, a.positive_cases, a.positive_cases - e.positive_cases FROM expected e CROSS JOIN actual a
UNION ALL SELECT 'pf_cases', e.pf_cases, a.pf_cases, a.pf_cases - e.pf_cases FROM expected e CROSS JOIN actual a
UNION ALL SELECT 'pv_cases', e.pv_cases, a.pv_cases, a.pv_cases - e.pv_cases FROM expected e CROSS JOIN actual a
UNION ALL SELECT 'mixed_cases', e.mixed_cases, a.mixed_cases, a.mixed_cases - e.mixed_cases FROM expected e CROSS JOIN actual a
UNION ALL SELECT 'severe_cases', e.severe_cases, a.severe_cases, a.severe_cases - e.severe_cases FROM expected e CROSS JOIN actual a
UNION ALL SELECT 'active_detection_cases', e.active_detection_cases, a.active_detection_cases, a.active_detection_cases - e.active_detection_cases FROM expected e CROSS JOIN actual a
UNION ALL SELECT 'reactive_detection_cases', e.reactive_detection_cases, a.reactive_detection_cases, a.reactive_detection_cases - e.reactive_detection_cases FROM expected e CROSS JOIN actual a
UNION ALL SELECT 'managed_treatment_cases', e.managed_treatment_cases, a.managed_treatment_cases, a.managed_treatment_cases - e.managed_treatment_cases FROM expected e CROSS JOIN actual a
UNION ALL SELECT 'referral_cases', e.referral_cases, a.referral_cases, a.referral_cases - e.referral_cases FROM expected e CROSS JOIN actual a
UNION ALL SELECT 'treatment_stockout_cases', e.treatment_stockout_cases, a.treatment_stockout_cases, a.treatment_stockout_cases - e.treatment_stockout_cases FROM expected e CROSS JOIN actual a
UNION ALL SELECT 'pregnant_cases', e.pregnant_cases, a.pregnant_cases, a.pregnant_cases - e.pregnant_cases FROM expected e CROSS JOIN actual a
ORDER BY metric;

\echo '4) Service metric, context, and TFC responsibility status'
SELECT
    service_metric_status,
    service_metric_quality_status,
    context_status,
    tfc_responsibility_status,
    tfc_responsibility_quality_status,
    count(*) AS rows,
    sum(source_work_item_count) AS source_work_items,
    sum(metric_value_work_item_count) AS metric_value_work_items,
    sum(case_row_count) AS case_rows,
    sum(case_positive_count) AS positive_cases,
    sum(awareness_session_count) AS awareness_sessions,
    sum(awareness_beneficiaries_total) AS awareness_beneficiaries
FROM iccm_work.iccm_service_metric_period
GROUP BY
    service_metric_status,
    service_metric_quality_status,
    context_status,
    tfc_responsibility_status,
    tfc_responsibility_quality_status
ORDER BY service_metric_status, source_work_items DESC;

\echo '5) TFC join duplication checks'
SELECT
    count(*) FILTER (WHERE tfc_responsibility_rows > 1)
        AS rows_with_multiple_tfc_responsibility_rows,
    count(*) FILTER (WHERE tfc_responsibility_team_count > 1)
        AS rows_with_multiple_tfc_teams,
    max(tfc_responsibility_rows) AS max_tfc_responsibility_rows,
    max(tfc_responsibility_team_count) AS max_tfc_responsibility_team_count,
    sum(source_work_item_count) AS source_work_items,
    sum(case_row_count) AS case_rows,
    sum(awareness_session_count) AS awareness_sessions
FROM iccm_work.iccm_service_metric_period;

\echo '6) Duplicate and invariant checks'
WITH checks AS (
    SELECT 'duplicate_service_metric_period_key' AS check_name, count(*) AS issue_count
    FROM (
        SELECT service_metric_period_key
        FROM iccm_work.iccm_service_metric_period
        GROUP BY service_metric_period_key
        HAVING count(*) > 1
    ) d
    UNION ALL
    SELECT 'duplicate_declared_grain', count(*)
    FROM (
        SELECT
            period_type,
            COALESCE(period_start_date, DATE '0001-01-01') AS period_start_date_key,
            COALESCE(observed_chv_team_uid, '__NULL__') AS observed_chv_team_uid_key,
            COALESCE(assignment_uid, '__NULL__') AS assignment_uid_key,
            COALESCE(observed_chv_catchment_org_unit_uid, '__NULL__')
                AS catchment_key,
            COALESCE(tfc_authority_input_key, '__NULL__') AS tfc_key,
            observed_status,
            context_status,
            service_metric_status,
            service_metric_quality_status,
            metric_date_source_field
        FROM iccm_work.iccm_service_metric_period
        GROUP BY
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
        HAVING count(*) > 1
    ) d
    UNION ALL
    SELECT 'negative_additive_metrics', count(*)
    FROM iccm_work.iccm_service_metric_period
    WHERE source_work_item_count < 0
       OR metric_value_work_item_count < 0
       OR awareness_session_count < 0
       OR awareness_beneficiaries_total < 0
       OR case_row_count < 0
       OR case_positive_count < 0
    UNION ALL
    SELECT 'metric_value_count_mismatch', count(*)
    FROM iccm_work.iccm_service_metric_period
    WHERE metric_value_work_item_count
          <> awareness_session_count + case_row_count
    UNION ALL
    SELECT 'case_positive_components_mismatch', count(*)
    FROM iccm_work.iccm_service_metric_period
    WHERE case_positive_count
          <> case_positive_pf_count
           + case_positive_pv_count
           + case_positive_mixed_count
    UNION ALL
    SELECT 'tested_plus_not_tested_exceeds_case_rows', count(*)
    FROM iccm_work.iccm_service_metric_period
    WHERE case_tested_count + case_not_tested_count > case_row_count
    UNION ALL
    SELECT 'future_period_rows_without_warning_status', count(*)
    FROM iccm_work.iccm_service_metric_period
    WHERE period_start_date > current_date
      AND service_metric_status <> 'valid_with_warning'
    UNION ALL
    SELECT 'tfc_join_multiplied_rows', count(*)
    FROM iccm_work.iccm_service_metric_period
    WHERE tfc_responsibility_rows > 1
       OR tfc_responsibility_team_count > 1
)
SELECT check_name, issue_count
FROM checks
ORDER BY check_name;

\echo '7) Warning and unresolved samples'
SELECT
    service_metric_status,
    service_metric_quality_status,
    context_status,
    context_quality_status,
    tfc_responsibility_status,
    tfc_responsibility_quality_status,
    period_start_date,
    observed_chv_team_code,
    observed_chv_code_norm,
    observed_chv_team_name,
    observed_assignment_district_code,
    observed_assignment_district_name,
    tfc_team_code,
    tfc_team_name,
    source_work_item_count,
    case_row_count,
    case_positive_count,
    awareness_session_count,
    awareness_beneficiaries_total
FROM iccm_work.iccm_service_metric_period
WHERE service_metric_status <> 'valid'
   OR context_status <> 'valid'
   OR tfc_responsibility_status <> 'valid'
ORDER BY
    service_metric_status,
    service_metric_quality_status,
    context_status,
    tfc_responsibility_status,
    period_start_date DESC NULLS LAST
LIMIT 120;
