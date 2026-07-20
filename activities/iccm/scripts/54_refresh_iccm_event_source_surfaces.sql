-- Refresh ICCM event-source-derived active surfaces after source advance.
--
-- This entry point deliberately does not refresh ICCM reference/identity input
-- tables. Run 55_refresh_iccm_reference_inputs.sql separately after settled
-- assignment, team/user, org-unit, or admin-reference changes.

\set ON_ERROR_STOP on
\pset pager off
\pset null 'NULL'
\timing on

SET statement_timeout = '5min';

SELECT pg_advisory_lock(
    hashtextextended('iccm_work:active_surfaces:refresh', 0)
);

\echo 'refresh=iccm_observed_participation'
\ir 39_build_iccm_observed_participation.sql
ANALYZE iccm_work.iccm_observed_participation;
\ir 40_check_iccm_observed_participation.sql

\echo 'refresh=iccm_observed_participation_context'
\ir 41_build_iccm_observed_participation_context.sql
ANALYZE iccm_work.iccm_observed_participation_context;
\ir 42_check_iccm_observed_participation_context.sql

\echo 'refresh=iccm_service_metric_period'
\ir 45_build_iccm_service_metric_period.sql
ANALYZE iccm_work.iccm_service_metric_period;
\ir 46_check_iccm_service_metric_period.sql

\echo 'refresh=iccm_tfc_monthly_support_metric_period'
\ir 47_build_iccm_tfc_monthly_support_metric_period.sql
ANALYZE iccm_work.iccm_tfc_monthly_support_metric_period;
\ir 48_check_iccm_tfc_monthly_support_metric_period.sql

\echo 'refresh=iccm_chv_tfc_monthly_service_comparison'
\ir 49_build_iccm_chv_tfc_monthly_service_comparison.sql
ANALYZE iccm_work.iccm_chv_tfc_monthly_service_comparison;
\ir 50_check_iccm_chv_tfc_monthly_service_comparison.sql

\echo 'refresh=iccm_scope_quality_summary'
\ir 51_build_iccm_scope_quality_summary.sql
ANALYZE iccm_work.iccm_scope_quality_summary;
\ir 52_check_iccm_scope_quality_summary.sql

SELECT pg_advisory_unlock(
    hashtextextended('iccm_work:active_surfaces:refresh', 0)
);

RESET statement_timeout;

SELECT 'iccm_observed_participation' AS surface_name, count(*) AS row_count
FROM iccm_work.iccm_observed_participation
UNION ALL
SELECT 'iccm_observed_participation_context', count(*)
FROM iccm_work.iccm_observed_participation_context
UNION ALL
SELECT 'iccm_service_metric_period', count(*)
FROM iccm_work.iccm_service_metric_period
UNION ALL
SELECT 'iccm_tfc_monthly_support_metric_period', count(*)
FROM iccm_work.iccm_tfc_monthly_support_metric_period
UNION ALL
SELECT 'iccm_chv_tfc_monthly_service_comparison', count(*)
FROM iccm_work.iccm_chv_tfc_monthly_service_comparison
UNION ALL
SELECT 'iccm_scope_quality_summary', count(*)
FROM iccm_work.iccm_scope_quality_summary
ORDER BY surface_name;

\timing off
