-- Summarize candidate ICCM service metric fields from current-path rows.
--
-- Read-only. This is a compact decision aid after the broad field profile.
-- It does not accept metric semantics or build a metric table.

\pset null 'NULL'

\echo '1) Direct awareness candidate session and beneficiary measures'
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
field_rows AS (
    SELECT
        c.submission_uid,
        tc.value_number,
        tc.value_text,
        tc.value_ref_uid,
        COALESCE(cfg.output_safe_name, ce.safe_name) AS output_safe_name,
        ov.code AS option_code,
        ov.name AS option_name
    FROM iccm_work.iccm_observed_participation_context c
    JOIN public.tall_canonical tc
        ON tc.submission_uid = c.submission_uid
       AND tc.activity_uid = c.activity_uid
       AND tc.template_uid = c.template_uid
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
    WHERE c.observed_lane = 'chv_direct_work'
      AND c.work_type = 'awareness'
      AND c.context_status IN ('valid', 'valid_with_warning')
),
awareness AS (
    SELECT
        submission_uid,
        max(option_code) FILTER (WHERE output_safe_name = 'chv_session_type')
            AS session_type_code,
        max(option_name) FILTER (WHERE output_safe_name = 'chv_session_type')
            AS session_type_name,
        max(value_number) FILTER (
            WHERE output_safe_name = 'malaria_transmission_awareds'
        ) AS malaria_transmission_beneficiaries,
        max(value_number) FILTER (
            WHERE output_safe_name = 'itns_usage_awareds'
        ) AS itns_usage_beneficiaries,
        max(value_number) FILTER (
            WHERE output_safe_name = 'lsm_awareds'
        ) AS lsm_beneficiaries
    FROM field_rows
    GROUP BY submission_uid
)
SELECT
    session_type_code,
    session_type_name,
    count(*) AS sessions,
    sum(malaria_transmission_beneficiaries)
        AS malaria_transmission_beneficiaries,
    sum(itns_usage_beneficiaries) AS itns_usage_beneficiaries,
    sum(lsm_beneficiaries) AS lsm_beneficiaries,
    sum(
        COALESCE(malaria_transmission_beneficiaries, 0)
        + COALESCE(itns_usage_beneficiaries, 0)
        + COALESCE(lsm_beneficiaries, 0)
    ) AS total_beneficiaries
FROM awareness
GROUP BY session_type_code, session_type_name
ORDER BY session_type_code;

\echo '2) Direct case-register candidate case/test/result measures'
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
field_rows AS (
    SELECT
        c.submission_uid,
        COALESCE(cfg.output_safe_name, ce.safe_name) AS output_safe_name,
        tc.value_text,
        tc.value_bool,
        tc.value_ref_uid,
        ov.code AS option_code,
        ov.name AS option_name
    FROM iccm_work.iccm_observed_participation_context c
    JOIN public.tall_canonical tc
        ON tc.submission_uid = c.submission_uid
       AND tc.activity_uid = c.activity_uid
       AND tc.template_uid = c.template_uid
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
    WHERE c.observed_lane = 'chv_direct_work'
      AND c.work_type = 'case_register'
      AND c.context_status IN ('valid', 'valid_with_warning')
),
case_row AS (
    SELECT
        submission_uid,
        max(option_code) FILTER (WHERE output_safe_name = 'gender') AS gender_code,
        max(option_code) FILTER (WHERE output_safe_name = 'is_test_preformed')
            AS is_test_performed_code,
        max(option_code) FILTER (WHERE output_safe_name = 'testresult')
            AS test_result_code,
        max(option_code) FILTER (WHERE output_safe_name = 'severity')
            AS severity_code,
        max(option_code) FILTER (WHERE output_safe_name = 'treatment')
            AS treatment_code,
        bool_or(value_bool) FILTER (WHERE output_safe_name = 'pregnant')
            AS pregnant_bool
    FROM field_rows
    GROUP BY submission_uid
)
SELECT
    count(*) AS case_rows,
    count(*) FILTER (WHERE is_test_performed_code IS NOT NULL)
        AS rows_with_test_performed_field,
    count(*) FILTER (WHERE lower(is_test_performed_code) = 'yes')
        AS test_performed_yes,
    count(*) FILTER (WHERE lower(is_test_performed_code) = 'no')
        AS test_performed_no,
    count(*) FILTER (WHERE test_result_code IS NOT NULL)
        AS rows_with_test_result,
    count(*) FILTER (WHERE lower(test_result_code) = 'negative') AS negative_results,
    count(*) FILTER (WHERE lower(test_result_code) = 'pf') AS pf_results,
    count(*) FILTER (WHERE lower(test_result_code) = 'pv') AS pv_results,
    count(*) FILTER (WHERE lower(test_result_code) = 'mixed') AS mixed_results,
    count(*) FILTER (WHERE lower(test_result_code) IN ('pf', 'pv', 'mixed'))
        AS confirmed_positive_results,
    count(*) FILTER (WHERE lower(severity_code) = 'severe') AS severe_rows,
    count(*) FILTER (WHERE lower(severity_code) = 'simple') AS simple_rows,
    count(*) FILTER (WHERE treatment_code IS NOT NULL) AS rows_with_treatment,
    count(*) FILTER (WHERE lower(treatment_code) = 'stockout') AS treatment_stockout_rows,
    count(*) FILTER (WHERE pregnant_bool) AS pregnant_true_rows
FROM case_row;

\echo '3) Direct case-register option distributions'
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
field_rows AS (
    SELECT
        COALESCE(cfg.output_safe_name, ce.safe_name) AS output_safe_name,
        ov.code AS option_code,
        ov.name AS option_name,
        count(*) AS rows
    FROM iccm_work.iccm_observed_participation_context c
    JOIN public.tall_canonical tc
        ON tc.submission_uid = c.submission_uid
       AND tc.activity_uid = c.activity_uid
       AND tc.template_uid = c.template_uid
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
    WHERE c.observed_lane = 'chv_direct_work'
      AND c.work_type = 'case_register'
      AND c.context_status IN ('valid', 'valid_with_warning')
      AND COALESCE(cfg.output_safe_name, ce.safe_name) IN (
          'gender',
          'is_test_preformed',
          'testresult',
          'severity',
          'treatment',
          'detectiontype',
          'chv_cm_type_no'
      )
    GROUP BY COALESCE(cfg.output_safe_name, ce.safe_name), ov.code, ov.name
)
SELECT *
FROM field_rows
ORDER BY output_safe_name, rows DESC, option_code;

\echo '4) Direct stock-consumption fields'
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
field_rows AS (
    SELECT
        tc.submission_uid,
        tc.repeat_instance_id,
        tc.value_number,
        tc.value_text,
        tc.value_ref_uid,
        COALESCE(cfg.output_safe_name, ce.safe_name) AS output_safe_name,
        ce.display_label,
        ce.canonical_path,
        ce.data_type,
        ce.semantic_type,
        ce.parent_repeat_id,
        ov.code AS option_code,
        ov.name AS option_name
    FROM iccm_work.iccm_observed_participation_context c
    JOIN public.tall_canonical tc
        ON tc.submission_uid = c.submission_uid
       AND tc.activity_uid = c.activity_uid
       AND tc.template_uid = c.template_uid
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
    WHERE c.observed_lane = 'chv_direct_work'
      AND c.work_type = 'stock_consumption'
      AND c.context_status IN ('valid', 'valid_with_warning')
)
SELECT
    output_safe_name,
    display_label,
    canonical_path,
    data_type,
    semantic_type,
    parent_repeat_id,
    count(*) AS rows,
    count(DISTINCT submission_uid) AS submissions,
    count(DISTINCT repeat_instance_id) FILTER (
        WHERE repeat_instance_id IS NOT NULL
    ) AS repeat_instances,
    count(*) FILTER (WHERE value_number IS NOT NULL) AS number_rows,
    min(value_number) AS min_value_number,
    max(value_number) AS max_value_number,
    sum(value_number) AS sum_value_number,
    count(*) FILTER (WHERE value_ref_uid IS NOT NULL) AS ref_rows,
    count(DISTINCT option_code) FILTER (WHERE option_code IS NOT NULL)
        AS distinct_option_codes
FROM field_rows
GROUP BY
    output_safe_name,
    display_label,
    canonical_path,
    data_type,
    semantic_type,
    parent_repeat_id
ORDER BY canonical_path, output_safe_name;

\echo '5) Direct stock-consumption option values'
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
field_rows AS (
    SELECT
        COALESCE(cfg.output_safe_name, ce.safe_name) AS output_safe_name,
        ov.code AS option_code,
        ov.name AS option_name,
        count(*) AS rows
    FROM iccm_work.iccm_observed_participation_context c
    JOIN public.tall_canonical tc
        ON tc.submission_uid = c.submission_uid
       AND tc.activity_uid = c.activity_uid
       AND tc.template_uid = c.template_uid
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
    WHERE c.observed_lane = 'chv_direct_work'
      AND c.work_type = 'stock_consumption'
      AND c.context_status IN ('valid', 'valid_with_warning')
      AND tc.value_ref_uid IS NOT NULL
    GROUP BY COALESCE(cfg.output_safe_name, ce.safe_name), ov.code, ov.name
)
SELECT *
FROM field_rows
ORDER BY output_safe_name, rows DESC, option_code;

\echo '6) TFC monthly support numeric fields for reconciliation only'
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
field_rows AS (
    SELECT
        tc.submission_uid,
        tc.value_number,
        COALESCE(cfg.output_safe_name, ce.safe_name) AS output_safe_name,
        ce.display_label,
        ce.canonical_path
    FROM iccm_work.iccm_observed_participation_context c
    JOIN public.tall_canonical tc
        ON tc.submission_uid = c.submission_uid
       AND tc.activity_uid = c.activity_uid
       AND tc.template_uid = c.template_uid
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
    WHERE c.observed_lane = 'tfc_monthly_support'
      AND c.work_type = 'tfc_monthly_report'
      AND c.context_status IN ('valid', 'valid_with_warning')
      AND tc.value_number IS NOT NULL
      AND COALESCE(cfg.output_safe_name, ce.safe_name) ~* (
          'case|tested|treated|referred|severe|simple|pf|pv|mixed|rdt|mrdt|act|session|beneficiaries'
      )
)
SELECT
    output_safe_name,
    display_label,
    canonical_path,
    count(*) AS number_rows,
    count(DISTINCT submission_uid) AS submissions,
    min(value_number) AS min_value_number,
    percentile_cont(0.5) WITHIN GROUP (ORDER BY value_number)
        AS median_value_number,
    max(value_number) AS max_value_number,
    sum(value_number) AS sum_value_number
FROM field_rows
GROUP BY output_safe_name, display_label, canonical_path
ORDER BY output_safe_name;

\echo '7) Direct CHV submitted activity-date fields'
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
field_rows AS (
    SELECT
        c.work_type,
        c.template_code,
        c.submission_uid,
        COALESCE(cfg.output_safe_name, ce.safe_name) AS output_safe_name,
        ce.display_label,
        ce.canonical_path,
        tc.value_text
    FROM iccm_work.iccm_observed_participation_context c
    JOIN public.tall_canonical tc
        ON tc.submission_uid = c.submission_uid
       AND tc.activity_uid = c.activity_uid
       AND tc.template_uid = c.template_uid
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
    WHERE c.observed_lane = 'chv_direct_work'
      AND c.context_status IN ('valid', 'valid_with_warning')
      AND COALESCE(cfg.output_safe_name, ce.safe_name) IN (
          'sessiondate',
          'visitdate',
          'month'
      )
)
SELECT
    work_type,
    template_code,
    output_safe_name,
    display_label,
    canonical_path,
    count(*) AS rows,
    count(DISTINCT submission_uid) AS submissions,
    min(value_text) AS min_value_text,
    max(value_text) AS max_value_text,
    count(DISTINCT value_text) AS distinct_values
FROM field_rows
GROUP BY
    work_type,
    template_code,
    output_safe_name,
    display_label,
    canonical_path
ORDER BY work_type, output_safe_name;
