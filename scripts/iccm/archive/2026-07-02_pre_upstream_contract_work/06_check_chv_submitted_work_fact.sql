-- Check the ICCM/CHV submitted-work fact after running
-- 05_build_chv_submitted_work_fact.sql.

\pset null 'NULL'

WITH source_counts AS (
    SELECT
        CASE e.template_uid
            WHEN 'RQlMiMcukid' THEN 'awareness'
            WHEN 'KcsA3KETRbY' THEN 'case_register'
            WHEN 'zglED4TsbTh' THEN 'stock_consumption'
        END AS work_type,
        e.event_type,
        count(*) AS source_events,
        count(DISTINCT e.submission_uid) AS source_submissions
    FROM public.events e
    JOIN public.data_submission ds
        ON ds.uid = e.submission_uid
        AND ds.activity_uid = e.activity_uid
        AND ds.template_uid = e.template_uid
    WHERE e.activity_uid = 'ukOZze4TzAU'
      AND e.template_uid IN ('RQlMiMcukid', 'KcsA3KETRbY', 'zglED4TsbTh')
      AND e.deleted_at IS NULL
      AND COALESCE(ds.deleted, false) = false
    GROUP BY 1, 2
),
fact_counts AS (
    SELECT
        work_type,
        source_event_type AS event_type,
        count(*) AS fact_events,
        count(DISTINCT submission_uid) AS fact_submissions
    FROM iccm_work.chv_submitted_work_fact
    GROUP BY 1, 2
)
SELECT
    COALESCE(sc.work_type, fc.work_type) AS work_type,
    COALESCE(sc.event_type, fc.event_type) AS event_type,
    sc.source_events,
    fc.fact_events,
    sc.source_submissions,
    fc.fact_submissions,
    COALESCE(fc.fact_events, 0) - COALESCE(sc.source_events, 0) AS fact_minus_source_events
FROM source_counts sc
FULL OUTER JOIN fact_counts fc
    ON fc.work_type = sc.work_type
    AND fc.event_type = sc.event_type
ORDER BY work_type, event_type;

WITH checks AS (
    SELECT 'fact_rows' AS check_name, count(*) AS issue_count
    FROM iccm_work.chv_submitted_work_fact
    UNION ALL
    SELECT 'duplicate_event_id', count(*)
    FROM (
        SELECT event_id
        FROM iccm_work.chv_submitted_work_fact
        GROUP BY event_id
        HAVING count(*) > 1
    ) d
    UNION ALL
    SELECT 'duplicate_source_row_id', count(*)
    FROM (
        SELECT source_row_id
        FROM iccm_work.chv_submitted_work_fact
        GROUP BY source_row_id
        HAVING count(*) > 1
    ) d
    UNION ALL
    SELECT 'rows_without_roster_match', count(*)
    FROM iccm_work.chv_submitted_work_fact
    WHERE NOT roster_match_flag
    UNION ALL
    SELECT 'roster_matched_rows_without_chv_first_name', count(*)
    FROM iccm_work.chv_submitted_work_fact
    WHERE roster_match_flag
      AND chv_app_user_first_names IS NULL
    UNION ALL
    SELECT 'rows_with_multiple_chv_first_names', count(*)
    FROM iccm_work.chv_submitted_work_fact
    WHERE position(' | ' in chv_app_user_first_names) > 0
    UNION ALL
    SELECT 'rows_without_business_date', count(*)
    FROM iccm_work.chv_submitted_work_fact
    WHERE business_date IS NULL
    UNION ALL
    SELECT 'stock_repeat_events_without_payload', count(*)
    FROM iccm_work.chv_submitted_work_fact
    WHERE stock_payload_quality_flag = 'MISSING_MOVEMENT_PAYLOAD'
)
SELECT check_name, issue_count
FROM checks
ORDER BY check_name;

SELECT
    work_type,
    business_date_quality_flag,
    count(*) AS rows,
    min(business_date) AS min_business_date,
    max(business_date) AS max_business_date,
    min(business_date_start_day_diff) AS min_start_day_diff,
    max(business_date_start_day_diff) AS max_start_day_diff
FROM iccm_work.chv_submitted_work_fact
GROUP BY work_type, business_date_quality_flag
ORDER BY work_type, business_date_quality_flag;

SELECT
    case_age_quality_flag,
    case_age_band,
    count(*) AS rows
FROM iccm_work.chv_submitted_work_fact
WHERE work_type = 'case_register'
GROUP BY case_age_quality_flag, case_age_band
ORDER BY case_age_quality_flag, case_age_band;

SELECT
    stock_payload_quality_flag,
    stock_quantity_quality_flag,
    stock_commodity_code,
    count(*) AS rows,
    count(*) FILTER (WHERE stock_stocktake_extreme_flag) AS stocktake_extreme_rows,
    sum(stock_stocktake_quantity) AS stocktake_quantity,
    sum(stock_stocktake_quantity) FILTER (
        WHERE NOT COALESCE(stock_stocktake_extreme_flag, false)
    ) AS stocktake_quantity_without_extreme,
    sum(stock_received) AS received,
    sum(stock_consumed) AS consumed,
    sum(stock_ending_balance) AS ending_balance
FROM iccm_work.chv_submitted_work_fact
WHERE work_type = 'stock_consumption'
GROUP BY stock_payload_quality_flag, stock_quantity_quality_flag, stock_commodity_code
ORDER BY stock_payload_quality_flag, stock_quantity_quality_flag, stock_commodity_code;

SELECT
    work_type,
    count(*) AS rows,
    count(DISTINCT submission_uid) AS submissions,
    count(DISTINCT chv_team_uid) AS chv_teams,
    count(DISTINCT assigned_assignment_uid) AS assignments,
    count(DISTINCT catchment_org_unit_uid) AS catchments,
    count(DISTINCT district_org_unit_uid) AS districts
FROM iccm_work.chv_submitted_work_fact
GROUP BY work_type
ORDER BY work_type;

SELECT
    'awareness' AS metric_family,
    awareness_topic_code AS metric_code,
    count(*) AS rows,
    sum(awareness_beneficiaries_total) AS metric_value
FROM iccm_work.chv_submitted_work_fact
WHERE work_type = 'awareness'
GROUP BY awareness_topic_code
UNION ALL
SELECT
    'case_register',
    'case_rows',
    count(*),
    sum(case_row_count)
FROM iccm_work.chv_submitted_work_fact
WHERE work_type = 'case_register'
UNION ALL
SELECT
    'case_register',
    'tested',
    count(*),
    sum(CASE WHEN case_tested_flag THEN 1 ELSE 0 END)
FROM iccm_work.chv_submitted_work_fact
WHERE work_type = 'case_register'
UNION ALL
SELECT
    'case_register',
    'positive',
    count(*),
    sum(CASE WHEN case_positive_flag THEN 1 ELSE 0 END)
FROM iccm_work.chv_submitted_work_fact
WHERE work_type = 'case_register'
UNION ALL
SELECT
    'case_register',
    'referral',
    count(*),
    sum(CASE WHEN case_referral_flag THEN 1 ELSE 0 END)
FROM iccm_work.chv_submitted_work_fact
WHERE work_type = 'case_register'
UNION ALL
SELECT
    'stock',
    COALESCE(stock_commodity_code, 'NO_COMMODITY'),
    count(*),
    sum(stock_stocktake_quantity)
FROM iccm_work.chv_submitted_work_fact
WHERE work_type = 'stock_consumption'
GROUP BY stock_commodity_code
ORDER BY metric_family, metric_code;

WITH pivot_counts AS (
    SELECT
        'awareness' AS work_type,
        count(DISTINCT event_id) AS pivot_events,
        count(DISTINCT submission_uid) AS pivot_submissions,
        max(created_at)::date AS pivot_max_created_date
    FROM pivot.fact_iccm_awarness_sessions
    UNION ALL
    SELECT
        'case_register',
        count(DISTINCT event_id),
        count(DISTINCT submission_uid),
        max(created_at)::date
    FROM pivot.fact_iccm_cases_register
    UNION ALL
    SELECT
        'stock_consumption',
        count(DISTINCT event_id),
        count(DISTINCT submission_uid),
        max(created_at)::date
    FROM pivot.fact_iccm_stock_consumption
),
fact_counts AS (
    SELECT
        work_type,
        count(DISTINCT event_id) AS fact_events,
        count(DISTINCT submission_uid) AS fact_submissions,
        max(created_at)::date AS fact_max_created_date
    FROM iccm_work.chv_submitted_work_fact
    GROUP BY work_type
)
SELECT
    fc.work_type,
    fc.fact_events,
    pc.pivot_events,
    fc.fact_events - pc.pivot_events AS fact_minus_pivot_events,
    fc.fact_submissions,
    pc.pivot_submissions,
    fc.fact_submissions - pc.pivot_submissions AS fact_minus_pivot_submissions,
    fc.fact_max_created_date,
    pc.pivot_max_created_date
FROM fact_counts fc
LEFT JOIN pivot_counts pc
    ON pc.work_type = fc.work_type
ORDER BY fc.work_type;
