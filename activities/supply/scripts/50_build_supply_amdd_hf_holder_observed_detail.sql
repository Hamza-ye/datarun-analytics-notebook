-- Build the AMDD HF-holder observed detail candidate.
--
-- Grain:
-- - one active AMDD detail event row with category/quantity source values from
--   the direct HF-holder source lanes:
--   - hf_receipt_902
--   - wh_stocktake_901
--
-- Separation of concerns:
-- - this observed surface owns platform submission/event/tall lineage, source
--   field roles, raw category/quantity/UOM values, observed submission org
--   unit, and source quality status;
-- - it does not own assignment target resolution, org-unit role
--   classification, product/base-unit meaning, movement signs, damaged/expired
--   destruction semantics, closeout, routine reconciliation, or BI output.

CREATE SCHEMA IF NOT EXISTS supply_work;

DROP TABLE IF EXISTS supply_work.supply_amdd_hf_holder_observed_detail;

CREATE TABLE supply_work.supply_amdd_hf_holder_observed_detail AS
WITH template_scope AS (
    SELECT *
    FROM (
        VALUES
            (
                'hf_holder_receipt',
                'holder_receive_candidate',
                'JD0PHjVL1r5',
                'z0xxGWenaov',
                'movement_quantity'
            ),
            (
                'hf_holder_stocktake',
                'holder_stock_snapshot_candidate',
                'JD0PHjVL1r5',
                'QBVcGxiko2q',
                'stocktake_balance'
            )
    ) AS v(
        amdd_holder_lane,
        stock_effect_candidate,
        activity_uid,
        template_uid,
        source_quantity_context
    )
),
field_role AS (
    SELECT
        ts.amdd_holder_lane,
        ts.stock_effect_candidate,
        ts.activity_uid,
        ts.template_uid,
        ts.source_quantity_context,
        ce.id AS canonical_element_id,
        ce.safe_name,
        ce.canonical_path,
        ce.data_type,
        ce.semantic_type,
        ce.parent_repeat_id,
        CASE
            WHEN ce.safe_name = 'wh_category' THEN 'category'
            WHEN ce.safe_name = 'wh_quantity' THEN 'quantity'
            WHEN ce.safe_name = 'wh_uom' THEN 'uom'
            WHEN ce.safe_name = 'dateonly' THEN 'source_business_date'
            WHEN ce.safe_name = 'wh_voucherdate' THEN 'voucher_date'
            WHEN ce.safe_name = 'wh_entry_type' THEN 'stocktake_context'
        END AS field_role
    FROM template_scope ts
    JOIN public.canonical_element ce
        ON ce.template_uid = ts.template_uid
    WHERE ce.safe_name IN (
        'wh_category',
        'wh_quantity',
        'wh_uom',
        'dateonly',
        'wh_voucherdate',
        'wh_entry_type'
    )
),
active_event AS (
    SELECT
        'datarun_public'::text AS source_system,
        'public.events+public.tall_canonical'::text AS source_layer,
        ts.amdd_holder_lane,
        ts.stock_effect_candidate,
        ts.source_quantity_context,
        ds.activity_uid,
        act.code AS activity_code,
        act.name AS activity_name,
        ds.template_uid,
        dt.code AS template_code,
        dt.name AS template_name,
        ds.uid AS submission_uid,
        ds.status AS submission_status,
        ds.created_date AS submission_created_date,
        ds.last_modified_date AS submission_last_modified_date,
        ds.template_version_uid,
        ds.template_version_no,
        ds.assignment_uid,
        ds.team_uid AS submitting_team_uid,
        ds.team_code AS submitting_team_code,
        ds.org_unit_uid AS observed_org_unit_uid,
        ds.org_unit_code AS observed_org_unit_code,
        ds.org_unit_name AS observed_org_unit_name,
        e.event_id,
        e.parent_event_id,
        e.event_type,
        e.created_at AS event_created_at,
        CASE
            WHEN e.parent_event_id IS NULL THEN 'root'
            ELSE 'detail'
        END AS row_role
    FROM public.data_submission ds
    JOIN template_scope ts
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
ranked_value AS (
    SELECT
        ae.*,
        fr.field_role,
        fr.canonical_element_id,
        fr.safe_name,
        fr.canonical_path,
        fr.data_type,
        fr.semantic_type,
        tc.tall_id,
        tc.value_text,
        tc.value_number,
        tc.value_bool,
        tc.value_json,
        tc.value_ref_type,
        tc.value_ref_uid,
        ov.code AS option_code,
        ov.name AS option_name,
        row_number() OVER (
            PARTITION BY ae.event_id, fr.field_role
            ORDER BY tc.tall_id DESC
        ) AS value_rank,
        count(*) OVER (
            PARTITION BY ae.event_id, fr.field_role
        ) AS source_value_count
    FROM active_event ae
    JOIN field_role fr
        ON fr.activity_uid = ae.activity_uid
       AND fr.template_uid = ae.template_uid
    JOIN public.tall_canonical tc
        ON tc.submission_uid = ae.submission_uid
       AND tc.activity_uid = ae.activity_uid
       AND tc.template_uid = ae.template_uid
       AND tc.instance_key = ae.event_id
       AND tc.canonical_element_id = fr.canonical_element_id
    LEFT JOIN public.option_value ov
        ON tc.value_ref_type = 'Option'
       AND ov.uid = tc.value_ref_uid
),
root_context AS (
    SELECT
        submission_uid,
        max(tall_id) FILTER (
            WHERE field_role = 'source_business_date'
        ) AS source_business_date_tall_id,
        max(value_text) FILTER (
            WHERE field_role = 'source_business_date'
        ) AS source_business_date_text,
        max(canonical_element_id) FILTER (
            WHERE field_role = 'source_business_date'
        ) AS source_business_date_canonical_element_id,
        max(canonical_path) FILTER (
            WHERE field_role = 'source_business_date'
        ) AS source_business_date_canonical_path,
        max(tall_id) FILTER (
            WHERE field_role = 'voucher_date'
        ) AS voucher_date_tall_id,
        max(value_text) FILTER (
            WHERE field_role = 'voucher_date'
        ) AS voucher_date_text,
        max(canonical_element_id) FILTER (
            WHERE field_role = 'voucher_date'
        ) AS voucher_date_canonical_element_id,
        max(canonical_path) FILTER (
            WHERE field_role = 'voucher_date'
        ) AS voucher_date_canonical_path,
        max(tall_id) FILTER (
            WHERE field_role = 'stocktake_context'
        ) AS stocktake_context_tall_id,
        max(value_text) FILTER (
            WHERE field_role = 'stocktake_context'
        ) AS stocktake_context_value,
        max(value_ref_uid) FILTER (
            WHERE field_role = 'stocktake_context'
        ) AS stocktake_context_ref_uid,
        max(option_code) FILTER (
            WHERE field_role = 'stocktake_context'
        ) AS stocktake_context_option_code,
        max(source_value_count) FILTER (
            WHERE field_role = 'stocktake_context'
        ) AS stocktake_context_value_count
    FROM ranked_value
    WHERE row_role = 'root'
      AND value_rank = 1
    GROUP BY submission_uid
),
detail_pivot AS (
    SELECT
        ae.source_system,
        ae.source_layer,
        'public.events:' || ae.event_id AS source_row_id,
        ae.amdd_holder_lane,
        ae.stock_effect_candidate,
        ae.source_quantity_context,
        ae.activity_uid,
        ae.activity_code,
        ae.activity_name,
        ae.template_uid,
        ae.template_code,
        ae.template_name,
        ae.submission_uid,
        ae.submission_status,
        ae.submission_created_date,
        ae.submission_last_modified_date,
        ae.template_version_uid,
        ae.template_version_no,
        ae.assignment_uid,
        ae.submitting_team_uid,
        ae.submitting_team_code,
        ae.observed_org_unit_uid,
        ae.observed_org_unit_code,
        ae.observed_org_unit_name,
        ae.event_id,
        ae.parent_event_id,
        ae.event_type,
        ae.event_created_at,
        max(rv.tall_id) FILTER (
            WHERE rv.field_role = 'category' AND rv.value_rank = 1
        ) AS source_category_tall_id,
        max(rv.canonical_element_id) FILTER (
            WHERE rv.field_role = 'category' AND rv.value_rank = 1
        ) AS source_category_canonical_element_id,
        max(rv.canonical_path) FILTER (
            WHERE rv.field_role = 'category' AND rv.value_rank = 1
        ) AS source_category_canonical_path,
        max(rv.value_text) FILTER (
            WHERE rv.field_role = 'category' AND rv.value_rank = 1
        ) AS source_category_value,
        max(rv.value_ref_type) FILTER (
            WHERE rv.field_role = 'category' AND rv.value_rank = 1
        ) AS source_category_ref_type,
        max(rv.value_ref_uid) FILTER (
            WHERE rv.field_role = 'category' AND rv.value_rank = 1
        ) AS source_category_ref_uid,
        max(rv.option_code) FILTER (
            WHERE rv.field_role = 'category' AND rv.value_rank = 1
        ) AS source_category_option_code,
        max(rv.option_name) FILTER (
            WHERE rv.field_role = 'category' AND rv.value_rank = 1
        ) AS source_category_option_name,
        max(rv.source_value_count) FILTER (
            WHERE rv.field_role = 'category' AND rv.value_rank = 1
        ) AS source_category_value_count,
        max(rv.tall_id) FILTER (
            WHERE rv.field_role = 'quantity' AND rv.value_rank = 1
        ) AS quantity_tall_id,
        max(rv.canonical_element_id) FILTER (
            WHERE rv.field_role = 'quantity' AND rv.value_rank = 1
        ) AS quantity_canonical_element_id,
        max(rv.canonical_path) FILTER (
            WHERE rv.field_role = 'quantity' AND rv.value_rank = 1
        ) AS quantity_canonical_path,
        max(rv.value_text) FILTER (
            WHERE rv.field_role = 'quantity' AND rv.value_rank = 1
        ) AS quantity_raw_text,
        max(rv.value_number) FILTER (
            WHERE rv.field_role = 'quantity' AND rv.value_rank = 1
        ) AS quantity_raw_number,
        max(rv.source_value_count) FILTER (
            WHERE rv.field_role = 'quantity' AND rv.value_rank = 1
        ) AS quantity_source_value_count,
        max(rv.tall_id) FILTER (
            WHERE rv.field_role = 'uom' AND rv.value_rank = 1
        ) AS uom_tall_id,
        max(rv.canonical_element_id) FILTER (
            WHERE rv.field_role = 'uom' AND rv.value_rank = 1
        ) AS uom_canonical_element_id,
        max(rv.canonical_path) FILTER (
            WHERE rv.field_role = 'uom' AND rv.value_rank = 1
        ) AS uom_canonical_path,
        max(rv.value_text) FILTER (
            WHERE rv.field_role = 'uom' AND rv.value_rank = 1
        ) AS uom_value_text,
        max(rv.value_ref_uid) FILTER (
            WHERE rv.field_role = 'uom' AND rv.value_rank = 1
        ) AS uom_value_ref_uid,
        max(rv.option_code) FILTER (
            WHERE rv.field_role = 'uom' AND rv.value_rank = 1
        ) AS uom_option_code,
        max(rv.option_name) FILTER (
            WHERE rv.field_role = 'uom' AND rv.value_rank = 1
        ) AS uom_option_name,
        max(rv.source_value_count) FILTER (
            WHERE rv.field_role = 'uom' AND rv.value_rank = 1
        ) AS uom_source_value_count
    FROM active_event ae
    LEFT JOIN ranked_value rv
        ON rv.event_id = ae.event_id
       AND rv.field_role IN ('category', 'quantity', 'uom')
    WHERE ae.row_role = 'detail'
    GROUP BY
        ae.source_system,
        ae.source_layer,
        ae.amdd_holder_lane,
        ae.stock_effect_candidate,
        ae.source_quantity_context,
        ae.activity_uid,
        ae.activity_code,
        ae.activity_name,
        ae.template_uid,
        ae.template_code,
        ae.template_name,
        ae.submission_uid,
        ae.submission_status,
        ae.submission_created_date,
        ae.submission_last_modified_date,
        ae.template_version_uid,
        ae.template_version_no,
        ae.assignment_uid,
        ae.submitting_team_uid,
        ae.submitting_team_code,
        ae.observed_org_unit_uid,
        ae.observed_org_unit_code,
        ae.observed_org_unit_name,
        ae.event_id,
        ae.parent_event_id,
        ae.event_type,
        ae.event_created_at
),
with_context AS (
    SELECT
        dp.*,
        rc.source_business_date_tall_id,
        rc.source_business_date_text,
        CASE
            WHEN rc.source_business_date_text ~ '^[0-9]{4}-[0-9]{2}-[0-9]{2}'
                THEN rc.source_business_date_text::date
            ELSE NULL::date
        END AS source_business_date,
        rc.source_business_date_canonical_element_id,
        rc.source_business_date_canonical_path,
        rc.voucher_date_tall_id,
        rc.voucher_date_text,
        CASE
            WHEN rc.voucher_date_text ~ '^[0-9]{4}-[0-9]{2}-[0-9]{2}'
                THEN rc.voucher_date_text::date
            ELSE NULL::date
        END AS voucher_date,
        rc.voucher_date_canonical_element_id,
        rc.voucher_date_canonical_path,
        rc.stocktake_context_tall_id,
        rc.stocktake_context_value,
        rc.stocktake_context_ref_uid,
        rc.stocktake_context_option_code,
        rc.stocktake_context_value_count,
        CASE
            WHEN dp.source_category_value IS NULL THEN 'missing_category'
            WHEN COALESCE(dp.source_category_value_count, 0) > 1
                THEN 'duplicate_category_source_values'
            ELSE 'category_present'
        END AS category_quality_flag,
        CASE
            WHEN dp.quantity_raw_number IS NULL THEN 'missing_quantity'
            WHEN COALESCE(dp.quantity_source_value_count, 0) > 1
                THEN 'duplicate_quantity_source_values'
            ELSE 'quantity_parsed'
        END AS quantity_quality_flag,
        CASE
            WHEN dp.uom_value_text IS NOT NULL
              OR dp.uom_value_ref_uid IS NOT NULL THEN true
            ELSE false
        END AS explicit_uom_observed_flag
    FROM detail_pivot dp
    LEFT JOIN root_context rc
        ON rc.submission_uid = dp.submission_uid
)
SELECT
    md5(
        'supply_amdd_hf_holder_observed_detail:'
        || source_system || ':' || event_id
    ) AS amdd_hf_holder_observed_detail_key,
    'observed_work_candidate'::text AS surface_lane,
    source_system,
    source_layer,
    source_row_id,
    amdd_holder_lane,
    stock_effect_candidate,
    source_quantity_context,
    activity_uid,
    activity_code,
    activity_name,
    template_uid,
    template_code,
    template_name,
    submission_uid,
    submission_status,
    submission_created_date,
    submission_last_modified_date,
    template_version_uid,
    template_version_no,
    assignment_uid,
    submitting_team_uid,
    submitting_team_code,
    observed_org_unit_uid,
    observed_org_unit_code,
    observed_org_unit_name,
    event_id,
    parent_event_id,
    event_type,
    event_created_at,
    source_business_date_tall_id,
    source_business_date_text,
    source_business_date,
    source_business_date_canonical_element_id,
    source_business_date_canonical_path,
    voucher_date_tall_id,
    voucher_date_text,
    voucher_date,
    voucher_date_canonical_element_id,
    voucher_date_canonical_path,
    stocktake_context_tall_id,
    stocktake_context_value,
    stocktake_context_ref_uid,
    stocktake_context_option_code,
    stocktake_context_value_count,
    source_category_tall_id,
    source_category_canonical_element_id,
    source_category_canonical_path,
    source_category_value,
    source_category_ref_type,
    source_category_ref_uid,
    source_category_option_code,
    source_category_option_name,
    source_category_value_count,
    quantity_tall_id,
    quantity_canonical_element_id,
    quantity_canonical_path,
    quantity_raw_text,
    quantity_raw_number,
    quantity_source_value_count,
    uom_tall_id,
    uom_canonical_element_id,
    uom_canonical_path,
    uom_value_text,
    uom_value_ref_uid,
    uom_option_code,
    uom_option_name,
    uom_source_value_count,
    explicit_uom_observed_flag,
    category_quality_flag,
    quantity_quality_flag,
    CASE
        WHEN category_quality_flag = 'category_present'
         AND quantity_quality_flag = 'quantity_parsed'
            THEN 'valid'
        ELSE 'source_value_warning'
    END AS observed_detail_status,
    now() AS observed_detail_build_timestamp
FROM with_context
WHERE source_category_value IS NOT NULL
   OR quantity_raw_number IS NOT NULL;

CREATE UNIQUE INDEX supply_amdd_hf_holder_observed_detail_key_idx
    ON supply_work.supply_amdd_hf_holder_observed_detail (
        amdd_hf_holder_observed_detail_key
    );

CREATE INDEX supply_amdd_hf_holder_observed_detail_lane_idx
    ON supply_work.supply_amdd_hf_holder_observed_detail (
        amdd_holder_lane,
        observed_detail_status
    );

CREATE INDEX supply_amdd_hf_holder_observed_detail_submission_idx
    ON supply_work.supply_amdd_hf_holder_observed_detail (submission_uid);

CREATE INDEX supply_amdd_hf_holder_observed_detail_org_product_src_idx
    ON supply_work.supply_amdd_hf_holder_observed_detail (
        observed_org_unit_uid,
        source_category_value,
        source_business_date
    );

COMMENT ON TABLE supply_work.supply_amdd_hf_holder_observed_detail IS
    'AMDD direct HF-holder observed detail candidate for hf_receipt_902 and wh_stocktake_901. Source-faithful event/detail rows with raw category, quantity, UOM, observed org unit, and source quality. Not product/base-unit meaning, holder role authority, movement signs, damaged/expired destruction, closeout, routine reconciliation, ledger, or BI.';
