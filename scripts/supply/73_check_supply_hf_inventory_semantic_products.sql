\set ON_ERROR_STOP on
\pset null 'NULL'
\pset pager off

\echo '1) Semantic product standing'
SELECT
    'latest_position' AS semantic_product,
    count(*) AS rows,
    count(*) FILTER (WHERE latest_supported_available_flag)
        AS quantity_supported_rows,
    count(*) FILTER (WHERE latest_reported_routine_available_flag)
        AS routine_reported_rows,
    min(source_standing_key) AS source_standing_key,
    max(lower_layer_build_timestamp) AS lower_layer_build_timestamp,
    max(semantic_build_timestamp) AS semantic_build_timestamp
FROM supply_work.supply_hf_inventory_latest_position_semantic
UNION ALL
SELECT
    'monthly_change',
    count(*),
    count(*) FILTER (WHERE quantity_available_flag),
    NULL::bigint,
    min(source_standing_key),
    max(lower_layer_build_timestamp),
    max(semantic_build_timestamp)
FROM supply_work.supply_hf_inventory_monthly_change_semantic
UNION ALL
SELECT
    'reporting_coverage',
    count(*),
    count(*) FILTER (WHERE usable_reporting_item_flag),
    count(*) FILTER (WHERE submission_received_flag),
    min(source_standing_key),
    max(lower_layer_build_timestamp),
    max(semantic_build_timestamp)
FROM supply_work.supply_hf_reporting_coverage_semantic
ORDER BY semantic_product;

\echo '2) Latest position methods and evidence standing'
SELECT
    coalesce(latest_supported_method, '<unavailable>')
        AS latest_supported_method,
    latest_evidence_status,
    count(*) AS rows,
    count(*) FILTER (WHERE latest_supported_available_flag)
        AS supported_rows,
    count(*) FILTER (
        WHERE latest_supported_is_latest_reported_routine_flag
    ) AS supported_is_routine_rows
FROM supply_work.supply_hf_inventory_latest_position_semantic
GROUP BY latest_supported_method, latest_evidence_status
ORDER BY latest_supported_method, latest_evidence_status;

\echo '3) Monthly change standing'
SELECT
    interval_type,
    evidence_status,
    topup_window_status,
    count(*) AS rows,
    count(*) FILTER (WHERE quantity_available_flag) AS quantity_rows,
    count(*) FILTER (
        WHERE unexplained_stock_increase_quantity > 0
    ) AS unexplained_increase_rows
FROM supply_work.supply_hf_inventory_monthly_change_semantic
GROUP BY interval_type, evidence_status, topup_window_status
ORDER BY interval_type, evidence_status, topup_window_status;

\echo '4) Reporting coverage standing'
SELECT
    coverage_grain,
    reporting_item_label,
    reporting_state_label,
    count(*) AS expected_rows,
    count(*) FILTER (WHERE submission_received_flag)
        AS submission_received_rows,
    count(*) FILTER (WHERE usable_reporting_item_flag)
        AS usable_rows
FROM supply_work.supply_hf_reporting_coverage_semantic
GROUP BY
    coverage_grain,
    reporting_item_label,
    reporting_state_label
ORDER BY
    coverage_grain,
    reporting_item_label,
    reporting_state_label;

\echo '5) Invariant findings'
DROP TABLE IF EXISTS pg_temp.hf_inventory_semantic_findings;
CREATE TEMP TABLE hf_inventory_semantic_findings (
    check_name text PRIMARY KEY,
    issue_count bigint NOT NULL,
    details text NOT NULL
);

INSERT INTO hf_inventory_semantic_findings
SELECT
    'coverage_grain_uniqueness',
    count(*),
    'Reporting coverage grain must be unique.'
FROM (
    SELECT
        hf_uid,
        business_month,
        coverage_grain,
        reporting_item_key,
        semantic_rule_version
    FROM supply_work.supply_hf_reporting_coverage_semantic
    GROUP BY
        hf_uid,
        business_month,
        coverage_grain,
        reporting_item_key,
        semantic_rule_version
    HAVING count(*) <> 1
) q;

INSERT INTO hf_inventory_semantic_findings
SELECT
    'coverage_declared_roster_size',
    abs(count(DISTINCT hf_uid) - 1512),
    'Coverage must use the accepted 1,512-HF declared roster.'
FROM supply_work.supply_hf_reporting_coverage_semantic;

INSERT INTO hf_inventory_semantic_findings
SELECT
    'coverage_expected_population',
    abs(
        count(*)
        - (
            count(DISTINCT hf_uid)
            * count(DISTINCT business_month)
            * count(DISTINCT reporting_item_key)
        )
    ),
    'Coverage must contain the full HF x completed-month x accepted-item population.'
FROM supply_work.supply_hf_reporting_coverage_semantic;

INSERT INTO hf_inventory_semantic_findings
SELECT
    'coverage_item_scope',
    count(*),
    'Coverage may contain only HF-month, universal exact-product, and primaquine-family obligations.'
FROM (
    SELECT DISTINCT
        coverage_grain,
        reporting_item_key,
        product_key,
        applicability_status
    FROM supply_work.supply_hf_reporting_coverage_semantic
) s
WHERE (coverage_grain, reporting_item_key) NOT IN (
    ('hf_month', 'monthly_stocktake'),
    ('hf_product', 'mrdt'),
    ('hf_product', 'act20'),
    ('hf_product', 'act40'),
    ('hf_product', 'act60'),
    ('hf_product', 'act80'),
    ('hf_product_family', 'primaquine_family')
)
   OR reporting_item_key IN ('drdt', 'artesunate_injection')
   OR product_key IN (
       'drdt',
       'artesunate_injection',
       'primaquine_15mg',
       'primaquine_7_5mg'
   );

INSERT INTO hf_inventory_semantic_findings
SELECT
    'coverage_completed_month_boundary',
    count(*),
    'Coverage must start in January 2026 and stop before the adapter build month.'
FROM supply_work.supply_hf_reporting_coverage_semantic
WHERE business_month < date '2026-01-01'
   OR business_month >= date_trunc('month', data_as_of_timestamp)::date;

INSERT INTO hf_inventory_semantic_findings
SELECT
    'coverage_flags_and_states',
    count(*),
    'Reporting coverage flags and plain state must agree.'
FROM supply_work.supply_hf_reporting_coverage_semantic
WHERE expected_reporting_item_flag IS DISTINCT FROM true
   OR submission_received_flag IS DISTINCT FROM (submission_count > 0)
   OR reporting_item_received_flag IS DISTINCT FROM CASE
        WHEN coverage_grain = 'hf_month' THEN submission_count > 0
        ELSE source_product_line_count > 0
      END
   OR usable_reporting_item_flag IS DISTINCT FROM CASE
        WHEN coverage_grain = 'hf_month'
            THEN timing_eligible_submission_count > 0
        ELSE reporting_state IN (
            'reported_usable',
            'reported_usable_with_warning'
        )
      END
   OR (
       reporting_state = 'no_submission_as_of'
       AND (
           submission_received_flag
           OR reporting_item_received_flag
           OR usable_reporting_item_flag
       )
   )
   OR (
       reporting_state IN ('reported_usable', 'reported_usable_with_warning')
       AND (
           NOT submission_received_flag
           OR NOT reporting_item_received_flag
           OR NOT usable_reporting_item_flag
       )
   )
   OR (
       reporting_state = 'reported_needs_review'
       AND (NOT submission_received_flag OR usable_reporting_item_flag)
   )
   OR (
       reporting_state = 'report_received_item_not_reported'
       AND (
           NOT submission_received_flag
           OR reporting_item_received_flag
           OR usable_reporting_item_flag
       )
   )
   OR management_reporting_state IS DISTINCT FROM CASE
        WHEN usable_reporting_item_flag THEN 'usable'
        WHEN submission_received_flag THEN 'received_needs_review'
        ELSE 'no_submission_as_of'
      END
   OR management_reporting_state_label IS DISTINCT FROM CASE
        WHEN usable_reporting_item_flag THEN 'Usable report'
        WHEN submission_received_flag THEN 'Report received; needs review'
        ELSE 'No report received as of data refresh'
      END
   OR management_reporting_state_label_ar IS DISTINCT FROM CASE
        WHEN usable_reporting_item_flag THEN 'تقرير صالح للاحتساب'
        WHEN submission_received_flag THEN 'تقرير وصل ويحتاج مراجعة'
        ELSE 'لم يصل تقرير حتى تاريخ تحديث البيانات'
      END;

INSERT INTO hf_inventory_semantic_findings
SELECT
    'coverage_product_requires_submission',
    count(*),
    'A received or usable product item must resolve to an HF-month submission.'
FROM supply_work.supply_hf_reporting_coverage_semantic
WHERE coverage_grain <> 'hf_month'
  AND (reporting_item_received_flag OR usable_reporting_item_flag)
  AND NOT submission_received_flag;

INSERT INTO hf_inventory_semantic_findings
SELECT
    'latest_grain_uniqueness',
    count(*),
    'Latest semantic grain must be unique.'
FROM (
    SELECT hf_uid, product_key, comparison_unit, semantic_rule_version
    FROM supply_work.supply_hf_inventory_latest_position_semantic
    GROUP BY hf_uid, product_key, comparison_unit, semantic_rule_version
    HAVING count(*) <> 1
) q;

INSERT INTO hf_inventory_semantic_findings
SELECT
    'latest_population_equality',
    abs(
        (SELECT count(*)
         FROM supply_work.supply_hf_inventory_latest_position_semantic)
      - (SELECT count(*)
         FROM (
             SELECT hf_uid, product_key, comparison_unit
             FROM supply_work.supply_hf_inventory_position
             GROUP BY hf_uid, product_key, comparison_unit
         ) p)
    ),
    'Latest semantic rows must equal evidenced lower position groups.';

INSERT INTO hf_inventory_semantic_findings
SELECT
    'latest_evidence_selector',
    count(*),
    'Latest evidence must use the greatest lower effective date.'
FROM supply_work.supply_hf_inventory_latest_position_semantic s
WHERE s.latest_evidence_effective_date <>
      (SELECT max(p.effective_date)
       FROM supply_work.supply_hf_inventory_position p
       WHERE p.hf_uid = s.hf_uid
         AND p.product_key = s.product_key
         AND p.comparison_unit = s.comparison_unit);

INSERT INTO hf_inventory_semantic_findings
SELECT
    'latest_supported_copy',
    count(*),
    'Latest supported fields must copy the flagged lower position exactly.'
FROM supply_work.supply_hf_inventory_latest_position_semantic s
FULL JOIN (
    SELECT *
    FROM supply_work.supply_hf_inventory_position
    WHERE latest_supported_flag
) p
  ON p.hf_uid = s.hf_uid
 AND p.product_key = s.product_key
 AND p.comparison_unit = s.comparison_unit
WHERE s.latest_supported_available_flag IS DISTINCT FROM
        (p.position_key IS NOT NULL)
   OR s.latest_supported_position_key IS DISTINCT FROM p.position_key
   OR s.latest_supported_quantity IS DISTINCT FROM p.position_quantity
   OR s.latest_supported_method IS DISTINCT FROM p.position_method
   OR s.latest_supported_effective_date IS DISTINCT FROM p.effective_date
   OR s.latest_supported_evidence_status IS DISTINCT FROM p.evidence_status;

INSERT INTO hf_inventory_semantic_findings
SELECT
    'latest_reported_copy',
    count(*),
    'Latest routine-reported fields must copy the flagged lower position.'
FROM supply_work.supply_hf_inventory_latest_position_semantic s
FULL JOIN (
    SELECT *
    FROM supply_work.supply_hf_inventory_position
    WHERE latest_reported_routine_flag
) p
  ON p.hf_uid = s.hf_uid
 AND p.product_key = s.product_key
 AND p.comparison_unit = s.comparison_unit
WHERE s.latest_reported_routine_available_flag IS DISTINCT FROM
        (p.position_key IS NOT NULL)
   OR s.latest_reported_routine_position_key IS DISTINCT FROM p.position_key
   OR s.latest_reported_routine_quantity IS DISTINCT FROM p.position_quantity
   OR s.latest_reported_routine_effective_date IS DISTINCT FROM p.effective_date
   OR s.latest_reported_routine_evidence_status
        IS DISTINCT FROM p.evidence_status;

INSERT INTO hf_inventory_semantic_findings
SELECT
    'unsupported_latest_has_no_quantity',
    count(*),
    'An unavailable latest-supported position cannot expose a quantity.'
FROM supply_work.supply_hf_inventory_latest_position_semantic
WHERE NOT latest_supported_available_flag
  AND latest_supported_quantity IS NOT NULL;

INSERT INTO hf_inventory_semantic_findings
SELECT
    'latest_flags_nonnull',
    count(*),
    'Consumer availability and relationship flags must be non-null.'
FROM supply_work.supply_hf_inventory_latest_position_semantic
WHERE latest_supported_available_flag IS NULL
   OR latest_reported_routine_available_flag IS NULL
   OR latest_supported_is_latest_reported_routine_flag IS NULL;

INSERT INTO hf_inventory_semantic_findings
SELECT
    'latest_management_labels',
    count(*),
    'Latest source, age, and zero labels must be direct position derivations.'
FROM supply_work.supply_hf_inventory_latest_position_semantic
WHERE latest_supported_source_label IS DISTINCT FROM CASE latest_supported_method
        WHEN 'routine_month_closing' THEN 'Routine monthly closing'
        WHEN 'campaign_opening' THEN 'January campaign opening'
        ELSE 'No supported position'
    END
   OR latest_supported_age_band IS DISTINCT FROM CASE
        WHEN NOT latest_supported_available_flag THEN 'No supported position'
        WHEN latest_supported_month_age = 0 THEN 'Current build month'
        WHEN latest_supported_month_age = 1 THEN 'One month old'
        WHEN latest_supported_month_age BETWEEN 2 AND 3
            THEN 'Two to three months old'
        ELSE 'Four or more months old'
    END
   OR latest_supported_zero_quantity_flag IS DISTINCT FROM
        coalesce(latest_supported_quantity = 0, false);

INSERT INTO hf_inventory_semantic_findings
SELECT
    'monthly_population_equality',
    abs(
        (SELECT count(*)
         FROM supply_work.supply_hf_inventory_monthly_change_semantic)
      - (SELECT count(*)
         FROM supply_work.supply_hf_inventory_interval)
    ),
    'Monthly semantic rows must equal lower interval rows.';

INSERT INTO hf_inventory_semantic_findings
SELECT
    'monthly_interval_copy',
    count(*),
    'Monthly quantities and statuses must copy the lower interval exactly.'
FROM supply_work.supply_hf_inventory_monthly_change_semantic s
FULL JOIN supply_work.supply_hf_inventory_interval i
  ON i.interval_key = s.semantic_monthly_change_key
WHERE s.semantic_monthly_change_key IS NULL
   OR i.interval_key IS NULL
   OR s.quantity_available_flag IS DISTINCT FROM i.quantity_available_flag
   OR s.basis_position_quantity IS DISTINCT FROM i.basis_quantity
   OR s.recorded_routine_topup_quantity
        IS DISTINCT FROM i.included_topup_quantity
   OR s.reported_closing_quantity IS DISTINCT FROM i.closing_quantity
   OR s.bounded_signed_residual_quantity IS DISTINCT FROM i.signed_residual
   OR s.bounded_apparent_consumption_quantity
        IS DISTINCT FROM i.apparent_consumption_quantity
   OR s.unexplained_stock_increase_quantity
        IS DISTINCT FROM i.unexplained_increase_quantity
   OR s.evidence_status IS DISTINCT FROM i.evidence_status
   OR s.reason_codes IS DISTINCT FROM i.reason_codes
   OR s.topup_window_status IS DISTINCT FROM i.topup_window_status;

INSERT INTO hf_inventory_semantic_findings
SELECT
    'monthly_interval_type',
    count(*),
    'Interval type must be a direct label over basis method/availability.'
FROM supply_work.supply_hf_inventory_monthly_change_semantic
WHERE interval_type IS DISTINCT FROM CASE
    WHEN basis_position_method = 'campaign_opening'
        THEN 'campaign_opening_to_routine_closing'
    WHEN basis_position_method = 'routine_month_closing'
      AND quantity_available_flag
        THEN 'consecutive_routine_closing'
    ELSE 'basis_unavailable_or_gap'
END;

INSERT INTO hf_inventory_semantic_findings
SELECT
    'monthly_unavailable_has_no_residual',
    count(*),
    'Unavailable intervals cannot expose calculated residual quantities.'
FROM supply_work.supply_hf_inventory_monthly_change_semantic
WHERE NOT quantity_available_flag
  AND (
      bounded_signed_residual_quantity IS NOT NULL
      OR bounded_apparent_consumption_quantity IS NOT NULL
      OR unexplained_stock_increase_quantity IS NOT NULL
  );

INSERT INTO hf_inventory_semantic_findings
SELECT
    'monthly_management_labels',
    count(*),
    'Monthly comparison labels and flags must be direct interval derivations.'
FROM supply_work.supply_hf_inventory_monthly_change_semantic
WHERE monthly_comparison_result IS DISTINCT FROM CASE
        WHEN NOT quantity_available_flag
            THEN 'Prior position unavailable or month gap'
        WHEN unexplained_stock_increase_quantity > 0
            THEN 'Closing exceeds basis plus recorded top-ups'
        ELSE 'Bounded stock change available'
    END
   OR reported_closing_zero_quantity_flag IS DISTINCT FROM
        coalesce(reported_closing_quantity = 0, false)
   OR recorded_routine_topup_present_flag IS DISTINCT FROM
        coalesce(included_routine_topup_count > 0, false);

INSERT INTO hf_inventory_semantic_findings
SELECT
    'current_geography_status',
    count(*),
    'Current geography status must match carried district/governorate keys.'
FROM (
    SELECT
        district_org_unit_uid,
        governorate_org_unit_uid,
        current_org_hierarchy_status
    FROM supply_work.supply_hf_inventory_latest_position_semantic
    UNION ALL
    SELECT
        district_org_unit_uid,
        governorate_org_unit_uid,
        current_org_hierarchy_status
    FROM supply_work.supply_hf_inventory_monthly_change_semantic
    UNION ALL
    SELECT
        district_org_unit_uid,
        governorate_org_unit_uid,
        current_org_hierarchy_status
    FROM supply_work.supply_hf_reporting_coverage_semantic
) s
WHERE current_org_hierarchy_status IS DISTINCT FROM CASE
    WHEN district_org_unit_uid IS NOT NULL
     AND governorate_org_unit_uid IS NOT NULL
        THEN 'current_reference_mapped'
    WHEN district_org_unit_uid IS NOT NULL
      OR governorate_org_unit_uid IS NOT NULL
        THEN 'current_reference_partial'
    ELSE 'current_reference_missing'
END;

INSERT INTO hf_inventory_semantic_findings
SELECT
    'semantic_source_standing',
    count(*),
    'Every semantic row must match the current lower-layer source standing.'
FROM (
    SELECT source_standing_key, lower_layer_build_timestamp
    FROM supply_work.supply_hf_inventory_latest_position_semantic
    UNION ALL
    SELECT source_standing_key, lower_layer_build_timestamp
    FROM supply_work.supply_hf_inventory_monthly_change_semantic
    UNION ALL
    SELECT source_standing_key, lower_layer_build_timestamp
    FROM supply_work.supply_hf_reporting_coverage_semantic
) s
CROSS JOIN supply_work.supply_hf_inventory_build_metadata m
WHERE s.source_standing_key IS DISTINCT FROM m.source_standing_key
   OR s.lower_layer_build_timestamp IS DISTINCT FROM m.build_timestamp;

TABLE hf_inventory_semantic_findings ORDER BY check_name;

DO $$
DECLARE
    total_issues bigint;
BEGIN
    SELECT sum(issue_count) INTO total_issues
    FROM hf_inventory_semantic_findings;

    IF total_issues <> 0 THEN
        RAISE EXCEPTION
            'HF inventory semantic checks failed with % issues', total_issues;
    END IF;
END
$$;

\echo '6) Deterministic business fingerprints (build timestamps excluded)'
WITH fingerprints AS (
    SELECT
        'latest_position'::text AS semantic_product,
        count(*) AS rows,
        md5(string_agg(
            md5((
                to_jsonb(t)
                - ARRAY[
                    'semantic_build_timestamp',
                    'lower_layer_build_timestamp'
                ]
            )::text),
            '' ORDER BY semantic_position_key
        )) AS business_fingerprint
    FROM supply_work.supply_hf_inventory_latest_position_semantic t

    UNION ALL

    SELECT
        'monthly_change',
        count(*),
        md5(string_agg(
            md5((
                to_jsonb(t)
                - ARRAY[
                    'semantic_build_timestamp',
                    'lower_layer_build_timestamp'
                ]
            )::text),
            '' ORDER BY semantic_monthly_change_key
        ))
    FROM supply_work.supply_hf_inventory_monthly_change_semantic t

    UNION ALL

    SELECT
        'reporting_coverage',
        count(*),
        md5(string_agg(
            md5((
                to_jsonb(t)
                - ARRAY[
                    'semantic_build_timestamp',
                    'lower_layer_build_timestamp'
                ]
            )::text),
            '' ORDER BY reporting_coverage_key
        ))
    FROM supply_work.supply_hf_reporting_coverage_semantic t
)
SELECT * FROM fingerprints ORDER BY semantic_product;
