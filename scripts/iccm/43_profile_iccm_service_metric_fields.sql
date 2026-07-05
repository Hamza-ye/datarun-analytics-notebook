-- Profile candidate ICCM service metric fields from the current-path source.
--
-- Read-only. This does not accept metric semantics. It identifies exact
-- canonical elements and value distributions that can feed the first
-- iccm_service_metric_period candidate.

\pset null 'NULL'

\echo '1) Current-path observed context rows by lane/work type'
SELECT
    observed_lane,
    work_type,
    template_code,
    observed_status,
    context_status,
    count(*) AS rows,
    count(DISTINCT submission_uid) AS submissions,
    count(DISTINCT actor_team_uid) AS actor_teams,
    count(DISTINCT observed_chv_team_uid) FILTER (
        WHERE observed_chv_team_uid IS NOT NULL
    ) AS observed_chv_teams,
    count(DISTINCT target_chv_team_uid) FILTER (
        WHERE target_chv_team_uid IS NOT NULL
    ) AS target_chv_teams
FROM iccm_work.iccm_observed_participation_context
GROUP BY
    observed_lane,
    work_type,
    template_code,
    observed_status,
    context_status
ORDER BY observed_lane, work_type, observed_status, context_status;

\echo '2) Canonical fields observed in current-path rows'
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
        c.observed_lane,
        c.work_type,
        c.template_uid,
        c.template_code,
        tc.submission_uid,
        tc.instance_key,
        tc.repeat_instance_id,
        tc.canonical_element_id,
        tc.element_path,
        tc.value_text,
        tc.value_number,
        tc.value_bool,
        tc.value_json,
        tc.value_ref_uid,
        tc.value_ref_type,
        ce.safe_name AS canonical_safe_name,
        ce.preferred_name,
        ce.display_label,
        ce.canonical_path,
        ce.data_type,
        ce.semantic_type,
        ce.parent_repeat_id,
        cfg.output_safe_name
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
)
SELECT
    observed_lane,
    work_type,
    template_code,
    canonical_element_id,
    COALESCE(output_safe_name, canonical_safe_name) AS output_safe_name,
    canonical_safe_name,
    preferred_name,
    display_label,
    canonical_path,
    element_path,
    data_type,
    semantic_type,
    parent_repeat_id,
    count(*) AS tall_rows,
    count(DISTINCT submission_uid) AS submissions,
    count(DISTINCT instance_key) AS instances,
    count(DISTINCT repeat_instance_id) FILTER (
        WHERE repeat_instance_id IS NOT NULL
    ) AS repeat_instances,
    count(*) FILTER (WHERE value_number IS NOT NULL) AS number_rows,
    min(value_number) AS min_value_number,
    max(value_number) AS max_value_number,
    sum(value_number) AS sum_value_number,
    count(*) FILTER (WHERE value_text IS NOT NULL) AS text_rows,
    count(DISTINCT value_text) FILTER (WHERE value_text IS NOT NULL)
        AS distinct_text_values,
    count(*) FILTER (WHERE value_bool IS NOT NULL) AS bool_rows,
    count(*) FILTER (WHERE value_json IS NOT NULL) AS json_rows,
    count(*) FILTER (WHERE value_ref_uid IS NOT NULL) AS ref_rows
FROM field_rows
GROUP BY
    observed_lane,
    work_type,
    template_code,
    canonical_element_id,
    COALESCE(output_safe_name, canonical_safe_name),
    canonical_safe_name,
    preferred_name,
    display_label,
    canonical_path,
    element_path,
    data_type,
    semantic_type,
    parent_repeat_id
ORDER BY observed_lane, work_type, template_code, canonical_path, canonical_element_id;

\echo '3) Candidate metric-like fields by name/path scan'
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
        c.observed_lane,
        c.work_type,
        c.template_code,
        tc.submission_uid,
        tc.instance_key,
        tc.repeat_instance_id,
        tc.canonical_element_id,
        tc.value_text,
        tc.value_number,
        tc.value_bool,
        tc.value_json,
        tc.value_ref_uid,
        ce.safe_name AS canonical_safe_name,
        ce.preferred_name,
        ce.display_label,
        ce.canonical_path,
        ce.data_type,
        ce.semantic_type,
        ce.parent_repeat_id,
        cfg.output_safe_name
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
),
profiled AS (
    SELECT
        observed_lane,
        work_type,
        template_code,
        canonical_element_id,
        COALESCE(output_safe_name, canonical_safe_name) AS output_safe_name,
        canonical_safe_name,
        preferred_name,
        display_label,
        canonical_path,
        data_type,
        semantic_type,
        parent_repeat_id,
        count(*) AS tall_rows,
        count(DISTINCT submission_uid) AS submissions,
        count(DISTINCT instance_key) AS instances,
        count(DISTINCT repeat_instance_id) FILTER (
            WHERE repeat_instance_id IS NOT NULL
        ) AS repeat_instances,
        count(*) FILTER (WHERE value_number IS NOT NULL) AS number_rows,
        min(value_number) AS min_value_number,
        max(value_number) AS max_value_number,
        sum(value_number) AS sum_value_number,
        count(DISTINCT value_text) FILTER (WHERE value_text IS NOT NULL)
            AS distinct_text_values,
        count(*) FILTER (WHERE value_ref_uid IS NOT NULL) AS ref_rows
    FROM field_rows
    GROUP BY
        observed_lane,
        work_type,
        template_code,
        canonical_element_id,
        COALESCE(output_safe_name, canonical_safe_name),
        canonical_safe_name,
        preferred_name,
        display_label,
        canonical_path,
        data_type,
        semantic_type,
        parent_repeat_id
)
SELECT *
FROM profiled
WHERE concat_ws(
        ' ',
        output_safe_name,
        canonical_safe_name,
        preferred_name,
        display_label,
        canonical_path
      ) ~* '(case|malaria|positive|negative|test|rdt|micros|fever|treat|refer|death|awareness|session|beneficiar|attend|stock|consum|act|alq|art|prima|pregnan|age|sex|gender|male|female|child)'
ORDER BY observed_lane, work_type, template_code, output_safe_name, canonical_element_id;

\echo '4) Option/reference values for candidate metric-like fields'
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
        c.observed_lane,
        c.work_type,
        c.template_code,
        tc.canonical_element_id,
        tc.value_text,
        tc.value_ref_uid,
        ce.safe_name AS canonical_safe_name,
        ce.display_label,
        ce.canonical_path,
        ce.semantic_type,
        cfg.output_safe_name,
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
),
candidate_field AS (
    SELECT *
    FROM field_rows
    WHERE concat_ws(
            ' ',
            COALESCE(output_safe_name, canonical_safe_name),
            canonical_safe_name,
            display_label,
            canonical_path
          ) ~* '(case|malaria|positive|negative|test|rdt|micros|fever|treat|refer|death|awareness|session|beneficiar|attend|stock|consum|act|alq|art|prima|pregnan|age|sex|gender|male|female|child)'
)
SELECT
    observed_lane,
    work_type,
    template_code,
    canonical_element_id,
    COALESCE(output_safe_name, canonical_safe_name) AS output_safe_name,
    display_label,
    semantic_type,
    value_ref_uid,
    option_code,
    option_name,
    value_text,
    count(*) AS rows,
    count(DISTINCT value_text) AS distinct_text_values
FROM candidate_field
WHERE value_ref_uid IS NOT NULL
   OR semantic_type ILIKE '%Option%'
GROUP BY
    observed_lane,
    work_type,
    template_code,
    canonical_element_id,
    COALESCE(output_safe_name, canonical_safe_name),
    display_label,
    semantic_type,
    value_ref_uid,
    option_code,
    option_name,
    value_text
ORDER BY observed_lane, work_type, output_safe_name, rows DESC;

\echo '5) Numeric candidate fields with distributions'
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
        c.observed_lane,
        c.work_type,
        c.template_code,
        tc.submission_uid,
        tc.instance_key,
        tc.repeat_instance_id,
        tc.canonical_element_id,
        tc.value_number,
        ce.safe_name AS canonical_safe_name,
        ce.display_label,
        ce.canonical_path,
        ce.data_type,
        ce.semantic_type,
        ce.parent_repeat_id,
        cfg.output_safe_name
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
),
candidate_numeric AS (
    SELECT *
    FROM field_rows
    WHERE value_number IS NOT NULL
      AND concat_ws(
            ' ',
            COALESCE(output_safe_name, canonical_safe_name),
            canonical_safe_name,
            display_label,
            canonical_path
          ) ~* '(case|malaria|positive|negative|test|rdt|micros|fever|treat|refer|death|awareness|session|beneficiar|attend|stock|consum|act|alq|art|prima|pregnan|age|child)'
)
SELECT
    observed_lane,
    work_type,
    template_code,
    canonical_element_id,
    COALESCE(output_safe_name, canonical_safe_name) AS output_safe_name,
    display_label,
    canonical_path,
    data_type,
    semantic_type,
    parent_repeat_id,
    count(*) AS number_rows,
    count(DISTINCT submission_uid) AS submissions,
    count(DISTINCT repeat_instance_id) FILTER (
        WHERE repeat_instance_id IS NOT NULL
    ) AS repeat_instances,
    min(value_number) AS min_value_number,
    percentile_cont(0.5) WITHIN GROUP (ORDER BY value_number)
        AS median_value_number,
    percentile_cont(0.95) WITHIN GROUP (ORDER BY value_number)
        AS p95_value_number,
    max(value_number) AS max_value_number,
    sum(value_number) AS sum_value_number
FROM candidate_numeric
GROUP BY
    observed_lane,
    work_type,
    template_code,
    canonical_element_id,
    COALESCE(output_safe_name, canonical_safe_name),
    display_label,
    canonical_path,
    data_type,
    semantic_type,
    parent_repeat_id
ORDER BY observed_lane, work_type, output_safe_name, canonical_element_id;
