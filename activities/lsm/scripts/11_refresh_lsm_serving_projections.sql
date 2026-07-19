-- Refresh the LSM materialized event facts and exact Superset projections
-- after source advance.
--
-- The unique indexes created by the owning build scripts let each materialized
-- object retain its previously accepted rows for readers until its new exact
-- result is ready. Objects refresh sequentially so only one layered
-- calculation consumes database memory at a time. The advisory lock prevents
-- overlapping refresh operators.
-- This script changes no dataset columns, metric semantics, chart type, or
-- Superset/PostgreSQL runtime setting.

\set ON_ERROR_STOP on
\pset null 'NULL'

SET statement_timeout = '5min';
\timing on
SELECT pg_advisory_lock(
    hashtextextended('lsm_work:serving_projections:refresh', 0)
);

\echo 'refresh=team_identity'
REFRESH MATERIALIZED VIEW CONCURRENTLY
    lsm_work.lsm_team_identity_rollup;
ANALYZE lsm_work.lsm_team_identity_rollup;

\echo 'refresh=field_event_fact'
REFRESH MATERIALIZED VIEW CONCURRENTLY
    lsm_work.lsm_field_event_fact;
ANALYZE lsm_work.lsm_field_event_fact;

\echo 'refresh=supervision_event_fact'
REFRESH MATERIALIZED VIEW CONCURRENTLY
    lsm_work.lsm_supervision_event_fact;
ANALYZE lsm_work.lsm_supervision_event_fact;

\echo 'refresh=field_intervention_selection'
REFRESH MATERIALIZED VIEW CONCURRENTLY
    lsm_work.lsm_field_intervention_selection;
ANALYZE lsm_work.lsm_field_intervention_selection;

\echo 'refresh=village_workday_status'
REFRESH MATERIALIZED VIEW CONCURRENTLY
    lsm_work.lsm_village_workday_status;
ANALYZE lsm_work.lsm_village_workday_status;

\echo 'refresh=submission_status'
REFRESH MATERIALIZED VIEW CONCURRENTLY
    lsm_work.lsm_submission_status_workday;
ANALYZE lsm_work.lsm_submission_status_workday;

\echo 'refresh=field_progress'
REFRESH MATERIALIZED VIEW CONCURRENTLY
    lsm_work.lsm_field_progress_workday;
ANALYZE lsm_work.lsm_field_progress_workday;

\echo 'refresh=field_risk_response'
REFRESH MATERIALIZED VIEW CONCURRENTLY
    lsm_work.lsm_field_risk_response_workday;
ANALYZE lsm_work.lsm_field_risk_response_workday;

\echo 'refresh=breeding_source_size'
REFRESH MATERIALIZED VIEW CONCURRENTLY
    lsm_work.lsm_breeding_source_size_detail;
ANALYZE lsm_work.lsm_breeding_source_size_detail;

\echo 'refresh=supervision_progress'
REFRESH MATERIALIZED VIEW CONCURRENTLY
    lsm_work.lsm_supervision_progress_workday;
ANALYZE lsm_work.lsm_supervision_progress_workday;

\echo 'refresh=larvicide_reported'
REFRESH MATERIALIZED VIEW CONCURRENTLY
    lsm_work.lsm_larvicide_reported_workday;
ANALYZE lsm_work.lsm_larvicide_reported_workday;

\echo 'refresh=entomology_summary'
REFRESH MATERIALIZED VIEW CONCURRENTLY
    lsm_work.lsm_entomology_observation_summary;
ANALYZE lsm_work.lsm_entomology_observation_summary;

-- The quality surface evaluates all visible issue families over the current
-- source state. During campaign-volume bursts it is materially slower than
-- the metric projections, while concurrent refresh still preserves the last
-- accepted rows for readers. Keep the wider guard local to this projection.
SET statement_timeout = '15min';
\echo 'refresh=quality_issue'
REFRESH MATERIALIZED VIEW CONCURRENTLY
    lsm_work.lsm_data_quality_issue;
ANALYZE lsm_work.lsm_data_quality_issue;
SET statement_timeout = '5min';

SELECT pg_advisory_unlock(
    hashtextextended('lsm_work:serving_projections:refresh', 0)
);

RESET statement_timeout;

SELECT 'submission_status' AS projection_name, count(*) AS row_count
FROM lsm_work.lsm_submission_status_workday
UNION ALL
SELECT 'field_event_fact', count(*)
FROM lsm_work.lsm_field_event_fact
UNION ALL
SELECT 'supervision_event_fact', count(*)
FROM lsm_work.lsm_supervision_event_fact
UNION ALL
SELECT 'field_intervention_selection', count(*)
FROM lsm_work.lsm_field_intervention_selection
UNION ALL
SELECT 'village_workday_status', count(*)
FROM lsm_work.lsm_village_workday_status
UNION ALL
SELECT 'field_progress', count(*)
FROM lsm_work.lsm_field_progress_workday
UNION ALL
SELECT 'field_risk_response', count(*)
FROM lsm_work.lsm_field_risk_response_workday
UNION ALL
SELECT 'breeding_source_size', count(*)
FROM lsm_work.lsm_breeding_source_size_detail
UNION ALL
SELECT 'supervision_progress', count(*)
FROM lsm_work.lsm_supervision_progress_workday
UNION ALL
SELECT 'larvicide_reported', count(*)
FROM lsm_work.lsm_larvicide_reported_workday
UNION ALL
SELECT 'entomology_summary', count(*)
FROM lsm_work.lsm_entomology_observation_summary
UNION ALL
SELECT 'quality_issue', count(*)
FROM lsm_work.lsm_data_quality_issue
UNION ALL
SELECT 'team_identity', count(*)
FROM lsm_work.lsm_team_identity_rollup
ORDER BY projection_name;

\timing off
