-- Check the AMDD campaign observed detail and submission-status candidates.
--
-- This verifies source conservation, grain uniqueness, status vocabulary, and
-- issue visibility. Known AMDD reference/product gaps are surfaced as review
-- rows instead of blocking the candidate.
--
-- Review findings here are visibility handoffs. They do not mean the source
-- rows should disappear from later AMDD surfaces.
--
-- This is not an inventory ledger, stock balance, campaign closeout, custody
-- policy, completeness surface, BI mart, or generic campaign contract.

\pset null 'NULL'
\pset pager off

\echo '1) Submission status summary'
SELECT
    template_code,
    observed_lane,
    reference_consumption_status,
    observed_detail_presence_status,
    product_readiness_status,
    count(*) AS submissions,
    count(DISTINCT assignment_uid) AS assignments,
    sum(detail_rows) AS detail_rows,
    sum(product_issue_detail_rows) AS product_issue_detail_rows,
    sum(product_warning_detail_rows) AS product_warning_detail_rows
FROM supply_work.supply_amdd_campaign_observed_submission_status
GROUP BY
    template_code,
    observed_lane,
    reference_consumption_status,
    observed_detail_presence_status,
    product_readiness_status
ORDER BY
    template_code,
    reference_consumption_status,
    observed_detail_presence_status,
    product_readiness_status;

\echo '2) Detail status summary'
SELECT
    template_code,
    observed_lane,
    reference_consumption_status,
    source_quantity_context,
    product_readiness_status,
    product_join_status,
    product_join_status_reason,
    product_decision_gate_id,
    count(*) AS detail_rows,
    count(DISTINCT submission_uid) AS submissions,
    count(DISTINCT assignment_uid) AS assignments,
    sum(quantity_raw) AS source_quantity_sum,
    sum(base_unit_quantity) AS base_unit_quantity_sum
FROM supply_work.supply_amdd_campaign_observed_detail
GROUP BY
    template_code,
    observed_lane,
    reference_consumption_status,
    source_quantity_context,
    product_readiness_status,
    product_join_status,
    product_join_status_reason,
    product_decision_gate_id
ORDER BY
    template_code,
    reference_consumption_status,
    product_readiness_status,
    product_join_status;

\echo '3) Product issue categories on accepted detail rows'
SELECT
    template_code,
    observed_lane,
    reference_consumption_status,
    product_join_status,
    product_join_status_reason,
    source_category_value,
    source_category_option_code,
    source_category_option_name,
    count(*) AS detail_rows,
    count(DISTINCT submission_uid) AS submissions,
    sum(quantity_raw) AS source_quantity_sum
FROM supply_work.supply_amdd_campaign_observed_detail
WHERE reference_accepted_flag
  AND product_join_status NOT IN ('valid', 'valid_with_warning')
GROUP BY
    template_code,
    observed_lane,
    reference_consumption_status,
    product_join_status,
    product_join_status_reason,
    source_category_value,
    source_category_option_code,
    source_category_option_name
ORDER BY template_code, product_join_status, source_category_value;

\echo '4) Reference issue detail rows'
SELECT
    template_code,
    observed_lane,
    reference_consumption_status,
    submission_uid,
    assignment_uid,
    submitting_team_code,
    observed_org_unit_uid,
    observed_org_unit_code,
    observed_org_unit_name,
    target_holder_org_unit_uid,
    target_holder_context_candidate,
    stocktake_holder_status,
    store_org_unit_uid,
    store_context_candidate,
    selected_team_uids,
    count(*) AS detail_rows,
    sum(quantity_raw) AS source_quantity_sum
FROM supply_work.supply_amdd_campaign_observed_detail
WHERE NOT reference_accepted_flag
GROUP BY
    template_code,
    observed_lane,
    reference_consumption_status,
    submission_uid,
    assignment_uid,
    submitting_team_code,
    observed_org_unit_uid,
    observed_org_unit_code,
    observed_org_unit_name,
    target_holder_org_unit_uid,
    target_holder_context_candidate,
    stocktake_holder_status,
    store_org_unit_uid,
    store_context_candidate,
    selected_team_uids
ORDER BY template_code, reference_consumption_status, submission_uid;

\echo '5) Submissions without detail rows'
SELECT
    template_code,
    observed_lane,
    reference_consumption_status,
    count(*) AS submissions,
    count(DISTINCT assignment_uid) AS assignments,
    string_agg(submission_uid, ', ' ORDER BY submission_uid)
        FILTER (
            WHERE reference_consumption_status NOT IN (
                'accepted_candidate',
                'target_holder_snapshot',
                'store_point_snapshot',
                'store_point_template_assignment'
            )
        ) AS issue_status_submission_uids
FROM supply_work.supply_amdd_campaign_observed_submission_status
WHERE observed_detail_presence_status = 'no_detail_rows'
GROUP BY template_code, observed_lane, reference_consumption_status
ORDER BY template_code, reference_consumption_status;

\echo '6) Check findings'
DROP TABLE IF EXISTS supply_amdd_campaign_observed_detail_check_findings;
CREATE TEMP TABLE supply_amdd_campaign_observed_detail_check_findings (
    severity text NOT NULL,
    check_name text NOT NULL,
    issue_count bigint NOT NULL,
    details text NOT NULL
);

WITH grain AS (
    SELECT
        count(*) AS rows,
        count(DISTINCT amdd_observed_detail_key) AS distinct_keys,
        count(DISTINCT event_id) AS distinct_events
    FROM supply_work.supply_amdd_campaign_observed_detail
)
INSERT INTO supply_amdd_campaign_observed_detail_check_findings
SELECT
    'error',
    'duplicate_detail_grain',
    rows - least(distinct_keys, distinct_events),
    'AMDD observed detail grain must be one row per source event and one key per row.'
FROM grain
WHERE rows <> distinct_keys
   OR rows <> distinct_events;

WITH grain AS (
    SELECT
        count(*) AS rows,
        count(DISTINCT amdd_observed_submission_key) AS distinct_keys,
        count(DISTINCT submission_uid) AS distinct_submissions
    FROM supply_work.supply_amdd_campaign_observed_submission_status
)
INSERT INTO supply_amdd_campaign_observed_detail_check_findings
SELECT
    'error',
    'duplicate_submission_grain',
    rows - least(distinct_keys, distinct_submissions),
    'AMDD observed submission status grain must be one row per active submission.'
FROM grain
WHERE rows <> distinct_keys
   OR rows <> distinct_submissions;

WITH template_scope AS (
    SELECT activity_uid, template_uid
    FROM ref_core.activity_template_semantic_role
    WHERE domain_area = 'supply'
      AND work_family_key = 'amdd_medicine_distribution'
      AND activity_semantic_status = 'accepted_current_activity_scope'
      AND template_semantic_status = 'accepted_template_role'
),
expected_submissions AS (
    SELECT count(*) AS rows
    FROM public.data_submission ds
    JOIN template_scope ts
        ON ts.activity_uid = ds.activity_uid
       AND ts.template_uid = ds.template_uid
    WHERE COALESCE(ds.deleted, false) = false
      AND ds.deleted_at IS NULL
),
actual_submissions AS (
    SELECT count(*) AS rows
    FROM supply_work.supply_amdd_campaign_observed_submission_status
)
INSERT INTO supply_amdd_campaign_observed_detail_check_findings
SELECT
    'error',
    'active_submission_row_count_mismatch',
    abs(e.rows - a.rows),
    'Submission-status rows must match active source submissions in the five AMDD supply lanes.'
FROM expected_submissions e
CROSS JOIN actual_submissions a
WHERE e.rows <> a.rows;

WITH template_scope AS (
    SELECT activity_uid, template_uid
    FROM ref_core.activity_template_semantic_role
    WHERE domain_area = 'supply'
      AND work_family_key = 'amdd_medicine_distribution'
      AND activity_semantic_status = 'accepted_current_activity_scope'
      AND template_semantic_status = 'accepted_template_role'
),
field_role AS (
    SELECT
        ts.activity_uid,
        ts.template_uid,
        ce.id AS canonical_element_id
    FROM template_scope ts
    JOIN public.canonical_element ce
        ON ce.template_uid = ts.template_uid
    WHERE ce.safe_name IN (
        'wh_category',
        'wh_category_hf',
        'wh_quantity',
        'consumed_quantity'
    )
),
expected_detail AS (
    SELECT count(DISTINCT e.event_id) AS rows
    FROM public.data_submission ds
    JOIN template_scope ts
        ON ts.activity_uid = ds.activity_uid
       AND ts.template_uid = ds.template_uid
    JOIN public.events e
        ON e.submission_uid = ds.uid
       AND e.activity_uid = ds.activity_uid
       AND e.template_uid = ds.template_uid
       AND e.deleted_at IS NULL
       AND e.parent_event_id IS NOT NULL
    JOIN public.tall_canonical tc
        ON tc.submission_uid = ds.uid
       AND tc.activity_uid = ds.activity_uid
       AND tc.template_uid = ds.template_uid
       AND tc.instance_key = e.event_id
    JOIN field_role fr
        ON fr.activity_uid = tc.activity_uid
       AND fr.template_uid = tc.template_uid
       AND fr.canonical_element_id = tc.canonical_element_id
    WHERE COALESCE(ds.deleted, false) = false
      AND ds.deleted_at IS NULL
),
actual_detail AS (
    SELECT count(*) AS rows
    FROM supply_work.supply_amdd_campaign_observed_detail
)
INSERT INTO supply_amdd_campaign_observed_detail_check_findings
SELECT
    'error',
    'active_detail_row_count_mismatch',
    abs(e.rows - a.rows),
    'Observed detail rows must match active detail source events with category, quantity, or consumed quantity values.'
FROM expected_detail e
CROSS JOIN actual_detail a
WHERE e.rows <> a.rows;

INSERT INTO supply_amdd_campaign_observed_detail_check_findings
SELECT
    'error',
    'detail_missing_submission_status',
    count(*),
    'Every AMDD observed detail row must join its submission-status row.'
FROM supply_work.supply_amdd_campaign_observed_detail d
LEFT JOIN supply_work.supply_amdd_campaign_observed_submission_status s
    ON s.amdd_observed_submission_key = d.amdd_observed_submission_key
WHERE s.amdd_observed_submission_key IS NULL
HAVING count(*) > 0;

INSERT INTO supply_amdd_campaign_observed_detail_check_findings
SELECT
    'error',
    'invalid_reference_consumption_status',
    count(*),
    'Reference consumption status must use the declared AMDD observed vocabulary.'
FROM (
    SELECT reference_consumption_status
    FROM supply_work.supply_amdd_campaign_observed_detail
    UNION ALL
    SELECT reference_consumption_status
    FROM supply_work.supply_amdd_campaign_observed_submission_status
) s
WHERE reference_consumption_status NOT IN (
    'accepted_candidate',
    'target_holder_snapshot',
    'store_point_snapshot',
    'store_point_template_assignment',
    'classification_issue',
    'deleted_assignment_observed_issue',
    'missing_reference_status',
    'store_point_assignment_issue',
    'missing_team_field_issue',
    'selectable_team_issue',
    'store_point_snapshot_issue',
    'parked_middle_context',
    'admin_or_synthetic_context',
    'not_in_observed_profile'
)
HAVING count(*) > 0;

INSERT INTO supply_amdd_campaign_observed_detail_check_findings
SELECT
    'error',
    'invalid_product_status',
    count(*),
    'Product join/readiness status must use the product readiness vocabulary.'
FROM (
    SELECT product_join_status AS status
    FROM supply_work.supply_amdd_campaign_observed_detail
    UNION ALL
    SELECT product_readiness_status AS status
    FROM supply_work.supply_amdd_campaign_observed_detail
    UNION ALL
    SELECT product_readiness_status AS status
    FROM supply_work.supply_amdd_campaign_observed_submission_status
) s
WHERE status NOT IN (
    'valid',
    'valid_with_warning',
    'unmapped_source_category',
    'unexpected_source_quantity_context',
    'unusable_quantity',
    'product_not_ready_reference_status',
    'no_detail_rows',
    'product_issue_rows'
)
HAVING count(*) > 0;

INSERT INTO supply_amdd_campaign_observed_detail_check_findings
SELECT
    'error',
    'accepted_detail_missing_category_or_quantity',
    count(*),
    'Accepted AMDD detail rows must carry category and parsed quantity values.'
FROM supply_work.supply_amdd_campaign_observed_detail
WHERE reference_accepted_flag
  AND (
      category_quality_status <> 'ok'
      OR quantity_quality_status <> 'ok'
  )
HAVING count(*) > 0;

INSERT INTO supply_amdd_campaign_observed_detail_check_findings
SELECT
    'error',
    'stocktake_detail_on_reference_issue',
    count(*),
    'No current stocktake detail row should depend on a classification issue.'
FROM supply_work.supply_amdd_campaign_observed_detail
WHERE template_code = 'wh_stocktake_901'
  AND reference_consumption_status IN (
      'classification_issue',
      'store_point_snapshot_issue',
      'missing_reference_status'
  )
HAVING count(*) > 0;

INSERT INTO supply_amdd_campaign_observed_detail_check_findings
SELECT
    'review',
    'target_holder_detail_on_reference_issue',
    count(*),
    'Known AMDD target-holder reference issue detail rows are carried as issue statuses.'
FROM supply_work.supply_amdd_campaign_observed_detail
WHERE template_code IN ('hf_receipt_902', 'hf_return_904')
  AND NOT reference_accepted_flag
HAVING count(*) > 0;

INSERT INTO supply_amdd_campaign_observed_detail_check_findings
SELECT
    'review',
    'active_submissions_without_detail_rows',
    count(*),
    'Active AMDD submissions without extracted detail rows are carried at submission grain.'
FROM supply_work.supply_amdd_campaign_observed_submission_status
WHERE observed_detail_presence_status = 'no_detail_rows'
HAVING count(*) > 0;

INSERT INTO supply_amdd_campaign_observed_detail_check_findings
SELECT
    'review',
    'accepted_product_issue_detail_rows',
    count(*),
    'Accepted AMDD detail rows with unresolved product bridge status remain visible for the product/unit follow-up.'
FROM supply_work.supply_amdd_campaign_observed_detail
WHERE reference_accepted_flag
  AND product_join_status NOT IN ('valid', 'valid_with_warning')
HAVING count(*) > 0;

INSERT INTO supply_amdd_campaign_observed_detail_check_findings
SELECT
    'review',
    'stocktake_warning_gate_rows',
    count(*),
    'AMDD stocktake rows using the provisional smallest-UOM bridge remain warning-gated.'
FROM supply_work.supply_amdd_campaign_observed_detail
WHERE reference_accepted_flag
  AND product_decision_gate_id = 'amdd_stocktake_unit_confirmation'
HAVING count(*) > 0;

SELECT
    severity,
    check_name,
    issue_count,
    details
FROM supply_amdd_campaign_observed_detail_check_findings
ORDER BY severity, check_name;

DO $$
BEGIN
    IF EXISTS (
        SELECT 1
        FROM supply_amdd_campaign_observed_detail_check_findings
        WHERE severity = 'error'
    ) THEN
        RAISE EXCEPTION 'AMDD campaign observed detail check failed';
    END IF;
END $$;
