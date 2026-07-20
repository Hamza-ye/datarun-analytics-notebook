-- Refresh ICCM reference/context input candidates after settled configuration
-- changes.
--
-- Use this separately from event-source refreshes. Upstream ref_core refreshes
-- remain upstream-owned; run those first if target-list, relationship, or
-- shared organization-unit reference surfaces changed.

\set ON_ERROR_STOP on
\pset pager off
\pset null 'NULL'
\timing on

SET statement_timeout = '5min';

SELECT pg_advisory_lock(
    hashtextextended('iccm_work:active_surfaces:refresh', 0)
);

\echo 'refresh=iccm_chv_scope_input'
\ir 27_build_iccm_chv_scope_input.sql
ANALYZE iccm_work.iccm_chv_scope_input;
\ir 28_check_iccm_chv_scope_input.sql

\echo 'refresh=iccm_tfc_chv_authority_input'
\ir 29_build_iccm_tfc_chv_authority_input.sql
ANALYZE iccm_work.iccm_tfc_chv_authority_input;
\ir 30_check_iccm_tfc_chv_authority_input.sql

\echo 'refresh=iccm_chv_admin_district_input'
\ir 33_build_iccm_chv_admin_district_input.sql
ANALYZE iccm_work.iccm_chv_admin_district_input;
\ir 34_check_iccm_chv_admin_district_input.sql

SELECT pg_advisory_unlock(
    hashtextextended('iccm_work:active_surfaces:refresh', 0)
);

RESET statement_timeout;

SELECT 'iccm_chv_scope_input' AS surface_name, count(*) AS row_count
FROM iccm_work.iccm_chv_scope_input
UNION ALL
SELECT 'iccm_tfc_chv_authority_input', count(*)
FROM iccm_work.iccm_tfc_chv_authority_input
UNION ALL
SELECT 'iccm_chv_admin_district_input', count(*)
FROM iccm_work.iccm_chv_admin_district_input
ORDER BY surface_name;

\timing off
