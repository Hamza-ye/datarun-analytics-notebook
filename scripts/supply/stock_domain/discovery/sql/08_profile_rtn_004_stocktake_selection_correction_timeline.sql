-- RTN-004 read-only assessment of routine stocktake duplicate rows, competing
-- submissions, current-state modification evidence, deletion/replacement
-- signals, and convention trends. PostgreSQL does not permit temporary CTAS
-- under a READ ONLY transaction, so this profile uses a normal transaction
-- solely for pg_temp tables. Every created object is TEMP ... ON COMMIT DROP,
-- the script ends with ROLLBACK, and no persistent object is changed.

\pset null 'NULL'
\pset pager off
\timing on

BEGIN;

\echo 'RTN004-01 source watermarks and current snapshot materialization'
SELECT
    date '2026-07-13' AS assessment_date,
    max(ds._airbyte_extracted_at) AS submission_source_watermark,
    (
        SELECT max(tc._airbyte_extracted_at)
        FROM public.tall_canonical tc
        WHERE tc.activity_uid = 'c1bnCUk9Ywi'
          AND tc.template_uid = 'eKCIxhng48k'
    ) AS canonical_source_watermark,
    (
        SELECT max(snapshot_selection_build_timestamp)
        FROM supply_work.supply_routine_stocktake_snapshot_selection
    ) AS current_selection_built_at,
    (
        SELECT count(*)
        FROM supply_work.supply_routine_stocktake_snapshot_selection
    ) AS current_selected_rows
FROM public.data_submission ds
WHERE ds.activity_uid = 'c1bnCUk9Ywi'
  AND ds.template_uid = 'eKCIxhng48k';

\echo 'RTN004-02 current-state source history capabilities'
WITH uid_shape AS (
    SELECT uid, count(*) AS physical_rows
    FROM public.data_submission
    WHERE activity_uid = 'c1bnCUk9Ywi'
      AND template_uid = 'eKCIxhng48k'
    GROUP BY uid
), history_tables AS (
    SELECT table_schema, table_name
    FROM information_schema.tables
    WHERE lower(table_name) ~ '(data_submission.*(history|version|audit))|((history|version|audit).*data_submission)'
)
SELECT
    sum(physical_rows) AS physical_source_rows,
    count(*) AS distinct_submission_uids,
    count(*) FILTER (WHERE physical_rows > 1) AS duplicated_uid_groups,
    max(physical_rows) AS max_physical_rows_per_uid,
    (SELECT count(*) FROM history_tables) AS candidate_history_tables,
    (
        SELECT string_agg(
            table_schema || '.' || table_name,
            ', ' ORDER BY table_schema, table_name
        )
        FROM history_tables
    ) AS candidate_history_table_names
FROM uid_shape;

CREATE TEMP TABLE rtn004_submission ON COMMIT DROP AS
WITH current_submission AS (
    SELECT DISTINCT ON (ds.uid)
        ds.*
    FROM public.data_submission ds
    WHERE ds.activity_uid = 'c1bnCUk9Ywi'
      AND ds.template_uid = 'eKCIxhng48k'
    ORDER BY ds.uid, ds._airbyte_extracted_at DESC, ds.id DESC
), date_value AS (
    SELECT
        tc.submission_uid,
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
       AND ce.safe_name = 'dateonly'
    WHERE tc.activity_uid = 'c1bnCUk9Ywi'
      AND tc.template_uid = 'eKCIxhng48k'
    GROUP BY tc.submission_uid
), root_event AS (
    SELECT
        e.submission_uid,
        count(*) FILTER (WHERE e.deleted_at IS NULL) AS active_root_events,
        min(e.created_at) FILTER (WHERE e.deleted_at IS NULL)
            AS root_event_created_at,
        max(e.updated_at) FILTER (WHERE e.deleted_at IS NULL)
            AS root_event_updated_at
    FROM public.events e
    WHERE e.activity_uid = 'c1bnCUk9Ywi'
      AND e.template_uid = 'eKCIxhng48k'
      AND e.parent_event_id IS NULL
    GROUP BY e.submission_uid
)
SELECT
    ds.uid AS submission_uid,
    ds.assignment_uid,
    ds.team_uid,
    ds.org_unit_uid,
    ds.created_by,
    ds.last_modified_by,
    ds.created_date,
    ds.last_modified_date,
    ds.submission_version,
    ds.template_version_no,
    ds.template_version_uid,
    COALESCE(ds.deleted, false) AS deleted_flag,
    ds.deleted_at,
    dv.business_date,
    date_trunc('month', dv.business_date)::date AS business_month,
    date_trunc('month', ds.created_date)::date AS submission_created_month,
    date_trunc('month', ds.last_modified_date)::date
        AS submission_modified_month,
    re.active_root_events,
    re.root_event_created_at,
    re.root_event_updated_at,
    CASE
        WHEN dv.business_date IS NULL THEN 'missing_business_month'
        WHEN date_trunc('month', dv.business_date)::date
            = (date_trunc('month', ds.created_date) - interval '1 month')::date
            THEN 'selected_previous_month'
        WHEN date_trunc('month', dv.business_date)::date
            = date_trunc('month', ds.created_date)::date
            THEN 'selected_submission_month'
        WHEN date_trunc('month', dv.business_date)::date
            < (date_trunc('month', ds.created_date) - interval '1 month')::date
            THEN 'selected_older_month'
        ELSE 'selected_future_month'
    END AS selected_month_relation,
    ds.last_modified_date IS DISTINCT FROM ds.created_date
        AS modified_timestamp_differs_flag,
    ds.last_modified_by IS DISTINCT FROM ds.created_by
        AS modifier_differs_from_creator_flag
FROM current_submission ds
LEFT JOIN date_value dv ON dv.submission_uid = ds.uid
LEFT JOIN root_event re ON re.submission_uid = ds.uid;

CREATE TEMP TABLE rtn004_detail ON COMMIT DROP AS
WITH detail_value AS (
    SELECT
        s.submission_uid,
        s.assignment_uid,
        s.team_uid,
        s.org_unit_uid,
        s.created_by,
        s.created_date,
        s.last_modified_date,
        s.submission_version,
        s.template_version_no,
        s.business_date,
        s.business_month,
        s.submission_created_month,
        s.selected_month_relation,
        e.event_id,
        max(COALESCE(ov.code, tc.value_text, tc.value_ref_uid)) FILTER (
            WHERE ce.safe_name = 'wh_category_hf'
        ) AS source_category_value,
        max(tc.value_number) FILTER (
            WHERE ce.safe_name = 'wh_quantity'
        ) AS quantity_raw
    FROM rtn004_submission s
    JOIN public.events e
        ON e.submission_uid = s.submission_uid
       AND e.activity_uid = 'c1bnCUk9Ywi'
       AND e.template_uid = 'eKCIxhng48k'
       AND e.parent_event_id IS NOT NULL
       AND e.deleted_at IS NULL
    LEFT JOIN public.tall_canonical tc
        ON tc.submission_uid = s.submission_uid
       AND tc.activity_uid = 'c1bnCUk9Ywi'
       AND tc.template_uid = 'eKCIxhng48k'
       AND tc.instance_key = e.event_id
    LEFT JOIN public.canonical_element ce
        ON ce.id = tc.canonical_element_id
       AND ce.template_uid = tc.template_uid
    LEFT JOIN public.option_value ov
        ON ce.safe_name = 'wh_category_hf'
       AND tc.value_ref_type = 'Option'
       AND ov.uid = tc.value_ref_uid
    WHERE NOT s.deleted_flag
    GROUP BY
        s.submission_uid,
        s.assignment_uid,
        s.team_uid,
        s.org_unit_uid,
        s.created_by,
        s.created_date,
        s.last_modified_date,
        s.submission_version,
        s.template_version_no,
        s.business_date,
        s.business_month,
        s.submission_created_month,
        s.selected_month_relation,
        e.event_id
)
SELECT
    d.*,
    COALESCE(tl.target_entity_code, tl.target_org_unit_code, d.org_unit_uid)
        AS holder_key,
    b.product_key,
    b.product_family,
    CASE
        WHEN b.product_key IN ('primaquine_15mg', 'primaquine_7_5mg')
            THEN 'primaquine_unit_effect_parked'
        ELSE 'stocktake_context_quantity_comparable'
    END AS rtn003_quantity_effect_status
FROM detail_value d
LEFT JOIN ref_core.target_list tl
    ON tl.source_authority_key = 'supply_hf_stocktake_reporting_scope'
   AND tl.assignment_uid = d.assignment_uid
LEFT JOIN supply_work.supply_product_unit_bridge b
    ON b.source_system = 'datarun_public'
   AND b.source_category_value = d.source_category_value
   AND b.source_quantity_context = 'stocktake_balance';

CREATE TEMP TABLE rtn004_submission_product ON COMMIT DROP AS
SELECT
    holder_key,
    product_key,
    min(product_family) AS product_family,
    business_month,
    submission_uid,
    min(assignment_uid) AS assignment_uid,
    min(team_uid) AS team_uid,
    min(created_by) AS created_by,
    min(created_date) AS created_date,
    min(last_modified_date) AS last_modified_date,
    min(submission_version) AS submission_version,
    min(template_version_no) AS template_version_no,
    min(submission_created_month) AS submission_created_month,
    min(selected_month_relation) AS selected_month_relation,
    count(*) AS product_detail_rows,
    count(DISTINCT quantity_raw) AS distinct_quantities,
    min(quantity_raw) AS min_quantity,
    max(quantity_raw) AS max_quantity,
    sum(quantity_raw) AS current_sum_quantity,
    count(DISTINCT quantity_raw) = 1 AS duplicate_quantities_identical_flag,
    min(rtn003_quantity_effect_status) AS rtn003_quantity_effect_status
FROM rtn004_detail
WHERE holder_key IS NOT NULL
  AND product_key IS NOT NULL
  AND business_month IS NOT NULL
  AND quantity_raw IS NOT NULL
GROUP BY holder_key, product_key, business_month, submission_uid;

CREATE TEMP TABLE rtn004_ranked_candidate ON COMMIT DROP AS
WITH group_stats AS (
    SELECT
        holder_key,
        product_key,
        business_month,
        count(*) AS competing_submission_count,
        count(DISTINCT current_sum_quantity) AS competing_quantity_count,
        count(DISTINCT created_by) AS competing_creator_count,
        min(created_date) AS first_candidate_created_at,
        max(created_date) AS last_candidate_created_at
    FROM rtn004_submission_product
    GROUP BY holder_key, product_key, business_month
)
SELECT
    sp.*,
    gs.competing_submission_count,
    gs.competing_quantity_count,
    gs.competing_creator_count,
    gs.first_candidate_created_at,
    gs.last_candidate_created_at,
    row_number() OVER (
        PARTITION BY sp.holder_key, sp.product_key, sp.business_month
        ORDER BY
            sp.last_modified_date DESC,
            sp.created_date DESC,
            sp.submission_uid DESC
    ) AS modified_order_rank,
    row_number() OVER (
        PARTITION BY sp.holder_key, sp.product_key, sp.business_month
        ORDER BY sp.created_date DESC, sp.submission_uid DESC
    ) AS created_order_rank
FROM rtn004_submission_product sp
JOIN group_stats gs
    ON gs.holder_key = sp.holder_key
   AND gs.product_key = sp.product_key
   AND gs.business_month = sp.business_month;

\echo 'RTN004-03 source current-state modification and deletion evidence'
SELECT
    count(*) AS submissions,
    count(*) FILTER (WHERE NOT deleted_flag) AS active_submissions,
    count(*) FILTER (WHERE deleted_flag) AS deleted_submissions,
    count(*) FILTER (WHERE deleted_at IS NOT NULL) AS submissions_with_deleted_at,
    count(*) FILTER (WHERE submission_version IS NULL)
        AS missing_submission_version,
    min(submission_version) AS min_submission_version,
    max(submission_version) AS max_submission_version,
    count(*) FILTER (WHERE COALESCE(submission_version, 0) > 1)
        AS submissions_version_gt_1,
    count(*) FILTER (WHERE modified_timestamp_differs_flag)
        AS modified_timestamp_differs,
    count(*) FILTER (WHERE modifier_differs_from_creator_flag)
        AS modifier_differs_from_creator,
    min(created_date) AS min_created_date,
    max(created_date) AS max_created_date,
    min(last_modified_date) AS min_last_modified_date,
    max(last_modified_date) AS max_last_modified_date
FROM rtn004_submission;

\echo 'RTN004-04 deleted submission possible replacement evidence'
WITH deleted AS (
    SELECT *
    FROM rtn004_submission
    WHERE deleted_flag OR deleted_at IS NOT NULL
), replacement AS (
    SELECT
        d.submission_uid AS deleted_submission_uid,
        count(a.submission_uid) AS same_assignment_month_active_candidates,
        count(a.submission_uid) FILTER (
            WHERE a.created_date > COALESCE(d.deleted_at, d.last_modified_date)
        ) AS active_candidates_created_after_deletion,
        count(a.submission_uid) FILTER (
            WHERE a.created_by = d.created_by
        ) AS active_candidates_same_creator
    FROM deleted d
    LEFT JOIN rtn004_submission a
        ON NOT a.deleted_flag
       AND a.assignment_uid = d.assignment_uid
       AND a.business_month = d.business_month
       AND a.submission_uid <> d.submission_uid
    GROUP BY d.submission_uid
)
SELECT
    count(*) AS deleted_submissions,
    count(*) FILTER (WHERE same_assignment_month_active_candidates > 0)
        AS deleted_with_possible_same_month_replacement,
    count(*) FILTER (WHERE active_candidates_created_after_deletion > 0)
        AS deleted_with_candidate_created_after_deletion,
    count(*) FILTER (WHERE active_candidates_same_creator > 0)
        AS deleted_with_same_creator_candidate,
    max(same_assignment_month_active_candidates)
        AS max_possible_replacements,
    0::bigint AS explicit_predecessor_successor_links
FROM replacement;

\echo 'RTN004-05 duplicate product rows inside one submission'
SELECT
    CASE
        WHEN product_detail_rows = 1 THEN 'one_product_row'
        WHEN duplicate_quantities_identical_flag
            THEN 'duplicate_rows_identical_quantities'
        ELSE 'duplicate_rows_different_quantities'
    END AS within_submission_shape,
    count(*) AS submission_product_snapshots,
    count(DISTINCT submission_uid) AS submissions,
    count(DISTINCT holder_key) AS holders,
    count(DISTINCT product_key) AS products,
    sum(product_detail_rows) AS source_detail_rows,
    sum(current_sum_quantity) AS current_sum_quantity
FROM rtn004_submission_product
GROUP BY
    CASE
        WHEN product_detail_rows = 1 THEN 'one_product_row'
        WHEN duplicate_quantities_identical_flag
            THEN 'duplicate_rows_identical_quantities'
        ELSE 'duplicate_rows_different_quantities'
    END
ORDER BY within_submission_shape;

\echo 'RTN004-06 competing HF/product/month submission severity'
WITH monthly_group AS (
    SELECT
        holder_key,
        product_key,
        business_month,
        max(competing_submission_count) AS submissions,
        max(competing_quantity_count) AS quantities,
        max(competing_creator_count) AS creators,
        bool_or(product_detail_rows > 1) AS has_within_submission_duplicates,
        max(last_candidate_created_at - first_candidate_created_at)
            AS candidate_creation_span
    FROM rtn004_ranked_candidate
    GROUP BY holder_key, product_key, business_month
)
SELECT
    CASE
        WHEN submissions = 1 AND NOT has_within_submission_duplicates
            THEN 'single_clean_candidate'
        WHEN submissions = 1 AND has_within_submission_duplicates
            THEN 'single_candidate_with_duplicate_product_rows'
        WHEN submissions > 1 AND quantities = 1
            THEN 'multiple_submissions_same_aggregate_quantity'
        ELSE 'multiple_submissions_different_aggregate_quantity'
    END AS candidate_group_shape,
    count(*) AS hf_product_month_groups,
    count(*) FILTER (WHERE creators > 1) AS groups_with_multiple_creators,
    min(candidate_creation_span) AS min_creation_span,
    max(candidate_creation_span) AS max_creation_span
FROM monthly_group
GROUP BY
    CASE
        WHEN submissions = 1 AND NOT has_within_submission_duplicates
            THEN 'single_clean_candidate'
        WHEN submissions = 1 AND has_within_submission_duplicates
            THEN 'single_candidate_with_duplicate_product_rows'
        WHEN submissions > 1 AND quantities = 1
            THEN 'multiple_submissions_same_aggregate_quantity'
        ELSE 'multiple_submissions_different_aggregate_quantity'
    END
ORDER BY candidate_group_shape;

\echo 'RTN004-07 current modified-order selector behavior on fresh source'
WITH selected AS (
    SELECT *
    FROM rtn004_ranked_candidate
    WHERE modified_order_rank = 1
), created_selected AS (
    SELECT *
    FROM rtn004_ranked_candidate
    WHERE created_order_rank = 1
)
SELECT
    count(*) AS selected_groups,
    count(*) FILTER (WHERE s.competing_submission_count > 1)
        AS selected_from_competing_groups,
    count(*) FILTER (WHERE s.competing_quantity_count > 1)
        AS selected_from_different_quantity_groups,
    count(*) FILTER (WHERE s.product_detail_rows > 1)
        AS selected_with_duplicate_product_rows,
    count(*) FILTER (
        WHERE s.submission_uid IS DISTINCT FROM c.submission_uid
    ) AS modified_vs_created_order_disagreements,
    count(*) FILTER (
        WHERE s.selected_month_relation = 'selected_future_month'
    ) AS selected_future_month_groups,
    count(*) FILTER (
        WHERE s.rtn003_quantity_effect_status
            = 'primaquine_unit_effect_parked'
    ) AS selected_primaquine_unit_effect_parked_groups
FROM selected s
JOIN created_selected c
    ON c.holder_key = s.holder_key
   AND c.product_key = s.product_key
   AND c.business_month = s.business_month;

\echo 'RTN004-08 convention and contention timeline by creation month/version'
WITH duplicate_submission AS (
    SELECT DISTINCT submission_uid
    FROM rtn004_submission_product
    WHERE product_detail_rows > 1
), competing_submission AS (
    SELECT DISTINCT submission_uid
    FROM rtn004_ranked_candidate
    WHERE competing_submission_count > 1
)
SELECT
    s.submission_created_month,
    s.template_version_no,
    count(*) FILTER (WHERE NOT s.deleted_flag) AS active_submissions,
    count(*) FILTER (
        WHERE NOT s.deleted_flag
          AND s.selected_month_relation = 'selected_previous_month'
    ) AS selected_previous_month,
    count(*) FILTER (
        WHERE NOT s.deleted_flag
          AND s.selected_month_relation = 'selected_submission_month'
    ) AS selected_submission_month,
    count(*) FILTER (
        WHERE NOT s.deleted_flag
          AND s.selected_month_relation = 'selected_older_month'
    ) AS selected_older_month,
    count(*) FILTER (
        WHERE NOT s.deleted_flag
          AND s.selected_month_relation = 'selected_future_month'
    ) AS selected_future_month,
    count(*) FILTER (
        WHERE NOT s.deleted_flag AND d.submission_uid IS NOT NULL
    ) AS submissions_with_duplicate_product_rows,
    count(*) FILTER (
        WHERE NOT s.deleted_flag AND c.submission_uid IS NOT NULL
    ) AS submissions_in_competing_product_month_groups,
    round(
        100.0 * count(*) FILTER (
            WHERE NOT s.deleted_flag
              AND s.selected_month_relation = 'selected_previous_month'
        ) / NULLIF(count(*) FILTER (WHERE NOT s.deleted_flag), 0),
        2
    ) AS previous_month_pct,
    round(
        100.0 * count(*) FILTER (
            WHERE NOT s.deleted_flag AND d.submission_uid IS NOT NULL
        ) / NULLIF(count(*) FILTER (WHERE NOT s.deleted_flag), 0),
        2
    ) AS duplicate_product_submission_pct,
    round(
        100.0 * count(*) FILTER (
            WHERE NOT s.deleted_flag AND c.submission_uid IS NOT NULL
        ) / NULLIF(count(*) FILTER (WHERE NOT s.deleted_flag), 0),
        2
    ) AS competing_submission_pct
FROM rtn004_submission s
LEFT JOIN duplicate_submission d ON d.submission_uid = s.submission_uid
LEFT JOIN competing_submission c ON c.submission_uid = s.submission_uid
GROUP BY s.submission_created_month, s.template_version_no
ORDER BY s.submission_created_month, s.template_version_no;

\echo 'RTN004-09 current materialization versus fresh candidate coverage'
SELECT
    (SELECT count(*) FROM rtn004_ranked_candidate WHERE modified_order_rank = 1)
        AS fresh_selected_candidate_groups,
    (
        SELECT count(*)
        FROM supply_work.supply_routine_stocktake_snapshot_selection
    ) AS current_materialized_selected_groups,
    (
        SELECT count(*) FROM rtn004_ranked_candidate
        WHERE modified_order_rank = 1
    ) - (
        SELECT count(*)
        FROM supply_work.supply_routine_stocktake_snapshot_selection
    ) AS fresh_minus_materialized_groups,
    (
        SELECT max(snapshot_selection_build_timestamp)
        FROM supply_work.supply_routine_stocktake_snapshot_selection
    ) AS current_materialization_built_at,
    (
        SELECT max(_airbyte_extracted_at)
        FROM public.tall_canonical
        WHERE activity_uid = 'c1bnCUk9Ywi'
          AND template_uid = 'eKCIxhng48k'
    ) AS fresh_source_watermark;

\echo 'RTN004-10 duplicate-row current-sum inflation evidence'
SELECT
    CASE
        WHEN product_detail_rows = 1 THEN 'one_product_row'
        WHEN duplicate_quantities_identical_flag
            THEN 'duplicate_rows_identical_quantities'
        ELSE 'duplicate_rows_different_quantities'
    END AS within_submission_shape,
    count(*) AS submission_product_snapshots,
    sum(current_sum_quantity) AS current_sum_quantity,
    sum(min_quantity) AS one_row_min_quantity,
    sum(current_sum_quantity - min_quantity)
        AS current_sum_minus_one_row_min_quantity,
    max(product_detail_rows) AS max_product_rows_in_one_submission,
    max(current_sum_quantity - min_quantity)
        AS max_single_snapshot_sum_minus_min
FROM rtn004_submission_product
GROUP BY
    CASE
        WHEN product_detail_rows = 1 THEN 'one_product_row'
        WHEN duplicate_quantities_identical_flag
            THEN 'duplicate_rows_identical_quantities'
        ELSE 'duplicate_rows_different_quantities'
    END
ORDER BY within_submission_shape;

\echo 'RTN004-11 competing submission creation-span severity'
WITH monthly_group AS (
    SELECT
        holder_key,
        product_key,
        business_month,
        max(competing_submission_count) AS submissions,
        max(competing_quantity_count) AS quantities,
        max(last_candidate_created_at - first_candidate_created_at)
            AS creation_span
    FROM rtn004_ranked_candidate
    GROUP BY holder_key, product_key, business_month
    HAVING max(competing_submission_count) > 1
)
SELECT
    CASE
        WHEN creation_span < interval '1 minute' THEN 'under_1_minute'
        WHEN creation_span < interval '1 hour' THEN '1_minute_to_1_hour'
        WHEN creation_span < interval '1 day' THEN '1_hour_to_1_day'
        WHEN creation_span <= interval '7 days' THEN '1_to_7_days'
        ELSE 'over_7_days'
    END AS creation_span_bucket,
    count(*) AS competing_groups,
    count(*) FILTER (WHERE quantities = 1) AS same_quantity_groups,
    count(*) FILTER (WHERE quantities > 1) AS different_quantity_groups,
    min(creation_span) AS min_creation_span,
    max(creation_span) AS max_creation_span
FROM monthly_group
GROUP BY
    CASE
        WHEN creation_span < interval '1 minute' THEN 'under_1_minute'
        WHEN creation_span < interval '1 hour' THEN '1_minute_to_1_hour'
        WHEN creation_span < interval '1 day' THEN '1_hour_to_1_day'
        WHEN creation_span <= interval '7 days' THEN '1_to_7_days'
        ELSE 'over_7_days'
    END
ORDER BY min_creation_span;

\echo 'RTN004-12 modified-timestamp lag without source history'
SELECT
    CASE
        WHEN NOT modified_timestamp_differs_flag THEN 'created_equals_modified'
        WHEN last_modified_date - created_date < interval '1 minute'
            THEN 'modified_under_1_minute'
        WHEN last_modified_date - created_date < interval '1 hour'
            THEN 'modified_1_minute_to_1_hour'
        WHEN last_modified_date - created_date < interval '1 day'
            THEN 'modified_1_hour_to_1_day'
        WHEN last_modified_date - created_date <= interval '7 days'
            THEN 'modified_1_to_7_days'
        ELSE 'modified_over_7_days'
    END AS modification_lag_bucket,
    count(*) AS submissions,
    min(last_modified_date - created_date) AS min_modification_lag,
    max(last_modified_date - created_date) AS max_modification_lag,
    count(*) FILTER (WHERE modifier_differs_from_creator_flag)
        AS different_modifier_submissions,
    min(submission_version) AS min_submission_version,
    max(submission_version) AS max_submission_version
FROM rtn004_submission
GROUP BY
    CASE
        WHEN NOT modified_timestamp_differs_flag THEN 'created_equals_modified'
        WHEN last_modified_date - created_date < interval '1 minute'
            THEN 'modified_under_1_minute'
        WHEN last_modified_date - created_date < interval '1 hour'
            THEN 'modified_1_minute_to_1_hour'
        WHEN last_modified_date - created_date < interval '1 day'
            THEN 'modified_1_hour_to_1_day'
        WHEN last_modified_date - created_date <= interval '7 days'
            THEN 'modified_1_to_7_days'
        ELSE 'modified_over_7_days'
    END
ORDER BY min_modification_lag;

ROLLBACK;
