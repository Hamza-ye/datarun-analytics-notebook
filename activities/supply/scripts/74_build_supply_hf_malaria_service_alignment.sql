\set ON_ERROR_STOP on

BEGIN;

CREATE SCHEMA IF NOT EXISTS supply_work;

DROP TABLE IF EXISTS
    supply_work.supply_hf_malaria_service_alignment_semantic;

CREATE TABLE supply_work.supply_hf_malaria_service_alignment_semantic AS
WITH stock_source AS (
    SELECT
        semantic_monthly_change_key,
        hf_uid,
        target_hf_code,
        target_hf_name,
        district_org_unit_uid,
        district_org_unit_code,
        district_org_unit_name,
        governorate_org_unit_uid,
        governorate_org_unit_code,
        governorate_org_unit_name,
        current_org_hierarchy_status,
        product_key,
        comparison_unit,
        business_month,
        interval_type,
        comparison_basis_label,
        basis_position_key,
        basis_position_method,
        basis_effective_date,
        closing_position_key,
        closing_effective_date,
        bounded_apparent_consumption_quantity,
        evidence_status,
        reason_codes,
        source_standing_key,
        routine_max_submission_created_date,
        routine_max_submission_last_modified_date,
        amdd_max_submission_created_date,
        amdd_max_submission_last_modified_date,
        org_unit_reference_last_modified_date,
        lower_layer_build_timestamp,
        semantic_rule_version AS stock_semantic_rule_version,
        semantic_build_timestamp AS stock_semantic_build_timestamp
    FROM supply_work.supply_hf_inventory_monthly_change_semantic
), single_product_families AS (
    SELECT
        CASE product_key
            WHEN 'mrdt' THEN 'mrdt_to_rdt_examinations'
            WHEN 'act20' THEN 'act20_to_under5_confirmed_cases'
            WHEN 'primaquine_7_5mg'
                THEN 'primaquine_7_5mg_to_under5_confirmed_cases'
            WHEN 'artesunate_injection'
                THEN 'artesunate_injection_to_inpatient_admissions'
        END AS comparison_family,
        hf_uid,
        target_hf_code,
        target_hf_name,
        district_org_unit_uid,
        district_org_unit_code,
        district_org_unit_name,
        governorate_org_unit_uid,
        governorate_org_unit_code,
        governorate_org_unit_name,
        current_org_hierarchy_status,
        business_month,
        interval_type,
        comparison_basis_label,
        basis_effective_date,
        closing_effective_date,
        comparison_unit AS stock_quantity_unit,
        bounded_apparent_consumption_quantity AS stock_apparent_use_quantity,
        CASE
            WHEN basis_effective_date IS NULL
              OR closing_effective_date IS NULL
              OR closing_effective_date <= basis_effective_date
                THEN 'stock_interval_unavailable'
            WHEN bounded_apparent_consumption_quantity IS NULL
                THEN 'stock_apparent_use_unavailable'
            ELSE 'eligible'
        END AS stock_family_status,
        1::integer AS stock_component_count,
        ARRAY[product_key]::text[] AS stock_component_products,
        ARRAY[semantic_monthly_change_key]::text[]
            AS stock_component_monthly_change_keys,
        jsonb_build_object(
            product_key,
            jsonb_build_object(
                'monthly_change_key', semantic_monthly_change_key,
                'basis_position_key', basis_position_key,
                'closing_position_key', closing_position_key,
                'evidence_status', evidence_status,
                'reason_codes', reason_codes
            )
        ) AS stock_component_evidence,
        source_standing_key,
        routine_max_submission_created_date,
        routine_max_submission_last_modified_date,
        amdd_max_submission_created_date,
        amdd_max_submission_last_modified_date,
        org_unit_reference_last_modified_date,
        lower_layer_build_timestamp,
        stock_semantic_rule_version,
        stock_semantic_build_timestamp
    FROM stock_source
    WHERE product_key IN (
        'mrdt',
        'act20',
        'primaquine_7_5mg',
        'artesunate_injection'
    )
), act_total_family AS (
    SELECT
        'total_act_courses_to_confirmed_cases'::text AS comparison_family,
        hf_uid,
        min(target_hf_code) AS target_hf_code,
        min(target_hf_name) AS target_hf_name,
        min(district_org_unit_uid) AS district_org_unit_uid,
        min(district_org_unit_code) AS district_org_unit_code,
        min(district_org_unit_name) AS district_org_unit_name,
        min(governorate_org_unit_uid) AS governorate_org_unit_uid,
        min(governorate_org_unit_code) AS governorate_org_unit_code,
        min(governorate_org_unit_name) AS governorate_org_unit_name,
        min(current_org_hierarchy_status) AS current_org_hierarchy_status,
        business_month,
        min(interval_type) AS interval_type,
        min(comparison_basis_label) AS comparison_basis_label,
        CASE
            WHEN count(*) = 4
             AND count(DISTINCT product_key) = 4
             AND count(bounded_apparent_consumption_quantity) = 4
             AND count(DISTINCT basis_effective_date) = 1
                THEN min(basis_effective_date)
        END AS basis_effective_date,
        CASE
            WHEN count(*) = 4
             AND count(DISTINCT product_key) = 4
             AND count(bounded_apparent_consumption_quantity) = 4
             AND count(DISTINCT closing_effective_date) = 1
                THEN min(closing_effective_date)
        END AS closing_effective_date,
        'treatment_course'::text AS stock_quantity_unit,
        CASE
            WHEN count(*) = 4
             AND count(DISTINCT product_key) = 4
             AND count(bounded_apparent_consumption_quantity) = 4
             AND count(DISTINCT basis_effective_date) = 1
             AND count(DISTINCT closing_effective_date) = 1
             AND min(closing_effective_date) > min(basis_effective_date)
                THEN sum(bounded_apparent_consumption_quantity)
        END AS stock_apparent_use_quantity,
        CASE
            WHEN count(*) <> 4 OR count(DISTINCT product_key) <> 4
                THEN 'stock_family_incomplete'
            WHEN count(bounded_apparent_consumption_quantity) <> 4
                THEN 'stock_apparent_use_unavailable'
            WHEN count(DISTINCT basis_effective_date) <> 1
              OR count(DISTINCT closing_effective_date) <> 1
              OR min(closing_effective_date) <= min(basis_effective_date)
                THEN 'stock_component_interval_mismatch'
            ELSE 'eligible'
        END AS stock_family_status,
        count(*)::integer AS stock_component_count,
        array_agg(product_key ORDER BY product_key)::text[]
            AS stock_component_products,
        array_agg(
            semantic_monthly_change_key ORDER BY product_key
        )::text[] AS stock_component_monthly_change_keys,
        jsonb_object_agg(
            product_key,
            jsonb_build_object(
                'monthly_change_key', semantic_monthly_change_key,
                'basis_position_key', basis_position_key,
                'closing_position_key', closing_position_key,
                'evidence_status', evidence_status,
                'reason_codes', reason_codes
            ) ORDER BY product_key
        ) AS stock_component_evidence,
        min(source_standing_key) AS source_standing_key,
        max(routine_max_submission_created_date)
            AS routine_max_submission_created_date,
        max(routine_max_submission_last_modified_date)
            AS routine_max_submission_last_modified_date,
        max(amdd_max_submission_created_date)
            AS amdd_max_submission_created_date,
        max(amdd_max_submission_last_modified_date)
            AS amdd_max_submission_last_modified_date,
        max(org_unit_reference_last_modified_date)
            AS org_unit_reference_last_modified_date,
        max(lower_layer_build_timestamp) AS lower_layer_build_timestamp,
        min(stock_semantic_rule_version) AS stock_semantic_rule_version,
        max(stock_semantic_build_timestamp) AS stock_semantic_build_timestamp
    FROM stock_source
    WHERE product_key IN ('act20', 'act40', 'act60', 'act80')
    GROUP BY hf_uid, business_month
), primaquine_total_family AS (
    SELECT
        'total_primaquine_tablets_to_confirmed_cases'::text
            AS comparison_family,
        hf_uid,
        min(target_hf_code) AS target_hf_code,
        min(target_hf_name) AS target_hf_name,
        min(district_org_unit_uid) AS district_org_unit_uid,
        min(district_org_unit_code) AS district_org_unit_code,
        min(district_org_unit_name) AS district_org_unit_name,
        min(governorate_org_unit_uid) AS governorate_org_unit_uid,
        min(governorate_org_unit_code) AS governorate_org_unit_code,
        min(governorate_org_unit_name) AS governorate_org_unit_name,
        min(current_org_hierarchy_status) AS current_org_hierarchy_status,
        business_month,
        min(interval_type) AS interval_type,
        min(comparison_basis_label) AS comparison_basis_label,
        CASE
            WHEN count(*) = count(bounded_apparent_consumption_quantity)
             AND count(DISTINCT basis_effective_date) = 1
                THEN min(basis_effective_date)
        END AS basis_effective_date,
        CASE
            WHEN count(*) = count(bounded_apparent_consumption_quantity)
             AND count(DISTINCT closing_effective_date) = 1
                THEN min(closing_effective_date)
        END AS closing_effective_date,
        'tablet'::text AS stock_quantity_unit,
        CASE
            WHEN count(*) = count(bounded_apparent_consumption_quantity)
             AND count(DISTINCT basis_effective_date) = 1
             AND count(DISTINCT closing_effective_date) = 1
             AND min(closing_effective_date) > min(basis_effective_date)
                THEN sum(bounded_apparent_consumption_quantity)
        END AS stock_apparent_use_quantity,
        CASE
            WHEN count(*) <> count(DISTINCT product_key)
              OR count(DISTINCT product_key) NOT BETWEEN 1 AND 2
                THEN 'stock_family_component_collision'
            WHEN count(*) <> count(bounded_apparent_consumption_quantity)
                THEN 'stock_apparent_use_unavailable'
            WHEN count(DISTINCT basis_effective_date) <> 1
              OR count(DISTINCT closing_effective_date) <> 1
              OR min(closing_effective_date) <= min(basis_effective_date)
                THEN 'stock_component_interval_mismatch'
            ELSE 'eligible_observed_strengths'
        END AS stock_family_status,
        count(*)::integer AS stock_component_count,
        array_agg(product_key ORDER BY product_key)::text[]
            AS stock_component_products,
        array_agg(
            semantic_monthly_change_key ORDER BY product_key
        )::text[] AS stock_component_monthly_change_keys,
        jsonb_object_agg(
            product_key,
            jsonb_build_object(
                'monthly_change_key', semantic_monthly_change_key,
                'basis_position_key', basis_position_key,
                'closing_position_key', closing_position_key,
                'evidence_status', evidence_status,
                'reason_codes', reason_codes
            ) ORDER BY product_key
        ) AS stock_component_evidence,
        min(source_standing_key) AS source_standing_key,
        max(routine_max_submission_created_date)
            AS routine_max_submission_created_date,
        max(routine_max_submission_last_modified_date)
            AS routine_max_submission_last_modified_date,
        max(amdd_max_submission_created_date)
            AS amdd_max_submission_created_date,
        max(amdd_max_submission_last_modified_date)
            AS amdd_max_submission_last_modified_date,
        max(org_unit_reference_last_modified_date)
            AS org_unit_reference_last_modified_date,
        max(lower_layer_build_timestamp) AS lower_layer_build_timestamp,
        min(stock_semantic_rule_version) AS stock_semantic_rule_version,
        max(stock_semantic_build_timestamp) AS stock_semantic_build_timestamp
    FROM stock_source
    WHERE product_key IN ('primaquine_15mg', 'primaquine_7_5mg')
    GROUP BY hf_uid, business_month
), stock_families AS (
    SELECT * FROM single_product_families
    UNION ALL
    SELECT * FROM act_total_family
    UNION ALL
    SELECT * FROM primaquine_total_family
), family_semantics AS (
    SELECT
        f.*,
        CASE f.comparison_family
            WHEN 'mrdt_to_rdt_examinations'
                THEN 'rdt_examined_total'
            WHEN 'act20_to_under5_confirmed_cases'
                THEN 'under5_confirmed_cases'
            WHEN 'primaquine_7_5mg_to_under5_confirmed_cases'
                THEN 'under5_confirmed_cases'
            WHEN 'artesunate_injection_to_inpatient_admissions'
                THEN 'inpatient_admissions'
            WHEN 'total_act_courses_to_confirmed_cases'
                THEN 'confirmed_cases'
            WHEN 'total_primaquine_tablets_to_confirmed_cases'
                THEN 'confirmed_cases'
        END AS surveillance_metric_key,
        CASE f.comparison_family
            WHEN 'mrdt_to_rdt_examinations' THEN 'examination'
            WHEN 'act20_to_under5_confirmed_cases' THEN 'confirmed_case'
            WHEN 'primaquine_7_5mg_to_under5_confirmed_cases'
                THEN 'confirmed_case'
            WHEN 'artesunate_injection_to_inpatient_admissions'
                THEN 'inpatient_admission'
            WHEN 'total_act_courses_to_confirmed_cases'
                THEN 'confirmed_case'
            WHEN 'total_primaquine_tablets_to_confirmed_cases'
                THEN 'confirmed_case'
        END AS surveillance_metric_unit,
        CASE f.comparison_family
            WHEN 'mrdt_to_rdt_examinations'
                THEN 'mRDT apparent use vs RDT examinations'
            WHEN 'act20_to_under5_confirmed_cases'
                THEN 'ACT20 apparent use vs confirmed cases under 5'
            WHEN 'primaquine_7_5mg_to_under5_confirmed_cases'
                THEN 'Primaquine 7.5 mg apparent use vs confirmed cases under 5'
            WHEN 'artesunate_injection_to_inpatient_admissions'
                THEN 'Artesunate injection apparent use vs malaria inpatient admissions'
            WHEN 'total_act_courses_to_confirmed_cases'
                THEN 'Total ACT-course apparent use vs confirmed cases'
            WHEN 'total_primaquine_tablets_to_confirmed_cases'
                THEN 'Primaquine-tablet apparent use vs confirmed cases'
        END AS comparison_label,
        CASE f.comparison_family
            WHEN 'primaquine_7_5mg_to_under5_confirmed_cases'
                THEN 'secondary_pediatric'
            WHEN 'artesunate_injection_to_inpatient_admissions'
                THEN 'selective_severe_case'
            ELSE 'primary'
        END AS comparison_priority,
        CASE
            WHEN f.basis_effective_date IS NOT NULL
             AND f.closing_effective_date IS NOT NULL
             AND f.closing_effective_date > f.basis_effective_date
                THEN (f.closing_effective_date - f.basis_effective_date)::integer
        END AS stock_interval_day_count,
        md5(concat_ws(
            '|',
            'hf_malaria_service_alignment_v1',
            f.comparison_family,
            f.hf_uid,
            f.business_month,
            coalesce(f.basis_effective_date::text, 'no_basis'),
            coalesce(f.closing_effective_date::text, 'no_closing'),
            array_to_string(f.stock_component_monthly_change_keys, ',')
        )) AS alignment_key
    FROM stock_families f
), canonical_surveillance_hf AS (
    SELECT DISTINCT ON (hf_code)
        hf_code,
        hf_name,
        hf_mapping_status,
        period_start_date AS latest_period_start_date
    FROM surveillance.malaria_hf_period_fact
    WHERE NOT facility_is_synthetic
      AND hf_code IS NOT NULL
    ORDER BY
        hf_code,
        period_start_date DESC,
        built_at DESC,
        hf_name COLLATE "C"
), expected_weeks AS (
    SELECT
        f.alignment_key,
        count(*)::integer AS expected_surveillance_week_count
    FROM family_semantics f
    CROSS JOIN LATERAL generate_series(
        date_trunc(
            'week',
            (f.basis_effective_date + 1)::timestamp
        )::date,
        date_trunc('week', f.closing_effective_date::timestamp)::date,
        interval '7 days'
    ) expected_week_start
    WHERE f.basis_effective_date IS NOT NULL
      AND f.closing_effective_date > f.basis_effective_date
    GROUP BY f.alignment_key
), surveillance_overlap AS (
    SELECT
        f.alignment_key,
        count(*)::integer AS observed_surveillance_week_count,
        min(s.period_start_date) AS first_surveillance_week_start,
        max(s.period_start_date) AS last_surveillance_week_start,
        sum(
            least(f.closing_effective_date, s.period_start_date + 6)
            - greatest(f.basis_effective_date + 1, s.period_start_date)
            + 1
        )::integer AS covered_interval_day_count,
        sum(
            CASE f.surveillance_metric_key
                WHEN 'rdt_examined_total' THEN s.rdt_examined_total
                WHEN 'confirmed_cases' THEN s.confirmed_cases
                WHEN 'under5_confirmed_cases' THEN
                    coalesce(s.male_under_5_rdt_positive, 0)
                    + coalesce(s.male_under_5_microscopy_positive, 0)
                    + coalesce(s.female_under_5_rdt_positive, 0)
                    + coalesce(s.female_under_5_microscopy_positive, 0)
                WHEN 'inpatient_admissions' THEN s.inpatient_admissions
            END
        )::numeric AS overlapping_week_activity_observed_quantity,
        sum(
            (
                CASE f.surveillance_metric_key
                    WHEN 'rdt_examined_total' THEN s.rdt_examined_total
                    WHEN 'confirmed_cases' THEN s.confirmed_cases
                    WHEN 'under5_confirmed_cases' THEN
                        coalesce(s.male_under_5_rdt_positive, 0)
                        + coalesce(s.male_under_5_microscopy_positive, 0)
                        + coalesce(s.female_under_5_rdt_positive, 0)
                        + coalesce(s.female_under_5_microscopy_positive, 0)
                    WHEN 'inpatient_admissions' THEN s.inpatient_admissions
                END
            )::numeric
            * (
                least(f.closing_effective_date, s.period_start_date + 6)
                - greatest(f.basis_effective_date + 1, s.period_start_date)
                + 1
            )::numeric / 7
        ) AS interval_allocated_activity_estimate,
        array_agg(
            concat_ws(
                '|',
                s.period_type,
                s.year,
                s.week,
                s.hf_code
            ) ORDER BY s.period_start_date
        )::text[] AS surveillance_period_trace_keys
    FROM family_semantics f
    JOIN surveillance.malaria_hf_period_fact s
        ON s.period_type = 'W'
       AND NOT s.facility_is_synthetic
       AND s.hf_code = f.target_hf_code
       AND s.period_start_date <= f.closing_effective_date
       AND s.period_start_date + 6 > f.basis_effective_date
    WHERE f.basis_effective_date IS NOT NULL
      AND f.closing_effective_date > f.basis_effective_date
    GROUP BY f.alignment_key
), surveillance_metadata AS (
    SELECT
        max(period_start_date) FILTER (
            WHERE period_type = 'W'
              AND NOT facility_is_synthetic
        ) AS surveillance_max_week_start_date,
        max(built_at) AS surveillance_max_build_timestamp
    FROM surveillance.malaria_hf_period_fact
), build_metadata AS (
    SELECT
        'hf_malaria_service_alignment_v1'::text
            AS alignment_rule_version,
        statement_timestamp() AS alignment_build_timestamp
)
SELECT
    f.alignment_key,
    f.hf_uid,
    f.target_hf_code,
    f.target_hf_name,
    c.hf_code AS surveillance_hf_code,
    c.hf_name AS surveillance_hf_name,
    CASE
        WHEN c.hf_code IS NOT NULL THEN 'canonical_code_exact'
        ELSE 'no_exact_canonical_surveillance_hf'
    END AS hf_identity_match_status,
    c.hf_mapping_status AS surveillance_hf_mapping_status,
    f.district_org_unit_uid,
    f.district_org_unit_code,
    f.district_org_unit_name,
    f.governorate_org_unit_uid,
    f.governorate_org_unit_code,
    f.governorate_org_unit_name,
    f.current_org_hierarchy_status,
    f.business_month,
    f.interval_type,
    f.comparison_basis_label,
    f.basis_effective_date AS stock_interval_start_exclusive,
    f.closing_effective_date AS stock_interval_end_inclusive,
    f.stock_interval_day_count,
    f.comparison_family,
    f.comparison_label,
    f.comparison_priority,
    f.stock_quantity_unit,
    f.stock_apparent_use_quantity,
    CASE
        WHEN f.stock_apparent_use_quantity IS NOT NULL
         AND f.stock_interval_day_count > 0
            THEN f.stock_apparent_use_quantity
                * 30 / f.stock_interval_day_count
    END AS stock_apparent_use_30_day_equivalent,
    f.stock_family_status,
    f.stock_component_count,
    f.stock_component_products,
    f.stock_component_monthly_change_keys,
    f.stock_component_evidence,
    f.surveillance_metric_key,
    f.surveillance_metric_unit,
    coalesce(e.expected_surveillance_week_count, 0)
        AS expected_surveillance_week_count,
    coalesce(o.observed_surveillance_week_count, 0)
        AS observed_surveillance_week_count,
    o.first_surveillance_week_start,
    o.last_surveillance_week_start,
    coalesce(o.covered_interval_day_count, 0)
        AS covered_interval_day_count,
    o.overlapping_week_activity_observed_quantity,
    o.interval_allocated_activity_estimate,
    CASE
        WHEN o.interval_allocated_activity_estimate IS NOT NULL
         AND f.stock_interval_day_count > 0
            THEN o.interval_allocated_activity_estimate
                * 30 / f.stock_interval_day_count
    END AS interval_activity_30_day_equivalent_estimate,
    CASE
        WHEN f.stock_family_status NOT IN (
            'eligible', 'eligible_observed_strengths'
        ) THEN 'stock_not_comparable'
        WHEN c.hf_code IS NULL THEN 'hf_not_exactly_matched'
        WHEN coalesce(e.expected_surveillance_week_count, 0) = 0
            THEN 'invalid_or_empty_stock_interval'
        WHEN coalesce(o.observed_surveillance_week_count, 0) = 0
            THEN 'no_surveillance_periods_in_interval'
        WHEN o.observed_surveillance_week_count
             < e.expected_surveillance_week_count
            THEN 'partial_surveillance_period_coverage'
        WHEN o.observed_surveillance_week_count
             > e.expected_surveillance_week_count
            THEN 'surveillance_period_collision'
        ELSE 'complete'
    END AS alignment_status,
    coalesce(
        f.stock_family_status IN (
            'eligible', 'eligible_observed_strengths'
        )
        AND c.hf_code IS NOT NULL
        AND e.expected_surveillance_week_count > 0
        AND o.observed_surveillance_week_count
            = e.expected_surveillance_week_count
        AND o.covered_interval_day_count = f.stock_interval_day_count,
        false
    ) AS correlation_eligible_flag,
    coalesce(o.interval_allocated_activity_estimate = 0, false)
        AS interval_activity_zero_flag,
    coalesce(
        f.stock_apparent_use_quantity IS NOT NULL
        AND c.hf_code IS NOT NULL
        AND o.interval_allocated_activity_estimate IS NOT NULL,
        false
    ) AS diagnostic_pair_available_flag,
    CASE
        WHEN f.stock_apparent_use_quantity IS NOT NULL
         AND c.hf_code IS NOT NULL
         AND o.interval_allocated_activity_estimate <> 0
            THEN f.stock_apparent_use_quantity
                / o.interval_allocated_activity_estimate
    END AS diagnostic_stock_to_available_activity_ratio,
    CASE
        WHEN f.stock_family_status IN (
            'eligible', 'eligible_observed_strengths'
        )
         AND c.hf_code IS NOT NULL
         AND e.expected_surveillance_week_count > 0
         AND o.observed_surveillance_week_count
             = e.expected_surveillance_week_count
         AND o.covered_interval_day_count = f.stock_interval_day_count
         AND o.interval_allocated_activity_estimate <> 0
            THEN f.stock_apparent_use_quantity
                / o.interval_allocated_activity_estimate
    END AS stock_to_interval_activity_ratio,
    coalesce(
        o.surveillance_period_trace_keys,
        ARRAY[]::text[]
    ) AS surveillance_period_trace_keys,
    f.source_standing_key,
    f.routine_max_submission_created_date,
    f.routine_max_submission_last_modified_date,
    f.amdd_max_submission_created_date,
    f.amdd_max_submission_last_modified_date,
    f.org_unit_reference_last_modified_date,
    f.lower_layer_build_timestamp,
    f.stock_semantic_rule_version,
    f.stock_semantic_build_timestamp,
    sm.surveillance_max_week_start_date,
    sm.surveillance_max_build_timestamp,
    bm.alignment_rule_version,
    bm.alignment_build_timestamp
FROM family_semantics f
LEFT JOIN canonical_surveillance_hf c
    ON c.hf_code = f.target_hf_code
LEFT JOIN expected_weeks e
    USING (alignment_key)
LEFT JOIN surveillance_overlap o
    USING (alignment_key)
CROSS JOIN surveillance_metadata sm
CROSS JOIN build_metadata bm;

ALTER TABLE supply_work.supply_hf_malaria_service_alignment_semantic
    ADD COLUMN latest_family_aligned_month_flag boolean NOT NULL DEFAULT false,
    ADD COLUMN latest_primary_aligned_month_flag boolean NOT NULL DEFAULT false,
    ADD COLUMN comparison_label_ar text,
    ADD COLUMN interval_type_label_ar text,
    ADD COLUMN interval_type_label_en text,
    ADD COLUMN stock_family_status_label_ar text,
    ADD COLUMN stock_family_status_label_en text,
    ADD COLUMN alignment_status_label_ar text,
    ADD COLUMN alignment_status_label_en text;

UPDATE supply_work.supply_hf_malaria_service_alignment_semantic
SET
    comparison_label_ar = CASE comparison_family
        WHEN 'mrdt_to_rdt_examinations'
            THEN 'استهلاك mRDT الظاهري مقابل فحوصات RDT'
        WHEN 'act20_to_under5_confirmed_cases'
            THEN 'استهلاك ACT20 الظاهري مقابل الحالات المؤكدة دون الخامسة'
        WHEN 'primaquine_7_5mg_to_under5_confirmed_cases'
            THEN 'استهلاك بريماكوين 7.5 ملغ الظاهري مقابل الحالات المؤكدة دون الخامسة'
        WHEN 'artesunate_injection_to_inpatient_admissions'
            THEN 'استهلاك حقن الأرتيسونات الظاهري مقابل حالات تنويم الملاريا'
        WHEN 'total_act_courses_to_confirmed_cases'
            THEN 'استهلاك دورات ACT الظاهري مقابل الحالات المؤكدة'
        WHEN 'total_primaquine_tablets_to_confirmed_cases'
            THEN 'استهلاك أقراص البريماكوين الظاهري مقابل الحالات المؤكدة'
    END,
    interval_type_label_ar = CASE interval_type
        WHEN 'campaign_opening_to_routine_closing'
            THEN 'من رصيد الحملة الافتتاحي إلى أول إقفال روتيني متاح'
        WHEN 'consecutive_routine_closing'
            THEN 'بين إقفالين روتينيين متتاليين'
        ELSE 'لا توجد نقطة بداية قابلة للمقارنة'
    END,
    interval_type_label_en = CASE interval_type
        WHEN 'campaign_opening_to_routine_closing'
            THEN 'Campaign opening to first available routine closing'
        WHEN 'consecutive_routine_closing'
            THEN 'Between consecutive routine closings'
        ELSE 'No usable comparison basis'
    END,
    stock_family_status_label_ar = CASE stock_family_status
        WHEN 'eligible' THEN 'الاستهلاك الظاهري قابل للاحتساب'
        WHEN 'eligible_observed_strengths'
            THEN 'قابل للاحتساب لأصناف البريماكوين المسجلة'
        WHEN 'stock_interval_unavailable' THEN 'لا تتوفر فترة مخزون صالحة'
        WHEN 'stock_apparent_use_unavailable'
            THEN 'لا يمكن احتساب الاستهلاك الظاهري'
        WHEN 'stock_family_incomplete' THEN 'بيانات أصناف ACT غير مكتملة'
        WHEN 'stock_component_interval_mismatch'
            THEN 'تواريخ أصناف المخزون غير متطابقة'
        ELSE 'بيانات أصناف المخزون غير مكتملة'
    END,
    stock_family_status_label_en = CASE stock_family_status
        WHEN 'eligible' THEN 'Apparent stock use can be calculated'
        WHEN 'eligible_observed_strengths'
            THEN 'Calculable for reported primaquine strengths'
        WHEN 'stock_interval_unavailable'
            THEN 'No valid stock interval'
        WHEN 'stock_apparent_use_unavailable'
            THEN 'Apparent stock use cannot be calculated'
        WHEN 'stock_family_incomplete' THEN 'ACT product data are incomplete'
        WHEN 'stock_component_interval_mismatch'
            THEN 'Stock product dates do not match'
        ELSE 'Stock product data are incomplete'
    END,
    alignment_status_label_ar = CASE alignment_status
        WHEN 'complete' THEN 'دخل المؤشر'
        WHEN 'stock_not_comparable'
            THEN 'لا تتوفر حركة مخزون قابلة للاحتساب'
        WHEN 'hf_not_exactly_matched'
            THEN 'رمز المرفق غير متطابق بين المصدرين'
        WHEN 'invalid_or_empty_stock_interval'
            THEN 'تواريخ فترة المخزون غير صالحة'
        WHEN 'no_surveillance_periods_in_interval'
            THEN 'لا توجد بيانات ترصد للفترة'
        WHEN 'partial_surveillance_period_coverage'
            THEN 'بيانات الترصد لا تغطي كامل الفترة'
        WHEN 'surveillance_period_collision'
            THEN 'يوجد أكثر من سجل ترصد للأسبوع نفسه'
    END,
    alignment_status_label_en = CASE alignment_status
        WHEN 'complete' THEN 'Included in indicator'
        WHEN 'stock_not_comparable'
            THEN 'No calculable stock movement'
        WHEN 'hf_not_exactly_matched'
            THEN 'HF code does not match across sources'
        WHEN 'invalid_or_empty_stock_interval'
            THEN 'Stock interval dates are invalid'
        WHEN 'no_surveillance_periods_in_interval'
            THEN 'No surveillance data for interval'
        WHEN 'partial_surveillance_period_coverage'
            THEN 'Surveillance does not cover full interval'
        WHEN 'surveillance_period_collision'
            THEN 'More than one surveillance record for a week'
    END;

WITH latest_family_month AS (
    SELECT
        comparison_family,
        max(business_month) AS business_month
    FROM supply_work.supply_hf_malaria_service_alignment_semantic
    WHERE correlation_eligible_flag
    GROUP BY comparison_family
)
UPDATE supply_work.supply_hf_malaria_service_alignment_semantic a
SET latest_family_aligned_month_flag = true
FROM latest_family_month l
WHERE l.comparison_family = a.comparison_family
  AND l.business_month = a.business_month;

WITH primary_ready_month AS (
    SELECT business_month
    FROM supply_work.supply_hf_malaria_service_alignment_semantic
    WHERE correlation_eligible_flag
      AND comparison_family IN (
          'mrdt_to_rdt_examinations',
          'total_act_courses_to_confirmed_cases',
          'total_primaquine_tablets_to_confirmed_cases'
      )
    GROUP BY business_month
    HAVING count(DISTINCT comparison_family) = 3
), latest_primary_month AS (
    SELECT max(business_month) AS business_month
    FROM primary_ready_month
)
UPDATE supply_work.supply_hf_malaria_service_alignment_semantic a
SET latest_primary_aligned_month_flag = true
FROM latest_primary_month l
WHERE l.business_month = a.business_month;

CREATE UNIQUE INDEX supply_hf_malaria_service_alignment_key_idx
    ON supply_work.supply_hf_malaria_service_alignment_semantic (
        alignment_key
    );
CREATE UNIQUE INDEX supply_hf_malaria_service_alignment_grain_idx
    ON supply_work.supply_hf_malaria_service_alignment_semantic (
        hf_uid,
        business_month,
        comparison_family,
        alignment_rule_version
    );
CREATE INDEX supply_hf_malaria_service_alignment_period_idx
    ON supply_work.supply_hf_malaria_service_alignment_semantic (
        business_month,
        comparison_family,
        correlation_eligible_flag
    );
CREATE INDEX supply_hf_malaria_service_alignment_geography_idx
    ON supply_work.supply_hf_malaria_service_alignment_semantic (
        governorate_org_unit_uid,
        district_org_unit_uid,
        business_month
    );
CREATE INDEX supply_hf_malaria_service_alignment_status_idx
    ON supply_work.supply_hf_malaria_service_alignment_semantic (
        alignment_status,
        stock_family_status,
        hf_identity_match_status
    );

COMMENT ON TABLE
    supply_work.supply_hf_malaria_service_alignment_semantic IS
    'One row per HF, stock business month, and clinical comparison family. Aligns the exact stock interval (basis date, closing date] to exact canonical-HF weekly malaria facts, retains full-week observed totals and a clearly labelled overlap-day allocation estimate, and never changes the routine or surveillance facts.';

COMMENT ON COLUMN
    supply_work.supply_hf_malaria_service_alignment_semantic.interval_allocated_activity_estimate IS
    'Analytical estimate allocating each overlapping weekly surveillance total by overlap days divided by seven; it is not an observed daily total.';

COMMENT ON COLUMN
    supply_work.supply_hf_malaria_service_alignment_semantic.stock_apparent_use_30_day_equivalent IS
    'Exact-interval stock apparent use normalized to 30 days so intervals of different lengths can be compared; the raw interval quantity remains authoritative for trace.';

COMMENT ON COLUMN
    supply_work.supply_hf_malaria_service_alignment_semantic.interval_activity_30_day_equivalent_estimate IS
    'Overlap-day allocated surveillance estimate normalized to 30 days for comparison across unequal stock intervals; it remains an analytical time allocation.';

COMMENT ON COLUMN
    supply_work.supply_hf_malaria_service_alignment_semantic.stock_to_interval_activity_ratio IS
    'Stock apparent-use quantity divided by the overlap-day allocated surveillance estimate, only when stock, exact HF identity, and complete interval-week coverage are eligible; this is a comparison ratio, not a treatment-adequacy standard.';

COMMENT ON COLUMN
    supply_work.supply_hf_malaria_service_alignment_semantic.diagnostic_stock_to_available_activity_ratio IS
    'Counterfactual review ratio whenever both stock use and any interval-overlap activity are present, including excluded partial-coverage rows. It demonstrates measurable exclusion impact and must not replace the strict correlation-eligible ratio.';

COMMENT ON COLUMN
    supply_work.supply_hf_malaria_service_alignment_semantic.latest_primary_aligned_month_flag IS
    'True for the latest business month having eligible exact-interval rows in all three primary comparisons: mRDT/tests, total ACT/confirmed cases, and reported primaquine/confirmed cases. It is derived at every rebuild and is not hard-coded to a month.';

ANALYZE supply_work.supply_hf_malaria_service_alignment_semantic;

COMMIT;
