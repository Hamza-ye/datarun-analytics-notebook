-- Refresh dynamic target-list membership after settled assignment, team
-- permission, or form-eligibility metadata changes.
--
-- This is deliberately separate from activity observation refreshes. Current
-- memberships change only with reference/configuration state; insert-once
-- snapshot rows remain sourced from ref_core.target_list_snapshot_membership.

\set ON_ERROR_STOP on
\pset pager off
\pset null 'NULL'
\timing on

SET statement_timeout = '5min';

SELECT pg_advisory_lock(
    hashtextextended('ref_core:target_list:refresh', 0)
);

REFRESH MATERIALIZED VIEW CONCURRENTLY ref_core.target_list;
ANALYZE ref_core.target_list;

SELECT pg_advisory_unlock(
    hashtextextended('ref_core:target_list:refresh', 0)
);

RESET statement_timeout;

SELECT
    source_authority_key,
    scope_time_perspective,
    count(*) AS membership_rows,
    count(DISTINCT assignment_uid) AS assignments,
    count(DISTINCT target_org_unit_uid) AS target_org_units
FROM ref_core.target_list
GROUP BY source_authority_key, scope_time_perspective
ORDER BY source_authority_key, scope_time_perspective;

\timing off
