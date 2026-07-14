-- RTN-008 read-only evidence for signed routine residuals and gaps between
-- nonconsecutive accepted monthly observations.
--
-- Exact routine scope:
--   stocktake activity/template c1bnCUk9Ywi / eKCIxhng48k
--   receipt activity/template   OKP7MWeEEZe / z0xxGWenaov
--
-- This profile reconstructs evidence from source-grain submissions under
-- ADR-003 through ADR-007. Existing routine materializations and AMDD outputs
-- are comparison/context evidence only. Airbyte and transformed-event times
-- are never used as domain chronology. All objects are TEMP and rolled back.

\pset null 'NULL'
\pset pager off
\timing on

BEGIN;

\echo 'RTN008-01 source scope, watermarks, and legacy comparison'
WITH source_scope AS (
    SELECT *
    FROM (VALUES
        ('receipt', 'OKP7MWeEEZe', 'z0xxGWenaov'),
        ('stocktake', 'c1bnCUk9Ywi', 'eKCIxhng48k')
    ) p(domain_role, activity_uid, template_uid)
)
SELECT
    p.domain_role,
    count(*) FILTER (
        WHERE NOT COALESCE(ds.deleted, false) AND ds.deleted_at IS NULL
    ) AS active_submissions,
    max(ds.created_date) FILTER (
        WHERE NOT COALESCE(ds.deleted, false) AND ds.deleted_at IS NULL
    ) AS latest_server_created_at,
    max(ds.last_modified_date) FILTER (
        WHERE NOT COALESCE(ds.deleted, false) AND ds.deleted_at IS NULL
    ) AS latest_server_modified_at
FROM source_scope p
JOIN public.data_submission ds
  ON ds.activity_uid = p.activity_uid
 AND ds.template_uid = p.template_uid
GROUP BY p.domain_role
ORDER BY p.domain_role;

SELECT
    count(*) AS legacy_inference_rows,
    count(*) FILTER (WHERE negative_inference_flag)
        AS legacy_negative_inference_rows,
    min(inventory_period_inference_build_timestamp) AS legacy_built_at,
    max(inventory_period_inference_build_timestamp) AS legacy_built_at_max
FROM supply_work.supply_routine_inventory_period_inference;

-- Root stocktake evidence at HF/month grain. The selected DateOnly is a month
-- key and created_date is server submission time under ADR-005.
CREATE TEMP TABLE rtn008_stocktake_root ON COMMIT DROP AS
WITH selected_date AS (
    SELECT
        tc.submission_uid,
        max(left(tc.value_text, 10)::date) FILTER (
            WHERE left(tc.value_text, 10) ~ '^\d{4}-\d{2}-\d{2}$'
        ) AS selected_period_date
    FROM public.tall_canonical tc
    JOIN public.canonical_element ce
      ON ce.id = tc.canonical_element_id
     AND ce.template_uid = tc.template_uid
     AND ce.safe_name = 'dateonly'
    WHERE tc.activity_uid = 'c1bnCUk9Ywi'
      AND tc.template_uid = 'eKCIxhng48k'
    GROUP BY tc.submission_uid
), target AS (
    SELECT DISTINCT ON (assignment_uid)
        assignment_uid,
        target_entity_key,
        COALESCE(target_entity_code, target_org_unit_code) AS target_hf_code,
        COALESCE(target_entity_name, target_org_unit_name) AS target_hf_name,
        target_org_unit_uid
    FROM ref_core.target_list
    WHERE source_authority_key = 'supply_hf_stocktake_reporting_scope'
    ORDER BY assignment_uid, target_list_key
)
SELECT
    ds.uid AS submission_uid,
    ds.assignment_uid,
    ds.created_by,
    ds.created_date,
    ds.last_modified_date,
    t.target_entity_key AS target_hf_key,
    t.target_hf_code,
    t.target_hf_name,
    t.target_org_unit_uid,
    date_trunc('month', sd.selected_period_date)::date AS business_month,
    CASE
        WHEN sd.selected_period_date IS NULL THEN 'missing_selected_month'
        WHEN date_trunc('month', sd.selected_period_date)::date >=
             date_trunc('month', CURRENT_DATE)::date
            THEN 'future_or_in_progress_period'
        WHEN ds.created_date <
             date_trunc('month', sd.selected_period_date)::timestamp
            THEN 'created_before_selected_month'
        WHEN ds.created_date <
             date_trunc('month', sd.selected_period_date)::timestamp
                + interval '1 month - 1 day'
            THEN 'created_before_final_day'
        WHEN ds.created_date <
             date_trunc('month', sd.selected_period_date)::timestamp
                + interval '1 month'
            THEN 'created_on_final_day_warning'
        ELSE 'created_after_period_end'
    END AS timing_status
FROM public.data_submission ds
LEFT JOIN selected_date sd ON sd.submission_uid = ds.uid
LEFT JOIN target t ON t.assignment_uid = ds.assignment_uid
WHERE ds.activity_uid = 'c1bnCUk9Ywi'
  AND ds.template_uid = 'eKCIxhng48k'
  AND NOT COALESCE(ds.deleted, false)
  AND ds.deleted_at IS NULL;

-- One candidate per submission/HF/product/month. Identical repeated product
-- rows collapse to one defensible observation with warning; different values
-- have no defensible submission quantity under ADR-004.
CREATE TEMP TABLE rtn008_stocktake_candidate ON COMMIT DROP AS
WITH detail AS (
    SELECT
        r.submission_uid,
        r.target_hf_key,
        r.target_hf_code,
        r.target_hf_name,
        r.target_org_unit_uid,
        r.business_month,
        r.created_date,
        r.last_modified_date,
        r.timing_status,
        e.event_id,
        max(COALESCE(ov.code, tc.value_text, tc.value_ref_uid)) FILTER (
            WHERE ce.safe_name = 'wh_category_hf'
        ) AS source_category,
        max(tc.value_number) FILTER (
            WHERE ce.safe_name = 'wh_quantity'
        ) AS quantity_raw
    FROM rtn008_stocktake_root r
    JOIN public.events e
      ON e.submission_uid = r.submission_uid
     AND e.activity_uid = 'c1bnCUk9Ywi'
     AND e.template_uid = 'eKCIxhng48k'
     AND e.parent_event_id IS NOT NULL
     AND e.deleted_at IS NULL
    LEFT JOIN public.tall_canonical tc
      ON tc.submission_uid = r.submission_uid
     AND tc.activity_uid = 'c1bnCUk9Ywi'
     AND tc.template_uid = 'eKCIxhng48k'
     AND tc.instance_key = e.event_id
    LEFT JOIN public.canonical_element ce
      ON ce.id = tc.canonical_element_id
     AND ce.template_uid = tc.template_uid
    LEFT JOIN public.option_value ov
      ON ce.safe_name = 'wh_category_hf'
     AND tc.value_ref_type = 'Option'
     AND ov.uid = tc.value_ref_uid
    GROUP BY
        r.submission_uid,
        r.target_hf_key,
        r.target_hf_code,
        r.target_hf_name,
        r.target_org_unit_uid,
        r.business_month,
        r.created_date,
        r.last_modified_date,
        r.timing_status,
        e.event_id
), mapped AS (
    SELECT
        d.*,
        b.product_key,
        CASE WHEN b.product_key IN ('primaquine_15mg', 'primaquine_7_5mg')
            THEN 'tablet' ELSE b.base_unit_key END AS base_unit_key,
        d.quantity_raw * CASE
            WHEN b.product_key IN ('primaquine_15mg', 'primaquine_7_5mg')
                THEN 1::numeric
            ELSE b.base_unit_multiplier
        END AS base_unit_quantity
    FROM detail d
    LEFT JOIN supply_work.supply_product_unit_bridge b
      ON b.source_system = 'datarun_public'
     AND b.source_category_value = d.source_category
     AND b.source_quantity_context = 'stocktake_balance'
)
SELECT
    target_hf_key,
    min(target_hf_code) AS target_hf_code,
    min(target_hf_name) AS target_hf_name,
    min(target_org_unit_uid) AS target_org_unit_uid,
    product_key,
    min(base_unit_key) AS base_unit_key,
    business_month,
    submission_uid,
    min(created_date) AS created_date,
    max(last_modified_date) AS last_modified_date,
    min(timing_status) AS timing_status,
    count(*) AS product_detail_rows,
    count(DISTINCT base_unit_quantity) AS distinct_quantities,
    array_agg(event_id ORDER BY event_id) AS source_event_ids,
    CASE
        WHEN count(DISTINCT base_unit_quantity) = 1
            THEN min(base_unit_quantity)
    END AS defensible_quantity,
    CASE
        WHEN target_hf_key IS NULL THEN 'unresolved_target_hf'
        WHEN product_key IS NULL THEN 'unmapped_product'
        WHEN business_month IS NULL THEN 'missing_selected_month'
        WHEN count(DISTINCT base_unit_quantity) = 0 THEN 'missing_quantity'
        WHEN count(DISTINCT base_unit_quantity) > 1
            THEN 'within_submission_different_quantities'
        WHEN min(base_unit_quantity) < 0 THEN 'negative_stocktake_quantity'
        WHEN min(timing_status) IN (
            'created_on_final_day_warning',
            'created_after_period_end'
        ) THEN 'eligible_candidate'
        ELSE 'timing_excluded_candidate'
    END AS candidate_status
FROM mapped
GROUP BY
    target_hf_key,
    product_key,
    business_month,
    submission_uid;

-- Accepted monthly observations and their warnings. Multiple UIDs with the
-- same value remain eligible with warning; different values are excluded.
CREATE TEMP TABLE rtn008_stocktake_month ON COMMIT DROP AS
WITH grouped AS (
    SELECT
        target_hf_key,
        min(target_hf_code) AS target_hf_code,
        min(target_hf_name) AS target_hf_name,
        min(target_org_unit_uid) AS target_org_unit_uid,
        product_key,
        min(base_unit_key) AS base_unit_key,
        business_month,
        count(*) AS all_candidate_submissions,
        count(*) FILTER (WHERE candidate_status = 'eligible_candidate')
            AS eligible_candidate_submissions,
        count(DISTINCT defensible_quantity) FILTER (
            WHERE candidate_status = 'eligible_candidate'
        ) AS eligible_distinct_quantities,
        min(defensible_quantity) FILTER (
            WHERE candidate_status = 'eligible_candidate'
        ) AS stable_quantity,
        count(*) FILTER (
            WHERE candidate_status = 'eligible_candidate'
              AND timing_status = 'created_on_final_day_warning'
        ) AS final_day_candidate_warnings,
        count(*) FILTER (
            WHERE candidate_status = 'eligible_candidate'
              AND product_detail_rows > 1
        ) AS repeated_identical_line_warnings,
        count(*) FILTER (WHERE candidate_status = 'timing_excluded_candidate')
            AS timing_excluded_candidates,
        count(*) FILTER (
            WHERE candidate_status = 'within_submission_different_quantities'
        ) AS within_submission_ambiguous_candidates,
        array_agg(submission_uid ORDER BY created_date, submission_uid)
            AS all_submission_uids
    FROM rtn008_stocktake_candidate
    WHERE target_hf_key IS NOT NULL
      AND product_key IS NOT NULL
      AND business_month IS NOT NULL
    GROUP BY target_hf_key, product_key, business_month
)
SELECT
    *,
    CASE
        WHEN eligible_candidate_submissions = 0
            THEN 'no_time_and_quantity_eligible_candidate'
        WHEN eligible_distinct_quantities = 1
            THEN 'accepted_stable_monthly_observation'
        ELSE 'competing_different_quantities_excluded'
    END AS monthly_status
FROM grouped;

-- Receipt candidates. Repeated product lines or collision-like UIDs remain
-- preserved but are not eligible for finalized residual arithmetic.
CREATE TEMP TABLE rtn008_receipt_product ON COMMIT DROP AS
WITH receipt_date AS (
    SELECT
        tc.submission_uid,
        max(left(tc.value_text, 10)::date) FILTER (
            WHERE left(tc.value_text, 10) ~ '^\d{4}-\d{2}-\d{2}$'
        ) AS movement_effective_date
    FROM public.tall_canonical tc
    JOIN public.canonical_element ce
      ON ce.id = tc.canonical_element_id
     AND ce.template_uid = tc.template_uid
     AND ce.safe_name = 'dateonly'
    WHERE tc.activity_uid = 'OKP7MWeEEZe'
      AND tc.template_uid = 'z0xxGWenaov'
    GROUP BY tc.submission_uid
), target AS (
    SELECT DISTINCT ON (assignment_uid)
        assignment_uid,
        target_entity_key
    FROM ref_core.target_list
    WHERE source_authority_key = 'supply_routine_receipt_scope'
    ORDER BY assignment_uid, target_list_key
), detail AS (
    SELECT
        ds.uid AS submission_uid,
        t.target_entity_key AS target_hf_key,
        ds.created_date,
        rd.movement_effective_date,
        e.event_id,
        max(COALESCE(ov.code, tc.value_text, tc.value_ref_uid)) FILTER (
            WHERE ce.safe_name = 'wh_category'
        ) AS source_category,
        max(tc.value_number) FILTER (
            WHERE ce.safe_name = 'wh_quantity'
        ) AS quantity_raw
    FROM public.data_submission ds
    LEFT JOIN receipt_date rd ON rd.submission_uid = ds.uid
    LEFT JOIN target t ON t.assignment_uid = ds.assignment_uid
    JOIN public.events e
      ON e.submission_uid = ds.uid
     AND e.activity_uid = 'OKP7MWeEEZe'
     AND e.template_uid = 'z0xxGWenaov'
     AND e.parent_event_id IS NOT NULL
     AND e.deleted_at IS NULL
    LEFT JOIN public.tall_canonical tc
      ON tc.submission_uid = ds.uid
     AND tc.activity_uid = 'OKP7MWeEEZe'
     AND tc.template_uid = 'z0xxGWenaov'
     AND tc.instance_key = e.event_id
    LEFT JOIN public.canonical_element ce
      ON ce.id = tc.canonical_element_id
     AND ce.template_uid = tc.template_uid
    LEFT JOIN public.option_value ov
      ON ce.safe_name = 'wh_category'
     AND tc.value_ref_type = 'Option'
     AND ov.uid = tc.value_ref_uid
    WHERE ds.activity_uid = 'OKP7MWeEEZe'
      AND ds.template_uid = 'z0xxGWenaov'
      AND NOT COALESCE(ds.deleted, false)
      AND ds.deleted_at IS NULL
    GROUP BY
        ds.uid,
        t.target_entity_key,
        ds.created_date,
        rd.movement_effective_date,
        e.event_id
), mapped AS (
    SELECT
        d.*,
        b.product_key,
        CASE WHEN b.product_key IN ('primaquine_15mg', 'primaquine_7_5mg')
            THEN 'tablet' ELSE b.base_unit_key END AS base_unit_key,
        d.quantity_raw * CASE
            WHEN b.product_key IN ('primaquine_15mg', 'primaquine_7_5mg')
                THEN 10::numeric
            ELSE b.base_unit_multiplier
        END AS base_unit_quantity
    FROM detail d
    LEFT JOIN supply_work.supply_product_unit_bridge b
      ON b.source_system = 'datarun_public'
     AND b.source_category_value = d.source_category
     AND b.source_quantity_context = 'movement_quantity'
), product_submission AS (
    SELECT
        submission_uid,
        min(target_hf_key) AS target_hf_key,
        min(created_date) AS created_date,
        min(movement_effective_date) AS movement_effective_date,
        product_key,
        min(base_unit_key) AS base_unit_key,
        count(*) AS product_detail_rows,
        count(DISTINCT base_unit_quantity) AS distinct_quantities,
        sum(base_unit_quantity) AS recorded_line_total,
        array_agg(event_id ORDER BY event_id) AS source_event_ids
    FROM mapped
    GROUP BY submission_uid, product_key
), fingerprint AS (
    SELECT
        submission_uid,
        min(target_hf_key) AS target_hf_key,
        min(movement_effective_date) AS movement_effective_date,
        string_agg(
            COALESCE(product_key, 'UNMAPPED') || ':' ||
            COALESCE(recorded_line_total::text, 'NULL'),
            '|' ORDER BY COALESCE(product_key, 'UNMAPPED')
        ) AS payload_fingerprint
    FROM product_submission
    GROUP BY submission_uid
), collision AS (
    SELECT
        target_hf_key,
        movement_effective_date,
        payload_fingerprint,
        count(*) AS collision_submissions
    FROM fingerprint
    WHERE target_hf_key IS NOT NULL
      AND movement_effective_date IS NOT NULL
    GROUP BY target_hf_key, movement_effective_date, payload_fingerprint
)
SELECT
    p.*,
    COALESCE(c.collision_submissions, 1) AS collision_submissions,
    CASE
        WHEN p.target_hf_key IS NULL THEN 'unresolved_target_hf'
        WHEN p.movement_effective_date IS NULL THEN 'missing_movement_date'
        WHEN p.product_key IS NULL THEN 'unmapped_product'
        WHEN p.product_detail_rows > 1 THEN 'repeated_lines_review_required'
        WHEN COALESCE(c.collision_submissions, 1) > 1
            THEN 'collision_review_required'
        WHEN p.recorded_line_total IS NULL THEN 'missing_quantity'
        WHEN p.recorded_line_total < 0 THEN 'negative_receipt_review_required'
        WHEN p.recorded_line_total = 0 THEN 'eligible_zero_effect_topup'
        ELSE 'eligible_positive_topup'
    END AS receipt_status
FROM product_submission p
LEFT JOIN fingerprint f USING (submission_uid)
LEFT JOIN collision c
  ON c.target_hf_key = f.target_hf_key
 AND c.movement_effective_date = f.movement_effective_date
 AND c.payload_fingerprint = f.payload_fingerprint;

-- Pair adjacent accepted observations. Consecutive pairs support the bounded
-- residual; nonconsecutive pairs support gap evidence only.
CREATE TEMP TABLE rtn008_adjacent_observation_pair ON COMMIT DROP AS
WITH accepted AS (
    SELECT *
    FROM rtn008_stocktake_month
    WHERE monthly_status = 'accepted_stable_monthly_observation'
), sequenced AS (
    SELECT
        a.*,
        lag(business_month) OVER (
            PARTITION BY target_hf_key, product_key ORDER BY business_month
        ) AS previous_business_month,
        lag(stable_quantity) OVER (
            PARTITION BY target_hf_key, product_key ORDER BY business_month
        ) AS previous_quantity,
        lag(all_submission_uids) OVER (
            PARTITION BY target_hf_key, product_key ORDER BY business_month
        ) AS previous_submission_uids,
        lag(final_day_candidate_warnings) OVER (
            PARTITION BY target_hf_key, product_key ORDER BY business_month
        ) AS previous_final_day_warnings,
        lag(eligible_candidate_submissions) OVER (
            PARTITION BY target_hf_key, product_key ORDER BY business_month
        ) AS previous_candidate_submissions
    FROM accepted a
)
SELECT
    *,
    (
        extract(year FROM age(business_month, previous_business_month)) * 12 +
        extract(month FROM age(business_month, previous_business_month))
    )::integer AS observation_month_distance
FROM sequenced
WHERE previous_business_month IS NOT NULL;

CREATE TEMP TABLE rtn008_consecutive_window ON COMMIT DROP AS
SELECT
    p.target_hf_key,
    p.target_hf_code,
    p.target_hf_name,
    p.target_org_unit_uid,
    p.product_key,
    p.base_unit_key,
    p.previous_business_month,
    p.business_month,
    p.previous_quantity,
    p.stable_quantity AS current_quantity,
    p.previous_submission_uids,
    p.all_submission_uids AS current_submission_uids,
    p.previous_candidate_submissions,
    p.eligible_candidate_submissions AS current_candidate_submissions,
    p.previous_final_day_warnings,
    p.final_day_candidate_warnings AS current_final_day_warnings,
    count(r.submission_uid) FILTER (
        WHERE r.receipt_status IN (
            'eligible_positive_topup', 'eligible_zero_effect_topup'
        )
    ) AS eligible_receipt_submission_products,
    count(DISTINCT r.submission_uid) FILTER (
        WHERE r.receipt_status = 'eligible_positive_topup'
    ) AS positive_receipt_submissions,
    count(*) FILTER (
        WHERE r.receipt_status = 'eligible_zero_effect_topup'
    ) AS zero_effect_receipt_rows,
    count(*) FILTER (
        WHERE r.receipt_status LIKE '%review_required'
    ) AS review_required_receipt_rows,
    COALESCE(sum(r.recorded_line_total) FILTER (
        WHERE r.receipt_status IN (
            'eligible_positive_topup', 'eligible_zero_effect_topup'
        )
    ), 0) AS eligible_recorded_topup_quantity,
    COALESCE(
        array_agg(r.submission_uid ORDER BY r.movement_effective_date,
            r.submission_uid) FILTER (WHERE r.submission_uid IS NOT NULL),
        ARRAY[]::text[]
    ) AS all_interval_receipt_submission_uids
FROM rtn008_adjacent_observation_pair p
LEFT JOIN rtn008_receipt_product r
  ON r.target_hf_key = p.target_hf_key
 AND r.product_key = p.product_key
 AND r.movement_effective_date >
     (p.previous_business_month + interval '1 month - 1 day')::date
 AND r.movement_effective_date <=
     (p.business_month + interval '1 month - 1 day')::date
WHERE p.observation_month_distance = 1
GROUP BY
    p.target_hf_key,
    p.target_hf_code,
    p.target_hf_name,
    p.target_org_unit_uid,
    p.product_key,
    p.base_unit_key,
    p.previous_business_month,
    p.business_month,
    p.previous_quantity,
    p.stable_quantity,
    p.previous_submission_uids,
    p.all_submission_uids,
    p.previous_candidate_submissions,
    p.eligible_candidate_submissions,
    p.previous_final_day_warnings,
    p.final_day_candidate_warnings;

ALTER TABLE rtn008_consecutive_window
    ADD COLUMN signed_routine_residual numeric,
    ADD COLUMN negative_magnitude numeric;

UPDATE rtn008_consecutive_window
SET
    signed_routine_residual =
        previous_quantity + eligible_recorded_topup_quantity - current_quantity,
    negative_magnitude = greatest(
        current_quantity - previous_quantity - eligible_recorded_topup_quantity,
        0
    );

\echo 'RTN008-02 accepted observations and adjacent-pair shape'
SELECT
    monthly_status,
    count(*) AS hf_product_months,
    count(*) FILTER (WHERE final_day_candidate_warnings > 0)
        AS with_final_day_warning,
    count(*) FILTER (WHERE eligible_candidate_submissions > 1)
        AS with_multiple_same_or_different_candidates,
    count(*) FILTER (WHERE repeated_identical_line_warnings > 0)
        AS with_repeated_identical_line_warning
FROM rtn008_stocktake_month
GROUP BY monthly_status
ORDER BY monthly_status;

SELECT
    observation_month_distance,
    count(*) AS adjacent_accepted_observation_pairs
FROM rtn008_adjacent_observation_pair
GROUP BY observation_month_distance
ORDER BY observation_month_distance;

\echo 'RTN008-03 signed consecutive residual overview'
SELECT
    count(*) AS consecutive_windows,
    count(*) FILTER (WHERE signed_routine_residual < 0) AS negative_windows,
    count(*) FILTER (WHERE signed_routine_residual = 0) AS zero_windows,
    count(*) FILTER (WHERE signed_routine_residual > 0) AS positive_windows,
    count(*) FILTER (
        WHERE signed_routine_residual < 0
          AND positive_receipt_submissions = 0
    ) AS negative_without_positive_routine_topup,
    count(*) FILTER (
        WHERE signed_routine_residual < 0
          AND positive_receipt_submissions > 0
    ) AS negative_despite_positive_routine_topup,
    count(*) FILTER (
        WHERE signed_routine_residual < 0
          AND review_required_receipt_rows > 0
    ) AS negative_with_excluded_review_receipt,
    count(*) FILTER (
        WHERE signed_routine_residual < 0
          AND (previous_final_day_warnings > 0 OR current_final_day_warnings > 0)
    ) AS negative_with_endpoint_final_day_warning,
    count(*) FILTER (
        WHERE signed_routine_residual < 0
          AND (previous_candidate_submissions > 1 OR current_candidate_submissions > 1)
    ) AS negative_with_endpoint_same_value_competition_warning
FROM rtn008_consecutive_window;

SELECT
    business_month,
    product_key,
    base_unit_key,
    count(*) FILTER (WHERE signed_routine_residual < 0) AS negative_windows,
    count(*) FILTER (
        WHERE signed_routine_residual < 0 AND previous_quantity = 0
    ) AS negative_from_zero_previous_balance,
    min(negative_magnitude) FILTER (WHERE signed_routine_residual < 0)
        AS min_negative_magnitude,
    percentile_cont(0.50) WITHIN GROUP (ORDER BY negative_magnitude)
        FILTER (WHERE signed_routine_residual < 0) AS median_negative_magnitude,
    percentile_cont(0.95) WITHIN GROUP (ORDER BY negative_magnitude)
        FILTER (WHERE signed_routine_residual < 0) AS p95_negative_magnitude,
    max(negative_magnitude) FILTER (WHERE signed_routine_residual < 0)
        AS max_negative_magnitude,
    sum(negative_magnitude) FILTER (WHERE signed_routine_residual < 0)
        AS negative_magnitude_same_product_unit
FROM rtn008_consecutive_window
GROUP BY business_month, product_key, base_unit_key
HAVING count(*) FILTER (WHERE signed_routine_residual < 0) > 0
ORDER BY business_month, product_key;

\echo 'RTN008-04 negative magnitude and evidence bands'
SELECT
    product_key,
    base_unit_key,
    CASE
        WHEN negative_magnitude <= 10 THEN '01_1_to_10'
        WHEN negative_magnitude <= 50 THEN '02_11_to_50'
        WHEN negative_magnitude <= 100 THEN '03_51_to_100'
        WHEN negative_magnitude <= 500 THEN '04_101_to_500'
        ELSE '05_over_500'
    END AS magnitude_band,
    count(*) AS negative_windows,
    count(DISTINCT target_hf_key) AS target_hfs,
    sum(negative_magnitude) AS negative_magnitude_same_product_unit
FROM rtn008_consecutive_window
WHERE signed_routine_residual < 0
GROUP BY product_key, base_unit_key, magnitude_band
ORDER BY product_key, magnitude_band;

SELECT
    CASE
        WHEN positive_receipt_submissions > 0
            THEN 'eligible_positive_routine_topup_insufficient'
        WHEN review_required_receipt_rows > 0
            THEN 'no_eligible_topup_review_receipt_preserved'
        ELSE 'no_recorded_eligible_routine_topup'
    END AS routine_receipt_context,
    CASE
        WHEN previous_quantity = 0 THEN 'previous_balance_zero'
        WHEN previous_quantity > 0 THEN 'previous_balance_positive'
        ELSE 'previous_balance_other'
    END AS previous_balance_context,
    count(*) AS negative_windows,
    count(DISTINCT target_hf_key) AS target_hfs
FROM rtn008_consecutive_window
WHERE signed_routine_residual < 0
GROUP BY routine_receipt_context, previous_balance_context
ORDER BY routine_receipt_context, previous_balance_context;

\echo 'RTN008-05 largest signed-negative rows with complete source trace'
SELECT
    target_hf_key,
    target_hf_code,
    target_hf_name,
    product_key,
    base_unit_key,
    previous_business_month,
    business_month,
    previous_quantity,
    eligible_recorded_topup_quantity,
    current_quantity,
    signed_routine_residual,
    negative_magnitude,
    previous_submission_uids,
    current_submission_uids,
    all_interval_receipt_submission_uids,
    previous_final_day_warnings,
    current_final_day_warnings,
    review_required_receipt_rows
FROM rtn008_consecutive_window
WHERE signed_routine_residual < 0
ORDER BY negative_magnitude DESC, business_month, target_hf_key, product_key
LIMIT 50;

\echo 'RTN008-05A January AMDD receipt is boundary context, not interval attribution'
WITH amdd_target_receipt AS (
    SELECT
        effect_holder_uid,
        product_key,
        CASE
            WHEN left(source_business_date_text, 10) ~ '^\d{4}-\d{2}-\d{2}$'
                THEN left(source_business_date_text, 10)::date
        END AS movement_effective_date
    FROM supply_work.supply_amdd_inventory_accountability_handoff
    WHERE inventory_row_type = 'target_holder_receipt_movement'
      AND inventory_effect_ready_flag
      AND movement_base_unit_quantity IS NOT NULL
      AND product_key NOT IN ('primaquine_15mg', 'primaquine_7_5mg')
    GROUP BY
        effect_holder_uid,
        product_key,
        CASE
            WHEN left(source_business_date_text, 10) ~ '^\d{4}-\d{2}-\d{2}$'
                THEN left(source_business_date_text, 10)::date
        END
), contextualized AS (
    SELECT
        w.*,
        CASE
            WHEN w.target_org_unit_uid IS NULL
                THEN 'routine_holder_not_bridgeable_to_campaign_holder'
            WHEN EXISTS (
                SELECT 1
                FROM amdd_target_receipt a
                WHERE a.effect_holder_uid = w.target_org_unit_uid
                  AND a.product_key = w.product_key
                  AND a.movement_effective_date >
                      (w.previous_business_month + interval '1 month - 1 day')::date
                  AND a.movement_effective_date <=
                      (w.business_month + interval '1 month - 1 day')::date
            ) THEN 'amdd_receipt_inside_interval_requires_separate_review'
            WHEN EXISTS (
                SELECT 1
                FROM amdd_target_receipt a
                WHERE a.effect_holder_uid = w.target_org_unit_uid
                  AND a.product_key = w.product_key
                  AND a.movement_effective_date <=
                      (w.previous_business_month + interval '1 month - 1 day')::date
            ) THEN 'prior_amdd_receipt_boundary_context_only'
            ELSE 'no_ready_amdd_receipt_same_holder_product'
        END AS amdd_context_status
    FROM rtn008_consecutive_window w
    WHERE w.signed_routine_residual < 0
)
SELECT
    business_month,
    amdd_context_status,
    count(*) AS negative_windows,
    count(DISTINCT target_hf_key) AS target_hfs,
    count(DISTINCT product_key) AS products
FROM contextualized
GROUP BY business_month, amdd_context_status
ORDER BY business_month, amdd_context_status;

-- Expand each nonconsecutive adjacent accepted-observation interval into its
-- intervening months. These months are evidence gaps, never zeroes.
CREATE TEMP TABLE rtn008_gap_month ON COMMIT DROP AS
SELECT
    p.target_hf_key,
    p.target_hf_code,
    p.target_hf_name,
    p.target_org_unit_uid,
    p.product_key,
    p.base_unit_key,
    p.previous_business_month,
    p.business_month AS current_business_month,
    p.previous_quantity,
    p.stable_quantity AS current_quantity,
    p.observation_month_distance - 1 AS gap_month_count,
    gs::date AS gap_business_month
FROM rtn008_adjacent_observation_pair p
CROSS JOIN LATERAL generate_series(
    p.previous_business_month + interval '1 month',
    p.business_month - interval '1 month',
    interval '1 month'
) gs
WHERE p.observation_month_distance > 1
  AND p.previous_business_month >= DATE '2026-01-01'
  AND p.business_month < date_trunc('month', CURRENT_DATE)::date;

CREATE TEMP TABLE rtn008_gap_month_classified ON COMMIT DROP AS
WITH root_count AS (
    SELECT
        target_hf_key,
        business_month,
        count(*) AS root_submissions
    FROM rtn008_stocktake_root
    WHERE target_hf_key IS NOT NULL
      AND business_month IS NOT NULL
    GROUP BY target_hf_key, business_month
), candidate_count AS (
    SELECT
        target_hf_key,
        product_key,
        business_month,
        count(*) AS product_candidate_submissions,
        count(*) FILTER (WHERE candidate_status = 'eligible_candidate')
            AS eligible_candidate_submissions,
        count(DISTINCT defensible_quantity) FILTER (
            WHERE candidate_status = 'eligible_candidate'
        ) AS eligible_distinct_quantities,
        count(*) FILTER (
            WHERE candidate_status = 'timing_excluded_candidate'
        ) AS timing_excluded_candidates,
        count(*) FILTER (
            WHERE candidate_status = 'within_submission_different_quantities'
        ) AS within_submission_ambiguous_candidates,
        array_agg(submission_uid ORDER BY created_date, submission_uid)
            AS product_submission_uids
    FROM rtn008_stocktake_candidate
    WHERE target_hf_key IS NOT NULL
      AND product_key IS NOT NULL
      AND business_month IS NOT NULL
    GROUP BY target_hf_key, product_key, business_month
)
SELECT
    g.*,
    COALESCE(r.root_submissions, 0) AS root_submissions,
    COALESCE(c.product_candidate_submissions, 0)
        AS product_candidate_submissions,
    COALESCE(c.eligible_candidate_submissions, 0)
        AS eligible_candidate_submissions,
    COALESCE(c.eligible_distinct_quantities, 0)
        AS eligible_distinct_quantities,
    COALESCE(c.timing_excluded_candidates, 0)
        AS timing_excluded_candidates,
    COALESCE(c.within_submission_ambiguous_candidates, 0)
        AS within_submission_ambiguous_candidates,
    COALESCE(c.product_submission_uids, ARRAY[]::text[])
        AS product_submission_uids,
    CASE
        WHEN COALESCE(r.root_submissions, 0) = 0
            THEN 'no_hf_submission_as_of'
        WHEN COALESCE(c.product_candidate_submissions, 0) = 0
            THEN 'hf_submission_received_product_not_observed'
        WHEN COALESCE(c.eligible_candidate_submissions, 0) = 0
             AND COALESCE(c.within_submission_ambiguous_candidates, 0) > 0
            THEN 'product_evidence_within_submission_ambiguous'
        WHEN COALESCE(c.eligible_candidate_submissions, 0) = 0
            THEN 'product_evidence_timing_ineligible_only'
        WHEN COALESCE(c.eligible_distinct_quantities, 0) > 1
            THEN 'product_evidence_competing_different_quantities'
        ELSE 'unexpected_accepted_observation_between_endpoints'
    END AS gap_evidence_status
FROM rtn008_gap_month g
LEFT JOIN root_count r
  ON r.target_hf_key = g.target_hf_key
 AND r.business_month = g.gap_business_month
LEFT JOIN candidate_count c
  ON c.target_hf_key = g.target_hf_key
 AND c.product_key = g.product_key
 AND c.business_month = g.gap_business_month;

\echo 'RTN008-06 nonconsecutive interval and gap-month shape'
SELECT
    CASE
        WHEN previous_business_month >= DATE '2026-01-01'
         AND business_month < date_trunc('month', CURRENT_DATE)::date
            THEN 'declared_2026_baseline_elapsed'
        ELSE 'outside_declared_2026_baseline'
    END AS interval_scope,
    observation_month_distance,
    observation_month_distance - 1 AS gap_month_count,
    count(*) AS nonconsecutive_intervals,
    count(DISTINCT target_hf_key) AS target_hfs,
    count(DISTINCT product_key) AS products
FROM rtn008_adjacent_observation_pair
WHERE observation_month_distance > 1
GROUP BY interval_scope, observation_month_distance
ORDER BY interval_scope, observation_month_distance;

SELECT
    gap_business_month,
    gap_evidence_status,
    count(*) AS hf_product_gap_months,
    count(DISTINCT target_hf_key) AS target_hfs,
    count(DISTINCT product_key) AS products
FROM rtn008_gap_month_classified
GROUP BY gap_business_month, gap_evidence_status
ORDER BY gap_business_month, gap_evidence_status;

SELECT
    product_key,
    gap_evidence_status,
    count(*) AS hf_product_gap_months,
    count(DISTINCT target_hf_key) AS target_hfs
FROM rtn008_gap_month_classified
GROUP BY product_key, gap_evidence_status
ORDER BY product_key, gap_evidence_status;

\echo 'RTN008-07 nonconsecutive interval comparison is descriptive, not monthly inference'
WITH interval_receipt AS (
    SELECT
        p.target_hf_key,
        p.product_key,
        p.previous_business_month,
        p.business_month,
        count(r.submission_uid) FILTER (
            WHERE r.receipt_status IN (
                'eligible_positive_topup', 'eligible_zero_effect_topup'
            )
        ) AS eligible_receipt_rows,
        count(r.submission_uid) FILTER (
            WHERE r.receipt_status LIKE '%review_required'
        ) AS review_required_receipt_rows,
        COALESCE(sum(r.recorded_line_total) FILTER (
            WHERE r.receipt_status IN (
                'eligible_positive_topup', 'eligible_zero_effect_topup'
            )
        ), 0) AS eligible_recorded_topup_quantity
    FROM rtn008_adjacent_observation_pair p
    LEFT JOIN rtn008_receipt_product r
      ON r.target_hf_key = p.target_hf_key
     AND r.product_key = p.product_key
     AND r.movement_effective_date >
         (p.previous_business_month + interval '1 month - 1 day')::date
     AND r.movement_effective_date <=
         (p.business_month + interval '1 month - 1 day')::date
    WHERE p.observation_month_distance > 1
      AND p.previous_business_month >= DATE '2026-01-01'
      AND p.business_month < date_trunc('month', CURRENT_DATE)::date
    GROUP BY
        p.target_hf_key,
        p.product_key,
        p.previous_business_month,
        p.business_month
)
SELECT
    p.observation_month_distance - 1 AS gap_month_count,
    p.product_key,
    p.base_unit_key,
    count(*) AS nonconsecutive_intervals,
    count(*) FILTER (WHERE i.eligible_receipt_rows > 0)
        AS intervals_with_eligible_routine_topup,
    count(*) FILTER (WHERE i.review_required_receipt_rows > 0)
        AS intervals_with_review_receipt,
    count(*) FILTER (
        WHERE p.previous_quantity + i.eligible_recorded_topup_quantity
              < p.stable_quantity
    ) AS negative_multi_period_comparisons,
    count(*) FILTER (
        WHERE p.previous_quantity + i.eligible_recorded_topup_quantity
              = p.stable_quantity
    ) AS zero_multi_period_comparisons,
    count(*) FILTER (
        WHERE p.previous_quantity + i.eligible_recorded_topup_quantity
              > p.stable_quantity
    ) AS positive_multi_period_comparisons
FROM rtn008_adjacent_observation_pair p
JOIN interval_receipt i
  ON i.target_hf_key = p.target_hf_key
 AND i.product_key = p.product_key
 AND i.previous_business_month = p.previous_business_month
 AND i.business_month = p.business_month
WHERE p.observation_month_distance > 1
  AND p.previous_business_month >= DATE '2026-01-01'
  AND p.business_month < date_trunc('month', CURRENT_DATE)::date
GROUP BY
    p.observation_month_distance - 1,
    p.product_key,
    p.base_unit_key
ORDER BY gap_month_count, product_key;

\echo 'RTN008-08 gap traces for operational investigation'
SELECT
    target_hf_key,
    target_hf_code,
    target_hf_name,
    product_key,
    previous_business_month,
    gap_business_month,
    current_business_month,
    gap_month_count,
    gap_evidence_status,
    root_submissions,
    product_candidate_submissions,
    eligible_candidate_submissions,
    timing_excluded_candidates,
    within_submission_ambiguous_candidates,
    product_submission_uids
FROM rtn008_gap_month_classified
ORDER BY
    gap_month_count DESC,
    previous_business_month,
    target_hf_key,
    product_key,
    gap_business_month
LIMIT 100;

ROLLBACK;
