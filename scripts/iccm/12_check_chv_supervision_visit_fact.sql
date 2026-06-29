-- Check the ICCM/CHV supervision visit support fact after running
-- 11_build_chv_supervision_visit_fact.sql.

\pset null 'NULL'

WITH source_counts AS (
    SELECT
        'pivot.fact_iccm_supervision_502'::text AS source_table,
        count(*) AS source_rows,
        count(DISTINCT event_id) AS source_events,
        count(DISTINCT submission_uid) AS source_submissions,
        count(DISTINCT assigned_org_unit_uid) AS source_targets
    FROM pivot.fact_iccm_supervision_502
    WHERE activity_uid = 'RXcOzWO4HhD'
    UNION ALL
    SELECT
        'pivot.fact_iccm_supporting_supervision_501',
        count(*),
        count(DISTINCT event_id),
        count(DISTINCT submission_uid),
        count(DISTINCT assigned_org_unit_uid)
    FROM pivot.fact_iccm_supporting_supervision_501
    WHERE activity_uid = 'RXcOzWO4HhD'
),
fact_counts AS (
    SELECT
        source_table,
        sum(detail_event_count) AS fact_detail_rows,
        sum(distinct_event_count) AS fact_events,
        count(*) AS fact_visits,
        count(DISTINCT target_chv_org_unit_uid) AS fact_targets
    FROM iccm_work.chv_supervision_visit_fact
    GROUP BY source_table
)
SELECT
    sc.source_table,
    sc.source_rows,
    fc.fact_detail_rows,
    fc.fact_detail_rows - sc.source_rows AS detail_row_delta,
    sc.source_events,
    fc.fact_events,
    fc.fact_events - sc.source_events AS event_delta,
    sc.source_submissions,
    fc.fact_visits,
    fc.fact_visits - sc.source_submissions AS visit_delta,
    sc.source_targets,
    fc.fact_targets
FROM source_counts sc
LEFT JOIN fact_counts fc
    ON fc.source_table = sc.source_table
ORDER BY sc.source_table;

WITH checks AS (
    SELECT 'duplicate_source_row_id' AS check_name, count(*) AS issue_count
    FROM (
        SELECT source_row_id
        FROM iccm_work.chv_supervision_visit_fact
        GROUP BY source_row_id
        HAVING count(*) > 1
    ) d
    UNION ALL
    SELECT 'duplicate_visit_grain', count(*)
    FROM (
        SELECT source_table, submission_uid, target_chv_org_unit_uid
        FROM iccm_work.chv_supervision_visit_fact
        GROUP BY source_table, submission_uid, target_chv_org_unit_uid
        HAVING count(*) > 1
    ) d
    UNION ALL
    SELECT 'rows_without_business_date', count(*)
    FROM iccm_work.chv_supervision_visit_fact
    WHERE business_date IS NULL
    UNION ALL
    SELECT 'rows_without_calendar', count(*)
    FROM iccm_work.chv_supervision_visit_fact
    WHERE greg_year IS NULL
       OR greg_month IS NULL
)
SELECT check_name, issue_count
FROM checks
ORDER BY check_name;

SELECT
    source_table,
    visit_type,
    count(*) AS visits,
    count(DISTINCT target_chv_code_norm) AS target_chv_codes,
    count(*) FILTER (WHERE target_current_roster_match_flag) AS visits_matching_current_roster,
    count(DISTINCT target_chv_code_norm) FILTER (WHERE target_current_roster_match_flag) AS target_codes_matching_current_roster,
    min(business_date) AS min_business_date,
    max(business_date) AS max_business_date,
    min(detail_event_count) AS min_detail_rows,
    percentile_cont(0.5) WITHIN GROUP (ORDER BY detail_event_count) AS median_detail_rows,
    max(detail_event_count) AS max_detail_rows
FROM iccm_work.chv_supervision_visit_fact
GROUP BY source_table, visit_type
ORDER BY source_table, visit_type;

SELECT
    business_date_quality_flag,
    source_table,
    count(*) AS visits
FROM iccm_work.chv_supervision_visit_fact
GROUP BY business_date_quality_flag, source_table
ORDER BY business_date_quality_flag, source_table;

SELECT
    target_chv_code_norm,
    target_chv_name,
    count(*) AS visits,
    min(business_date) AS first_visit_date,
    max(business_date) AS last_visit_date,
    count(DISTINCT source_table) AS source_tables
FROM iccm_work.chv_supervision_visit_fact
GROUP BY target_chv_code_norm, target_chv_name
HAVING count(*) > 1
ORDER BY visits DESC, target_chv_code_norm
LIMIT 30;
