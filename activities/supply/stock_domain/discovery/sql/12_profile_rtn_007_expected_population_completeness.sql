-- RTN-007 read-only evidence for routine HF/month expected population,
-- observed reporting participation, report usability states, historical scope
-- effectivity, and unsupported HF/product completeness.
--
-- Exact stocktake scope:
--   activity  c1bnCUk9Ywi / hf_msr
--   template  eKCIxhng48k / wh_stocktake_hf_901
--
-- Existing completeness documents and objects are comparison evidence only.
-- The fresh profile starts from public source and ref_core identity/scope.
-- Airbyte and transformed-event timestamps are not domain chronology.
-- TEMP tables are dropped by ROLLBACK.

\pset null 'NULL'
\pset pager off
\timing on

BEGIN;

CREATE TEMP TABLE rtn007_current_scope ON COMMIT DROP AS
SELECT
    tl.target_list_key,
    tl.assignment_uid,
    tl.team_uid,
    tl.team_code,
    tl.target_org_unit_uid,
    tl.target_org_unit_code,
    tl.target_org_unit_name,
    tl.target_entity_key,
    tl.target_entity_code,
    tl.target_entity_name,
    COALESCE(
        tl.target_entity_key,
        'platform_org_unit:' || tl.target_org_unit_uid
    ) AS target_hf_key,
    COALESCE(tl.target_entity_code, tl.target_org_unit_code)
        AS target_hf_code,
    COALESCE(tl.target_entity_name, tl.target_org_unit_name)
        AS target_hf_name,
    tl.target_bridge_method,
    tl.quality_status,
    tl.quality_reason,
    a.created_date AS assignment_created_date,
    a.last_modified_date AS assignment_last_modified_date,
    a.status AS assignment_status_current,
    a.start_day,
    t.created_date AS team_created_date,
    t.last_modified_date AS team_last_modified_date
FROM ref_core.target_list tl
LEFT JOIN public.assignment a ON a.uid = tl.assignment_uid
LEFT JOIN public.team t ON t.uid = tl.team_uid
WHERE tl.source_authority_key = 'supply_hf_stocktake_reporting_scope';

CREATE TEMP TABLE rtn007_submission ON COMMIT DROP AS
WITH selected_date AS (
    SELECT
        tc.submission_uid,
        max(left(tc.value_text, 10)::date) FILTER (
            WHERE left(tc.value_text, 10) ~ '^\d{4}-\d{2}-\d{2}$'
        ) AS selected_period_date,
        count(*) FILTER (
            WHERE tc.value_text IS NOT NULL
        ) AS selected_date_source_rows
    FROM public.tall_canonical tc
    JOIN public.canonical_element ce
      ON ce.id = tc.canonical_element_id
     AND ce.template_uid = tc.template_uid
     AND ce.safe_name = 'dateonly'
    WHERE tc.activity_uid = 'c1bnCUk9Ywi'
      AND tc.template_uid = 'eKCIxhng48k'
    GROUP BY tc.submission_uid
), root_event AS (
    SELECT
        e.submission_uid,
        count(*) AS active_root_events
    FROM public.events e
    WHERE e.activity_uid = 'c1bnCUk9Ywi'
      AND e.template_uid = 'eKCIxhng48k'
      AND e.parent_event_id IS NULL
      AND e.deleted_at IS NULL
    GROUP BY e.submission_uid
)
SELECT
    ds.uid AS submission_uid,
    ds.assignment_uid,
    ds.team_uid,
    ds.team_code,
    ds.org_unit_uid AS submission_org_unit_uid,
    ds.org_unit_code AS submission_org_unit_code,
    ds.org_unit_name AS submission_org_unit_name,
    ds.created_by,
    ds.created_date,
    ds.last_modified_date,
    ds.template_version_no,
    sd.selected_period_date,
    date_trunc('month', sd.selected_period_date)::date AS business_month,
    sd.selected_date_source_rows,
    COALESCE(re.active_root_events, 0) AS active_root_events,
    cs.target_hf_key,
    cs.target_hf_code,
    cs.target_hf_name,
    cs.target_bridge_method,
    cs.quality_status AS current_scope_quality_status,
    cs.assignment_created_date,
    cs.assignment_last_modified_date,
    cs.assignment_uid IS NOT NULL AS current_scope_match,
    CASE
        WHEN sd.selected_period_date IS NULL
            THEN 'missing_or_unparseable_selected_period'
        WHEN date_trunc('month', sd.selected_period_date)::date >
            date_trunc('month', CURRENT_DATE)::date
            THEN 'future_business_month_excluded'
        WHEN date_trunc('month', sd.selected_period_date)::date =
            date_trunc('month', CURRENT_DATE)::date
            THEN 'current_business_month_in_progress'
        WHEN ds.created_date <
            date_trunc('month', sd.selected_period_date)::timestamp
            THEN 'submitted_before_selected_month_excluded'
        WHEN ds.created_date <
            date_trunc('month', sd.selected_period_date)::timestamp
                + interval '1 month - 1 day'
            THEN 'submitted_before_final_day_review'
        WHEN ds.created_date <
            date_trunc('month', sd.selected_period_date)::timestamp
                + interval '1 month'
            THEN 'submitted_on_final_day_warning'
        ELSE 'submitted_after_period_end'
    END AS submission_timing_status,
    CASE
        WHEN sd.selected_period_date IS NULL
          OR date_trunc('month', sd.selected_period_date)::date >=
                date_trunc('month', CURRENT_DATE)::date
          OR ds.created_date <
                date_trunc('month', sd.selected_period_date)::timestamp
                    + interval '1 month - 1 day'
            THEN false
        ELSE true
    END AS time_eligible_observation_flag
FROM public.data_submission ds
LEFT JOIN selected_date sd ON sd.submission_uid = ds.uid
LEFT JOIN root_event re ON re.submission_uid = ds.uid
LEFT JOIN rtn007_current_scope cs ON cs.assignment_uid = ds.assignment_uid
WHERE ds.activity_uid = 'c1bnCUk9Ywi'
  AND ds.template_uid = 'eKCIxhng48k'
  AND NOT COALESCE(ds.deleted, false)
  AND ds.deleted_at IS NULL;

CREATE TEMP TABLE rtn007_detail ON COMMIT DROP AS
WITH detail_value AS (
    SELECT
        s.submission_uid,
        e.event_id,
        max(COALESCE(ov.code, tc.value_text, tc.value_ref_uid)) FILTER (
            WHERE ce.safe_name = 'wh_category_hf'
        ) AS source_category,
        max(tc.value_number) FILTER (
            WHERE ce.safe_name = 'wh_quantity'
        ) AS quantity_raw
    FROM rtn007_submission s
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
    GROUP BY s.submission_uid, e.event_id
)
SELECT
    d.*,
    b.product_key,
    b.product_family,
    d.quantity_raw IS NOT NULL AS populated_quantity_flag
FROM detail_value d
LEFT JOIN supply_work.supply_product_unit_bridge b
  ON b.source_system = 'datarun_public'
 AND b.source_category_value = d.source_category
 AND b.source_quantity_context = 'stocktake_balance';

CREATE TEMP TABLE rtn007_submission_shape ON COMMIT DROP AS
SELECT
    s.*,
    count(d.event_id) AS detail_rows,
    count(DISTINCT d.product_key) AS distinct_products,
    count(*) FILTER (WHERE d.product_key IS NULL) AS unmapped_detail_rows,
    count(*) FILTER (WHERE d.quantity_raw IS NULL) AS missing_quantity_rows,
    count(*) FILTER (WHERE d.quantity_raw = 0) AS zero_quantity_rows,
    count(*) FILTER (WHERE d.quantity_raw > 0) AS positive_quantity_rows,
    count(*) - count(DISTINCT d.product_key)
        AS repeated_product_line_excess
FROM rtn007_submission s
LEFT JOIN rtn007_detail d ON d.submission_uid = s.submission_uid
GROUP BY
    s.submission_uid,
    s.assignment_uid,
    s.team_uid,
    s.team_code,
    s.submission_org_unit_uid,
    s.submission_org_unit_code,
    s.submission_org_unit_name,
    s.created_by,
    s.created_date,
    s.last_modified_date,
    s.template_version_no,
    s.selected_period_date,
    s.business_month,
    s.selected_date_source_rows,
    s.active_root_events,
    s.target_hf_key,
    s.target_hf_code,
    s.target_hf_name,
    s.target_bridge_method,
    s.current_scope_quality_status,
    s.assignment_created_date,
    s.assignment_last_modified_date,
    s.current_scope_match,
    s.submission_timing_status,
    s.time_eligible_observation_flag;

CREATE TEMP TABLE rtn007_hf_month ON COMMIT DROP AS
WITH submission_group AS (
    SELECT
        target_hf_key,
        min(target_hf_code) AS target_hf_code,
        business_month,
        count(*) AS active_submissions,
        count(*) FILTER (WHERE time_eligible_observation_flag)
            AS time_eligible_submissions,
        count(*) FILTER (WHERE NOT time_eligible_observation_flag)
            AS timing_issue_submissions,
        count(*) FILTER (WHERE repeated_product_line_excess > 0)
            AS repeated_product_submissions,
        count(*) FILTER (WHERE missing_quantity_rows > 0)
            AS submissions_with_missing_quantity,
        count(DISTINCT assignment_uid) AS observed_assignments,
        count(DISTINCT team_uid) AS observed_teams,
        min(created_date) AS first_submission_created_at,
        max(created_date) AS last_submission_created_at,
        array_agg(submission_uid ORDER BY created_date, submission_uid)
            AS submission_uids
    FROM rtn007_submission_shape
    WHERE current_scope_match
      AND target_hf_key IS NOT NULL
      AND business_month IS NOT NULL
    GROUP BY target_hf_key, business_month
), product_group AS (
    SELECT
        s.target_hf_key,
        s.business_month,
        count(DISTINCT d.product_key) FILTER (WHERE d.product_key IS NOT NULL)
            AS products_observed_across_submissions
    FROM rtn007_submission s
    LEFT JOIN rtn007_detail d ON d.submission_uid = s.submission_uid
    WHERE s.current_scope_match
      AND s.target_hf_key IS NOT NULL
      AND s.business_month IS NOT NULL
    GROUP BY s.target_hf_key, s.business_month
)
SELECT sg.*, pg.products_observed_across_submissions
FROM submission_group sg
JOIN product_group pg USING (target_hf_key, business_month);

\echo 'RTN007-01 exact source scope and current materialization standing'
SELECT
    count(*) AS active_submissions,
    count(DISTINCT assignment_uid) AS observed_assignments,
    count(DISTINCT target_hf_key) FILTER (WHERE current_scope_match)
        AS current_scope_hfs_with_observation,
    count(*) FILTER (WHERE NOT current_scope_match)
        AS submissions_outside_current_scope,
    min(created_date) AS first_server_created_at,
    max(created_date) AS latest_server_created_at,
    max(last_modified_date) AS latest_server_modified_at
FROM rtn007_submission;

SELECT
    count(*) AS current_mvp_rows,
    count(DISTINCT assignment_uid) AS current_mvp_assignments,
    count(DISTINCT target_hf_code) AS current_mvp_hfs,
    min(period_start_date) AS first_month,
    max(period_start_date) AS last_month,
    max(built_at) AS mvp_built_at,
    sum(expected_report_count) AS expected_assignment_months,
    sum(actual_submission_count) AS additive_actual_submissions,
    count(*) FILTER (WHERE reported_flag) AS reported_assignment_months,
    count(*) FILTER (WHERE missing_denominator_flag)
        AS missing_assignment_months,
    count(*) FILTER (WHERE pending_current_period_flag)
        AS pending_assignment_months
FROM supply_work.supply_hf_reporting_completeness_month_mvp;

\echo 'RTN007-02 current target-list grain, uniqueness, and identity quality'
SELECT
    count(*) AS target_list_rows,
    count(DISTINCT assignment_uid) AS assignments,
    count(DISTINCT team_uid) AS teams,
    count(DISTINCT target_org_unit_uid) AS target_org_units,
    count(DISTINCT target_hf_key) AS target_hfs,
    count(DISTINCT target_hf_code) AS target_hf_codes,
    count(*) FILTER (WHERE quality_status = 'valid') AS valid_rows,
    count(*) FILTER (WHERE quality_status = 'valid_with_warning')
        AS warning_rows,
    count(*) FILTER (WHERE quality_status = 'unresolved') AS unresolved_rows
FROM rtn007_current_scope;

WITH by_hf AS (
    SELECT
        target_hf_key,
        count(*) AS assignments,
        count(DISTINCT team_uid) AS teams,
        count(DISTINCT target_org_unit_uid) AS target_org_units
    FROM rtn007_current_scope
    GROUP BY target_hf_key
)
SELECT
    assignments,
    count(*) AS target_hfs,
    min(teams) AS min_teams,
    max(teams) AS max_teams,
    min(target_org_units) AS min_org_units,
    max(target_org_units) AS max_org_units
FROM by_hf
GROUP BY assignments
ORDER BY assignments;

\echo 'RTN007-03 assignment current-state cannot establish historical effectivity'
SELECT
    assignment_status_current,
    quality_status,
    count(*) AS assignments,
    min(assignment_created_date) AS first_assignment_created_at,
    max(assignment_created_date) AS latest_assignment_created_at,
    min(assignment_last_modified_date) AS first_assignment_modified_at,
    max(assignment_last_modified_date) AS latest_assignment_modified_at,
    count(*) FILTER (WHERE start_day IS NOT NULL) AS assignments_with_start_day
FROM rtn007_current_scope
GROUP BY assignment_status_current, quality_status
ORDER BY assignments DESC;

SELECT
    count(*) AS current_scope_submissions,
    count(*) FILTER (
        WHERE business_month <
            date_trunc('month', assignment_created_date)::date
    ) AS selected_month_before_current_assignment_creation_month,
    count(*) FILTER (
        WHERE created_date < assignment_created_date
    ) AS submission_created_before_current_assignment_created_at,
    count(DISTINCT assignment_uid) FILTER (
        WHERE business_month <
            date_trunc('month', assignment_created_date)::date
    ) AS assignments_with_prior_selected_month_evidence
FROM rtn007_submission
WHERE current_scope_match;

\echo 'RTN007-04 submission timing/participation is separate from usable observation'
SELECT
    submission_timing_status,
    count(*) AS submissions,
    count(DISTINCT assignment_uid) AS assignments,
    count(DISTINCT target_hf_key) AS target_hfs,
    min(business_month) AS first_business_month,
    max(business_month) AS last_business_month,
    count(*) FILTER (WHERE active_root_events = 1)
        AS submissions_with_one_root_event,
    count(*) FILTER (WHERE detail_rows > 0)
        AS submissions_with_detail_rows,
    count(*) FILTER (WHERE repeated_product_line_excess > 0)
        AS submissions_with_repeated_product_lines
FROM rtn007_submission_shape
GROUP BY submission_timing_status
ORDER BY submission_timing_status;

\echo 'RTN007-05 current-scope HF/month observed participation states'
SELECT
    business_month,
    count(*) AS hf_months_with_any_submission,
    count(*) FILTER (WHERE active_submissions = 1)
        AS hf_months_one_submission,
    count(*) FILTER (WHERE active_submissions > 1)
        AS hf_months_multiple_submissions,
    count(*) FILTER (WHERE time_eligible_submissions > 0)
        AS hf_months_with_time_eligible_observation,
    count(*) FILTER (
        WHERE active_submissions > 0 AND time_eligible_submissions = 0
    ) AS hf_months_only_timing_issue_submissions,
    count(*) FILTER (WHERE repeated_product_submissions > 0)
        AS hf_months_with_repeated_product_lines,
    count(*) FILTER (WHERE submissions_with_missing_quantity > 0)
        AS hf_months_with_missing_quantity,
    max(active_submissions) AS max_submissions_one_hf_month
FROM rtn007_hf_month
GROUP BY business_month
ORDER BY business_month;

\echo 'RTN007-06 current-scope retrospective comparison, not certified history'
WITH params AS (
    SELECT
        date '2026-01-01' AS candidate_start_month,
        (date_trunc('month', CURRENT_DATE) - interval '1 month')::date
            AS candidate_end_month
), month_spine AS (
    SELECT gs::date AS business_month
    FROM params p
    CROSS JOIN LATERAL generate_series(
        p.candidate_start_month,
        p.candidate_end_month,
        interval '1 month'
    ) gs
), expected AS (
    SELECT
        s.target_hf_key,
        s.target_hf_code,
        m.business_month
    FROM (
        SELECT DISTINCT target_hf_key, target_hf_code
        FROM rtn007_current_scope
    ) s
    CROSS JOIN month_spine m
)
SELECT
    e.business_month,
    count(*) AS current_scope_hfs,
    count(*) FILTER (WHERE h.active_submissions > 0)
        AS any_submission_as_of,
    count(*) FILTER (WHERE h.time_eligible_submissions > 0)
        AS time_eligible_observation_as_of,
    count(*) FILTER (
        WHERE h.active_submissions > 0 AND h.time_eligible_submissions = 0
    ) AS only_timing_issue_submission_as_of,
    count(*) FILTER (WHERE h.active_submissions IS NULL)
        AS no_submission_as_of,
    round(
        100.0 * count(*) FILTER (WHERE h.active_submissions > 0)
        / NULLIF(count(*), 0),
        2
    ) AS any_submission_pct_current_scope_retrospective,
    round(
        100.0 * count(*) FILTER (WHERE h.time_eligible_submissions > 0)
        / NULLIF(count(*), 0),
        2
    ) AS time_eligible_pct_current_scope_retrospective
FROM expected e
LEFT JOIN rtn007_hf_month h
  ON h.target_hf_key = e.target_hf_key
 AND h.business_month = e.business_month
GROUP BY e.business_month
ORDER BY e.business_month;

\echo 'RTN007-07 why calendar elapsed cannot define missing/late/final'
SELECT
    business_month,
    count(*) AS submissions,
    count(*) FILTER (
        WHERE created_date >= business_month::timestamp + interval '1 month'
    ) AS submitted_after_period_end,
    count(*) FILTER (
        WHERE created_date >= business_month::timestamp + interval '2 months'
    ) AS submitted_more_than_one_month_after_period_end,
    count(*) FILTER (
        WHERE created_date >= business_month::timestamp + interval '3 months'
    ) AS submitted_more_than_two_months_after_period_end,
    max(created_date::date -
        (business_month + interval '1 month - 1 day')::date)
        AS max_days_after_month_end
FROM rtn007_submission
WHERE business_month BETWEEN date '2026-01-01'
    AND (date_trunc('month', CURRENT_DATE) - interval '1 month')::date
GROUP BY business_month
ORDER BY business_month;

\echo 'RTN007-08 product presence is observed participation, not applicability'
SELECT
    d.product_key,
    count(*) AS detail_rows,
    count(DISTINCT d.submission_uid) AS submissions,
    count(DISTINCT s.target_hf_key) FILTER (WHERE s.current_scope_match)
        AS current_scope_hfs_ever_observed,
    count(DISTINCT (s.target_hf_key, s.business_month)) FILTER (
        WHERE s.current_scope_match AND s.business_month IS NOT NULL
    ) AS current_scope_hf_months_observed,
    count(*) FILTER (WHERE d.quantity_raw = 0) AS zero_quantity_rows,
    count(*) FILTER (WHERE d.quantity_raw > 0) AS positive_quantity_rows,
    count(*) FILTER (WHERE d.quantity_raw IS NULL) AS missing_quantity_rows
FROM rtn007_detail d
JOIN rtn007_submission s ON s.submission_uid = d.submission_uid
GROUP BY d.product_key
ORDER BY d.product_key;

WITH hf_month_product AS (
    SELECT
        s.target_hf_key,
        s.business_month,
        count(DISTINCT d.product_key) AS products_present
    FROM rtn007_submission s
    LEFT JOIN rtn007_detail d ON d.submission_uid = s.submission_uid
    WHERE s.current_scope_match
      AND s.target_hf_key IS NOT NULL
      AND s.business_month IS NOT NULL
    GROUP BY s.target_hf_key, s.business_month
)
SELECT
    products_present,
    count(*) AS observed_hf_months
FROM hf_month_product
GROUP BY products_present
ORDER BY products_present;

\echo 'RTN007-09 current object versus fresh current-scope report standing'
WITH fresh AS (
    SELECT
        business_month,
        count(*) AS fresh_hf_months_with_any_submission,
        count(*) FILTER (WHERE time_eligible_submissions > 0)
            AS fresh_hf_months_with_time_eligible_observation
    FROM rtn007_hf_month
    WHERE business_month BETWEEN date '2026-01-01'
        AND (date_trunc('month', CURRENT_DATE) - interval '1 month')::date
    GROUP BY business_month
), current_mvp AS (
    SELECT
        period_start_date AS business_month,
        count(*) FILTER (WHERE reported_flag) AS mvp_reported_assignment_months,
        sum(actual_submission_count) AS mvp_actual_submissions
    FROM supply_work.supply_hf_reporting_completeness_month_mvp
    WHERE period_start_date < date_trunc('month', CURRENT_DATE)::date
    GROUP BY period_start_date
)
SELECT
    COALESCE(f.business_month, m.business_month) AS business_month,
    f.fresh_hf_months_with_any_submission,
    f.fresh_hf_months_with_time_eligible_observation,
    m.mvp_reported_assignment_months,
    m.mvp_actual_submissions
FROM fresh f
FULL JOIN current_mvp m USING (business_month)
ORDER BY business_month;

\echo 'RTN007-10 unsupported claims and evidence invariants'
SELECT
    (SELECT count(*) FROM rtn007_current_scope) AS current_scope_rows,
    (SELECT count(DISTINCT target_hf_key) FROM rtn007_current_scope)
        AS current_scope_hfs,
    (SELECT count(*) FROM rtn007_submission WHERE NOT current_scope_match)
        AS submissions_outside_current_scope,
    (SELECT count(*) FROM rtn007_submission
        WHERE business_month >= date_trunc('month', CURRENT_DATE)::date)
        AS current_or_future_selected_month_submissions,
    (SELECT count(*) FROM rtn007_detail WHERE product_key IS NULL)
        AS unmapped_product_detail_rows,
    false AS source_has_hf_product_applicability_authority,
    false AS source_has_assignment_membership_history,
    false AS source_has_reporting_due_date_or_grace_policy;

\echo 'RTN007-11 deleted assignment routes, replacement scope, and historical evidence'
WITH activity_scope AS (
    SELECT id AS activity_id
    FROM public.activity
    WHERE uid = 'c1bnCUk9Ywi'
), deleted_assignment AS (
    SELECT
        a.uid AS assignment_uid,
        ou.uid AS target_org_unit_uid,
        ou.code AS target_org_unit_code,
        a.created_date AS assignment_created_date,
        a.deleted_at,
        COALESCE(NULLIF(a.forms, '')::jsonb, '[]'::jsonb)
            ? 'eKCIxhng48k' AS assignment_lists_stocktake_template
    FROM public.assignment a
    JOIN activity_scope s ON s.activity_id = a.activity_id
    LEFT JOIN public.org_unit ou ON ou.id = a.org_unit_id
    WHERE COALESCE(a.deleted, false)
       OR a.deleted_at IS NOT NULL
), observed AS (
    SELECT
        s.assignment_uid,
        count(*) AS active_submissions,
        count(*) FILTER (
            WHERE da.deleted_at IS NOT NULL
              AND s.created_date >= da.deleted_at
        ) AS submissions_created_on_or_after_deletion,
        min(s.business_month) AS first_selected_business_month,
        max(s.business_month) AS last_selected_business_month,
        min(s.created_date) AS first_submission_created_at,
        max(s.created_date) AS last_submission_created_at
    FROM rtn007_submission s
    JOIN deleted_assignment da ON da.assignment_uid = s.assignment_uid
    GROUP BY s.assignment_uid
)
SELECT
    count(*) AS deleted_assignment_routes,
    count(*) FILTER (WHERE assignment_lists_stocktake_template)
        AS deleted_routes_listing_stocktake_template,
    count(DISTINCT da.target_org_unit_uid) AS deleted_target_org_units,
    count(DISTINCT da.target_org_unit_uid) FILTER (
        WHERE cs.target_org_unit_uid IS NOT NULL
    ) AS deleted_org_units_with_current_replacement_scope,
    count(DISTINCT da.target_org_unit_uid) FILTER (
        WHERE cs.target_org_unit_uid IS NULL
    ) AS deleted_org_units_without_current_replacement_scope,
    count(*) FILTER (WHERE o.active_submissions > 0)
        AS deleted_routes_with_active_historical_submissions,
    COALESCE(sum(o.active_submissions), 0)
        AS active_submissions_on_deleted_routes,
    COALESCE(sum(o.submissions_created_on_or_after_deletion), 0)
        AS submissions_created_on_or_after_deletion,
    min(da.deleted_at) AS first_deleted_at,
    max(da.deleted_at) AS latest_deleted_at
FROM deleted_assignment da
LEFT JOIN (
    SELECT DISTINCT target_org_unit_uid
    FROM rtn007_current_scope
) cs ON cs.target_org_unit_uid = da.target_org_unit_uid
LEFT JOIN observed o ON o.assignment_uid = da.assignment_uid;

WITH deleted_assignment AS (
    SELECT
        a.uid AS assignment_uid,
        ou.uid AS target_org_unit_uid,
        ou.code AS target_org_unit_code,
        a.deleted_at
    FROM public.assignment a
    JOIN public.activity act ON act.id = a.activity_id
    LEFT JOIN public.org_unit ou ON ou.id = a.org_unit_id
    WHERE act.uid = 'c1bnCUk9Ywi'
      AND (COALESCE(a.deleted, false) OR a.deleted_at IS NOT NULL)
)
SELECT
    da.assignment_uid,
    da.target_org_unit_code,
    da.deleted_at,
    cs.target_org_unit_uid IS NOT NULL AS current_replacement_scope_exists,
    count(s.submission_uid) AS active_historical_submissions,
    min(s.business_month) AS first_selected_business_month,
    max(s.business_month) AS last_selected_business_month,
    min(s.created_date) AS first_submission_created_at,
    max(s.created_date) AS last_submission_created_at
FROM deleted_assignment da
LEFT JOIN (
    SELECT DISTINCT target_org_unit_uid
    FROM rtn007_current_scope
) cs ON cs.target_org_unit_uid = da.target_org_unit_uid
LEFT JOIN rtn007_submission s ON s.assignment_uid = da.assignment_uid
GROUP BY
    da.assignment_uid,
    da.target_org_unit_code,
    da.deleted_at,
    cs.target_org_unit_uid
HAVING count(s.submission_uid) > 0
ORDER BY da.deleted_at, da.assignment_uid;

ROLLBACK;
