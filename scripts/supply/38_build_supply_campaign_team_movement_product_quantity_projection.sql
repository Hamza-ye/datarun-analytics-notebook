-- Build the AMDD campaign team movement product/quantity projection.
--
-- Grain:
-- - one active AMDD campaign receipt/return detail event row with movement
--   category/quantity source values.
--
-- Separation of concerns:
-- - observed source values come from metadata + events + tall_canonical +
--   active submission state.
-- - campaign movement authority context comes from
--   supply_campaign_team_movement_authority_projection.
-- - product/unit meaning comes from product_work.supply_product_unit_bridge.
--
-- This is not an inventory ledger, consumption method, campaign closeout,
-- custody policy, completeness surface, or BI mart.

CREATE SCHEMA IF NOT EXISTS supply_work;

DROP TABLE IF EXISTS supply_work.supply_campaign_team_movement_product_quantity_projection;

CREATE TABLE supply_work.supply_campaign_team_movement_product_quantity_projection AS
WITH template_scope AS (
    SELECT *
    FROM (
        VALUES
            (
                'campaign_team_receipt',
                'JD0PHjVL1r5',
                'KyX2QVNHAy5',
                'movement_quantity'
            ),
            (
                'campaign_team_return',
                'JD0PHjVL1r5',
                'PBPpagrcHRm',
                'movement_quantity'
            )
    ) AS v(
        movement_type,
        activity_uid,
        template_uid,
        source_quantity_context
    )
),
field_role AS (
    SELECT
        ts.movement_type,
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
        END AS field_role
    FROM template_scope ts
    JOIN public.canonical_element ce
        ON ce.template_uid = ts.template_uid
    WHERE ce.safe_name IN ('wh_category', 'wh_quantity', 'wh_uom')
),
active_event AS (
    SELECT
        'datarun_public'::text AS source_system,
        'public.events+public.tall_canonical'::text AS source_layer,
        ts.movement_type,
        ts.source_quantity_context,
        ds.activity_uid,
        act.code AS activity_code,
        ds.template_uid,
        dt.code AS template_code,
        dt.name AS template_name,
        ds.uid AS submission_uid,
        ds.status AS submission_status,
        ds.assignment_uid,
        ds.team_uid AS submitting_team_uid,
        ds.team_code AS submitting_team_code,
        ds.org_unit_uid AS observed_store_org_unit_uid,
        ds.org_unit_code AS observed_store_org_unit_code,
        ds.org_unit_name AS observed_store_org_unit_name,
        ds.created_date AS submission_created_date,
        ds.last_modified_date AS submission_last_modified_date,
        ds.template_version_uid,
        ds.template_version_no,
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
        fr.parent_repeat_id,
        tc.tall_id,
        tc.value_text,
        tc.value_number,
        tc.value_bool,
        tc.value_json,
        tc.value_ref_type,
        tc.value_ref_uid,
        ov.uid AS option_uid,
        ov.code AS option_code,
        ov.name AS option_name,
        row_number() OVER (
            PARTITION BY ae.submission_uid, ae.event_id, fr.field_role
            ORDER BY tc.tall_id DESC
        ) AS value_rank,
        count(*) OVER (
            PARTITION BY ae.submission_uid, ae.event_id, fr.field_role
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
observed_detail AS (
    SELECT
        ae.source_system,
        ae.source_layer,
        'public.events:' || ae.event_id AS source_row_id,
        ae.movement_type,
        ae.source_quantity_context,
        ae.activity_uid,
        ae.activity_code,
        ae.template_uid,
        ae.template_code,
        ae.template_name,
        ae.template_version_uid,
        ae.template_version_no,
        ae.submission_uid,
        ae.submission_status,
        ae.submission_created_date,
        ae.submission_last_modified_date,
        ae.assignment_uid,
        ae.submitting_team_uid,
        ae.submitting_team_code,
        ae.observed_store_org_unit_uid,
        ae.observed_store_org_unit_code,
        ae.observed_store_org_unit_name,
        ae.event_id,
        ae.parent_event_id,
        ae.event_type,
        ae.event_created_at,
        max(rv.tall_id) FILTER (WHERE rv.field_role = 'category')
            AS source_category_tall_id,
        max(rv.canonical_element_id) FILTER (WHERE rv.field_role = 'category')
            AS source_category_canonical_element_id,
        max(rv.canonical_path) FILTER (WHERE rv.field_role = 'category')
            AS source_category_canonical_path,
        max(rv.value_text) FILTER (WHERE rv.field_role = 'category')
            AS source_category_value,
        max(rv.value_ref_type) FILTER (WHERE rv.field_role = 'category')
            AS source_category_ref_type,
        max(rv.value_ref_uid) FILTER (WHERE rv.field_role = 'category')
            AS source_category_ref_uid,
        max(rv.option_code) FILTER (WHERE rv.field_role = 'category')
            AS source_category_option_code,
        max(rv.option_name) FILTER (WHERE rv.field_role = 'category')
            AS source_category_option_name,
        max(rv.source_value_count) FILTER (WHERE rv.field_role = 'category')
            AS source_category_value_count,
        max(rv.tall_id) FILTER (WHERE rv.field_role = 'quantity')
            AS quantity_tall_id,
        max(rv.canonical_element_id) FILTER (WHERE rv.field_role = 'quantity')
            AS quantity_canonical_element_id,
        max(rv.canonical_path) FILTER (WHERE rv.field_role = 'quantity')
            AS quantity_canonical_path,
        max(rv.value_text) FILTER (WHERE rv.field_role = 'quantity')
            AS quantity_raw_text,
        max(rv.value_number) FILTER (WHERE rv.field_role = 'quantity')
            AS quantity_raw_number,
        max(rv.source_value_count) FILTER (WHERE rv.field_role = 'quantity')
            AS quantity_source_value_count,
        max(rv.tall_id) FILTER (WHERE rv.field_role = 'uom')
            AS uom_tall_id,
        max(rv.value_text) FILTER (WHERE rv.field_role = 'uom')
            AS uom_value_text,
        max(rv.value_ref_uid) FILTER (WHERE rv.field_role = 'uom')
            AS uom_value_ref_uid,
        max(rv.option_code) FILTER (WHERE rv.field_role = 'uom')
            AS uom_option_code,
        max(rv.source_value_count) FILTER (WHERE rv.field_role = 'uom')
            AS uom_source_value_count
    FROM active_event ae
    LEFT JOIN ranked_value rv
        ON rv.submission_uid = ae.submission_uid
       AND rv.event_id = ae.event_id
       AND rv.value_rank = 1
    WHERE ae.row_role = 'detail'
    GROUP BY
        ae.source_system,
        ae.source_layer,
        ae.movement_type,
        ae.source_quantity_context,
        ae.activity_uid,
        ae.activity_code,
        ae.template_uid,
        ae.template_code,
        ae.template_name,
        ae.template_version_uid,
        ae.template_version_no,
        ae.submission_uid,
        ae.submission_status,
        ae.submission_created_date,
        ae.submission_last_modified_date,
        ae.assignment_uid,
        ae.submitting_team_uid,
        ae.submitting_team_code,
        ae.observed_store_org_unit_uid,
        ae.observed_store_org_unit_code,
        ae.observed_store_org_unit_name,
        ae.event_id,
        ae.parent_event_id,
        ae.event_type,
        ae.event_created_at
),
parsed_detail AS (
    SELECT
        od.*,
        CASE
            WHEN od.quantity_raw_number IS NOT NULL THEN od.quantity_raw_number
            WHEN od.quantity_raw_text ~ '^-?[0-9]+(\.[0-9]+)?$'
                THEN od.quantity_raw_text::numeric
        END AS quantity_raw,
        CASE
            WHEN od.source_category_tall_id IS NOT NULL
             AND od.quantity_tall_id IS NOT NULL THEN 'OK'
            ELSE 'MISSING_CANONICAL_VALUE'
        END AS detail_payload_quality_flag,
        CASE
            WHEN od.quantity_tall_id IS NULL THEN 'MISSING_CANONICAL_VALUE'
            WHEN od.quantity_raw_text IS NULL OR btrim(od.quantity_raw_text) = ''
                THEN 'BLANK'
            WHEN od.quantity_raw_number IS NULL
             AND od.quantity_raw_text !~ '^-?[0-9]+(\.[0-9]+)?$'
                THEN 'UNPARSEABLE'
            ELSE 'OK'
        END AS quantity_quality_flag,
        CASE
            WHEN od.source_category_tall_id IS NULL THEN 'MISSING_CANONICAL_VALUE'
            WHEN od.source_category_value IS NULL
              OR btrim(od.source_category_value) = '' THEN 'BLANK'
            ELSE 'OK'
        END AS category_quality_flag,
        (
            od.uom_value_text IS NOT NULL
            OR od.uom_value_ref_uid IS NOT NULL
            OR od.uom_option_code IS NOT NULL
        ) AS explicit_uom_observed_flag
    FROM observed_detail od
    WHERE od.source_category_tall_id IS NOT NULL
       OR od.quantity_tall_id IS NOT NULL
),
bridge_category AS (
    SELECT
        source_system,
        source_category_value,
        count(DISTINCT source_quantity_context) AS supported_context_count
    FROM product_work.supply_product_unit_bridge
    GROUP BY source_system, source_category_value
),
joined AS (
    SELECT
        pd.source_row_id AS product_quantity_projection_key,
        pd.source_row_id AS observed_work_source_row_id,
        'public.events+public.tall_canonical'::text
            AS observed_work_source_surface,
        a.movement_authority_projection_key AS authority_projection_key,
        pd.source_system,
        pd.source_layer,
        pd.movement_type,
        pd.source_quantity_context,
        pd.activity_uid,
        pd.activity_code,
        pd.template_uid,
        pd.template_code,
        pd.template_name,
        pd.template_version_uid,
        pd.template_version_no,
        pd.submission_uid,
        pd.submission_status,
        pd.submission_created_date,
        pd.submission_last_modified_date,
        pd.event_id,
        pd.parent_event_id,
        pd.event_type,
        pd.event_created_at,
        pd.assignment_uid,
        pd.submitting_team_uid,
        pd.submitting_team_code,
        a.submitting_team_name,
        a.selected_team_uid,
        a.selected_team_code,
        a.selected_team_name,
        a.assignment_target_org_unit_uid AS store_org_unit_uid,
        a.assignment_target_org_unit_code AS store_org_unit_code,
        a.assignment_target_org_unit_name AS store_org_unit_name,
        a.store_org_unit_class,
        pd.observed_store_org_unit_uid,
        pd.observed_store_org_unit_code,
        pd.observed_store_org_unit_name,
        a.form_eligibility_status,
        a.planned_store_context_status,
        a.observed_store_context_status,
        a.assignment_property_context_status,
        a.submitting_team_property_context_status,
        a.selected_team_status,
        a.managed_team_relation_status,
        a.selected_team_assignment_status,
        a.authority_status,
        pd.source_category_value,
        pd.source_category_ref_type,
        pd.source_category_ref_uid,
        pd.source_category_option_code,
        pd.source_category_option_name,
        pd.source_category_tall_id,
        pd.source_category_canonical_element_id,
        pd.source_category_canonical_path,
        pd.source_category_value_count,
        pd.quantity_raw_text,
        pd.quantity_raw,
        pd.quantity_tall_id,
        pd.quantity_canonical_element_id,
        pd.quantity_canonical_path,
        pd.quantity_source_value_count,
        pd.uom_value_text,
        pd.uom_value_ref_uid,
        pd.uom_option_code,
        pd.uom_source_value_count,
        pd.explicit_uom_observed_flag,
        pd.detail_payload_quality_flag,
        pd.quantity_quality_flag,
        pd.category_quality_flag,
        b.product_key,
        b.product_family,
        b.submitted_unit_key,
        b.base_unit_key,
        b.base_unit_multiplier,
        CASE
            WHEN b.source_category_value IS NULL OR pd.quantity_raw IS NULL
                THEN NULL
            ELSE pd.quantity_raw * b.base_unit_multiplier
        END AS base_unit_quantity,
        b.rule_status AS product_rule_status,
        b.rule_status_reason AS product_rule_status_reason,
        b.decision_gate_id,
        bc.supported_context_count IS NOT NULL AS source_category_known_flag
    FROM parsed_detail pd
    LEFT JOIN product_work.supply_product_unit_bridge b
        ON b.source_system = 'datarun_public'
       AND b.source_category_value = pd.source_category_value
       AND b.source_quantity_context = pd.source_quantity_context
    LEFT JOIN bridge_category bc
        ON bc.source_system = 'datarun_public'
       AND bc.source_category_value = pd.source_category_value
    LEFT JOIN supply_work.supply_campaign_team_movement_authority_projection a
        ON a.activity_uid = pd.activity_uid
       AND a.template_uid = pd.template_uid
       AND a.submission_uid = pd.submission_uid
),
statused AS (
    SELECT
        j.*,
        (
            j.detail_payload_quality_flag = 'OK'
            AND j.quantity_quality_flag = 'OK'
            AND j.category_quality_flag = 'OK'
            AND NOT j.explicit_uom_observed_flag
        ) AS observed_quantity_eligible_flag,
        CASE
            WHEN j.quantity_quality_flag IS DISTINCT FROM 'OK'
                THEN 'unusable_quantity'
            WHEN j.product_rule_status IS NOT NULL THEN j.product_rule_status
            WHEN j.source_category_known_flag THEN 'unexpected_source_quantity_context'
            ELSE 'unmapped_source_category'
        END AS product_quantity_status,
        CASE
            WHEN j.quantity_quality_flag IS DISTINCT FROM 'OK'
                THEN coalesce(j.quantity_quality_flag, 'missing_quantity_quality')
            WHEN j.product_rule_status IS NOT NULL THEN j.product_rule_status_reason
            WHEN j.source_category_known_flag
                THEN 'source_category_supported_in_other_context'
            WHEN j.category_quality_flag IS DISTINCT FROM 'OK'
                THEN coalesce(j.category_quality_flag, 'missing_category_quality')
            ELSE 'source_category_not_in_bridge'
        END AS product_quantity_status_reason
    FROM joined j
)
SELECT
    product_quantity_projection_key,
    observed_work_source_row_id,
    observed_work_source_surface,
    authority_projection_key,
    source_system,
    source_layer,
    movement_type,
    source_quantity_context,
    activity_uid,
    activity_code,
    template_uid,
    template_code,
    template_name,
    template_version_uid,
    template_version_no,
    submission_uid,
    submission_status,
    submission_created_date,
    submission_last_modified_date,
    event_id,
    parent_event_id,
    event_type,
    event_created_at,
    assignment_uid,
    submitting_team_uid,
    submitting_team_code,
    submitting_team_name,
    selected_team_uid,
    selected_team_code,
    selected_team_name,
    store_org_unit_uid,
    store_org_unit_code,
    store_org_unit_name,
    store_org_unit_class,
    observed_store_org_unit_uid,
    observed_store_org_unit_code,
    observed_store_org_unit_name,
    form_eligibility_status,
    planned_store_context_status,
    observed_store_context_status,
    assignment_property_context_status,
    submitting_team_property_context_status,
    selected_team_status,
    managed_team_relation_status,
    selected_team_assignment_status,
    authority_status,
    source_category_value,
    source_category_ref_type,
    source_category_ref_uid,
    source_category_option_code,
    source_category_option_name,
    source_category_tall_id,
    source_category_canonical_element_id,
    source_category_canonical_path,
    source_category_value_count,
    quantity_raw_text,
    quantity_raw,
    quantity_tall_id,
    quantity_canonical_element_id,
    quantity_canonical_path,
    quantity_source_value_count,
    uom_value_text,
    uom_value_ref_uid,
    uom_option_code,
    uom_source_value_count,
    explicit_uom_observed_flag,
    product_key,
    product_family,
    submitted_unit_key,
    base_unit_key,
    base_unit_multiplier,
    base_unit_quantity,
    product_rule_status,
    product_rule_status_reason,
    decision_gate_id,
    product_quantity_status,
    product_quantity_status_reason,
    (
        observed_quantity_eligible_flag
        AND product_quantity_status IN ('valid', 'valid_with_warning')
    ) AS product_quantity_eligible_flag,
    detail_payload_quality_flag,
    quantity_quality_flag,
    category_quality_flag,
    observed_quantity_eligible_flag,
    now() AS projection_build_timestamp
FROM statused;

CREATE UNIQUE INDEX supply_campaign_team_move_product_qty_key_idx
    ON supply_work.supply_campaign_team_movement_product_quantity_projection (
        product_quantity_projection_key
    );

CREATE INDEX supply_campaign_team_move_product_qty_movement_idx
    ON supply_work.supply_campaign_team_movement_product_quantity_projection (
        movement_type,
        product_quantity_status
    );

CREATE INDEX supply_campaign_team_move_product_qty_product_idx
    ON supply_work.supply_campaign_team_movement_product_quantity_projection (
        product_key,
        product_quantity_status
    );

CREATE INDEX supply_campaign_team_move_product_qty_store_idx
    ON supply_work.supply_campaign_team_movement_product_quantity_projection (
        store_org_unit_uid,
        selected_team_uid,
        product_key
    );

COMMENT ON TABLE supply_work.supply_campaign_team_movement_product_quantity_projection IS
    'AMDD campaign receipt/return detail projection with product bridge and base-unit quantity. Not an inventory ledger, consumption method, campaign closeout, custody policy, completeness surface, or BI mart.';
