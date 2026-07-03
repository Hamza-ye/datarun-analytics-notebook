-- Profile shared supply product/category and unit conventions.
--
-- This is read-only. It tests whether routine supply and AMDD campaign
-- category values can share one small product/unit bridge.
--
-- It does not create a product master, ledger, balance, mart, or durable
-- reference table. Activity/template rows are selected by UID where source
-- rows are read directly.

\pset null 'NULL'

DROP TABLE IF EXISTS supply_product_unit_candidate_convention;
CREATE TEMP TABLE supply_product_unit_candidate_convention (
    source_category_value text PRIMARY KEY,
    product_key text NOT NULL,
    product_family text NOT NULL,
    submitted_unit_label text NOT NULL,
    base_unit_label text NOT NULL,
    base_unit_multiplier numeric NOT NULL,
    convention_status text NOT NULL,
    notes text NOT NULL
);

INSERT INTO supply_product_unit_candidate_convention (
    source_category_value,
    product_key,
    product_family,
    submitted_unit_label,
    base_unit_label,
    base_unit_multiplier,
    convention_status,
    notes
)
VALUES
    (
        'MRDT25',
        'mrdt',
        'mRDT',
        'pack_25_cassettes',
        'cassette',
        25,
        'valid_declared_pack_to_base_unit',
        'Hamza: MRDT25 is a pack of 25 cassettes.'
    ),
    (
        'mrdt_cassette',
        'mrdt',
        'mRDT',
        'cassette',
        'cassette',
        1,
        'valid_declared_base_unit',
        'Routine stocktake lower-level unit convention.'
    ),
    (
        'DRDT10',
        'drdt',
        'dRDT',
        'pack_10_cassettes',
        'cassette',
        10,
        'valid_declared_pack_to_base_unit',
        'Hamza: DRDT10 is a dengue RDT pack of 10 cassettes.'
    ),
    (
        'drdt_cassette',
        'drdt',
        'dRDT',
        'cassette',
        'cassette',
        1,
        'valid_declared_base_unit',
        'Routine stocktake lower-level unit convention.'
    ),
    (
        'ACT20',
        'act20',
        'ACT',
        'current_convention_unit',
        'current_convention_unit',
        1,
        'valid_current_convention_unit',
        'Existing routine MVP convention maps ACT20 with act20_tape.'
    ),
    (
        'act20_tape',
        'act20',
        'ACT',
        'current_convention_unit',
        'current_convention_unit',
        1,
        'valid_current_convention_unit',
        'Existing routine MVP convention maps ACT20 with act20_tape.'
    ),
    (
        'ACT40',
        'act40',
        'ACT',
        'current_convention_unit',
        'current_convention_unit',
        1,
        'valid_current_convention_unit',
        'Existing routine MVP convention maps ACT40 with act40_tape.'
    ),
    (
        'act40_tape',
        'act40',
        'ACT',
        'current_convention_unit',
        'current_convention_unit',
        1,
        'valid_current_convention_unit',
        'Existing routine MVP convention maps ACT40 with act40_tape.'
    ),
    (
        'ACT60',
        'act60',
        'ACT',
        'current_convention_unit',
        'current_convention_unit',
        1,
        'valid_current_convention_unit',
        'Existing routine MVP convention maps ACT60 with act60_tape.'
    ),
    (
        'act60_tape',
        'act60',
        'ACT',
        'current_convention_unit',
        'current_convention_unit',
        1,
        'valid_current_convention_unit',
        'Existing routine MVP convention maps ACT60 with act60_tape.'
    ),
    (
        'ACT80',
        'act80',
        'ACT',
        'current_convention_unit',
        'current_convention_unit',
        1,
        'valid_current_convention_unit',
        'Existing routine MVP convention maps ACT80 with act80_tape.'
    ),
    (
        'act80_tape',
        'act80',
        'ACT',
        'current_convention_unit',
        'current_convention_unit',
        1,
        'valid_current_convention_unit',
        'Existing routine MVP convention maps ACT80 with act80_tape.'
    ),
    (
        'PMQ15MGTape10Tablets',
        'primaquine_15mg',
        'primaquine',
        'current_convention_unit',
        'current_convention_unit',
        1,
        'valid_with_warning_pmq_multiplier_pending_confirmation',
        'Hamza is about 80 percent sure PMQ15MGTape10Tablets and Primaquin_15_mg_tablet both use multiplier 1; confirm before PMQ-sensitive outputs drop the warning gate.'
    ),
    (
        'Primaquin_15_mg_tablet',
        'primaquine_15mg',
        'primaquine',
        'current_convention_unit',
        'current_convention_unit',
        1,
        'valid_with_warning_pmq_multiplier_pending_confirmation',
        'Hamza is about 80 percent sure PMQ15MGTape10Tablets and Primaquin_15_mg_tablet both use multiplier 1; confirm before PMQ-sensitive outputs drop the warning gate.'
    ),
    (
        'PMQTape10Tablets',
        'primaquine_7_5mg_candidate',
        'primaquine',
        'current_convention_unit',
        'current_convention_unit',
        1,
        'valid_with_warning_pmq_identity_pending_confirmation',
        'Hamza vaguely recalls PMQTape10Tablets and Primaquin_7.5_mg_tablet were handled as renamed/split; confirm identity and unit before PMQ-sensitive outputs drop the warning gate.'
    ),
    (
        'Primaquin_7.5_mg_tablet',
        'primaquine_7_5mg_candidate',
        'primaquine',
        'current_convention_unit',
        'current_convention_unit',
        1,
        'valid_with_warning_pmq_identity_pending_confirmation',
        'Hamza vaguely recalls PMQTape10Tablets and Primaquin_7.5_mg_tablet were handled as renamed/split; confirm identity and unit before PMQ-sensitive outputs drop the warning gate.'
    ),
    (
        'ARTINJ',
        'artesunate_injection',
        'artesunate_injection',
        'ampoule',
        'ampoule',
        1,
        'valid_declared_base_unit',
        'Hamza: ARTINJ equals Artesunate_60_mg_ampoule.'
    ),
    (
        'Artesunate_60_mg_ampoule',
        'artesunate_injection',
        'artesunate_injection',
        'ampoule',
        'ampoule',
        1,
        'valid_declared_base_unit',
        'Hamza: ARTINJ equals Artesunate_60_mg_ampoule.'
    );

DROP TABLE IF EXISTS supply_product_unit_observed_rows;
CREATE TEMP TABLE supply_product_unit_observed_rows AS
WITH campaign_template_scope AS (
    SELECT *
    FROM (
        VALUES
            ('amdd_campaign_team_receipt', 'JD0PHjVL1r5', 'KyX2QVNHAy5'),
            ('amdd_campaign_team_return', 'JD0PHjVL1r5', 'PBPpagrcHRm')
    ) AS v(source_slice, activity_uid, template_uid)
),
campaign_field_role AS (
    SELECT
        ts.source_slice,
        ts.activity_uid,
        ts.template_uid,
        ce.id AS canonical_element_id,
        CASE
            WHEN ce.safe_name = 'wh_category' THEN 'category'
            WHEN ce.safe_name = 'wh_quantity' THEN 'quantity'
            WHEN ce.safe_name = 'wh_uom' THEN 'uom'
        END AS field_role
    FROM campaign_template_scope ts
    JOIN public.canonical_element ce
        ON ce.template_uid = ts.template_uid
    WHERE ce.safe_name IN ('wh_category', 'wh_quantity', 'wh_uom')
),
campaign_active_event AS (
    SELECT
        ts.source_slice,
        ds.activity_uid,
        act.code AS activity_code,
        ds.template_uid,
        dt.code AS template_code,
        ds.uid AS submission_uid,
        ds.assignment_uid,
        ds.team_uid,
        ds.org_unit_uid,
        e.event_id,
        e.parent_event_id,
        CASE WHEN e.parent_event_id IS NULL THEN 'root' ELSE 'detail' END
            AS row_role
    FROM public.data_submission ds
    JOIN campaign_template_scope ts
        ON ts.activity_uid = ds.activity_uid
       AND ts.template_uid = ds.template_uid
    JOIN public.activity act
        ON act.uid = ds.activity_uid
    JOIN public.data_template dt
        ON dt.uid = ds.template_uid
    JOIN public.events e
        ON e.submission_uid = ds.uid
       AND e.activity_uid = ds.activity_uid
       AND e.template_uid = ds.template_uid
       AND e.deleted_at IS NULL
    WHERE COALESCE(ds.deleted, false) = false
      AND ds.deleted_at IS NULL
),
campaign_value AS (
    SELECT
        ae.source_slice,
        ae.submission_uid,
        ae.event_id,
        cfr.field_role,
        tc.value_text,
        tc.value_number,
        tc.value_ref_type,
        tc.value_ref_uid,
        ov.code AS option_code,
        ov.name AS option_name,
        row_number() OVER (
            PARTITION BY ae.submission_uid, ae.event_id, cfr.field_role
            ORDER BY tc.tall_id DESC
        ) AS value_rank,
        count(*) OVER (
            PARTITION BY ae.submission_uid, ae.event_id, cfr.field_role
        ) AS value_count
    FROM campaign_active_event ae
    JOIN campaign_field_role cfr
        ON cfr.activity_uid = ae.activity_uid
       AND cfr.template_uid = ae.template_uid
    JOIN public.tall_canonical tc
        ON tc.submission_uid = ae.submission_uid
       AND tc.activity_uid = ae.activity_uid
       AND tc.template_uid = ae.template_uid
       AND tc.instance_key = ae.event_id
       AND tc.canonical_element_id = cfr.canonical_element_id
    LEFT JOIN public.option_value ov
        ON tc.value_ref_type = 'Option'
       AND ov.uid = tc.value_ref_uid
),
campaign_pivot AS (
    SELECT
        ae.source_slice,
        ae.activity_uid,
        ae.activity_code,
        ae.template_uid,
        ae.template_code,
        ae.submission_uid,
        ae.assignment_uid,
        ae.team_uid,
        ae.org_unit_uid,
        ae.event_id::text AS source_row_id,
        ae.row_role,
        max(cv.value_text) FILTER (WHERE cv.field_role = 'category')
            AS category_value_text,
        max(cv.value_ref_type) FILTER (WHERE cv.field_role = 'category')
            AS category_value_ref_type,
        max(cv.value_ref_uid) FILTER (WHERE cv.field_role = 'category')
            AS category_value_ref_uid,
        max(cv.option_code) FILTER (WHERE cv.field_role = 'category')
            AS category_option_code,
        max(cv.option_name) FILTER (WHERE cv.field_role = 'category')
            AS category_option_name,
        max(cv.value_number) FILTER (WHERE cv.field_role = 'quantity')
            AS quantity_raw,
        max(cv.value_text) FILTER (WHERE cv.field_role = 'quantity')
            AS quantity_raw_text,
        max(cv.value_text) FILTER (WHERE cv.field_role = 'uom')
            AS uom_value_text,
        max(cv.value_ref_uid) FILTER (WHERE cv.field_role = 'uom')
            AS uom_value_ref_uid,
        max(cv.option_code) FILTER (WHERE cv.field_role = 'uom')
            AS uom_option_code,
        sum(cv.value_count) FILTER (WHERE cv.value_rank = 1)
            AS source_value_count_sum
    FROM campaign_active_event ae
    LEFT JOIN campaign_value cv
        ON cv.source_slice = ae.source_slice
       AND cv.submission_uid = ae.submission_uid
       AND cv.event_id = ae.event_id
       AND cv.value_rank = 1
    GROUP BY
        ae.source_slice,
        ae.activity_uid,
        ae.activity_code,
        ae.template_uid,
        ae.template_code,
        ae.submission_uid,
        ae.assignment_uid,
        ae.team_uid,
        ae.org_unit_uid,
        ae.event_id,
        ae.row_role
),
routine_observed AS (
    SELECT
        'routine_' || f.movement_type AS source_slice,
        f.activity_uid,
        NULL::text AS activity_code,
        f.template_uid,
        f.template_code,
        f.submission_uid,
        f.assigned_assignment_uid AS assignment_uid,
        f.assigned_team_uid AS team_uid,
        f.assigned_org_unit_uid AS org_unit_uid,
        f.source_row_id,
        f.row_role,
        f.commodity_raw_code AS category_value_text,
        f.commodity_value_ref_type AS category_value_ref_type,
        f.commodity_value_ref_uid AS category_value_ref_uid,
        f.commodity_option_code AS category_option_code,
        f.commodity_option_name AS category_option_name,
        f.quantity_raw,
        f.quantity_raw_text,
        NULL::text AS uom_value_text,
        NULL::text AS uom_value_ref_uid,
        NULL::text AS uom_option_code,
        f.commodity_source_value_count
          + f.quantity_source_value_count AS source_value_count_sum
    FROM supply_work.supply_routine_stock_event_fact_canonical f
    WHERE f.row_role = 'detail'
),
campaign_observed AS (
    SELECT *
    FROM campaign_pivot
    WHERE row_role = 'detail'
      AND (category_value_text IS NOT NULL OR quantity_raw IS NOT NULL)
)
SELECT *
FROM routine_observed
UNION ALL
SELECT *
FROM campaign_observed;

CREATE INDEX supply_product_unit_observed_source_idx
    ON supply_product_unit_observed_rows (source_slice, category_value_text);

\echo '1) Candidate convention map'
SELECT
    source_category_value,
    product_key,
    product_family,
    submitted_unit_label,
    base_unit_label,
    base_unit_multiplier,
    convention_status
FROM supply_product_unit_candidate_convention
ORDER BY product_family, product_key, source_category_value;

\echo '2) Observed category/unit coverage by source'
SELECT
    o.source_slice,
    o.template_code,
    count(*) AS detail_rows,
    count(DISTINCT o.submission_uid) AS submissions,
    count(DISTINCT o.category_value_text) FILTER (
        WHERE o.category_value_text IS NOT NULL
    ) AS distinct_categories,
    count(*) FILTER (WHERE o.category_value_text IS NULL)
        AS rows_without_category,
    count(*) FILTER (WHERE o.quantity_raw IS NULL)
        AS rows_without_quantity,
    count(*) FILTER (WHERE c.source_category_value IS NULL)
        AS rows_without_candidate_convention,
    count(*) FILTER (WHERE o.uom_value_text IS NOT NULL
                     OR o.uom_option_code IS NOT NULL)
        AS rows_with_explicit_uom,
    sum(o.quantity_raw) AS quantity_raw_sum,
    sum(o.quantity_raw * COALESCE(c.base_unit_multiplier, 1))
        AS candidate_base_quantity_sum
FROM supply_product_unit_observed_rows o
LEFT JOIN supply_product_unit_candidate_convention c
    ON c.source_category_value = o.category_value_text
GROUP BY o.source_slice, o.template_code
ORDER BY o.source_slice, o.template_code;

\echo '3) Observed category values by source'
SELECT
    o.source_slice,
    o.template_code,
    o.category_value_text,
    COALESCE(o.category_value_ref_type, 'NO_REF_TYPE') AS category_ref_type,
    COALESCE(o.category_option_code, 'NO_OPTION_REF') AS category_option_code,
    COALESCE(c.product_key, 'UNMAPPED') AS product_key,
    COALESCE(c.product_family, 'UNMAPPED') AS product_family,
    COALESCE(c.submitted_unit_label, 'UNMAPPED') AS submitted_unit_label,
    COALESCE(c.base_unit_label, 'UNMAPPED') AS base_unit_label,
    COALESCE(c.base_unit_multiplier, 1) AS base_unit_multiplier,
    COALESCE(c.convention_status, 'unmapped') AS convention_status,
    count(*) AS detail_rows,
    count(DISTINCT o.submission_uid) AS submissions,
    sum(o.quantity_raw) AS quantity_raw_sum,
    sum(o.quantity_raw * COALESCE(c.base_unit_multiplier, 1))
        AS candidate_base_quantity_sum,
    count(*) FILTER (WHERE o.uom_value_text IS NOT NULL
                     OR o.uom_option_code IS NOT NULL)
        AS rows_with_explicit_uom
FROM supply_product_unit_observed_rows o
LEFT JOIN supply_product_unit_candidate_convention c
    ON c.source_category_value = o.category_value_text
GROUP BY
    o.source_slice,
    o.template_code,
    o.category_value_text,
    o.category_value_ref_type,
    o.category_option_code,
    c.product_key,
    c.product_family,
    c.submitted_unit_label,
    c.base_unit_label,
    c.base_unit_multiplier,
    c.convention_status
ORDER BY
    o.source_slice,
    o.template_code,
    product_family,
    product_key,
    o.category_value_text;

\echo '4) Shared product candidate across routine and campaign'
SELECT
    COALESCE(c.product_key, 'UNMAPPED') AS product_key,
    COALESCE(c.product_family, 'UNMAPPED') AS product_family,
    COALESCE(c.base_unit_label, 'UNMAPPED') AS base_unit_label,
    string_agg(DISTINCT o.source_slice, ', ' ORDER BY o.source_slice)
        AS source_slices,
    string_agg(DISTINCT o.category_value_text, ', ' ORDER BY o.category_value_text)
        FILTER (WHERE o.category_value_text IS NOT NULL) AS source_values,
    string_agg(DISTINCT COALESCE(c.convention_status, 'unmapped'), ', '
               ORDER BY COALESCE(c.convention_status, 'unmapped'))
        AS convention_statuses,
    count(*) AS detail_rows,
    count(DISTINCT o.submission_uid) AS submissions,
    sum(o.quantity_raw) AS quantity_raw_sum,
    sum(o.quantity_raw * COALESCE(c.base_unit_multiplier, 1))
        AS candidate_base_quantity_sum
FROM supply_product_unit_observed_rows o
LEFT JOIN supply_product_unit_candidate_convention c
    ON c.source_category_value = o.category_value_text
GROUP BY
    COALESCE(c.product_key, 'UNMAPPED'),
    COALESCE(c.product_family, 'UNMAPPED'),
    COALESCE(c.base_unit_label, 'UNMAPPED')
ORDER BY product_family, product_key;

\echo '5) Unit and convention risk checks'
WITH checks AS (
    SELECT
        'rows_without_candidate_convention' AS check_name,
        count(*) AS issue_count
    FROM supply_product_unit_observed_rows o
    LEFT JOIN supply_product_unit_candidate_convention c
        ON c.source_category_value = o.category_value_text
    WHERE c.source_category_value IS NULL
    UNION ALL
    SELECT 'rows_without_category', count(*)
    FROM supply_product_unit_observed_rows
    WHERE category_value_text IS NULL
    UNION ALL
    SELECT 'rows_without_quantity', count(*)
    FROM supply_product_unit_observed_rows
    WHERE quantity_raw IS NULL
    UNION ALL
    SELECT 'rows_with_explicit_uom', count(*)
    FROM supply_product_unit_observed_rows
    WHERE uom_value_text IS NOT NULL OR uom_option_code IS NOT NULL
    UNION ALL
    SELECT 'rows_using_pack_to_base_multiplier', count(*)
    FROM supply_product_unit_observed_rows o
    JOIN supply_product_unit_candidate_convention c
        ON c.source_category_value = o.category_value_text
    WHERE c.base_unit_multiplier <> 1
    UNION ALL
    SELECT 'rows_with_open_product_unit_gate', count(*)
    FROM supply_product_unit_observed_rows o
    JOIN supply_product_unit_candidate_convention c
        ON c.source_category_value = o.category_value_text
    WHERE c.convention_status IN (
        'valid_with_warning_pmq_multiplier_pending_confirmation',
        'valid_with_warning_pmq_identity_pending_confirmation'
    )
    UNION ALL
    SELECT 'rows_with_pmq15_valid_with_warning_multiplier_1', count(*)
    FROM supply_product_unit_observed_rows o
    JOIN supply_product_unit_candidate_convention c
        ON c.source_category_value = o.category_value_text
    WHERE c.convention_status = 'valid_with_warning_pmq_multiplier_pending_confirmation'
    UNION ALL
    SELECT 'rows_with_pmq_7_5_valid_with_warning_identity_gate', count(*)
    FROM supply_product_unit_observed_rows o
    JOIN supply_product_unit_candidate_convention c
        ON c.source_category_value = o.category_value_text
    WHERE c.convention_status = 'valid_with_warning_pmq_identity_pending_confirmation'
    UNION ALL
    SELECT 'option_values_without_resolved_option_uid', count(*)
    FROM supply_product_unit_observed_rows
    WHERE category_value_ref_type = 'Option'
      AND category_value_ref_uid IS NULL
    UNION ALL
    SELECT 'rows_with_duplicate_source_values', count(*)
    FROM supply_product_unit_observed_rows
    WHERE source_value_count_sum > 2
)
SELECT *
FROM checks
ORDER BY check_name;

\echo '6) Grouped unmapped or unit-policy cases'
SELECT
    o.source_slice,
    o.template_code,
    o.category_value_text,
    COALESCE(c.convention_status, 'unmapped') AS convention_status,
    COALESCE(c.notes, 'No candidate convention found.') AS notes,
    count(*) AS detail_rows,
    count(DISTINCT o.submission_uid) AS submissions,
    sum(o.quantity_raw) AS quantity_raw_sum,
    sum(o.quantity_raw * COALESCE(c.base_unit_multiplier, 1))
        AS candidate_base_quantity_sum,
    count(*) FILTER (WHERE o.uom_value_text IS NOT NULL
                     OR o.uom_option_code IS NOT NULL)
        AS rows_with_explicit_uom
FROM supply_product_unit_observed_rows o
LEFT JOIN supply_product_unit_candidate_convention c
    ON c.source_category_value = o.category_value_text
WHERE c.source_category_value IS NULL
   OR c.convention_status IN (
       'valid_with_warning_pmq_multiplier_pending_confirmation',
       'valid_with_warning_pmq_identity_pending_confirmation'
   )
   OR o.quantity_raw IS NULL
   OR o.category_value_text IS NULL
   OR o.uom_value_text IS NOT NULL
   OR o.uom_option_code IS NOT NULL
GROUP BY
    o.source_slice,
    o.template_code,
    o.category_value_text,
    COALESCE(c.convention_status, 'unmapped'),
    COALESCE(c.notes, 'No candidate convention found.')
ORDER BY
    o.source_slice,
    o.template_code,
    o.category_value_text NULLS FIRST;
