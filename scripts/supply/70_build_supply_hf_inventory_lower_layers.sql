\set ON_ERROR_STOP on
\pset pager off

-- Build the accepted bounded HF inventory lower layers.
--
-- Main surfaces:
-- - routine stock observations;
-- - exceptional routine top-up movements;
-- - AMDD target-HF visit components;
-- - campaign-derived official routine openings;
-- - supported HF positions; and
-- - bounded HF inventory intervals.
--
-- These are not a complete ledger, store closeout, reporting-completeness,
-- correction, stockout, replenishment, or BI surfaces.

BEGIN;

CREATE SCHEMA IF NOT EXISTS supply_work;

DROP TABLE IF EXISTS supply_work.supply_hf_inventory_interval;
DROP TABLE IF EXISTS supply_work.supply_hf_inventory_position;
DROP TABLE IF EXISTS supply_work.supply_hf_inventory_campaign_opening;
DROP TABLE IF EXISTS supply_work.supply_hf_inventory_amdd_component;
DROP TABLE IF EXISTS supply_work.supply_hf_inventory_routine_topup;
DROP TABLE IF EXISTS supply_work.supply_hf_inventory_routine_observation;
DROP TABLE IF EXISTS supply_work.supply_hf_inventory_build_metadata;

CREATE TABLE supply_work.supply_hf_inventory_build_metadata AS
WITH standing AS (
    SELECT
        max(submission_created_date) AS routine_max_submission_created_date,
        max(submission_last_modified_date)
            AS routine_max_submission_last_modified_date,
        count(*) AS routine_observed_detail_rows
    FROM supply_work.supply_routine_stock_movement_observed_detail
), amdd_standing AS (
    SELECT
        max(submission_created_date) AS amdd_max_submission_created_date,
        max(submission_last_modified_date)
            AS amdd_max_submission_last_modified_date,
        count(*) AS amdd_observed_detail_rows
    FROM supply_work.supply_amdd_campaign_observed_detail
), reference_standing AS (
    SELECT
        max(last_modified_date) AS org_unit_reference_last_modified_date,
        count(*) AS org_unit_reference_rows
    FROM public.org_unit
), adapter_standing AS (
    SELECT
        (
            SELECT max(projection_build_timestamp)
            FROM supply_work.supply_routine_stock_product_quantity_projection
        ) AS routine_adapter_build_timestamp,
        (
            SELECT max(inventory_accountability_handoff_build_timestamp)
            FROM supply_work.supply_amdd_inventory_accountability_handoff
        ) AS amdd_adapter_build_timestamp
)
SELECT
    md5(concat_ws(
        '|',
        'supply_hf_inventory_v1',
        s.routine_max_submission_created_date::text,
        s.routine_max_submission_last_modified_date::text,
        s.routine_observed_detail_rows::text,
        a.amdd_max_submission_created_date::text,
        a.amdd_max_submission_last_modified_date::text,
        a.amdd_observed_detail_rows::text,
        r.org_unit_reference_last_modified_date::text,
        r.org_unit_reference_rows::text,
        d.routine_adapter_build_timestamp::text,
        d.amdd_adapter_build_timestamp::text
    )) AS source_standing_key,
    s.routine_max_submission_created_date,
    s.routine_max_submission_last_modified_date,
    s.routine_observed_detail_rows,
    a.amdd_max_submission_created_date,
    a.amdd_max_submission_last_modified_date,
    a.amdd_observed_detail_rows,
    r.org_unit_reference_last_modified_date,
    r.org_unit_reference_rows,
    d.routine_adapter_build_timestamp,
    d.amdd_adapter_build_timestamp,
    'hf_inventory_routine_observation_v1'::text
        AS routine_observation_rule_version,
    'hf_inventory_routine_topup_v1'::text
        AS routine_topup_rule_version,
    'hf_inventory_amdd_component_v1'::text
        AS amdd_component_rule_version,
    'hf_inventory_campaign_opening_v1'::text
        AS campaign_opening_rule_version,
    'hf_inventory_position_v1'::text AS position_rule_version,
    'hf_inventory_interval_v1'::text AS interval_rule_version,
    now() AS build_timestamp
FROM standing s
CROSS JOIN amdd_standing a
CROSS JOIN reference_standing r
CROSS JOIN adapter_standing d;

CREATE UNIQUE INDEX supply_hf_inventory_build_metadata_key_idx
    ON supply_work.supply_hf_inventory_build_metadata (source_standing_key);

COMMENT ON TABLE supply_work.supply_hf_inventory_build_metadata IS
    'Build/source/reference standing for the bounded HF inventory lower layers. Airbyte and transformed-event timestamps have no domain role.';

CREATE TABLE supply_work.supply_hf_inventory_routine_observation AS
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
        q.assignment_uid,
        q.team_uid,
        o.activity_uid,
        o.template_uid,
        o.template_code,
        q.quantity_raw AS comparison_quantity,
        o.submission_created_date,
        o.submission_last_modified_date,
        CASE
            WHEN q.business_month >= date_trunc('month', CURRENT_DATE)::date
                THEN false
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
        array_agg(event_id::text ORDER BY event_id::text COLLATE "C") AS event_ids,
        array_agg(
            DISTINCT (activity_uid::text COLLATE "C")
            ORDER BY (activity_uid::text COLLATE "C")
        )
            AS activity_uids,
        array_agg(
            DISTINCT (template_uid::text COLLATE "C")
            ORDER BY (template_uid::text COLLATE "C")
        )
            AS template_uids,
        array_agg(
            DISTINCT (template_code::text COLLATE "C")
            ORDER BY (template_code::text COLLATE "C")
        )
            AS template_codes,
        array_agg(
            DISTINCT (assignment_uid::text COLLATE "C")
            ORDER BY (assignment_uid::text COLLATE "C")
        )
            AS assignment_uids,
        array_agg(
            DISTINCT (team_uid::text COLLATE "C")
            ORDER BY (team_uid::text COLLATE "C")
        )
            AS team_uids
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
        array_agg(
            submission_uid::text ORDER BY submission_uid::text COLLATE "C"
        )
            AS source_submission_uids,
        string_to_array(string_agg(
            array_to_string(event_ids, ','), ','
            ORDER BY submission_uid::text COLLATE "C"
        ), ',') AS source_event_ids,
        string_to_array(string_agg(
            array_to_string(activity_uids, ','), ','
            ORDER BY submission_uid::text COLLATE "C"
        ), ',') AS source_activity_uids,
        string_to_array(string_agg(
            array_to_string(template_uids, ','), ','
            ORDER BY submission_uid::text COLLATE "C"
        ), ',') AS source_template_uids,
        string_to_array(string_agg(
            array_to_string(template_codes, ','), ','
            ORDER BY submission_uid::text COLLATE "C"
        ), ',') AS source_template_codes,
        string_to_array(string_agg(
            array_to_string(assignment_uids, ','), ','
            ORDER BY submission_uid::text COLLATE "C"
        ), ',') AS source_assignment_uids,
        string_to_array(string_agg(
            array_to_string(team_uids, ','), ','
            ORDER BY submission_uid::text COLLATE "C"
        ), ',') AS source_team_uids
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
        m.routine_observation_rule_version,
        s.hf_uid,
        s.product_key,
        s.comparison_unit,
        s.business_month::text
    )) AS observation_key,
    'routine'::text AS source_context,
    s.target_hf_code,
    s.target_hf_name,
    s.hf_uid,
    s.product_key,
    s.comparison_unit,
    s.business_month,
    s.effective_date,
    s.evidence_status IN ('usable', 'usable_with_warning')
        AS quantity_available_flag,
    CASE
        WHEN s.evidence_status IN ('usable', 'usable_with_warning')
            THEN s.stable_quantity
    END AS position_quantity,
    s.evidence_status,
    array_remove(ARRAY[
        CASE WHEN s.differing_repeat_submission_count > 0
            THEN 'differing_repeat_values' END,
        CASE WHEN s.eligible_distinct_quantity_count > 1
            THEN 'competing_different_quantities' END,
        CASE WHEN s.eligible_candidate_count > 1
            THEN 'competing_same_quantity' END,
        CASE WHEN s.repeated_submission_count > 0
            THEN 'identical_repeat_values' END,
        CASE WHEN s.close_day_warning THEN 'submitted_on_month_close' END,
        CASE WHEN s.timing_excluded_submission_count > 0
            THEN 'timing_excluded_candidates_preserved' END,
        CASE WHEN s.eligible_candidate_count = 0
            THEN 'no_finalized_eligible_candidate' END
    ], NULL) AS reason_codes,
    s.submission_count,
    s.source_detail_row_count,
    s.timing_excluded_submission_count,
    s.repeated_submission_count,
    s.differing_repeat_submission_count,
    s.eligible_candidate_count,
    s.eligible_distinct_quantity_count,
    s.first_submission_created_date,
    s.last_submission_created_date,
    s.max_submission_last_modified_date,
    s.source_submission_uids,
    s.source_event_ids,
    s.source_activity_uids,
    s.source_template_uids,
    s.source_template_codes,
    s.source_assignment_uids,
    s.source_team_uids,
    m.routine_observation_rule_version AS rule_version,
    m.source_standing_key,
    m.routine_max_submission_created_date,
    m.routine_max_submission_last_modified_date,
    m.org_unit_reference_last_modified_date,
    m.build_timestamp
FROM statused s
CROSS JOIN supply_work.supply_hf_inventory_build_metadata m;

CREATE UNIQUE INDEX supply_hf_inventory_routine_observation_key_idx
    ON supply_work.supply_hf_inventory_routine_observation (observation_key);
CREATE UNIQUE INDEX supply_hf_inventory_routine_observation_grain_idx
    ON supply_work.supply_hf_inventory_routine_observation (
        hf_uid, product_key, comparison_unit, business_month, rule_version
    );
CREATE INDEX supply_hf_inventory_routine_observation_lookup_idx
    ON supply_work.supply_hf_inventory_routine_observation (
        hf_uid, product_key, comparison_unit, effective_date
    );
CREATE INDEX supply_hf_inventory_routine_observation_status_idx
    ON supply_work.supply_hf_inventory_routine_observation (
        evidence_status, business_month
    );

COMMENT ON TABLE supply_work.supply_hf_inventory_routine_observation IS
    'Accepted bounded routine HF stock-observation candidates and monthly closings. Review/excluded evidence remains traceable with no accepted quantity.';

CREATE TABLE supply_work.supply_hf_inventory_routine_topup AS
WITH detail AS (
    SELECT
        q.target_hf_code,
        q.target_hf_name,
        q.stock_org_unit_uid AS hf_uid,
        q.source_mu_org_unit_uid AS source_holder_uid,
        q.source_mu_org_unit_code AS source_holder_code,
        q.source_mu_org_unit_name AS source_holder_name,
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
        q.assignment_uid,
        q.team_uid,
        o.activity_uid,
        o.template_uid,
        o.template_code,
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
        min(source_holder_uid) AS source_holder_uid,
        min(source_holder_code) AS source_holder_code,
        min(source_holder_name) AS source_holder_name,
        product_key,
        comparison_unit,
        effective_date,
        submission_uid,
        count(*) AS line_count,
        sum(comparison_quantity) AS recorded_line_total,
        min(submission_created_date) AS submission_created_date,
        max(submission_last_modified_date) AS submission_last_modified_date,
        array_agg(
            event_id::text ORDER BY event_id::text COLLATE "C"
        ) AS source_event_ids,
        array_agg(
            DISTINCT (activity_uid::text COLLATE "C")
            ORDER BY (activity_uid::text COLLATE "C")
        )
            AS source_activity_uids,
        array_agg(
            DISTINCT (template_uid::text COLLATE "C")
            ORDER BY (template_uid::text COLLATE "C")
        )
            AS source_template_uids,
        array_agg(
            DISTINCT (template_code::text COLLATE "C")
            ORDER BY (template_code::text COLLATE "C")
        )
            AS source_template_codes,
        array_agg(
            DISTINCT (assignment_uid::text COLLATE "C")
            ORDER BY (assignment_uid::text COLLATE "C")
        )
            AS source_assignment_uids,
        array_agg(
            DISTINCT (team_uid::text COLLATE "C")
            ORDER BY (team_uid::text COLLATE "C")
        )
            AS source_team_uids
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
        m.routine_topup_rule_version,
        s.submission_uid,
        s.hf_uid,
        s.product_key,
        s.comparison_unit,
        s.effective_date::text
    )) AS topup_key,
    'routine'::text AS source_context,
    'routine_hf_topup'::text AS movement_lane,
    'mu_warehouse_org_unit'::text AS source_holder_type,
    s.source_holder_uid,
    s.source_holder_code,
    s.source_holder_name,
    'target_hf_org_unit'::text AS destination_holder_type,
    s.hf_uid AS destination_holder_uid,
    s.target_hf_code,
    s.target_hf_name,
    s.hf_uid,
    s.product_key,
    s.comparison_unit,
    s.effective_date,
    s.line_count = 1 AND s.same_payload_uid_count = 1
        AS quantity_available_flag,
    CASE
        WHEN s.line_count = 1 AND s.same_payload_uid_count = 1
            THEN s.recorded_line_total
    END AS movement_quantity,
    CASE
        WHEN s.line_count > 1 OR s.same_payload_uid_count > 1
            THEN 'review_required'
        WHEN s.recorded_line_total = 0 THEN 'usable_with_warning'
        ELSE 'usable'
    END AS evidence_status,
    array_remove(ARRAY[
        CASE WHEN s.line_count > 1 THEN 'repeated_product_line' END,
        CASE WHEN s.same_payload_uid_count > 1
            THEN 'collision_like_uid' END,
        CASE WHEN s.recorded_line_total = 0
            THEN 'recorded_zero_effect' END
    ], NULL) AS reason_codes,
    s.submission_uid AS source_submission_uid,
    s.source_event_ids,
    s.source_activity_uids,
    s.source_template_uids,
    s.source_template_codes,
    s.source_assignment_uids,
    s.source_team_uids,
    s.line_count AS source_detail_row_count,
    s.line_count,
    s.same_payload_uid_count,
    s.submission_created_date,
    s.submission_last_modified_date,
    m.routine_topup_rule_version AS rule_version,
    m.source_standing_key,
    m.routine_max_submission_created_date,
    m.routine_max_submission_last_modified_date,
    m.org_unit_reference_last_modified_date,
    m.build_timestamp
FROM collision_marked s
CROSS JOIN supply_work.supply_hf_inventory_build_metadata m;

CREATE UNIQUE INDEX supply_hf_inventory_routine_topup_key_idx
    ON supply_work.supply_hf_inventory_routine_topup (topup_key);
CREATE UNIQUE INDEX supply_hf_inventory_routine_topup_grain_idx
    ON supply_work.supply_hf_inventory_routine_topup (
        source_submission_uid, hf_uid, product_key, comparison_unit,
        effective_date, rule_version
    );
CREATE INDEX supply_hf_inventory_routine_topup_interval_idx
    ON supply_work.supply_hf_inventory_routine_topup (
        hf_uid, product_key, comparison_unit, effective_date
    );
CREATE INDEX supply_hf_inventory_routine_topup_status_idx
    ON supply_work.supply_hf_inventory_routine_topup (evidence_status);

COMMENT ON TABLE supply_work.supply_hf_inventory_routine_topup IS
    'Exceptional recorded routine MU-to-HF top-up movements. No completeness denominator; repeated/collision-like rows remain review-only.';

CREATE TABLE supply_work.supply_hf_inventory_amdd_component AS
WITH raw AS (
    SELECT
        h.activity_uid,
        coalesce(h.snapshot_holder_uid, h.effect_holder_uid) AS hf_uid,
        ou.code AS target_hf_code,
        ou.name AS target_hf_name,
        h.inventory_row_type,
        h.submission_uid,
        h.event_id,
        h.submitting_team_uid,
        h.source_category_value,
        h.product_key,
        CASE
            WHEN h.source_business_date_text ~ '^\d{4}-\d{2}-\d{2}$'
                THEN h.source_business_date_text::date
        END AS effective_date,
        h.quantity_raw,
        h.submission_created_date,
        h.submission_last_modified_date,
        h.uom_quality_status,
        h.source_surface,
        h.source_row_key,
        CASE
            WHEN h.source_category_value IN
                    ('MRDT25', 'DRDT10', 'MRDT', 'DRDT')
                THEN 'cassette'
            WHEN h.source_category_value IN
                    ('ACT20', 'ACT40', 'ACT60', 'ACT80')
                THEN 'treatment_course'
            WHEN h.source_category_value = 'ARTINJ' THEN 'ampoule'
            WHEN h.source_category_value LIKE 'PMQ%'
                THEN 'primaquine_unresolved'
        END AS comparison_unit,
        CASE
            WHEN h.source_category_value = 'MRDT25' THEN h.quantity_raw * 25
            WHEN h.source_category_value = 'DRDT10' THEN h.quantity_raw * 10
            WHEN h.source_category_value IN
                    ('MRDT', 'DRDT', 'ACT20', 'ACT40', 'ACT60',
                     'ACT80', 'ARTINJ')
                THEN h.quantity_raw
        END AS comparison_quantity,
        h.source_category_value IN
                ('MRDT25', 'DRDT10', 'MRDT', 'DRDT', 'ACT20',
                 'ACT40', 'ACT60', 'ACT80', 'ARTINJ')
          AND NOT (
              h.inventory_row_type = 'target_holder_stocktake_snapshot'
              AND h.uom_quality_status = 'ok'
          ) AS unit_ready
    FROM supply_work.supply_amdd_inventory_accountability_handoff h
    LEFT JOIN public.org_unit ou
        ON ou.uid = coalesce(h.snapshot_holder_uid, h.effect_holder_uid)
    WHERE h.source_row_grain = 'detail'
      AND h.inventory_row_type IN (
          'target_holder_stocktake_snapshot',
          'target_holder_receipt_movement',
          'target_holder_damaged_expired_removal'
      )
      AND coalesce(h.snapshot_holder_uid, h.effect_holder_uid) IS NOT NULL
), submission_component AS (
    SELECT
        activity_uid,
        hf_uid,
        min(target_hf_code) AS target_hf_code,
        min(target_hf_name) AS target_hf_name,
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
        array_agg(
            event_id::text ORDER BY event_id::text COLLATE "C"
        ) AS source_event_ids,
        array_agg(
            DISTINCT (submitting_team_uid::text COLLATE "C")
            ORDER BY (submitting_team_uid::text COLLATE "C")
        )
            AS submitting_team_uids,
        array_agg(
            DISTINCT (source_surface::text COLLATE "C")
            ORDER BY (source_surface::text COLLATE "C")
        )
            AS source_surfaces,
        array_agg(
            DISTINCT (source_row_key::text COLLATE "C")
            ORDER BY (source_row_key::text COLLATE "C")
        )
            AS source_row_keys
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
        min(target_hf_code) AS target_hf_code,
        min(target_hf_name) AS target_hf_name,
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
        array_agg(
            submission_uid::text ORDER BY submission_uid::text COLLATE "C"
        )
            AS source_submission_uids,
        string_to_array(string_agg(
            array_to_string(source_event_ids, ','), ','
            ORDER BY submission_uid::text COLLATE "C"
        ), ',') AS source_event_ids,
        string_to_array(string_agg(
            array_to_string(submitting_team_uids, ','), ','
            ORDER BY submission_uid::text COLLATE "C"
        ), ',') AS submitting_team_uids,
        string_to_array(string_agg(
            array_to_string(source_surfaces, ','), ','
            ORDER BY submission_uid::text COLLATE "C"
        ), ',') AS source_surfaces,
        string_to_array(string_agg(
            array_to_string(source_row_keys, ','), ','
            ORDER BY submission_uid::text COLLATE "C"
        ), ',') AS source_row_keys,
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
        min(target_hf_code) AS target_hf_code,
        min(target_hf_name) AS target_hf_name,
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
        array_agg(
            submission_uid::text ORDER BY submission_uid::text COLLATE "C"
        )
            AS source_submission_uids,
        string_to_array(string_agg(
            array_to_string(source_event_ids, ','), ','
            ORDER BY submission_uid::text COLLATE "C"
        ), ',') AS source_event_ids,
        string_to_array(string_agg(
            array_to_string(submitting_team_uids, ','), ','
            ORDER BY submission_uid::text COLLATE "C"
        ), ',') AS submitting_team_uids,
        string_to_array(string_agg(
            array_to_string(source_surfaces, ','), ','
            ORDER BY submission_uid::text COLLATE "C"
        ), ',') AS source_surfaces,
        string_to_array(string_agg(
            array_to_string(source_row_keys, ','), ','
            ORDER BY submission_uid::text COLLATE "C"
        ), ',') AS source_row_keys,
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
), combined AS (
    SELECT
        activity_uid,
        hf_uid,
        target_hf_code,
        target_hf_name,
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
        source_submission_uids,
        source_event_ids,
        submitting_team_uids,
        source_surfaces,
        source_row_keys,
        max_submission_last_modified_date
    FROM stocktake_statused

    UNION ALL

    SELECT
        activity_uid,
        hf_uid,
        target_hf_code,
        target_hf_name,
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
        source_submission_uids,
        source_event_ids,
        submitting_team_uids,
        source_surfaces,
        source_row_keys,
        max_submission_last_modified_date
    FROM movement_statused
)
SELECT
    md5(concat_ws(
        '|',
        m.amdd_component_rule_version,
        c.activity_uid,
        c.hf_uid,
        c.product_key,
        c.comparison_unit,
        c.effective_date::text,
        c.component_type
    )) AS component_key,
    'amdd'::text AS source_context,
    c.activity_uid,
    c.hf_uid,
    c.target_hf_code,
    c.target_hf_name,
    c.product_key,
    c.comparison_unit,
    c.effective_date,
    c.component_type,
    c.quantity_available_flag,
    c.component_quantity,
    c.evidence_status,
    c.reason_codes,
    c.submission_count,
    c.source_detail_row_count,
    c.repeated_submission_count,
    c.unit_unresolved_submission_count,
    c.source_submission_uids,
    c.source_event_ids,
    c.submitting_team_uids,
    c.source_surfaces,
    c.source_row_keys,
    c.max_submission_last_modified_date,
    m.amdd_component_rule_version AS rule_version,
    m.source_standing_key,
    m.amdd_max_submission_created_date,
    m.amdd_max_submission_last_modified_date,
    m.org_unit_reference_last_modified_date,
    m.build_timestamp
FROM combined c
CROSS JOIN supply_work.supply_hf_inventory_build_metadata m;

CREATE UNIQUE INDEX supply_hf_inventory_amdd_component_key_idx
    ON supply_work.supply_hf_inventory_amdd_component (component_key);
CREATE UNIQUE INDEX supply_hf_inventory_amdd_component_grain_idx
    ON supply_work.supply_hf_inventory_amdd_component (
        activity_uid, hf_uid, product_key, comparison_unit,
        effective_date, component_type, rule_version
    );
CREATE INDEX supply_hf_inventory_amdd_component_opening_idx
    ON supply_work.supply_hf_inventory_amdd_component (
        activity_uid, hf_uid, product_key, comparison_unit,
        effective_date, component_type
    );
CREATE INDEX supply_hf_inventory_amdd_component_status_idx
    ON supply_work.supply_hf_inventory_amdd_component (
        component_type, evidence_status
    );

COMMENT ON TABLE supply_work.supply_hf_inventory_amdd_component IS
    'AMDD target-HF visit stocktake, campaign receipt, and damage components under accepted source-labelled UOM and competition rules. Components remain separate facts.';

CREATE TABLE supply_work.supply_hf_inventory_campaign_opening AS
WITH opening_key AS (
    SELECT activity_uid, hf_uid, product_key, comparison_unit, effective_date
    FROM supply_work.supply_hf_inventory_amdd_component
    WHERE component_type = 'stocktake'
    UNION
    SELECT activity_uid, hf_uid, product_key, comparison_unit, effective_date
    FROM supply_work.supply_hf_inventory_amdd_component
    WHERE component_type = 'campaign_receipt'
)
SELECT
    md5(concat_ws(
        '|',
        m.campaign_opening_rule_version,
        k.activity_uid,
        k.hf_uid,
        k.product_key,
        k.comparison_unit,
        k.effective_date::text
    )) AS opening_key,
    k.activity_uid,
    k.hf_uid,
    coalesce(s.target_hf_code, r.target_hf_code) AS target_hf_code,
    coalesce(s.target_hf_name, r.target_hf_name) AS target_hf_name,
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
        CASE WHEN r.component_key IS NULL
            THEN 'missing_campaign_receipt' END,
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
    m.campaign_opening_rule_version AS rule_version,
    m.source_standing_key,
    m.amdd_max_submission_created_date,
    m.amdd_max_submission_last_modified_date,
    m.org_unit_reference_last_modified_date,
    m.build_timestamp
FROM opening_key k
CROSS JOIN supply_work.supply_hf_inventory_build_metadata m
LEFT JOIN supply_work.supply_hf_inventory_amdd_component s
    ON s.activity_uid = k.activity_uid
   AND s.hf_uid = k.hf_uid
   AND s.product_key = k.product_key
   AND s.comparison_unit = k.comparison_unit
   AND s.effective_date = k.effective_date
   AND s.component_type = 'stocktake'
LEFT JOIN supply_work.supply_hf_inventory_amdd_component r
    ON r.activity_uid = k.activity_uid
   AND r.hf_uid = k.hf_uid
   AND r.product_key = k.product_key
   AND r.comparison_unit = k.comparison_unit
   AND r.effective_date = k.effective_date
   AND r.component_type = 'campaign_receipt'
LEFT JOIN supply_work.supply_hf_inventory_amdd_component d
    ON d.activity_uid = k.activity_uid
   AND d.hf_uid = k.hf_uid
   AND d.product_key = k.product_key
   AND d.comparison_unit = k.comparison_unit
   AND d.effective_date = k.effective_date
   AND d.component_type = 'damage_removal';

CREATE UNIQUE INDEX supply_hf_inventory_campaign_opening_key_idx
    ON supply_work.supply_hf_inventory_campaign_opening (opening_key);
CREATE UNIQUE INDEX supply_hf_inventory_campaign_opening_grain_idx
    ON supply_work.supply_hf_inventory_campaign_opening (
        activity_uid, hf_uid, product_key, comparison_unit,
        effective_date, rule_version
    );
CREATE INDEX supply_hf_inventory_campaign_opening_position_idx
    ON supply_work.supply_hf_inventory_campaign_opening (
        hf_uid, product_key, comparison_unit, effective_date
    );
CREATE INDEX supply_hf_inventory_campaign_opening_status_idx
    ON supply_work.supply_hf_inventory_campaign_opening (evidence_status);

COMMENT ON TABLE supply_work.supply_hf_inventory_campaign_opening IS
    'Official routine opening stock derived from visit-aligned usable AMDD remaining-consumable stocktake plus campaign receipt. Damage remains a linked separate component.';

CREATE TABLE supply_work.supply_hf_inventory_position AS
WITH candidate AS (
    SELECT
        o.observation_key AS source_position_key,
        'routine_month_closing'::text AS position_method,
        'routine'::text AS source_context,
        NULL::text AS activity_uid,
        o.target_hf_code,
        o.target_hf_name,
        o.hf_uid,
        o.product_key,
        o.comparison_unit,
        o.effective_date,
        o.business_month,
        o.position_quantity,
        o.evidence_status
    FROM supply_work.supply_hf_inventory_routine_observation o
    WHERE o.quantity_available_flag

    UNION ALL

    SELECT
        o.opening_key,
        'campaign_opening',
        'amdd',
        o.activity_uid,
        o.target_hf_code,
        o.target_hf_name,
        o.hf_uid,
        o.product_key,
        o.comparison_unit,
        o.effective_date,
        NULL::date,
        o.opening_quantity,
        o.evidence_status
    FROM supply_work.supply_hf_inventory_campaign_opening o
    WHERE o.quantity_available_flag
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
        min(source_context) AS source_context,
        min(activity_uid) AS activity_uid,
        min(target_hf_code) AS target_hf_code,
        min(target_hf_name) AS target_hf_name,
        min(business_month) AS business_month,
        min(position_quantity) AS stable_quantity,
        bool_or(evidence_status = 'usable_with_warning') AS warning_flag
    FROM candidate
    GROUP BY hf_uid, product_key, comparison_unit, effective_date
), statused AS (
    SELECT
        *,
        candidate_count = 1 AS quantity_available_flag,
        CASE
            WHEN candidate_count > 1 THEN 'review_required'
            WHEN warning_flag THEN 'usable_with_warning'
            ELSE 'usable'
        END AS evidence_status
    FROM position_date
), ranked AS (
    SELECT
        s.*,
        s.quantity_available_flag
          AND s.effective_date = max(s.effective_date) FILTER (
              WHERE s.quantity_available_flag
                AND s.position_method = 'routine_month_closing'
          ) OVER (
              PARTITION BY s.hf_uid, s.product_key, s.comparison_unit
          )
          AND s.position_method = 'routine_month_closing'
            AS latest_reported_routine_flag,
        s.quantity_available_flag
          AND s.effective_date = max(s.effective_date) FILTER (
              WHERE s.quantity_available_flag
          ) OVER (
              PARTITION BY s.hf_uid, s.product_key, s.comparison_unit
          ) AS latest_supported_flag
    FROM statused s
)
SELECT
    md5(concat_ws(
        '|',
        m.position_rule_version,
        r.hf_uid,
        r.product_key,
        r.comparison_unit,
        r.effective_date::text
    )) AS position_key,
    r.source_position_key,
    r.position_method,
    r.source_context,
    r.activity_uid,
    r.target_hf_code,
    r.target_hf_name,
    r.hf_uid,
    r.product_key,
    r.comparison_unit,
    r.effective_date,
    r.business_month,
    r.quantity_available_flag,
    CASE WHEN r.quantity_available_flag THEN r.stable_quantity END
        AS position_quantity,
    r.evidence_status,
    array_remove(ARRAY[
        CASE WHEN r.candidate_count > 1
            THEN 'same_date_position_competition' END
    ], NULL) AS reason_codes,
    r.candidate_count,
    r.distinct_quantity_count,
    r.latest_reported_routine_flag,
    r.latest_supported_flag,
    CASE
        WHEN r.quantity_available_flag
            THEN m.build_timestamp::date - r.effective_date
    END AS position_age_days,
    CASE
        WHEN r.quantity_available_flag THEN (
            extract(year FROM m.build_timestamp)::integer * 12
          + extract(month FROM m.build_timestamp)::integer
          - extract(year FROM r.effective_date)::integer * 12
          - extract(month FROM r.effective_date)::integer
        )
    END AS position_month_age,
    m.position_rule_version AS rule_version,
    m.source_standing_key,
    m.routine_max_submission_created_date,
    m.routine_max_submission_last_modified_date,
    m.amdd_max_submission_created_date,
    m.amdd_max_submission_last_modified_date,
    m.org_unit_reference_last_modified_date,
    m.build_timestamp
FROM ranked r
CROSS JOIN supply_work.supply_hf_inventory_build_metadata m;

CREATE UNIQUE INDEX supply_hf_inventory_position_key_idx
    ON supply_work.supply_hf_inventory_position (position_key);
CREATE UNIQUE INDEX supply_hf_inventory_position_grain_idx
    ON supply_work.supply_hf_inventory_position (
        hf_uid, product_key, comparison_unit, effective_date, rule_version
    );
CREATE INDEX supply_hf_inventory_position_lookup_idx
    ON supply_work.supply_hf_inventory_position (
        hf_uid, product_key, comparison_unit, effective_date DESC
    );
CREATE INDEX supply_hf_inventory_position_latest_idx
    ON supply_work.supply_hf_inventory_position (
        latest_supported_flag, latest_reported_routine_flag
    )
    WHERE quantity_available_flag;
CREATE INDEX supply_hf_inventory_position_status_idx
    ON supply_work.supply_hf_inventory_position (evidence_status);

COMMENT ON TABLE supply_work.supply_hf_inventory_position IS
    'Supported HF stock positions by explicit method. Includes selected-month closings, latest-reported routine flag, latest-supported flag, and same-date competition without an unqualified current-stock claim.';

CREATE TABLE supply_work.supply_hf_inventory_interval AS
WITH base_interval AS (
    SELECT
        current_position.hf_uid,
        current_position.target_hf_code,
        current_position.target_hf_name,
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
        coalesce(topup.total_topup_count, 0) AS total_topup_count,
        coalesce(topup.included_topup_count, 0) AS included_topup_count,
        coalesce(topup.included_topup_quantity, 0)
            AS included_topup_quantity,
        coalesce(topup.review_topup_count, 0) AS review_topup_count,
        coalesce(topup.opening_date_topup_count, 0)
            AS opening_date_topup_count,
        coalesce(topup.included_topup_keys, ARRAY[]::text[])
            AS included_topup_keys,
        coalesce(topup.review_topup_keys, ARRAY[]::text[])
            AS review_topup_keys,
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
        CASE
            WHEN coalesce(topup.review_topup_count, 0) > 0
                THEN 'recorded_topup_review_required'
            WHEN coalesce(topup.included_topup_count, 0) = 0
                THEN 'no_recorded_routine_topup'
            WHEN coalesce(topup.included_topup_quantity, 0) = 0
                THEN 'recorded_zero_effect_only'
            ELSE 'recorded_positive_topup'
        END AS topup_window_status
    FROM supply_work.supply_hf_inventory_position current_position
    LEFT JOIN LATERAL (
        SELECT p.*
        FROM supply_work.supply_hf_inventory_position p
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
            ) AS opening_date_topup_count,
            array_agg(
                t.topup_key
                ORDER BY t.effective_date, t.topup_key COLLATE "C"
            )
                FILTER (
                    WHERE t.quantity_available_flag
                      AND t.effective_date > basis.effective_date
                ) AS included_topup_keys,
            array_agg(
                t.topup_key
                ORDER BY t.effective_date, t.topup_key COLLATE "C"
            )
                FILTER (
                    WHERE NOT t.quantity_available_flag
                      AND t.effective_date > basis.effective_date
                ) AS review_topup_keys
        FROM supply_work.supply_hf_inventory_routine_topup t
        WHERE t.hf_uid = current_position.hf_uid
          AND t.product_key = current_position.product_key
          AND t.comparison_unit = current_position.comparison_unit
          AND t.effective_date >= basis.effective_date
          AND t.effective_date <= current_position.effective_date
    ) topup ON true
    WHERE current_position.position_method = 'routine_month_closing'
      AND current_position.quantity_available_flag
), calculated AS (
    SELECT
        *,
        CASE WHEN signed_residual >= 0 THEN signed_residual END
            AS apparent_consumption_quantity,
        CASE WHEN signed_residual < 0 THEN abs(signed_residual) END
            AS unexplained_increase_quantity
    FROM base_interval
)
SELECT
    md5(concat_ws(
        '|',
        m.interval_rule_version,
        c.closing_position_key,
        coalesce(c.basis_position_key, '<missing>')
    )) AS interval_key,
    c.*,
    m.interval_rule_version AS rule_version,
    m.source_standing_key,
    m.routine_max_submission_created_date,
    m.routine_max_submission_last_modified_date,
    m.amdd_max_submission_created_date,
    m.amdd_max_submission_last_modified_date,
    m.org_unit_reference_last_modified_date,
    m.build_timestamp
FROM calculated c
CROSS JOIN supply_work.supply_hf_inventory_build_metadata m;

CREATE UNIQUE INDEX supply_hf_inventory_interval_key_idx
    ON supply_work.supply_hf_inventory_interval (interval_key);
CREATE UNIQUE INDEX supply_hf_inventory_interval_grain_idx
    ON supply_work.supply_hf_inventory_interval (
        closing_position_key, coalesce(basis_position_key, '<missing>'),
        rule_version
    );
CREATE INDEX supply_hf_inventory_interval_lookup_idx
    ON supply_work.supply_hf_inventory_interval (
        hf_uid, product_key, comparison_unit, closing_effective_date
    );
CREATE INDEX supply_hf_inventory_interval_status_idx
    ON supply_work.supply_hf_inventory_interval (
        evidence_status, topup_window_status
    );

COMMENT ON TABLE supply_work.supply_hf_inventory_interval IS
    'Bounded opening-to-closing or consecutive-closing HF stock-change projection with signed residual, nonnegative apparent consumption, unexplained increase, top-up trace, and explicit gap/review states.';

ANALYZE supply_work.supply_hf_inventory_routine_observation;
ANALYZE supply_work.supply_hf_inventory_routine_topup;
ANALYZE supply_work.supply_hf_inventory_amdd_component;
ANALYZE supply_work.supply_hf_inventory_campaign_opening;
ANALYZE supply_work.supply_hf_inventory_position;
ANALYZE supply_work.supply_hf_inventory_interval;

COMMIT;
