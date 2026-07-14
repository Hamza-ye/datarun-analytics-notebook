\set ON_ERROR_STOP on
\pset null 'NULL'
\pset pager off

-- Validate the accepted bounded HF inventory lower layers.

\echo '1) Build and source standing'
SELECT *
FROM supply_work.supply_hf_inventory_build_metadata;

\echo '2) Routine observation status'
SELECT
    evidence_status,
    count(*) AS rows,
    count(*) FILTER (WHERE quantity_available_flag) AS quantity_rows,
    count(*) FILTER (
        WHERE reason_codes && ARRAY['competing_different_quantities']
    ) AS competing_different_rows,
    count(*) FILTER (
        WHERE reason_codes && ARRAY['differing_repeat_values']
    ) AS differing_repeat_rows
FROM supply_work.supply_hf_inventory_routine_observation
GROUP BY evidence_status
ORDER BY evidence_status;

\echo '3) Routine top-up status'
SELECT
    evidence_status,
    reason_codes,
    count(*) AS rows,
    sum(movement_quantity) AS usable_quantity
FROM supply_work.supply_hf_inventory_routine_topup
GROUP BY evidence_status, reason_codes
ORDER BY evidence_status, reason_codes;

\echo '4) AMDD component and opening status'
SELECT
    'component' AS surface,
    component_type AS row_type,
    evidence_status,
    count(*) AS rows,
    count(*) FILTER (WHERE quantity_available_flag) AS quantity_rows
FROM supply_work.supply_hf_inventory_amdd_component
GROUP BY component_type, evidence_status
UNION ALL
SELECT
    'opening',
    'campaign_opening',
    evidence_status,
    count(*),
    count(*) FILTER (WHERE quantity_available_flag)
FROM supply_work.supply_hf_inventory_campaign_opening
GROUP BY evidence_status
ORDER BY surface, row_type, evidence_status;

\echo '5) Position methods and latest flags'
SELECT
    position_method,
    evidence_status,
    count(*) AS rows,
    count(*) FILTER (WHERE quantity_available_flag) AS quantity_rows,
    count(*) FILTER (WHERE latest_reported_routine_flag)
        AS latest_reported_rows,
    count(*) FILTER (WHERE latest_supported_flag) AS latest_supported_rows
FROM supply_work.supply_hf_inventory_position
GROUP BY position_method, evidence_status
ORDER BY position_method, evidence_status;

\echo '6) Interval availability and signed results'
SELECT
    basis_position_method,
    evidence_status,
    topup_window_status,
    count(*) AS rows,
    count(*) FILTER (WHERE quantity_available_flag) AS quantity_rows,
    count(*) FILTER (WHERE signed_residual < 0) AS negative_rows,
    max(included_topup_count) AS max_included_topups
FROM supply_work.supply_hf_inventory_interval
GROUP BY basis_position_method, evidence_status, topup_window_status
ORDER BY basis_position_method, evidence_status, topup_window_status;

\echo '7) Invariant findings'
DROP TABLE IF EXISTS pg_temp.supply_hf_inventory_findings;
CREATE TEMP TABLE supply_hf_inventory_findings (
    check_name text NOT NULL,
    issue_count bigint NOT NULL,
    details text NOT NULL
);

WITH expected AS (
    SELECT count(*) AS rows
    FROM supply_work.supply_routine_stock_product_quantity_projection q
    JOIN supply_work.supply_routine_stock_movement_observed_detail o
        ON o.source_row_id = q.observed_work_source_row_id
    WHERE q.movement_type = 'stocktake'
      AND q.authority_status IN ('valid', 'valid_with_warning')
      AND q.product_quantity_eligible_flag
      AND q.product_key IS NOT NULL
), actual AS (
    SELECT sum(source_detail_row_count)::bigint AS rows
    FROM supply_work.supply_hf_inventory_routine_observation
)
INSERT INTO supply_hf_inventory_findings
SELECT
    'routine_observation_source_row_conservation',
    abs(expected.rows - actual.rows),
    'Grouped routine observations must preserve every accepted input detail row.'
FROM expected CROSS JOIN actual
WHERE expected.rows <> actual.rows;

WITH expected AS (
    SELECT count(*) AS rows
    FROM supply_work.supply_routine_stock_product_quantity_projection q
    JOIN supply_work.supply_routine_stock_movement_observed_detail o
        ON o.source_row_id = q.observed_work_source_row_id
    WHERE q.movement_type = 'receipt'
      AND q.authority_status IN ('valid', 'valid_with_warning')
      AND q.product_quantity_eligible_flag
      AND q.product_key IS NOT NULL
), actual AS (
    SELECT sum(source_detail_row_count)::bigint AS rows
    FROM supply_work.supply_hf_inventory_routine_topup
)
INSERT INTO supply_hf_inventory_findings
SELECT
    'routine_topup_source_row_conservation',
    abs(expected.rows - actual.rows),
    'Routine top-up candidates must preserve every accepted input detail row.'
FROM expected CROSS JOIN actual
WHERE expected.rows <> actual.rows;

WITH expected AS (
    SELECT count(*) AS rows
    FROM supply_work.supply_amdd_inventory_accountability_handoff
    WHERE source_row_grain = 'detail'
      AND inventory_row_type IN (
          'target_holder_stocktake_snapshot',
          'target_holder_receipt_movement',
          'target_holder_damaged_expired_removal'
      )
      AND coalesce(snapshot_holder_uid, effect_holder_uid) IS NOT NULL
), actual AS (
    SELECT sum(source_detail_row_count)::bigint AS rows
    FROM supply_work.supply_hf_inventory_amdd_component
)
INSERT INTO supply_hf_inventory_findings
SELECT
    'amdd_component_source_row_conservation',
    abs(expected.rows - actual.rows),
    'AMDD HF components must preserve every accepted input detail row.'
FROM expected CROSS JOIN actual
WHERE expected.rows <> actual.rows;

INSERT INTO supply_hf_inventory_findings
SELECT
    'build_metadata_cardinality',
    abs(count(*) - 1),
    'Exactly one source/build standing row is required.'
FROM supply_work.supply_hf_inventory_build_metadata
HAVING count(*) <> 1;

WITH duplicate_count AS (
    SELECT
        (SELECT count(*) - count(DISTINCT observation_key)
         FROM supply_work.supply_hf_inventory_routine_observation)
      + (SELECT count(*) - count(DISTINCT topup_key)
         FROM supply_work.supply_hf_inventory_routine_topup)
      + (SELECT count(*) - count(DISTINCT component_key)
         FROM supply_work.supply_hf_inventory_amdd_component)
      + (SELECT count(*) - count(DISTINCT opening_key)
         FROM supply_work.supply_hf_inventory_campaign_opening)
      + (SELECT count(*) - count(DISTINCT position_key)
         FROM supply_work.supply_hf_inventory_position)
      + (SELECT count(*) - count(DISTINCT interval_key)
         FROM supply_work.supply_hf_inventory_interval) AS rows
)
INSERT INTO supply_hf_inventory_findings
SELECT
    'logical_key_uniqueness',
    rows,
    'Every accepted logical key must be unique.'
FROM duplicate_count
WHERE rows > 0;

INSERT INTO supply_hf_inventory_findings
SELECT
    'routine_observation_trace_cardinality',
    count(*),
    'Routine observation event trace count must equal preserved detail rows.'
FROM supply_work.supply_hf_inventory_routine_observation
WHERE cardinality(source_event_ids) <> source_detail_row_count;

INSERT INTO supply_hf_inventory_findings
SELECT
    'routine_topup_trace_cardinality',
    count(*),
    'Routine top-up event trace count must equal preserved detail rows.'
FROM supply_work.supply_hf_inventory_routine_topup
WHERE cardinality(source_event_ids) <> source_detail_row_count;

INSERT INTO supply_hf_inventory_findings
SELECT
    'amdd_component_trace_cardinality',
    count(*),
    'AMDD component event trace count must equal preserved detail rows.'
FROM supply_work.supply_hf_inventory_amdd_component
WHERE cardinality(source_event_ids) <> source_detail_row_count;

INSERT INTO supply_hf_inventory_findings
SELECT
    'campaign_opening_formula',
    count(*),
    'Usable opening must equal stocktake plus campaign receipt only.'
FROM supply_work.supply_hf_inventory_campaign_opening
WHERE quantity_available_flag
  AND opening_quantity IS DISTINCT FROM stocktake_quantity + receipt_quantity;

INSERT INTO supply_hf_inventory_findings
SELECT
    'damage_double_count',
    count(*),
    'Linked damage must remain outside the opening formula.'
FROM supply_work.supply_hf_inventory_campaign_opening
WHERE quantity_available_flag
  AND damage_component_key IS NOT NULL
  AND opening_quantity IS DISTINCT FROM stocktake_quantity + receipt_quantity;

INSERT INTO supply_hf_inventory_findings
SELECT
    'interval_formula',
    count(*),
    'Usable interval must equal basis plus included top-ups minus closing.'
FROM supply_work.supply_hf_inventory_interval
WHERE quantity_available_flag
  AND signed_residual IS DISTINCT FROM
        basis_quantity + included_topup_quantity - closing_quantity;

INSERT INTO supply_hf_inventory_findings
SELECT
    'interval_signed_split',
    count(*),
    'Residual must populate exactly one of apparent consumption or unexplained increase.'
FROM supply_work.supply_hf_inventory_interval
WHERE quantity_available_flag
  AND (
      (signed_residual >= 0 AND (
          apparent_consumption_quantity IS DISTINCT FROM signed_residual
          OR unexplained_increase_quantity IS NOT NULL
      ))
      OR
      (signed_residual < 0 AND (
          unexplained_increase_quantity IS DISTINCT FROM abs(signed_residual)
          OR apparent_consumption_quantity IS NOT NULL
      ))
  );

WITH violation AS (
    SELECT count(*) AS rows
    FROM supply_work.supply_hf_inventory_routine_observation
    WHERE NOT quantity_available_flag AND position_quantity IS NOT NULL
    UNION ALL
    SELECT count(*)
    FROM supply_work.supply_hf_inventory_routine_topup
    WHERE NOT quantity_available_flag AND movement_quantity IS NOT NULL
    UNION ALL
    SELECT count(*)
    FROM supply_work.supply_hf_inventory_amdd_component
    WHERE NOT quantity_available_flag AND component_quantity IS NOT NULL
    UNION ALL
    SELECT count(*)
    FROM supply_work.supply_hf_inventory_campaign_opening
    WHERE NOT quantity_available_flag AND opening_quantity IS NOT NULL
    UNION ALL
    SELECT count(*)
    FROM supply_work.supply_hf_inventory_position
    WHERE NOT quantity_available_flag AND position_quantity IS NOT NULL
    UNION ALL
    SELECT count(*)
    FROM supply_work.supply_hf_inventory_interval
    WHERE NOT quantity_available_flag AND signed_residual IS NOT NULL
)
INSERT INTO supply_hf_inventory_findings
SELECT
    'unavailable_numeric_value',
    sum(rows)::bigint,
    'Review/excluded/unavailable evidence must not expose a numeric result.'
FROM violation
HAVING sum(rows) > 0;

INSERT INTO supply_hf_inventory_findings
SELECT
    'unresolved_amdd_primaquine_opening',
    count(*),
    'AMDD primaquine remains unit-unresolved and cannot produce a usable opening.'
FROM supply_work.supply_hf_inventory_campaign_opening
WHERE comparison_unit = 'primaquine_unresolved'
  AND quantity_available_flag;

INSERT INTO supply_hf_inventory_findings
SELECT
    'routine_product_comparison_unit',
    count(*),
    'Routine product must use its accepted named comparison unit.'
FROM (
    SELECT product_key, comparison_unit
    FROM supply_work.supply_hf_inventory_routine_observation
    UNION ALL
    SELECT product_key, comparison_unit
    FROM supply_work.supply_hf_inventory_routine_topup
) q
WHERE comparison_unit IS DISTINCT FROM CASE
    WHEN product_key IN ('mrdt', 'drdt') THEN 'cassette'
    WHEN product_key LIKE 'act%' THEN 'treatment_course'
    WHEN product_key = 'artesunate_injection' THEN 'ampoule'
    WHEN product_key LIKE 'primaquine%' THEN 'tablet'
END;

WITH expected AS (
    SELECT
        q.submission_uid,
        q.stock_org_unit_uid AS hf_uid,
        q.product_key,
        q.business_date AS effective_date,
        sum(q.quantity_raw * CASE
            WHEN q.product_key = 'mrdt' THEN 25
            WHEN q.product_key = 'drdt' THEN 10
            WHEN q.product_key LIKE 'primaquine%' THEN 10
            ELSE 1
        END) AS quantity
    FROM supply_work.supply_routine_stock_product_quantity_projection q
    WHERE q.movement_type = 'receipt'
      AND q.authority_status IN ('valid', 'valid_with_warning')
      AND q.product_quantity_eligible_flag
      AND q.product_key IS NOT NULL
    GROUP BY q.submission_uid, q.stock_org_unit_uid,
        q.product_key, q.business_date
)
INSERT INTO supply_hf_inventory_findings
SELECT
    'routine_topup_uom_multiplier',
    count(*),
    'Usable routine receipts must use accepted RDT/PMQ pack multipliers.'
FROM supply_work.supply_hf_inventory_routine_topup t
JOIN expected e
    ON e.submission_uid = t.source_submission_uid
   AND e.hf_uid = t.hf_uid
   AND e.product_key = t.product_key
   AND e.effective_date = t.effective_date
WHERE t.quantity_available_flag
  AND t.movement_quantity IS DISTINCT FROM e.quantity;

WITH expected_rdt AS (
    SELECT
        h.activity_uid,
        coalesce(h.snapshot_holder_uid, h.effect_holder_uid) AS hf_uid,
        h.product_key,
        h.source_business_date_text::date AS effective_date,
        CASE
            WHEN h.inventory_row_type = 'target_holder_stocktake_snapshot'
                THEN 'stocktake'
            WHEN h.inventory_row_type = 'target_holder_receipt_movement'
                THEN 'campaign_receipt'
            ELSE 'damage_removal'
        END AS component_type,
        CASE
            WHEN h.inventory_row_type = 'target_holder_stocktake_snapshot'
                THEN min(h.quantity_raw * CASE
                    WHEN h.source_category_value = 'MRDT25' THEN 25
                    WHEN h.source_category_value = 'DRDT10' THEN 10
                    ELSE 1
                END)
            ELSE sum(h.quantity_raw * CASE
                WHEN h.source_category_value = 'MRDT25' THEN 25
                WHEN h.source_category_value = 'DRDT10' THEN 10
                ELSE 1
            END)
        END AS quantity
    FROM supply_work.supply_amdd_inventory_accountability_handoff h
    WHERE h.source_row_grain = 'detail'
      AND h.inventory_row_type IN (
          'target_holder_stocktake_snapshot',
          'target_holder_receipt_movement',
          'target_holder_damaged_expired_removal'
      )
      AND h.source_category_value IN ('MRDT25', 'DRDT10', 'MRDT', 'DRDT')
      AND NOT (
          h.inventory_row_type = 'target_holder_stocktake_snapshot'
          AND h.uom_quality_status = 'ok'
      )
    GROUP BY
        h.activity_uid,
        coalesce(h.snapshot_holder_uid, h.effect_holder_uid),
        h.product_key,
        h.source_business_date_text,
        h.inventory_row_type
)
INSERT INTO supply_hf_inventory_findings
SELECT
    'amdd_rdt_uom_multiplier',
    count(*),
    'Usable AMDD RDT components must apply source-labelled pack multipliers.'
FROM supply_work.supply_hf_inventory_amdd_component c
JOIN expected_rdt e
    ON e.activity_uid = c.activity_uid
   AND e.hf_uid = c.hf_uid
   AND e.product_key = c.product_key
   AND e.effective_date = c.effective_date
   AND e.component_type = c.component_type
WHERE c.quantity_available_flag
  AND c.product_key IN ('mrdt', 'drdt')
  AND c.component_quantity IS DISTINCT FROM e.quantity;

WITH groups AS (
    SELECT
        hf_uid,
        product_key,
        comparison_unit,
        count(*) FILTER (WHERE quantity_available_flag) AS usable_rows,
        count(*) FILTER (WHERE latest_supported_flag) AS latest_supported_rows,
        count(*) FILTER (WHERE latest_reported_routine_flag)
            AS latest_reported_rows,
        count(*) FILTER (
            WHERE quantity_available_flag
              AND position_method = 'routine_month_closing'
        ) AS usable_routine_rows
    FROM supply_work.supply_hf_inventory_position
    GROUP BY hf_uid, product_key, comparison_unit
)
INSERT INTO supply_hf_inventory_findings
SELECT
    'latest_position_cardinality',
    count(*),
    'Each usable holder/product/unit group needs one latest-supported row and, when routine evidence exists, one latest-reported routine row.'
FROM groups
WHERE (usable_rows > 0 AND latest_supported_rows <> 1)
   OR (usable_routine_rows > 0 AND latest_reported_rows <> 1)
   OR latest_supported_rows > 1
   OR latest_reported_rows > 1;

INSERT INTO supply_hf_inventory_findings
SELECT
    'position_source_reference',
    count(*),
    'Every position must reference its routine observation or campaign opening.'
FROM supply_work.supply_hf_inventory_position p
WHERE (
    p.position_method = 'routine_month_closing'
    AND NOT EXISTS (
        SELECT 1
        FROM supply_work.supply_hf_inventory_routine_observation o
        WHERE o.observation_key = p.source_position_key
    )
) OR (
    p.position_method = 'campaign_opening'
    AND NOT EXISTS (
        SELECT 1
        FROM supply_work.supply_hf_inventory_campaign_opening o
        WHERE o.opening_key = p.source_position_key
    )
);

INSERT INTO supply_hf_inventory_findings
SELECT
    'interval_position_reference',
    count(*),
    'Every interval closing and non-null basis key must resolve to a position.'
FROM supply_work.supply_hf_inventory_interval i
WHERE NOT EXISTS (
        SELECT 1 FROM supply_work.supply_hf_inventory_position p
        WHERE p.position_key = i.closing_position_key
    )
   OR (
       i.basis_position_key IS NOT NULL
       AND NOT EXISTS (
           SELECT 1 FROM supply_work.supply_hf_inventory_position p
           WHERE p.position_key = i.basis_position_key
       )
   );

INSERT INTO supply_hf_inventory_findings
SELECT
    'forbidden_pipeline_timestamp_column',
    count(*),
    'HF inventory surfaces must not promote Airbyte or transformed-event timestamps.'
FROM information_schema.columns
WHERE table_schema = 'supply_work'
  AND table_name LIKE 'supply_hf_inventory_%'
  AND (
      column_name LIKE '\_airbyte%' ESCAPE '\'
      OR column_name LIKE '%event_created_at%'
      OR column_name LIKE '%transformed%timestamp%'
  );

WITH synthetic_topup AS (
    SELECT *
    FROM (VALUES
        ('eligible_a', DATE '2026-04-10', 5::numeric, true),
        ('eligible_b', DATE '2026-04-20', 7::numeric, true),
        ('collision_like_review', DATE '2026-04-20', 7::numeric, false)
    ) AS t(source_key, effective_date, quantity, quantity_available_flag)
), checked AS (
    SELECT
        sum(quantity) FILTER (WHERE quantity_available_flag)
            AS included_quantity,
        count(*) FILTER (WHERE quantity_available_flag) AS included_count,
        count(*) FILTER (WHERE NOT quantity_available_flag) AS excluded_count
    FROM synthetic_topup
    WHERE effective_date > DATE '2026-03-31'
      AND effective_date <= DATE '2026-04-30'
)
INSERT INTO supply_hf_inventory_findings
SELECT
    'synthetic_multiple_topup_collision',
    1,
    'Two eligible top-ups must add to 12 while the collision-like row remains excluded.'
FROM checked
WHERE included_quantity <> 12
   OR included_count <> 2
   OR excluded_count <> 1
   OR 100 + included_quantity - 80 <> 32;

SELECT *
FROM supply_hf_inventory_findings
ORDER BY check_name;

DO $$
DECLARE
    issue_total bigint;
BEGIN
    SELECT coalesce(sum(issue_count), 0)
    INTO issue_total
    FROM supply_hf_inventory_findings;

    IF issue_total > 0 THEN
        RAISE EXCEPTION
            'HF inventory lower-layer checks failed with % total issues',
            issue_total;
    END IF;
END
$$;

\echo '8) Deterministic business fingerprints (build timestamp excluded)'
SELECT
    'metadata' AS surface,
    count(*) AS rows,
    md5(string_agg(
        md5((to_jsonb(t) - 'build_timestamp')::text),
        '' ORDER BY source_standing_key
    )) AS business_fingerprint
FROM supply_work.supply_hf_inventory_build_metadata t
UNION ALL
SELECT
    'routine_observation', count(*),
    md5(string_agg(
        md5((to_jsonb(t) - 'build_timestamp')::text),
        '' ORDER BY observation_key
    ))
FROM supply_work.supply_hf_inventory_routine_observation t
UNION ALL
SELECT
    'routine_topup', count(*),
    md5(string_agg(
        md5((to_jsonb(t) - 'build_timestamp')::text),
        '' ORDER BY topup_key
    ))
FROM supply_work.supply_hf_inventory_routine_topup t
UNION ALL
SELECT
    'amdd_component', count(*),
    md5(string_agg(
        md5((to_jsonb(t) - 'build_timestamp')::text),
        '' ORDER BY component_key
    ))
FROM supply_work.supply_hf_inventory_amdd_component t
UNION ALL
SELECT
    'campaign_opening', count(*),
    md5(string_agg(
        md5((to_jsonb(t) - 'build_timestamp')::text),
        '' ORDER BY opening_key
    ))
FROM supply_work.supply_hf_inventory_campaign_opening t
UNION ALL
SELECT
    'position', count(*),
    md5(string_agg(
        md5((to_jsonb(t) - 'build_timestamp')::text),
        '' ORDER BY position_key
    ))
FROM supply_work.supply_hf_inventory_position t
UNION ALL
SELECT
    'interval', count(*),
    md5(string_agg(
        md5((to_jsonb(t) - 'build_timestamp')::text),
        '' ORDER BY interval_key
    ))
FROM supply_work.supply_hf_inventory_interval t
ORDER BY surface;
