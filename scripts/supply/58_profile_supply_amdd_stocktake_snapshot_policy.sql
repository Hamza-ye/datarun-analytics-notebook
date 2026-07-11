-- Profile AMDD stocktake snapshot policy candidates.
--
-- Task34 read-only profile. This consumes the checked Task33 AMDD
-- inventory/accountability handoff, and reads the generic
-- ref_core.activity_semantic_role surface to compare the accepted planned
-- AMDD activity window with AMDD stocktake timing evidence.
-- It profiles wh_stocktake_901 snapshot rows before any selected stocktake
-- surface or reconciliation build exists.
--
-- This is not a build script. It does not select final snapshots, perform
-- reconciliation, infer consumption, create routine monthly periods, or hide
-- issue/status rows.

\pset null 'NULL'
\pset pager off

CREATE TEMP TABLE amdd_stocktake_policy_detail AS
SELECT
    h.*,
    CASE
        WHEN h.inventory_row_type = 'target_holder_stocktake_snapshot'
            THEN 'target_holder'
        WHEN h.inventory_row_type = 'store_point_stocktake_snapshot'
            THEN 'store_point'
    END AS stocktake_holder_role,
    h.snapshot_holder_type AS stocktake_holder_type,
    h.snapshot_holder_uid AS stocktake_holder_uid,
    NULLIF(btrim(h.source_business_date_text), '') AS source_business_date_clean,
    CASE
        WHEN NULLIF(btrim(h.source_business_date_text), '') IS NULL
            THEN NULL::date
        WHEN btrim(h.source_business_date_text) ~ '^[0-9]{4}-[0-9]{2}-[0-9]{2}$'
            THEN to_date(btrim(h.source_business_date_text), 'YYYY-MM-DD')
        WHEN btrim(h.source_business_date_text) ~ '^[0-9]{2}/[0-9]{2}/[0-9]{4}$'
            THEN to_date(btrim(h.source_business_date_text), 'DD/MM/YYYY')
        WHEN btrim(h.source_business_date_text) ~ '^[0-9]{2}-[0-9]{2}-[0-9]{4}$'
            THEN to_date(btrim(h.source_business_date_text), 'DD-MM-YYYY')
        ELSE NULL::date
    END AS source_business_date,
    CASE
        WHEN NULLIF(btrim(h.source_business_date_text), '') IS NULL
            THEN 'missing_source_business_date'
        WHEN btrim(h.source_business_date_text) ~ '^[0-9]{4}-[0-9]{2}-[0-9]{2}$'
            THEN 'parsed_yyyy_mm_dd'
        WHEN btrim(h.source_business_date_text) ~ '^[0-9]{2}/[0-9]{2}/[0-9]{4}$'
            THEN 'parsed_dd_mm_yyyy_slash'
        WHEN btrim(h.source_business_date_text) ~ '^[0-9]{2}-[0-9]{2}-[0-9]{4}$'
            THEN 'parsed_dd_mm_yyyy_dash'
        ELSE 'unparsed_source_business_date'
    END AS source_business_date_parse_status
FROM supply_work.supply_amdd_inventory_accountability_handoff h
WHERE h.source_row_grain = 'detail'
  AND h.inventory_row_type IN (
      'target_holder_stocktake_snapshot',
      'store_point_stocktake_snapshot'
  );

CREATE INDEX amdd_stocktake_policy_detail_holder_product_idx
    ON amdd_stocktake_policy_detail (
        stocktake_holder_role,
        stocktake_holder_uid,
        product_key,
        base_unit_key
    );

CREATE TEMP TABLE amdd_stocktake_policy_submission AS
SELECT
    stocktake_holder_role,
    stocktake_holder_type,
    stocktake_holder_uid,
    product_key,
    min(product_family) AS product_family,
    base_unit_key,
    submission_uid,
    min(amdd_observed_submission_key) AS amdd_observed_submission_key,
    min(template_code) AS template_code,
    min(reference_consumption_status) AS reference_consumption_status,
    bool_or(inventory_effect_status = 'ready_with_warning')
        AS warning_ready_flag,
    count(*) FILTER (WHERE inventory_effect_status = 'ready_with_warning')
        AS warning_detail_rows,
    min(product_decision_gate_id) FILTER (
        WHERE product_decision_gate_id IS NOT NULL
    ) AS product_decision_gate_id,
    min(source_business_date_clean) AS min_source_business_date_text,
    max(source_business_date_clean) AS max_source_business_date_text,
    count(DISTINCT source_business_date_clean)
        FILTER (WHERE source_business_date_clean IS NOT NULL)
        AS source_business_date_text_count,
    min(source_business_date) AS min_source_business_date,
    max(source_business_date) AS max_source_business_date,
    count(DISTINCT source_business_date)
        FILTER (WHERE source_business_date IS NOT NULL)
        AS parsed_source_business_date_count,
    min(source_business_date_parse_status)
        FILTER (
            WHERE source_business_date_parse_status <> 'parsed_yyyy_mm_dd'
        ) AS source_business_date_warning_status,
    min(submission_created_date) AS submission_created_date,
    min(submission_last_modified_date) AS submission_last_modified_date,
    max(event_created_at) AS last_detail_event_created_at,
    count(*) AS detail_rows,
    count(DISTINCT event_id) AS detail_events,
    count(DISTINCT source_category_value) AS source_category_count,
    string_agg(DISTINCT source_category_value, ', '
        ORDER BY source_category_value) AS source_category_values,
    sum(snapshot_base_unit_quantity) AS submission_snapshot_base_unit_quantity,
    min(inventory_effect_status) AS min_inventory_effect_status,
    max(inventory_effect_status) AS max_inventory_effect_status
FROM amdd_stocktake_policy_detail
WHERE inventory_effect_ready_flag
GROUP BY
    stocktake_holder_role,
    stocktake_holder_type,
    stocktake_holder_uid,
    product_key,
    base_unit_key,
    submission_uid;

CREATE INDEX amdd_stocktake_policy_submission_grain_idx
    ON amdd_stocktake_policy_submission (
        stocktake_holder_role,
        stocktake_holder_uid,
        product_key,
        base_unit_key
    );

CREATE TEMP TABLE amdd_stocktake_policy_ranked AS
SELECT
    s.*,
    count(*) OVER (
        PARTITION BY
            stocktake_holder_role,
            stocktake_holder_uid,
            product_key,
            base_unit_key
    ) AS competing_submission_count,
    row_number() OVER (
        PARTITION BY
            stocktake_holder_role,
            stocktake_holder_uid,
            product_key,
            base_unit_key
        ORDER BY
            max_source_business_date DESC NULLS LAST,
            submission_last_modified_date DESC NULLS LAST,
            last_detail_event_created_at DESC NULLS LAST,
            submission_uid DESC
    ) AS source_date_selection_rank,
    row_number() OVER (
        PARTITION BY
            stocktake_holder_role,
            stocktake_holder_uid,
            product_key,
            base_unit_key
        ORDER BY
            submission_last_modified_date DESC NULLS LAST,
            last_detail_event_created_at DESC NULLS LAST,
            submission_uid DESC
    ) AS modified_selection_rank,
    row_number() OVER (
        PARTITION BY
            stocktake_holder_role,
            stocktake_holder_uid,
            product_key,
            base_unit_key
        ORDER BY
            submission_created_date DESC NULLS LAST,
            last_detail_event_created_at DESC NULLS LAST,
            submission_uid DESC
    ) AS created_selection_rank,
    first_value(submission_uid) OVER (
        PARTITION BY
            stocktake_holder_role,
            stocktake_holder_uid,
            product_key,
            base_unit_key
        ORDER BY
            max_source_business_date DESC NULLS LAST,
            submission_last_modified_date DESC NULLS LAST,
            last_detail_event_created_at DESC NULLS LAST,
            submission_uid DESC
    ) AS source_date_selected_submission_uid,
    first_value(submission_uid) OVER (
        PARTITION BY
            stocktake_holder_role,
            stocktake_holder_uid,
            product_key,
            base_unit_key
        ORDER BY
            submission_last_modified_date DESC NULLS LAST,
            last_detail_event_created_at DESC NULLS LAST,
            submission_uid DESC
    ) AS modified_selected_submission_uid,
    first_value(submission_uid) OVER (
        PARTITION BY
            stocktake_holder_role,
            stocktake_holder_uid,
            product_key,
            base_unit_key
        ORDER BY
            submission_created_date DESC NULLS LAST,
            last_detail_event_created_at DESC NULLS LAST,
            submission_uid DESC
    ) AS created_selected_submission_uid
FROM amdd_stocktake_policy_submission s;

\echo '1) Stocktake handoff input rows'
SELECT
    source_row_grain,
    inventory_row_type,
    inventory_effect_status,
    snapshot_holder_type,
    count(*) AS rows,
    count(DISTINCT submission_uid) AS submissions,
    count(DISTINCT snapshot_holder_uid) AS holders,
    count(DISTINCT product_key) AS products,
    sum(snapshot_base_unit_quantity) AS snapshot_base_unit_quantity
FROM supply_work.supply_amdd_inventory_accountability_handoff
WHERE inventory_row_type IN (
        'target_holder_stocktake_snapshot',
        'store_point_stocktake_snapshot',
        'submission_status_only'
    )
  AND (
        template_code = 'wh_stocktake_901'
     OR inventory_row_type <> 'submission_status_only'
  )
GROUP BY
    source_row_grain,
    inventory_row_type,
    inventory_effect_status,
    snapshot_holder_type
ORDER BY
    source_row_grain,
    inventory_row_type,
    inventory_effect_status;

\echo '2) Source business date parse profile'
SELECT
    stocktake_holder_role,
    source_business_date_parse_status,
    count(*) AS detail_rows,
    count(DISTINCT submission_uid) AS submissions,
    count(DISTINCT stocktake_holder_uid) AS holders,
    min(source_business_date_clean) AS min_source_business_date_text,
    max(source_business_date_clean) AS max_source_business_date_text,
    min(source_business_date) AS min_source_business_date,
    max(source_business_date) AS max_source_business_date
FROM amdd_stocktake_policy_detail
WHERE inventory_effect_ready_flag
GROUP BY
    stocktake_holder_role,
    source_business_date_parse_status
ORDER BY
    stocktake_holder_role,
    source_business_date_parse_status;

\echo '3) Activity planned window vs stocktake timing evidence'
WITH act AS (
    SELECT
        ci.activity_uid AS uid,
        ci.activity_code AS code,
        ci.activity_name AS name,
        ci.planned_start_date AS start_date,
        ci.planned_end_date AS end_date,
        a.valid_from,
        a.valid_to,
        ci.activity_created_date AS created_date,
        ci.activity_last_modified_date AS last_modified_date,
        a.planned_duration_days
    FROM ref_core.activity_semantic_role ci
    JOIN public.activity a
        ON a.uid = ci.activity_uid
    WHERE ci.domain_area = 'supply'
      AND ci.work_family_key = 'amdd_medicine_distribution'
      AND ci.activity_semantic_status = 'accepted_current_activity_scope'
),
stocktake AS (
    SELECT
        stocktake_holder_role,
        submission_uid,
        stocktake_holder_uid,
        product_key,
        source_business_date,
        submission_created_date,
        submission_last_modified_date
    FROM amdd_stocktake_policy_detail
    WHERE inventory_effect_ready_flag
),
stocktake_summary AS (
    SELECT
        stocktake_holder_role,
        count(*) AS detail_rows,
        count(DISTINCT submission_uid) AS submissions,
        count(DISTINCT stocktake_holder_uid) AS holders,
        count(DISTINCT (stocktake_holder_uid, product_key))
            AS holder_product_groups,
        min(source_business_date) AS min_source_business_date,
        max(source_business_date) AS max_source_business_date,
        min(submission_created_date) AS min_submission_created_date,
        max(submission_created_date) AS max_submission_created_date,
        min(submission_last_modified_date) AS min_submission_last_modified_date,
        max(submission_last_modified_date) AS max_submission_last_modified_date,
        count(*) FILTER (
            WHERE source_business_date < (SELECT start_date::date FROM act)
        ) AS source_date_before_activity_start_rows,
        count(*) FILTER (
            WHERE source_business_date >= (SELECT start_date::date FROM act)
        ) AS source_date_on_after_activity_start_rows,
        count(*) FILTER (
            WHERE source_business_date BETWEEN
                (SELECT start_date::date FROM act)
                AND (SELECT end_date::date FROM act)
        ) AS source_date_in_activity_window_rows,
        count(*) FILTER (
            WHERE source_business_date > (SELECT end_date::date FROM act)
        ) AS source_date_after_activity_end_rows,
        count(*) FILTER (
            WHERE submission_created_date < (SELECT start_date FROM act)
        ) AS submission_created_before_activity_start_rows,
        count(*) FILTER (
            WHERE submission_created_date >= (SELECT start_date FROM act)
        ) AS submission_created_on_after_activity_start_rows,
        count(*) FILTER (
            WHERE submission_created_date::date BETWEEN
                (SELECT start_date::date FROM act)
                AND (SELECT end_date::date FROM act)
        ) AS submission_created_in_activity_window_rows,
        count(*) FILTER (
            WHERE submission_created_date::date > (SELECT end_date::date FROM act)
        ) AS submission_created_after_activity_end_rows
    FROM stocktake
    GROUP BY stocktake_holder_role
)
SELECT
    'activity'::text AS profile_row_type,
    uid AS row_name,
    NULL::bigint AS detail_rows,
    NULL::bigint AS submissions,
    NULL::bigint AS holders,
    NULL::bigint AS holder_product_groups,
    start_date::text AS min_source_business_date,
    end_date::text AS max_source_business_date,
    created_date::text AS min_submission_created_date,
    last_modified_date::text AS max_submission_created_date,
    valid_from::text AS min_submission_last_modified_date,
    valid_to::text AS max_submission_last_modified_date,
    NULL::bigint AS source_date_before_activity_start_rows,
    NULL::bigint AS source_date_on_after_activity_start_rows,
    NULL::bigint AS source_date_in_activity_window_rows,
    NULL::bigint AS source_date_after_activity_end_rows,
    NULL::bigint AS submission_created_before_activity_start_rows,
    NULL::bigint AS submission_created_on_after_activity_start_rows,
    NULL::bigint AS submission_created_in_activity_window_rows,
    NULL::bigint AS submission_created_after_activity_end_rows
FROM act
UNION ALL
SELECT
    'stocktake'::text AS profile_row_type,
    stocktake_holder_role AS row_name,
    detail_rows,
    submissions,
    holders,
    holder_product_groups,
    min_source_business_date::text,
    max_source_business_date::text,
    min_submission_created_date::text,
    max_submission_created_date::text,
    min_submission_last_modified_date::text,
    max_submission_last_modified_date::text,
    source_date_before_activity_start_rows,
    source_date_on_after_activity_start_rows,
    source_date_in_activity_window_rows,
    source_date_after_activity_end_rows,
    submission_created_before_activity_start_rows,
    submission_created_on_after_activity_start_rows,
    submission_created_in_activity_window_rows,
    submission_created_after_activity_end_rows
FROM stocktake_summary
ORDER BY profile_row_type, row_name;

\echo '4) Submission-level stocktake aggregation'
SELECT
    stocktake_holder_role,
    count(*) AS holder_product_submissions,
    count(DISTINCT stocktake_holder_uid) AS holders,
    count(DISTINCT product_key) AS products,
    sum(detail_rows) AS detail_rows,
    count(*) FILTER (WHERE detail_rows > 1)
        AS submissions_with_duplicate_product_rows,
    max(detail_rows) AS max_detail_rows_per_submission_product,
    count(*) FILTER (WHERE warning_ready_flag)
        AS warning_ready_submissions,
    count(*) FILTER (
        WHERE source_business_date_text_count > 1
           OR parsed_source_business_date_count > 1
           OR source_business_date_warning_status IS NOT NULL
    ) AS source_business_date_issue_submissions,
    sum(submission_snapshot_base_unit_quantity)
        AS submission_snapshot_base_unit_quantity
FROM amdd_stocktake_policy_submission
GROUP BY stocktake_holder_role
ORDER BY stocktake_holder_role;

\echo '5) Holder/product competing submission profile'
SELECT
    stocktake_holder_role,
    count(*) AS holder_product_groups,
    count(*) FILTER (WHERE competing_submission_count = 1)
        AS single_submission_groups,
    count(*) FILTER (WHERE competing_submission_count > 1)
        AS competing_submission_groups,
    max(competing_submission_count) AS max_competing_submissions,
    count(*) FILTER (
        WHERE competing_submission_count > 1
          AND source_date_selected_submission_uid
              IS DISTINCT FROM modified_selected_submission_uid
    ) AS source_date_vs_modified_disagreement_groups,
    count(*) FILTER (
        WHERE competing_submission_count > 1
          AND source_date_selected_submission_uid
              IS DISTINCT FROM created_selected_submission_uid
    ) AS source_date_vs_created_disagreement_groups
FROM (
    SELECT DISTINCT
        stocktake_holder_role,
        stocktake_holder_uid,
        product_key,
        base_unit_key,
        competing_submission_count,
        source_date_selected_submission_uid,
        modified_selected_submission_uid,
        created_selected_submission_uid
    FROM amdd_stocktake_policy_ranked
) g
GROUP BY stocktake_holder_role
ORDER BY stocktake_holder_role;

\echo '6) Timing distribution for competing holder/product groups'
SELECT
    stocktake_holder_role,
    competing_submission_count,
    count(*) AS holder_product_groups,
    min(min_source_business_date) AS min_source_business_date,
    max(max_source_business_date) AS max_source_business_date,
    min(submission_created_date) AS min_submission_created_date,
    max(submission_created_date) AS max_submission_created_date,
    min(submission_last_modified_date) AS min_submission_last_modified_date,
    max(submission_last_modified_date) AS max_submission_last_modified_date
FROM (
    SELECT
        stocktake_holder_role,
        stocktake_holder_uid,
        product_key,
        base_unit_key,
        competing_submission_count,
        min(min_source_business_date) AS min_source_business_date,
        max(max_source_business_date) AS max_source_business_date,
        min(submission_created_date) AS submission_created_date,
        max(submission_created_date) AS max_submission_created_date,
        min(submission_last_modified_date) AS submission_last_modified_date,
        max(submission_last_modified_date) AS max_submission_last_modified_date
    FROM amdd_stocktake_policy_ranked
    WHERE competing_submission_count > 1
    GROUP BY
        stocktake_holder_role,
        stocktake_holder_uid,
        product_key,
        base_unit_key,
        competing_submission_count
) g
GROUP BY stocktake_holder_role, competing_submission_count
ORDER BY stocktake_holder_role, competing_submission_count;

\echo '7) Candidate selected rows by source-date policy'
SELECT
    stocktake_holder_role,
    CASE
        WHEN competing_submission_count > 1 THEN 'selected_with_competition'
        WHEN warning_ready_flag THEN 'selected_with_warning'
        ELSE 'selected'
    END AS candidate_selection_status,
    count(*) AS selected_rows,
    count(DISTINCT stocktake_holder_uid) AS holders,
    count(DISTINCT product_key) AS products,
    sum(submission_snapshot_base_unit_quantity)
        AS selected_snapshot_base_unit_quantity,
    count(*) FILTER (WHERE warning_ready_flag) AS warning_ready_rows,
    count(*) FILTER (WHERE source_business_date_warning_status IS NOT NULL)
        AS source_date_warning_rows,
    count(*) FILTER (WHERE competing_submission_count > 1)
        AS competition_warning_rows
FROM amdd_stocktake_policy_ranked
WHERE source_date_selection_rank = 1
GROUP BY
    stocktake_holder_role,
    CASE
        WHEN competing_submission_count > 1 THEN 'selected_with_competition'
        WHEN warning_ready_flag THEN 'selected_with_warning'
        ELSE 'selected'
    END
ORDER BY stocktake_holder_role, candidate_selection_status;

\echo '8) Example competing holder/product groups'
SELECT
    stocktake_holder_role,
    stocktake_holder_uid,
    product_key,
    base_unit_key,
    competing_submission_count,
    submission_uid,
    source_date_selection_rank,
    modified_selection_rank,
    created_selection_rank,
    min_source_business_date,
    max_source_business_date,
    submission_created_date,
    submission_last_modified_date,
    detail_rows,
    submission_snapshot_base_unit_quantity,
    warning_ready_flag,
    source_category_values
FROM amdd_stocktake_policy_ranked
WHERE competing_submission_count > 1
ORDER BY
    stocktake_holder_role,
    stocktake_holder_uid,
    product_key,
    base_unit_key,
    source_date_selection_rank,
    modified_selection_rank
LIMIT 80;

\echo '9) Stocktake no-detail submissions'
SELECT
    template_code,
    reference_consumption_status,
    product_readiness_status,
    count(*) AS status_only_rows,
    count(DISTINCT submission_uid) AS submissions,
    count(DISTINCT observed_org_unit_uid) AS observed_org_units
FROM supply_work.supply_amdd_inventory_accountability_handoff
WHERE source_row_grain = 'submission_status_only'
  AND template_code = 'wh_stocktake_901'
GROUP BY
    template_code,
    reference_consumption_status,
    product_readiness_status
ORDER BY reference_consumption_status, product_readiness_status;

\echo '10) Policy profile findings'
CREATE TEMP TABLE amdd_stocktake_policy_profile_findings (
    severity text NOT NULL,
    finding_name text NOT NULL,
    issue_count bigint NOT NULL,
    details text NOT NULL
);

WITH missing_holder AS (
    SELECT count(*) AS rows
    FROM amdd_stocktake_policy_detail
    WHERE inventory_effect_ready_flag
      AND stocktake_holder_uid IS NULL
)
INSERT INTO amdd_stocktake_policy_profile_findings
SELECT
    'error',
    'ready_stocktake_missing_holder',
    rows,
    'Ready AMDD stocktake rows must have a snapshot holder before selection.'
FROM missing_holder
WHERE rows > 0;

WITH missing_product AS (
    SELECT count(*) AS rows
    FROM amdd_stocktake_policy_detail
    WHERE inventory_effect_ready_flag
      AND (product_key IS NULL OR base_unit_key IS NULL)
)
INSERT INTO amdd_stocktake_policy_profile_findings
SELECT
    'error',
    'ready_stocktake_missing_product',
    rows,
    'Ready AMDD stocktake rows must have product and base-unit keys before selection.'
FROM missing_product
WHERE rows > 0;

WITH missing_activity_window AS (
    SELECT count(*) AS rows
    FROM ref_core.activity_semantic_role ci
    WHERE ci.domain_area = 'supply'
      AND ci.work_family_key = 'amdd_medicine_distribution'
      AND ci.activity_semantic_status = 'accepted_current_activity_scope'
      AND (ci.planned_start_date IS NULL OR ci.planned_end_date IS NULL)
)
INSERT INTO amdd_stocktake_policy_profile_findings
SELECT
    'error',
    'missing_accepted_activity_window',
    rows,
    'Accepted AMDD planned campaign activity must have non-null start_date and end_date.'
FROM missing_activity_window
WHERE rows > 0;

WITH outside_activity_window AS (
    SELECT count(*) AS rows
    FROM amdd_stocktake_policy_detail d
    JOIN ref_core.activity_semantic_role ci
        ON ci.activity_uid = d.activity_uid
    WHERE d.inventory_effect_ready_flag
      AND ci.domain_area = 'supply'
      AND ci.work_family_key = 'amdd_medicine_distribution'
      AND ci.activity_semantic_status = 'accepted_current_activity_scope'
      AND (
          d.source_business_date < ci.planned_start_date::date
          OR d.source_business_date > ci.planned_end_date::date
      )
)
INSERT INTO amdd_stocktake_policy_profile_findings
SELECT
    'review',
    'stocktake_rows_outside_planned_campaign_window',
    rows,
    'Stocktake source dates outside the accepted activity planned window remain visible review evidence; they do not define the selection algorithm or get excluded.'
FROM outside_activity_window
WHERE rows > 0;

WITH no_source_date AS (
    SELECT count(*) AS rows
    FROM amdd_stocktake_policy_submission
    WHERE max_source_business_date IS NULL
)
INSERT INTO amdd_stocktake_policy_profile_findings
SELECT
    'review',
    'submission_snapshots_missing_source_date',
    rows,
    'Submission-level snapshots without source business date need platform timestamp fallback.'
FROM no_source_date
WHERE rows > 0;

WITH source_date_issue AS (
    SELECT count(*) AS rows
    FROM amdd_stocktake_policy_submission
    WHERE source_business_date_text_count > 1
       OR parsed_source_business_date_count > 1
       OR source_business_date_warning_status IS NOT NULL
)
INSERT INTO amdd_stocktake_policy_profile_findings
SELECT
    'review',
    'submission_snapshots_with_source_date_issues',
    rows,
    'Source business date is not cleanly singular on these submission/product snapshots.'
FROM source_date_issue
WHERE rows > 0;

WITH competing AS (
    SELECT count(*) AS rows
    FROM (
        SELECT DISTINCT
            stocktake_holder_role,
            stocktake_holder_uid,
            product_key,
            base_unit_key
        FROM amdd_stocktake_policy_ranked
        WHERE competing_submission_count > 1
    ) g
)
INSERT INTO amdd_stocktake_policy_profile_findings
SELECT
    'review',
    'holder_product_groups_with_competing_submissions',
    rows,
    'These holder/product groups need a selection policy; competing rows remain visible as source evidence.'
FROM competing
WHERE rows > 0;

WITH disagreement AS (
    SELECT count(*) AS rows
    FROM (
        SELECT DISTINCT
            stocktake_holder_role,
            stocktake_holder_uid,
            product_key,
            base_unit_key
        FROM amdd_stocktake_policy_ranked
        WHERE competing_submission_count > 1
          AND (
              source_date_selected_submission_uid
                  IS DISTINCT FROM modified_selected_submission_uid
           OR source_date_selected_submission_uid
                  IS DISTINCT FROM created_selected_submission_uid
          )
    ) g
)
INSERT INTO amdd_stocktake_policy_profile_findings
SELECT
    'review',
    'selection_ordering_disagreement_groups',
    rows,
    'Source-date, last-modified, and created-date ordering do not always select the same submission.'
FROM disagreement
WHERE rows > 0;

WITH warning_rows AS (
    SELECT count(*) AS rows
    FROM amdd_stocktake_policy_detail
    WHERE inventory_effect_ready_flag
      AND inventory_effect_status = 'ready_with_warning'
)
INSERT INTO amdd_stocktake_policy_profile_findings
SELECT
    'review',
    'warning_ready_stocktake_detail_rows',
    rows,
    'Warning-ready stocktake rows remain eligible under the accepted contract and must keep the gate visible.'
FROM warning_rows
WHERE rows > 0;

WITH no_detail AS (
    SELECT count(*) AS rows
    FROM supply_work.supply_amdd_inventory_accountability_handoff
    WHERE source_row_grain = 'submission_status_only'
      AND template_code = 'wh_stocktake_901'
)
INSERT INTO amdd_stocktake_policy_profile_findings
SELECT
    'review',
    'stocktake_no_detail_status_only_rows',
    rows,
    'No-detail stocktake submissions remain status-only and are not selected as zero snapshots.'
FROM no_detail
WHERE rows > 0;

SELECT
    severity,
    finding_name,
    issue_count,
    details
FROM amdd_stocktake_policy_profile_findings
ORDER BY severity, finding_name;
