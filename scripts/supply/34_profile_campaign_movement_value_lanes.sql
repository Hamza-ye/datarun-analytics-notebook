-- Profile campaign movement value lanes.
--
-- This is a read-only pressure test for campaign movement quantity/product
-- evidence. It does not create a ledger, stock balance, product master,
-- reconciliation surface, closeout, or campaign custody policy.
--
-- Activity/template rows are selected by UID. Codes are labels only.

\pset null 'NULL'

DROP TABLE IF EXISTS campaign_value_template_scope;
CREATE TEMP TABLE campaign_value_template_scope (
    slice_name text NOT NULL,
    activity_uid text NOT NULL,
    template_uid text NOT NULL,
    template_lane text NOT NULL,
    observed_projection_expected boolean NOT NULL
);

INSERT INTO campaign_value_template_scope (
    slice_name,
    activity_uid,
    template_uid,
    template_lane,
    observed_projection_expected
)
VALUES
    (
        'amdd_team_receipt_return',
        'JD0PHjVL1r5',
        'KyX2QVNHAy5',
        'team_receipt',
        true
    ),
    (
        'amdd_team_receipt_return',
        'JD0PHjVL1r5',
        'PBPpagrcHRm',
        'team_return',
        true
    ),
    (
        'itn_phase3_planned_scope',
        'fKKNnWExj5l',
        'A3Ao5Dsxyac',
        'manager_issue',
        false
    ),
    (
        'itn_phase3_planned_scope',
        'fKKNnWExj5l',
        'pBLU5LcKCVF',
        'manager_review_reconciliation',
        false
    ),
    (
        'itn_phase3_planned_scope',
        'fKKNnWExj5l',
        'oHpNiSgUOT4',
        'holder_team_receipt',
        false
    ),
    (
        'itn_phase3_planned_scope',
        'fKKNnWExj5l',
        'Tcf3Ks9ZRpB',
        'field_distribution',
        false
    );

DROP TABLE IF EXISTS campaign_value_field_dictionary;
CREATE TEMP TABLE campaign_value_field_dictionary AS
WITH field_base AS (
    SELECT
        ts.slice_name,
        ts.activity_uid,
        act.code AS activity_code,
        act.name AS activity_name,
        ts.template_uid,
        dt.code AS template_code,
        dt.name AS template_name,
        ts.template_lane,
        ts.observed_projection_expected,
        ce.id AS canonical_element_id,
        ce.safe_name,
        ce.canonical_path,
        ce.display_label,
        ce.data_type,
        ce.semantic_type,
        ce.parent_repeat_id,
        parent_repeat.canonical_path AS parent_repeat_path,
        COALESCE(cec.safe_name_override, cec.safe_name) AS output_name,
        lower(
            COALESCE(ce.safe_name, '') || ' ' ||
            COALESCE(ce.canonical_path, '') || ' ' ||
            COALESCE(ce.display_label::text, '') || ' ' ||
            COALESCE(cec.safe_name_override, cec.safe_name, '')
        ) AS search_text
    FROM campaign_value_template_scope ts
    JOIN public.activity act
        ON act.uid = ts.activity_uid
    JOIN public.data_template dt
        ON dt.uid = ts.template_uid
    JOIN public.canonical_element ce
        ON ce.template_uid = ts.template_uid
    LEFT JOIN public.canonical_element parent_repeat
        ON parent_repeat.id = ce.parent_repeat_id
    LEFT JOIN public.canonical_element_config cec
        ON cec.canonical_element_id = ce.id
       AND COALESCE(cec.disabled, false) = false
)
SELECT
    *,
    CASE
        WHEN semantic_type = 'Team' THEN 'team_reference'
        WHEN data_type = 'TIMESTAMP' OR search_text ~ '(date|day|workday)'
            THEN 'date_or_period'
        WHEN data_type IN ('INTEGER', 'DECIMAL')
         AND search_text ~ '(quantity|qty|count|itns|remaining|dispensed|distributed|difference|balance|uom|nets)'
            THEN 'quantity_candidate'
        WHEN semantic_type = 'Option'
         AND search_text ~ '(commodity|category|product|item|drug|uom|unit|transaction|from_to|source|destination|type)'
            THEN 'option_value_candidate'
        WHEN semantic_type = 'Option' THEN 'option_context'
        WHEN data_type IN ('INTEGER', 'DECIMAL') THEN 'numeric_context'
        ELSE 'other'
    END AS value_lane_hint
FROM field_base;

CREATE INDEX campaign_value_field_dict_template_idx
    ON campaign_value_field_dictionary (activity_uid, template_uid);

CREATE INDEX campaign_value_field_dict_element_idx
    ON campaign_value_field_dictionary (canonical_element_id);

\echo '1) Template field-lane inventory'
SELECT
    slice_name,
    activity_code,
    activity_uid,
    template_lane,
    template_code,
    template_uid,
    count(*) AS fields,
    count(*) FILTER (WHERE value_lane_hint = 'team_reference') AS team_fields,
    count(*) FILTER (WHERE value_lane_hint = 'quantity_candidate')
        AS quantity_candidate_fields,
    count(*) FILTER (WHERE value_lane_hint = 'option_value_candidate')
        AS option_value_candidate_fields,
    count(*) FILTER (WHERE value_lane_hint = 'date_or_period')
        AS date_or_period_fields,
    count(*) FILTER (WHERE semantic_type = 'Repeat') AS repeat_fields
FROM campaign_value_field_dictionary
GROUP BY
    slice_name,
    activity_code,
    activity_uid,
    template_lane,
    template_code,
    template_uid
ORDER BY slice_name, template_lane, template_code;

\echo '2) Candidate value fields'
SELECT
    slice_name,
    template_lane,
    template_code,
    template_uid,
    value_lane_hint,
    canonical_element_id,
    safe_name,
    canonical_path,
    output_name,
    data_type,
    semantic_type,
    parent_repeat_path
FROM campaign_value_field_dictionary
WHERE value_lane_hint <> 'other'
ORDER BY
    slice_name,
    template_lane,
    template_code,
    value_lane_hint,
    parent_repeat_path NULLS FIRST,
    canonical_path;

\echo '3) Observed AMDD source coverage for scoped templates'
WITH observed_events AS (
    SELECT
        ds.activity_uid,
        ds.template_uid,
        CASE WHEN e.parent_event_id IS NULL THEN 'root' ELSE 'detail' END
            AS row_role,
        ds.uid AS submission_uid,
        e.event_id
    FROM public.data_submission ds
    JOIN campaign_value_template_scope ts
        ON ts.activity_uid = ds.activity_uid
       AND ts.template_uid = ds.template_uid
       AND ts.observed_projection_expected
    JOIN public.events e
        ON e.submission_uid = ds.uid
       AND e.activity_uid = ds.activity_uid
       AND e.template_uid = ds.template_uid
       AND e.deleted_at IS NULL
    WHERE COALESCE(ds.deleted, false) = false
      AND ds.deleted_at IS NULL
)
SELECT
    fd.template_lane,
    fd.template_code,
    fd.template_uid,
    oe.row_role,
    count(DISTINCT oe.submission_uid) AS submissions,
    count(DISTINCT oe.event_id) AS events
FROM observed_events oe
JOIN campaign_value_field_dictionary fd
    ON fd.activity_uid = oe.activity_uid
   AND fd.template_uid = oe.template_uid
GROUP BY fd.template_lane, fd.template_code, fd.template_uid, oe.row_role
ORDER BY fd.template_lane, oe.row_role;

\echo '4) Observed AMDD value coverage by field'
WITH observed_values AS (
    SELECT
        fd.template_lane,
        fd.template_code,
        fd.template_uid,
        fd.value_lane_hint,
        fd.canonical_element_id,
        fd.safe_name,
        fd.canonical_path,
        fd.output_name,
        fd.data_type,
        fd.semantic_type,
        fd.parent_repeat_path,
        CASE WHEN e.parent_event_id IS NULL THEN 'root' ELSE 'detail' END
            AS row_role,
        ds.uid AS submission_uid,
        e.event_id,
        tc.tall_id,
        tc.value_text,
        tc.value_number,
        tc.value_ref_type,
        tc.value_ref_uid
    FROM public.data_submission ds
    JOIN campaign_value_template_scope ts
        ON ts.activity_uid = ds.activity_uid
       AND ts.template_uid = ds.template_uid
       AND ts.observed_projection_expected
    JOIN public.events e
        ON e.submission_uid = ds.uid
       AND e.activity_uid = ds.activity_uid
       AND e.template_uid = ds.template_uid
       AND e.deleted_at IS NULL
    JOIN public.tall_canonical tc
        ON tc.submission_uid = ds.uid
       AND tc.activity_uid = ds.activity_uid
       AND tc.template_uid = ds.template_uid
       AND tc.instance_key = e.event_id
    JOIN campaign_value_field_dictionary fd
        ON fd.canonical_element_id = tc.canonical_element_id
    WHERE COALESCE(ds.deleted, false) = false
      AND ds.deleted_at IS NULL
)
SELECT
    template_lane,
    template_code,
    template_uid,
    row_role,
    value_lane_hint,
    canonical_element_id,
    safe_name,
    canonical_path,
    output_name,
    data_type,
    semantic_type,
    parent_repeat_path,
    count(*) AS tall_rows,
    count(DISTINCT submission_uid) AS submissions,
    count(DISTINCT event_id) AS events,
    count(*) FILTER (WHERE value_text IS NOT NULL) AS value_text_rows,
    count(*) FILTER (WHERE value_number IS NOT NULL) AS value_number_rows,
    count(*) FILTER (WHERE value_ref_uid IS NOT NULL) AS value_ref_rows,
    count(DISTINCT value_ref_uid) FILTER (WHERE value_ref_uid IS NOT NULL)
        AS distinct_ref_uids,
    count(DISTINCT value_text) FILTER (WHERE value_text IS NOT NULL)
        AS distinct_value_texts,
    min(value_number) AS min_value_number,
    max(value_number) AS max_value_number,
    sum(value_number) AS sum_value_number
FROM observed_values
GROUP BY
    template_lane,
    template_code,
    template_uid,
    row_role,
    value_lane_hint,
    canonical_element_id,
    safe_name,
    canonical_path,
    output_name,
    data_type,
    semantic_type,
    parent_repeat_path
ORDER BY
    template_lane,
    row_role,
    value_lane_hint,
    canonical_path;

\echo '5) Observed AMDD option reference values'
WITH observed_refs AS (
    SELECT
        fd.template_lane,
        fd.template_code,
        fd.value_lane_hint,
        fd.safe_name,
        fd.canonical_path,
        tc.value_text,
        tc.value_ref_type,
        tc.value_ref_uid,
        ov.code AS option_code,
        ov.name AS option_name,
        count(*) AS rows
    FROM public.data_submission ds
    JOIN campaign_value_template_scope ts
        ON ts.activity_uid = ds.activity_uid
       AND ts.template_uid = ds.template_uid
       AND ts.observed_projection_expected
    JOIN public.tall_canonical tc
        ON tc.submission_uid = ds.uid
       AND tc.activity_uid = ds.activity_uid
       AND tc.template_uid = ds.template_uid
    JOIN campaign_value_field_dictionary fd
        ON fd.canonical_element_id = tc.canonical_element_id
    LEFT JOIN public.option_value ov
        ON tc.value_ref_type = 'Option'
       AND ov.uid = tc.value_ref_uid
    WHERE COALESCE(ds.deleted, false) = false
      AND ds.deleted_at IS NULL
      AND tc.value_ref_type = 'Option'
      AND tc.value_ref_uid IS NOT NULL
    GROUP BY
        fd.template_lane,
        fd.template_code,
        fd.value_lane_hint,
        fd.safe_name,
        fd.canonical_path,
        tc.value_text,
        tc.value_ref_type,
        tc.value_ref_uid,
        ov.code,
        ov.name
)
SELECT *
FROM observed_refs
ORDER BY template_lane, canonical_path, rows DESC, value_text
LIMIT 200;

\echo '5b) Observed AMDD team reference summary'
SELECT
    fd.template_lane,
    fd.template_code,
    fd.safe_name,
    fd.canonical_path,
    count(*) AS rows,
    count(DISTINCT tc.value_ref_uid) AS selected_teams,
    count(*) FILTER (WHERE selected_team.uid IS NULL)
        AS unresolved_selected_team_rows
FROM public.data_submission ds
JOIN campaign_value_template_scope ts
    ON ts.activity_uid = ds.activity_uid
   AND ts.template_uid = ds.template_uid
   AND ts.observed_projection_expected
JOIN public.tall_canonical tc
    ON tc.submission_uid = ds.uid
   AND tc.activity_uid = ds.activity_uid
   AND tc.template_uid = ds.template_uid
JOIN campaign_value_field_dictionary fd
    ON fd.canonical_element_id = tc.canonical_element_id
LEFT JOIN public.team selected_team
    ON tc.value_ref_type = 'Team'
   AND selected_team.uid = tc.value_ref_uid
WHERE COALESCE(ds.deleted, false) = false
  AND ds.deleted_at IS NULL
  AND tc.value_ref_type = 'Team'
GROUP BY
    fd.template_lane,
    fd.template_code,
    fd.safe_name,
    fd.canonical_path
ORDER BY fd.template_lane, fd.canonical_path;

\echo '6) Observed AMDD numeric value candidates'
WITH observed_numbers AS (
    SELECT
        fd.template_lane,
        fd.template_code,
        fd.value_lane_hint,
        fd.safe_name,
        fd.canonical_path,
        CASE WHEN e.parent_event_id IS NULL THEN 'root' ELSE 'detail' END
            AS row_role,
        tc.value_number
    FROM public.data_submission ds
    JOIN campaign_value_template_scope ts
        ON ts.activity_uid = ds.activity_uid
       AND ts.template_uid = ds.template_uid
       AND ts.observed_projection_expected
    JOIN public.events e
        ON e.submission_uid = ds.uid
       AND e.activity_uid = ds.activity_uid
       AND e.template_uid = ds.template_uid
       AND e.deleted_at IS NULL
    JOIN public.tall_canonical tc
        ON tc.submission_uid = ds.uid
       AND tc.activity_uid = ds.activity_uid
       AND tc.template_uid = ds.template_uid
       AND tc.instance_key = e.event_id
    JOIN campaign_value_field_dictionary fd
        ON fd.canonical_element_id = tc.canonical_element_id
    WHERE COALESCE(ds.deleted, false) = false
      AND ds.deleted_at IS NULL
      AND fd.data_type IN ('INTEGER', 'DECIMAL')
)
SELECT
    template_lane,
    template_code,
    value_lane_hint,
    safe_name,
    canonical_path,
    row_role,
    count(*) AS rows,
    count(*) FILTER (WHERE value_number IS NULL) AS rows_without_number,
    min(value_number) AS min_value_number,
    max(value_number) AS max_value_number,
    sum(value_number) AS sum_value_number
FROM observed_numbers
GROUP BY
    template_lane,
    template_code,
    value_lane_hint,
    safe_name,
    canonical_path,
    row_role
ORDER BY template_lane, row_role, value_lane_hint, canonical_path;
