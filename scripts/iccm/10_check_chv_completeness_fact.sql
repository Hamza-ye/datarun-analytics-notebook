-- Check the ICCM/CHV completeness fact after running
-- 09_build_chv_completeness_fact.sql.

\pset null 'NULL'

SELECT
    work_type,
    expected_period_type,
    count(*) AS rows,
    sum(expected_submission_count) AS expected_submissions,
    sum(actual_submission_count) AS actual_submissions_additive_at_expected_grain,
    sum(CASE WHEN reported_flag THEN 1 ELSE 0 END) AS reported_rows,
    sum(CASE WHEN complete_flag THEN 1 ELSE 0 END) AS complete_rows,
    sum(CASE WHEN missing_flag THEN 1 ELSE 0 END) AS missing_rows,
    min(expected_period_start_date) AS min_period_start,
    max(expected_period_start_date) AS max_period_start
FROM iccm_work.chv_completeness_fact
GROUP BY work_type, expected_period_type
ORDER BY work_type, expected_period_type;

WITH checks AS (
    SELECT 'duplicate_completeness_fact_key' AS check_name, count(*) AS issue_count
    FROM (
        SELECT completeness_fact_key
        FROM iccm_work.chv_completeness_fact
        GROUP BY completeness_fact_key
        HAVING count(*) > 1
    ) d
    UNION ALL
    SELECT 'duplicate_completeness_grain', count(*)
    FROM (
        SELECT
            expected_period_type,
            expected_period_start_date,
            work_type,
            assignment_scope_key
        FROM iccm_work.chv_completeness_fact
        GROUP BY
            expected_period_type,
            expected_period_start_date,
            work_type,
            assignment_scope_key
        HAVING count(*) > 1
    ) d
    UNION ALL
    SELECT 'rows_without_calendar', count(*)
    FROM iccm_work.chv_completeness_fact
    WHERE greg_year IS NULL
       OR greg_month IS NULL
    UNION ALL
    SELECT 'expected_rows_without_roster_scope', count(*)
    FROM iccm_work.chv_completeness_fact
    WHERE assignment_scope_key IS NULL
)
SELECT check_name, issue_count
FROM checks
ORDER BY check_name;

SELECT
    completeness_quality_flag,
    work_type,
    expected_period_type,
    count(*) AS rows
FROM iccm_work.chv_completeness_fact
GROUP BY completeness_quality_flag, work_type, expected_period_type
ORDER BY completeness_quality_flag, work_type, expected_period_type;

WITH actual_in_window AS (
    SELECT
        f.work_type,
        CASE
            WHEN f.work_type IN ('case_register', 'awareness') THEN 'day'
            WHEN f.work_type = 'stock_consumption' THEN 'month'
        END AS expected_period_type,
        count(DISTINCT f.submission_uid) AS actual_distinct_submissions,
        count(DISTINCT f.event_id) AS actual_events
    FROM iccm_work.chv_submitted_work_fact f
    CROSS JOIN (
        SELECT
            min(data_start_date) AS data_start_date,
            max(data_end_date) AS data_end_date
        FROM iccm_work.chv_completeness_fact
    ) b
    WHERE f.business_date BETWEEN b.data_start_date AND b.data_end_date
    GROUP BY 1, 2
),
completeness_actuals AS (
    SELECT
        work_type,
        expected_period_type,
        sum(actual_submission_count) AS completeness_actual_submissions_additive,
        sum(actual_event_count) AS completeness_actual_events
    FROM iccm_work.chv_completeness_fact
    GROUP BY 1, 2
)
SELECT
    ca.work_type,
    ca.expected_period_type,
    ai.actual_distinct_submissions,
    ca.completeness_actual_submissions_additive,
    ai.actual_events,
    ca.completeness_actual_events,
    ca.completeness_actual_events - ai.actual_events AS event_delta
FROM completeness_actuals ca
JOIN actual_in_window ai
    ON ai.work_type = ca.work_type
    AND ai.expected_period_type = ca.expected_period_type
ORDER BY ca.work_type, ca.expected_period_type;

SELECT
    assignment_scope_type,
    work_type,
    expected_period_type,
    count(*) AS rows,
    sum(expected_submission_count) AS expected_submissions,
    sum(CASE WHEN missing_flag THEN 1 ELSE 0 END) AS missing_rows
FROM iccm_work.chv_completeness_fact
GROUP BY assignment_scope_type, work_type, expected_period_type
ORDER BY assignment_scope_type, work_type, expected_period_type;

SELECT
    work_type,
    expected_period_type,
    district_org_unit_code,
    district_org_unit_name,
    count(*) AS expected_rows,
    sum(CASE WHEN complete_flag THEN 1 ELSE 0 END) AS complete_rows,
    sum(CASE WHEN missing_flag THEN 1 ELSE 0 END) AS missing_rows,
    round(
        100.0 * sum(CASE WHEN complete_flag THEN 1 ELSE 0 END)
        / NULLIF(sum(expected_submission_count), 0),
        2
    ) AS completeness_percent
FROM iccm_work.chv_completeness_fact
WHERE in_expected_scope_flag
  AND district_org_unit_uid IS NOT NULL
GROUP BY
    work_type,
    expected_period_type,
    district_org_unit_code,
    district_org_unit_name
ORDER BY completeness_percent NULLS LAST, missing_rows DESC
LIMIT 30;

SELECT
    work_type,
    expected_period_type,
    chv_team_code,
    catchment_org_unit_code,
    count(*) AS expected_rows,
    sum(CASE WHEN missing_flag THEN 1 ELSE 0 END) AS missing_rows,
    sum(CASE WHEN complete_flag THEN 1 ELSE 0 END) AS complete_rows
FROM iccm_work.chv_completeness_fact
WHERE in_expected_scope_flag
GROUP BY
    work_type,
    expected_period_type,
    chv_team_code,
    catchment_org_unit_code
ORDER BY missing_rows DESC, chv_team_code
LIMIT 30;
