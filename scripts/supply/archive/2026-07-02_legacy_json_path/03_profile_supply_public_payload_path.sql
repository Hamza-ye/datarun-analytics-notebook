-- HISTORICAL RAW-PAYLOAD PROFILE.
--
-- This script validated the old regular supply path from public.events plus
-- public.data_submission.form_data. It is retained only as historical evidence
-- for why the JSON-backed path was closed. Do not use it as active source
-- authority or as an input to downstream MVP work.
--
-- No database objects are created by this script.

\pset null NULL
\pset format aligned

\echo '1) Relevant public table columns'
SELECT
    table_name,
    ordinal_position,
    column_name,
    data_type
FROM information_schema.columns
WHERE table_schema = 'public'
  AND table_name IN (
      'events',
      'data_submission',
      'data_template',
      'canonical_element',
      'canonical_element_config'
  )
ORDER BY table_name, ordinal_position;

\echo '2) Regular activity/template submission counts from public.data_submission'
SELECT
    ds.activity_uid,
    ds.template_uid,
    count(*) AS submissions,
    count(*) FILTER (WHERE coalesce(ds.deleted, false) = false) AS active_submissions,
    min(ds.created_date) AS min_created_date,
    max(ds.created_date) AS max_created_date,
    count(*) FILTER (WHERE ds.form_data IS NULL) AS submissions_without_form_data
FROM public.data_submission ds
WHERE (ds.activity_uid, ds.template_uid) IN (
    ('OKP7MWeEEZe', 'z0xxGWenaov'), -- regular HF receipt
    ('c1bnCUk9Ywi', 'eKCIxhng48k')  -- regular HF stocktake
)
GROUP BY ds.activity_uid, ds.template_uid
ORDER BY ds.activity_uid, ds.template_uid;

\echo '3) Regular public.events row structure'
SELECT
    e.activity_uid,
    e.template_uid,
    CASE
        WHEN e.parent_event_id IS NULL THEN 'root'
        ELSE 'detail'
    END AS row_role,
    coalesce(e.event_type, 'NULL') AS event_type,
    count(*) AS event_rows,
    count(DISTINCT e.event_id) AS event_ids,
    count(DISTINCT e.submission_uid) AS submissions,
    min(e.created_at) AS min_created_at,
    max(e.created_at) AS max_created_at
FROM public.events e
WHERE (e.activity_uid, e.template_uid) IN (
    ('OKP7MWeEEZe', 'z0xxGWenaov'),
    ('c1bnCUk9Ywi', 'eKCIxhng48k')
)
GROUP BY e.activity_uid, e.template_uid, row_role, coalesce(e.event_type, 'NULL')
ORDER BY e.activity_uid, e.template_uid, row_role, event_type;

\echo '4) Recursive form_data paths and JSON types'
WITH RECURSIVE walk AS (
    SELECT
        ds.activity_uid,
        ds.template_uid,
        ds.uid AS submission_uid,
        ARRAY[]::text[] AS path,
        ds.form_data::jsonb AS value
    FROM public.data_submission ds
    WHERE (ds.activity_uid, ds.template_uid) IN (
        ('OKP7MWeEEZe', 'z0xxGWenaov'),
        ('c1bnCUk9Ywi', 'eKCIxhng48k')
    )
      AND coalesce(ds.deleted, false) = false
      AND ds.form_data IS NOT NULL
    UNION ALL
    SELECT
        walk.activity_uid,
        walk.template_uid,
        walk.submission_uid,
        walk.path || child.key,
        child.value
    FROM walk
    CROSS JOIN LATERAL (
        SELECT key, value
        FROM jsonb_each(
            CASE
                WHEN jsonb_typeof(walk.value) = 'object' THEN walk.value
                ELSE '{}'::jsonb
            END
        )
        UNION ALL
        SELECT '[]' AS key, value
        FROM jsonb_array_elements(
            CASE
                WHEN jsonb_typeof(walk.value) = 'array' THEN walk.value
                ELSE '[]'::jsonb
            END
        ) AS arr(value)
    ) child
    WHERE cardinality(walk.path) < 8
)
SELECT
    activity_uid,
    template_uid,
    array_to_string(path, '.') AS json_path,
    jsonb_typeof(value) AS json_type,
    count(*) AS path_instances,
    count(DISTINCT submission_uid) AS submissions_with_path
FROM walk
WHERE cardinality(path) > 0
GROUP BY activity_uid, template_uid, path, jsonb_typeof(value)
ORDER BY activity_uid, template_uid, path_instances DESC, json_path
LIMIT 300;

\echo '5) Candidate repeat arrays in form_data'
WITH RECURSIVE walk AS (
    SELECT
        ds.activity_uid,
        ds.template_uid,
        ds.uid AS submission_uid,
        ARRAY[]::text[] AS path,
        ds.form_data::jsonb AS value
    FROM public.data_submission ds
    WHERE (ds.activity_uid, ds.template_uid) IN (
        ('OKP7MWeEEZe', 'z0xxGWenaov'),
        ('c1bnCUk9Ywi', 'eKCIxhng48k')
    )
      AND coalesce(ds.deleted, false) = false
      AND ds.form_data IS NOT NULL
    UNION ALL
    SELECT
        walk.activity_uid,
        walk.template_uid,
        walk.submission_uid,
        walk.path || child.key,
        child.value
    FROM walk
    CROSS JOIN LATERAL (
        SELECT key, value
        FROM jsonb_each(
            CASE
                WHEN jsonb_typeof(walk.value) = 'object' THEN walk.value
                ELSE '{}'::jsonb
            END
        )
        UNION ALL
        SELECT '[]' AS key, value
        FROM jsonb_array_elements(
            CASE
                WHEN jsonb_typeof(walk.value) = 'array' THEN walk.value
                ELSE '[]'::jsonb
            END
        ) AS arr(value)
    ) child
    WHERE cardinality(walk.path) < 8
),
arrays AS (
    SELECT
        activity_uid,
        template_uid,
        submission_uid,
        array_to_string(path, '.') AS array_path,
        value AS array_value
    FROM walk
    WHERE jsonb_typeof(value) = 'array'
)
SELECT
    activity_uid,
    template_uid,
    array_path,
    count(*) AS submissions_with_array,
    sum(jsonb_array_length(array_value)) AS array_items,
    min(jsonb_array_length(array_value)) AS min_items_per_submission,
    percentile_cont(0.5) WITHIN GROUP (ORDER BY jsonb_array_length(array_value)) AS median_items_per_submission,
    max(jsonb_array_length(array_value)) AS max_items_per_submission
FROM arrays
GROUP BY activity_uid, template_uid, array_path
ORDER BY activity_uid, template_uid, array_items DESC, array_path;

\echo '6) Candidate repeat item keys'
WITH RECURSIVE walk AS (
    SELECT
        ds.activity_uid,
        ds.template_uid,
        ds.uid AS submission_uid,
        ARRAY[]::text[] AS path,
        ds.form_data::jsonb AS value
    FROM public.data_submission ds
    WHERE (ds.activity_uid, ds.template_uid) IN (
        ('OKP7MWeEEZe', 'z0xxGWenaov'),
        ('c1bnCUk9Ywi', 'eKCIxhng48k')
    )
      AND coalesce(ds.deleted, false) = false
      AND ds.form_data IS NOT NULL
    UNION ALL
    SELECT
        walk.activity_uid,
        walk.template_uid,
        walk.submission_uid,
        walk.path || child.key,
        child.value
    FROM walk
    CROSS JOIN LATERAL (
        SELECT key, value
        FROM jsonb_each(
            CASE
                WHEN jsonb_typeof(walk.value) = 'object' THEN walk.value
                ELSE '{}'::jsonb
            END
        )
        UNION ALL
        SELECT '[]' AS key, value
        FROM jsonb_array_elements(
            CASE
                WHEN jsonb_typeof(walk.value) = 'array' THEN walk.value
                ELSE '[]'::jsonb
            END
        ) AS arr(value)
    ) child
    WHERE cardinality(walk.path) < 8
),
arrays AS (
    SELECT
        activity_uid,
        template_uid,
        array_to_string(path, '.') AS array_path,
        value AS array_value
    FROM walk
    WHERE jsonb_typeof(value) = 'array'
),
items AS (
    SELECT
        activity_uid,
        template_uid,
        array_path,
        elem.value AS item_value
    FROM arrays
    CROSS JOIN LATERAL jsonb_array_elements(array_value) AS elem(value)
    WHERE jsonb_typeof(elem.value) = 'object'
)
SELECT
    activity_uid,
    template_uid,
    array_path,
    key AS item_key,
    jsonb_typeof(value) AS json_type,
    count(*) AS item_rows_with_key
FROM items
CROSS JOIN LATERAL jsonb_each(item_value) AS item(key, value)
GROUP BY activity_uid, template_uid, array_path, key, jsonb_typeof(value)
ORDER BY activity_uid, template_uid, array_path, item_rows_with_key DESC, item_key;

\echo '7) Public payload repeat item _id match to detail events'
WITH RECURSIVE walk AS (
    SELECT
        ds.activity_uid,
        ds.template_uid,
        ds.uid AS submission_uid,
        ARRAY[]::text[] AS path,
        ds.form_data::jsonb AS value
    FROM public.data_submission ds
    WHERE (ds.activity_uid, ds.template_uid) IN (
        ('OKP7MWeEEZe', 'z0xxGWenaov'),
        ('c1bnCUk9Ywi', 'eKCIxhng48k')
    )
      AND coalesce(ds.deleted, false) = false
      AND ds.form_data IS NOT NULL
    UNION ALL
    SELECT
        walk.activity_uid,
        walk.template_uid,
        walk.submission_uid,
        walk.path || child.key,
        child.value
    FROM walk
    CROSS JOIN LATERAL (
        SELECT key, value
        FROM jsonb_each(
            CASE
                WHEN jsonb_typeof(walk.value) = 'object' THEN walk.value
                ELSE '{}'::jsonb
            END
        )
        UNION ALL
        SELECT '[]' AS key, value
        FROM jsonb_array_elements(
            CASE
                WHEN jsonb_typeof(walk.value) = 'array' THEN walk.value
                ELSE '[]'::jsonb
            END
        ) AS arr(value)
    ) child
    WHERE cardinality(walk.path) < 8
),
arrays AS (
    SELECT
        activity_uid,
        template_uid,
        submission_uid,
        array_to_string(path, '.') AS array_path,
        value AS array_value
    FROM walk
    WHERE jsonb_typeof(value) = 'array'
),
items AS (
    SELECT
        activity_uid,
        template_uid,
        submission_uid,
        array_path,
        elem.value AS item_value
    FROM arrays
    CROSS JOIN LATERAL jsonb_array_elements(array_value) AS elem(value)
    WHERE jsonb_typeof(elem.value) = 'object'
),
item_ids AS (
    SELECT
        activity_uid,
        template_uid,
        submission_uid,
        array_path,
        item_value ->> '_id' AS item_id
    FROM items
    WHERE item_value ? '_id'
)
SELECT
    ii.activity_uid,
    ii.template_uid,
    ii.array_path,
    count(*) AS payload_items_with_id,
    count(DISTINCT ii.item_id) AS distinct_payload_item_ids,
    count(e.event_id) AS payload_items_matching_public_event,
    count(*) FILTER (WHERE e.event_id IS NULL) AS payload_items_missing_event
FROM item_ids ii
LEFT JOIN public.events e
    ON e.event_id = ii.item_id
   AND e.submission_uid = ii.submission_uid
   AND e.activity_uid = ii.activity_uid
   AND e.template_uid = ii.template_uid
GROUP BY ii.activity_uid, ii.template_uid, ii.array_path
ORDER BY ii.activity_uid, ii.template_uid, ii.array_path;

\echo '8) Detail events absent from current payload by template version'
WITH payload_ids AS (
    SELECT
        ds.activity_uid,
        ds.template_uid,
        ds.uid AS submission_uid,
        elem.value ->> '_id' AS payload_item_id
    FROM public.data_submission ds
    CROSS JOIN LATERAL jsonb_array_elements(
        coalesce(ds.form_data::jsonb #> '{invoice,invoiceDetails}', '[]'::jsonb)
    ) AS elem(value)
    WHERE (ds.activity_uid, ds.template_uid) IN (
        ('OKP7MWeEEZe', 'z0xxGWenaov'),
        ('c1bnCUk9Ywi', 'eKCIxhng48k')
    )
      AND coalesce(ds.deleted, false) = false
),
detail_events AS (
    SELECT
        e.activity_uid,
        e.template_uid,
        e.submission_uid,
        e.event_id,
        e.deleted_at,
        ds.template_version_no,
        ds.created_date
    FROM public.events e
    JOIN public.data_submission ds
        ON ds.uid = e.submission_uid
       AND ds.activity_uid = e.activity_uid
       AND ds.template_uid = e.template_uid
    WHERE (e.activity_uid, e.template_uid) IN (
        ('OKP7MWeEEZe', 'z0xxGWenaov'),
        ('c1bnCUk9Ywi', 'eKCIxhng48k')
    )
      AND e.parent_event_id IS NOT NULL
)
SELECT
    de.activity_uid,
    de.template_uid,
    de.template_version_no,
    count(*) AS detail_events,
    count(*) FILTER (WHERE pi.payload_item_id IS NOT NULL) AS detail_events_in_current_payload,
    count(*) FILTER (WHERE pi.payload_item_id IS NULL) AS detail_events_absent_from_current_payload,
    count(*) FILTER (WHERE de.deleted_at IS NOT NULL) AS deleted_detail_events,
    min(de.created_date) FILTER (WHERE pi.payload_item_id IS NULL) AS min_missing_payload_submission_created,
    max(de.created_date) FILTER (WHERE pi.payload_item_id IS NULL) AS max_missing_payload_submission_created
FROM detail_events de
LEFT JOIN payload_ids pi
    ON pi.activity_uid = de.activity_uid
   AND pi.template_uid = de.template_uid
   AND pi.submission_uid = de.submission_uid
   AND pi.payload_item_id = de.event_id
GROUP BY de.activity_uid, de.template_uid, de.template_version_no
ORDER BY de.activity_uid, de.template_uid, de.template_version_no;

\echo '9) Missing-current-payload detail rows that still have pivot values'
WITH payload_ids AS (
    SELECT
        ds.uid AS submission_uid,
        elem.value ->> '_id' AS payload_item_id
    FROM public.data_submission ds
    CROSS JOIN LATERAL jsonb_array_elements(
        coalesce(ds.form_data::jsonb #> '{invoice,invoiceDetails}', '[]'::jsonb)
    ) AS elem(value)
    WHERE ds.activity_uid = 'c1bnCUk9Ywi'
      AND ds.template_uid = 'eKCIxhng48k'
      AND coalesce(ds.deleted, false) = false
),
missing_stocktake AS (
    SELECT
        e.event_id,
        e.submission_uid,
        ds.template_version_no
    FROM public.events e
    JOIN public.data_submission ds
        ON ds.uid = e.submission_uid
    LEFT JOIN payload_ids pi
        ON pi.submission_uid = e.submission_uid
       AND pi.payload_item_id = e.event_id
    WHERE e.activity_uid = 'c1bnCUk9Ywi'
      AND e.template_uid = 'eKCIxhng48k'
      AND e.parent_event_id IS NOT NULL
      AND pi.payload_item_id IS NULL
)
SELECT
    ms.template_version_no,
    count(*) AS missing_current_payload_detail_events,
    count(p.event_id) AS rows_found_in_pivot,
    count(p.event_id) FILTER (WHERE p.category IS NOT NULL) AS pivot_rows_with_category,
    count(p.event_id) FILTER (WHERE p.qty IS NOT NULL) AS pivot_rows_with_qty
FROM missing_stocktake ms
LEFT JOIN pivot.fact_wh_stocktake_hf_901 p
    ON p.event_id = ms.event_id
GROUP BY ms.template_version_no
ORDER BY ms.template_version_no;

\echo '10) Pivot reconciliation against public events for regular lane'
WITH public_regular AS (
    SELECT
        CASE
            WHEN e.activity_uid = 'OKP7MWeEEZe' THEN 'receipt'
            WHEN e.activity_uid = 'c1bnCUk9Ywi' THEN 'stocktake'
        END AS movement_type,
        e.event_id
    FROM public.events e
    WHERE (e.activity_uid, e.template_uid) IN (
        ('OKP7MWeEEZe', 'z0xxGWenaov'),
        ('c1bnCUk9Ywi', 'eKCIxhng48k')
    )
),
pivot_regular AS (
    SELECT 'receipt' AS movement_type, event_id
    FROM pivot.fact_hf_receipt_902
    WHERE activity_uid = 'OKP7MWeEEZe'
    UNION ALL
    SELECT 'stocktake', event_id
    FROM pivot.fact_wh_stocktake_hf_901
    WHERE activity_uid = 'c1bnCUk9Ywi'
)
SELECT
    coalesce(pr.movement_type, pu.movement_type) AS movement_type,
    count(DISTINCT pr.event_id) AS pivot_events,
    count(DISTINCT pu.event_id) AS public_events,
    count(DISTINCT pu.event_id) FILTER (WHERE pr.event_id IS NULL) AS public_missing_from_pivot,
    count(DISTINCT pr.event_id) FILTER (WHERE pu.event_id IS NULL) AS pivot_missing_from_public
FROM pivot_regular pr
FULL OUTER JOIN public_regular pu
    ON pu.movement_type = pr.movement_type
   AND pu.event_id = pr.event_id
GROUP BY coalesce(pr.movement_type, pu.movement_type)
ORDER BY movement_type;

\echo '11) Template/canonical element metadata availability'
SELECT
    dt.uid AS template_uid,
    dt.code AS template_code,
    dt.name AS template_name,
    dt.version_number AS template_version,
    count(DISTINCT ce.id) AS canonical_elements,
    count(DISTINCT cec.canonical_element_id) AS canonical_element_configs
FROM public.data_template dt
LEFT JOIN public.canonical_element ce
    ON ce.template_uid = dt.uid
LEFT JOIN public.canonical_element_config cec
    ON cec.canonical_element_id = ce.id
WHERE dt.uid IN ('z0xxGWenaov', 'eKCIxhng48k')
GROUP BY dt.uid, dt.code, dt.name, dt.version_number
ORDER BY dt.uid;

\echo '12) Regular template canonical element fields'
SELECT
    dt.uid AS template_uid,
    dt.code AS template_code,
    ce.id AS element_id,
    ce.safe_name AS element_safe_name,
    ce.display_label AS element_display_label,
    ce.data_type AS element_data_type,
    ce.semantic_type AS element_semantic_type,
    ce.canonical_path,
    ce.json_data_paths,
    ce.parent_repeat_id,
    cec.safe_name AS config_safe_name,
    cec.safe_name_override,
    cec.explode,
    cec.disabled,
    cec.valid_to,
    cec.anchor_allowed,
    cec.anchor_priority
FROM public.data_template dt
JOIN public.canonical_element ce
    ON ce.template_uid = dt.uid
LEFT JOIN public.canonical_element_config cec
    ON cec.canonical_element_id = ce.id
WHERE dt.uid IN ('z0xxGWenaov', 'eKCIxhng48k')
ORDER BY dt.uid, ce.safe_name, cec.safe_name
LIMIT 300;
