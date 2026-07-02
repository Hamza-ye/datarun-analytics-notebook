-- Check the HF reporting completeness MVP slice after running
-- 28_build_supply_hf_reporting_completeness_mvp.sql.

\pset null 'NULL'

\echo '1) Scope input counts'
SELECT
    authority_slice,
    target_list_name,
    source_authority,
    count(*) AS rows,
    count(DISTINCT assignment_uid) AS assignments,
    count(DISTINCT team_uid) AS teams,
    count(DISTINCT target_org_unit_uid) AS target_org_units,
    count(DISTINCT target_hf_code) AS target_hfs,
    count(*) FILTER (WHERE scope_status = 'valid') AS valid_rows,
    count(*) FILTER (WHERE scope_status = 'valid_with_warning') AS warning_rows,
    count(*) FILTER (WHERE scope_status = 'unresolved') AS unresolved_rows
FROM supply_work.supply_hf_reporting_scope_input
GROUP BY authority_slice, target_list_name, source_authority
ORDER BY authority_slice, target_list_name;

\echo '2) HF bridge methods'
SELECT
    target_hf_bridge_method,
    hf_identity_status,
    scope_status,
    scope_quality_status,
    count(*) AS assignment_rows,
    count(DISTINCT team_uid) AS teams,
    count(DISTINCT target_org_unit_uid) AS target_org_units,
    count(DISTINCT target_hf_code) AS target_hfs
FROM supply_work.supply_hf_reporting_scope_input
GROUP BY
    target_hf_bridge_method,
    hf_identity_status,
    scope_status,
    scope_quality_status
ORDER BY assignment_rows DESC;

\echo '3) Observed overlay counts'
SELECT
    observed_lane,
    observed_status,
    observed_quality_status,
    count(*) AS rows,
    count(DISTINCT submission_uid) AS submissions,
    count(DISTINCT root_event_id) AS root_events,
    count(DISTINCT assignment_uid) AS assignments,
    count(DISTINCT actor_team_uid) AS actor_teams,
    count(DISTINCT business_month) AS business_months,
    min(business_date) AS min_business_date,
    max(business_date) AS max_business_date,
    sum(active_event_count) AS active_events,
    sum(active_detail_event_count) AS active_detail_events,
    sum(active_tall_row_count) AS active_tall_rows
FROM supply_work.supply_hf_reporting_observed_overlay
GROUP BY observed_lane, observed_status, observed_quality_status
ORDER BY observed_lane, observed_status, observed_quality_status;

\echo '4) Business-date quality'
SELECT
    business_date_quality_status,
    count(*) AS observed_roots,
    count(DISTINCT assignment_uid) AS assignments,
    min(business_date) AS min_business_date,
    max(business_date) AS max_business_date
FROM supply_work.supply_hf_reporting_observed_overlay
GROUP BY business_date_quality_status
ORDER BY observed_roots DESC;

\echo '5) Reporting completeness month counts'
SELECT
    period_type,
    min(period_start_date) AS min_period_start,
    max(period_start_date) AS max_period_start,
    count(*) AS rows,
    sum(expected_report_count) AS expected_reports,
    sum(CASE WHEN denominator_eligible_flag THEN expected_report_count ELSE 0 END)
        AS denominator_eligible_reports,
    sum(actual_submission_count) AS actual_submissions_additive_at_expected_grain,
    sum(CASE WHEN reported_flag THEN 1 ELSE 0 END) AS reported_rows,
    sum(CASE WHEN reported_denominator_flag THEN 1 ELSE 0 END)
        AS reported_denominator_rows,
    sum(CASE WHEN missing_denominator_flag THEN 1 ELSE 0 END)
        AS missing_denominator_rows,
    sum(CASE WHEN pending_current_period_flag THEN 1 ELSE 0 END)
        AS pending_current_period_rows
FROM supply_work.supply_hf_reporting_completeness_month_mvp
GROUP BY period_type
ORDER BY period_type;

\echo '6) Reporting completeness by month'
SELECT
    period_start_date,
    period_complete_flag,
    count(*) AS expected_rows,
    sum(CASE WHEN denominator_eligible_flag THEN expected_report_count ELSE 0 END)
        AS denominator_eligible_rows,
    sum(CASE WHEN reported_denominator_flag THEN 1 ELSE 0 END)
        AS reported_rows,
    sum(CASE WHEN missing_denominator_flag THEN 1 ELSE 0 END)
        AS missing_rows,
    sum(CASE WHEN pending_current_period_flag THEN 1 ELSE 0 END)
        AS pending_rows,
    round(
        100.0 * sum(CASE WHEN reported_denominator_flag THEN 1 ELSE 0 END)
        / NULLIF(sum(CASE WHEN denominator_eligible_flag THEN expected_report_count ELSE 0 END), 0),
        2
    ) AS reporting_percent,
    sum(actual_submission_count) AS actual_submissions,
    sum(CASE WHEN multiple_reports_flag THEN 1 ELSE 0 END)
        AS rows_with_multiple_reports,
    sum(business_date_warning_submission_count)
        AS business_date_warning_submissions
FROM supply_work.supply_hf_reporting_completeness_month_mvp
GROUP BY period_start_date, period_complete_flag
ORDER BY period_start_date;

\echo '7) Reporting completeness status distribution'
SELECT
    reporting_completeness_status,
    reporting_completeness_quality_status,
    target_hf_bridge_method,
    count(*) AS rows,
    sum(expected_report_count) AS expected_reports,
    sum(actual_submission_count) AS actual_submissions
FROM supply_work.supply_hf_reporting_completeness_month_mvp
GROUP BY reporting_completeness_status, reporting_completeness_quality_status, target_hf_bridge_method
ORDER BY reporting_completeness_status, reporting_completeness_quality_status, target_hf_bridge_method;

\echo '8) Coverage of observed roots by current scope'
WITH observed AS (
    SELECT *
    FROM supply_work.supply_hf_reporting_observed_overlay
    WHERE business_month BETWEEN (
            SELECT min(period_start_date)
            FROM supply_work.supply_hf_reporting_completeness_month_mvp
        )
        AND (
            SELECT max(period_start_date)
            FROM supply_work.supply_hf_reporting_completeness_month_mvp
        )
),
in_scope AS (
    SELECT
        oo.*
    FROM observed oo
    JOIN supply_work.supply_hf_reporting_scope_input si
        ON si.assignment_uid = oo.assignment_uid
),
completeness_covered AS (
    SELECT
        sum(actual_root_event_count) AS root_events,
        sum(actual_submission_count) AS submissions
    FROM supply_work.supply_hf_reporting_completeness_month_mvp
)
SELECT
    count(DISTINCT observed.root_event_id) AS observed_root_events_in_window,
    count(DISTINCT in_scope.root_event_id) AS current_scope_observed_root_events,
    completeness_covered.root_events AS completeness_covered_root_events,
    completeness_covered.root_events - count(DISTINCT in_scope.root_event_id)
        AS current_scope_root_event_delta,
    count(DISTINCT observed.root_event_id) - count(DISTINCT in_scope.root_event_id)
        AS observed_root_events_outside_current_scope,
    count(DISTINCT observed.submission_uid) AS observed_submissions_in_window,
    count(DISTINCT in_scope.submission_uid) AS current_scope_observed_submissions,
    completeness_covered.submissions AS completeness_covered_submissions,
    completeness_covered.submissions - count(DISTINCT in_scope.submission_uid)
        AS current_scope_submission_delta,
    count(DISTINCT observed.submission_uid) - count(DISTINCT in_scope.submission_uid)
        AS observed_submissions_outside_current_scope
FROM observed
LEFT JOIN in_scope
    ON in_scope.root_event_id = observed.root_event_id
CROSS JOIN completeness_covered
GROUP BY completeness_covered.root_events, completeness_covered.submissions;

\echo '9) Duplicate and invariant checks'
WITH checks AS (
    SELECT 'duplicate_scope_input_key' AS check_name, count(*) AS issue_count
    FROM (
        SELECT scope_input_key
        FROM supply_work.supply_hf_reporting_scope_input
        GROUP BY scope_input_key
        HAVING count(*) > 1
    ) d
    UNION ALL
    SELECT 'duplicate_scope_assignment_uid', count(*)
    FROM (
        SELECT assignment_uid
        FROM supply_work.supply_hf_reporting_scope_input
        GROUP BY assignment_uid
        HAVING count(*) > 1
    ) d
    UNION ALL
    SELECT 'scope_rows_without_target_org_unit', count(*)
    FROM supply_work.supply_hf_reporting_scope_input
    WHERE target_org_unit_uid IS NULL
    UNION ALL
    SELECT 'duplicate_observed_overlay_key', count(*)
    FROM (
        SELECT observed_overlay_key
        FROM supply_work.supply_hf_reporting_observed_overlay
        GROUP BY observed_overlay_key
        HAVING count(*) > 1
    ) d
    UNION ALL
    SELECT 'duplicate_observed_root_event', count(*)
    FROM (
        SELECT root_event_id
        FROM supply_work.supply_hf_reporting_observed_overlay
        GROUP BY root_event_id
        HAVING count(*) > 1
    ) d
    UNION ALL
    SELECT 'observed_rows_without_active_tall_values', count(*)
    FROM supply_work.supply_hf_reporting_observed_overlay
    WHERE active_tall_row_count = 0
    UNION ALL
    SELECT 'duplicate_reporting_completeness_key', count(*)
    FROM (
        SELECT reporting_completeness_month_key
        FROM supply_work.supply_hf_reporting_completeness_month_mvp
        GROUP BY reporting_completeness_month_key
        HAVING count(*) > 1
    ) d
    UNION ALL
    SELECT 'duplicate_reporting_completeness_grain', count(*)
    FROM (
        SELECT scope_input_key, period_start_date
        FROM supply_work.supply_hf_reporting_completeness_month_mvp
        GROUP BY scope_input_key, period_start_date
        HAVING count(*) > 1
    ) d
    UNION ALL
    SELECT 'denominator_eligible_unresolved_scope_rows', count(*)
    FROM supply_work.supply_hf_reporting_completeness_month_mvp
    WHERE denominator_eligible_flag
      AND scope_status = 'unresolved'
)
SELECT check_name, issue_count
FROM checks
ORDER BY check_name;

\echo '10) Sample missing complete-period rows'
SELECT
    period_start_date,
    target_hf_bridge_method,
    target_hf_code,
    target_hf_name,
    target_org_unit_code,
    target_org_unit_name,
    district_org_unit_code,
    district_org_unit_name,
    assignment_uid,
    team_code,
    reporting_completeness_status,
    reporting_completeness_quality_status
FROM supply_work.supply_hf_reporting_completeness_month_mvp
WHERE missing_denominator_flag
ORDER BY period_start_date DESC, district_org_unit_code, target_hf_code
LIMIT 60;
