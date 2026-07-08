-- Check the AMDD HF-holder observed detail candidate.
--
-- This verifies source row conservation, grain uniqueness, source-quality
-- visibility, and layer boundaries. It does not validate product/base-unit
-- meaning, movement signs, holder authority, closeout, or routine
-- reconciliation.

\pset null 'NULL'

DROP TABLE IF EXISTS supply_amdd_hf_holder_observed_detail_check_failures;
CREATE TEMP TABLE supply_amdd_hf_holder_observed_detail_check_failures (
    check_name text NOT NULL,
    issue_count bigint NOT NULL,
    detail text NOT NULL
);

\echo '1) Output summary by lane'
SELECT
    amdd_holder_lane,
    stock_effect_candidate,
    source_quantity_context,
    observed_detail_status,
    count(*) AS rows,
    count(DISTINCT submission_uid) AS submissions,
    count(DISTINCT observed_org_unit_uid) AS observed_org_units,
    count(DISTINCT source_category_value) AS source_categories,
    sum(quantity_raw_number) AS source_quantity_sum,
    count(*) FILTER (WHERE explicit_uom_observed_flag) AS explicit_uom_rows,
    count(*) FILTER (WHERE stocktake_context_value IS NOT NULL)
        AS rows_with_stocktake_context
FROM supply_work.supply_amdd_hf_holder_observed_detail
GROUP BY
    amdd_holder_lane,
    stock_effect_candidate,
    source_quantity_context,
    observed_detail_status
ORDER BY
    amdd_holder_lane,
    observed_detail_status;

\echo '2) Expected source rows from active platform projections'
WITH template_scope AS (
    SELECT *
    FROM (
        VALUES
            ('hf_holder_receipt', 'JD0PHjVL1r5', 'z0xxGWenaov'),
            ('hf_holder_stocktake', 'JD0PHjVL1r5', 'QBVcGxiko2q')
    ) AS v(amdd_holder_lane, activity_uid, template_uid)
),
field_role AS (
    SELECT
        ts.amdd_holder_lane,
        ts.activity_uid,
        ts.template_uid,
        ce.id AS canonical_element_id,
        CASE
            WHEN ce.safe_name = 'wh_category' THEN 'category'
            WHEN ce.safe_name = 'wh_quantity' THEN 'quantity'
        END AS field_role
    FROM template_scope ts
    JOIN public.canonical_element ce
        ON ce.template_uid = ts.template_uid
    WHERE ce.safe_name IN ('wh_category', 'wh_quantity')
),
active_detail AS (
    SELECT
        ts.amdd_holder_lane,
        ds.uid AS submission_uid,
        e.event_id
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
    WHERE COALESCE(ds.deleted, false) = false
      AND ds.deleted_at IS NULL
),
expected AS (
    SELECT
        ad.amdd_holder_lane,
        ad.submission_uid,
        ad.event_id,
        count(*) FILTER (WHERE fr.field_role = 'category') AS category_rows,
        count(*) FILTER (WHERE fr.field_role = 'quantity') AS quantity_rows
    FROM active_detail ad
    JOIN field_role fr
        ON fr.amdd_holder_lane = ad.amdd_holder_lane
    JOIN public.tall_canonical tc
        ON tc.submission_uid = ad.submission_uid
       AND tc.activity_uid = fr.activity_uid
       AND tc.template_uid = fr.template_uid
       AND tc.instance_key = ad.event_id
       AND tc.canonical_element_id = fr.canonical_element_id
    GROUP BY
        ad.amdd_holder_lane,
        ad.submission_uid,
        ad.event_id
)
SELECT
    amdd_holder_lane,
    count(*) AS expected_detail_rows,
    count(*) FILTER (WHERE category_rows > 0) AS expected_rows_with_category,
    count(*) FILTER (WHERE quantity_rows > 0) AS expected_rows_with_quantity,
    count(*) FILTER (WHERE category_rows > 0 AND quantity_rows > 0)
        AS expected_paired_rows
FROM expected
GROUP BY amdd_holder_lane
ORDER BY amdd_holder_lane;

INSERT INTO supply_amdd_hf_holder_observed_detail_check_failures
WITH actual AS (
    SELECT amdd_holder_lane, count(*) AS rows
    FROM supply_work.supply_amdd_hf_holder_observed_detail
    GROUP BY amdd_holder_lane
),
template_scope AS (
    SELECT *
    FROM (
        VALUES
            ('hf_holder_receipt', 'JD0PHjVL1r5', 'z0xxGWenaov'),
            ('hf_holder_stocktake', 'JD0PHjVL1r5', 'QBVcGxiko2q')
    ) AS v(amdd_holder_lane, activity_uid, template_uid)
),
field_role AS (
    SELECT
        ts.amdd_holder_lane,
        ts.activity_uid,
        ts.template_uid,
        ce.id AS canonical_element_id
    FROM template_scope ts
    JOIN public.canonical_element ce
        ON ce.template_uid = ts.template_uid
    WHERE ce.safe_name IN ('wh_category', 'wh_quantity')
),
expected AS (
    SELECT
        ts.amdd_holder_lane,
        count(DISTINCT e.event_id) AS rows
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
    JOIN field_role fr
        ON fr.amdd_holder_lane = ts.amdd_holder_lane
    JOIN public.tall_canonical tc
        ON tc.submission_uid = ds.uid
       AND tc.activity_uid = ts.activity_uid
       AND tc.template_uid = ts.template_uid
       AND tc.instance_key = e.event_id
       AND tc.canonical_element_id = fr.canonical_element_id
    WHERE COALESCE(ds.deleted, false) = false
      AND ds.deleted_at IS NULL
    GROUP BY ts.amdd_holder_lane
),
mismatch AS (
    SELECT
        COALESCE(e.amdd_holder_lane, a.amdd_holder_lane) AS lane,
        COALESCE(e.rows, 0) AS expected_rows,
        COALESCE(a.rows, 0) AS actual_rows
    FROM expected e
    FULL JOIN actual a
        ON a.amdd_holder_lane = e.amdd_holder_lane
    WHERE COALESCE(e.rows, 0) <> COALESCE(a.rows, 0)
)
SELECT
    'row_count_matches_active_source_detail',
    count(*),
    'Observed detail rows must match active source detail events with category or quantity values.'
FROM mismatch;

INSERT INTO supply_amdd_hf_holder_observed_detail_check_failures
SELECT
    'unique_observed_detail_key',
    count(*),
    'Observed detail keys must be unique.'
FROM (
    SELECT amdd_hf_holder_observed_detail_key
    FROM supply_work.supply_amdd_hf_holder_observed_detail
    GROUP BY amdd_hf_holder_observed_detail_key
    HAVING count(*) > 1
) d;

INSERT INTO supply_amdd_hf_holder_observed_detail_check_failures
SELECT
    'unique_source_event_grain',
    count(*),
    'Observed detail grain must be one row per source event.'
FROM (
    SELECT event_id
    FROM supply_work.supply_amdd_hf_holder_observed_detail
    GROUP BY event_id
    HAVING count(*) > 1
) d;

INSERT INTO supply_amdd_hf_holder_observed_detail_check_failures
SELECT
    'required_source_values_present',
    count(*),
    'Observed detail rows must carry category and parsed quantity source values.'
FROM supply_work.supply_amdd_hf_holder_observed_detail
WHERE source_category_value IS NULL
   OR quantity_raw_number IS NULL
   OR category_quality_flag <> 'category_present'
   OR quantity_quality_flag <> 'quantity_parsed';

INSERT INTO supply_amdd_hf_holder_observed_detail_check_failures
SELECT
    'expected_lanes_only',
    count(*),
    'Observed detail must include only direct AMDD HF-holder receipt and stocktake lanes.'
FROM supply_work.supply_amdd_hf_holder_observed_detail
WHERE amdd_holder_lane NOT IN (
    'hf_holder_receipt',
    'hf_holder_stocktake'
);

INSERT INTO supply_amdd_hf_holder_observed_detail_check_failures
SELECT
    'no_product_or_inventory_columns',
    count(*),
    'Observed detail must not own product/base-unit, holder role, movement sign, closeout, or routine reconciliation columns.'
FROM information_schema.columns
WHERE table_schema = 'supply_work'
  AND table_name = 'supply_amdd_hf_holder_observed_detail'
  AND column_name IN (
      'product_key',
      'product_family',
      'base_unit_key',
      'base_unit_quantity',
      'movement_sign',
      'holder_role',
      'chain_point_role',
      'routine_negative_inference_flag',
      'closeout_status'
  );

\echo '3) Source quality status'
SELECT
    amdd_holder_lane,
    category_quality_flag,
    quantity_quality_flag,
    observed_detail_status,
    count(*) AS rows
FROM supply_work.supply_amdd_hf_holder_observed_detail
GROUP BY
    amdd_holder_lane,
    category_quality_flag,
    quantity_quality_flag,
    observed_detail_status
ORDER BY
    amdd_holder_lane,
    observed_detail_status;

\echo '4) UOM and stocktake context visibility'
SELECT
    amdd_holder_lane,
    count(*) AS rows,
    count(*) FILTER (WHERE explicit_uom_observed_flag) AS explicit_uom_rows,
    count(*) FILTER (WHERE stocktake_context_value IS NOT NULL)
        AS rows_with_stocktake_context,
    count(DISTINCT uom_value_text) FILTER (WHERE explicit_uom_observed_flag)
        AS distinct_uom_values
FROM supply_work.supply_amdd_hf_holder_observed_detail
GROUP BY amdd_holder_lane
ORDER BY amdd_holder_lane;

\echo '5) Check failures'
SELECT *
FROM supply_amdd_hf_holder_observed_detail_check_failures
WHERE issue_count > 0
ORDER BY check_name;

DO $$
BEGIN
    IF EXISTS (
        SELECT 1
        FROM supply_amdd_hf_holder_observed_detail_check_failures
        WHERE issue_count > 0
    ) THEN
        RAISE EXCEPTION 'AMDD HF-holder observed detail check failed';
    END IF;
END $$;
