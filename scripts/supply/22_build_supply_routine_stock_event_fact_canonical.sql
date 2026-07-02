-- Build the canonical-source version of the routine supply stock event fact.
--
-- This is the active observed-work source for routine receipt/stocktake MVP
-- work. The legacy JSON-backed supply_regular_stock_event_fact is closed as a
-- removal-bound historical artifact and must not be used as an input.

CREATE SCHEMA IF NOT EXISTS supply_work;

DROP TABLE IF EXISTS supply_work.supply_routine_stock_event_fact_canonical;
DROP TABLE IF EXISTS supply_work.supply_regular_stock_event_fact_canonical_trial;
DROP TABLE IF EXISTS supply_work.supply_regular_stock_canonical_value_projection;
DROP TABLE IF EXISTS supply_work.routine_stock_canonical_value_projection_stage;

CREATE TEMP TABLE routine_stock_canonical_value_projection_stage AS
WITH field_dictionary AS (
    SELECT
        CASE ce.template_uid
            WHEN 'z0xxGWenaov' THEN 'receipt'
            WHEN 'eKCIxhng48k' THEN 'stocktake'
        END AS movement_type,
        CASE
            WHEN ce.template_uid = 'z0xxGWenaov' AND ce.safe_name = 'dateonly'
                THEN 'business_date'
            WHEN ce.template_uid = 'z0xxGWenaov' AND ce.safe_name = 'wh_vouchernumber'
                THEN 'receipt_voucher_number'
            WHEN ce.template_uid = 'z0xxGWenaov' AND ce.safe_name = 'wh_category'
                THEN 'commodity'
            WHEN ce.template_uid = 'z0xxGWenaov' AND ce.safe_name = 'wh_quantity'
                THEN 'quantity'
            WHEN ce.template_uid = 'eKCIxhng48k' AND ce.safe_name = 'dateonly'
                THEN 'business_date'
            WHEN ce.template_uid = 'eKCIxhng48k' AND ce.safe_name = 'wh_category_hf'
                THEN 'commodity'
            WHEN ce.template_uid = 'eKCIxhng48k' AND ce.safe_name = 'wh_quantity'
                THEN 'quantity'
            WHEN ce.template_uid = 'eKCIxhng48k' AND ce.safe_name = 'consumed_quantity'
                THEN 'consumed_quantity'
        END AS field_role,
        ce.id AS canonical_element_id,
        ce.template_uid,
        ce.safe_name,
        ce.canonical_path,
        ce.data_type,
        ce.semantic_type,
        ce.parent_repeat_id
    FROM public.canonical_element ce
    WHERE (ce.template_uid, ce.safe_name) IN (
        ('z0xxGWenaov', 'dateonly'),
        ('z0xxGWenaov', 'wh_vouchernumber'),
        ('z0xxGWenaov', 'wh_category'),
        ('z0xxGWenaov', 'wh_quantity'),
        ('eKCIxhng48k', 'dateonly'),
        ('eKCIxhng48k', 'wh_category_hf'),
        ('eKCIxhng48k', 'wh_quantity'),
        ('eKCIxhng48k', 'consumed_quantity')
    )
),
ranked_values AS (
    SELECT
        'datarun_public'::text AS source_system,
        'public.tall_canonical'::text AS source_layer,
        fd.movement_type,
        fd.field_role,
        fd.canonical_element_id,
        fd.template_uid,
        fd.safe_name,
        fd.canonical_path,
        fd.data_type,
        fd.semantic_type,
        fd.parent_repeat_id,
        tc.tall_id,
        tc.activity_uid,
        tc.template_version_uid,
        tc.submission_uid,
        tc.submission_id,
        tc.assignment_uid,
        tc.team_uid,
        tc.org_unit_uid,
        tc.instance_key,
        tc.parent_instance_id,
        tc.repeat_instance_id,
        tc.repeat_index,
        tc.element_path,
        tc.value_text,
        tc.value_number,
        tc.value_bool,
        tc.value_json,
        tc.value_ref_type,
        tc.value_ref_uid,
        ov.uid AS option_uid,
        ov.code AS option_code,
        ov.name AS option_name,
        count(*) OVER (
            PARTITION BY
                tc.submission_uid,
                tc.instance_key,
                fd.movement_type,
                fd.field_role
        ) AS source_value_count,
        row_number() OVER (
            PARTITION BY
                tc.submission_uid,
                tc.instance_key,
                fd.movement_type,
                fd.field_role
            ORDER BY tc.tall_id DESC
        ) AS source_value_rank
    FROM public.tall_canonical tc
    JOIN field_dictionary fd
        ON fd.canonical_element_id = tc.canonical_element_id
    LEFT JOIN public.option_value ov
        ON tc.value_ref_type = 'Option'
       AND ov.uid = tc.value_ref_uid
    WHERE (tc.activity_uid, tc.template_uid) IN (
        ('OKP7MWeEEZe', 'z0xxGWenaov'),
        ('c1bnCUk9Ywi', 'eKCIxhng48k')
    )
)
SELECT
    source_system,
    source_layer,
    movement_type,
    field_role,
    canonical_element_id,
    template_uid,
    safe_name,
    canonical_path,
    data_type,
    semantic_type,
    parent_repeat_id,
    tall_id,
    activity_uid,
    template_version_uid,
    submission_uid,
    submission_id,
    assignment_uid,
    team_uid,
    org_unit_uid,
    instance_key,
    parent_instance_id,
    repeat_instance_id,
    repeat_index,
    element_path,
    value_text,
    value_number,
    value_bool,
    value_json,
    value_ref_type,
    value_ref_uid,
    option_uid,
    option_code,
    option_name,
    source_value_count
FROM ranked_values
WHERE source_value_rank = 1;

CREATE INDEX routine_stock_canon_proj_stage_instance_field_idx
    ON routine_stock_canonical_value_projection_stage
    (submission_uid, instance_key, movement_type, field_role);

CREATE INDEX routine_stock_canon_proj_stage_field_idx
    ON routine_stock_canonical_value_projection_stage
    (movement_type, field_role, canonical_element_id);

ANALYZE routine_stock_canonical_value_projection_stage;

CREATE TABLE supply_work.supply_routine_stock_event_fact_canonical AS
WITH selected_events AS (
    SELECT
        e.event_id,
        e.team_uid,
        e.created_at,
        e.created_by,
        e.deleted_at,
        e.event_type,
        e.start_time,
        e.updated_at,
        e.event_ce_id,
        e.activity_uid,
        e.org_unit_uid,
        e.template_uid,
        e.submission_id,
        e.assignment_uid,
        e.submission_uid,
        e.parent_event_id,
        e.last_modified_by,
        e.submission_serial,
        e.submission_creation_time,
        COALESCE(e.parent_event_id, e.event_id) AS root_event_id,
        CASE
            WHEN e.parent_event_id IS NULL THEN 'root'
            ELSE 'detail'
        END AS row_role,
        CASE e.activity_uid
            WHEN 'OKP7MWeEEZe' THEN 'receipt'
            WHEN 'c1bnCUk9Ywi' THEN 'stocktake'
        END AS movement_type,
        CASE e.activity_uid
            WHEN 'OKP7MWeEEZe' THEN 'pivot.fact_hf_receipt_902'
            WHEN 'c1bnCUk9Ywi' THEN 'pivot.fact_wh_stocktake_hf_901'
        END AS pivot_reference_table
    FROM public.events e
    WHERE (e.activity_uid, e.template_uid) IN (
        ('OKP7MWeEEZe', 'z0xxGWenaov'),
        ('c1bnCUk9Ywi', 'eKCIxhng48k')
    )
      AND e.deleted_at IS NULL
),
event_submission AS (
    SELECT
        se.*,
        ds.id AS data_submission_id,
        ds.status AS submission_status,
        COALESCE(ds.deleted, false) AS submission_deleted,
        ds.team_uid AS submission_team_uid,
        ds.team_code AS submission_team_code,
        ds.org_unit_uid AS submission_org_unit_uid,
        ds.org_unit_code AS submission_org_unit_code,
        ds.org_unit_name AS submission_org_unit_name,
        ds.created_date AS submission_created_date,
        ds.start_entry_time AS submission_start_entry_time,
        ds.finished_entry_time AS submission_finished_entry_time,
        ds.last_modified_date AS submission_last_modified_date,
        ds.template_version_no AS submission_template_version_no,
        ds.template_version_uid AS submission_template_version_uid
    FROM selected_events se
    JOIN public.data_submission ds
        ON ds.uid = se.submission_uid
       AND ds.activity_uid = se.activity_uid
       AND ds.template_uid = se.template_uid
    WHERE COALESCE(ds.deleted, false) = false
      AND ds.deleted_at IS NULL
),
form_values AS (
    SELECT
        es.*,
        dt.code AS template_code,
        dt.name AS template_name,
        root_date.value_text AS business_date_raw,
        root_date.tall_id AS business_date_tall_id,
        root_date.source_layer AS business_date_source_layer,
        root_date.canonical_element_id AS business_date_canonical_element_id,
        root_date.canonical_path AS business_date_canonical_path,
        root_date.source_value_count AS business_date_source_value_count,
        root_voucher.value_text AS receipt_voucher_number_raw,
        root_voucher.value_number AS receipt_voucher_number,
        root_voucher.tall_id AS receipt_voucher_tall_id,
        root_voucher.source_layer AS receipt_voucher_source_layer,
        root_voucher.canonical_element_id AS receipt_voucher_canonical_element_id,
        root_voucher.canonical_path AS receipt_voucher_canonical_path,
        root_voucher.source_value_count AS receipt_voucher_source_value_count,
        detail_commodity.tall_id AS commodity_tall_id,
        detail_commodity.source_layer AS commodity_source_layer,
        detail_commodity.canonical_element_id AS commodity_canonical_element_id,
        detail_commodity.canonical_path AS commodity_canonical_path,
        detail_commodity.value_text AS commodity_value_text,
        detail_commodity.value_ref_type AS commodity_value_ref_type,
        detail_commodity.value_ref_uid AS commodity_value_ref_uid,
        detail_commodity.option_uid AS commodity_option_uid,
        detail_commodity.option_code AS commodity_option_code,
        detail_commodity.option_name AS commodity_option_name,
        COALESCE(
            detail_commodity.option_code,
            detail_commodity.value_text,
            detail_commodity.value_ref_uid
        ) AS commodity_raw_code,
        detail_commodity.repeat_index AS detail_index,
        detail_commodity.parent_instance_id AS detail_parent_event_id,
        detail_commodity.repeat_instance_id AS detail_repeat_instance_id,
        detail_commodity.source_value_count AS commodity_source_value_count,
        detail_quantity.tall_id AS quantity_tall_id,
        detail_quantity.source_layer AS quantity_source_layer,
        detail_quantity.canonical_element_id AS quantity_canonical_element_id,
        detail_quantity.canonical_path AS quantity_canonical_path,
        detail_quantity.value_text AS quantity_raw_text,
        detail_quantity.value_number AS quantity_raw_number,
        detail_quantity.source_value_count AS quantity_source_value_count,
        detail_consumed.tall_id AS consumed_quantity_tall_id,
        detail_consumed.source_layer AS consumed_quantity_source_layer,
        detail_consumed.canonical_element_id AS consumed_quantity_canonical_element_id,
        detail_consumed.canonical_path AS consumed_quantity_canonical_path,
        detail_consumed.value_text AS consumed_quantity_raw_text,
        detail_consumed.value_number AS consumed_quantity_raw_number,
        detail_consumed.source_value_count AS consumed_quantity_source_value_count
    FROM event_submission es
    LEFT JOIN public.data_template dt
        ON dt.uid = es.template_uid
    LEFT JOIN routine_stock_canonical_value_projection_stage root_date
        ON root_date.submission_uid = es.submission_uid
       AND root_date.instance_key = es.root_event_id
       AND root_date.movement_type = es.movement_type
       AND root_date.field_role = 'business_date'
    LEFT JOIN routine_stock_canonical_value_projection_stage root_voucher
        ON root_voucher.submission_uid = es.submission_uid
       AND root_voucher.instance_key = es.root_event_id
       AND root_voucher.movement_type = es.movement_type
       AND root_voucher.field_role = 'receipt_voucher_number'
    LEFT JOIN routine_stock_canonical_value_projection_stage detail_commodity
        ON es.row_role = 'detail'
       AND detail_commodity.submission_uid = es.submission_uid
       AND detail_commodity.instance_key = es.event_id
       AND detail_commodity.movement_type = es.movement_type
       AND detail_commodity.field_role = 'commodity'
    LEFT JOIN routine_stock_canonical_value_projection_stage detail_quantity
        ON es.row_role = 'detail'
       AND detail_quantity.submission_uid = es.submission_uid
       AND detail_quantity.instance_key = es.event_id
       AND detail_quantity.movement_type = es.movement_type
       AND detail_quantity.field_role = 'quantity'
    LEFT JOIN routine_stock_canonical_value_projection_stage detail_consumed
        ON es.row_role = 'detail'
       AND detail_consumed.submission_uid = es.submission_uid
       AND detail_consumed.instance_key = es.event_id
       AND detail_consumed.movement_type = es.movement_type
       AND detail_consumed.field_role = 'consumed_quantity'
),
parsed_values AS (
    SELECT
        fv.*,
        CASE
            WHEN substring(fv.business_date_raw FROM 1 FOR 10) ~ '^\d{4}-\d{2}-\d{2}$'
                THEN substring(fv.business_date_raw FROM 1 FOR 10)::date
        END AS business_date,
        CASE
            WHEN fv.quantity_raw_number IS NOT NULL THEN fv.quantity_raw_number
            WHEN fv.quantity_raw_text ~ '^-?[0-9]+(\.[0-9]+)?$'
                THEN fv.quantity_raw_text::numeric
        END AS quantity_raw,
        CASE
            WHEN fv.consumed_quantity_raw_number IS NOT NULL THEN fv.consumed_quantity_raw_number
            WHEN fv.consumed_quantity_raw_text ~ '^-?[0-9]+(\.[0-9]+)?$'
                THEN fv.consumed_quantity_raw_text::numeric
        END AS consumed_quantity_raw
    FROM form_values fv
),
mapped_values AS (
    SELECT
        pv.*,
        date_trunc('month', pv.business_date)::date AS business_month,
        -- Raw commodity strings are source values from known fields. They are
        -- normalized here for the MVP projection only; durable product identity
        -- should move behind an explicit product bridge/reference table.
        CASE
            WHEN pv.commodity_raw_code IN ('MRDT25', 'mrdt_cassette') THEN 'mrdt'
            WHEN pv.commodity_raw_code IN ('DRDT10', 'drdt_cassette') THEN 'drdt'
            WHEN pv.commodity_raw_code IN ('ACT20', 'act20_tape') THEN 'act20'
            WHEN pv.commodity_raw_code IN ('ACT40', 'act40_tape') THEN 'act40'
            WHEN pv.commodity_raw_code IN ('ACT60', 'act60_tape') THEN 'act60'
            WHEN pv.commodity_raw_code IN ('ACT80', 'act80_tape') THEN 'act80'
            WHEN pv.commodity_raw_code IN ('PMQ15MGTape10Tablets', 'Primaquin_15_mg_tablet')
                THEN 'primaquine_15mg'
            WHEN pv.commodity_raw_code IN ('PMQTape10Tablets', 'Primaquin_7.5_mg_tablet')
                THEN 'primaquine_other_or_7_5mg'
            WHEN pv.commodity_raw_code IN ('ARTINJ', 'Artesunate_60_mg_ampoule')
                THEN 'artesunate_injection'
            WHEN pv.commodity_raw_code IS NULL THEN NULL
            ELSE 'other_or_unknown'
        END AS commodity_key,
        CASE
            WHEN pv.commodity_raw_code IN ('MRDT25', 'mrdt_cassette') THEN 'mRDT'
            WHEN pv.commodity_raw_code IN ('DRDT10', 'drdt_cassette') THEN 'dRDT'
            WHEN pv.commodity_raw_code IN ('ACT20', 'act20_tape', 'ACT40', 'act40_tape',
                                           'ACT60', 'act60_tape', 'ACT80', 'act80_tape')
                THEN 'ACT'
            WHEN pv.commodity_raw_code IN ('PMQ15MGTape10Tablets', 'PMQTape10Tablets',
                                           'Primaquin_15_mg_tablet', 'Primaquin_7.5_mg_tablet')
                THEN 'primaquine'
            WHEN pv.commodity_raw_code IN ('ARTINJ', 'Artesunate_60_mg_ampoule')
                THEN 'artesunate_injection'
            WHEN pv.commodity_raw_code IS NULL THEN NULL
            ELSE 'other_or_unknown'
        END AS commodity_family,
        CASE
            WHEN pv.quantity_raw IS NULL THEN NULL
            WHEN pv.commodity_raw_code = 'MRDT25' THEN pv.quantity_raw * 25
            WHEN pv.commodity_raw_code = 'DRDT10' THEN pv.quantity_raw * 10
            ELSE pv.quantity_raw
        END AS quantity_convention_units,
        CASE
            WHEN pv.row_role = 'root' THEN 'ROOT_ROW'
            WHEN pv.commodity_tall_id IS NULL OR pv.quantity_tall_id IS NULL
                THEN 'MISSING_CANONICAL_VALUE'
            WHEN pv.commodity_raw_code IN ('MRDT25', 'DRDT10') THEN 'receipt_pack_count_converted_by_code_convention'
            WHEN pv.commodity_raw_code IN ('mrdt_cassette', 'drdt_cassette') THEN 'stocktake_cassette_or_test_units_by_convention'
            WHEN pv.commodity_raw_code IS NULL THEN 'MISSING_COMMODITY'
            ELSE 'not_normalized_no_explicit_uom'
        END AS quantity_normalization_status
    FROM parsed_values pv
),
quality_values AS (
    SELECT
        mv.*,
        CASE
            WHEN mv.row_role = 'root' THEN 'ROOT_ROW'
            WHEN mv.commodity_tall_id IS NOT NULL AND mv.quantity_tall_id IS NOT NULL THEN 'OK'
            ELSE 'MISSING_CANONICAL_VALUE'
        END AS detail_payload_quality_flag,
        CASE
            WHEN mv.business_date_raw IS NULL OR btrim(mv.business_date_raw) = '' THEN 'BLANK'
            WHEN mv.business_date IS NULL THEN 'UNPARSEABLE'
            WHEN mv.business_date > CURRENT_DATE THEN 'FUTURE_DATE'
            WHEN mv.business_date < DATE '2025-01-01' THEN 'PRE_2025_DATE'
            WHEN mv.submission_created_date IS NOT NULL
                 AND abs(mv.business_date - mv.submission_created_date::date) > 45 THEN 'FAR_FROM_CREATED_DATE'
            ELSE 'OK'
        END AS business_date_quality_flag,
        CASE
            WHEN mv.business_date IS NOT NULL AND mv.submission_created_date IS NOT NULL
                THEN mv.business_date - mv.submission_created_date::date
        END AS business_date_submission_created_day_diff,
        CASE
            WHEN mv.row_role = 'root' THEN 'ROOT_ROW'
            WHEN mv.quantity_tall_id IS NULL THEN 'MISSING_CANONICAL_VALUE'
            WHEN mv.quantity_raw_text IS NULL OR btrim(mv.quantity_raw_text) = '' THEN 'BLANK'
            WHEN mv.quantity_raw IS NULL THEN 'UNPARSEABLE'
            ELSE 'OK'
        END AS quantity_quality_flag,
        CASE
            WHEN mv.row_role = 'root' THEN 'ROOT_ROW'
            WHEN mv.commodity_tall_id IS NULL THEN 'MISSING_CANONICAL_VALUE'
            WHEN mv.commodity_raw_code IS NULL OR btrim(mv.commodity_raw_code) = '' THEN 'BLANK'
            WHEN mv.commodity_key = 'other_or_unknown' THEN 'UNKNOWN'
            ELSE 'OK'
        END AS commodity_quality_flag
    FROM mapped_values mv
),
routine_assignment_scope AS (
    SELECT
        r.activity_uid || ':' || r.assignment_uid AS assignment_scope_key,
        r.activity_uid,
        r.assignment_uid,
        r.team_uid AS actor_team_uid,
        r.team_code AS actor_team_code,
        tp.team_name AS actor_team_name,
        COALESCE(tp.disabled_flag, false) AS actor_team_disabled_flag,
        r.target_org_unit_uid AS stock_org_unit_uid,
        r.target_org_unit_code AS stock_org_unit_code,
        r.target_org_unit_name AS stock_org_unit_name,
        r.target_org_unit_level AS stock_org_unit_level,
        CASE
            WHEN ou.level = 3 THEN ou.uid
            WHEN p1.level = 3 THEN p1.uid
            WHEN p2.level = 3 THEN p2.uid
            WHEN p3.level = 3 THEN p3.uid
            WHEN p4.level = 3 THEN p4.uid
        END AS district_org_unit_uid,
        CASE
            WHEN ou.level = 3 THEN ou.code
            WHEN p1.level = 3 THEN p1.code
            WHEN p2.level = 3 THEN p2.code
            WHEN p3.level = 3 THEN p3.code
            WHEN p4.level = 3 THEN p4.code
        END AS district_org_unit_code,
        CASE
            WHEN ou.level = 3 THEN ou.name
            WHEN p1.level = 3 THEN p1.name
            WHEN p2.level = 3 THEN p2.name
            WHEN p3.level = 3 THEN p3.name
            WHEN p4.level = 3 THEN p4.name
        END AS district_org_unit_name,
        CASE
            WHEN ou.level = 2 THEN ou.uid
            WHEN p1.level = 2 THEN p1.uid
            WHEN p2.level = 2 THEN p2.uid
            WHEN p3.level = 2 THEN p3.uid
            WHEN p4.level = 2 THEN p4.uid
        END AS governorate_org_unit_uid,
        CASE
            WHEN ou.level = 2 THEN ou.code
            WHEN p1.level = 2 THEN p1.code
            WHEN p2.level = 2 THEN p2.code
            WHEN p3.level = 2 THEN p3.code
            WHEN p4.level = 2 THEN p4.code
        END AS governorate_org_unit_code,
        CASE
            WHEN ou.level = 2 THEN ou.name
            WHEN p1.level = 2 THEN p1.name
            WHEN p2.level = 2 THEN p2.name
            WHEN p3.level = 2 THEN p3.name
            WHEN p4.level = 2 THEN p4.name
        END AS governorate_org_unit_name,
        r.relationship_status = 'inactive_deleted_assignment'
            AS assignment_deleted,
        r.relationship_status <> 'inactive_deleted_assignment'
            AS assignment_active_flag
    FROM ref_core.relationship r
    LEFT JOIN ref_core.team_position tp
        ON tp.team_uid = r.team_uid
    LEFT JOIN public.org_unit ou
        ON ou.uid = r.target_org_unit_uid
    LEFT JOIN public.org_unit p1
        ON p1.id = ou.parent_id
    LEFT JOIN public.org_unit p2
        ON p2.id = p1.parent_id
    LEFT JOIN public.org_unit p3
        ON p3.id = p2.parent_id
    LEFT JOIN public.org_unit p4
        ON p4.id = p3.parent_id
    WHERE r.relationship_type = 'assignment_scope'
      AND r.activity_uid IN ('OKP7MWeEEZe', 'c1bnCUk9Ywi')
)
SELECT
    'datarun_public'::text AS source_system,
    'public.events'::text AS source_event_layer,
    'public.tall_canonical'::text AS source_value_layer,
    'public.events+public.tall_canonical'::text AS source_layer,
    'public.events:' || qv.event_id AS source_row_id,
    qv.pivot_reference_table,
    qv.movement_type,
    qv.row_role,
    qv.event_type AS source_event_type,
    qv.event_id,
    qv.parent_event_id,
    qv.root_event_id,
    qv.event_ce_id,
    qv.submission_id,
    qv.submission_uid,
    qv.submission_serial,
    qv.data_submission_id,
    qv.submission_status,
    qv.submission_deleted,
    qv.activity_uid,
    qv.template_uid,
    qv.template_code,
    qv.template_name,
    qv.submission_template_version_no,
    qv.submission_template_version_uid,
    qv.assignment_uid AS assigned_assignment_uid,
    qv.team_uid AS assigned_team_uid,
    qv.org_unit_uid AS assigned_org_unit_uid,
    qv.submission_team_uid,
    qv.submission_team_code,
    qv.submission_org_unit_uid,
    qv.submission_org_unit_code,
    qv.submission_org_unit_name,
    r.assignment_scope_key,
    r.actor_team_uid,
    r.actor_team_code,
    r.actor_team_name,
    r.actor_team_disabled_flag,
    r.stock_org_unit_uid,
    r.stock_org_unit_code,
    r.stock_org_unit_name,
    r.stock_org_unit_level,
    r.district_org_unit_uid,
    r.district_org_unit_code,
    r.district_org_unit_name,
    r.governorate_org_unit_uid,
    r.governorate_org_unit_code,
    r.governorate_org_unit_name,
    r.assignment_deleted AS roster_assignment_deleted,
    r.assignment_active_flag AS roster_assignment_active_flag,
    r.assignment_scope_key IS NOT NULL AS roster_match_flag,
    qv.created_at,
    qv.start_time,
    qv.updated_at,
    qv.submission_creation_time,
    qv.submission_created_date,
    qv.submission_start_entry_time,
    qv.submission_finished_entry_time,
    qv.submission_last_modified_date,
    qv.business_date_raw,
    qv.business_date_source_layer,
    qv.business_date_tall_id,
    qv.business_date_canonical_element_id,
    qv.business_date_canonical_path,
    qv.business_date_source_value_count,
    qv.business_date,
    qv.business_month,
    qv.business_date_quality_flag,
    qv.business_date_submission_created_day_diff,
    qv.receipt_voucher_number_raw,
    qv.receipt_voucher_number,
    qv.receipt_voucher_source_layer,
    qv.receipt_voucher_tall_id,
    qv.receipt_voucher_canonical_element_id,
    qv.receipt_voucher_canonical_path,
    qv.receipt_voucher_source_value_count,
    qv.detail_index,
    qv.detail_parent_event_id,
    qv.detail_repeat_instance_id,
    qv.commodity_raw_code,
    qv.commodity_value_text,
    qv.commodity_value_ref_type,
    qv.commodity_value_ref_uid,
    qv.commodity_option_uid,
    qv.commodity_option_code,
    qv.commodity_option_name,
    qv.commodity_source_layer,
    qv.commodity_tall_id,
    qv.commodity_canonical_element_id,
    qv.commodity_canonical_path,
    qv.commodity_source_value_count,
    qv.commodity_key,
    qv.commodity_family,
    qv.quantity_raw_text,
    qv.quantity_raw,
    qv.quantity_source_layer,
    qv.quantity_tall_id,
    qv.quantity_canonical_element_id,
    qv.quantity_canonical_path,
    qv.quantity_source_value_count,
    qv.quantity_convention_units,
    qv.quantity_normalization_status,
    qv.consumed_quantity_raw_text,
    qv.consumed_quantity_raw,
    qv.consumed_quantity_source_layer,
    qv.consumed_quantity_tall_id,
    qv.consumed_quantity_canonical_element_id,
    qv.consumed_quantity_canonical_path,
    qv.consumed_quantity_source_value_count,
    CASE
        WHEN qv.movement_type = 'receipt' AND qv.row_role = 'detail'
            THEN qv.quantity_raw
    END AS receipt_quantity_raw,
    CASE
        WHEN qv.movement_type = 'receipt' AND qv.row_role = 'detail'
            THEN qv.quantity_convention_units
    END AS receipt_quantity_convention_units,
    CASE
        WHEN qv.movement_type = 'stocktake' AND qv.row_role = 'detail'
            THEN qv.quantity_raw
    END AS stocktake_balance_raw,
    CASE
        WHEN qv.movement_type = 'stocktake' AND qv.row_role = 'detail'
            THEN qv.quantity_convention_units
    END AS stocktake_balance_convention_units,
    CASE
        WHEN qv.movement_type = 'stocktake' AND qv.row_role = 'detail'
            THEN qv.consumed_quantity_raw
    END AS stocktake_consumed_quantity_raw,
    qv.detail_payload_quality_flag,
    qv.quantity_quality_flag,
    qv.commodity_quality_flag,
    qv.detail_payload_quality_flag = 'OK'
        AND qv.quantity_quality_flag = 'OK'
        AND qv.commodity_quality_flag = 'OK' AS quantity_metric_eligible_flag,
    'COALESCE(data_submission.deleted,false)=false AND data_submission.deleted_at IS NULL AND events.deleted_at IS NULL'::text
        AS active_filter_contract,
    now() AS fact_build_timestamp
FROM quality_values qv
LEFT JOIN routine_assignment_scope r
    ON r.activity_uid = qv.activity_uid
   AND r.assignment_uid = qv.assignment_uid;

CREATE UNIQUE INDEX supply_routine_stock_event_fact_canon_source_row_idx
    ON supply_work.supply_routine_stock_event_fact_canonical (source_row_id);

CREATE INDEX supply_routine_stock_event_fact_canon_event_idx
    ON supply_work.supply_routine_stock_event_fact_canonical (event_id);

CREATE INDEX supply_routine_stock_event_fact_canon_month_idx
    ON supply_work.supply_routine_stock_event_fact_canonical (business_month);

CREATE INDEX supply_routine_stock_event_fact_canon_org_commodity_idx
    ON supply_work.supply_routine_stock_event_fact_canonical
    (stock_org_unit_uid, commodity_key);

COMMENT ON TABLE supply_work.supply_routine_stock_event_fact_canonical IS
    'Active canonical observed-work source for routine supply receipt and stocktake. Built from public.events plus public.tall_canonical field values.';
