-- HISTORICAL RAW-PAYLOAD PROFILE.
--
-- This script profiles commodity and UOM behavior from the old public payload
-- path. It is retained only as historical evidence. Active observed work must
-- come from the canonical tall/events path.
--
-- No database objects are created by this script.

\pset null NULL
\pset format aligned

\echo '1) Relevant regular-lane commodity/UOM metadata'
WITH relevant_elements AS (
    SELECT
        ce.template_uid,
        dt.code AS template_code,
        ce.id AS element_id,
        ce.safe_name,
        ce.display_label,
        ce.data_type,
        ce.semantic_type,
        ce.canonical_path,
        ce.json_data_paths,
        ce.option_set_id,
        ce.option_set_uid,
        cec.safe_name_override,
        cec.disabled
    FROM public.canonical_element ce
    JOIN public.data_template dt
        ON dt.uid = ce.template_uid
    LEFT JOIN public.canonical_element_config cec
        ON cec.canonical_element_id = ce.id
    WHERE ce.template_uid IN ('z0xxGWenaov', 'eKCIxhng48k')
      AND ce.safe_name IN ('wh_category', 'wh_category_hf', 'wh_quantity', 'consumed_quantity', 'wh_uom')
)
SELECT
    re.template_uid,
    re.template_code,
    re.safe_name,
    re.safe_name_override,
    re.data_type,
    re.semantic_type,
    re.canonical_path,
    re.json_data_paths,
    re.disabled,
    os.uid AS option_set_uid,
    os.name AS option_set_name
FROM relevant_elements re
LEFT JOIN public.option_set os
    ON os.id = re.option_set_id
    OR os.uid = re.option_set_uid
ORDER BY re.template_uid, re.safe_name;

\echo '2) Relevant option values for commodity and historical receipt UOM fields'
WITH relevant_elements AS (
    SELECT
        ce.template_uid,
        dt.code AS template_code,
        ce.safe_name,
        ce.option_set_id,
        ce.option_set_uid
    FROM public.canonical_element ce
    JOIN public.data_template dt
        ON dt.uid = ce.template_uid
    WHERE ce.template_uid IN ('z0xxGWenaov', 'eKCIxhng48k')
      AND ce.safe_name IN ('wh_category', 'wh_category_hf', 'wh_uom')
)
SELECT
    re.template_uid,
    re.template_code,
    re.safe_name,
    os.uid AS option_set_uid,
    os.name AS option_set_name,
    ov.uid AS option_uid,
    ov.code AS option_code,
    ov.name AS option_name,
    ov.sort_order
FROM relevant_elements re
LEFT JOIN public.option_set os
    ON os.id = re.option_set_id
    OR os.uid = re.option_set_uid
LEFT JOIN public.option_value ov
    ON ov.option_set_id = os.id
ORDER BY re.template_uid, re.safe_name, ov.sort_order, ov.code;

\echo '3) Current public payload category counts with pivot and option crosswalk'
WITH current_detail_payload AS (
    SELECT
        'receipt'::text AS movement_type,
        ds.template_version_no,
        ds.uid AS submission_uid,
        elem.value ->> '_id' AS event_id,
        elem.value ->> 'wh_category' AS category_payload,
        elem.value ->> 'wh_quantity' AS qty_raw,
        NULL::text AS consumed_quantity_raw,
        elem.value ? 'wh_uom' AS has_uom_key
    FROM public.data_submission ds
    CROSS JOIN LATERAL jsonb_array_elements(
        coalesce(ds.form_data::jsonb #> '{invoice,invoiceDetails}', '[]'::jsonb)
    ) AS elem(value)
    WHERE ds.activity_uid = 'OKP7MWeEEZe'
      AND ds.template_uid = 'z0xxGWenaov'
      AND coalesce(ds.deleted, false) = false
    UNION ALL
    SELECT
        'stocktake',
        ds.template_version_no,
        ds.uid,
        elem.value ->> '_id',
        elem.value ->> 'wh_category_hf',
        elem.value ->> 'wh_quantity',
        elem.value ->> 'consumed_quantity',
        elem.value ? 'wh_uom'
    FROM public.data_submission ds
    CROSS JOIN LATERAL jsonb_array_elements(
        coalesce(ds.form_data::jsonb #> '{invoice,invoiceDetails}', '[]'::jsonb)
    ) AS elem(value)
    WHERE ds.activity_uid = 'c1bnCUk9Ywi'
      AND ds.template_uid = 'eKCIxhng48k'
      AND coalesce(ds.deleted, false) = false
),
typed AS (
    SELECT
        *,
        CASE
            WHEN qty_raw ~ '^-?[0-9]+(\.[0-9]+)?$' THEN qty_raw::numeric
        END AS qty,
        CASE
            WHEN consumed_quantity_raw ~ '^-?[0-9]+(\.[0-9]+)?$'
                THEN consumed_quantity_raw::numeric
        END AS consumed_quantity
    FROM current_detail_payload
),
with_reference AS (
    SELECT
        t.*,
        coalesce(r.category, s.category) AS pivot_category,
        coalesce(r.category_uid, s.category_uid) AS pivot_category_uid,
        coalesce(r.qty, s.qty) AS pivot_qty,
        s.consumed_quantity AS pivot_consumed_quantity
    FROM typed t
    LEFT JOIN pivot.fact_hf_receipt_902 r
        ON t.movement_type = 'receipt'
       AND r.event_id = t.event_id
    LEFT JOIN pivot.fact_wh_stocktake_hf_901 s
        ON t.movement_type = 'stocktake'
       AND s.event_id = t.event_id
),
relevant_option_values AS (
    SELECT
        CASE
            WHEN ce.template_uid = 'z0xxGWenaov' THEN 'receipt'
            WHEN ce.template_uid = 'eKCIxhng48k' THEN 'stocktake'
        END AS movement_type,
        ov.uid AS option_uid,
        ov.code AS option_code,
        ov.name AS option_name,
        ov.option_set_id
    FROM public.canonical_element ce
    JOIN public.option_set os
        ON os.id = ce.option_set_id
        OR os.uid = ce.option_set_uid
    JOIN public.option_value ov
        ON ov.option_set_id = os.id
    WHERE (ce.template_uid, ce.safe_name) IN (
        ('z0xxGWenaov', 'wh_category'),
        ('eKCIxhng48k', 'wh_category_hf')
    )
)
SELECT
    wr.movement_type,
    wr.category_payload,
    wr.pivot_category,
    wr.pivot_category_uid,
    rov.option_uid AS relevant_option_uid_exact_match,
    rov.option_set_id AS relevant_option_set_id_exact_match,
    any_match.any_option_set_matches,
    count(*) AS current_payload_rows,
    count(DISTINCT wr.submission_uid) AS submissions,
    count(*) FILTER (WHERE wr.qty IS NULL) AS rows_missing_qty,
    min(wr.qty) AS min_qty,
    percentile_cont(0.5) WITHIN GROUP (ORDER BY wr.qty) AS median_qty,
    max(wr.qty) AS max_qty,
    sum(wr.qty) AS sum_qty,
    count(*) FILTER (WHERE wr.consumed_quantity IS NOT NULL) AS rows_with_consumed_quantity,
    sum(wr.consumed_quantity) AS sum_consumed_quantity,
    count(*) FILTER (WHERE wr.has_uom_key) AS rows_with_uom_key
FROM with_reference wr
LEFT JOIN relevant_option_values rov
    ON rov.movement_type = wr.movement_type
   AND (
        rov.option_code = wr.category_payload
        OR rov.option_name = wr.category_payload
        OR rov.option_uid = wr.category_payload
   )
LEFT JOIN LATERAL (
    SELECT count(DISTINCT ov.option_set_id) AS any_option_set_matches
    FROM public.option_value ov
    WHERE ov.code = wr.category_payload
       OR ov.name = wr.category_payload
       OR ov.uid = wr.category_payload
) any_match ON true
GROUP BY
    wr.movement_type,
    wr.category_payload,
    wr.pivot_category,
    wr.pivot_category_uid,
    rov.option_uid,
    rov.option_set_id,
    any_match.any_option_set_matches
ORDER BY wr.movement_type, wr.category_payload, current_payload_rows DESC;

\echo '4) Candidate commodity family mapping from current payload categories'
WITH current_detail_payload AS (
    SELECT
        'receipt'::text AS movement_type,
        elem.value ->> 'wh_category' AS category_payload,
        elem.value ->> 'wh_quantity' AS qty_raw
    FROM public.data_submission ds
    CROSS JOIN LATERAL jsonb_array_elements(
        coalesce(ds.form_data::jsonb #> '{invoice,invoiceDetails}', '[]'::jsonb)
    ) AS elem(value)
    WHERE ds.activity_uid = 'OKP7MWeEEZe'
      AND ds.template_uid = 'z0xxGWenaov'
      AND coalesce(ds.deleted, false) = false
    UNION ALL
    SELECT
        'stocktake',
        elem.value ->> 'wh_category_hf',
        elem.value ->> 'wh_quantity'
    FROM public.data_submission ds
    CROSS JOIN LATERAL jsonb_array_elements(
        coalesce(ds.form_data::jsonb #> '{invoice,invoiceDetails}', '[]'::jsonb)
    ) AS elem(value)
    WHERE ds.activity_uid = 'c1bnCUk9Ywi'
      AND ds.template_uid = 'eKCIxhng48k'
      AND coalesce(ds.deleted, false) = false
),
typed AS (
    SELECT
        *,
        CASE
            WHEN qty_raw ~ '^-?[0-9]+(\.[0-9]+)?$' THEN qty_raw::numeric
        END AS qty
    FROM current_detail_payload
),
mapped AS (
    SELECT
        *,
        CASE
            WHEN qty IS NULL THEN NULL
            WHEN category_payload = 'MRDT25' THEN qty * 25
            WHEN category_payload = 'DRDT10' THEN qty * 10
            ELSE qty
        END AS convention_quantity_units,
        CASE
            WHEN category_payload IN ('MRDT25', 'mrdt_cassette') THEN 'mrdt'
            WHEN category_payload IN ('DRDT10', 'drdt_cassette') THEN 'drdt'
            WHEN category_payload IN ('ACT20', 'act20_tape') THEN 'act20'
            WHEN category_payload IN ('ACT40', 'act40_tape') THEN 'act40'
            WHEN category_payload IN ('ACT60', 'act60_tape') THEN 'act60'
            WHEN category_payload IN ('ACT80', 'act80_tape') THEN 'act80'
            WHEN category_payload IN ('PMQ15MGTape10Tablets', 'Primaquin_15_mg_tablet')
                THEN 'primaquine_15mg'
            WHEN category_payload IN ('PMQTape10Tablets', 'Primaquin_7.5_mg_tablet')
                THEN 'primaquine_other_or_7_5mg'
            WHEN category_payload IN ('ARTINJ', 'Artesunate_60_mg_ampoule')
                THEN 'artesunate_injection'
            ELSE 'other_or_unknown'
        END AS commodity_key_candidate,
        CASE
            WHEN category_payload IN ('MRDT25', 'mrdt_cassette') THEN 'mRDT'
            WHEN category_payload IN ('DRDT10', 'drdt_cassette') THEN 'dRDT'
            WHEN category_payload IN ('ACT20', 'act20_tape', 'ACT40', 'act40_tape',
                                      'ACT60', 'act60_tape', 'ACT80', 'act80_tape')
                THEN 'ACT'
            WHEN category_payload IN ('PMQ15MGTape10Tablets', 'PMQTape10Tablets',
                                      'Primaquin_15_mg_tablet', 'Primaquin_7.5_mg_tablet')
                THEN 'primaquine'
            WHEN category_payload IN ('ARTINJ', 'Artesunate_60_mg_ampoule')
                THEN 'artesunate_injection'
            ELSE 'other_or_unknown'
        END AS commodity_family_candidate,
        CASE
            WHEN category_payload IN ('MRDT25', 'DRDT10')
                THEN 'receipt_code_encodes_pack_size'
            WHEN category_payload IN ('mrdt_cassette', 'drdt_cassette')
                THEN 'stocktake_code_encodes_cassette_or_test'
            WHEN category_payload ILIKE '%tape%'
              OR category_payload IN ('ACT20', 'ACT40', 'ACT60', 'ACT80',
                                      'PMQ15MGTape10Tablets', 'PMQTape10Tablets')
                THEN 'code_encodes_tape_or_strip'
            WHEN category_payload ILIKE '%ampoule%' OR category_payload = 'ARTINJ'
                THEN 'code_encodes_ampoule_or_injection'
            ELSE 'not_encoded'
        END AS unit_hint_from_code,
        CASE
            WHEN category_payload IN ('MRDT25', 'DRDT10')
                THEN 'receipt_pack_count_converted_by_code_convention'
            WHEN category_payload IN ('mrdt_cassette', 'drdt_cassette')
                THEN 'stocktake_cassette_or_test_units_by_convention'
            ELSE 'not_normalized_no_explicit_uom'
        END AS quantity_normalization_status
    FROM typed
)
SELECT
    movement_type,
    commodity_key_candidate,
    commodity_family_candidate,
    unit_hint_from_code,
    quantity_normalization_status,
    count(*) AS rows,
    count(DISTINCT category_payload) AS raw_category_count,
    string_agg(DISTINCT category_payload, ', ' ORDER BY category_payload) AS raw_categories,
    min(qty) AS min_qty,
    percentile_cont(0.5) WITHIN GROUP (ORDER BY qty) AS median_qty,
    max(qty) AS max_qty,
    sum(qty) AS sum_qty,
    sum(convention_quantity_units) AS sum_convention_quantity_units
FROM mapped
GROUP BY
    movement_type,
    commodity_key_candidate,
    commodity_family_candidate,
    unit_hint_from_code,
    quantity_normalization_status
ORDER BY movement_type, commodity_family_candidate, commodity_key_candidate;

\echo '5) Receipt-vs-stocktake category comparability by candidate commodity key'
WITH current_detail_payload AS (
    SELECT
        'receipt'::text AS movement_type,
        elem.value ->> 'wh_category' AS category_payload,
        elem.value ->> 'wh_quantity' AS qty_raw
    FROM public.data_submission ds
    CROSS JOIN LATERAL jsonb_array_elements(
        coalesce(ds.form_data::jsonb #> '{invoice,invoiceDetails}', '[]'::jsonb)
    ) AS elem(value)
    WHERE ds.activity_uid = 'OKP7MWeEEZe'
      AND ds.template_uid = 'z0xxGWenaov'
      AND coalesce(ds.deleted, false) = false
    UNION ALL
    SELECT
        'stocktake',
        elem.value ->> 'wh_category_hf',
        elem.value ->> 'wh_quantity'
    FROM public.data_submission ds
    CROSS JOIN LATERAL jsonb_array_elements(
        coalesce(ds.form_data::jsonb #> '{invoice,invoiceDetails}', '[]'::jsonb)
    ) AS elem(value)
    WHERE ds.activity_uid = 'c1bnCUk9Ywi'
      AND ds.template_uid = 'eKCIxhng48k'
      AND coalesce(ds.deleted, false) = false
),
mapped AS (
    SELECT
        *,
        CASE
            WHEN qty_raw ~ '^-?[0-9]+(\.[0-9]+)?$' THEN
                CASE
                    WHEN category_payload = 'MRDT25' THEN qty_raw::numeric * 25
                    WHEN category_payload = 'DRDT10' THEN qty_raw::numeric * 10
                    ELSE qty_raw::numeric
                END
        END AS convention_quantity_units,
        CASE
            WHEN category_payload IN ('MRDT25', 'mrdt_cassette') THEN 'mrdt'
            WHEN category_payload IN ('DRDT10', 'drdt_cassette') THEN 'drdt'
            WHEN category_payload IN ('ACT20', 'act20_tape') THEN 'act20'
            WHEN category_payload IN ('ACT40', 'act40_tape') THEN 'act40'
            WHEN category_payload IN ('ACT60', 'act60_tape') THEN 'act60'
            WHEN category_payload IN ('ACT80', 'act80_tape') THEN 'act80'
            WHEN category_payload IN ('PMQ15MGTape10Tablets', 'Primaquin_15_mg_tablet')
                THEN 'primaquine_15mg'
            WHEN category_payload IN ('PMQTape10Tablets', 'Primaquin_7.5_mg_tablet')
                THEN 'primaquine_other_or_7_5mg'
            WHEN category_payload IN ('ARTINJ', 'Artesunate_60_mg_ampoule')
                THEN 'artesunate_injection'
            ELSE 'other_or_unknown'
        END AS commodity_key_candidate,
        CASE
            WHEN qty_raw ~ '^-?[0-9]+(\.[0-9]+)?$' THEN qty_raw::numeric
        END AS qty
    FROM current_detail_payload
)
SELECT
    commodity_key_candidate,
    count(*) FILTER (WHERE movement_type = 'receipt') AS receipt_rows,
    string_agg(DISTINCT category_payload, ', ' ORDER BY category_payload)
        FILTER (WHERE movement_type = 'receipt') AS receipt_categories,
    min(qty) FILTER (WHERE movement_type = 'receipt') AS receipt_min_qty,
    percentile_cont(0.5) WITHIN GROUP (ORDER BY qty)
        FILTER (WHERE movement_type = 'receipt') AS receipt_median_qty,
    max(qty) FILTER (WHERE movement_type = 'receipt') AS receipt_max_qty,
    sum(convention_quantity_units) FILTER (WHERE movement_type = 'receipt') AS receipt_convention_quantity_units,
    count(*) FILTER (WHERE movement_type = 'stocktake') AS stocktake_rows,
    string_agg(DISTINCT category_payload, ', ' ORDER BY category_payload)
        FILTER (WHERE movement_type = 'stocktake') AS stocktake_categories,
    min(qty) FILTER (WHERE movement_type = 'stocktake') AS stocktake_min_qty,
    percentile_cont(0.5) WITHIN GROUP (ORDER BY qty)
        FILTER (WHERE movement_type = 'stocktake') AS stocktake_median_qty,
    max(qty) FILTER (WHERE movement_type = 'stocktake') AS stocktake_max_qty,
    sum(convention_quantity_units) FILTER (WHERE movement_type = 'stocktake') AS stocktake_convention_quantity_units,
    CASE
        WHEN commodity_key_candidate IN ('mrdt', 'drdt')
            THEN 'comparable_after_receipt_pack_conversion_by_code_convention'
        ELSE 'raw_comparison_unvalidated_no_explicit_uom'
    END AS receipt_stocktake_raw_comparability
FROM mapped
GROUP BY commodity_key_candidate
ORDER BY commodity_key_candidate;

\echo '6) Current payload UOM field availability'
WITH detail_payload AS (
    SELECT
        'receipt'::text AS movement_type,
        elem.value ->> '_id' AS detail_event_id,
        elem.value AS detail_json
    FROM public.data_submission ds
    CROSS JOIN LATERAL jsonb_array_elements(
        coalesce(ds.form_data::jsonb #> '{invoice,invoiceDetails}', '[]'::jsonb)
    ) AS elem(value)
    WHERE ds.activity_uid = 'OKP7MWeEEZe'
      AND ds.template_uid = 'z0xxGWenaov'
      AND coalesce(ds.deleted, false) = false
    UNION ALL
    SELECT
        'stocktake',
        elem.value ->> '_id',
        elem.value
    FROM public.data_submission ds
    CROSS JOIN LATERAL jsonb_array_elements(
        coalesce(ds.form_data::jsonb #> '{invoice,invoiceDetails}', '[]'::jsonb)
    ) AS elem(value)
    WHERE ds.activity_uid = 'c1bnCUk9Ywi'
      AND ds.template_uid = 'eKCIxhng48k'
      AND coalesce(ds.deleted, false) = false
)
SELECT
    movement_type,
    count(DISTINCT detail_event_id) AS current_payload_detail_rows,
    count(DISTINCT detail_event_id) FILTER (WHERE detail_json ? 'wh_uom') AS rows_with_wh_uom_key,
    count(DISTINCT detail_event_id) FILTER (WHERE detail_json ? 'uom') AS rows_with_uom_key,
    (
        SELECT string_agg(DISTINCT key, ', ' ORDER BY key)
        FROM detail_payload dp_keys
        CROSS JOIN LATERAL jsonb_object_keys(dp_keys.detail_json) AS keys(key)
        WHERE dp_keys.movement_type = detail_payload.movement_type
    ) AS observed_detail_keys
FROM detail_payload
GROUP BY movement_type
ORDER BY movement_type;
