-- Check the canonical-source regular stock event fact trial after running
-- 22_build_supply_regular_stock_event_fact_canonical_trial.sql.

\pset null 'NULL'

WITH source_counts AS (
    SELECT
        CASE e.activity_uid
            WHEN 'OKP7MWeEEZe' THEN 'receipt'
            WHEN 'c1bnCUk9Ywi' THEN 'stocktake'
        END AS movement_type,
        CASE
            WHEN e.parent_event_id IS NULL THEN 'root'
            ELSE 'detail'
        END AS row_role,
        count(*) AS source_events,
        count(DISTINCT e.submission_uid) AS source_submissions
    FROM public.events e
    JOIN public.data_submission ds
        ON ds.uid = e.submission_uid
       AND ds.activity_uid = e.activity_uid
       AND ds.template_uid = e.template_uid
    WHERE (e.activity_uid, e.template_uid) IN (
        ('OKP7MWeEEZe', 'z0xxGWenaov'),
        ('c1bnCUk9Ywi', 'eKCIxhng48k')
    )
      AND e.deleted_at IS NULL
      AND COALESCE(ds.deleted, false) = false
      AND ds.deleted_at IS NULL
    GROUP BY 1, 2
),
fact_counts AS (
    SELECT
        movement_type,
        row_role,
        count(*) AS fact_events,
        count(DISTINCT submission_uid) AS fact_submissions
    FROM supply_work.supply_regular_stock_event_fact_canonical_trial
    GROUP BY 1, 2
)
SELECT
    COALESCE(sc.movement_type, fc.movement_type) AS movement_type,
    COALESCE(sc.row_role, fc.row_role) AS row_role,
    sc.source_events,
    fc.fact_events,
    fc.fact_events - sc.source_events AS fact_minus_source_events,
    sc.source_submissions,
    fc.fact_submissions
FROM source_counts sc
FULL OUTER JOIN fact_counts fc
    ON fc.movement_type = sc.movement_type
   AND fc.row_role = sc.row_role
ORDER BY movement_type, row_role;

SELECT
    movement_type,
    field_role,
    count(*) AS projection_rows,
    count(DISTINCT submission_uid) AS submissions,
    count(DISTINCT instance_key) AS instances,
    count(*) FILTER (WHERE value_text IS NOT NULL) AS value_text_rows,
    count(*) FILTER (WHERE value_number IS NOT NULL) AS value_number_rows,
    count(*) FILTER (WHERE value_ref_uid IS NOT NULL) AS value_ref_uid_rows,
    count(*) FILTER (WHERE source_value_count > 1) AS duplicate_value_groups
FROM supply_work.supply_regular_stock_canonical_value_projection
GROUP BY movement_type, field_role
ORDER BY movement_type, field_role;

WITH checks AS (
    SELECT 'fact_rows' AS check_name, count(*) AS issue_count
    FROM supply_work.supply_regular_stock_event_fact_canonical_trial
    UNION ALL
    SELECT 'duplicate_event_id', count(*)
    FROM (
        SELECT event_id
        FROM supply_work.supply_regular_stock_event_fact_canonical_trial
        GROUP BY event_id
        HAVING count(*) > 1
    ) d
    UNION ALL
    SELECT 'duplicate_source_row_id', count(*)
    FROM (
        SELECT source_row_id
        FROM supply_work.supply_regular_stock_event_fact_canonical_trial
        GROUP BY source_row_id
        HAVING count(*) > 1
    ) d
    UNION ALL
    SELECT 'rows_without_assignment_scope_match', count(*)
    FROM supply_work.supply_regular_stock_event_fact_canonical_trial
    WHERE NOT roster_match_flag
    UNION ALL
    SELECT 'root_rows_without_business_date_tall', count(*)
    FROM supply_work.supply_regular_stock_event_fact_canonical_trial
    WHERE row_role = 'root'
      AND business_date_tall_id IS NULL
    UNION ALL
    SELECT 'detail_rows_without_commodity_tall', count(*)
    FROM supply_work.supply_regular_stock_event_fact_canonical_trial
    WHERE row_role = 'detail'
      AND commodity_tall_id IS NULL
    UNION ALL
    SELECT 'detail_rows_without_quantity_tall', count(*)
    FROM supply_work.supply_regular_stock_event_fact_canonical_trial
    WHERE row_role = 'detail'
      AND quantity_tall_id IS NULL
    UNION ALL
    SELECT 'detail_rows_missing_canonical_value', count(*)
    FROM supply_work.supply_regular_stock_event_fact_canonical_trial
    WHERE detail_payload_quality_flag = 'MISSING_CANONICAL_VALUE'
    UNION ALL
    SELECT 'quantity_metric_ineligible_detail_rows', count(*)
    FROM supply_work.supply_regular_stock_event_fact_canonical_trial
    WHERE row_role = 'detail'
      AND NOT quantity_metric_eligible_flag
    UNION ALL
    SELECT 'rows_without_business_date', count(*)
    FROM supply_work.supply_regular_stock_event_fact_canonical_trial
    WHERE business_date IS NULL
)
SELECT check_name, issue_count
FROM checks
ORDER BY check_name;

SELECT
    movement_type,
    row_role,
    detail_payload_quality_flag,
    quantity_quality_flag,
    commodity_quality_flag,
    count(*) AS rows
FROM supply_work.supply_regular_stock_event_fact_canonical_trial
GROUP BY
    movement_type,
    row_role,
    detail_payload_quality_flag,
    quantity_quality_flag,
    commodity_quality_flag
ORDER BY
    movement_type,
    row_role,
    detail_payload_quality_flag,
    quantity_quality_flag,
    commodity_quality_flag;

SELECT
    movement_type,
    commodity_key,
    commodity_family,
    quantity_normalization_status,
    count(*) AS detail_rows,
    sum(quantity_raw) AS quantity_raw_sum,
    sum(quantity_convention_units) AS quantity_convention_units_sum,
    sum(consumed_quantity_raw) AS consumed_quantity_sum
FROM supply_work.supply_regular_stock_event_fact_canonical_trial
WHERE row_role = 'detail'
  AND quantity_metric_eligible_flag
GROUP BY
    movement_type,
    commodity_key,
    commodity_family,
    quantity_normalization_status
ORDER BY movement_type, commodity_family, commodity_key;
