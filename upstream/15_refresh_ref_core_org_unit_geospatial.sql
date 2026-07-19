-- Refresh accepted organization-unit coordinates after a settled shared
-- village/location source advance. This is separate from activity refreshes.

\set ON_ERROR_STOP on
\pset pager off
\pset null 'NULL'
\timing on

SET statement_timeout = '5min';

SELECT pg_advisory_lock(
    hashtextextended('ref_core:platform_org_unit_point:refresh', 0)
);

REFRESH MATERIALIZED VIEW CONCURRENTLY
    ref_core.platform_org_unit_point;
ANALYZE ref_core.platform_org_unit_point;

SELECT pg_advisory_unlock(
    hashtextextended('ref_core:platform_org_unit_point:refresh', 0)
);

RESET statement_timeout;

SELECT
    count(*) AS point_org_units,
    count(DISTINCT org_unit_uid) AS distinct_org_units
FROM ref_core.platform_org_unit_point;

\timing off
