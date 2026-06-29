-- Build the ICCM/CHV completeness fact.
--
-- This surface generates expected reporting periods and compares them to
-- actual submissions from chv_submitted_work_fact. It must not be used as the
-- numerator source for case, awareness, or stock activity metrics.

CREATE SCHEMA IF NOT EXISTS iccm_work;

DROP TABLE IF EXISTS iccm_work.chv_completeness_fact;

CREATE TABLE iccm_work.chv_completeness_fact AS
WITH data_bounds AS (
    SELECT
        min(submission_creation_time::date) AS data_start_date,
        max(business_date) AS data_end_date,
        date_trunc('month', min(submission_creation_time::date))::date AS data_start_month,
        date_trunc('month', max(business_date))::date AS data_end_month
    FROM iccm_work.chv_submitted_work_fact
),
roster_scope AS (
    SELECT
        r.*,
        b.data_start_date,
        b.data_end_date,
        b.data_start_month,
        b.data_end_month,
        GREATEST(
            COALESCE(r.assignment_created_date::date, b.data_start_date),
            b.data_start_date
        ) AS expected_start_date,
        date_trunc(
            'month',
            GREATEST(COALESCE(r.assignment_created_date::date, b.data_start_date), b.data_start_date)
        )::date AS expected_start_month,
        (
            r.assignment_active_flag
            OR r.assignment_scope_type = 'team_without_assignment'
        ) AS in_expected_scope_flag
    FROM iccm_work.chv_assignment_roster r
    CROSS JOIN data_bounds b
),
expected_work_types AS (
    SELECT
        'case_register'::text AS work_type,
        'day'::text AS expected_period_type,
        'daily'::text AS expected_frequency
    UNION ALL
    SELECT 'awareness', 'day', 'daily'
    UNION ALL
    SELECT 'stock_consumption', 'month', 'monthly'
),
expected_daily AS (
    SELECT
        rs.*,
        wt.work_type,
        wt.expected_period_type,
        wt.expected_frequency,
        cal.date_actual AS expected_period_start_date,
        cal.date_actual AS expected_period_end_date
    FROM roster_scope rs
    JOIN expected_work_types wt
        ON wt.expected_period_type = 'day'
    JOIN dims.dim_calendar cal
        ON cal.date_actual BETWEEN rs.expected_start_date AND rs.data_end_date
),
expected_monthly AS (
    SELECT
        rs.*,
        wt.work_type,
        wt.expected_period_type,
        wt.expected_frequency,
        cal.date_actual AS expected_period_start_date,
        cal.iso_week_end_date AS ignored_iso_week_end_date,
        (cal.date_actual + INTERVAL '1 month - 1 day')::date AS expected_period_end_date
    FROM roster_scope rs
    JOIN expected_work_types wt
        ON wt.expected_period_type = 'month'
    JOIN dims.dim_calendar cal
        ON cal.date_actual BETWEEN rs.expected_start_month AND rs.data_end_month
        AND cal.is_first_day_of_month
),
expected_rows AS (
    SELECT
        ed.activity_uid,
        ed.activity_code,
        ed.activity_name,
        ed.assignment_scope_key,
        ed.assignment_scope_type,
        ed.assignment_id,
        ed.assignment_uid,
        ed.assignment_status,
        ed.assignment_deleted,
        ed.assignment_created_date,
        ed.chv_team_id,
        ed.chv_team_uid,
        ed.chv_team_code,
        ed.chv_code_current,
        ed.chv_team_name,
        ed.chv_team_disabled,
        ed.team_user_count,
        ed.team_activated_user_count,
        ed.team_many_users_flag,
        ed.catchment_org_unit_id,
        ed.catchment_org_unit_uid,
        ed.catchment_org_unit_code,
        ed.catchment_org_unit_name,
        ed.catchment_org_unit_level,
        ed.catchment_parent_org_unit_uid,
        ed.catchment_parent_org_unit_code,
        ed.catchment_parent_org_unit_name,
        ed.catchment_parent_org_unit_level,
        ed.district_org_unit_uid,
        ed.district_org_unit_code,
        ed.district_org_unit_name,
        ed.governorate_org_unit_uid,
        ed.governorate_org_unit_code,
        ed.governorate_org_unit_name,
        ed.assignment_active_flag,
        ed.roster_active_flag,
        ed.team_without_assignment_flag,
        ed.team_has_user_flag,
        ed.catchment_missing_flag,
        ed.team_many_active_assignments_flag,
        ed.catchment_many_active_chv_assignments_flag,
        ed.data_start_date,
        ed.data_end_date,
        ed.expected_start_date,
        ed.in_expected_scope_flag,
        ed.work_type,
        ed.expected_period_type,
        ed.expected_frequency,
        ed.expected_period_start_date,
        ed.expected_period_end_date
    FROM expected_daily ed

    UNION ALL

    SELECT
        em.activity_uid,
        em.activity_code,
        em.activity_name,
        em.assignment_scope_key,
        em.assignment_scope_type,
        em.assignment_id,
        em.assignment_uid,
        em.assignment_status,
        em.assignment_deleted,
        em.assignment_created_date,
        em.chv_team_id,
        em.chv_team_uid,
        em.chv_team_code,
        em.chv_code_current,
        em.chv_team_name,
        em.chv_team_disabled,
        em.team_user_count,
        em.team_activated_user_count,
        em.team_many_users_flag,
        em.catchment_org_unit_id,
        em.catchment_org_unit_uid,
        em.catchment_org_unit_code,
        em.catchment_org_unit_name,
        em.catchment_org_unit_level,
        em.catchment_parent_org_unit_uid,
        em.catchment_parent_org_unit_code,
        em.catchment_parent_org_unit_name,
        em.catchment_parent_org_unit_level,
        em.district_org_unit_uid,
        em.district_org_unit_code,
        em.district_org_unit_name,
        em.governorate_org_unit_uid,
        em.governorate_org_unit_code,
        em.governorate_org_unit_name,
        em.assignment_active_flag,
        em.roster_active_flag,
        em.team_without_assignment_flag,
        em.team_has_user_flag,
        em.catchment_missing_flag,
        em.team_many_active_assignments_flag,
        em.catchment_many_active_chv_assignments_flag,
        em.data_start_date,
        em.data_end_date,
        em.expected_start_date,
        em.in_expected_scope_flag,
        em.work_type,
        em.expected_period_type,
        em.expected_frequency,
        em.expected_period_start_date,
        em.expected_period_end_date
    FROM expected_monthly em
),
actual_periodized AS (
    SELECT
        f.work_type,
        CASE
            WHEN f.work_type IN ('case_register', 'awareness') THEN 'day'
            WHEN f.work_type = 'stock_consumption' THEN 'month'
        END AS expected_period_type,
        CASE
            WHEN f.work_type IN ('case_register', 'awareness') THEN f.business_date
            WHEN f.work_type = 'stock_consumption' THEN date_trunc('month', f.business_date)::date
        END AS expected_period_start_date,
        CASE
            WHEN f.work_type IN ('case_register', 'awareness') THEN f.business_date
            WHEN f.work_type = 'stock_consumption'
                THEN (date_trunc('month', f.business_date)::date + INTERVAL '1 month - 1 day')::date
        END AS expected_period_end_date,
        f.assignment_scope_key,
        f.submission_uid,
        f.event_id,
        f.submission_creation_time,
        f.business_date_quality_flag,
        f.case_age_quality_flag,
        f.stock_quantity_quality_flag,
        f.case_row_count,
        f.awareness_session_count,
        f.stock_report_count,
        f.stock_commodity_row_count
    FROM iccm_work.chv_submitted_work_fact f
    CROSS JOIN data_bounds b
    WHERE f.business_date BETWEEN b.data_start_date AND b.data_end_date
),
actuals AS (
    SELECT
        ap.work_type,
        ap.expected_period_type,
        ap.expected_period_start_date,
        ap.expected_period_end_date,
        ap.assignment_scope_key,
        count(DISTINCT ap.submission_uid)::integer AS actual_submission_count,
        count(DISTINCT ap.event_id)::integer AS actual_event_count,
        COALESCE(sum(ap.case_row_count), 0)::integer AS actual_case_row_count,
        COALESCE(sum(ap.awareness_session_count), 0)::integer AS actual_awareness_session_count,
        COALESCE(sum(ap.stock_report_count), 0)::integer AS actual_stock_report_count,
        COALESCE(sum(ap.stock_commodity_row_count), 0)::integer AS actual_stock_commodity_row_count,
        count(DISTINCT ap.submission_uid) FILTER (
            WHERE ap.submission_creation_time::date > ap.expected_period_end_date
        )::integer AS actual_late_submission_count,
        COALESCE(sum(CASE WHEN ap.business_date_quality_flag <> 'OK' THEN 1 ELSE 0 END), 0)::integer
            AS actual_business_date_quality_issue_count,
        COALESCE(sum(CASE WHEN ap.case_age_quality_flag <> 'OK' THEN 1 ELSE 0 END), 0)::integer
            AS actual_case_age_quality_issue_count,
        COALESCE(sum(CASE
            WHEN ap.stock_quantity_quality_flag <> 'OK'
             AND ap.stock_quantity_quality_flag <> 'ROOT_ROW'
                THEN 1 ELSE 0
        END), 0)::integer AS actual_stock_quantity_quality_issue_count,
        min(ap.submission_creation_time) AS first_submission_creation_time,
        max(ap.submission_creation_time) AS last_submission_creation_time
    FROM actual_periodized ap
    GROUP BY
        ap.work_type,
        ap.expected_period_type,
        ap.expected_period_start_date,
        ap.expected_period_end_date,
        ap.assignment_scope_key
),
actual_only_rows AS (
    SELECT
        rs.activity_uid,
        rs.activity_code,
        rs.activity_name,
        rs.assignment_scope_key,
        rs.assignment_scope_type,
        rs.assignment_id,
        rs.assignment_uid,
        rs.assignment_status,
        rs.assignment_deleted,
        rs.assignment_created_date,
        rs.chv_team_id,
        rs.chv_team_uid,
        rs.chv_team_code,
        rs.chv_code_current,
        rs.chv_team_name,
        rs.chv_team_disabled,
        rs.team_user_count,
        rs.team_activated_user_count,
        rs.team_many_users_flag,
        rs.catchment_org_unit_id,
        rs.catchment_org_unit_uid,
        rs.catchment_org_unit_code,
        rs.catchment_org_unit_name,
        rs.catchment_org_unit_level,
        rs.catchment_parent_org_unit_uid,
        rs.catchment_parent_org_unit_code,
        rs.catchment_parent_org_unit_name,
        rs.catchment_parent_org_unit_level,
        rs.district_org_unit_uid,
        rs.district_org_unit_code,
        rs.district_org_unit_name,
        rs.governorate_org_unit_uid,
        rs.governorate_org_unit_code,
        rs.governorate_org_unit_name,
        rs.assignment_active_flag,
        rs.roster_active_flag,
        rs.team_without_assignment_flag,
        rs.team_has_user_flag,
        rs.catchment_missing_flag,
        rs.team_many_active_assignments_flag,
        rs.catchment_many_active_chv_assignments_flag,
        rs.data_start_date,
        rs.data_end_date,
        rs.expected_start_date,
        false AS in_expected_scope_flag,
        a.work_type,
        a.expected_period_type,
        CASE
            WHEN a.expected_period_type = 'day' THEN 'daily'
            WHEN a.expected_period_type = 'month' THEN 'monthly'
        END AS expected_frequency,
        a.expected_period_start_date,
        a.expected_period_end_date
    FROM actuals a
    JOIN roster_scope rs
        ON rs.assignment_scope_key = a.assignment_scope_key
    WHERE NOT EXISTS (
        SELECT 1
        FROM expected_rows er
        WHERE er.work_type = a.work_type
          AND er.expected_period_type = a.expected_period_type
          AND er.expected_period_start_date = a.expected_period_start_date
          AND er.assignment_scope_key = a.assignment_scope_key
    )
),
completeness_rows AS (
    SELECT
        er.*,
        false AS actual_outside_expected_window_flag
    FROM expected_rows er

    UNION ALL

    SELECT
        aor.*,
        true AS actual_outside_expected_window_flag
    FROM actual_only_rows aor
)
SELECT
    md5(
        concat_ws('|',
            er.expected_period_type,
            er.expected_period_start_date::text,
            er.work_type,
            er.assignment_scope_key
        )
    ) AS completeness_fact_key,
    er.activity_uid,
    er.activity_code,
    er.activity_name,
    er.assignment_scope_key,
    er.assignment_scope_type,
    er.assignment_id,
    er.assignment_uid,
    er.assignment_status,
    er.assignment_deleted,
    er.assignment_created_date,
    er.chv_team_id,
    er.chv_team_uid,
    er.chv_team_code,
    er.chv_code_current,
    er.chv_team_name,
    er.chv_team_disabled,
    er.team_user_count,
    er.team_activated_user_count,
    er.team_many_users_flag,
    er.catchment_org_unit_id,
    er.catchment_org_unit_uid,
    er.catchment_org_unit_code,
    er.catchment_org_unit_name,
    er.catchment_org_unit_level,
    er.catchment_parent_org_unit_uid,
    er.catchment_parent_org_unit_code,
    er.catchment_parent_org_unit_name,
    er.catchment_parent_org_unit_level,
    er.district_org_unit_uid,
    er.district_org_unit_code,
    er.district_org_unit_name,
    er.governorate_org_unit_uid,
    er.governorate_org_unit_code,
    er.governorate_org_unit_name,
    er.assignment_active_flag,
    er.roster_active_flag,
    er.team_without_assignment_flag,
    er.team_has_user_flag,
    er.catchment_missing_flag,
    er.team_many_active_assignments_flag,
    er.catchment_many_active_chv_assignments_flag,
    er.data_start_date,
    er.data_end_date,
    er.expected_start_date,
    er.in_expected_scope_flag,
    er.work_type,
    er.expected_period_type,
    er.expected_frequency,
    er.expected_period_start_date,
    er.expected_period_end_date,
    er.actual_outside_expected_window_flag,
    cal.greg_year,
    cal.greg_month,
    cal.iso_year,
    cal.iso_week_no,
    cal.iso_week_start_date,
    CASE WHEN er.in_expected_scope_flag THEN 1 ELSE 0 END AS expected_submission_count,
    COALESCE(a.actual_submission_count, 0) AS actual_submission_count,
    COALESCE(a.actual_event_count, 0) AS actual_event_count,
    COALESCE(a.actual_case_row_count, 0) AS actual_case_row_count,
    COALESCE(a.actual_awareness_session_count, 0) AS actual_awareness_session_count,
    COALESCE(a.actual_stock_report_count, 0) AS actual_stock_report_count,
    COALESCE(a.actual_stock_commodity_row_count, 0) AS actual_stock_commodity_row_count,
    COALESCE(a.actual_late_submission_count, 0) AS actual_late_submission_count,
    COALESCE(a.actual_business_date_quality_issue_count, 0) AS actual_business_date_quality_issue_count,
    COALESCE(a.actual_case_age_quality_issue_count, 0) AS actual_case_age_quality_issue_count,
    COALESCE(a.actual_stock_quantity_quality_issue_count, 0) AS actual_stock_quantity_quality_issue_count,
    a.first_submission_creation_time,
    a.last_submission_creation_time,
    COALESCE(a.actual_submission_count, 0) > 0 AS reported_flag,
    CASE
        WHEN NOT er.in_expected_scope_flag THEN NULL
        ELSE COALESCE(a.actual_submission_count, 0) >= 1
    END AS complete_flag,
    er.in_expected_scope_flag
        AND COALESCE(a.actual_submission_count, 0) = 0 AS missing_flag,
    er.in_expected_scope_flag
        AND COALESCE(a.actual_submission_count, 0) > 1 AS multiple_submission_flag,
    COALESCE(a.actual_late_submission_count, 0) > 0
        OR COALESCE(a.actual_business_date_quality_issue_count, 0) > 0 AS late_or_out_of_period_flag,
    CASE
        WHEN er.actual_outside_expected_window_flag THEN 'ACTUAL_BEFORE_EXPECTED_START'
        WHEN NOT er.in_expected_scope_flag THEN 'NOT_EXPECTED_INACTIVE_ASSIGNMENT'
        WHEN er.team_without_assignment_flag THEN 'TEAM_WITHOUT_ASSIGNMENT'
        WHEN COALESCE(a.actual_submission_count, 0) = 0 THEN 'MISSING'
        WHEN COALESCE(a.actual_submission_count, 0) > 1 THEN 'MULTIPLE_SUBMISSIONS'
        WHEN COALESCE(a.actual_late_submission_count, 0) > 0
          OR COALESCE(a.actual_business_date_quality_issue_count, 0) > 0 THEN 'REPORTED_WITH_DATE_QUALITY_ISSUE'
        ELSE 'COMPLETE'
    END AS completeness_quality_flag,
    now() AS built_at
FROM completeness_rows er
LEFT JOIN actuals a
    ON a.work_type = er.work_type
    AND a.expected_period_type = er.expected_period_type
    AND a.expected_period_start_date = er.expected_period_start_date
    AND a.assignment_scope_key = er.assignment_scope_key
LEFT JOIN dims.dim_calendar cal
    ON cal.date_actual = er.expected_period_start_date;

CREATE UNIQUE INDEX chv_completeness_fact_key_uidx
    ON iccm_work.chv_completeness_fact (completeness_fact_key);

CREATE UNIQUE INDEX chv_completeness_fact_grain_uidx
    ON iccm_work.chv_completeness_fact (
        expected_period_type,
        expected_period_start_date,
        work_type,
        assignment_scope_key
    );

CREATE INDEX chv_completeness_fact_period_idx
    ON iccm_work.chv_completeness_fact (
        expected_period_type,
        expected_period_start_date,
        work_type
    );

CREATE INDEX chv_completeness_fact_team_idx
    ON iccm_work.chv_completeness_fact (
        chv_team_uid,
        expected_period_type,
        expected_period_start_date
    );

CREATE INDEX chv_completeness_fact_catchment_idx
    ON iccm_work.chv_completeness_fact (
        catchment_org_unit_uid,
        expected_period_type,
        expected_period_start_date
    );

CREATE INDEX chv_completeness_fact_district_idx
    ON iccm_work.chv_completeness_fact (
        district_org_unit_uid,
        expected_period_type,
        expected_period_start_date
    );

CREATE INDEX chv_completeness_fact_flags_idx
    ON iccm_work.chv_completeness_fact (
        work_type,
        expected_period_type,
        missing_flag,
        complete_flag,
        completeness_quality_flag
    );

COMMENT ON TABLE iccm_work.chv_completeness_fact IS
    'ICCM/CHV expected-vs-actual reporting completeness fact. Missing rows are reporting gaps, not zero activity facts.';

ANALYZE iccm_work.chv_completeness_fact;
