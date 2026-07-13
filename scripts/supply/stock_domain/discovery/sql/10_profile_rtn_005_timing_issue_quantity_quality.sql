-- RTN-005 pre-acceptance audit:
-- - prove routine receipt/stocktake activity-template isolation from AMDD;
-- - profile stocktake timing-issue quantities and behavioral signals;
-- - compare pre-close values with later same-month and prior-month values.
--
-- This profile uses only pg_temp tables declared ON COMMIT DROP, ends with
-- ROLLBACK, and changes no persistent object. Airbyte and transformed-event
-- timestamps are not used as operational chronology.

\pset null 'NULL'
\pset pager off
\timing on

BEGIN;

\echo 'RTN005QA-01 template reuse by activity and exact RTN-005 scope'
WITH relevant_template AS (
    SELECT *
    FROM (VALUES
        ('z0xxGWenaov', 'hf_receipt_902'),
        ('eKCIxhng48k', 'wh_stocktake_hf_901'),
        ('QBVcGxiko2q', 'wh_stocktake_901')
    ) p(template_uid, expected_template_code)
)
SELECT
    ds.activity_uid,
    a.code AS activity_code,
    ds.template_uid,
    dt.code AS template_code,
    count(*) FILTER (
        WHERE NOT COALESCE(ds.deleted, false)
          AND ds.deleted_at IS NULL
    ) AS active_submissions,
    min(ds.created_date) FILTER (
        WHERE NOT COALESCE(ds.deleted, false)
          AND ds.deleted_at IS NULL
    ) AS first_platform_created_at,
    max(ds.created_date) FILTER (
        WHERE NOT COALESCE(ds.deleted, false)
          AND ds.deleted_at IS NULL
    ) AS latest_platform_created_at,
    CASE
        WHEN (ds.activity_uid, ds.template_uid) =
            ('OKP7MWeEEZe', 'z0xxGWenaov')
            THEN 'rtn005_routine_receipt_in_scope'
        WHEN (ds.activity_uid, ds.template_uid) =
            ('c1bnCUk9Ywi', 'eKCIxhng48k')
            THEN 'rtn005_routine_stocktake_in_scope'
        WHEN ds.activity_uid = 'JD0PHjVL1r5'
            THEN 'amdd_campaign_out_of_scope'
        ELSE 'other_context_out_of_scope'
    END AS rtn005_scope_status
FROM public.data_submission ds
JOIN relevant_template p ON p.template_uid = ds.template_uid
LEFT JOIN public.activity a ON a.uid = ds.activity_uid
LEFT JOIN public.data_template dt ON dt.uid = ds.template_uid
GROUP BY
    ds.activity_uid,
    a.code,
    ds.template_uid,
    dt.code
ORDER BY template_code, activity_code;

\echo 'RTN005QA-02 exact-scope leakage invariant'
SELECT
    count(*) FILTER (
        WHERE ds.template_uid = 'z0xxGWenaov'
          AND ds.activity_uid = 'OKP7MWeEEZe'
          AND NOT COALESCE(ds.deleted, false)
          AND ds.deleted_at IS NULL
    ) AS routine_receipts_in_scope,
    count(*) FILTER (
        WHERE ds.template_uid = 'z0xxGWenaov'
          AND ds.activity_uid <> 'OKP7MWeEEZe'
          AND NOT COALESCE(ds.deleted, false)
          AND ds.deleted_at IS NULL
    ) AS same_receipt_template_outside_routine,
    count(*) FILTER (
        WHERE ds.template_uid = 'eKCIxhng48k'
          AND ds.activity_uid = 'c1bnCUk9Ywi'
          AND NOT COALESCE(ds.deleted, false)
          AND ds.deleted_at IS NULL
    ) AS routine_stocktakes_in_scope,
    count(*) FILTER (
        WHERE ds.template_uid = 'eKCIxhng48k'
          AND ds.activity_uid <> 'c1bnCUk9Ywi'
          AND NOT COALESCE(ds.deleted, false)
          AND ds.deleted_at IS NULL
    ) AS same_routine_stocktake_template_outside_activity,
    count(*) FILTER (
        WHERE ds.template_uid = 'QBVcGxiko2q'
          AND ds.activity_uid = 'JD0PHjVL1r5'
          AND NOT COALESCE(ds.deleted, false)
          AND ds.deleted_at IS NULL
    ) AS distinct_amdd_stocktakes_out_of_scope
FROM public.data_submission ds
WHERE ds.template_uid IN ('z0xxGWenaov', 'eKCIxhng48k', 'QBVcGxiko2q');

CREATE TEMP TABLE rtn005qa_submission ON COMMIT DROP AS
WITH date_value AS (
    SELECT
        tc.submission_uid,
        max(left(tc.value_text, 10)::date) FILTER (
            WHERE left(tc.value_text, 10) ~ '^\d{4}-\d{2}-\d{2}$'
        ) AS business_date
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
        target_entity_code,
        target_entity_name,
        target_org_unit_code,
        target_org_unit_name
    FROM ref_core.target_list
    WHERE source_authority_key = 'supply_hf_stocktake_reporting_scope'
    ORDER BY assignment_uid, target_list_key
)
SELECT
    ds.uid AS submission_uid,
    ds.assignment_uid,
    ds.team_uid,
    ds.team_code,
    ds.org_unit_uid,
    ds.org_unit_code,
    ds.org_unit_name,
    ds.created_by,
    ds.created_date,
    ds.last_modified_date,
    ds.start_entry_time,
    ds.finished_entry_time,
    extract(epoch FROM ds.finished_entry_time - ds.start_entry_time)
        AS entry_duration_seconds,
    ds.template_version_no,
    dv.business_date,
    date_trunc('month', dv.business_date)::date AS business_month,
    (date_trunc('month', dv.business_date) + interval '1 month')::timestamp
        AS period_end_exclusive,
    COALESCE(t.target_entity_code, t.target_org_unit_code, ds.org_unit_code,
        ds.org_unit_uid) AS holder_key,
    COALESCE(t.target_entity_name, t.target_org_unit_name, ds.org_unit_name)
        AS holder_name,
    lower(concat_ws(
        ' ',
        ds.team_code,
        ds.org_unit_code,
        ds.org_unit_name,
        t.target_entity_code,
        t.target_entity_name,
        t.target_org_unit_code,
        t.target_org_unit_name
    )) ~ '(test|train|training|demo|dummy|تجرب|اختبار|تدريب)'
        AS test_training_name_signal,
    CASE
        WHEN dv.business_date IS NULL OR ds.created_date IS NULL
            THEN 'missing_period_or_created_time'
        WHEN ds.created_date < date_trunc('month', dv.business_date)::timestamp
            THEN 'before_selected_month'
        WHEN ds.created_date::date < (
            (date_trunc('month', dv.business_date) + interval '1 month')::date - 1
        ) THEN 'during_month_before_final_day'
        WHEN ds.created_date <
            date_trunc('month', dv.business_date) + interval '1 month'
            THEN 'on_final_calendar_day'
        WHEN ds.created_date <
            date_trunc('month', dv.business_date) + interval '1 month 8 days'
            THEN 'after_period_0_to_7_days'
        WHEN ds.created_date <
            date_trunc('month', dv.business_date) + interval '1 month 31 days'
            THEN 'after_period_8_to_30_days'
        WHEN ds.created_date <
            date_trunc('month', dv.business_date) + interval '1 month 61 days'
            THEN 'late_31_to_60_days'
        WHEN ds.created_date <
            date_trunc('month', dv.business_date) + interval '1 month 91 days'
            THEN 'late_61_to_90_days'
        ELSE 'late_over_90_days'
    END AS timing_cohort
FROM public.data_submission ds
JOIN date_value dv ON dv.submission_uid = ds.uid
LEFT JOIN target t ON t.assignment_uid = ds.assignment_uid
WHERE ds.activity_uid = 'c1bnCUk9Ywi'
  AND ds.template_uid = 'eKCIxhng48k'
  AND NOT COALESCE(ds.deleted, false)
  AND ds.deleted_at IS NULL;

CREATE TEMP TABLE rtn005qa_detail ON COMMIT DROP AS
WITH detail_value AS (
    SELECT
        s.submission_uid,
        s.holder_key,
        s.holder_name,
        s.business_month,
        s.created_date,
        s.timing_cohort,
        e.event_id,
        max(COALESCE(ov.code, tc.value_text, tc.value_ref_uid)) FILTER (
            WHERE ce.safe_name = 'wh_category_hf'
        ) AS source_category,
        max(tc.value_number) FILTER (
            WHERE ce.safe_name = 'wh_quantity'
        ) AS quantity_raw
    FROM rtn005qa_submission s
    JOIN public.events e
        ON e.submission_uid = s.submission_uid
       AND e.activity_uid = 'c1bnCUk9Ywi'
       AND e.template_uid = 'eKCIxhng48k'
       AND e.parent_event_id IS NOT NULL
       AND e.deleted_at IS NULL
    LEFT JOIN public.tall_canonical tc
        ON tc.submission_uid = s.submission_uid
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
        s.submission_uid,
        s.holder_key,
        s.holder_name,
        s.business_month,
        s.created_date,
        s.timing_cohort,
        e.event_id
)
SELECT
    d.*,
    b.product_key,
    b.product_family
FROM detail_value d
LEFT JOIN supply_work.supply_product_unit_bridge b
    ON b.source_system = 'datarun_public'
   AND b.source_category_value = d.source_category
   AND b.source_quantity_context = 'stocktake_balance';

CREATE TEMP TABLE rtn005qa_candidate ON COMMIT DROP AS
SELECT
    d.holder_key,
    min(d.holder_name) AS holder_name,
    d.product_key,
    min(d.product_family) AS product_family,
    d.business_month,
    d.submission_uid,
    min(d.created_date) AS created_date,
    min(d.timing_cohort) AS timing_cohort,
    count(*) AS product_detail_rows,
    count(DISTINCT d.quantity_raw) AS distinct_quantities,
    min(d.quantity_raw) AS min_quantity,
    max(d.quantity_raw) AS max_quantity,
    sum(d.quantity_raw) AS unsupported_sum_quantity,
    CASE
        WHEN count(DISTINCT d.quantity_raw) = 1 THEN min(d.quantity_raw)
    END AS defensible_candidate_quantity,
    CASE
        WHEN count(*) = 1 THEN 'one_product_row'
        WHEN count(DISTINCT d.quantity_raw) = 1
            THEN 'identical_repeated_rows'
        ELSE 'ambiguous_different_repeated_rows'
    END AS within_submission_status,
    array_agg(d.event_id ORDER BY d.event_id) AS source_event_ids
FROM rtn005qa_detail d
WHERE d.holder_key IS NOT NULL
  AND d.product_key IS NOT NULL
  AND d.business_month IS NOT NULL
  AND d.quantity_raw IS NOT NULL
GROUP BY
    d.holder_key,
    d.product_key,
    d.business_month,
    d.submission_uid;

CREATE TEMP TABLE rtn005qa_product_baseline ON COMMIT DROP AS
SELECT
    product_key,
    count(*) AS baseline_snapshots,
    percentile_cont(0.01) WITHIN GROUP (
        ORDER BY defensible_candidate_quantity
    ) AS p01_quantity,
    percentile_cont(0.50) WITHIN GROUP (
        ORDER BY defensible_candidate_quantity
    ) AS median_quantity,
    percentile_cont(0.95) WITHIN GROUP (
        ORDER BY defensible_candidate_quantity
    ) AS p95_quantity,
    percentile_cont(0.99) WITHIN GROUP (
        ORDER BY defensible_candidate_quantity
    ) AS p99_quantity,
    max(defensible_candidate_quantity) AS max_quantity
FROM rtn005qa_candidate
WHERE timing_cohort IN (
    'on_final_calendar_day',
    'after_period_0_to_7_days',
    'after_period_8_to_30_days'
)
  AND defensible_candidate_quantity IS NOT NULL
GROUP BY product_key;

CREATE TEMP TABLE rtn005qa_flagged_candidate ON COMMIT DROP AS
SELECT
    c.*,
    b.baseline_snapshots,
    b.median_quantity,
    b.p95_quantity,
    b.p99_quantity,
    c.defensible_candidate_quantity = 0 AS zero_quantity_flag,
    c.defensible_candidate_quantity = 1 AS one_quantity_flag,
    c.defensible_candidate_quantity <= 2 AS very_small_quantity_flag,
    c.defensible_candidate_quantity > greatest(
        COALESCE(b.p99_quantity * 3, 0),
        COALESCE(b.p95_quantity * 5, 0)
    ) AS extreme_high_quantity_flag
FROM rtn005qa_candidate c
LEFT JOIN rtn005qa_product_baseline b USING (product_key);

CREATE TEMP TABLE rtn005qa_submission_shape ON COMMIT DROP AS
SELECT
    s.submission_uid,
    s.holder_key,
    s.holder_name,
    s.created_by,
    s.team_uid,
    s.team_code,
    s.created_date,
    s.business_month,
    s.timing_cohort,
    s.entry_duration_seconds,
    s.test_training_name_signal,
    count(c.product_key) AS product_snapshots,
    count(c.defensible_candidate_quantity) AS defensible_product_snapshots,
    count(DISTINCT c.defensible_candidate_quantity) FILTER (
        WHERE c.defensible_candidate_quantity IS NOT NULL
    ) AS distinct_defensible_quantities,
    bool_and(c.defensible_candidate_quantity = 0) FILTER (
        WHERE c.defensible_candidate_quantity IS NOT NULL
    ) AS all_zero_quantities,
    bool_and(c.defensible_candidate_quantity = 1) FILTER (
        WHERE c.defensible_candidate_quantity IS NOT NULL
    ) AS all_one_quantities,
    bool_and(c.defensible_candidate_quantity IN (0, 1, 5, 10, 20, 50, 100))
        FILTER (WHERE c.defensible_candidate_quantity IS NOT NULL)
        AS all_simple_round_quantities,
    bool_or(c.extreme_high_quantity_flag) AS any_extreme_high_quantity,
    bool_or(c.within_submission_status =
        'ambiguous_different_repeated_rows') AS any_ambiguous_product,
    string_agg(
        c.product_key || ':' || COALESCE(
            c.defensible_candidate_quantity::text,
            'AMBIGUOUS'
        ),
        '|' ORDER BY c.product_key
    ) AS quantity_fingerprint
FROM rtn005qa_submission s
LEFT JOIN rtn005qa_flagged_candidate c
    ON c.submission_uid = s.submission_uid
GROUP BY
    s.submission_uid,
    s.holder_key,
    s.holder_name,
    s.created_by,
    s.team_uid,
    s.team_code,
    s.created_date,
    s.business_month,
    s.timing_cohort,
    s.entry_duration_seconds,
    s.test_training_name_signal;

CREATE TEMP TABLE rtn005qa_fingerprint_cluster ON COMMIT DROP AS
SELECT
    created_by,
    created_date::date AS submission_created_date,
    timing_cohort,
    quantity_fingerprint,
    count(*) AS submissions,
    count(DISTINCT holder_key) AS holders
FROM rtn005qa_submission_shape
WHERE quantity_fingerprint IS NOT NULL
GROUP BY
    created_by,
    created_date::date,
    timing_cohort,
    quantity_fingerprint;

\echo 'RTN005QA-03 timing cohort submission and detail standing'
SELECT
    s.timing_cohort,
    count(DISTINCT s.submission_uid) AS submissions,
    count(DISTINCT s.holder_key) AS holders,
    count(DISTINCT s.created_by) AS creators,
    count(DISTINCT s.team_uid) AS teams,
    count(c.product_key) AS submission_product_snapshots,
    min(s.business_month) AS earliest_business_month,
    max(s.business_month) AS latest_business_month
FROM rtn005qa_submission s
LEFT JOIN rtn005qa_candidate c ON c.submission_uid = s.submission_uid
GROUP BY s.timing_cohort
ORDER BY min(s.created_date - s.period_end_exclusive);

\echo 'RTN005QA-04 product quantity baselines from final-day through 30-day reporting'
SELECT *
FROM rtn005qa_product_baseline
ORDER BY product_key;

\echo 'RTN005QA-05 timing-cohort quantity reasonableness signals'
SELECT
    timing_cohort,
    count(*) AS submission_product_snapshots,
    count(*) FILTER (
        WHERE defensible_candidate_quantity IS NULL
    ) AS ambiguous_quantity_snapshots,
    count(*) FILTER (WHERE zero_quantity_flag) AS zero_quantities,
    count(*) FILTER (WHERE one_quantity_flag) AS one_quantities,
    count(*) FILTER (WHERE very_small_quantity_flag) AS quantities_le_2,
    count(*) FILTER (
        WHERE extreme_high_quantity_flag
    ) AS extreme_high_quantities,
    percentile_cont(0.50) WITHIN GROUP (
        ORDER BY defensible_candidate_quantity
    ) AS median_quantity,
    percentile_cont(0.95) WITHIN GROUP (
        ORDER BY defensible_candidate_quantity
    ) AS p95_quantity,
    max(defensible_candidate_quantity) AS max_quantity,
    sum(defensible_candidate_quantity) AS defensible_quantity_sum
FROM rtn005qa_flagged_candidate
GROUP BY timing_cohort
ORDER BY timing_cohort;

\echo 'RTN005QA-06 timing-cohort quantity profile by product'
SELECT
    timing_cohort,
    product_key,
    count(*) AS snapshots,
    count(*) FILTER (WHERE defensible_candidate_quantity = 0) AS zeros,
    count(*) FILTER (WHERE defensible_candidate_quantity = 1) AS ones,
    count(*) FILTER (WHERE extreme_high_quantity_flag) AS extreme_high,
    percentile_cont(0.50) WITHIN GROUP (
        ORDER BY defensible_candidate_quantity
    ) AS median_quantity,
    percentile_cont(0.95) WITHIN GROUP (
        ORDER BY defensible_candidate_quantity
    ) AS p95_quantity,
    max(defensible_candidate_quantity) AS max_quantity
FROM rtn005qa_flagged_candidate
GROUP BY timing_cohort, product_key
ORDER BY timing_cohort, product_key;

\echo 'RTN005QA-07 submission-shape testing/training review signals'
SELECT
    timing_cohort,
    count(*) AS submissions,
    count(*) FILTER (WHERE test_training_name_signal)
        AS test_training_name_signals,
    count(*) FILTER (WHERE entry_duration_seconds <= 60)
        AS entry_duration_le_60_seconds,
    count(*) FILTER (WHERE entry_duration_seconds <= 120)
        AS entry_duration_le_120_seconds,
    count(*) FILTER (
        WHERE distinct_defensible_quantities = 1
          AND defensible_product_snapshots > 1
    ) AS same_quantity_across_multiple_products,
    count(*) FILTER (WHERE all_zero_quantities) AS all_zero_submissions,
    count(*) FILTER (WHERE all_one_quantities) AS all_one_submissions,
    count(*) FILTER (
        WHERE all_simple_round_quantities
    ) AS all_simple_round_submissions,
    count(*) FILTER (WHERE any_extreme_high_quantity)
        AS submissions_with_extreme_high,
    count(*) FILTER (WHERE any_ambiguous_product)
        AS submissions_with_ambiguous_product
FROM rtn005qa_submission_shape
GROUP BY timing_cohort
ORDER BY timing_cohort;

\echo 'RTN005QA-08 creator, team, and holder concentration by timing cohort'
WITH creator_count AS (
    SELECT timing_cohort, created_by, count(*) AS submissions
    FROM rtn005qa_submission
    GROUP BY timing_cohort, created_by
), team_count AS (
    SELECT timing_cohort, team_uid, count(*) AS submissions
    FROM rtn005qa_submission
    GROUP BY timing_cohort, team_uid
), holder_count AS (
    SELECT timing_cohort, holder_key, count(*) AS submissions
    FROM rtn005qa_submission
    GROUP BY timing_cohort, holder_key
), cohort AS (
    SELECT timing_cohort, count(*) AS submissions
    FROM rtn005qa_submission
    GROUP BY timing_cohort
)
SELECT
    c.timing_cohort,
    c.submissions,
    (SELECT count(*) FROM creator_count x
        WHERE x.timing_cohort = c.timing_cohort) AS creators,
    (SELECT max(submissions) FROM creator_count x
        WHERE x.timing_cohort = c.timing_cohort) AS max_submissions_one_creator,
    round(100.0 * (SELECT max(submissions) FROM creator_count x
        WHERE x.timing_cohort = c.timing_cohort) / c.submissions, 2)
        AS top_creator_pct,
    (SELECT count(*) FROM team_count x
        WHERE x.timing_cohort = c.timing_cohort) AS teams,
    (SELECT max(submissions) FROM team_count x
        WHERE x.timing_cohort = c.timing_cohort) AS max_submissions_one_team,
    (SELECT max(submissions) FROM holder_count x
        WHERE x.timing_cohort = c.timing_cohort) AS max_submissions_one_holder
FROM cohort c
ORDER BY c.timing_cohort;

\echo 'RTN005QA-09 repeated same-day creator/fingerprint clusters'
SELECT
    timing_cohort,
    count(*) FILTER (WHERE submissions >= 5 AND holders >= 5)
        AS clusters_ge_5_holders,
    sum(submissions) FILTER (WHERE submissions >= 5 AND holders >= 5)
        AS submissions_in_clusters_ge_5_holders,
    max(submissions) AS largest_same_fingerprint_cluster,
    max(holders) AS largest_holder_cluster
FROM rtn005qa_fingerprint_cluster
GROUP BY timing_cohort
ORDER BY timing_cohort;

\echo 'RTN005QA-10 pre-close candidate comparison with later same-month submission'
WITH preclose AS (
    SELECT *
    FROM rtn005qa_candidate
    WHERE timing_cohort IN (
        'before_selected_month',
        'during_month_before_final_day',
        'on_final_calendar_day'
    )
      AND defensible_candidate_quantity IS NOT NULL
), later AS (
    SELECT
        p.*,
        l.submission_uid AS later_submission_uid,
        l.created_date AS later_created_date,
        l.defensible_candidate_quantity AS later_quantity,
        row_number() OVER (
            PARTITION BY
                p.holder_key,
                p.product_key,
                p.business_month,
                p.submission_uid
            ORDER BY l.created_date DESC, l.submission_uid DESC
        ) AS later_rank
    FROM preclose p
    LEFT JOIN rtn005qa_candidate l
        ON l.holder_key = p.holder_key
       AND l.product_key = p.product_key
       AND l.business_month = p.business_month
       AND l.submission_uid <> p.submission_uid
       AND l.created_date > p.created_date
       AND l.defensible_candidate_quantity IS NOT NULL
)
SELECT
    timing_cohort,
    count(*) AS preclose_snapshots,
    count(*) FILTER (WHERE later_submission_uid IS NOT NULL)
        AS with_later_same_month_candidate,
    count(*) FILTER (
        WHERE later_submission_uid IS NOT NULL
          AND later_quantity = defensible_candidate_quantity
    ) AS later_same_quantity,
    count(*) FILTER (
        WHERE later_submission_uid IS NOT NULL
          AND later_quantity IS DISTINCT FROM defensible_candidate_quantity
    ) AS later_different_quantity,
    percentile_cont(0.50) WITHIN GROUP (
        ORDER BY later_created_date - created_date
    ) FILTER (WHERE later_submission_uid IS NOT NULL)
        AS median_time_to_later_submission
FROM later
WHERE later_rank = 1 OR later_rank IS NULL
GROUP BY timing_cohort
ORDER BY timing_cohort;

\echo 'RTN005QA-11 pre-close candidate equality with previous-month latest-created value'
WITH ranked_candidate AS (
    SELECT
        c.*,
        row_number() OVER (
            PARTITION BY c.holder_key, c.product_key, c.business_month
            ORDER BY c.created_date DESC, c.submission_uid DESC
        ) AS created_rank
    FROM rtn005qa_candidate c
    WHERE c.defensible_candidate_quantity IS NOT NULL
), preclose AS (
    SELECT *
    FROM ranked_candidate
    WHERE timing_cohort IN (
        'before_selected_month',
        'during_month_before_final_day',
        'on_final_calendar_day'
    )
)
SELECT
    p.timing_cohort,
    count(*) AS preclose_snapshots,
    count(*) FILTER (WHERE prev.submission_uid IS NOT NULL)
        AS with_previous_month_candidate,
    count(*) FILTER (
        WHERE prev.submission_uid IS NOT NULL
          AND prev.defensible_candidate_quantity =
              p.defensible_candidate_quantity
    ) AS equal_to_previous_month_quantity,
    round(
        100.0 * count(*) FILTER (
            WHERE prev.submission_uid IS NOT NULL
              AND prev.defensible_candidate_quantity =
                  p.defensible_candidate_quantity
        ) / NULLIF(count(*) FILTER (
            WHERE prev.submission_uid IS NOT NULL
        ), 0),
        2
    ) AS equal_previous_month_pct
FROM preclose p
LEFT JOIN ranked_candidate prev
    ON prev.holder_key = p.holder_key
   AND prev.product_key = p.product_key
   AND prev.business_month = (p.business_month - interval '1 month')::date
   AND prev.created_rank = 1
GROUP BY p.timing_cohort
ORDER BY p.timing_cohort;

\echo 'RTN005QA-12 future/before-selected-month trace profile'
SELECT
    date_trunc('month', s.created_date)::date AS submission_created_month,
    s.business_month,
    count(DISTINCT s.submission_uid) AS submissions,
    count(DISTINCT s.holder_key) AS holders,
    count(c.product_key) AS product_snapshots,
    count(*) FILTER (WHERE c.defensible_candidate_quantity = 0) AS zeros,
    count(*) FILTER (WHERE c.defensible_candidate_quantity = 1) AS ones,
    max(c.defensible_candidate_quantity) AS max_quantity,
    sum(c.defensible_candidate_quantity) AS quantity_sum
FROM rtn005qa_submission s
LEFT JOIN rtn005qa_candidate c ON c.submission_uid = s.submission_uid
WHERE s.timing_cohort = 'before_selected_month'
GROUP BY date_trunc('month', s.created_date)::date, s.business_month
ORDER BY submission_created_month, s.business_month;

\echo 'RTN005QA-13 transparent multi-signal review candidate counts'
WITH cluster_flag AS (
    SELECT
        created_by,
        submission_created_date,
        timing_cohort,
        quantity_fingerprint,
        submissions >= 5 AND holders >= 5 AS repeated_cluster_flag
    FROM rtn005qa_fingerprint_cluster
), scored AS (
    SELECT
        s.*,
        COALESCE(c.repeated_cluster_flag, false) AS repeated_cluster_flag,
        (CASE WHEN s.test_training_name_signal THEN 2 ELSE 0 END)
        + (CASE WHEN s.all_one_quantities THEN 2 ELSE 0 END)
        + (CASE WHEN s.entry_duration_seconds <= 60 THEN 1 ELSE 0 END)
        + (CASE WHEN COALESCE(c.repeated_cluster_flag, false) THEN 2 ELSE 0 END)
        + (CASE WHEN s.any_extreme_high_quantity THEN 1 ELSE 0 END)
            AS transparent_review_signal_score
    FROM rtn005qa_submission_shape s
    LEFT JOIN cluster_flag c
        ON c.created_by = s.created_by
       AND c.submission_created_date = s.created_date::date
       AND c.timing_cohort = s.timing_cohort
       AND c.quantity_fingerprint = s.quantity_fingerprint
)
SELECT
    timing_cohort,
    count(*) AS submissions,
    count(*) FILTER (WHERE transparent_review_signal_score = 0)
        AS no_testing_training_signal,
    count(*) FILTER (WHERE transparent_review_signal_score BETWEEN 1 AND 2)
        AS one_or_two_signal_points,
    count(*) FILTER (WHERE transparent_review_signal_score >= 3)
        AS multi_signal_review_candidates,
    count(*) FILTER (
        WHERE transparent_review_signal_score >= 3
          AND test_training_name_signal
    ) AS multi_signal_with_test_training_name,
    count(*) FILTER (
        WHERE transparent_review_signal_score >= 3
          AND repeated_cluster_flag
    ) AS multi_signal_with_repeated_cluster
FROM scored
GROUP BY timing_cohort
ORDER BY timing_cohort;

\echo 'RTN005QA-14 all-cohort equality with previous-month latest-created value'
WITH ranked_candidate AS (
    SELECT
        c.*,
        row_number() OVER (
            PARTITION BY c.holder_key, c.product_key, c.business_month
            ORDER BY c.created_date DESC, c.submission_uid DESC
        ) AS created_rank
    FROM rtn005qa_candidate c
    WHERE c.defensible_candidate_quantity IS NOT NULL
)
SELECT
    c.timing_cohort,
    count(*) AS snapshots,
    count(*) FILTER (WHERE prev.submission_uid IS NOT NULL)
        AS with_previous_month_candidate,
    count(*) FILTER (
        WHERE prev.submission_uid IS NOT NULL
          AND prev.defensible_candidate_quantity =
              c.defensible_candidate_quantity
    ) AS equal_to_previous_month_quantity,
    round(
        100.0 * count(*) FILTER (
            WHERE prev.submission_uid IS NOT NULL
              AND prev.defensible_candidate_quantity =
                  c.defensible_candidate_quantity
        ) / NULLIF(count(*) FILTER (
            WHERE prev.submission_uid IS NOT NULL
        ), 0),
        2
    ) AS equal_previous_month_pct
FROM ranked_candidate c
LEFT JOIN ranked_candidate prev
    ON prev.holder_key = c.holder_key
   AND prev.product_key = c.product_key
   AND prev.business_month = (c.business_month - interval '1 month')::date
   AND prev.created_rank = 1
GROUP BY c.timing_cohort
ORDER BY c.timing_cohort;

ROLLBACK;
