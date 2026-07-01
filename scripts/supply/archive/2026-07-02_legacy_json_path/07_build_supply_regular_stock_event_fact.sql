-- Build the regular supply atomic stock event fact.
--
-- LEGACY / REMOVAL-BOUND:
-- This build parses data_submission.form_data directly and violates the
-- upstream canonical source contract. Keep this script only as historical
-- evidence of the pre-contract path. Do not run it for active MVP work.
--
-- Source priority:
-- - public.events provides event grain and root/detail lineage.
-- - active public.data_submission rows provide current form payload values.
-- - pivots are not used as business-value fallback.

CREATE SCHEMA IF NOT EXISTS supply_work;

DROP TABLE IF EXISTS supply_work.supply_regular_stock_event_fact;

CREATE TABLE supply_work.supply_regular_stock_event_fact AS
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
event_payload AS (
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
        ds.template_version_uid AS submission_template_version_uid,
        ds.form_data::jsonb AS form_data_json
    FROM selected_events se
    JOIN public.data_submission ds
        ON ds.uid = se.submission_uid
       AND ds.activity_uid = se.activity_uid
       AND ds.template_uid = se.template_uid
    WHERE COALESCE(ds.deleted, false) = false
),
detail_payload AS (
    SELECT
        'receipt'::text AS movement_type,
        ds.uid AS submission_uid,
        elem.value ->> '_id' AS detail_event_id,
        elem.value ->> '_parentId' AS detail_parent_event_id,
        elem.value ->> '_submissionUid' AS detail_submission_uid,
        elem.value ->> '_index' AS detail_index_raw,
        elem.value ->> 'wh_category' AS commodity_raw_code,
        elem.value ->> 'wh_quantity' AS quantity_raw_text,
        NULL::text AS consumed_quantity_raw_text
    FROM public.data_submission ds
    CROSS JOIN LATERAL jsonb_array_elements(
        COALESCE(ds.form_data::jsonb #> '{invoice,invoiceDetails}', '[]'::jsonb)
    ) AS elem(value)
    WHERE ds.activity_uid = 'OKP7MWeEEZe'
      AND ds.template_uid = 'z0xxGWenaov'
      AND COALESCE(ds.deleted, false) = false
    UNION ALL
    SELECT
        'stocktake',
        ds.uid,
        elem.value ->> '_id',
        elem.value ->> '_parentId',
        elem.value ->> '_submissionUid',
        elem.value ->> '_index',
        elem.value ->> 'wh_category_hf',
        elem.value ->> 'wh_quantity',
        elem.value ->> 'consumed_quantity'
    FROM public.data_submission ds
    CROSS JOIN LATERAL jsonb_array_elements(
        COALESCE(ds.form_data::jsonb #> '{invoice,invoiceDetails}', '[]'::jsonb)
    ) AS elem(value)
    WHERE ds.activity_uid = 'c1bnCUk9Ywi'
      AND ds.template_uid = 'eKCIxhng48k'
      AND COALESCE(ds.deleted, false) = false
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
),
form_values AS (
    SELECT
        ep.*,
        dt.code AS template_code,
        dt.name AS template_name,
        ep.form_data_json #>> '{invoice,DateOnly}' AS business_date_raw,
        'form:invoice.DateOnly'::text AS business_date_source,
        ep.form_data_json #>> '{invoice,wh_vouchernumber}' AS receipt_voucher_number_raw,
        dp.detail_event_id AS payload_detail_event_id,
        dp.detail_parent_event_id AS payload_detail_parent_event_id,
        dp.detail_submission_uid AS payload_detail_submission_uid,
        dp.detail_index_raw,
        dp.commodity_raw_code,
        rov.option_uid AS commodity_option_uid,
        dp.quantity_raw_text,
        dp.consumed_quantity_raw_text
    FROM event_payload ep
    LEFT JOIN public.data_template dt
        ON dt.uid = ep.template_uid
    LEFT JOIN detail_payload dp
        ON ep.row_role = 'detail'
       AND dp.movement_type = ep.movement_type
       AND dp.submission_uid = ep.submission_uid
       AND dp.detail_event_id = ep.event_id
    LEFT JOIN relevant_option_values rov
        ON rov.movement_type = ep.movement_type
       AND (
            rov.option_code = dp.commodity_raw_code
            OR rov.option_name = dp.commodity_raw_code
            OR rov.option_uid = dp.commodity_raw_code
       )
),
parsed_values AS (
    SELECT
        fv.*,
        CASE
            WHEN substring(fv.business_date_raw FROM 1 FOR 10) ~ '^\d{4}-\d{2}-\d{2}$'
                THEN substring(fv.business_date_raw FROM 1 FOR 10)::date
        END AS business_date,
        CASE
            WHEN fv.detail_index_raw ~ '^-?[0-9]+$' THEN fv.detail_index_raw::integer
        END AS detail_index,
        CASE
            WHEN fv.quantity_raw_text ~ '^-?[0-9]+(\.[0-9]+)?$'
                THEN fv.quantity_raw_text::numeric
        END AS quantity_raw,
        CASE
            WHEN fv.consumed_quantity_raw_text ~ '^-?[0-9]+(\.[0-9]+)?$'
                THEN fv.consumed_quantity_raw_text::numeric
        END AS consumed_quantity_raw
    FROM form_values fv
),
mapped_values AS (
    SELECT
        pv.*,
        date_trunc('month', pv.business_date)::date AS business_month,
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
            WHEN pv.row_role = 'detail' AND pv.payload_detail_event_id IS NULL THEN 'MISSING_CURRENT_PAYLOAD'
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
            WHEN mv.payload_detail_event_id IS NOT NULL THEN 'OK'
            ELSE 'MISSING_CURRENT_PAYLOAD'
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
            WHEN mv.payload_detail_event_id IS NULL THEN 'MISSING_CURRENT_PAYLOAD'
            WHEN mv.quantity_raw_text IS NULL OR btrim(mv.quantity_raw_text) = '' THEN 'BLANK'
            WHEN mv.quantity_raw IS NULL THEN 'UNPARSEABLE'
            ELSE 'OK'
        END AS quantity_quality_flag,
        CASE
            WHEN mv.row_role = 'root' THEN 'ROOT_ROW'
            WHEN mv.payload_detail_event_id IS NULL THEN 'MISSING_CURRENT_PAYLOAD'
            WHEN mv.commodity_raw_code IS NULL OR btrim(mv.commodity_raw_code) = '' THEN 'BLANK'
            WHEN mv.commodity_key = 'other_or_unknown' THEN 'UNKNOWN'
            ELSE 'OK'
        END AS commodity_quality_flag
    FROM mapped_values mv
)
SELECT
    'datarun_public'::text AS source_system,
    'public.events'::text AS source_table,
    'public.events:' || qv.event_id AS source_row_id,
    qv.pivot_reference_table,
    qv.movement_type,
    qv.row_role,
    qv.event_type AS source_event_type,
    qv.event_id,
    qv.parent_event_id,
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
    qv.business_date_source,
    qv.business_date,
    qv.business_month,
    qv.business_date_quality_flag,
    qv.business_date_submission_created_day_diff,
    qv.receipt_voucher_number_raw,
    qv.payload_detail_event_id,
    qv.payload_detail_parent_event_id,
    qv.payload_detail_submission_uid,
    qv.detail_index,
    qv.commodity_raw_code,
    qv.commodity_option_uid,
    qv.commodity_key,
    qv.commodity_family,
    qv.quantity_raw_text,
    qv.quantity_raw,
    qv.quantity_convention_units,
    qv.quantity_normalization_status,
    qv.consumed_quantity_raw_text,
    qv.consumed_quantity_raw,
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
        AND qv.commodity_quality_flag = 'OK' AS quantity_metric_eligible_flag
FROM quality_values qv
LEFT JOIN supply_work.supply_regular_assignment_roster r
    ON r.activity_uid = qv.activity_uid
   AND r.assignment_uid = qv.assignment_uid;

CREATE UNIQUE INDEX supply_regular_stock_event_fact_source_row_idx
    ON supply_work.supply_regular_stock_event_fact (source_row_id);

CREATE INDEX supply_regular_stock_event_fact_event_idx
    ON supply_work.supply_regular_stock_event_fact (event_id);

CREATE INDEX supply_regular_stock_event_fact_month_idx
    ON supply_work.supply_regular_stock_event_fact (business_month);

CREATE INDEX supply_regular_stock_event_fact_org_commodity_idx
    ON supply_work.supply_regular_stock_event_fact (stock_org_unit_uid, commodity_key);

COMMENT ON TABLE supply_work.supply_regular_stock_event_fact IS
    'Legacy JSON-backed regular supply event fact. Removal-bound historical artifact; do not use as an input to active or future work.';
