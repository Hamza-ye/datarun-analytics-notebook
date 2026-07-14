\set ON_ERROR_STOP on

BEGIN;

CREATE SCHEMA IF NOT EXISTS supply_work;

DROP TABLE IF EXISTS
    supply_work.supply_hf_inventory_monthly_change_semantic;
DROP TABLE IF EXISTS
    supply_work.supply_hf_inventory_latest_position_semantic;

CREATE TABLE supply_work.supply_hf_inventory_latest_position_semantic AS
WITH org_unit_reference AS (
    SELECT DISTINCT ON (org_unit_uid)
        org_unit_uid,
        org_unit_code,
        org_unit_name,
        org_unit_level,
        parent_org_unit_uid,
        quality_status,
        last_modified_date
    FROM ref_core.platform_org_unit
    ORDER BY
        org_unit_uid,
        last_modified_date DESC NULLS LAST,
        platform_org_unit_key COLLATE "C"
), hf_geography AS (
    SELECT
        hf.org_unit_uid AS hf_uid,
        CASE
            WHEN hf.org_unit_level = 3 THEN hf.org_unit_uid
            WHEN p1.org_unit_level = 3 THEN p1.org_unit_uid
            WHEN p2.org_unit_level = 3 THEN p2.org_unit_uid
            WHEN p3.org_unit_level = 3 THEN p3.org_unit_uid
        END AS district_org_unit_uid,
        CASE
            WHEN hf.org_unit_level = 3 THEN hf.org_unit_code
            WHEN p1.org_unit_level = 3 THEN p1.org_unit_code
            WHEN p2.org_unit_level = 3 THEN p2.org_unit_code
            WHEN p3.org_unit_level = 3 THEN p3.org_unit_code
        END AS district_org_unit_code,
        CASE
            WHEN hf.org_unit_level = 3 THEN hf.org_unit_name
            WHEN p1.org_unit_level = 3 THEN p1.org_unit_name
            WHEN p2.org_unit_level = 3 THEN p2.org_unit_name
            WHEN p3.org_unit_level = 3 THEN p3.org_unit_name
        END AS district_org_unit_name,
        CASE
            WHEN hf.org_unit_level = 2 THEN hf.org_unit_uid
            WHEN p1.org_unit_level = 2 THEN p1.org_unit_uid
            WHEN p2.org_unit_level = 2 THEN p2.org_unit_uid
            WHEN p3.org_unit_level = 2 THEN p3.org_unit_uid
        END AS governorate_org_unit_uid,
        CASE
            WHEN hf.org_unit_level = 2 THEN hf.org_unit_code
            WHEN p1.org_unit_level = 2 THEN p1.org_unit_code
            WHEN p2.org_unit_level = 2 THEN p2.org_unit_code
            WHEN p3.org_unit_level = 2 THEN p3.org_unit_code
        END AS governorate_org_unit_code,
        CASE
            WHEN hf.org_unit_level = 2 THEN hf.org_unit_name
            WHEN p1.org_unit_level = 2 THEN p1.org_unit_name
            WHEN p2.org_unit_level = 2 THEN p2.org_unit_name
            WHEN p3.org_unit_level = 2 THEN p3.org_unit_name
        END AS governorate_org_unit_name
    FROM org_unit_reference hf
    LEFT JOIN org_unit_reference p1
        ON p1.org_unit_uid = hf.parent_org_unit_uid
    LEFT JOIN org_unit_reference p2
        ON p2.org_unit_uid = p1.parent_org_unit_uid
    LEFT JOIN org_unit_reference p3
        ON p3.org_unit_uid = p2.parent_org_unit_uid
), population AS (
    SELECT
        hf_uid,
        product_key,
        comparison_unit
    FROM supply_work.supply_hf_inventory_position
    GROUP BY hf_uid, product_key, comparison_unit
), latest_evidence AS (
    SELECT DISTINCT ON (hf_uid, product_key, comparison_unit)
        *
    FROM supply_work.supply_hf_inventory_position
    ORDER BY
        hf_uid,
        product_key,
        comparison_unit,
        effective_date DESC,
        position_key COLLATE "C"
), latest_supported AS (
    SELECT *
    FROM supply_work.supply_hf_inventory_position
    WHERE latest_supported_flag
), latest_reported AS (
    SELECT *
    FROM supply_work.supply_hf_inventory_position
    WHERE latest_reported_routine_flag
), semantic_metadata AS (
    SELECT
        'hf_inventory_latest_position_semantic_v1'::text
            AS semantic_rule_version,
        statement_timestamp() AS semantic_build_timestamp
)
SELECT
    md5(concat_ws(
        '|',
        sm.semantic_rule_version,
        p.hf_uid,
        p.product_key,
        p.comparison_unit
    )) AS semantic_position_key,
    p.hf_uid,
    coalesce(s.target_hf_code, e.target_hf_code, r.target_hf_code)
        AS target_hf_code,
    coalesce(s.target_hf_name, e.target_hf_name, r.target_hf_name)
        AS target_hf_name,
    g.district_org_unit_uid,
    g.district_org_unit_code,
    g.district_org_unit_name,
    g.governorate_org_unit_uid,
    g.governorate_org_unit_code,
    g.governorate_org_unit_name,
    CASE
        WHEN g.district_org_unit_uid IS NOT NULL
         AND g.governorate_org_unit_uid IS NOT NULL
            THEN 'current_reference_mapped'
        WHEN g.district_org_unit_uid IS NOT NULL
          OR g.governorate_org_unit_uid IS NOT NULL
            THEN 'current_reference_partial'
        ELSE 'current_reference_missing'
    END AS current_org_hierarchy_status,
    p.product_key,
    p.comparison_unit,

    e.position_key AS latest_evidence_position_key,
    e.source_position_key AS latest_evidence_source_position_key,
    e.position_method AS latest_evidence_method,
    e.source_context AS latest_evidence_source_context,
    e.activity_uid AS latest_evidence_activity_uid,
    e.effective_date AS latest_evidence_effective_date,
    e.business_month AS latest_evidence_business_month,
    e.quantity_available_flag AS latest_evidence_quantity_available_flag,
    e.position_quantity AS latest_evidence_quantity,
    e.evidence_status AS latest_evidence_status,
    e.reason_codes AS latest_evidence_reason_codes,

    s.position_key IS NOT NULL AS latest_supported_available_flag,
    s.position_key AS latest_supported_position_key,
    s.source_position_key AS latest_supported_source_position_key,
    s.position_method AS latest_supported_method,
    CASE s.position_method
        WHEN 'routine_month_closing' THEN 'Routine monthly closing'
        WHEN 'campaign_opening' THEN 'January campaign opening'
        ELSE 'No supported position'
    END AS latest_supported_source_label,
    s.source_context AS latest_supported_source_context,
    s.activity_uid AS latest_supported_activity_uid,
    s.effective_date AS latest_supported_effective_date,
    s.business_month AS latest_supported_business_month,
    s.position_quantity AS latest_supported_quantity,
    s.evidence_status AS latest_supported_evidence_status,
    s.reason_codes AS latest_supported_reason_codes,
    s.position_age_days AS latest_supported_age_days,
    s.position_month_age AS latest_supported_month_age,
    CASE
        WHEN s.position_key IS NULL THEN 'No supported position'
        WHEN s.position_month_age = 0 THEN 'Current build month'
        WHEN s.position_month_age = 1 THEN 'One month old'
        WHEN s.position_month_age BETWEEN 2 AND 3 THEN 'Two to three months old'
        ELSE 'Four or more months old'
    END AS latest_supported_age_band,
    coalesce(s.position_quantity = 0, false)
        AS latest_supported_zero_quantity_flag,

    r.position_key IS NOT NULL AS latest_reported_routine_available_flag,
    r.position_key AS latest_reported_routine_position_key,
    r.source_position_key AS latest_reported_routine_source_position_key,
    r.effective_date AS latest_reported_routine_effective_date,
    r.business_month AS latest_reported_routine_business_month,
    r.position_quantity AS latest_reported_routine_quantity,
    r.evidence_status AS latest_reported_routine_evidence_status,
    r.reason_codes AS latest_reported_routine_reason_codes,
    r.position_age_days AS latest_reported_routine_age_days,
    r.position_month_age AS latest_reported_routine_month_age,

    coalesce(s.position_key = r.position_key, false)
        AS latest_supported_is_latest_reported_routine_flag,
    m.source_standing_key,
    m.routine_max_submission_created_date,
    m.routine_max_submission_last_modified_date,
    m.amdd_max_submission_created_date,
    m.amdd_max_submission_last_modified_date,
    m.org_unit_reference_last_modified_date,
    m.build_timestamp AS lower_layer_build_timestamp,
    sm.semantic_rule_version,
    sm.semantic_build_timestamp
FROM population p
JOIN latest_evidence e
    USING (hf_uid, product_key, comparison_unit)
LEFT JOIN latest_supported s
    USING (hf_uid, product_key, comparison_unit)
LEFT JOIN latest_reported r
    USING (hf_uid, product_key, comparison_unit)
LEFT JOIN hf_geography g
    ON g.hf_uid = p.hf_uid
CROSS JOIN supply_work.supply_hf_inventory_build_metadata m
CROSS JOIN semantic_metadata sm;

CREATE UNIQUE INDEX supply_hf_inventory_latest_position_semantic_key_idx
    ON supply_work.supply_hf_inventory_latest_position_semantic (
        semantic_position_key
    );
CREATE UNIQUE INDEX supply_hf_inventory_latest_position_semantic_grain_idx
    ON supply_work.supply_hf_inventory_latest_position_semantic (
        hf_uid, product_key, comparison_unit, semantic_rule_version
    );
CREATE INDEX supply_hf_inventory_latest_position_semantic_lookup_idx
    ON supply_work.supply_hf_inventory_latest_position_semantic (
        product_key,
        latest_supported_method,
        latest_supported_effective_date,
        latest_supported_evidence_status
    );

COMMENT ON TABLE
    supply_work.supply_hf_inventory_latest_position_semantic IS
    'One row per evidenced HF/product/unit, keeping latest evidence, latest supported position, and latest accepted routine report separate with explicit dates, methods, status, trace keys, and watermarks.';

CREATE TABLE supply_work.supply_hf_inventory_monthly_change_semantic AS
WITH org_unit_reference AS (
    SELECT DISTINCT ON (org_unit_uid)
        org_unit_uid,
        org_unit_code,
        org_unit_name,
        org_unit_level,
        parent_org_unit_uid,
        last_modified_date
    FROM ref_core.platform_org_unit
    ORDER BY
        org_unit_uid,
        last_modified_date DESC NULLS LAST,
        platform_org_unit_key COLLATE "C"
), hf_geography AS (
    SELECT
        hf.org_unit_uid AS hf_uid,
        CASE
            WHEN hf.org_unit_level = 3 THEN hf.org_unit_uid
            WHEN p1.org_unit_level = 3 THEN p1.org_unit_uid
            WHEN p2.org_unit_level = 3 THEN p2.org_unit_uid
            WHEN p3.org_unit_level = 3 THEN p3.org_unit_uid
        END AS district_org_unit_uid,
        CASE
            WHEN hf.org_unit_level = 3 THEN hf.org_unit_code
            WHEN p1.org_unit_level = 3 THEN p1.org_unit_code
            WHEN p2.org_unit_level = 3 THEN p2.org_unit_code
            WHEN p3.org_unit_level = 3 THEN p3.org_unit_code
        END AS district_org_unit_code,
        CASE
            WHEN hf.org_unit_level = 3 THEN hf.org_unit_name
            WHEN p1.org_unit_level = 3 THEN p1.org_unit_name
            WHEN p2.org_unit_level = 3 THEN p2.org_unit_name
            WHEN p3.org_unit_level = 3 THEN p3.org_unit_name
        END AS district_org_unit_name,
        CASE
            WHEN hf.org_unit_level = 2 THEN hf.org_unit_uid
            WHEN p1.org_unit_level = 2 THEN p1.org_unit_uid
            WHEN p2.org_unit_level = 2 THEN p2.org_unit_uid
            WHEN p3.org_unit_level = 2 THEN p3.org_unit_uid
        END AS governorate_org_unit_uid,
        CASE
            WHEN hf.org_unit_level = 2 THEN hf.org_unit_code
            WHEN p1.org_unit_level = 2 THEN p1.org_unit_code
            WHEN p2.org_unit_level = 2 THEN p2.org_unit_code
            WHEN p3.org_unit_level = 2 THEN p3.org_unit_code
        END AS governorate_org_unit_code,
        CASE
            WHEN hf.org_unit_level = 2 THEN hf.org_unit_name
            WHEN p1.org_unit_level = 2 THEN p1.org_unit_name
            WHEN p2.org_unit_level = 2 THEN p2.org_unit_name
            WHEN p3.org_unit_level = 2 THEN p3.org_unit_name
        END AS governorate_org_unit_name
    FROM org_unit_reference hf
    LEFT JOIN org_unit_reference p1
        ON p1.org_unit_uid = hf.parent_org_unit_uid
    LEFT JOIN org_unit_reference p2
        ON p2.org_unit_uid = p1.parent_org_unit_uid
    LEFT JOIN org_unit_reference p3
        ON p3.org_unit_uid = p2.parent_org_unit_uid
), semantic_metadata AS (
    SELECT
        'hf_inventory_monthly_change_semantic_v1'::text
            AS semantic_rule_version,
        statement_timestamp() AS semantic_build_timestamp
)
SELECT
    i.interval_key AS semantic_monthly_change_key,
    i.hf_uid,
    i.target_hf_code,
    i.target_hf_name,
    g.district_org_unit_uid,
    g.district_org_unit_code,
    g.district_org_unit_name,
    g.governorate_org_unit_uid,
    g.governorate_org_unit_code,
    g.governorate_org_unit_name,
    CASE
        WHEN g.district_org_unit_uid IS NOT NULL
         AND g.governorate_org_unit_uid IS NOT NULL
            THEN 'current_reference_mapped'
        WHEN g.district_org_unit_uid IS NOT NULL
          OR g.governorate_org_unit_uid IS NOT NULL
            THEN 'current_reference_partial'
        ELSE 'current_reference_missing'
    END AS current_org_hierarchy_status,
    i.product_key,
    i.comparison_unit,
    i.closing_business_month AS business_month,
    CASE
        WHEN i.basis_position_method = 'campaign_opening'
            THEN 'campaign_opening_to_routine_closing'
        WHEN i.basis_position_method = 'routine_month_closing'
          AND i.quantity_available_flag
            THEN 'consecutive_routine_closing'
        ELSE 'basis_unavailable_or_gap'
    END AS interval_type,
    CASE
        WHEN i.basis_position_method = 'campaign_opening'
            THEN 'Campaign opening to monthly closing'
        WHEN i.basis_position_method = 'routine_month_closing'
          AND i.quantity_available_flag
            THEN 'Previous month to current month'
        ELSE 'Prior position unavailable or month gap'
    END AS comparison_basis_label,
    i.basis_position_key,
    i.basis_position_method,
    i.basis_effective_date,
    i.basis_business_month,
    i.basis_quantity AS basis_position_quantity,
    i.closing_position_key,
    i.closing_effective_date,
    i.closing_business_month,
    i.closing_quantity AS reported_closing_quantity,
    i.total_topup_count AS recorded_routine_topup_count,
    i.included_topup_count AS included_routine_topup_count,
    i.included_topup_quantity AS recorded_routine_topup_quantity,
    i.review_topup_count AS review_routine_topup_count,
    i.opening_date_topup_count,
    i.included_topup_keys,
    i.review_topup_keys,
    i.quantity_available_flag,
    CASE
        WHEN NOT i.quantity_available_flag
            THEN 'Prior position unavailable or month gap'
        WHEN i.unexplained_increase_quantity > 0
            THEN 'Closing exceeds basis plus recorded top-ups'
        ELSE 'Bounded stock change available'
    END AS monthly_comparison_result,
    coalesce(i.closing_quantity = 0, false)
        AS reported_closing_zero_quantity_flag,
    coalesce(i.included_topup_count > 0, false)
        AS recorded_routine_topup_present_flag,
    i.signed_residual AS bounded_signed_residual_quantity,
    i.apparent_consumption_quantity
        AS bounded_apparent_consumption_quantity,
    i.unexplained_increase_quantity
        AS unexplained_stock_increase_quantity,
    i.evidence_status,
    i.reason_codes,
    i.topup_window_status,
    i.rule_version AS lower_interval_rule_version,
    i.source_standing_key,
    i.routine_max_submission_created_date,
    i.routine_max_submission_last_modified_date,
    i.amdd_max_submission_created_date,
    i.amdd_max_submission_last_modified_date,
    i.org_unit_reference_last_modified_date,
    i.build_timestamp AS lower_layer_build_timestamp,
    sm.semantic_rule_version,
    sm.semantic_build_timestamp
FROM supply_work.supply_hf_inventory_interval i
LEFT JOIN hf_geography g
    ON g.hf_uid = i.hf_uid
CROSS JOIN semantic_metadata sm;

CREATE UNIQUE INDEX supply_hf_inventory_monthly_change_semantic_key_idx
    ON supply_work.supply_hf_inventory_monthly_change_semantic (
        semantic_monthly_change_key
    );
CREATE UNIQUE INDEX supply_hf_inventory_monthly_change_semantic_grain_idx
    ON supply_work.supply_hf_inventory_monthly_change_semantic (
        closing_position_key,
        coalesce(basis_position_key, '<missing>'),
        lower_interval_rule_version,
        semantic_rule_version
    );
CREATE INDEX supply_hf_inventory_monthly_change_semantic_lookup_idx
    ON supply_work.supply_hf_inventory_monthly_change_semantic (
        business_month,
        product_key,
        interval_type,
        evidence_status
    );

COMMENT ON TABLE
    supply_work.supply_hf_inventory_monthly_change_semantic IS
    'One row per accepted routine closing interval, exposing its basis, exceptional recorded routine top-ups, closing, bounded residual/apparent-consumption interpretation, status, trace keys, and watermarks.';

ANALYZE supply_work.supply_hf_inventory_latest_position_semantic;
ANALYZE supply_work.supply_hf_inventory_monthly_change_semantic;

COMMIT;
