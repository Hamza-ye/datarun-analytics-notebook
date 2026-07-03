-- Build selected routine stocktake snapshots.
--
-- Grain:
-- - one selected stocktake snapshot per target HF + product + business month.
--
-- Separation of concerns:
-- - product-aware stocktake quantities come from
--   supply_routine_stock_product_quantity_projection;
-- - submission timestamps and source date quality come from
--   supply_routine_stock_movement_observed_detail;
-- - this surface selects source-reported stock-on-hand snapshots only.
--
-- This is not inferred consumption, a completeness surface, a BI mart, or a
-- source of zero rows for missing stocktake reports.

CREATE SCHEMA IF NOT EXISTS supply_work;

DROP TABLE IF EXISTS supply_work.supply_routine_stocktake_snapshot_selection;

CREATE TABLE supply_work.supply_routine_stocktake_snapshot_selection AS
WITH eligible_detail AS (
    SELECT
        q.product_quantity_projection_key,
        q.observed_work_source_row_id,
        q.authority_projection_key,
        q.source_system,
        q.source_layer,
        q.event_id,
        q.parent_event_id,
        q.submission_uid,
        q.assignment_uid,
        q.team_uid,
        q.actor_team_code,
        q.stock_org_unit_uid,
        q.stock_org_unit_code,
        q.stock_org_unit_name,
        q.target_hf_code,
        q.target_hf_name,
        q.target_hf_match_method,
        q.target_hf_status,
        q.authority_status,
        q.business_date,
        q.business_month,
        q.source_category_value,
        q.product_key,
        q.product_family,
        q.base_unit_key,
        q.base_unit_quantity,
        q.product_quantity_status,
        q.product_quantity_eligible_flag,
        q.detail_payload_quality_flag,
        q.quantity_quality_flag,
        q.commodity_quality_flag,
        o.submission_created_date,
        o.submission_last_modified_date,
        o.business_date_quality_flag,
        root.created_at AS root_event_created_at
    FROM supply_work.supply_routine_stock_product_quantity_projection q
    JOIN supply_work.supply_routine_stock_movement_observed_detail o
        ON o.source_row_id = q.observed_work_source_row_id
    LEFT JOIN supply_work.supply_routine_stock_movement_observed_detail root
        ON root.event_id = o.root_event_id
       AND root.row_role = 'root'
    WHERE q.movement_type = 'stocktake'
      AND q.authority_status IN ('valid', 'valid_with_warning')
      AND q.product_quantity_eligible_flag = true
),
submission_snapshot AS (
    SELECT
        target_hf_code,
        min(target_hf_name) AS target_hf_name,
        min(target_hf_match_method) AS target_hf_match_method,
        CASE
            WHEN bool_or(target_hf_status = 'valid_with_warning')
                THEN 'valid_with_warning'
            ELSE 'valid'
        END AS target_hf_status,
        min(stock_org_unit_uid) AS stock_org_unit_uid,
        min(stock_org_unit_code) AS stock_org_unit_code,
        min(stock_org_unit_name) AS stock_org_unit_name,
        product_key,
        min(product_family) AS product_family,
        min(base_unit_key) AS base_unit_key,
        business_month,
        submission_uid,
        min(parent_event_id) AS selected_root_event_id,
        min(assignment_uid) AS assignment_uid,
        min(team_uid) AS team_uid,
        min(actor_team_code) AS actor_team_code,
        min(business_date) AS selected_business_date,
        count(*) AS selected_submission_detail_row_count,
        count(DISTINCT product_quantity_projection_key)
            AS selected_submission_distinct_detail_rows,
        sum(base_unit_quantity) AS selected_snapshot_base_unit_quantity,
        min(submission_created_date) AS submission_created_date,
        min(submission_last_modified_date) AS submission_last_modified_date,
        min(root_event_created_at) AS root_event_created_at,
        CASE
            WHEN bool_or(authority_status = 'valid_with_warning')
                THEN 'valid_with_warning'
            ELSE 'valid'
        END AS authority_status,
        min(business_date_quality_flag) FILTER (
            WHERE business_date_quality_flag <> 'OK'
        ) AS business_date_warning_flag,
        count(*) FILTER (WHERE business_date_quality_flag <> 'OK')
            AS business_date_warning_detail_rows,
        count(*) FILTER (WHERE detail_payload_quality_flag <> 'OK')
            AS detail_payload_warning_detail_rows,
        count(*) FILTER (WHERE quantity_quality_flag <> 'OK')
            AS quantity_warning_detail_rows,
        count(*) FILTER (WHERE commodity_quality_flag <> 'OK')
            AS commodity_warning_detail_rows,
        count(DISTINCT source_category_value) AS source_category_value_count,
        min(source_category_value) AS representative_source_category_value,
        min(product_quantity_status) AS product_quantity_status,
        array_agg(event_id ORDER BY event_id) AS source_detail_event_ids,
        array_agg(product_quantity_projection_key ORDER BY product_quantity_projection_key)
            AS source_product_quantity_projection_keys
    FROM eligible_detail
    GROUP BY
        target_hf_code,
        product_key,
        business_month,
        submission_uid
),
ranked_snapshot AS (
    SELECT
        s.*,
        count(*) OVER (
            PARTITION BY target_hf_code, product_key, business_month
        ) AS competing_submission_count,
        row_number() OVER (
            PARTITION BY target_hf_code, product_key, business_month
            ORDER BY
                submission_last_modified_date DESC,
                root_event_created_at DESC,
                submission_uid DESC
        ) AS modified_selection_rank,
        row_number() OVER (
            PARTITION BY target_hf_code, product_key, business_month
            ORDER BY
                submission_created_date DESC,
                root_event_created_at DESC,
                submission_uid DESC
        ) AS created_selection_rank,
        first_value(submission_uid) OVER (
            PARTITION BY target_hf_code, product_key, business_month
            ORDER BY
                submission_created_date DESC,
                root_event_created_at DESC,
                submission_uid DESC
        ) AS created_order_selected_submission_uid
    FROM submission_snapshot s
),
selected_snapshot AS (
    SELECT
        r.*,
        CASE
            WHEN business_month >= date_trunc('month', CURRENT_DATE)::date
                THEN 'open'
            ELSE 'closed'
        END AS period_state,
        selected_submission_detail_row_count > 1
            AS duplicate_product_rows_in_submission_flag,
        created_order_selected_submission_uid IS DISTINCT FROM submission_uid
            AS created_order_disagreement_flag,
        COALESCE(business_date_warning_flag, 'OK') AS business_date_quality_flag,
        (
            authority_status = 'valid_with_warning'
            OR target_hf_status = 'valid_with_warning'
            OR business_date_warning_flag IS NOT NULL
            OR selected_submission_detail_row_count > 1
            OR competing_submission_count > 1
            OR created_order_selected_submission_uid IS DISTINCT FROM submission_uid
            OR business_month >= date_trunc('month', CURRENT_DATE)::date
        ) AS selected_with_warning_flag
    FROM ranked_snapshot r
    WHERE modified_selection_rank = 1
)
SELECT
    md5(
        concat_ws(
            '|',
            'supply_routine_stocktake_snapshot_selection',
            target_hf_code,
            product_key,
            business_month::text
        )
    ) AS stocktake_snapshot_selection_key,
    target_hf_code,
    target_hf_name,
    target_hf_match_method,
    target_hf_status,
    stock_org_unit_uid,
    stock_org_unit_code,
    stock_org_unit_name,
    product_key,
    product_family,
    base_unit_key,
    business_month,
    period_state,
    selected_business_date,
    submission_uid AS selected_submission_uid,
    selected_root_event_id,
    assignment_uid AS selected_assignment_uid,
    team_uid AS selected_team_uid,
    actor_team_code AS selected_actor_team_code,
    submission_created_date,
    submission_last_modified_date,
    root_event_created_at,
    selected_submission_detail_row_count,
    selected_submission_distinct_detail_rows,
    duplicate_product_rows_in_submission_flag,
    competing_submission_count,
    created_order_disagreement_flag,
    created_order_selected_submission_uid,
    selected_snapshot_base_unit_quantity,
    authority_status,
    business_date_quality_flag,
    business_date_warning_detail_rows,
    detail_payload_warning_detail_rows,
    quantity_warning_detail_rows,
    commodity_warning_detail_rows,
    source_category_value_count,
    representative_source_category_value,
    product_quantity_status,
    CASE
        WHEN selected_with_warning_flag THEN 'selected_with_warning'
        ELSE 'selected'
    END AS snapshot_selection_status,
    source_detail_event_ids,
    source_product_quantity_projection_keys,
    now() AS snapshot_selection_build_timestamp
FROM selected_snapshot;

CREATE UNIQUE INDEX supply_routine_stocktake_snapshot_selection_key_idx
    ON supply_work.supply_routine_stocktake_snapshot_selection (
        stocktake_snapshot_selection_key
    );

CREATE UNIQUE INDEX supply_routine_stocktake_snapshot_selection_grain_idx
    ON supply_work.supply_routine_stocktake_snapshot_selection (
        target_hf_code,
        product_key,
        business_month
    );

CREATE INDEX supply_routine_stocktake_snapshot_selection_month_idx
    ON supply_work.supply_routine_stocktake_snapshot_selection (
        business_month,
        period_state
    );

CREATE INDEX supply_routine_stocktake_snapshot_selection_status_idx
    ON supply_work.supply_routine_stocktake_snapshot_selection (
        snapshot_selection_status,
        authority_status
    );

COMMENT ON TABLE supply_work.supply_routine_stocktake_snapshot_selection IS
    'Selected routine stocktake snapshots at target HF + product + business month grain. Uses accepted routine product quantity rows and public.data_submission.last_modified_date ordering; not inferred consumption, completeness, or BI.';
