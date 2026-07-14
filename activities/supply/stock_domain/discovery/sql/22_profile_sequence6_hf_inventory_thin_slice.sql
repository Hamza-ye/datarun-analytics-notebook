\set ON_ERROR_STOP on
\pset pager off

-- Sequence 6 read-only-in-effect HF inventory thin slice.
--
-- This script creates only session-local temporary tables and rolls the
-- transaction back. It does not create, update, or delete persistent data.
-- Business rules come from the accepted HF inventory logical contract and its
-- referenced ADRs. The fixed profile date makes timing results reproducible.

BEGIN;

CREATE TEMP TABLE seq6_routine_observation AS
WITH detail AS (
    SELECT
        q.target_hf_code,
        q.target_hf_name,
        q.stock_org_unit_uid AS hf_uid,
        q.product_key,
        CASE
            WHEN q.product_key IN ('mrdt', 'drdt') THEN 'cassette'
            WHEN q.product_key LIKE 'act%' THEN 'treatment_course'
            WHEN q.product_key = 'artesunate_injection' THEN 'ampoule'
            WHEN q.product_key LIKE 'primaquine%' THEN 'tablet'
        END AS comparison_unit,
        q.business_month,
        (q.business_month + INTERVAL '1 month - 1 day')::date
            AS effective_date,
        q.submission_uid,
        q.event_id,
        q.quantity_raw AS comparison_quantity,
        o.submission_created_date,
        o.submission_last_modified_date,
        CASE
            WHEN q.business_month >= DATE '2026-07-01' THEN false
            WHEN o.submission_created_date::date < q.business_month THEN false
            WHEN o.submission_created_date::date <
                    (q.business_month + INTERVAL '1 month - 1 day')::date
                THEN false
            ELSE true
        END AS timing_eligible,
        o.submission_created_date::date =
            (q.business_month + INTERVAL '1 month - 1 day')::date
            AS close_day_warning
    FROM supply_work.supply_routine_stock_product_quantity_projection q
    JOIN supply_work.supply_routine_stock_movement_observed_detail o
        ON o.source_row_id = q.observed_work_source_row_id
    WHERE q.movement_type = 'stocktake'
      AND q.authority_status IN ('valid', 'valid_with_warning')
      AND q.product_quantity_eligible_flag
      AND q.product_key IS NOT NULL
), submission_candidate AS (
    SELECT
        target_hf_code,
        min(target_hf_name) AS target_hf_name,
        hf_uid,
        product_key,
        comparison_unit,
        business_month,
        effective_date,
        submission_uid,
        count(*) AS detail_row_count,
        count(DISTINCT comparison_quantity) AS distinct_quantity_count,
        min(comparison_quantity) AS candidate_quantity,
        bool_and(timing_eligible) AS timing_eligible,
        bool_or(close_day_warning) AS close_day_warning,
        min(submission_created_date) AS submission_created_date,
        max(submission_last_modified_date) AS submission_last_modified_date,
        string_agg(event_id, ',' ORDER BY event_id) AS event_ids
    FROM detail
    GROUP BY
        target_hf_code,
        hf_uid,
        product_key,
        comparison_unit,
        business_month,
        effective_date,
        submission_uid
), observation_group AS (
    SELECT
        target_hf_code,
        min(target_hf_name) AS target_hf_name,
        hf_uid,
        product_key,
        comparison_unit,
        business_month,
        effective_date,
        count(*) AS submission_count,
        sum(detail_row_count) AS source_detail_row_count,
        count(*) FILTER (WHERE NOT timing_eligible)
            AS timing_excluded_submission_count,
        count(*) FILTER (
            WHERE timing_eligible AND detail_row_count > 1
        ) AS repeated_submission_count,
        count(*) FILTER (
            WHERE timing_eligible AND distinct_quantity_count > 1
        ) AS differing_repeat_submission_count,
        count(*) FILTER (
            WHERE timing_eligible AND distinct_quantity_count = 1
        ) AS eligible_candidate_count,
        count(DISTINCT candidate_quantity) FILTER (
            WHERE timing_eligible AND distinct_quantity_count = 1
        ) AS eligible_distinct_quantity_count,
        min(candidate_quantity) FILTER (
            WHERE timing_eligible AND distinct_quantity_count = 1
        ) AS stable_quantity,
        bool_or(close_day_warning AND timing_eligible) AS close_day_warning,
        min(submission_created_date) AS first_submission_created_date,
        max(submission_created_date) AS last_submission_created_date,
        max(submission_last_modified_date) AS max_submission_last_modified_date,
        string_agg(submission_uid, ',' ORDER BY submission_uid)
            AS submission_uids,
        string_agg(event_ids, ',' ORDER BY submission_uid) AS event_ids
    FROM submission_candidate
    GROUP BY
        target_hf_code,
        hf_uid,
        product_key,
        comparison_unit,
        business_month,
        effective_date
), statused AS (
    SELECT
        *,
        CASE
            WHEN differing_repeat_submission_count > 0
                THEN 'review_required'
            WHEN eligible_distinct_quantity_count > 1
                THEN 'review_required'
            WHEN eligible_candidate_count = 0
                THEN 'excluded'
            WHEN eligible_candidate_count > 1
              OR repeated_submission_count > 0
              OR close_day_warning
              OR timing_excluded_submission_count > 0
                THEN 'usable_with_warning'
            ELSE 'usable'
        END AS evidence_status
    FROM observation_group
)
SELECT
    md5(concat_ws(
        '|',
        'hf_inventory_routine_observation_v1',
        hf_uid,
        product_key,
        comparison_unit,
        business_month::text
    )) AS observation_key,
    target_hf_code,
    target_hf_name,
    hf_uid,
    product_key,
    comparison_unit,
    business_month,
    effective_date,
    evidence_status IN ('usable', 'usable_with_warning')
        AS quantity_available_flag,
    CASE
        WHEN evidence_status IN ('usable', 'usable_with_warning')
            THEN stable_quantity
    END AS position_quantity,
    evidence_status,
    array_remove(ARRAY[
        CASE WHEN differing_repeat_submission_count > 0
            THEN 'differing_repeat_values' END,
        CASE WHEN eligible_distinct_quantity_count > 1
            THEN 'competing_different_quantities' END,
        CASE WHEN eligible_candidate_count > 1
            THEN 'competing_same_quantity' END,
        CASE WHEN repeated_submission_count > 0
            THEN 'identical_repeat_values' END,
        CASE WHEN close_day_warning THEN 'submitted_on_month_close' END,
        CASE WHEN timing_excluded_submission_count > 0
            THEN 'timing_excluded_candidates_preserved' END,
        CASE WHEN eligible_candidate_count = 0
            THEN 'no_finalized_eligible_candidate' END
    ], NULL) AS reason_codes,
    submission_count,
    source_detail_row_count,
    timing_excluded_submission_count,
    repeated_submission_count,
    differing_repeat_submission_count,
    eligible_candidate_count,
    eligible_distinct_quantity_count,
    first_submission_created_date,
    last_submission_created_date,
    max_submission_last_modified_date,
    submission_uids,
    event_ids,
    'hf_inventory_routine_observation_v1'::text AS rule_version
FROM statused;

CREATE INDEX seq6_routine_observation_position_idx
    ON seq6_routine_observation (
        hf_uid, product_key, comparison_unit, effective_date
    );

CREATE TEMP TABLE seq6_routine_topup AS
WITH detail AS (
    SELECT
        q.target_hf_code,
        q.target_hf_name,
        q.stock_org_unit_uid AS hf_uid,
        q.product_key,
        CASE
            WHEN q.product_key IN ('mrdt', 'drdt') THEN 'cassette'
            WHEN q.product_key LIKE 'act%' THEN 'treatment_course'
            WHEN q.product_key = 'artesunate_injection' THEN 'ampoule'
            WHEN q.product_key LIKE 'primaquine%' THEN 'tablet'
        END AS comparison_unit,
        q.business_date AS effective_date,
        q.submission_uid,
        q.event_id,
        q.quantity_raw,
        CASE
            WHEN q.product_key = 'mrdt' THEN q.quantity_raw * 25
            WHEN q.product_key = 'drdt' THEN q.quantity_raw * 10
            WHEN q.product_key LIKE 'primaquine%' THEN q.quantity_raw * 10
            ELSE q.quantity_raw
        END AS comparison_quantity,
        o.submission_created_date,
        o.submission_last_modified_date
    FROM supply_work.supply_routine_stock_product_quantity_projection q
    JOIN supply_work.supply_routine_stock_movement_observed_detail o
        ON o.source_row_id = q.observed_work_source_row_id
    WHERE q.movement_type = 'receipt'
      AND q.authority_status IN ('valid', 'valid_with_warning')
      AND q.product_quantity_eligible_flag
      AND q.product_key IS NOT NULL
), submission_movement AS (
    SELECT
        target_hf_code,
        min(target_hf_name) AS target_hf_name,
        hf_uid,
        product_key,
        comparison_unit,
        effective_date,
        submission_uid,
        count(*) AS line_count,
        sum(comparison_quantity) AS recorded_line_total,
        min(submission_created_date) AS submission_created_date,
        max(submission_last_modified_date) AS submission_last_modified_date,
        string_agg(event_id, ',' ORDER BY event_id) AS event_ids
    FROM detail
    GROUP BY
        target_hf_code,
        hf_uid,
        product_key,
        comparison_unit,
        effective_date,
        submission_uid
), collision_marked AS (
    SELECT
        *,
        count(*) OVER (
            PARTITION BY
                hf_uid,
                product_key,
                comparison_unit,
                effective_date,
                recorded_line_total
        ) AS same_payload_uid_count
    FROM submission_movement
)
SELECT
    md5(concat_ws(
        '|',
        'hf_inventory_routine_topup_v1',
        submission_uid,
        hf_uid,
        product_key,
        comparison_unit,
        effective_date::text
    )) AS topup_key,
    target_hf_code,
    target_hf_name,
    hf_uid,
    product_key,
    comparison_unit,
    effective_date,
    line_count = 1 AND same_payload_uid_count = 1
        AS quantity_available_flag,
    CASE
        WHEN line_count = 1 AND same_payload_uid_count = 1
            THEN recorded_line_total
    END AS movement_quantity,
    CASE
        WHEN line_count > 1 OR same_payload_uid_count > 1
            THEN 'review_required'
        WHEN recorded_line_total = 0 THEN 'usable_with_warning'
        ELSE 'usable'
    END AS evidence_status,
    array_remove(ARRAY[
        CASE WHEN line_count > 1 THEN 'repeated_product_line' END,
        CASE WHEN same_payload_uid_count > 1 THEN 'collision_like_uid' END,
        CASE WHEN recorded_line_total = 0 THEN 'recorded_zero_effect' END
    ], NULL) AS reason_codes,
    submission_uid,
    event_ids,
    line_count,
    same_payload_uid_count,
    submission_created_date,
    submission_last_modified_date,
    'hf_inventory_routine_topup_v1'::text AS rule_version
FROM collision_marked;

CREATE INDEX seq6_routine_topup_interval_idx
    ON seq6_routine_topup (
        hf_uid, product_key, comparison_unit, effective_date
    );

CREATE TEMP TABLE seq6_amdd_component AS
WITH raw AS (
    SELECT
        activity_uid,
        coalesce(snapshot_holder_uid, effect_holder_uid) AS hf_uid,
        inventory_row_type,
        submission_uid,
        event_id,
        source_category_value,
        product_key,
        CASE
            WHEN source_business_date_text ~ '^\d{4}-\d{2}-\d{2}$'
                THEN source_business_date_text::date
        END AS effective_date,
        quantity_raw,
        submission_created_date,
        submission_last_modified_date,
        uom_quality_status,
        CASE
            WHEN source_category_value IN
                    ('MRDT25', 'DRDT10', 'MRDT', 'DRDT')
                THEN 'cassette'
            WHEN source_category_value IN
                    ('ACT20', 'ACT40', 'ACT60', 'ACT80')
                THEN 'treatment_course'
            WHEN source_category_value = 'ARTINJ' THEN 'ampoule'
            WHEN source_category_value LIKE 'PMQ%'
                THEN 'primaquine_unresolved'
        END AS comparison_unit,
        CASE
            WHEN source_category_value = 'MRDT25' THEN quantity_raw * 25
            WHEN source_category_value = 'DRDT10' THEN quantity_raw * 10
            WHEN source_category_value IN
                    ('MRDT', 'DRDT', 'ACT20', 'ACT40', 'ACT60',
                     'ACT80', 'ARTINJ')
                THEN quantity_raw
        END AS comparison_quantity,
        source_category_value IN
                ('MRDT25', 'DRDT10', 'MRDT', 'DRDT', 'ACT20',
                 'ACT40', 'ACT60', 'ACT80', 'ARTINJ')
          AND NOT (
              inventory_row_type = 'target_holder_stocktake_snapshot'
              AND uom_quality_status = 'ok'
          ) AS unit_ready
    FROM supply_work.supply_amdd_inventory_accountability_handoff
    WHERE source_row_grain = 'detail'
      AND inventory_row_type IN (
          'target_holder_stocktake_snapshot',
          'target_holder_receipt_movement',
          'target_holder_damaged_expired_removal'
      )
      AND coalesce(snapshot_holder_uid, effect_holder_uid) IS NOT NULL
), submission_component AS (
    SELECT
        activity_uid,
        hf_uid,
        inventory_row_type,
        product_key,
        comparison_unit,
        effective_date,
        submission_uid,
        count(*) AS line_count,
        count(DISTINCT comparison_quantity) AS distinct_quantity_count,
        min(comparison_quantity) AS candidate_quantity,
        sum(comparison_quantity) AS recorded_line_total,
        bool_and(unit_ready) AS unit_ready,
        bool_or(uom_quality_status = 'ok') AS stale_shape_uom_flag,
        min(submission_created_date) AS submission_created_date,
        max(submission_last_modified_date) AS submission_last_modified_date,
        string_agg(event_id, ',' ORDER BY event_id) AS event_ids
    FROM raw
    GROUP BY
        activity_uid,
        hf_uid,
        inventory_row_type,
        product_key,
        comparison_unit,
        effective_date,
        submission_uid
), stocktake AS (
    SELECT
        activity_uid,
        hf_uid,
        product_key,
        comparison_unit,
        effective_date,
        'stocktake'::text AS component_type,
        count(*) AS submission_count,
        sum(line_count) AS source_detail_row_count,
        count(*) FILTER (WHERE line_count > 1)
            AS repeated_submission_count,
        count(*) FILTER (WHERE distinct_quantity_count > 1)
            AS differing_repeat_submission_count,
        count(*) FILTER (WHERE NOT unit_ready)
            AS unit_unresolved_submission_count,
        count(*) FILTER (WHERE unit_ready AND distinct_quantity_count = 1)
            AS usable_candidate_count,
        count(DISTINCT candidate_quantity) FILTER (
            WHERE unit_ready AND distinct_quantity_count = 1
        ) AS usable_distinct_quantity_count,
        min(candidate_quantity) FILTER (
            WHERE unit_ready AND distinct_quantity_count = 1
        ) AS stable_quantity,
        bool_or(stale_shape_uom_flag) AS stale_shape_uom_flag,
        string_agg(submission_uid, ',' ORDER BY submission_uid)
            AS submission_uids,
        string_agg(event_ids, ',' ORDER BY submission_uid) AS event_ids,
        max(submission_last_modified_date) AS max_submission_last_modified_date
    FROM submission_component
    WHERE inventory_row_type = 'target_holder_stocktake_snapshot'
    GROUP BY
        activity_uid,
        hf_uid,
        product_key,
        comparison_unit,
        effective_date
), stocktake_statused AS (
    SELECT
        *,
        unit_unresolved_submission_count = 0
          AND differing_repeat_submission_count = 0
          AND usable_candidate_count > 0
          AND usable_distinct_quantity_count = 1
            AS quantity_available_flag,
        CASE
            WHEN unit_unresolved_submission_count > 0
              OR differing_repeat_submission_count > 0
              OR usable_candidate_count = 0
              OR usable_distinct_quantity_count <> 1
                THEN 'review_required'
            WHEN submission_count > 1 OR repeated_submission_count > 0
                THEN 'usable_with_warning'
            ELSE 'usable'
        END AS evidence_status
    FROM stocktake
), movement AS (
    SELECT
        activity_uid,
        hf_uid,
        product_key,
        comparison_unit,
        effective_date,
        CASE
            WHEN inventory_row_type = 'target_holder_receipt_movement'
                THEN 'campaign_receipt'
            ELSE 'damage_removal'
        END AS component_type,
        count(*) AS submission_count,
        sum(line_count) AS source_detail_row_count,
        count(*) FILTER (WHERE line_count > 1)
            AS repeated_submission_count,
        count(*) FILTER (WHERE NOT unit_ready)
            AS unit_unresolved_submission_count,
        sum(recorded_line_total) FILTER (
            WHERE line_count = 1 AND unit_ready
        ) AS stable_quantity,
        string_agg(submission_uid, ',' ORDER BY submission_uid)
            AS submission_uids,
        string_agg(event_ids, ',' ORDER BY submission_uid) AS event_ids,
        max(submission_last_modified_date) AS max_submission_last_modified_date
    FROM submission_component
    WHERE inventory_row_type IN (
        'target_holder_receipt_movement',
        'target_holder_damaged_expired_removal'
    )
    GROUP BY
        activity_uid,
        hf_uid,
        product_key,
        comparison_unit,
        effective_date,
        inventory_row_type
), movement_statused AS (
    SELECT
        *,
        repeated_submission_count = 0
          AND unit_unresolved_submission_count = 0
            AS quantity_available_flag,
        CASE
            WHEN repeated_submission_count > 0
              OR unit_unresolved_submission_count > 0
                THEN 'review_required'
            WHEN submission_count > 1 THEN 'usable_with_warning'
            ELSE 'usable'
        END AS evidence_status,
        false AS stale_shape_uom_flag,
        NULL::bigint AS differing_repeat_submission_count,
        NULL::bigint AS usable_candidate_count,
        NULL::bigint AS usable_distinct_quantity_count
    FROM movement
)
SELECT
    md5(concat_ws(
        '|',
        'hf_inventory_amdd_component_v1',
        activity_uid,
        hf_uid,
        product_key,
        comparison_unit,
        effective_date::text,
        component_type
    )) AS component_key,
    activity_uid,
    hf_uid,
    product_key,
    comparison_unit,
    effective_date,
    component_type,
    quantity_available_flag,
    CASE WHEN quantity_available_flag THEN stable_quantity END
        AS component_quantity,
    evidence_status,
    array_remove(ARRAY[
        CASE WHEN unit_unresolved_submission_count > 0
            THEN 'unit_unresolved' END,
        CASE WHEN stale_shape_uom_flag THEN 'stale_shape_uom' END,
        CASE WHEN repeated_submission_count > 0
            THEN 'repeated_product_line' END,
        CASE WHEN coalesce(differing_repeat_submission_count, 0) > 0
            THEN 'differing_repeat_values' END,
        CASE WHEN coalesce(usable_distinct_quantity_count, 1) > 1
            THEN 'same_date_competing_different_quantities' END,
        CASE WHEN submission_count > 1
          AND coalesce(usable_distinct_quantity_count, 1) = 1
            THEN 'same_date_multiple_submissions' END
    ], NULL) AS reason_codes,
    submission_count,
    source_detail_row_count,
    repeated_submission_count,
    unit_unresolved_submission_count,
    submission_uids,
    event_ids,
    max_submission_last_modified_date,
    'hf_inventory_amdd_component_v1'::text AS rule_version
FROM stocktake_statused
UNION ALL
SELECT
    md5(concat_ws(
        '|',
        'hf_inventory_amdd_component_v1',
        activity_uid,
        hf_uid,
        product_key,
        comparison_unit,
        effective_date::text,
        component_type
    )),
    activity_uid,
    hf_uid,
    product_key,
    comparison_unit,
    effective_date,
    component_type,
    quantity_available_flag,
    CASE WHEN quantity_available_flag THEN stable_quantity END,
    evidence_status,
    array_remove(ARRAY[
        CASE WHEN unit_unresolved_submission_count > 0
            THEN 'unit_unresolved' END,
        CASE WHEN repeated_submission_count > 0
            THEN 'repeated_product_line' END,
        CASE WHEN submission_count > 1
            THEN 'multiple_recorded_movements' END
    ], NULL),
    submission_count,
    source_detail_row_count,
    repeated_submission_count,
    unit_unresolved_submission_count,
    submission_uids,
    event_ids,
    max_submission_last_modified_date,
    'hf_inventory_amdd_component_v1'::text
FROM movement_statused;

CREATE INDEX seq6_amdd_component_opening_idx
    ON seq6_amdd_component (
        activity_uid, hf_uid, product_key, comparison_unit,
        effective_date, component_type
    );

CREATE TEMP TABLE seq6_campaign_opening AS
WITH opening_key AS (
    SELECT activity_uid, hf_uid, product_key, comparison_unit, effective_date
    FROM seq6_amdd_component
    WHERE component_type = 'stocktake'
    UNION
    SELECT activity_uid, hf_uid, product_key, comparison_unit, effective_date
    FROM seq6_amdd_component
    WHERE component_type = 'campaign_receipt'
)
SELECT
    md5(concat_ws(
        '|',
        'hf_inventory_campaign_opening_v1',
        k.activity_uid,
        k.hf_uid,
        k.product_key,
        k.comparison_unit,
        k.effective_date::text
    )) AS opening_key,
    k.activity_uid,
    k.hf_uid,
    k.product_key,
    k.comparison_unit,
    k.effective_date,
    s.component_key AS stocktake_component_key,
    s.component_quantity AS stocktake_quantity,
    r.component_key AS receipt_component_key,
    r.component_quantity AS receipt_quantity,
    d.component_key AS damage_component_key,
    d.component_quantity AS damage_quantity,
    s.quantity_available_flag AND r.quantity_available_flag
        AS quantity_available_flag,
    CASE
        WHEN s.quantity_available_flag AND r.quantity_available_flag
            THEN s.component_quantity + r.component_quantity
    END AS opening_quantity,
    CASE
        WHEN s.component_key IS NULL THEN 'review_required'
        WHEN r.component_key IS NULL THEN 'review_required'
        WHEN NOT s.quantity_available_flag OR NOT r.quantity_available_flag
            THEN 'review_required'
        WHEN s.evidence_status = 'usable_with_warning'
          OR r.evidence_status = 'usable_with_warning'
            THEN 'usable_with_warning'
        ELSE 'usable'
    END AS evidence_status,
    array_remove(ARRAY[
        CASE WHEN s.component_key IS NULL THEN 'missing_stocktake' END,
        CASE WHEN r.component_key IS NULL THEN 'missing_campaign_receipt' END,
        CASE WHEN s.component_key IS NOT NULL
               AND NOT s.quantity_available_flag
            THEN 'stocktake_unavailable' END,
        CASE WHEN r.component_key IS NOT NULL
               AND NOT r.quantity_available_flag
            THEN 'campaign_receipt_unavailable' END,
        CASE WHEN d.component_key IS NOT NULL
            THEN 'damage_preserved_separately' END
    ], NULL) AS reason_codes,
    greatest(
        s.max_submission_last_modified_date,
        r.max_submission_last_modified_date,
        d.max_submission_last_modified_date
    ) AS max_submission_last_modified_date,
    'hf_inventory_campaign_opening_v1'::text AS rule_version
FROM opening_key k
LEFT JOIN seq6_amdd_component s
    ON s.activity_uid = k.activity_uid
   AND s.hf_uid = k.hf_uid
   AND s.product_key = k.product_key
   AND s.comparison_unit = k.comparison_unit
   AND s.effective_date = k.effective_date
   AND s.component_type = 'stocktake'
LEFT JOIN seq6_amdd_component r
    ON r.activity_uid = k.activity_uid
   AND r.hf_uid = k.hf_uid
   AND r.product_key = k.product_key
   AND r.comparison_unit = k.comparison_unit
   AND r.effective_date = k.effective_date
   AND r.component_type = 'campaign_receipt'
LEFT JOIN seq6_amdd_component d
    ON d.activity_uid = k.activity_uid
   AND d.hf_uid = k.hf_uid
   AND d.product_key = k.product_key
   AND d.comparison_unit = k.comparison_unit
   AND d.effective_date = k.effective_date
   AND d.component_type = 'damage_removal';

CREATE INDEX seq6_campaign_opening_position_idx
    ON seq6_campaign_opening (
        hf_uid, product_key, comparison_unit, effective_date
    );

CREATE TEMP TABLE seq6_supported_position AS
WITH candidate AS (
    SELECT
        observation_key AS source_position_key,
        'routine_month_closing'::text AS position_method,
        hf_uid,
        product_key,
        comparison_unit,
        effective_date,
        business_month,
        position_quantity,
        evidence_status
    FROM seq6_routine_observation
    WHERE quantity_available_flag
    UNION ALL
    SELECT
        opening_key,
        'campaign_opening',
        hf_uid,
        product_key,
        comparison_unit,
        effective_date,
        NULL::date,
        opening_quantity,
        evidence_status
    FROM seq6_campaign_opening
    WHERE quantity_available_flag
), position_date AS (
    SELECT
        hf_uid,
        product_key,
        comparison_unit,
        effective_date,
        count(*) AS candidate_count,
        count(DISTINCT position_quantity) AS distinct_quantity_count,
        min(source_position_key) AS source_position_key,
        min(position_method) AS position_method,
        min(business_month) AS business_month,
        min(position_quantity) AS position_quantity,
        bool_or(evidence_status = 'usable_with_warning') AS warning_flag
    FROM candidate
    GROUP BY hf_uid, product_key, comparison_unit, effective_date
)
SELECT
    md5(concat_ws(
        '|',
        'hf_inventory_position_v1',
        hf_uid,
        product_key,
        comparison_unit,
        effective_date::text
    )) AS position_key,
    source_position_key,
    position_method,
    hf_uid,
    product_key,
    comparison_unit,
    effective_date,
    business_month,
    candidate_count = 1 AS quantity_available_flag,
    CASE WHEN candidate_count = 1 THEN position_quantity END
        AS position_quantity,
    CASE
        WHEN candidate_count > 1 THEN 'review_required'
        WHEN warning_flag THEN 'usable_with_warning'
        ELSE 'usable'
    END AS evidence_status,
    array_remove(ARRAY[
        CASE WHEN candidate_count > 1
            THEN 'same_date_position_competition' END
    ], NULL) AS reason_codes,
    candidate_count,
    distinct_quantity_count,
    'hf_inventory_position_v1'::text AS rule_version
FROM position_date;

CREATE INDEX seq6_supported_position_basis_idx
    ON seq6_supported_position (
        hf_uid, product_key, comparison_unit, effective_date DESC
    )
    WHERE quantity_available_flag;

CREATE TEMP TABLE seq6_inventory_interval AS
SELECT
    md5(concat_ws(
        '|',
        'hf_inventory_interval_v1',
        current_position.position_key,
        coalesce(basis.position_key, '<missing>')
    )) AS interval_key,
    current_position.hf_uid,
    current_position.product_key,
    current_position.comparison_unit,
    basis.position_key AS basis_position_key,
    basis.position_method AS basis_position_method,
    basis.effective_date AS basis_effective_date,
    basis.business_month AS basis_business_month,
    basis.position_quantity AS basis_quantity,
    current_position.position_key AS closing_position_key,
    current_position.effective_date AS closing_effective_date,
    current_position.business_month AS closing_business_month,
    current_position.position_quantity AS closing_quantity,
    coalesce(topup.included_topup_count, 0) AS included_topup_count,
    coalesce(topup.included_topup_quantity, 0) AS included_topup_quantity,
    coalesce(topup.review_topup_count, 0) AS review_topup_count,
    coalesce(topup.opening_date_topup_count, 0)
        AS opening_date_topup_count,
    CASE
        WHEN basis.position_key IS NULL THEN false
        WHEN basis.position_method = 'campaign_opening' THEN true
        WHEN basis.position_method = 'routine_month_closing'
         AND current_position.business_month =
                (basis.business_month + INTERVAL '1 month')::date
            THEN true
        ELSE false
    END AS quantity_available_flag,
    CASE
        WHEN basis.position_method = 'campaign_opening'
          OR (
              basis.position_method = 'routine_month_closing'
              AND current_position.business_month =
                    (basis.business_month + INTERVAL '1 month')::date
          )
            THEN basis.position_quantity
               + coalesce(topup.included_topup_quantity, 0)
               - current_position.position_quantity
    END AS signed_residual,
    CASE
        WHEN basis.position_key IS NULL THEN 'review_required'
        WHEN basis.position_method = 'routine_month_closing'
         AND current_position.business_month <>
                (basis.business_month + INTERVAL '1 month')::date
            THEN 'review_required'
        WHEN coalesce(topup.review_topup_count, 0) > 0
          OR coalesce(topup.opening_date_topup_count, 0) > 0
            THEN 'usable_with_warning'
        WHEN current_position.evidence_status = 'usable_with_warning'
          OR basis.evidence_status = 'usable_with_warning'
            THEN 'usable_with_warning'
        ELSE 'usable'
    END AS evidence_status,
    array_remove(ARRAY[
        CASE WHEN basis.position_key IS NULL THEN 'missing_basis' END,
        CASE
            WHEN basis.position_method = 'routine_month_closing'
             AND current_position.business_month <>
                    (basis.business_month + INTERVAL '1 month')::date
                THEN 'nonconsecutive_routine_gap'
        END,
        CASE WHEN coalesce(topup.review_topup_count, 0) > 0
            THEN 'review_topup_excluded' END,
        CASE WHEN coalesce(topup.opening_date_topup_count, 0) > 0
            THEN 'opening_date_topup_order_unresolved' END,
        CASE WHEN coalesce(topup.total_topup_count, 0) = 0
            THEN 'no_recorded_routine_topup' END
    ], NULL) AS reason_codes,
    'hf_inventory_interval_v1'::text AS rule_version
FROM seq6_supported_position current_position
LEFT JOIN LATERAL (
    SELECT p.*
    FROM seq6_supported_position p
    WHERE p.hf_uid = current_position.hf_uid
      AND p.product_key = current_position.product_key
      AND p.comparison_unit = current_position.comparison_unit
      AND p.effective_date < current_position.effective_date
      AND p.quantity_available_flag
    ORDER BY p.effective_date DESC, p.position_key
    LIMIT 1
) basis ON true
LEFT JOIN LATERAL (
    SELECT
        count(*) AS total_topup_count,
        count(*) FILTER (
            WHERE t.quantity_available_flag
              AND t.effective_date > basis.effective_date
        ) AS included_topup_count,
        sum(t.movement_quantity) FILTER (
            WHERE t.quantity_available_flag
              AND t.effective_date > basis.effective_date
        ) AS included_topup_quantity,
        count(*) FILTER (
            WHERE NOT t.quantity_available_flag
              AND t.effective_date > basis.effective_date
        ) AS review_topup_count,
        count(*) FILTER (
            WHERE basis.position_method = 'campaign_opening'
              AND t.effective_date = basis.effective_date
        ) AS opening_date_topup_count
    FROM seq6_routine_topup t
    WHERE t.hf_uid = current_position.hf_uid
      AND t.product_key = current_position.product_key
      AND t.comparison_unit = current_position.comparison_unit
      AND t.effective_date >= basis.effective_date
      AND t.effective_date <= current_position.effective_date
) topup ON true
WHERE current_position.position_method = 'routine_month_closing'
  AND current_position.quantity_available_flag;

\echo 'SEQUENCE6_SOURCE_WATERMARKS'
SELECT
    'routine' AS source_context,
    max(submission_created_date) AS max_submission_created_date,
    max(submission_last_modified_date) AS max_submission_last_modified_date
FROM supply_work.supply_routine_stock_movement_observed_detail
UNION ALL
SELECT
    'amdd',
    max(submission_created_date),
    max(submission_last_modified_date)
FROM supply_work.supply_amdd_campaign_observed_detail
ORDER BY source_context;

\echo 'ROUTINE_OBSERVATION_STATUS_COUNTS'
SELECT
    evidence_status,
    count(*) AS row_count,
    count(*) FILTER (
        WHERE reason_codes && ARRAY['competing_different_quantities']
    ) AS competing_different_rows,
    count(*) FILTER (
        WHERE reason_codes && ARRAY['differing_repeat_values']
    ) AS differing_repeat_rows,
    count(*) FILTER (
        WHERE reason_codes && ARRAY['no_finalized_eligible_candidate']
    ) AS no_finalized_candidate_rows
FROM seq6_routine_observation
GROUP BY evidence_status
ORDER BY evidence_status;

\echo 'ROUTINE_TOPUP_STATUS_COUNTS'
SELECT evidence_status, reason_codes, count(*) AS row_count
FROM seq6_routine_topup
GROUP BY evidence_status, reason_codes
ORDER BY evidence_status, reason_codes;

\echo 'AMDD_OPENING_STATUS_COUNTS'
SELECT
    evidence_status,
    count(*) AS row_count,
    count(*) FILTER (
        WHERE reason_codes && ARRAY['missing_stocktake']
    ) AS missing_stocktake_rows,
    count(*) FILTER (
        WHERE reason_codes && ARRAY['missing_campaign_receipt']
    ) AS missing_receipt_rows,
    count(*) FILTER (
        WHERE reason_codes && ARRAY['stocktake_unavailable']
    ) AS unavailable_stocktake_rows,
    count(*) FILTER (
        WHERE reason_codes && ARRAY['campaign_receipt_unavailable']
    ) AS unavailable_receipt_rows,
    count(*) FILTER (
        WHERE reason_codes && ARRAY['damage_preserved_separately']
    ) AS damage_linked_rows
FROM seq6_campaign_opening
GROUP BY evidence_status
ORDER BY evidence_status;

\echo 'INTERVAL_STATUS_COUNTS'
SELECT
    evidence_status,
    basis_position_method,
    count(*) AS row_count,
    count(*) FILTER (WHERE signed_residual < 0) AS negative_row_count,
    count(*) FILTER (WHERE NOT quantity_available_flag)
        AS unavailable_row_count,
    count(*) FILTER (WHERE review_topup_count > 0)
        AS review_topup_row_count,
    max(included_topup_count) AS max_included_topup_count
FROM seq6_inventory_interval
GROUP BY evidence_status, basis_position_method
ORDER BY evidence_status, basis_position_method;

\echo 'REPRESENTATIVE_REAL_CASES'
WITH case_candidate AS (
    SELECT
        'campaign_opening_to_closing'::text AS case_type,
        i.interval_key AS record_key,
        i.hf_uid,
        i.product_key,
        i.comparison_unit,
        i.basis_effective_date,
        i.closing_effective_date,
        i.basis_quantity,
        i.included_topup_quantity,
        i.closing_quantity,
        i.signed_residual,
        i.evidence_status,
        i.reason_codes
    FROM seq6_inventory_interval i
    WHERE i.quantity_available_flag
      AND i.basis_position_method = 'campaign_opening'
      AND i.signed_residual >= 0

    UNION ALL

    SELECT
        'consecutive_routine_with_topup',
        i.interval_key,
        i.hf_uid,
        i.product_key,
        i.comparison_unit,
        i.basis_effective_date,
        i.closing_effective_date,
        i.basis_quantity,
        i.included_topup_quantity,
        i.closing_quantity,
        i.signed_residual,
        i.evidence_status,
        i.reason_codes
    FROM seq6_inventory_interval i
    WHERE i.quantity_available_flag
      AND i.basis_position_method = 'routine_month_closing'
      AND i.included_topup_count > 0

    UNION ALL

    SELECT
        'negative_residual',
        i.interval_key,
        i.hf_uid,
        i.product_key,
        i.comparison_unit,
        i.basis_effective_date,
        i.closing_effective_date,
        i.basis_quantity,
        i.included_topup_quantity,
        i.closing_quantity,
        i.signed_residual,
        i.evidence_status,
        i.reason_codes
    FROM seq6_inventory_interval i
    WHERE i.quantity_available_flag
      AND i.signed_residual < 0

    UNION ALL

    SELECT
        'missing_or_gap_basis',
        i.interval_key,
        i.hf_uid,
        i.product_key,
        i.comparison_unit,
        i.basis_effective_date,
        i.closing_effective_date,
        i.basis_quantity,
        i.included_topup_quantity,
        i.closing_quantity,
        i.signed_residual,
        i.evidence_status,
        i.reason_codes
    FROM seq6_inventory_interval i
    WHERE NOT i.quantity_available_flag

    UNION ALL

    SELECT
        'competing_routine_stocktake',
        o.observation_key,
        o.hf_uid,
        o.product_key,
        o.comparison_unit,
        NULL::date,
        o.effective_date,
        NULL::numeric,
        NULL::numeric,
        o.position_quantity,
        NULL::numeric,
        o.evidence_status,
        o.reason_codes
    FROM seq6_routine_observation o
    WHERE o.reason_codes && ARRAY['competing_different_quantities']

    UNION ALL

    SELECT
        'review_required_routine_receipt',
        t.topup_key,
        t.hf_uid,
        t.product_key,
        t.comparison_unit,
        t.effective_date,
        t.effective_date,
        NULL::numeric,
        t.movement_quantity,
        NULL::numeric,
        NULL::numeric,
        t.evidence_status,
        t.reason_codes
    FROM seq6_routine_topup t
    WHERE NOT t.quantity_available_flag

    UNION ALL

    SELECT
        'unit_unresolved_amdd_opening',
        o.opening_key,
        o.hf_uid,
        o.product_key,
        o.comparison_unit,
        o.effective_date,
        o.effective_date,
        o.stocktake_quantity,
        o.receipt_quantity,
        o.opening_quantity,
        NULL::numeric,
        o.evidence_status,
        o.reason_codes
    FROM seq6_campaign_opening o
    WHERE o.comparison_unit = 'primaquine_unresolved'
), ranked AS (
    SELECT
        *,
        count(*) OVER (PARTITION BY case_type) AS case_population,
        row_number() OVER (
            PARTITION BY case_type
            ORDER BY closing_effective_date, hf_uid, product_key, record_key
        ) AS case_rank
    FROM case_candidate
)
SELECT
    case_type,
    case_population,
    record_key,
    hf_uid,
    product_key,
    comparison_unit,
    basis_effective_date,
    closing_effective_date,
    basis_quantity,
    included_topup_quantity,
    closing_quantity,
    signed_residual,
    evidence_status,
    reason_codes
FROM ranked
WHERE case_rank = 1
ORDER BY case_type;

\echo 'REPRESENTATIVE_SOURCE_TRACE'
WITH campaign_case AS (
    SELECT i.*
    FROM seq6_inventory_interval i
    JOIN seq6_supported_position bp
        ON bp.position_key = i.basis_position_key
    JOIN seq6_campaign_opening o
        ON o.opening_key = bp.source_position_key
    WHERE i.quantity_available_flag
      AND i.basis_position_method = 'campaign_opening'
      AND i.signed_residual >= 0
      AND o.damage_quantity > 0
    ORDER BY i.closing_effective_date, i.hf_uid, i.product_key
    LIMIT 1
), campaign_trace AS (
    SELECT
        'campaign_opening_interval'::text AS trace_type,
        i.interval_key,
        o.opening_key,
        o.activity_uid,
        i.hf_uid,
        i.product_key,
        i.comparison_unit,
        o.stocktake_quantity,
        s.submission_uids AS stocktake_submission_uids,
        s.event_ids AS stocktake_event_ids,
        o.receipt_quantity,
        r.submission_uids AS receipt_submission_uids,
        r.event_ids AS receipt_event_ids,
        o.damage_quantity,
        d.submission_uids AS damage_submission_uids,
        d.event_ids AS damage_event_ids,
        i.closing_quantity,
        c.submission_uids AS closing_submission_uids,
        c.event_ids AS closing_event_ids,
        i.signed_residual
    FROM campaign_case i
    JOIN seq6_supported_position bp
        ON bp.position_key = i.basis_position_key
    JOIN seq6_campaign_opening o
        ON o.opening_key = bp.source_position_key
    JOIN seq6_amdd_component s
        ON s.component_key = o.stocktake_component_key
    JOIN seq6_amdd_component r
        ON r.component_key = o.receipt_component_key
    LEFT JOIN seq6_amdd_component d
        ON d.component_key = o.damage_component_key
    JOIN seq6_supported_position cp
        ON cp.position_key = i.closing_position_key
    JOIN seq6_routine_observation c
        ON c.observation_key = cp.source_position_key
), topup_case AS (
    SELECT i.*
    FROM seq6_inventory_interval i
    WHERE i.quantity_available_flag
      AND i.basis_position_method = 'routine_month_closing'
      AND i.included_topup_count > 0
    ORDER BY i.closing_effective_date, i.hf_uid, i.product_key
    LIMIT 1
)
SELECT * FROM campaign_trace
UNION ALL
SELECT
    'routine_topup_interval',
    i.interval_key,
    NULL::text,
    NULL::text,
    i.hf_uid,
    i.product_key,
    i.comparison_unit,
    i.basis_quantity,
    b.submission_uids,
    b.event_ids,
    i.included_topup_quantity,
    string_agg(t.submission_uid, ',' ORDER BY t.submission_uid),
    string_agg(t.event_ids, ',' ORDER BY t.submission_uid),
    NULL::numeric,
    NULL::text,
    NULL::text,
    i.closing_quantity,
    c.submission_uids,
    c.event_ids,
    i.signed_residual
FROM topup_case i
JOIN seq6_supported_position bp
    ON bp.position_key = i.basis_position_key
JOIN seq6_routine_observation b
    ON b.observation_key = bp.source_position_key
JOIN seq6_supported_position cp
    ON cp.position_key = i.closing_position_key
JOIN seq6_routine_observation c
    ON c.observation_key = cp.source_position_key
JOIN seq6_routine_topup t
    ON t.hf_uid = i.hf_uid
   AND t.product_key = i.product_key
   AND t.comparison_unit = i.comparison_unit
   AND t.effective_date > i.basis_effective_date
   AND t.effective_date <= i.closing_effective_date
   AND t.quantity_available_flag
GROUP BY
    i.interval_key,
    i.hf_uid,
    i.product_key,
    i.comparison_unit,
    i.basis_quantity,
    b.submission_uids,
    b.event_ids,
    i.included_topup_quantity,
    i.closing_quantity,
    c.submission_uids,
    c.event_ids,
    i.signed_residual;

\echo 'THIN_SLICE_INVARIANT_CHECKS'
WITH checks AS (
    SELECT
        'routine_observation_source_row_conservation'::text AS check_name,
        (
            SELECT count(*)
            FROM supply_work.supply_routine_stock_product_quantity_projection q
            JOIN supply_work.supply_routine_stock_movement_observed_detail o
                ON o.source_row_id = q.observed_work_source_row_id
            WHERE q.movement_type = 'stocktake'
              AND q.authority_status IN ('valid', 'valid_with_warning')
              AND q.product_quantity_eligible_flag
              AND q.product_key IS NOT NULL
        )::numeric AS expected_value,
        (SELECT sum(source_detail_row_count)
         FROM seq6_routine_observation)::numeric AS actual_value

    UNION ALL

    SELECT
        'routine_topup_source_row_conservation',
        (
            SELECT count(*)
            FROM supply_work.supply_routine_stock_product_quantity_projection q
            JOIN supply_work.supply_routine_stock_movement_observed_detail o
                ON o.source_row_id = q.observed_work_source_row_id
            WHERE q.movement_type = 'receipt'
              AND q.authority_status IN ('valid', 'valid_with_warning')
              AND q.product_quantity_eligible_flag
              AND q.product_key IS NOT NULL
        )::numeric,
        (SELECT sum(line_count) FROM seq6_routine_topup)::numeric

    UNION ALL

    SELECT
        'amdd_component_source_row_conservation',
        (
            SELECT count(*)
            FROM supply_work.supply_amdd_inventory_accountability_handoff
            WHERE source_row_grain = 'detail'
              AND inventory_row_type IN (
                  'target_holder_stocktake_snapshot',
                  'target_holder_receipt_movement',
                  'target_holder_damaged_expired_removal'
              )
              AND coalesce(snapshot_holder_uid, effect_holder_uid) IS NOT NULL
        )::numeric,
        (SELECT sum(source_detail_row_count)
         FROM seq6_amdd_component)::numeric

    UNION ALL

    SELECT
        'logical_key_uniqueness_violations',
        0,
        (
            (SELECT count(*) - count(DISTINCT observation_key)
             FROM seq6_routine_observation)
          + (SELECT count(*) - count(DISTINCT topup_key)
             FROM seq6_routine_topup)
          + (SELECT count(*) - count(DISTINCT component_key)
             FROM seq6_amdd_component)
          + (SELECT count(*) - count(DISTINCT opening_key)
             FROM seq6_campaign_opening)
          + (SELECT count(*) - count(DISTINCT position_key)
             FROM seq6_supported_position)
          + (SELECT count(*) - count(DISTINCT interval_key)
             FROM seq6_inventory_interval)
        )::numeric

    UNION ALL

    SELECT
        'campaign_opening_formula_violations',
        0,
        count(*)::numeric
    FROM seq6_campaign_opening
    WHERE quantity_available_flag
      AND opening_quantity IS DISTINCT FROM stocktake_quantity + receipt_quantity

    UNION ALL

    SELECT
        'interval_formula_violations',
        0,
        count(*)::numeric
    FROM seq6_inventory_interval
    WHERE quantity_available_flag
      AND signed_residual IS DISTINCT FROM
            basis_quantity + included_topup_quantity - closing_quantity

    UNION ALL

    SELECT
        'unavailable_numeric_quantity_violations',
        0,
        (
            (SELECT count(*) FROM seq6_routine_observation
             WHERE NOT quantity_available_flag
               AND position_quantity IS NOT NULL)
          + (SELECT count(*) FROM seq6_routine_topup
             WHERE NOT quantity_available_flag
               AND movement_quantity IS NOT NULL)
          + (SELECT count(*) FROM seq6_amdd_component
             WHERE NOT quantity_available_flag
               AND component_quantity IS NOT NULL)
          + (SELECT count(*) FROM seq6_campaign_opening
             WHERE NOT quantity_available_flag
               AND opening_quantity IS NOT NULL)
          + (SELECT count(*) FROM seq6_inventory_interval
             WHERE NOT quantity_available_flag
               AND signed_residual IS NOT NULL)
        )::numeric

    UNION ALL

    SELECT
        'damage_excluded_from_opening_formula',
        0,
        count(*)::numeric
    FROM seq6_campaign_opening
    WHERE quantity_available_flag
      AND damage_component_key IS NOT NULL
      AND opening_quantity IS DISTINCT FROM stocktake_quantity + receipt_quantity

    UNION ALL

    SELECT
        'unresolved_amdd_primaquine_usable_openings',
        0,
        count(*)::numeric
    FROM seq6_campaign_opening
    WHERE comparison_unit = 'primaquine_unresolved'
      AND quantity_available_flag
)
SELECT
    check_name,
    expected_value,
    actual_value,
    CASE WHEN actual_value = expected_value THEN 'pass' ELSE 'fail' END
        AS check_status
FROM checks
ORDER BY check_name;

\echo 'SYNTHETIC_ADDITIVE_AND_COLLISION_CHECKS'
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
SELECT
    100::numeric AS basis_quantity,
    included_quantity,
    80::numeric AS closing_quantity,
    100 + included_quantity - 80 AS signed_residual,
    included_count,
    excluded_count,
    CASE
        WHEN included_quantity = 12
         AND included_count = 2
         AND excluded_count = 1
         AND 100 + included_quantity - 80 = 32
            THEN 'pass'
        ELSE 'fail'
    END AS synthetic_check_status
FROM checked;

ROLLBACK;
