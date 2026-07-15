-- Refresh the exact LSM data-quality serving projection after source advance.
--
-- The unique index created by 07_build_lsm_operational_metrics.sql lets this
-- refresh retain the previously accepted rows for readers until the new exact
-- result is ready. The advisory lock prevents overlapping refresh operators.
-- This script changes no dataset columns, metric semantics, chart type, or
-- Superset/PostgreSQL runtime setting.

\set ON_ERROR_STOP on
\pset null 'NULL'

SET statement_timeout = '5min';
SELECT pg_advisory_lock(
    hashtextextended('lsm_work.lsm_data_quality_issue:refresh', 0)
);

REFRESH MATERIALIZED VIEW CONCURRENTLY
    lsm_work.lsm_data_quality_issue;

ANALYZE lsm_work.lsm_data_quality_issue;

SELECT pg_advisory_unlock(
    hashtextextended('lsm_work.lsm_data_quality_issue:refresh', 0)
);

RESET statement_timeout;

SELECT
    current_timestamp AS database_checked_at,
    count(*) AS current_issue_rows,
    count(DISTINCT data_quality_issue_key) AS distinct_issue_keys,
    max(source_date) AS latest_issue_source_date,
    max(submission_created_date) AS latest_issue_submission_created_date
FROM lsm_work.lsm_data_quality_issue;
