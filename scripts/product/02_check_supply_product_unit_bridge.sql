-- Check the accepted supply product/unit bridge.
--
-- This check intentionally covers only the current RDT contract. It fails if
-- the bridge widens, loses an accepted row, stops matching observed RDT rows,
-- or if explicit UOM values appear in the routine source path and require a
-- new product-boundary profile.

\pset null 'NULL'

\echo 'SECTION 1: bridge rows'
SELECT
    source_system,
    source_category_value,
    accepted_value_role,
    product_key,
    product_family,
    submitted_unit_key,
    base_unit_key,
    base_unit_multiplier,
    rule_status
FROM product_work.supply_product_unit_bridge
ORDER BY source_category_value, accepted_value_role;

\echo 'SECTION 2: observed RDT join summary'
WITH observed_rdt AS (
    SELECT
        f.*,
        CASE
            WHEN f.movement_type = 'receipt' THEN 'receipt_quantity'
            WHEN f.movement_type = 'stocktake' THEN 'stocktake_balance'
            ELSE 'unsupported_value_role'
        END AS observed_value_role
    FROM supply_work.supply_routine_stock_event_fact_canonical f
    WHERE f.row_role = 'detail'
      AND f.commodity_raw_code IN (
          'MRDT25',
          'mrdt_cassette',
          'DRDT10',
          'drdt_cassette'
      )
),
joined_rdt AS (
    SELECT
        o.*,
        b.product_key,
        b.submitted_unit_key,
        b.base_unit_key,
        b.base_unit_multiplier,
        b.rule_status,
        CASE
            WHEN b.source_category_value IS NULL THEN NULL
            ELSE o.quantity_raw * b.base_unit_multiplier
        END AS bridge_base_quantity
    FROM observed_rdt o
    LEFT JOIN product_work.supply_product_unit_bridge b
        ON b.source_system = o.source_system
       AND b.source_category_value = o.commodity_raw_code
       AND b.accepted_value_role = o.observed_value_role
)
SELECT
    movement_type,
    commodity_raw_code,
    observed_value_role,
    product_key,
    submitted_unit_key,
    base_unit_key,
    base_unit_multiplier,
    rule_status,
    count(*) AS row_count,
    count(DISTINCT submission_uid) AS submission_count,
    sum(quantity_raw) AS source_quantity_sum,
    sum(bridge_base_quantity) AS bridge_base_quantity_sum,
    sum(quantity_convention_units) AS old_mvp_convention_quantity_sum
FROM joined_rdt
GROUP BY
    movement_type,
    commodity_raw_code,
    observed_value_role,
    product_key,
    submitted_unit_key,
    base_unit_key,
    base_unit_multiplier,
    rule_status
ORDER BY movement_type, product_key, commodity_raw_code;

DROP TABLE IF EXISTS product_unit_bridge_check_failures;
CREATE TEMP TABLE product_unit_bridge_check_failures (
    severity text NOT NULL,
    check_name text NOT NULL,
    issue_count bigint NOT NULL,
    details text NOT NULL
);

WITH bridge_count AS (
    SELECT count(*) AS row_count
    FROM product_work.supply_product_unit_bridge
)
INSERT INTO product_unit_bridge_check_failures (
    severity,
    check_name,
    issue_count,
    details
)
SELECT
    'error',
    'bridge_row_count_not_four',
    row_count,
    'Current contract accepts exactly four RDT rows.'
FROM bridge_count
WHERE row_count <> 4;

WITH duplicate_grain AS (
    SELECT
        count(*) AS issue_count
    FROM (
        SELECT
            source_system,
            source_category_value,
            accepted_value_role
        FROM product_work.supply_product_unit_bridge
        GROUP BY source_system, source_category_value, accepted_value_role
        HAVING count(*) > 1
    ) d
)
INSERT INTO product_unit_bridge_check_failures (
    severity,
    check_name,
    issue_count,
    details
)
SELECT
    'error',
    'duplicate_bridge_grain',
    issue_count,
    'Bridge grain is source_system + source_category_value + accepted_value_role.'
FROM duplicate_grain
WHERE issue_count > 0;

WITH expected_rows AS (
    SELECT *
    FROM (
        VALUES
            (
                'datarun_public',
                'MRDT25',
                'receipt_quantity',
                'mrdt',
                'mRDT',
                'pack_25_cassettes',
                'cassette',
                25::numeric
            ),
            (
                'datarun_public',
                'mrdt_cassette',
                'stocktake_balance',
                'mrdt',
                'mRDT',
                'cassette',
                'cassette',
                1::numeric
            ),
            (
                'datarun_public',
                'DRDT10',
                'receipt_quantity',
                'drdt',
                'dRDT',
                'pack_10_cassettes',
                'cassette',
                10::numeric
            ),
            (
                'datarun_public',
                'drdt_cassette',
                'stocktake_balance',
                'drdt',
                'dRDT',
                'cassette',
                'cassette',
                1::numeric
            )
    ) AS v(
        source_system,
        source_category_value,
        accepted_value_role,
        product_key,
        product_family,
        submitted_unit_key,
        base_unit_key,
        base_unit_multiplier
    )
),
missing_or_changed AS (
    SELECT count(*) AS issue_count
    FROM expected_rows e
    LEFT JOIN product_work.supply_product_unit_bridge b
        ON b.source_system = e.source_system
       AND b.source_category_value = e.source_category_value
       AND b.accepted_value_role = e.accepted_value_role
       AND b.product_key = e.product_key
       AND b.product_family = e.product_family
       AND b.submitted_unit_key = e.submitted_unit_key
       AND b.base_unit_key = e.base_unit_key
       AND b.base_unit_multiplier = e.base_unit_multiplier
       AND b.rule_status = 'accepted'
    WHERE b.source_category_value IS NULL
)
INSERT INTO product_unit_bridge_check_failures (
    severity,
    check_name,
    issue_count,
    details
)
SELECT
    'error',
    'missing_or_changed_contract_row',
    issue_count,
    'One or more accepted RDT contract rows is missing or changed.'
FROM missing_or_changed
WHERE issue_count > 0;

WITH invalid_bridge_rows AS (
    SELECT count(*) AS issue_count
    FROM product_work.supply_product_unit_bridge
    WHERE rule_status <> 'accepted'
       OR base_unit_multiplier <= 0
       OR source_system <> 'datarun_public'
)
INSERT INTO product_unit_bridge_check_failures (
    severity,
    check_name,
    issue_count,
    details
)
SELECT
    'error',
    'invalid_bridge_row_values',
    issue_count,
    'Current bridge rows must be accepted datarun_public rows with positive multipliers.'
FROM invalid_bridge_rows
WHERE issue_count > 0;

WITH observed_rdt AS (
    SELECT
        f.*,
        CASE
            WHEN f.movement_type = 'receipt' THEN 'receipt_quantity'
            WHEN f.movement_type = 'stocktake' THEN 'stocktake_balance'
            ELSE 'unsupported_value_role'
        END AS observed_value_role
    FROM supply_work.supply_routine_stock_event_fact_canonical f
    WHERE f.row_role = 'detail'
      AND f.commodity_raw_code IN (
          'MRDT25',
          'mrdt_cassette',
          'DRDT10',
          'drdt_cassette'
      )
),
joined_rdt AS (
    SELECT
        o.*,
        b.source_category_value AS bridge_source_category_value,
        b.base_unit_multiplier,
        CASE
            WHEN b.source_category_value IS NULL THEN NULL
            ELSE o.quantity_raw * b.base_unit_multiplier
        END AS bridge_base_quantity
    FROM observed_rdt o
    LEFT JOIN product_work.supply_product_unit_bridge b
        ON b.source_system = o.source_system
       AND b.source_category_value = o.commodity_raw_code
       AND b.accepted_value_role = o.observed_value_role
),
observed_failures AS (
    SELECT
        count(*) FILTER (
            WHERE bridge_source_category_value IS NULL
        ) AS unjoined_rows,
        count(*) FILTER (
            WHERE bridge_base_quantity IS DISTINCT FROM quantity_convention_units
        ) AS base_quantity_mismatch_rows,
        count(*) FILTER (
            WHERE quantity_quality_flag <> 'OK'
        ) AS non_ok_quantity_rows,
        count(*) FILTER (
            WHERE commodity_quality_flag <> 'OK'
        ) AS non_ok_commodity_rows
    FROM joined_rdt
)
INSERT INTO product_unit_bridge_check_failures (
    severity,
    check_name,
    issue_count,
    details
)
SELECT
    'error',
    'observed_rdt_unjoined_rows',
    unjoined_rows,
    'Observed RDT rows must join the accepted bridge by source category and value role.'
FROM observed_failures
WHERE unjoined_rows > 0
UNION ALL
SELECT
    'error',
    'observed_rdt_base_quantity_mismatch_rows',
    base_quantity_mismatch_rows,
    'Bridge base quantity must match the previous MVP convention output for accepted RDT rows.'
FROM observed_failures
WHERE base_quantity_mismatch_rows > 0
UNION ALL
SELECT
    'error',
    'observed_rdt_non_ok_quantity_rows',
    non_ok_quantity_rows,
    'Accepted RDT rows should not include non-OK quantity rows.'
FROM observed_failures
WHERE non_ok_quantity_rows > 0
UNION ALL
SELECT
    'error',
    'observed_rdt_non_ok_commodity_rows',
    non_ok_commodity_rows,
    'Accepted RDT rows should not include non-OK commodity rows.'
FROM observed_failures
WHERE non_ok_commodity_rows > 0;

WITH template_scope AS (
    SELECT *
    FROM (
        VALUES
            ('receipt', 'OKP7MWeEEZe', 'z0xxGWenaov'),
            ('stocktake', 'c1bnCUk9Ywi', 'eKCIxhng48k')
    ) AS v(movement_type, activity_uid, template_uid)
),
uom_values AS (
    SELECT count(tc.tall_id) AS observed_uom_value_rows
    FROM template_scope ts
    JOIN public.canonical_element ce
        ON ce.template_uid = ts.template_uid
       AND ce.safe_name = 'wh_uom'
    JOIN public.tall_canonical tc
        ON tc.canonical_element_id = ce.id
       AND tc.activity_uid = ts.activity_uid
       AND tc.template_uid = ts.template_uid
)
INSERT INTO product_unit_bridge_check_failures (
    severity,
    check_name,
    issue_count,
    details
)
SELECT
    'error',
    'explicit_uom_values_require_reprofile',
    observed_uom_value_rows,
    'Routine RDT contract currently relies on category/value-role units, not submitted UOM values.'
FROM uom_values
WHERE observed_uom_value_rows > 0;

\echo 'SECTION 3: check failures'
SELECT
    severity,
    check_name,
    issue_count,
    details
FROM product_unit_bridge_check_failures
ORDER BY severity, check_name;

DO $$
BEGIN
    IF EXISTS (
        SELECT 1
        FROM product_unit_bridge_check_failures
        WHERE severity = 'error'
    ) THEN
        RAISE EXCEPTION 'Supply product/unit bridge check failed';
    END IF;
END $$;
