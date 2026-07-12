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

ROLLBACK;
