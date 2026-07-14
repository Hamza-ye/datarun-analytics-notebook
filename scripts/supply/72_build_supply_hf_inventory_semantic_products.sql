\set ON_ERROR_STOP on

BEGIN;

CREATE SCHEMA IF NOT EXISTS supply_work;

DROP TABLE IF EXISTS
    supply_work.supply_hf_reporting_coverage_semantic;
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

CREATE TABLE supply_work.supply_hf_reporting_coverage_semantic AS
WITH parameters AS (
    SELECT
        date '2026-01-01' AS first_business_month,
        (
            date_trunc('month', m.routine_adapter_build_timestamp)::date
            - interval '1 month'
        )::date AS last_completed_business_month,
        m.routine_adapter_build_timestamp AS data_as_of_timestamp,
        'routine_hf_roster_declared_2026_01_v1'::text
            AS roster_rule_version,
        'routine_universal_product_scope_v1'::text
            AS applicability_rule_version,
        'hf_reporting_coverage_semantic_v1'::text
            AS semantic_rule_version,
        statement_timestamp() AS semantic_build_timestamp
    FROM supply_work.supply_hf_inventory_build_metadata m
), target_scope AS (
    SELECT DISTINCT ON (tl.target_org_unit_uid)
        tl.target_list_key,
        tl.assignment_uid,
        tl.team_uid,
        tl.target_org_unit_uid AS hf_uid,
        coalesce(tl.target_entity_code, tl.target_org_unit_code)
            AS target_hf_code,
        coalesce(tl.target_entity_name, tl.target_org_unit_name)
            AS target_hf_name,
        tl.target_bridge_method,
        tl.quality_status AS target_quality_status
    FROM ref_core.target_list tl
    WHERE tl.source_authority_key = 'supply_hf_stocktake_reporting_scope'
    ORDER BY
        tl.target_org_unit_uid,
        CASE tl.quality_status WHEN 'valid' THEN 0 ELSE 1 END,
        tl.target_list_key COLLATE "C"
), org_unit_reference AS (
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
), business_month AS (
    SELECT gs::date AS business_month
    FROM parameters p
    CROSS JOIN LATERAL generate_series(
        p.first_business_month,
        p.last_completed_business_month,
        interval '1 month'
    ) gs
), reporting_item AS (
    SELECT *
    FROM (VALUES
        (
            'hf_month'::text,
            'monthly_stocktake'::text,
            'Monthly HF stocktake'::text,
            'التقرير الشهري لجرد المرفق'::text,
            NULL::text,
            NULL::text,
            'declared_hf_month_obligation'::text
        ),
        (
            'hf_product', 'mrdt', 'mRDT', 'فحص الملاريا السريع mRDT',
            'mrdt', 'cassette', 'universal_exact_product'
        ),
        (
            'hf_product', 'act20', 'ACT 20', 'كورس ACT 20',
            'act20', 'treatment_course', 'universal_exact_product'
        ),
        (
            'hf_product', 'act40', 'ACT 40', 'كورس ACT 40',
            'act40', 'treatment_course', 'universal_exact_product'
        ),
        (
            'hf_product', 'act60', 'ACT 60', 'كورس ACT 60',
            'act60', 'treatment_course', 'universal_exact_product'
        ),
        (
            'hf_product', 'act80', 'ACT 80', 'كورس ACT 80',
            'act80', 'treatment_course', 'universal_exact_product'
        ),
        (
            'hf_product_family', 'primaquine_family', 'Primaquine (any strength)',
            'بريماكوين (أي تركيز)', NULL, 'tablet',
            'universal_product_family_strength_scope_open'
        )
    ) AS i(
        coverage_grain,
        reporting_item_key,
        reporting_item_label,
        reporting_item_label_ar,
        product_key,
        comparison_unit,
        applicability_status
    )
), expected_population AS (
    SELECT
        ts.*,
        g.district_org_unit_uid,
        g.district_org_unit_code,
        g.district_org_unit_name,
        g.governorate_org_unit_uid,
        g.governorate_org_unit_code,
        g.governorate_org_unit_name,
        bm.business_month,
        i.*
    FROM target_scope ts
    CROSS JOIN business_month bm
    CROSS JOIN reporting_item i
    LEFT JOIN hf_geography g ON g.hf_uid = ts.hf_uid
), submission_identity AS (
    SELECT
        o.submission_uid,
        o.assigned_assignment_uid,
        coalesce(by_assignment.hf_uid, by_org_unit.hf_uid) AS hf_uid,
        o.business_month,
        o.submission_created_date,
        o.submission_last_modified_date,
        CASE
            WHEN by_assignment.hf_uid IS NOT NULL
                THEN 'current_assignment_match'
            WHEN by_org_unit.hf_uid IS NOT NULL
                THEN 'current_hf_fallback'
            ELSE 'outside_declared_roster'
        END AS roster_match_status,
        o.submission_created_date::date >=
            (o.business_month + interval '1 month - 1 day')::date
            AS timing_eligible_flag,
        o.submission_created_date::date =
            (o.business_month + interval '1 month - 1 day')::date
            AS close_day_warning_flag
    FROM supply_work.supply_routine_stock_movement_observed_detail o
    LEFT JOIN target_scope by_assignment
        ON by_assignment.assignment_uid = o.assigned_assignment_uid
    LEFT JOIN target_scope by_org_unit
        ON by_org_unit.hf_uid = o.assigned_org_unit_uid
    WHERE o.movement_type = 'stocktake'
      AND o.row_role = 'root'
      AND o.business_month IS NOT NULL
), submission_rollup AS (
    SELECT
        hf_uid,
        business_month,
        count(DISTINCT submission_uid) AS submission_count,
        count(DISTINCT submission_uid) FILTER (WHERE timing_eligible_flag)
            AS timing_eligible_submission_count,
        count(DISTINCT submission_uid) FILTER (WHERE NOT timing_eligible_flag)
            AS timing_review_submission_count,
        bool_or(close_day_warning_flag) AS close_day_warning_flag,
        min(submission_created_date) AS first_submission_created_date,
        max(submission_created_date) AS last_submission_created_date,
        max(submission_last_modified_date) AS max_submission_last_modified_date,
        array_agg(
            DISTINCT (submission_uid::text COLLATE "C")
            ORDER BY (submission_uid::text COLLATE "C")
        ) AS source_submission_uids
    FROM submission_identity
    WHERE hf_uid IS NOT NULL
    GROUP BY hf_uid, business_month
), product_candidate AS (
    SELECT
        q.stock_org_unit_uid AS hf_uid,
        q.business_month,
        q.product_key AS reporting_item_key,
        count(*) AS source_product_line_count,
        count(*) FILTER (WHERE q.product_quantity_eligible_flag)
            AS eligible_source_product_line_count,
        count(DISTINCT q.submission_uid) AS product_submission_count,
        array_agg(
            q.product_quantity_projection_key::text
            ORDER BY q.product_quantity_projection_key::text COLLATE "C"
        ) AS source_product_projection_keys
    FROM supply_work.supply_routine_stock_product_quantity_projection q
    WHERE q.movement_type = 'stocktake'
      AND q.business_month IS NOT NULL
      AND q.product_key IN ('mrdt', 'act20', 'act40', 'act60', 'act80')
    GROUP BY q.stock_org_unit_uid, q.business_month, q.product_key

    UNION ALL

    SELECT
        q.stock_org_unit_uid,
        q.business_month,
        'primaquine_family',
        count(*),
        count(*) FILTER (WHERE q.product_quantity_eligible_flag),
        count(DISTINCT q.submission_uid),
        array_agg(
            q.product_quantity_projection_key::text
            ORDER BY q.product_quantity_projection_key::text COLLATE "C"
        )
    FROM supply_work.supply_routine_stock_product_quantity_projection q
    WHERE q.movement_type = 'stocktake'
      AND q.business_month IS NOT NULL
      AND q.product_key IN ('primaquine_15mg', 'primaquine_7_5mg')
    GROUP BY q.stock_org_unit_uid, q.business_month
), accepted_observation AS (
    SELECT
        o.hf_uid,
        o.business_month,
        o.product_key AS reporting_item_key,
        count(*) AS observation_count,
        bool_or(o.quantity_available_flag) AS usable_observation_flag,
        bool_or(o.evidence_status = 'usable') AS exact_usable_flag,
        bool_or(o.evidence_status = 'usable_with_warning')
            AS usable_with_warning_flag,
        bool_or(o.evidence_status IN ('review_required', 'excluded'))
            AS review_observation_flag,
        array_agg(o.observation_key ORDER BY o.observation_key COLLATE "C")
            AS source_observation_keys
    FROM supply_work.supply_hf_inventory_routine_observation o
    WHERE o.product_key IN ('mrdt', 'act20', 'act40', 'act60', 'act80')
    GROUP BY o.hf_uid, o.business_month, o.product_key

    UNION ALL

    SELECT
        o.hf_uid,
        o.business_month,
        'primaquine_family',
        count(*),
        bool_or(o.quantity_available_flag),
        bool_or(o.evidence_status = 'usable'),
        bool_or(o.evidence_status = 'usable_with_warning'),
        bool_or(o.evidence_status IN ('review_required', 'excluded')),
        array_agg(o.observation_key ORDER BY o.observation_key COLLATE "C")
    FROM supply_work.supply_hf_inventory_routine_observation o
    WHERE o.product_key IN ('primaquine_15mg', 'primaquine_7_5mg')
    GROUP BY o.hf_uid, o.business_month
), classified AS (
    SELECT
        ep.*,
        coalesce(sr.submission_count, 0) AS submission_count,
        coalesce(sr.timing_eligible_submission_count, 0)
            AS timing_eligible_submission_count,
        coalesce(sr.timing_review_submission_count, 0)
            AS timing_review_submission_count,
        coalesce(sr.close_day_warning_flag, false) AS close_day_warning_flag,
        sr.first_submission_created_date,
        sr.last_submission_created_date,
        sr.max_submission_last_modified_date,
        sr.source_submission_uids,
        coalesce(pc.source_product_line_count, 0)
            AS source_product_line_count,
        coalesce(pc.eligible_source_product_line_count, 0)
            AS eligible_source_product_line_count,
        coalesce(pc.product_submission_count, 0) AS product_submission_count,
        pc.source_product_projection_keys,
        coalesce(ao.observation_count, 0) AS observation_count,
        coalesce(ao.usable_observation_flag, false)
            AS usable_observation_flag,
        coalesce(ao.exact_usable_flag, false) AS exact_usable_flag,
        coalesce(ao.usable_with_warning_flag, false)
            AS usable_with_warning_flag,
        coalesce(ao.review_observation_flag, false)
            AS review_observation_flag
    FROM expected_population ep
    LEFT JOIN submission_rollup sr
        ON sr.hf_uid = ep.hf_uid
       AND sr.business_month = ep.business_month
    LEFT JOIN product_candidate pc
        ON ep.coverage_grain <> 'hf_month'
       AND pc.hf_uid = ep.hf_uid
       AND pc.business_month = ep.business_month
       AND pc.reporting_item_key = ep.reporting_item_key
    LEFT JOIN accepted_observation ao
        ON ep.coverage_grain <> 'hf_month'
       AND ao.hf_uid = ep.hf_uid
       AND ao.business_month = ep.business_month
       AND ao.reporting_item_key = ep.reporting_item_key
), statused AS (
    SELECT
        c.*,
        c.submission_count > 0 AS submission_received_flag,
        CASE
            WHEN c.coverage_grain = 'hf_month'
                THEN c.submission_count > 0
            ELSE c.source_product_line_count > 0
        END AS reporting_item_received_flag,
        CASE
            WHEN c.coverage_grain = 'hf_month'
                THEN c.timing_eligible_submission_count > 0
            ELSE c.usable_observation_flag
        END AS usable_reporting_item_flag,
        CASE
            WHEN c.submission_count = 0
                THEN 'no_submission_as_of'
            WHEN c.coverage_grain = 'hf_month'
             AND c.timing_eligible_submission_count = 0
                THEN 'reported_needs_review'
            WHEN c.coverage_grain = 'hf_month'
             AND (
                 c.timing_review_submission_count > 0
                 OR c.close_day_warning_flag
                 OR c.submission_count > 1
             )
                THEN 'reported_usable_with_warning'
            WHEN c.coverage_grain = 'hf_month'
                THEN 'reported_usable'
            WHEN c.source_product_line_count = 0
                THEN 'report_received_item_not_reported'
            WHEN NOT c.usable_observation_flag
                THEN 'reported_needs_review'
            WHEN c.usable_with_warning_flag
              OR c.review_observation_flag
              OR c.eligible_source_product_line_count < c.source_product_line_count
                THEN 'reported_usable_with_warning'
            ELSE 'reported_usable'
        END AS reporting_state
    FROM classified c
)
SELECT
    md5(concat_ws(
        '|',
        p.semantic_rule_version,
        s.hf_uid,
        s.business_month::text,
        s.coverage_grain,
        s.reporting_item_key
    )) AS reporting_coverage_key,
    s.coverage_grain,
    s.reporting_item_key,
    s.reporting_item_label,
    s.reporting_item_label_ar,
    s.product_key,
    s.comparison_unit,
    s.applicability_status,
    true AS expected_reporting_item_flag,
    s.business_month,
    (s.business_month + interval '1 month - 1 day')::date
        AS business_month_end,
    s.hf_uid,
    s.target_hf_code,
    s.target_hf_name,
    s.target_list_key,
    s.assignment_uid,
    s.team_uid,
    s.target_bridge_method,
    s.target_quality_status,
    s.district_org_unit_uid,
    s.district_org_unit_code,
    s.district_org_unit_name,
    s.governorate_org_unit_uid,
    s.governorate_org_unit_code,
    s.governorate_org_unit_name,
    CASE
        WHEN s.district_org_unit_uid IS NOT NULL
         AND s.governorate_org_unit_uid IS NOT NULL
            THEN 'current_reference_mapped'
        WHEN s.district_org_unit_uid IS NOT NULL
          OR s.governorate_org_unit_uid IS NOT NULL
            THEN 'current_reference_partial'
        ELSE 'current_reference_missing'
    END AS current_org_hierarchy_status,
    s.submission_received_flag,
    s.reporting_item_received_flag,
    s.usable_reporting_item_flag,
    s.reporting_state,
    CASE s.reporting_state
        WHEN 'reported_usable' THEN 'Report usable'
        WHEN 'reported_usable_with_warning' THEN 'Report usable with warning'
        WHEN 'reported_needs_review' THEN 'Report received; needs review'
        WHEN 'report_received_item_not_reported'
            THEN 'Report received; item not reported'
        ELSE 'No report received as of data refresh'
    END AS reporting_state_label,
    CASE s.reporting_state
        WHEN 'reported_usable' THEN 'تقرير صالح للاحتساب'
        WHEN 'reported_usable_with_warning'
            THEN 'تقرير صالح مع تنبيه'
        WHEN 'reported_needs_review' THEN 'تقرير وصل ويحتاج مراجعة'
        WHEN 'report_received_item_not_reported'
            THEN 'التقرير وصل ولم يذكر الصنف'
        ELSE 'لم يصل تقرير حتى تاريخ تحديث البيانات'
    END AS reporting_state_label_ar,
    CASE
        WHEN s.usable_reporting_item_flag THEN 'usable'
        WHEN s.submission_received_flag THEN 'received_needs_review'
        ELSE 'no_submission_as_of'
    END AS management_reporting_state,
    CASE
        WHEN s.usable_reporting_item_flag THEN 'Usable report'
        WHEN s.submission_received_flag THEN 'Report received; needs review'
        ELSE 'No report received as of data refresh'
    END AS management_reporting_state_label,
    CASE
        WHEN s.usable_reporting_item_flag THEN 'تقرير صالح للاحتساب'
        WHEN s.submission_received_flag THEN 'تقرير وصل ويحتاج مراجعة'
        ELSE 'لم يصل تقرير حتى تاريخ تحديث البيانات'
    END AS management_reporting_state_label_ar,
    s.submission_count,
    s.timing_eligible_submission_count,
    s.timing_review_submission_count,
    s.close_day_warning_flag,
    s.source_product_line_count,
    s.eligible_source_product_line_count,
    s.product_submission_count,
    s.observation_count,
    s.first_submission_created_date,
    s.last_submission_created_date,
    s.max_submission_last_modified_date,
    s.source_submission_uids,
    s.source_product_projection_keys,
    p.roster_rule_version,
    p.applicability_rule_version,
    p.data_as_of_timestamp,
    m.source_standing_key,
    m.routine_max_submission_created_date,
    m.routine_max_submission_last_modified_date,
    m.org_unit_reference_last_modified_date,
    m.build_timestamp AS lower_layer_build_timestamp,
    p.semantic_rule_version,
    p.semantic_build_timestamp
FROM statused s
CROSS JOIN parameters p
CROSS JOIN supply_work.supply_hf_inventory_build_metadata m;

CREATE UNIQUE INDEX supply_hf_reporting_coverage_semantic_key_idx
    ON supply_work.supply_hf_reporting_coverage_semantic (
        reporting_coverage_key
    );
CREATE UNIQUE INDEX supply_hf_reporting_coverage_semantic_grain_idx
    ON supply_work.supply_hf_reporting_coverage_semantic (
        hf_uid,
        business_month,
        coverage_grain,
        reporting_item_key,
        semantic_rule_version
    );
CREATE INDEX supply_hf_reporting_coverage_semantic_lookup_idx
    ON supply_work.supply_hf_reporting_coverage_semantic (
        coverage_grain,
        business_month,
        reporting_item_key,
        reporting_state
    );

COMMENT ON TABLE supply_work.supply_hf_reporting_coverage_semantic IS
    'Expected routine HF/month reporting and bounded universal-product coverage from the declared 1,512-HF January-2026 roster. dRDT, artesunate injection, and primaquine strength-specific denominators remain outside this table; no due, late, overdue, or finality claim is made.';

ANALYZE supply_work.supply_hf_inventory_latest_position_semantic;
ANALYZE supply_work.supply_hf_inventory_monthly_change_semantic;
ANALYZE supply_work.supply_hf_reporting_coverage_semantic;

COMMIT;
