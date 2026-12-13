-- Product lines of the routine HF receipt form (hf_receipt_902) and the
-- disbursement invoice (disbursement_invoice_903) under malariaunits_hfs, one row
-- per line of a nondeleted submission. Shown beside the main tables as a
-- cross-check only, in the forms' own categories and units; the invoice's
-- movement direction is not settled (supply ADR-001).

BEGIN TRANSACTION READ ONLY;

COPY (
WITH sub AS (
    SELECT ds.uid AS submission_uid, ds.template_uid, ds.org_unit_uid, ds.team_uid, ds.created_date
    FROM public.data_submission ds
    WHERE ds.activity_uid = 'OKP7MWeEEZe'
      AND ds.template_uid IN ('z0xxGWenaov', 'TL8aYAW2SkP')
      AND NOT COALESCE(ds.deleted, false)
      AND ds.deleted_at IS NULL
),
val AS (
    SELECT tc.submission_uid, tc.repeat_instance_id, ce.safe_name, tc.value_text, tc.value_number
    FROM public.tall_canonical tc
    JOIN public.canonical_element ce
        ON ce.id = tc.canonical_element_id
       AND ce.template_uid = tc.template_uid
    JOIN sub s ON s.submission_uid = tc.submission_uid
    WHERE tc.activity_uid = 'OKP7MWeEEZe'
      AND tc.template_uid = s.template_uid
      AND ce.safe_name IN ('dateonly', 'wh_category', 'wh_quantity')
),
root AS (
    SELECT submission_uid, max(left(value_text, 10)) FILTER (WHERE safe_name = 'dateonly') AS receipt_date
    FROM val
    GROUP BY submission_uid
),
line AS (
    SELECT
        submission_uid,
        repeat_instance_id,
        max(value_text) FILTER (WHERE safe_name = 'wh_category') AS category,
        max(value_number) FILTER (WHERE safe_name = 'wh_quantity') AS quantity
    FROM val
    WHERE repeat_instance_id IS NOT NULL
    GROUP BY submission_uid, repeat_instance_id
)
SELECT
    CASE s.template_uid WHEN 'z0xxGWenaov' THEN 'hf_receipt_902' ELSE 'disbursement_invoice_903' END AS form,
    s.submission_uid,
    s.created_date,
    s.team_uid,
    ou.uid AS hf_uid,
    ou.code AS hf_code,
    ou.name AS hf_name,
    r.receipt_date,
    l.category,
    l.quantity
FROM line l
JOIN sub s USING (submission_uid)
LEFT JOIN root r USING (submission_uid)
LEFT JOIN public.org_unit ou ON ou.uid = s.org_unit_uid
ORDER BY s.submission_uid, l.repeat_instance_id
) TO STDOUT WITH (FORMAT csv, HEADER);

ROLLBACK;
