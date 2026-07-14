-- Historical check for the legacy JSON-backed regular supply stock event fact
-- after running 07_build_supply_regular_stock_event_fact.sql.
--
-- This is not an active MVP validation script. Use
-- 23_check_supply_regular_stock_event_fact_canonical_trial.sql for current
-- canonical observed-work validation.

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
    GROUP BY 1, 2
),
fact_counts AS (
    SELECT
        movement_type,
        row_role,
        count(*) AS fact_events,
        count(DISTINCT submission_uid) AS fact_submissions
    FROM supply_work.supply_regular_stock_event_fact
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

WITH pivot_counts AS (
    SELECT
        'receipt' AS movement_type,
        count(DISTINCT event_id) AS pivot_events,
        count(DISTINCT submission_uid) AS pivot_submissions,
        max(created_at)::date AS pivot_max_created_date
    FROM pivot.fact_hf_receipt_902
    WHERE activity_uid = 'OKP7MWeEEZe'
    UNION ALL
    SELECT
        'stocktake',
        count(DISTINCT event_id),
        count(DISTINCT submission_uid),
        max(created_at)::date
    FROM pivot.fact_wh_stocktake_hf_901
    WHERE activity_uid = 'c1bnCUk9Ywi'
),
fact_counts AS (
    SELECT
        movement_type,
        count(DISTINCT event_id) AS fact_events,
        count(DISTINCT submission_uid) AS fact_submissions,
        max(created_at)::date AS fact_max_created_date
    FROM supply_work.supply_regular_stock_event_fact
    GROUP BY movement_type
)
SELECT
    fc.movement_type,
    fc.fact_events,
    pc.pivot_events,
    fc.fact_events - pc.pivot_events AS fact_minus_pivot_events,
    fc.fact_submissions,
    pc.pivot_submissions,
    fc.fact_submissions - pc.pivot_submissions AS fact_minus_pivot_submissions,
    fc.fact_max_created_date,
    pc.pivot_max_created_date
FROM fact_counts fc
LEFT JOIN pivot_counts pc
    ON pc.movement_type = fc.movement_type
ORDER BY fc.movement_type;

WITH checks AS (
    SELECT 'fact_rows' AS check_name, count(*) AS issue_count
    FROM supply_work.supply_regular_stock_event_fact
    UNION ALL
    SELECT 'duplicate_event_id', count(*)
    FROM (
        SELECT event_id
        FROM supply_work.supply_regular_stock_event_fact
        GROUP BY event_id
        HAVING count(*) > 1
    ) d
    UNION ALL
    SELECT 'duplicate_source_row_id', count(*)
    FROM (
        SELECT source_row_id
        FROM supply_work.supply_regular_stock_event_fact
        GROUP BY source_row_id
        HAVING count(*) > 1
    ) d
    UNION ALL
    SELECT 'rows_without_roster_match', count(*)
    FROM supply_work.supply_regular_stock_event_fact
    WHERE NOT roster_match_flag
    UNION ALL
    SELECT 'detail_rows_missing_current_payload', count(*)
    FROM supply_work.supply_regular_stock_event_fact
    WHERE detail_payload_quality_flag = 'MISSING_CURRENT_PAYLOAD'
    UNION ALL
    SELECT 'quantity_metric_ineligible_detail_rows', count(*)
    FROM supply_work.supply_regular_stock_event_fact
    WHERE row_role = 'detail'
      AND NOT quantity_metric_eligible_flag
    UNION ALL
    SELECT 'rows_without_business_date', count(*)
    FROM supply_work.supply_regular_stock_event_fact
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
FROM supply_work.supply_regular_stock_event_fact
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
    business_date_quality_flag,
    count(*) AS rows,
    min(business_date) AS min_business_date,
    max(business_date) AS max_business_date,
    min(business_date_submission_created_day_diff) AS min_created_day_diff,
    max(business_date_submission_created_day_diff) AS max_created_day_diff
FROM supply_work.supply_regular_stock_event_fact
GROUP BY movement_type, business_date_quality_flag
ORDER BY movement_type, business_date_quality_flag;

SELECT
    movement_type,
    commodity_key,
    commodity_family,
    quantity_normalization_status,
    count(*) AS detail_rows,
    sum(quantity_raw) AS quantity_raw_sum,
    sum(quantity_convention_units) AS quantity_convention_units_sum,
    sum(consumed_quantity_raw) AS consumed_quantity_sum
FROM supply_work.supply_regular_stock_event_fact
WHERE row_role = 'detail'
  AND quantity_metric_eligible_flag
GROUP BY
    movement_type,
    commodity_key,
    commodity_family,
    quantity_normalization_status
ORDER BY movement_type, commodity_family, commodity_key;

SELECT
    movement_type,
    count(*) AS rows,
    count(DISTINCT submission_uid) AS submissions,
    count(DISTINCT actor_team_uid) AS actor_teams,
    count(DISTINCT stock_org_unit_uid) AS stock_org_units,
    count(DISTINCT district_org_unit_uid) AS districts,
    min(business_date) AS min_business_date,
    max(business_date) AS max_business_date
FROM supply_work.supply_regular_stock_event_fact
GROUP BY movement_type
ORDER BY movement_type;
