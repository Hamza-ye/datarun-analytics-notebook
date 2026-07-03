-- Check observed routine stock movement detail after running
-- 22_build_supply_routine_stock_movement_observed_detail.sql.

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
observed_counts AS (
    SELECT
        movement_type,
        row_role,
        count(*) AS observed_events,
        count(DISTINCT submission_uid) AS observed_submissions
    FROM supply_work.supply_routine_stock_movement_observed_detail
    GROUP BY 1, 2
)
SELECT
    COALESCE(sc.movement_type, oc.movement_type) AS movement_type,
    COALESCE(sc.row_role, oc.row_role) AS row_role,
    sc.source_events,
    oc.observed_events,
    oc.observed_events - sc.source_events AS observed_minus_source_events,
    sc.source_submissions,
    oc.observed_submissions
FROM source_counts sc
FULL OUTER JOIN observed_counts oc
    ON oc.movement_type = sc.movement_type
   AND oc.row_role = sc.row_role
ORDER BY movement_type, row_role;

WITH field_rows AS (
    SELECT
        movement_type,
        'business_date'::text AS field_role,
        submission_uid,
        root_event_id::text AS instance_key,
        business_date_raw AS value_text,
        NULL::numeric AS value_number,
        NULL::text AS value_ref_uid,
        business_date_source_value_count AS source_value_count
    FROM supply_work.supply_routine_stock_movement_observed_detail
    WHERE row_role = 'root'
    UNION ALL
    SELECT
        movement_type,
        'receipt_voucher_number'::text AS field_role,
        submission_uid,
        root_event_id::text AS instance_key,
        receipt_voucher_number_raw AS value_text,
        receipt_voucher_number AS value_number,
        NULL::text AS value_ref_uid,
        receipt_voucher_source_value_count AS source_value_count
    FROM supply_work.supply_routine_stock_movement_observed_detail
    WHERE row_role = 'root'
      AND movement_type = 'receipt'
    UNION ALL
    SELECT
        movement_type,
        'commodity'::text AS field_role,
        submission_uid,
        event_id::text AS instance_key,
        commodity_value_text AS value_text,
        NULL::numeric AS value_number,
        commodity_value_ref_uid AS value_ref_uid,
        commodity_source_value_count AS source_value_count
    FROM supply_work.supply_routine_stock_movement_observed_detail
    WHERE row_role = 'detail'
    UNION ALL
    SELECT
        movement_type,
        'quantity'::text AS field_role,
        submission_uid,
        event_id::text AS instance_key,
        quantity_raw_text AS value_text,
        quantity_raw AS value_number,
        NULL::text AS value_ref_uid,
        quantity_source_value_count AS source_value_count
    FROM supply_work.supply_routine_stock_movement_observed_detail
    WHERE row_role = 'detail'
    UNION ALL
    SELECT
        movement_type,
        'consumed_quantity'::text AS field_role,
        submission_uid,
        event_id::text AS instance_key,
        consumed_quantity_raw_text AS value_text,
        consumed_quantity_raw AS value_number,
        NULL::text AS value_ref_uid,
        consumed_quantity_source_value_count AS source_value_count
    FROM supply_work.supply_routine_stock_movement_observed_detail
    WHERE row_role = 'detail'
      AND consumed_quantity_tall_id IS NOT NULL
)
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
FROM field_rows
GROUP BY movement_type, field_role
ORDER BY movement_type, field_role;

WITH checks AS (
    SELECT 'observed_detail_rows' AS check_name, count(*) AS issue_count
    FROM supply_work.supply_routine_stock_movement_observed_detail
    UNION ALL
    SELECT 'duplicate_event_id', count(*)
    FROM (
        SELECT event_id
        FROM supply_work.supply_routine_stock_movement_observed_detail
        GROUP BY event_id
        HAVING count(*) > 1
    ) d
    UNION ALL
    SELECT 'duplicate_source_row_id', count(*)
    FROM (
        SELECT source_row_id
        FROM supply_work.supply_routine_stock_movement_observed_detail
        GROUP BY source_row_id
        HAVING count(*) > 1
    ) d
    UNION ALL
    SELECT 'observed_contract_forbidden_reference_columns', count(*)
    FROM information_schema.columns
    WHERE table_schema = 'supply_work'
      AND table_name = 'supply_routine_stock_movement_observed_detail'
      AND column_name IN (
          'assignment_scope_key',
          'actor_team_uid',
          'actor_team_code',
          'actor_team_name',
          'actor_team_disabled_flag',
          'stock_org_unit_uid',
          'stock_org_unit_code',
          'stock_org_unit_name',
          'stock_org_unit_level',
          'district_org_unit_uid',
          'district_org_unit_code',
          'district_org_unit_name',
          'governorate_org_unit_uid',
          'governorate_org_unit_code',
          'governorate_org_unit_name',
          'roster_assignment_deleted',
          'roster_assignment_active_flag',
          'roster_match_flag'
      )
    UNION ALL
    SELECT 'root_rows_without_business_date_tall', count(*)
    FROM supply_work.supply_routine_stock_movement_observed_detail
    WHERE row_role = 'root'
      AND business_date_tall_id IS NULL
    UNION ALL
    SELECT 'detail_rows_without_commodity_tall', count(*)
    FROM supply_work.supply_routine_stock_movement_observed_detail
    WHERE row_role = 'detail'
      AND commodity_tall_id IS NULL
    UNION ALL
    SELECT 'detail_rows_without_quantity_tall', count(*)
    FROM supply_work.supply_routine_stock_movement_observed_detail
    WHERE row_role = 'detail'
      AND quantity_tall_id IS NULL
    UNION ALL
    SELECT 'detail_rows_missing_canonical_value', count(*)
    FROM supply_work.supply_routine_stock_movement_observed_detail
    WHERE detail_payload_quality_flag = 'MISSING_CANONICAL_VALUE'
    UNION ALL
    SELECT 'quantity_metric_ineligible_detail_rows', count(*)
    FROM supply_work.supply_routine_stock_movement_observed_detail
    WHERE row_role = 'detail'
      AND NOT quantity_metric_eligible_flag
    UNION ALL
    SELECT 'rows_without_business_date', count(*)
    FROM supply_work.supply_routine_stock_movement_observed_detail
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
FROM supply_work.supply_routine_stock_movement_observed_detail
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
    commodity_raw_code AS source_category_value,
    commodity_value_ref_type AS source_category_ref_type,
    commodity_option_code AS source_category_option_code,
    count(*) AS detail_rows,
    sum(quantity_raw) AS quantity_raw_sum,
    sum(consumed_quantity_raw) AS consumed_quantity_sum
FROM supply_work.supply_routine_stock_movement_observed_detail
WHERE row_role = 'detail'
  AND quantity_metric_eligible_flag
GROUP BY
    movement_type,
    commodity_raw_code,
    commodity_value_ref_type,
    commodity_option_code
ORDER BY movement_type, source_category_value;
