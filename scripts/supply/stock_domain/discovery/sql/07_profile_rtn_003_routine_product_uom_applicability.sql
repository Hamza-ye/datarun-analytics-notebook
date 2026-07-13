-- RTN-003 read-only evidence for routine product identity, submitted/base unit,
-- bridge coverage, and facility-product applicability. This profile does not
-- accept placeholder units, infer applicability from observed participation,
-- or modify the current bridge/projection.

\pset null 'NULL'
\pset pager off
\timing on

BEGIN TRANSACTION READ ONLY;

\echo 'RTN003-01 current platform range and materialization times'
WITH parameters AS (
    SELECT *
    FROM (VALUES
        ('receipt', 'OKP7MWeEEZe', 'z0xxGWenaov'),
        ('stocktake', 'c1bnCUk9Ywi', 'eKCIxhng48k')
    ) p(domain_role, activity_uid, template_uid)
)
SELECT
    date '2026-07-13' AS assessment_date,
    (
        SELECT count(*)
        FROM public.data_submission ds
        JOIN parameters p
            ON p.activity_uid = ds.activity_uid
           AND p.template_uid = ds.template_uid
    ) AS current_submission_rows,
    (
        SELECT max(ds.created_date)
        FROM public.data_submission ds
        JOIN parameters p
            ON p.activity_uid = ds.activity_uid
           AND p.template_uid = ds.template_uid
    ) AS latest_platform_created_at,
    (
        SELECT max(ds.last_modified_date)
        FROM public.data_submission ds
        JOIN parameters p
            ON p.activity_uid = ds.activity_uid
           AND p.template_uid = ds.template_uid
    ) AS latest_platform_modified_at,
    (
        SELECT max(loaded_at)
        FROM supply_work.supply_product_unit_bridge
    ) AS bridge_loaded_at,
    (
        SELECT max(projection_build_timestamp)
        FROM supply_work.supply_routine_stock_product_quantity_projection
    ) AS routine_projection_built_at;

\echo 'RTN003-02 current product field and option-label unit evidence'
WITH template_scope AS (
    SELECT *
    FROM (VALUES
        ('receipt', 'z0xxGWenaov', 'wh_category'),
        ('stocktake', 'eKCIxhng48k', 'wh_category_hf')
    ) p(domain_role, template_uid, field_code)
), latest_version AS (
    SELECT
        p.domain_role,
        p.template_uid,
        p.field_code,
        dtv.version_number,
        dtv.fields::jsonb AS fields
    FROM template_scope p
    CROSS JOIN LATERAL (
        SELECT v.version_number, v.fields
        FROM public.data_template_version v
        WHERE v.template_uid = p.template_uid
        ORDER BY v.version_number DESC, v.uid DESC
        LIMIT 1
    ) dtv
), field_metadata AS (
    SELECT
        p.domain_role,
        p.template_uid,
        p.version_number,
        f.field ->> 'code' AS field_code,
        f.field -> 'label' ->> 'ar' AS field_label_ar,
        f.field -> 'label' ->> 'en' AS field_label_en,
        f.field ->> 'optionSet' AS option_set_uid,
        f.field -> 'rules' AS field_rules
    FROM latest_version p
    CROSS JOIN LATERAL jsonb_array_elements(p.fields) f(field)
    WHERE f.field ->> 'code' = p.field_code
), option_metadata AS (
    SELECT
        f.domain_role,
        f.template_uid,
        f.version_number,
        f.field_code,
        f.field_label_ar,
        f.field_rules,
        os.uid AS option_set_uid,
        ov.uid AS option_uid,
        ov.code AS option_code,
        ov.name AS option_name,
        (
            SELECT tr.translation ->> 'value'
            FROM jsonb_array_elements(
                COALESCE(NULLIF(ov.translations, '')::jsonb, '[]'::jsonb)
            ) tr(translation)
            WHERE tr.translation ->> 'locale' = 'ar'
              AND tr.translation ->> 'property' = 'name'
            LIMIT 1
        ) AS option_label_ar,
        ov.deleted_at,
        ov.sort_order
    FROM field_metadata f
    JOIN public.option_set os ON os.uid = f.option_set_uid
    JOIN public.option_value ov ON ov.option_set_id = os.id
)
SELECT
    o.domain_role,
    o.template_uid,
    o.version_number,
    o.field_code,
    o.field_label_ar,
    o.option_set_uid,
    o.field_rules,
    o.option_code,
    o.option_label_ar,
    CASE
        WHEN o.option_label_ar ~ '25.*فحص' THEN 'label_pack_25_tests'
        WHEN o.option_label_ar ~ '10.*فحص' THEN 'label_pack_10_tests'
        WHEN o.option_label_ar ~ 'شريط 10 أقراص' THEN 'label_strip_10_tablets'
        WHEN o.option_label_ar ~ 'بالقرص' THEN 'label_tablet'
        WHEN o.option_label_ar ~ 'بالامبولة' OR o.option_label_ar ~ 'حقن'
            THEN 'label_ampoule_or_injection'
        WHEN o.option_label_ar ~ 'بالشريط' THEN 'label_strip_or_cassette'
        ELSE 'label_has_no_explicit_unit'
    END AS label_unit_evidence,
    o.deleted_at
FROM option_metadata o
ORDER BY o.domain_role, o.sort_order, o.option_code;

\echo 'RTN003-03 fresh source category/quantity bridge coverage'
WITH template_scope AS (
    SELECT *
    FROM (VALUES
        (
            'receipt',
            'OKP7MWeEEZe',
            'z0xxGWenaov',
            'wh_category',
            'movement_quantity'
        ),
        (
            'stocktake',
            'c1bnCUk9Ywi',
            'eKCIxhng48k',
            'wh_category_hf',
            'stocktake_balance'
        )
    ) p(
        domain_role,
        activity_uid,
        template_uid,
        category_field,
        source_quantity_context
    )
), source_detail AS (
    SELECT
        p.domain_role,
        p.source_quantity_context,
        ds.uid AS submission_uid,
        ds.assignment_uid,
        ds.template_version_no,
        e.event_id,
        max(COALESCE(ov.code, tc.value_text, tc.value_ref_uid)) FILTER (
            WHERE ce.safe_name = p.category_field
        ) AS source_category_value,
        max(tc.value_number) FILTER (
            WHERE ce.safe_name = 'wh_quantity'
        ) AS quantity_raw,
        max(COALESCE(uom.code, tc.value_text, tc.value_ref_uid)) FILTER (
            WHERE ce.safe_name = 'wh_uom'
        ) AS explicit_uom_value
    FROM template_scope p
    JOIN public.data_submission ds
        ON ds.activity_uid = p.activity_uid
       AND ds.template_uid = p.template_uid
       AND NOT COALESCE(ds.deleted, false)
       AND ds.deleted_at IS NULL
    JOIN public.events e
        ON e.submission_uid = ds.uid
       AND e.activity_uid = ds.activity_uid
       AND e.template_uid = ds.template_uid
       AND e.parent_event_id IS NOT NULL
       AND e.deleted_at IS NULL
    LEFT JOIN public.tall_canonical tc
        ON tc.submission_uid = ds.uid
       AND tc.activity_uid = ds.activity_uid
       AND tc.template_uid = ds.template_uid
       AND tc.instance_key = e.event_id
    LEFT JOIN public.canonical_element ce
        ON ce.id = tc.canonical_element_id
       AND ce.template_uid = tc.template_uid
    LEFT JOIN public.option_value ov
        ON ce.safe_name = p.category_field
       AND tc.value_ref_type = 'Option'
       AND ov.uid = tc.value_ref_uid
    LEFT JOIN public.option_value uom
        ON ce.safe_name = 'wh_uom'
       AND tc.value_ref_type = 'Option'
       AND uom.uid = tc.value_ref_uid
    GROUP BY
        p.domain_role,
        p.source_quantity_context,
        ds.uid,
        ds.assignment_uid,
        ds.template_version_no,
        e.event_id
)
SELECT
    d.domain_role,
    d.source_quantity_context,
    d.source_category_value,
    count(*) AS detail_rows,
    count(DISTINCT d.submission_uid) AS submissions,
    count(DISTINCT d.assignment_uid) AS assignments,
    sum(d.quantity_raw) AS source_quantity,
    count(*) FILTER (WHERE d.quantity_raw IS NULL) AS missing_quantity_rows,
    count(*) FILTER (WHERE d.explicit_uom_value IS NOT NULL)
        AS explicit_uom_rows,
    b.product_key,
    b.product_family,
    b.submitted_unit_key,
    b.base_unit_key,
    b.base_unit_multiplier,
    b.rule_status,
    b.rule_status_reason,
    CASE
        WHEN b.source_category_value IS NULL THEN 'unmapped'
        WHEN b.submitted_unit_key = 'current_convention_unit'
          OR b.base_unit_key = 'current_convention_unit'
            THEN 'mapped_with_placeholder_unit'
        ELSE 'mapped_with_named_physical_unit'
    END AS rtn003_unit_assessment_status
FROM source_detail d
LEFT JOIN supply_work.supply_product_unit_bridge b
    ON b.source_system = 'datarun_public'
   AND b.source_category_value = d.source_category_value
   AND b.source_quantity_context = d.source_quantity_context
GROUP BY
    d.domain_role,
    d.source_quantity_context,
    d.source_category_value,
    b.source_category_value,
    b.product_key,
    b.product_family,
    b.submitted_unit_key,
    b.base_unit_key,
    b.base_unit_multiplier,
    b.rule_status,
    b.rule_status_reason
ORDER BY d.domain_role, d.source_category_value;

\echo 'RTN003-04 fresh source bridge status summary'
WITH template_scope AS (
    SELECT *
    FROM (VALUES
        (
            'receipt',
            'OKP7MWeEEZe',
            'z0xxGWenaov',
            'wh_category',
            'movement_quantity'
        ),
        (
            'stocktake',
            'c1bnCUk9Ywi',
            'eKCIxhng48k',
            'wh_category_hf',
            'stocktake_balance'
        )
    ) p(
        domain_role,
        activity_uid,
        template_uid,
        category_field,
        source_quantity_context
    )
), source_detail AS (
    SELECT
        p.domain_role,
        p.source_quantity_context,
        ds.uid AS submission_uid,
        e.event_id,
        max(COALESCE(ov.code, tc.value_text, tc.value_ref_uid)) FILTER (
            WHERE ce.safe_name = p.category_field
        ) AS source_category_value,
        max(tc.value_number) FILTER (
            WHERE ce.safe_name = 'wh_quantity'
        ) AS quantity_raw
    FROM template_scope p
    JOIN public.data_submission ds
        ON ds.activity_uid = p.activity_uid
       AND ds.template_uid = p.template_uid
       AND NOT COALESCE(ds.deleted, false)
       AND ds.deleted_at IS NULL
    JOIN public.events e
        ON e.submission_uid = ds.uid
       AND e.activity_uid = ds.activity_uid
       AND e.template_uid = ds.template_uid
       AND e.parent_event_id IS NOT NULL
       AND e.deleted_at IS NULL
    LEFT JOIN public.tall_canonical tc
        ON tc.submission_uid = ds.uid
       AND tc.activity_uid = ds.activity_uid
       AND tc.template_uid = ds.template_uid
       AND tc.instance_key = e.event_id
    LEFT JOIN public.canonical_element ce
        ON ce.id = tc.canonical_element_id
       AND ce.template_uid = tc.template_uid
    LEFT JOIN public.option_value ov
        ON ce.safe_name = p.category_field
       AND tc.value_ref_type = 'Option'
       AND ov.uid = tc.value_ref_uid
    GROUP BY
        p.domain_role,
        p.source_quantity_context,
        ds.uid,
        e.event_id
), assessed AS (
    SELECT
        d.*,
        CASE
            WHEN d.source_category_value IS NULL THEN 'missing_category'
            WHEN d.quantity_raw IS NULL THEN 'missing_quantity'
            WHEN b.source_category_value IS NULL THEN 'unmapped'
            WHEN b.submitted_unit_key = 'current_convention_unit'
              OR b.base_unit_key = 'current_convention_unit'
                THEN 'mapped_with_placeholder_unit'
            ELSE 'mapped_with_named_physical_unit'
        END AS assessment_status
    FROM source_detail d
    LEFT JOIN supply_work.supply_product_unit_bridge b
        ON b.source_system = 'datarun_public'
       AND b.source_category_value = d.source_category_value
       AND b.source_quantity_context = d.source_quantity_context
)
SELECT
    domain_role,
    assessment_status,
    count(*) AS detail_rows,
    count(DISTINCT submission_uid) AS submissions,
    count(DISTINCT source_category_value) AS source_categories,
    sum(quantity_raw) AS source_quantity
FROM assessed
GROUP BY domain_role, assessment_status
ORDER BY domain_role, assessment_status;

\echo 'RTN003-05 receipt/stocktake cross-context product and unit comparison'
SELECT
    product_key,
    product_family,
    string_agg(
        source_category_value || ' -> ' || submitted_unit_key
            || ' x' || base_unit_multiplier::text,
        ', ' ORDER BY source_category_value
    ) FILTER (
        WHERE source_quantity_context = 'movement_quantity'
    ) AS receipt_rules,
    string_agg(
        source_category_value || ' -> ' || submitted_unit_key
            || ' x' || base_unit_multiplier::text,
        ', ' ORDER BY source_category_value
    ) FILTER (
        WHERE source_quantity_context = 'stocktake_balance'
    ) AS stocktake_rules,
    count(*) FILTER (
        WHERE submitted_unit_key = 'current_convention_unit'
           OR base_unit_key = 'current_convention_unit'
    ) AS placeholder_unit_rules,
    string_agg(DISTINCT base_unit_key, ', ' ORDER BY base_unit_key)
        AS base_unit_keys
FROM supply_work.supply_product_unit_bridge
WHERE source_system = 'datarun_public'
  AND (
      (
          source_quantity_context = 'movement_quantity'
          AND source_category_value IN (
              'MRDT25', 'DRDT10', 'ARTINJ',
              'ACT20', 'ACT40', 'ACT60', 'ACT80',
              'PMQ15MGTape10Tablets', 'PMQTape10Tablets'
          )
      )
      OR
      (
          source_quantity_context = 'stocktake_balance'
          AND source_category_value IN (
              'mrdt_cassette', 'drdt_cassette',
              'Artesunate_60_mg_ampoule',
              'act20_tape', 'act40_tape',
              'act60_tape', 'act80_tape',
              'Primaquin_15_mg_tablet',
              'Primaquin_7.5_mg_tablet'
          )
      )
  )
GROUP BY product_key, product_family
ORDER BY product_family, product_key;

\echo 'RTN003-06 fresh source versus current routine projection coverage'
WITH fresh_source AS (
    SELECT
        CASE
            WHEN ds.template_uid = 'z0xxGWenaov' THEN 'receipt'
            WHEN ds.template_uid = 'eKCIxhng48k' THEN 'stocktake'
        END AS domain_role,
        count(*) AS fresh_detail_rows,
        count(DISTINCT ds.uid) AS fresh_submissions,
        max(ds.created_date) AS latest_platform_created_at
    FROM public.data_submission ds
    JOIN public.events e
        ON e.submission_uid = ds.uid
       AND e.activity_uid = ds.activity_uid
       AND e.template_uid = ds.template_uid
       AND e.parent_event_id IS NOT NULL
       AND e.deleted_at IS NULL
    JOIN public.canonical_element ce
        ON ce.template_uid = ds.template_uid
       AND ce.safe_name = 'wh_quantity'
    LEFT JOIN public.tall_canonical tc
        ON tc.submission_uid = ds.uid
       AND tc.activity_uid = ds.activity_uid
       AND tc.template_uid = ds.template_uid
       AND tc.instance_key = e.event_id
       AND tc.canonical_element_id = ce.id
    WHERE (
        (ds.activity_uid = 'OKP7MWeEEZe' AND ds.template_uid = 'z0xxGWenaov')
        OR
        (ds.activity_uid = 'c1bnCUk9Ywi' AND ds.template_uid = 'eKCIxhng48k')
    )
      AND NOT COALESCE(ds.deleted, false)
      AND ds.deleted_at IS NULL
    GROUP BY
        CASE
            WHEN ds.template_uid = 'z0xxGWenaov' THEN 'receipt'
            WHEN ds.template_uid = 'eKCIxhng48k' THEN 'stocktake'
        END
), projection AS (
    SELECT
        movement_type AS domain_role,
        count(*) AS projection_rows,
        count(DISTINCT submission_uid) AS projection_submissions,
        count(*) FILTER (
            WHERE product_quantity_status IN ('valid', 'valid_with_warning')
        ) AS projection_eligible_rows,
        count(*) FILTER (
            WHERE submitted_unit_key = 'current_convention_unit'
               OR base_unit_key = 'current_convention_unit'
        ) AS projection_placeholder_unit_rows,
        max(projection_build_timestamp) AS projection_built_at
    FROM supply_work.supply_routine_stock_product_quantity_projection
    GROUP BY movement_type
)
SELECT
    f.domain_role,
    f.fresh_detail_rows,
    f.fresh_submissions,
    p.projection_rows,
    p.projection_submissions,
    f.fresh_detail_rows - COALESCE(p.projection_rows, 0)
        AS fresh_minus_projection_rows,
    p.projection_eligible_rows,
    p.projection_placeholder_unit_rows,
    f.latest_platform_created_at,
    p.projection_built_at
FROM fresh_source f
LEFT JOIN projection p ON p.domain_role = f.domain_role
ORDER BY f.domain_role;

\echo 'RTN003-07 observed product presence by target HF is not applicability'
WITH source_category AS (
    SELECT
        CASE
            WHEN ds.template_uid = 'z0xxGWenaov' THEN 'receipt'
            WHEN ds.template_uid = 'eKCIxhng48k' THEN 'stocktake'
        END AS domain_role,
        CASE
            WHEN ds.template_uid = 'z0xxGWenaov' THEN 'movement_quantity'
            WHEN ds.template_uid = 'eKCIxhng48k' THEN 'stocktake_balance'
        END AS source_quantity_context,
        ds.uid AS submission_uid,
        ds.assignment_uid,
        max(COALESCE(ov.code, tc.value_text, tc.value_ref_uid)) AS category
    FROM public.data_submission ds
    JOIN public.events e
        ON e.submission_uid = ds.uid
       AND e.activity_uid = ds.activity_uid
       AND e.template_uid = ds.template_uid
       AND e.parent_event_id IS NOT NULL
       AND e.deleted_at IS NULL
    JOIN public.tall_canonical tc
        ON tc.submission_uid = ds.uid
       AND tc.activity_uid = ds.activity_uid
       AND tc.template_uid = ds.template_uid
       AND tc.instance_key = e.event_id
    JOIN public.canonical_element ce
        ON ce.id = tc.canonical_element_id
       AND ce.template_uid = tc.template_uid
       AND ce.safe_name = CASE
           WHEN ds.template_uid = 'z0xxGWenaov' THEN 'wh_category'
           WHEN ds.template_uid = 'eKCIxhng48k' THEN 'wh_category_hf'
       END
    LEFT JOIN public.option_value ov
        ON tc.value_ref_type = 'Option'
       AND ov.uid = tc.value_ref_uid
    WHERE (
        (ds.activity_uid = 'OKP7MWeEEZe' AND ds.template_uid = 'z0xxGWenaov')
        OR
        (ds.activity_uid = 'c1bnCUk9Ywi' AND ds.template_uid = 'eKCIxhng48k')
    )
      AND NOT COALESCE(ds.deleted, false)
      AND ds.deleted_at IS NULL
    GROUP BY
        CASE
            WHEN ds.template_uid = 'z0xxGWenaov' THEN 'receipt'
            WHEN ds.template_uid = 'eKCIxhng48k' THEN 'stocktake'
        END,
        CASE
            WHEN ds.template_uid = 'z0xxGWenaov' THEN 'movement_quantity'
            WHEN ds.template_uid = 'eKCIxhng48k' THEN 'stocktake_balance'
        END,
        ds.uid,
        ds.assignment_uid,
        e.event_id
)
SELECT
    s.domain_role,
    b.product_key,
    count(*) AS observed_detail_rows,
    count(DISTINCT s.submission_uid) AS observed_submissions,
    count(DISTINCT tl.target_entity_code) AS observed_target_hfs,
    count(*) FILTER (WHERE tl.target_list_key IS NULL)
        AS rows_without_current_target_scope
FROM source_category s
LEFT JOIN supply_work.supply_product_unit_bridge b
    ON b.source_system = 'datarun_public'
   AND b.source_category_value = s.category
   AND b.source_quantity_context = s.source_quantity_context
LEFT JOIN ref_core.target_list tl
    ON tl.assignment_uid = s.assignment_uid
   AND tl.source_authority_key = CASE
       WHEN s.domain_role = 'receipt' THEN 'supply_routine_receipt_scope'
       WHEN s.domain_role = 'stocktake'
           THEN 'supply_hf_stocktake_reporting_scope'
   END
GROUP BY s.domain_role, b.product_key
ORDER BY s.domain_role, b.product_key;

\echo 'RTN003-08 product applicability authority discovery'
WITH registry_candidate AS (
    SELECT source_authority_key
    FROM ref_core.source_authority_registry
    WHERE lower(concat_ws(
        ' ',
        source_authority_key,
        domain_area,
        authority_slice,
        domain_question,
        source_filter_policy,
        quality_policy
    )) ~ '(product|commodity|medicine|drug|applicab)'
), schema_candidate AS (
    SELECT DISTINCT table_schema, table_name, column_name
    FROM information_schema.columns
    WHERE table_schema IN ('public', 'dims', 'ref_core')
      AND lower(column_name) ~ '(product|commodity|medicine|drug|applicab)'
)
SELECT
    (SELECT count(*) FROM registry_candidate)
        AS source_authority_registry_candidates,
    (
        SELECT string_agg(source_authority_key, ', ' ORDER BY source_authority_key)
        FROM registry_candidate
    ) AS source_authority_keys,
    (SELECT count(*) FROM schema_candidate) AS schema_column_candidates,
    (
        SELECT string_agg(
            table_schema || '.' || table_name || '.' || column_name,
            ', ' ORDER BY table_schema, table_name, column_name
        )
        FROM schema_candidate
    ) AS schema_candidate_columns,
    (
        SELECT count(*)
        FROM ref_core.target_list
        WHERE source_authority_key IN (
            'supply_routine_receipt_scope',
            'supply_hf_stocktake_reporting_scope'
        )
    ) AS current_hf_scope_rows,
    0::bigint AS accepted_hf_product_applicability_rows;

ROLLBACK;
