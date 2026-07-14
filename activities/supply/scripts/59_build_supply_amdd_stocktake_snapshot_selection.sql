-- Build selected AMDD stocktake snapshots.
--
-- Grain:
-- - one selected stocktake snapshot per stocktake_holder_role +
--   stocktake_holder_uid + product_key + base_unit_key.
--
-- Companion evidence:
-- - one submission-level source row per eligible stocktake submission at the
--   same holder/product/base-unit grain, including non-selected submissions.
--
-- Separation of concerns:
-- - consumes only the checked AMDD inventory/accountability handoff;
-- - selects source-reported stock-on-hand snapshots only;
-- - keeps target-holder and store-point holder roles separate;
-- - carries warnings and non-selected source evidence visibly.
--
-- This is not AMDD reconciliation, closeout balance truth, routine monthly
-- stocktake selection, inferred consumption, completeness, BI, product bridge
-- work, or parked middle-chain movement semantics.

CREATE SCHEMA IF NOT EXISTS supply_work;

DROP TABLE IF EXISTS supply_work.supply_amdd_stocktake_snapshot_selection_source;
DROP TABLE IF EXISTS supply_work.supply_amdd_stocktake_snapshot_selection;

DROP TABLE IF EXISTS pg_temp.amdd_stocktake_selection_eligible_detail;
CREATE TEMP TABLE amdd_stocktake_selection_eligible_detail AS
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
    END AS source_business_date_parse_status,
    ar.planned_start_date::date AS planned_start_date,
    ar.planned_end_date::date AS planned_end_date
FROM supply_work.supply_amdd_inventory_accountability_handoff h
LEFT JOIN ref_core.activity_semantic_role ar
    ON ar.activity_uid = h.activity_uid
   AND ar.domain_area = 'supply'
   AND ar.work_family_key = 'amdd_medicine_distribution'
   AND ar.activity_semantic_status = 'accepted_current_activity_scope'
WHERE h.source_row_grain = 'detail'
  AND h.inventory_row_type IN (
      'target_holder_stocktake_snapshot',
      'store_point_stocktake_snapshot'
  )
  AND h.inventory_effect_ready_flag
  AND h.snapshot_base_unit_quantity IS NOT NULL
  AND h.snapshot_holder_uid IS NOT NULL
  AND h.product_key IS NOT NULL
  AND h.base_unit_key IS NOT NULL;

CREATE INDEX amdd_stocktake_selection_detail_grain_idx
    ON amdd_stocktake_selection_eligible_detail (
        stocktake_holder_role,
        stocktake_holder_uid,
        product_key,
        base_unit_key,
        submission_uid
    );

DROP TABLE IF EXISTS pg_temp.amdd_stocktake_selection_submission;
CREATE TEMP TABLE amdd_stocktake_selection_submission AS
SELECT
    stocktake_holder_role,
    stocktake_holder_type,
    stocktake_holder_uid,
    product_key,
    min(product_family) AS product_family,
    base_unit_key,
    activity_uid,
    min(template_uid) AS template_uid,
    min(template_code) AS template_code,
    submission_uid,
    min(amdd_observed_submission_key) AS amdd_observed_submission_key,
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
    min(planned_start_date) AS planned_start_date,
    max(planned_end_date) AS planned_end_date,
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
    max(inventory_effect_status) AS max_inventory_effect_status,
    array_agg(inventory_accountability_handoff_key
        ORDER BY inventory_accountability_handoff_key)
        AS source_handoff_keys,
    array_agg(event_id ORDER BY event_id)
        FILTER (WHERE event_id IS NOT NULL) AS source_event_ids,
    array_agg(amdd_observed_detail_key ORDER BY amdd_observed_detail_key)
        FILTER (WHERE amdd_observed_detail_key IS NOT NULL)
        AS source_observed_detail_keys
FROM amdd_stocktake_selection_eligible_detail
GROUP BY
    stocktake_holder_role,
    stocktake_holder_type,
    stocktake_holder_uid,
    product_key,
    base_unit_key,
    activity_uid,
    submission_uid;

CREATE INDEX amdd_stocktake_selection_submission_grain_idx
    ON amdd_stocktake_selection_submission (
        stocktake_holder_role,
        stocktake_holder_uid,
        product_key,
        base_unit_key
    );

DROP TABLE IF EXISTS pg_temp.amdd_stocktake_selection_ranked;
CREATE TEMP TABLE amdd_stocktake_selection_ranked AS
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
    ) AS selected_submission_uid,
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
FROM amdd_stocktake_selection_submission s;

CREATE INDEX amdd_stocktake_selection_ranked_grain_idx
    ON amdd_stocktake_selection_ranked (
        stocktake_holder_role,
        stocktake_holder_uid,
        product_key,
        base_unit_key,
        source_date_selection_rank
    );

DROP TABLE IF EXISTS pg_temp.amdd_stocktake_selection_group_context;
CREATE TEMP TABLE amdd_stocktake_selection_group_context AS
SELECT
    stocktake_holder_role,
    stocktake_holder_uid,
    product_key,
    base_unit_key,
    max(competing_submission_count) AS competing_submission_count,
    array_agg(submission_uid
        ORDER BY source_date_selection_rank, submission_uid)
        AS competing_submission_uids,
    array_agg(submission_uid
        ORDER BY source_date_selection_rank, submission_uid)
        FILTER (WHERE source_date_selection_rank > 1)
        AS non_selected_submission_uids,
    sum(detail_rows) AS source_detail_rows,
    sum(submission_snapshot_base_unit_quantity)
        AS source_submission_snapshot_quantity_sum
FROM amdd_stocktake_selection_ranked
GROUP BY
    stocktake_holder_role,
    stocktake_holder_uid,
    product_key,
    base_unit_key;

CREATE UNIQUE INDEX amdd_stocktake_selection_group_context_idx
    ON amdd_stocktake_selection_group_context (
        stocktake_holder_role,
        stocktake_holder_uid,
        product_key,
        base_unit_key
    );

DROP TABLE IF EXISTS pg_temp.amdd_stocktake_selection_target_holder_repeat;
CREATE TEMP TABLE amdd_stocktake_selection_target_holder_repeat AS
SELECT
    stocktake_holder_uid,
    count(DISTINCT submission_uid) AS target_holder_submission_count
FROM amdd_stocktake_selection_eligible_detail
WHERE stocktake_holder_role = 'target_holder'
GROUP BY stocktake_holder_uid;

CREATE UNIQUE INDEX amdd_stocktake_selection_target_holder_repeat_idx
    ON amdd_stocktake_selection_target_holder_repeat (stocktake_holder_uid);

CREATE TABLE supply_work.supply_amdd_stocktake_snapshot_selection AS
WITH selected AS (
    SELECT
        r.*,
        g.competing_submission_uids,
        COALESCE(g.non_selected_submission_uids, ARRAY[]::text[])
            AS non_selected_submission_uids,
        g.source_detail_rows,
        g.source_submission_snapshot_quantity_sum,
        COALESCE(thr.target_holder_submission_count, 0)
            AS target_holder_submission_count,
        CASE
            WHEN r.max_source_business_date IS NULL
                THEN 'missing_source_business_date'
            WHEN r.planned_start_date IS NULL OR r.planned_end_date IS NULL
                THEN 'missing_planned_activity_window'
            WHEN r.max_source_business_date < r.planned_start_date
                THEN 'before_planned_activity_window'
            WHEN r.max_source_business_date > r.planned_end_date
                THEN 'after_planned_activity_window'
            ELSE 'in_planned_activity_window'
        END AS selected_source_date_window_status
    FROM amdd_stocktake_selection_ranked r
    JOIN amdd_stocktake_selection_group_context g
        ON g.stocktake_holder_role = r.stocktake_holder_role
       AND g.stocktake_holder_uid = r.stocktake_holder_uid
       AND g.product_key = r.product_key
       AND g.base_unit_key = r.base_unit_key
    LEFT JOIN amdd_stocktake_selection_target_holder_repeat thr
        ON thr.stocktake_holder_uid = r.stocktake_holder_uid
    WHERE r.source_date_selection_rank = 1
),
statused AS (
    SELECT
        s.*,
        (
            s.source_business_date_text_count > 1
         OR s.parsed_source_business_date_count > 1
         OR s.source_business_date_warning_status IS NOT NULL
         OR s.max_source_business_date IS NULL
        ) AS source_business_date_issue_flag,
        s.competing_submission_count > 1 AS competing_submission_warning_flag,
        s.selected_submission_uid
            IS DISTINCT FROM s.modified_selected_submission_uid
         OR s.selected_submission_uid
            IS DISTINCT FROM s.created_selected_submission_uid
            AS source_date_ordering_disagreement_flag,
        s.detail_rows > 1 AS duplicate_detail_rows_in_selected_submission_flag,
        s.selected_source_date_window_status
            <> 'in_planned_activity_window'
            AS planned_window_warning_flag,
        s.stocktake_holder_role = 'target_holder'
         AND s.target_holder_submission_count > 1
            AS repeated_target_holder_submission_flag
    FROM selected s
)
SELECT
    md5(
        concat_ws(
            '|',
            'supply_amdd_stocktake_snapshot_selection',
            stocktake_holder_role,
            stocktake_holder_uid,
            product_key,
            base_unit_key
        )
    ) AS stocktake_snapshot_selection_key,
    stocktake_holder_role,
    stocktake_holder_type,
    stocktake_holder_uid,
    activity_uid,
    template_uid AS selected_template_uid,
    template_code AS selected_template_code,
    product_key,
    product_family,
    base_unit_key,
    selected_submission_uid,
    amdd_observed_submission_key AS selected_amdd_observed_submission_key,
    min_source_business_date_text AS selected_min_source_business_date_text,
    max_source_business_date_text AS selected_max_source_business_date_text,
    max_source_business_date AS selected_source_business_date,
    planned_start_date,
    planned_end_date,
    selected_source_date_window_status,
    submission_created_date AS selected_submission_created_date,
    submission_last_modified_date AS selected_submission_last_modified_date,
    last_detail_event_created_at AS selected_last_detail_event_created_at,
    detail_rows AS selected_submission_detail_rows,
    detail_events AS selected_submission_detail_events,
    source_category_count AS selected_source_category_count,
    source_category_values AS selected_source_category_values,
    submission_snapshot_base_unit_quantity
        AS selected_snapshot_base_unit_quantity,
    competing_submission_count,
    cardinality(non_selected_submission_uids)
        AS non_selected_submission_count,
    target_holder_submission_count,
    warning_ready_flag,
    warning_detail_rows,
    product_decision_gate_id,
    source_business_date_issue_flag,
    competing_submission_warning_flag,
    source_date_ordering_disagreement_flag,
    duplicate_detail_rows_in_selected_submission_flag,
    planned_window_warning_flag,
    repeated_target_holder_submission_flag,
    CASE
        WHEN warning_ready_flag
          OR product_decision_gate_id IS NOT NULL
          OR source_business_date_issue_flag
          OR competing_submission_warning_flag
          OR source_date_ordering_disagreement_flag
          OR duplicate_detail_rows_in_selected_submission_flag
          OR planned_window_warning_flag
          OR repeated_target_holder_submission_flag
            THEN 'selected_with_warning'
        ELSE 'selected'
    END AS snapshot_selection_status,
    array_remove(ARRAY[
        CASE
            WHEN warning_ready_flag
                THEN 'ready_with_warning_product_gate'
        END,
        CASE
            WHEN product_decision_gate_id IS NOT NULL
                THEN product_decision_gate_id
        END,
        CASE
            WHEN source_business_date_issue_flag
                THEN 'source_business_date_issue'
        END,
        CASE
            WHEN competing_submission_warning_flag
                THEN 'competing_submissions'
        END,
        CASE
            WHEN source_date_ordering_disagreement_flag
                THEN 'source_date_platform_ordering_disagreement'
        END,
        CASE
            WHEN duplicate_detail_rows_in_selected_submission_flag
                THEN 'duplicate_detail_rows_in_selected_submission'
        END,
        CASE
            WHEN planned_window_warning_flag
                THEN selected_source_date_window_status
        END,
        CASE
            WHEN repeated_target_holder_submission_flag
                THEN 'repeated_target_holder_submission'
        END
    ], NULL) AS selection_warning_reasons,
    competing_submission_uids,
    non_selected_submission_uids,
    source_detail_rows,
    source_submission_snapshot_quantity_sum,
    source_handoff_keys AS selected_source_handoff_keys,
    source_event_ids AS selected_source_event_ids,
    source_observed_detail_keys AS selected_source_observed_detail_keys,
    now() AS snapshot_selection_build_timestamp
FROM statused;

CREATE TABLE supply_work.supply_amdd_stocktake_snapshot_selection_source AS
WITH source_statused AS (
    SELECT
        r.*,
        g.competing_submission_uids,
        COALESCE(g.non_selected_submission_uids, ARRAY[]::text[])
            AS non_selected_submission_uids,
        r.source_date_selection_rank = 1 AS selected_snapshot_flag,
        CASE
            WHEN r.max_source_business_date IS NULL
                THEN 'missing_source_business_date'
            WHEN r.planned_start_date IS NULL OR r.planned_end_date IS NULL
                THEN 'missing_planned_activity_window'
            WHEN r.max_source_business_date < r.planned_start_date
                THEN 'before_planned_activity_window'
            WHEN r.max_source_business_date > r.planned_end_date
                THEN 'after_planned_activity_window'
            ELSE 'in_planned_activity_window'
        END AS source_date_window_status,
        (
            r.source_business_date_text_count > 1
         OR r.parsed_source_business_date_count > 1
         OR r.source_business_date_warning_status IS NOT NULL
         OR r.max_source_business_date IS NULL
        ) AS source_business_date_issue_flag
    FROM amdd_stocktake_selection_ranked r
    JOIN amdd_stocktake_selection_group_context g
        ON g.stocktake_holder_role = r.stocktake_holder_role
       AND g.stocktake_holder_uid = r.stocktake_holder_uid
       AND g.product_key = r.product_key
       AND g.base_unit_key = r.base_unit_key
)
SELECT
    md5(
        concat_ws(
            '|',
            'supply_amdd_stocktake_snapshot_selection_source',
            stocktake_holder_role,
            stocktake_holder_uid,
            product_key,
            base_unit_key,
            submission_uid
        )
    ) AS stocktake_snapshot_selection_source_key,
    md5(
        concat_ws(
            '|',
            'supply_amdd_stocktake_snapshot_selection',
            stocktake_holder_role,
            stocktake_holder_uid,
            product_key,
            base_unit_key
        )
    ) AS stocktake_snapshot_selection_key,
    stocktake_holder_role,
    stocktake_holder_type,
    stocktake_holder_uid,
    activity_uid,
    template_uid,
    template_code,
    product_key,
    product_family,
    base_unit_key,
    selected_submission_uid,
    submission_uid,
    amdd_observed_submission_key,
    selected_snapshot_flag,
    CASE
        WHEN selected_snapshot_flag THEN 'selected_submission_snapshot'
        ELSE 'non_selected_source_evidence'
    END AS submission_selection_status,
    source_date_selection_rank,
    modified_selection_rank,
    created_selection_rank,
    modified_selected_submission_uid,
    created_selected_submission_uid,
    competing_submission_count,
    competing_submission_uids,
    non_selected_submission_uids,
    min_source_business_date_text,
    max_source_business_date_text,
    max_source_business_date AS source_business_date,
    source_date_window_status,
    source_business_date_issue_flag,
    planned_start_date,
    planned_end_date,
    submission_created_date,
    submission_last_modified_date,
    last_detail_event_created_at,
    detail_rows,
    detail_events,
    warning_ready_flag,
    warning_detail_rows,
    product_decision_gate_id,
    source_category_count,
    source_category_values,
    submission_snapshot_base_unit_quantity,
    source_handoff_keys,
    source_event_ids,
    source_observed_detail_keys,
    array_remove(ARRAY[
        CASE
            WHEN warning_ready_flag
                THEN 'ready_with_warning_product_gate'
        END,
        CASE
            WHEN product_decision_gate_id IS NOT NULL
                THEN product_decision_gate_id
        END,
        CASE
            WHEN source_business_date_issue_flag
                THEN 'source_business_date_issue'
        END,
        CASE
            WHEN competing_submission_count > 1
                THEN 'competing_submissions'
        END,
        CASE
            WHEN selected_submission_uid
                IS DISTINCT FROM modified_selected_submission_uid
              OR selected_submission_uid
                IS DISTINCT FROM created_selected_submission_uid
                THEN 'source_date_platform_ordering_disagreement'
        END,
        CASE
            WHEN detail_rows > 1
                THEN 'duplicate_detail_rows_in_submission'
        END,
        CASE
            WHEN source_date_window_status <> 'in_planned_activity_window'
                THEN source_date_window_status
        END,
        CASE
            WHEN NOT selected_snapshot_flag
                THEN 'non_selected_source_evidence'
        END
    ], NULL) AS source_warning_reasons,
    now() AS snapshot_selection_source_build_timestamp
FROM source_statused;

CREATE UNIQUE INDEX supply_amdd_stocktake_snapshot_selection_key_idx
    ON supply_work.supply_amdd_stocktake_snapshot_selection (
        stocktake_snapshot_selection_key
    );

CREATE UNIQUE INDEX supply_amdd_stocktake_snapshot_selection_grain_idx
    ON supply_work.supply_amdd_stocktake_snapshot_selection (
        stocktake_holder_role,
        stocktake_holder_uid,
        product_key,
        base_unit_key
    );

CREATE INDEX supply_amdd_stocktake_snapshot_selection_status_idx
    ON supply_work.supply_amdd_stocktake_snapshot_selection (
        snapshot_selection_status,
        stocktake_holder_role
    );

CREATE INDEX supply_amdd_stocktake_snapshot_selection_holder_idx
    ON supply_work.supply_amdd_stocktake_snapshot_selection (
        stocktake_holder_role,
        stocktake_holder_uid
    );

CREATE UNIQUE INDEX supply_amdd_stocktake_snapshot_selection_source_key_idx
    ON supply_work.supply_amdd_stocktake_snapshot_selection_source (
        stocktake_snapshot_selection_source_key
    );

CREATE INDEX supply_amdd_stocktake_snapshot_selection_source_selection_idx
    ON supply_work.supply_amdd_stocktake_snapshot_selection_source (
        stocktake_snapshot_selection_key,
        selected_snapshot_flag
    );

CREATE INDEX supply_amdd_stocktake_snapshot_selection_source_grain_idx
    ON supply_work.supply_amdd_stocktake_snapshot_selection_source (
        stocktake_holder_role,
        stocktake_holder_uid,
        product_key,
        base_unit_key
    );

COMMENT ON TABLE supply_work.supply_amdd_stocktake_snapshot_selection IS
    'Selected AMDD stocktake snapshots at stocktake holder role + holder + product + base unit grain. Uses source business date first; not reconciliation, closeout, routine monthly selection, completeness, or BI.';

COMMENT ON TABLE supply_work.supply_amdd_stocktake_snapshot_selection_source IS
    'Submission-level AMDD stocktake source evidence for selected and non-selected submissions behind supply_amdd_stocktake_snapshot_selection.';
