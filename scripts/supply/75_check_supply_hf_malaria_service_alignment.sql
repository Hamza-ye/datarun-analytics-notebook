\set ON_ERROR_STOP on

-- All rows must be unique at the declared consumer grain.
SELECT
    count(*) AS row_count,
    count(DISTINCT alignment_key) AS distinct_alignment_key_count,
    count(DISTINCT concat_ws(
        '|',
        hf_uid,
        business_month,
        comparison_family,
        alignment_rule_version
    )) AS distinct_declared_grain_count
FROM supply_work.supply_hf_malaria_service_alignment_semantic;

-- A nonzero result fails the build contract.
SELECT count(*) AS duplicate_declared_grain_rows
FROM (
    SELECT
        hf_uid,
        business_month,
        comparison_family,
        alignment_rule_version
    FROM supply_work.supply_hf_malaria_service_alignment_semantic
    GROUP BY 1, 2, 3, 4
    HAVING count(*) <> 1
) d;

-- dRDT is dengue supply and must never enter this malaria comparison.
SELECT count(*) AS forbidden_drdt_component_rows
FROM supply_work.supply_hf_malaria_service_alignment_semantic
WHERE 'drdt' = ANY(stock_component_products);

-- Only the six accepted clinical comparison families may appear.
SELECT comparison_family, count(*) AS row_count
FROM supply_work.supply_hf_malaria_service_alignment_semantic
GROUP BY comparison_family
ORDER BY comparison_family;

SELECT count(*) AS unexpected_comparison_family_rows
FROM supply_work.supply_hf_malaria_service_alignment_semantic
WHERE comparison_family NOT IN (
    'mrdt_to_rdt_examinations',
    'act20_to_under5_confirmed_cases',
    'primaquine_7_5mg_to_under5_confirmed_cases',
    'artesunate_injection_to_inpatient_admissions',
    'total_act_courses_to_confirmed_cases',
    'total_primaquine_tablets_to_confirmed_cases'
);

SELECT count(*) AS missing_consumer_label_rows
FROM supply_work.supply_hf_malaria_service_alignment_semantic
WHERE comparison_label_ar IS NULL
   OR interval_type_label_ar IS NULL
   OR interval_type_label_en IS NULL
   OR stock_family_status_label_ar IS NULL
   OR stock_family_status_label_en IS NULL
   OR alignment_status_label_ar IS NULL
   OR alignment_status_label_en IS NULL;

-- Exact canonical code equality is the only accepted identity bridge.
SELECT count(*) AS nonexact_identity_claim_rows
FROM supply_work.supply_hf_malaria_service_alignment_semantic
WHERE hf_identity_match_status = 'canonical_code_exact'
  AND target_hf_code IS DISTINCT FROM surveillance_hf_code;

-- ACT totals are comparable only with all four course products on one interval.
SELECT count(*) AS invalid_eligible_act_total_rows
FROM supply_work.supply_hf_malaria_service_alignment_semantic
WHERE comparison_family = 'total_act_courses_to_confirmed_cases'
  AND stock_family_status = 'eligible'
  AND (
      stock_component_count <> 4
      OR stock_component_products
         <> ARRAY['act20', 'act40', 'act60', 'act80']::text[]
      OR stock_quantity_unit <> 'treatment_course'
  );

-- Primaquine totals sum only the observed recognized strengths on one interval.
SELECT count(*) AS invalid_eligible_primaquine_total_rows
FROM supply_work.supply_hf_malaria_service_alignment_semantic
WHERE comparison_family = 'total_primaquine_tablets_to_confirmed_cases'
  AND stock_family_status = 'eligible_observed_strengths'
  AND (
      stock_component_count NOT BETWEEN 1 AND 2
      OR stock_component_products
         && ARRAY['primaquine_15mg', 'primaquine_7_5mg']::text[] IS FALSE
      OR stock_component_products
         <@ ARRAY['primaquine_15mg', 'primaquine_7_5mg']::text[] IS FALSE
      OR stock_quantity_unit <> 'tablet'
  );

-- Interval boundaries are (basis date, closing date] and day count is exact.
SELECT count(*) AS invalid_interval_day_count_rows
FROM supply_work.supply_hf_malaria_service_alignment_semantic
WHERE stock_interval_start_exclusive IS NOT NULL
  AND (
      stock_interval_end_inclusive <= stock_interval_start_exclusive
      OR stock_interval_day_count
         <> stock_interval_end_inclusive - stock_interval_start_exclusive
  );

-- Recompute the expected overlapping ISO weeks with no month hard-coding.
WITH recomputed AS (
    SELECT
        a.alignment_key,
        count(g.week_start)::integer AS expected_week_count
    FROM supply_work.supply_hf_malaria_service_alignment_semantic a
    LEFT JOIN LATERAL generate_series(
        date_trunc(
            'week',
            (a.stock_interval_start_exclusive + 1)::timestamp
        )::date,
        date_trunc(
            'week',
            a.stock_interval_end_inclusive::timestamp
        )::date,
        interval '7 days'
    ) g(week_start)
        ON a.stock_interval_start_exclusive IS NOT NULL
       AND a.stock_interval_end_inclusive
           > a.stock_interval_start_exclusive
    GROUP BY a.alignment_key
)
SELECT count(*) AS expected_week_count_mismatch_rows
FROM supply_work.supply_hf_malaria_service_alignment_semantic a
JOIN recomputed r USING (alignment_key)
WHERE a.expected_surveillance_week_count <> r.expected_week_count;

-- Complete eligible rows must cover every day in the exact stock interval.
SELECT count(*) AS invalid_complete_coverage_rows
FROM supply_work.supply_hf_malaria_service_alignment_semantic
WHERE correlation_eligible_flag
  AND (
      alignment_status <> 'complete'
      OR observed_surveillance_week_count
         <> expected_surveillance_week_count
      OR covered_interval_day_count <> stock_interval_day_count
      OR interval_allocated_activity_estimate IS NULL
      OR stock_apparent_use_quantity IS NULL
  );

-- The eligibility flag is a deterministic expression, not a hidden filter.
SELECT count(*) AS correlation_eligibility_expression_mismatch_rows
FROM supply_work.supply_hf_malaria_service_alignment_semantic
WHERE correlation_eligible_flag IS DISTINCT FROM coalesce(
    stock_family_status IN ('eligible', 'eligible_observed_strengths')
    AND hf_identity_match_status = 'canonical_code_exact'
    AND expected_surveillance_week_count > 0
    AND observed_surveillance_week_count
        = expected_surveillance_week_count
    AND covered_interval_day_count = stock_interval_day_count,
    false
);

-- Ratios exist only for eligible rows with nonzero allocated activity.
SELECT count(*) AS invalid_ratio_rows
FROM supply_work.supply_hf_malaria_service_alignment_semantic
WHERE stock_to_interval_activity_ratio IS DISTINCT FROM CASE
    WHEN correlation_eligible_flag
     AND interval_allocated_activity_estimate <> 0
        THEN stock_apparent_use_quantity
            / interval_allocated_activity_estimate
END;

-- Diagnostic pairs expose issue impact but never redefine strict eligibility.
SELECT count(*) AS invalid_diagnostic_pair_rows
FROM supply_work.supply_hf_malaria_service_alignment_semantic
WHERE diagnostic_pair_available_flag IS DISTINCT FROM coalesce(
        stock_apparent_use_quantity IS NOT NULL
        AND hf_identity_match_status = 'canonical_code_exact'
        AND interval_allocated_activity_estimate IS NOT NULL,
        false
    )
   OR diagnostic_stock_to_available_activity_ratio IS DISTINCT FROM CASE
        WHEN stock_apparent_use_quantity IS NOT NULL
         AND hf_identity_match_status = 'canonical_code_exact'
         AND interval_allocated_activity_estimate <> 0
            THEN stock_apparent_use_quantity
                / interval_allocated_activity_estimate
    END;

-- Thirty-day equivalents remove interval-length effects without replacing raw totals.
SELECT count(*) AS invalid_30_day_equivalent_rows
FROM supply_work.supply_hf_malaria_service_alignment_semantic
WHERE stock_apparent_use_30_day_equivalent IS DISTINCT FROM CASE
        WHEN stock_apparent_use_quantity IS NOT NULL
         AND stock_interval_day_count > 0
            THEN stock_apparent_use_quantity * 30 / stock_interval_day_count
    END
   OR interval_activity_30_day_equivalent_estimate IS DISTINCT FROM CASE
        WHEN interval_allocated_activity_estimate IS NOT NULL
         AND stock_interval_day_count > 0
            THEN interval_allocated_activity_estimate
                * 30 / stock_interval_day_count
    END;

-- Trace cardinality must agree with observed weekly source rows.
SELECT count(*) AS surveillance_trace_count_mismatch_rows
FROM supply_work.supply_hf_malaria_service_alignment_semantic
WHERE cardinality(surveillance_period_trace_keys)
      IS DISTINCT FROM observed_surveillance_week_count;

-- Latest-ready flags are data-driven and single-valued after every replay.
SELECT
    count(DISTINCT business_month) FILTER (
        WHERE latest_primary_aligned_month_flag
    ) AS primary_latest_month_count,
    count(*) FILTER (
        WHERE latest_primary_aligned_month_flag
          AND business_month IS DISTINCT FROM (
              SELECT max(business_month)
              FROM (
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
              ) ready
          )
    ) AS invalid_primary_latest_flag_rows
FROM supply_work.supply_hf_malaria_service_alignment_semantic;

-- Current standing by family and month; this is evidence, not a date filter.
SELECT
    business_month,
    comparison_family,
    count(*) AS interval_rows,
    count(*) FILTER (WHERE correlation_eligible_flag)
        AS correlation_eligible_rows,
    count(DISTINCT hf_uid) FILTER (WHERE correlation_eligible_flag)
        AS correlation_eligible_hfs,
    sum(stock_apparent_use_quantity) FILTER (
        WHERE correlation_eligible_flag
    ) AS eligible_stock_apparent_use_quantity,
    sum(interval_allocated_activity_estimate) FILTER (
        WHERE correlation_eligible_flag
    ) AS eligible_interval_activity_estimate
FROM supply_work.supply_hf_malaria_service_alignment_semantic
GROUP BY business_month, comparison_family
ORDER BY business_month, comparison_family;

-- Visible reasons why otherwise present rows are not comparable.
SELECT
    alignment_status,
    stock_family_status,
    hf_identity_match_status,
    count(*) AS row_count
FROM supply_work.supply_hf_malaria_service_alignment_semantic
GROUP BY 1, 2, 3
ORDER BY row_count DESC, 1, 2, 3;

-- Source and build standing must remain explicit on every row.
SELECT
    min(stock_semantic_build_timestamp) AS stock_semantic_build_timestamp,
    min(surveillance_max_week_start_date)
        AS surveillance_max_week_start_date,
    min(surveillance_max_build_timestamp)
        AS surveillance_max_build_timestamp,
    min(alignment_build_timestamp) AS alignment_build_timestamp,
    count(DISTINCT source_standing_key) AS supply_source_standing_count,
    count(DISTINCT alignment_rule_version) AS alignment_rule_version_count
FROM supply_work.supply_hf_malaria_service_alignment_semantic;

-- Make invariant failures block automated replay, not merely print diagnostics.
DO $validation$
DECLARE
    violation_summary text;
BEGIN
    WITH expected_week_recheck AS (
        SELECT
            a.alignment_key,
            count(g.week_start)::integer AS expected_week_count
        FROM supply_work.supply_hf_malaria_service_alignment_semantic a
        LEFT JOIN LATERAL generate_series(
            date_trunc(
                'week',
                (a.stock_interval_start_exclusive + 1)::timestamp
            )::date,
            date_trunc(
                'week',
                a.stock_interval_end_inclusive::timestamp
            )::date,
            interval '7 days'
        ) g(week_start)
            ON a.stock_interval_start_exclusive IS NOT NULL
           AND a.stock_interval_end_inclusive
               > a.stock_interval_start_exclusive
        GROUP BY a.alignment_key
    ), violations AS (
        SELECT 'duplicate_declared_grain' AS check_name, count(*) AS n
        FROM (
            SELECT 1
            FROM supply_work.supply_hf_malaria_service_alignment_semantic
            GROUP BY
                hf_uid,
                business_month,
                comparison_family,
                alignment_rule_version
            HAVING count(*) <> 1
        ) d
        UNION ALL
        SELECT 'forbidden_drdt', count(*)
        FROM supply_work.supply_hf_malaria_service_alignment_semantic
        WHERE 'drdt' = ANY(stock_component_products)
        UNION ALL
        SELECT 'unexpected_family', count(*)
        FROM supply_work.supply_hf_malaria_service_alignment_semantic
        WHERE comparison_family NOT IN (
            'mrdt_to_rdt_examinations',
            'act20_to_under5_confirmed_cases',
            'primaquine_7_5mg_to_under5_confirmed_cases',
            'artesunate_injection_to_inpatient_admissions',
            'total_act_courses_to_confirmed_cases',
            'total_primaquine_tablets_to_confirmed_cases'
        )
        UNION ALL
        SELECT 'missing_consumer_label', count(*)
        FROM supply_work.supply_hf_malaria_service_alignment_semantic
        WHERE comparison_label_ar IS NULL
           OR interval_type_label_ar IS NULL
           OR interval_type_label_en IS NULL
           OR stock_family_status_label_ar IS NULL
           OR stock_family_status_label_en IS NULL
           OR alignment_status_label_ar IS NULL
           OR alignment_status_label_en IS NULL
        UNION ALL
        SELECT 'nonexact_identity_claim', count(*)
        FROM supply_work.supply_hf_malaria_service_alignment_semantic
        WHERE hf_identity_match_status = 'canonical_code_exact'
          AND target_hf_code IS DISTINCT FROM surveillance_hf_code
        UNION ALL
        SELECT 'invalid_eligible_act_total', count(*)
        FROM supply_work.supply_hf_malaria_service_alignment_semantic
        WHERE comparison_family = 'total_act_courses_to_confirmed_cases'
          AND stock_family_status = 'eligible'
          AND (
              stock_component_count <> 4
              OR stock_component_products
                 <> ARRAY['act20', 'act40', 'act60', 'act80']::text[]
          )
        UNION ALL
        SELECT 'invalid_eligible_primaquine_total', count(*)
        FROM supply_work.supply_hf_malaria_service_alignment_semantic
        WHERE comparison_family
              = 'total_primaquine_tablets_to_confirmed_cases'
          AND stock_family_status = 'eligible_observed_strengths'
          AND (
              stock_component_count NOT BETWEEN 1 AND 2
              OR stock_component_products
                 <@ ARRAY[
                     'primaquine_15mg', 'primaquine_7_5mg'
                 ]::text[] IS FALSE
          )
        UNION ALL
        SELECT 'invalid_interval_day_count', count(*)
        FROM supply_work.supply_hf_malaria_service_alignment_semantic
        WHERE stock_interval_start_exclusive IS NOT NULL
          AND (
              stock_interval_end_inclusive
                  <= stock_interval_start_exclusive
              OR stock_interval_day_count
                 <> stock_interval_end_inclusive
                    - stock_interval_start_exclusive
          )
        UNION ALL
        SELECT 'expected_week_count_mismatch', count(*)
        FROM supply_work.supply_hf_malaria_service_alignment_semantic a
        JOIN expected_week_recheck r USING (alignment_key)
        WHERE a.expected_surveillance_week_count <> r.expected_week_count
        UNION ALL
        SELECT 'invalid_complete_coverage', count(*)
        FROM supply_work.supply_hf_malaria_service_alignment_semantic
        WHERE correlation_eligible_flag
          AND (
              alignment_status <> 'complete'
              OR observed_surveillance_week_count
                 <> expected_surveillance_week_count
              OR covered_interval_day_count <> stock_interval_day_count
              OR interval_allocated_activity_estimate IS NULL
              OR stock_apparent_use_quantity IS NULL
          )
        UNION ALL
        SELECT 'eligibility_expression_mismatch', count(*)
        FROM supply_work.supply_hf_malaria_service_alignment_semantic
        WHERE correlation_eligible_flag IS DISTINCT FROM coalesce(
            stock_family_status IN (
                'eligible', 'eligible_observed_strengths'
            )
            AND hf_identity_match_status = 'canonical_code_exact'
            AND expected_surveillance_week_count > 0
            AND observed_surveillance_week_count
                = expected_surveillance_week_count
            AND covered_interval_day_count = stock_interval_day_count,
            false
        )
        UNION ALL
        SELECT 'invalid_ratio', count(*)
        FROM supply_work.supply_hf_malaria_service_alignment_semantic
        WHERE stock_to_interval_activity_ratio IS DISTINCT FROM CASE
            WHEN correlation_eligible_flag
             AND interval_allocated_activity_estimate <> 0
                THEN stock_apparent_use_quantity
                    / interval_allocated_activity_estimate
        END
        UNION ALL
        SELECT 'invalid_diagnostic_pair', count(*)
        FROM supply_work.supply_hf_malaria_service_alignment_semantic
        WHERE diagnostic_pair_available_flag IS DISTINCT FROM coalesce(
                stock_apparent_use_quantity IS NOT NULL
                AND hf_identity_match_status = 'canonical_code_exact'
                AND interval_allocated_activity_estimate IS NOT NULL,
                false
            )
           OR diagnostic_stock_to_available_activity_ratio
              IS DISTINCT FROM CASE
                WHEN stock_apparent_use_quantity IS NOT NULL
                 AND hf_identity_match_status = 'canonical_code_exact'
                 AND interval_allocated_activity_estimate <> 0
                    THEN stock_apparent_use_quantity
                        / interval_allocated_activity_estimate
            END
        UNION ALL
        SELECT 'invalid_30_day_equivalent', count(*)
        FROM supply_work.supply_hf_malaria_service_alignment_semantic
        WHERE stock_apparent_use_30_day_equivalent IS DISTINCT FROM CASE
                WHEN stock_apparent_use_quantity IS NOT NULL
                 AND stock_interval_day_count > 0
                    THEN stock_apparent_use_quantity
                        * 30 / stock_interval_day_count
            END
           OR interval_activity_30_day_equivalent_estimate
              IS DISTINCT FROM CASE
                WHEN interval_allocated_activity_estimate IS NOT NULL
                 AND stock_interval_day_count > 0
                    THEN interval_allocated_activity_estimate
                        * 30 / stock_interval_day_count
            END
        UNION ALL
        SELECT 'surveillance_trace_count_mismatch', count(*)
        FROM supply_work.supply_hf_malaria_service_alignment_semantic
        WHERE cardinality(surveillance_period_trace_keys)
              IS DISTINCT FROM observed_surveillance_week_count
        UNION ALL
        SELECT 'invalid_primary_latest_month_flag', count(*)
        FROM supply_work.supply_hf_malaria_service_alignment_semantic
        WHERE latest_primary_aligned_month_flag
          AND business_month IS DISTINCT FROM (
              SELECT max(business_month)
              FROM (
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
              ) ready
          )
    )
    SELECT string_agg(check_name || '=' || n::text, ', ' ORDER BY check_name)
    INTO violation_summary
    FROM violations
    WHERE n <> 0;

    IF violation_summary IS NOT NULL THEN
        RAISE EXCEPTION
            'HF malaria service alignment validation failed: %',
            violation_summary;
    END IF;
END
$validation$;
