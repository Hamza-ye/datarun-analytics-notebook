-- Check the AMDD campaign team movement product/quantity projection.

\pset null 'NULL'

\echo '1) Grain and movement counts'
SELECT
    movement_type,
    count(*) AS rows,
    count(DISTINCT product_quantity_projection_key) AS distinct_keys,
    count(DISTINCT submission_uid) AS submissions,
    count(DISTINCT assignment_uid) AS assignments,
    count(DISTINCT selected_team_uid) AS selected_teams,
    count(DISTINCT store_org_unit_uid) AS store_org_units,
    count(DISTINCT product_key) AS products
FROM supply_work.supply_campaign_team_movement_product_quantity_projection
GROUP BY movement_type
ORDER BY movement_type;

\echo '2) Product quantity status by movement'
SELECT
    movement_type,
    product_quantity_status,
    product_quantity_status_reason,
    authority_status,
    count(*) AS rows,
    count(DISTINCT selected_team_uid) AS selected_teams,
    count(DISTINCT store_org_unit_uid) AS store_org_units,
    count(DISTINCT product_key) AS products,
    sum(base_unit_quantity) AS base_unit_quantity
FROM supply_work.supply_campaign_team_movement_product_quantity_projection
GROUP BY
    movement_type,
    product_quantity_status,
    product_quantity_status_reason,
    authority_status
ORDER BY movement_type, product_quantity_status, authority_status;

\echo '3) Product quantities'
SELECT
    movement_type,
    product_family,
    product_key,
    base_unit_key,
    product_quantity_status,
    count(*) AS rows,
    count(DISTINCT submission_uid) AS submissions,
    sum(quantity_raw) AS source_quantity,
    sum(base_unit_quantity) AS base_unit_quantity
FROM supply_work.supply_campaign_team_movement_product_quantity_projection
GROUP BY
    movement_type,
    product_family,
    product_key,
    base_unit_key,
    product_quantity_status
ORDER BY movement_type, product_family, product_key;

\echo '4) Check failures'
DROP TABLE IF EXISTS supply_campaign_team_move_product_qty_check_failures;
CREATE TEMP TABLE supply_campaign_team_move_product_qty_check_failures (
    severity text NOT NULL,
    check_name text NOT NULL,
    issue_count bigint NOT NULL,
    details text NOT NULL
);

WITH grain AS (
    SELECT
        count(*) AS rows,
        count(DISTINCT product_quantity_projection_key) AS distinct_keys
    FROM supply_work.supply_campaign_team_movement_product_quantity_projection
)
INSERT INTO supply_campaign_team_move_product_qty_check_failures
SELECT
    'error',
    'duplicate_projection_key',
    rows - distinct_keys,
    'Projection grain must be one row per observed AMDD campaign movement detail row.'
FROM grain
WHERE rows <> distinct_keys;

WITH template_scope AS (
    SELECT *
    FROM (
        VALUES
            ('JD0PHjVL1r5', 'KyX2QVNHAy5'),
            ('JD0PHjVL1r5', 'PBPpagrcHRm')
    ) AS v(activity_uid, template_uid)
),
field_role AS (
    SELECT
        ts.activity_uid,
        ts.template_uid,
        ce.id AS canonical_element_id
    FROM template_scope ts
    JOIN public.canonical_element ce
        ON ce.template_uid = ts.template_uid
    WHERE ce.safe_name IN ('wh_category', 'wh_quantity')
),
observed_rows AS (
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
projection_rows AS (
    SELECT count(*) AS rows
    FROM supply_work.supply_campaign_team_movement_product_quantity_projection
)
INSERT INTO supply_campaign_team_move_product_qty_check_failures
SELECT
    'error',
    'projection_row_count_mismatch',
    p.rows,
    'Projection row count must match active observed AMDD detail rows with category or quantity values.'
FROM observed_rows o
CROSS JOIN projection_rows p
WHERE o.rows <> p.rows;

WITH missing_authority AS (
    SELECT count(*) AS rows
    FROM supply_work.supply_campaign_team_movement_product_quantity_projection
    WHERE authority_projection_key IS NULL
)
INSERT INTO supply_campaign_team_move_product_qty_check_failures
SELECT
    'error',
    'missing_authority_projection_key',
    rows,
    'Every projected AMDD detail row should join the campaign movement authority projection.'
FROM missing_authority
WHERE rows > 0;

WITH invalid_status AS (
    SELECT count(*) AS rows
    FROM supply_work.supply_campaign_team_movement_product_quantity_projection
    WHERE product_quantity_status NOT IN (
        'valid',
        'valid_with_warning',
        'unmapped_source_category',
        'unexpected_source_quantity_context',
        'unusable_quantity'
    )
)
INSERT INTO supply_campaign_team_move_product_qty_check_failures
SELECT
    'error',
    'invalid_product_quantity_status',
    rows,
    'Projection status must use the product contract status vocabulary.'
FROM invalid_status
WHERE rows > 0;

WITH unresolved_product AS (
    SELECT count(*) AS rows
    FROM supply_work.supply_campaign_team_movement_product_quantity_projection
    WHERE product_quantity_status NOT IN ('valid', 'valid_with_warning')
)
INSERT INTO supply_campaign_team_move_product_qty_check_failures
SELECT
    'error',
    'unresolved_product_quantity_rows',
    rows,
    'Current AMDD campaign product rows should all resolve through the product bridge.'
FROM unresolved_product
WHERE rows > 0;

WITH missing_product_values AS (
    SELECT count(*) AS rows
    FROM supply_work.supply_campaign_team_movement_product_quantity_projection
    WHERE product_quantity_status IN ('valid', 'valid_with_warning')
      AND (
          product_key IS NULL
          OR product_family IS NULL
          OR base_unit_key IS NULL
          OR base_unit_multiplier IS NULL
      )
)
INSERT INTO supply_campaign_team_move_product_qty_check_failures
SELECT
    'error',
    'valid_rows_missing_product_values',
    rows,
    'Valid product rows must carry product and unit bridge values.'
FROM missing_product_values
WHERE rows > 0;

WITH base_quantity_mismatch AS (
    SELECT count(*) AS rows
    FROM supply_work.supply_campaign_team_movement_product_quantity_projection p
    WHERE p.product_quantity_status IN ('valid', 'valid_with_warning')
      AND p.base_unit_quantity IS DISTINCT FROM (
          p.quantity_raw * p.base_unit_multiplier
      )
)
INSERT INTO supply_campaign_team_move_product_qty_check_failures
SELECT
    'error',
    'base_quantity_formula_mismatch',
    rows,
    'Base-unit quantity must equal source quantity multiplied by bridge multiplier.'
FROM base_quantity_mismatch
WHERE rows > 0;

WITH ambiguous_source_values AS (
    SELECT count(*) AS rows
    FROM supply_work.supply_campaign_team_movement_product_quantity_projection
    WHERE COALESCE(source_category_value_count, 0) > 1
       OR COALESCE(quantity_source_value_count, 0) > 1
)
INSERT INTO supply_campaign_team_move_product_qty_check_failures
SELECT
    'error',
    'ambiguous_source_values',
    rows,
    'Current AMDD movement detail rows should have at most one category and one quantity source value.'
FROM ambiguous_source_values
WHERE rows > 0;

WITH explicit_uom AS (
    SELECT count(*) AS rows
    FROM supply_work.supply_campaign_team_movement_product_quantity_projection
    WHERE explicit_uom_observed_flag
)
INSERT INTO supply_campaign_team_move_product_qty_check_failures
SELECT
    'error',
    'explicit_uom_observed',
    rows,
    'Current AMDD product bridge assumes no observed explicit UOM values.'
FROM explicit_uom
WHERE rows > 0;

WITH gate_rows AS (
    SELECT count(*) AS rows
    FROM supply_work.supply_campaign_team_movement_product_quantity_projection
    WHERE decision_gate_id IS NOT NULL
)
INSERT INTO supply_campaign_team_move_product_qty_check_failures
SELECT
    'error',
    'unexpected_product_decision_gate_rows',
    rows,
    'Current supply product bridge has no open product/unit gates.'
FROM gate_rows
WHERE rows > 0;

SELECT
    severity,
    check_name,
    issue_count,
    details
FROM supply_campaign_team_move_product_qty_check_failures
ORDER BY severity, check_name;

DO $$
BEGIN
    IF EXISTS (
        SELECT 1
        FROM supply_campaign_team_move_product_qty_check_failures
        WHERE severity = 'error'
    ) THEN
        RAISE EXCEPTION 'Supply campaign team movement product quantity projection check failed';
    END IF;
END $$;
