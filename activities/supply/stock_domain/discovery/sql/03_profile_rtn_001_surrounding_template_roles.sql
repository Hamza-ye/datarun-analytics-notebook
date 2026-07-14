-- RTN-001 read-only role evidence for currently configured surrounding
-- templates under malariaunits_hfs. This profile does not assign movement or
-- stock-effect semantics.

\pset null 'NULL'
\pset pager off
\timing on

BEGIN TRANSACTION READ ONLY;

\echo 'RTN001R-01 health_facility_supply_301 canonical field population'
SELECT
    ce.safe_name,
    ce.canonical_path,
    ce.data_type,
    ce.semantic_type,
    count(*) AS tall_rows,
    count(DISTINCT tc.submission_uid) AS submissions,
    count(*) FILTER (WHERE tc.value_number IS NOT NULL) AS numeric_rows,
    count(*) FILTER (
        WHERE tc.value_text IS NOT NULL AND btrim(tc.value_text) <> ''
    ) AS text_rows,
    count(*) FILTER (WHERE tc.value_ref_uid IS NOT NULL) AS reference_rows,
    min(tc.value_number) AS min_numeric_value,
    max(tc.value_number) AS max_numeric_value
FROM public.tall_canonical tc
JOIN public.canonical_element ce
    ON ce.id = tc.canonical_element_id
   AND ce.template_uid = tc.template_uid
JOIN public.data_submission ds
    ON ds.uid = tc.submission_uid
   AND ds.activity_uid = tc.activity_uid
   AND ds.template_uid = tc.template_uid
WHERE tc.activity_uid = 'OKP7MWeEEZe'
  AND tc.template_uid = 'M3fdtzBSpn8'
  AND NOT COALESCE(ds.deleted, false)
  AND ds.deleted_at IS NULL
GROUP BY ce.safe_name, ce.canonical_path, ce.data_type, ce.semantic_type
ORDER BY ce.canonical_path;

\echo 'RTN001R-02 health_facility_supply_301 option categories without labels from names alone'
SELECT
    ce.safe_name,
    ce.canonical_path,
    COALESCE(ov.code, tc.value_text, tc.value_ref_uid) AS source_option_code,
    ov.name AS source_option_name,
    count(*) AS tall_rows,
    count(DISTINCT tc.submission_uid) AS submissions
FROM public.tall_canonical tc
JOIN public.canonical_element ce
    ON ce.id = tc.canonical_element_id
   AND ce.template_uid = tc.template_uid
JOIN public.data_submission ds
    ON ds.uid = tc.submission_uid
   AND ds.activity_uid = tc.activity_uid
   AND ds.template_uid = tc.template_uid
LEFT JOIN public.option_value ov
    ON tc.value_ref_type = 'Option'
   AND ov.uid = tc.value_ref_uid
WHERE tc.activity_uid = 'OKP7MWeEEZe'
  AND tc.template_uid = 'M3fdtzBSpn8'
  AND NOT COALESCE(ds.deleted, false)
  AND ds.deleted_at IS NULL
  AND ce.safe_name IN (
      'amd',
      'month_name',
      'supply_team_type',
      'external_supply_permanence',
      'supply_months'
  )
GROUP BY
    ce.safe_name,
    ce.canonical_path,
    COALESCE(ov.code, tc.value_text, tc.value_ref_uid),
    ov.name
ORDER BY ce.safe_name, tall_rows DESC, source_option_code;

\echo 'RTN001R-03 health_facility_supply_301 time fields'
SELECT
    ce.safe_name,
    count(*) AS tall_rows,
    count(DISTINCT tc.submission_uid) AS submissions,
    min(
        CASE
            WHEN left(tc.value_text, 10) ~ '^\d{4}-\d{2}-\d{2}$'
                THEN left(tc.value_text, 10)::date
        END
    ) AS min_parsed_date,
    max(
        CASE
            WHEN left(tc.value_text, 10) ~ '^\d{4}-\d{2}-\d{2}$'
                THEN left(tc.value_text, 10)::date
        END
    ) AS max_parsed_date,
    count(*) FILTER (
        WHERE left(tc.value_text, 10) !~ '^\d{4}-\d{2}-\d{2}$'
    ) AS unparsed_rows
FROM public.tall_canonical tc
JOIN public.canonical_element ce
    ON ce.id = tc.canonical_element_id
   AND ce.template_uid = tc.template_uid
JOIN public.data_submission ds
    ON ds.uid = tc.submission_uid
   AND ds.activity_uid = tc.activity_uid
   AND ds.template_uid = tc.template_uid
WHERE tc.activity_uid = 'OKP7MWeEEZe'
  AND tc.template_uid = 'M3fdtzBSpn8'
  AND NOT COALESCE(ds.deleted, false)
  AND ds.deleted_at IS NULL
  AND ce.safe_name IN ('supply_date', 'visit_date_time')
GROUP BY ce.safe_name
ORDER BY ce.safe_name;

\echo 'RTN001R-04 routine disbursement invoice field population'
SELECT
    ce.safe_name,
    ce.canonical_path,
    ce.data_type,
    ce.semantic_type,
    count(*) AS tall_rows,
    count(DISTINCT tc.submission_uid) AS submissions,
    count(*) FILTER (WHERE tc.value_number IS NOT NULL) AS numeric_rows,
    count(*) FILTER (
        WHERE tc.value_text IS NOT NULL AND btrim(tc.value_text) <> ''
    ) AS text_rows,
    count(*) FILTER (WHERE tc.value_ref_uid IS NOT NULL) AS reference_rows
FROM public.tall_canonical tc
JOIN public.canonical_element ce
    ON ce.id = tc.canonical_element_id
   AND ce.template_uid = tc.template_uid
JOIN public.data_submission ds
    ON ds.uid = tc.submission_uid
   AND ds.activity_uid = tc.activity_uid
   AND ds.template_uid = tc.template_uid
WHERE tc.activity_uid = 'OKP7MWeEEZe'
  AND tc.template_uid = 'TL8aYAW2SkP'
  AND NOT COALESCE(ds.deleted, false)
  AND ds.deleted_at IS NULL
GROUP BY ce.safe_name, ce.canonical_path, ce.data_type, ce.semantic_type
ORDER BY ce.canonical_path;

\echo 'RTN001R-05 routine invoice category and submitted UOM evidence'
SELECT
    ce.safe_name,
    COALESCE(ov.code, tc.value_text, tc.value_ref_uid) AS source_value,
    ov.name AS source_option_name,
    count(*) AS tall_rows,
    count(DISTINCT tc.submission_uid) AS submissions
FROM public.tall_canonical tc
JOIN public.canonical_element ce
    ON ce.id = tc.canonical_element_id
   AND ce.template_uid = tc.template_uid
JOIN public.data_submission ds
    ON ds.uid = tc.submission_uid
   AND ds.activity_uid = tc.activity_uid
   AND ds.template_uid = tc.template_uid
LEFT JOIN public.option_value ov
    ON tc.value_ref_type = 'Option'
   AND ov.uid = tc.value_ref_uid
WHERE tc.activity_uid = 'OKP7MWeEEZe'
  AND tc.template_uid = 'TL8aYAW2SkP'
  AND NOT COALESCE(ds.deleted, false)
  AND ds.deleted_at IS NULL
  AND ce.safe_name IN ('wh_category', 'wh_uom')
GROUP BY
    ce.safe_name,
    COALESCE(ov.code, tc.value_text, tc.value_ref_uid),
    ov.name
ORDER BY ce.safe_name, tall_rows DESC, source_value;

\echo 'RTN001R-06 invoice versus hf_receipt assignment/date overlap only'
WITH root_date AS (
    SELECT
        tc.activity_uid,
        tc.template_uid,
        tc.submission_uid,
        tc.assignment_uid,
        max(
            CASE
                WHEN left(tc.value_text, 10) ~ '^\d{4}-\d{2}-\d{2}$'
                    THEN left(tc.value_text, 10)::date
            END
        ) AS business_date
    FROM public.tall_canonical tc
    JOIN public.canonical_element ce
        ON ce.id = tc.canonical_element_id
       AND ce.template_uid = tc.template_uid
    JOIN public.data_submission ds
        ON ds.uid = tc.submission_uid
       AND ds.activity_uid = tc.activity_uid
       AND ds.template_uid = tc.template_uid
    WHERE tc.activity_uid = 'OKP7MWeEEZe'
      AND tc.template_uid IN ('TL8aYAW2SkP', 'z0xxGWenaov')
      AND ce.safe_name = 'dateonly'
      AND NOT COALESCE(ds.deleted, false)
      AND ds.deleted_at IS NULL
    GROUP BY
        tc.activity_uid,
        tc.template_uid,
        tc.submission_uid,
        tc.assignment_uid
), invoice AS (
    SELECT * FROM root_date WHERE template_uid = 'TL8aYAW2SkP'
), receipt AS (
    SELECT * FROM root_date WHERE template_uid = 'z0xxGWenaov'
)
SELECT
    count(*) AS invoice_submissions,
    count(*) FILTER (
        WHERE EXISTS (
            SELECT 1
            FROM receipt r
            WHERE r.assignment_uid = i.assignment_uid
              AND r.business_date = i.business_date
        )
    ) AS invoices_with_same_assignment_date_receipt,
    count(*) FILTER (
        WHERE NOT EXISTS (
            SELECT 1
            FROM receipt r
            WHERE r.assignment_uid = i.assignment_uid
              AND r.business_date = i.business_date
        )
    ) AS invoices_without_same_assignment_date_receipt,
    count(DISTINCT (i.assignment_uid, i.business_date))
        AS distinct_invoice_assignment_dates
FROM invoice i;

\echo 'RTN001R-07 invoice assignment target and source-MU context coverage'
WITH invoice_root AS (
    SELECT DISTINCT
        e.submission_uid,
        e.assignment_uid,
        e.team_uid,
        e.org_unit_uid
    FROM public.events e
    JOIN public.data_submission ds
        ON ds.uid = e.submission_uid
       AND ds.activity_uid = e.activity_uid
       AND ds.template_uid = e.template_uid
    WHERE e.activity_uid = 'OKP7MWeEEZe'
      AND e.template_uid = 'TL8aYAW2SkP'
      AND e.parent_event_id IS NULL
      AND e.deleted_at IS NULL
      AND NOT COALESCE(ds.deleted, false)
      AND ds.deleted_at IS NULL
)
SELECT
    count(*) AS invoice_submissions,
    count(*) FILTER (WHERE tl.target_list_key IS NOT NULL)
        AS receipt_hf_target_matches,
    count(DISTINCT tl.target_entity_key) AS target_hfs,
    count(*) FILTER (WHERE rel.relationship_key IS NOT NULL)
        AS source_mu_context_matches,
    count(DISTINCT rel.right_entity_key) AS source_mu_contexts
FROM invoice_root r
LEFT JOIN ref_core.target_list tl
    ON tl.source_authority_key = 'supply_routine_receipt_scope'
   AND tl.assignment_uid = r.assignment_uid
LEFT JOIN ref_core.relationship rel
    ON rel.relationship_type = 'team_position_source_mu_context'
   AND rel.source_authority = 'supply_routine_receipt_source_mu_context'
   AND rel.activity_uid = 'OKP7MWeEEZe'
   AND rel.team_uid = r.team_uid;

ROLLBACK;
