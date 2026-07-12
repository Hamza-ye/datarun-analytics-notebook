-- RTN-001 read-only comparison of current routine source pairs with the
-- materialized routine pipeline. This checks freshness and scope only; it does
-- not validate stock semantics.

\pset null 'NULL'
\pset pager off
\timing on

BEGIN TRANSACTION READ ONLY;

\echo 'RTN001P-01 current observed-detail materialization standing'
SELECT
    movement_type,
    row_role,
    count(*) AS rows,
    count(DISTINCT submission_uid) AS submissions,
    count(DISTINCT assigned_assignment_uid) AS assignments,
    min(submission_created_date) AS min_submission_created,
    max(submission_created_date) AS max_submission_created,
    max(submission_last_modified_date) AS max_submission_modified,
    min(observed_detail_build_timestamp) AS min_build_timestamp,
    max(observed_detail_build_timestamp) AS max_build_timestamp
FROM supply_work.supply_routine_stock_movement_observed_detail
GROUP BY movement_type, row_role
ORDER BY movement_type, row_role;

\echo 'RTN001P-02 nondeleted source-event versus observed-detail parity'
WITH expected AS (
    SELECT
        e.event_id,
        e.activity_uid,
        e.template_uid,
        CASE e.activity_uid
            WHEN 'OKP7MWeEEZe' THEN 'receipt'
            WHEN 'c1bnCUk9Ywi' THEN 'stocktake'
        END AS movement_type,
        CASE WHEN e.parent_event_id IS NULL THEN 'root' ELSE 'detail' END
            AS row_role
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
      AND NOT COALESCE(ds.deleted, false)
      AND ds.deleted_at IS NULL
), actual AS (
    SELECT
        event_id,
        activity_uid,
        template_uid,
        movement_type,
        row_role
    FROM supply_work.supply_routine_stock_movement_observed_detail
)
SELECT
    COALESCE(e.movement_type, a.movement_type) AS movement_type,
    COALESCE(e.row_role, a.row_role) AS row_role,
    count(e.event_id) AS expected_source_events,
    count(a.event_id) AS observed_detail_events,
    count(*) FILTER (WHERE e.event_id IS NOT NULL AND a.event_id IS NULL)
        AS source_only_events,
    count(*) FILTER (WHERE e.event_id IS NULL AND a.event_id IS NOT NULL)
        AS observed_only_events
FROM expected e
FULL JOIN actual a ON a.event_id = e.event_id
GROUP BY
    COALESCE(e.movement_type, a.movement_type),
    COALESCE(e.row_role, a.row_role)
ORDER BY movement_type, row_role;

\echo 'RTN001P-03 source-only event timing if the materialization is stale'
WITH expected AS (
    SELECT
        e.event_id,
        e.activity_uid,
        e.template_uid,
        e.submission_uid,
        e.created_at,
        ds.created_date AS submission_created_date,
        ds.last_modified_date AS submission_last_modified_date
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
      AND NOT COALESCE(ds.deleted, false)
      AND ds.deleted_at IS NULL
), source_only AS (
    SELECT e.*
    FROM expected e
    LEFT JOIN supply_work.supply_routine_stock_movement_observed_detail a
        ON a.event_id = e.event_id
    WHERE a.event_id IS NULL
)
SELECT
    activity_uid,
    template_uid,
    count(*) AS source_only_events,
    count(DISTINCT submission_uid) AS source_only_submissions,
    min(created_at) AS min_event_created_at,
    max(created_at) AS max_event_created_at,
    min(submission_created_date) AS min_submission_created,
    max(submission_created_date) AS max_submission_created,
    max(submission_last_modified_date) AS max_submission_modified
FROM source_only
GROUP BY activity_uid, template_uid
ORDER BY activity_uid, template_uid;

\echo 'RTN001P-04 downstream routine materialization checkpoints'
SELECT
    'authority_projection' AS object_name,
    count(*) AS rows,
    min(projection_build_timestamp) AS min_build_timestamp,
    max(projection_build_timestamp) AS max_build_timestamp
FROM supply_work.supply_routine_stock_movement_authority_projection
UNION ALL
SELECT
    'product_quantity_projection',
    count(*),
    min(projection_build_timestamp),
    max(projection_build_timestamp)
FROM supply_work.supply_routine_stock_product_quantity_projection
UNION ALL
SELECT
    'stocktake_snapshot_selection',
    count(*),
    min(snapshot_selection_build_timestamp),
    max(snapshot_selection_build_timestamp)
FROM supply_work.supply_routine_stocktake_snapshot_selection
UNION ALL
SELECT
    'inventory_movement_handoff',
    count(*),
    min(inventory_movement_handoff_build_timestamp),
    max(inventory_movement_handoff_build_timestamp)
FROM supply_work.supply_routine_inventory_movement_handoff
UNION ALL
SELECT
    'inventory_period_inference',
    count(*),
    min(inventory_period_inference_build_timestamp),
    max(inventory_period_inference_build_timestamp)
FROM supply_work.supply_routine_inventory_period_inference
ORDER BY object_name;

\echo 'RTN001P-05 authority versus product projection key parity by build watermark'
WITH authority_row AS (
    SELECT event_id, movement_type
    FROM supply_work.supply_routine_stock_movement_authority_projection
), product_row AS (
    SELECT event_id, movement_type
    FROM supply_work.supply_routine_stock_product_quantity_projection
)
SELECT
    COALESCE(a.movement_type, p.movement_type) AS movement_type,
    count(a.event_id) AS authority_rows,
    count(p.event_id) AS product_rows,
    count(*) FILTER (
        WHERE a.event_id IS NOT NULL AND p.event_id IS NULL
    ) AS authority_only_rows,
    count(*) FILTER (
        WHERE a.event_id IS NULL AND p.event_id IS NOT NULL
    ) AS product_only_rows
FROM authority_row a
FULL JOIN product_row p USING (event_id)
GROUP BY COALESCE(a.movement_type, p.movement_type)
ORDER BY movement_type;

ROLLBACK;
