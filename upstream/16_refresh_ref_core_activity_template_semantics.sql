-- Refresh the generic activity/template reference family after settled
-- assignment, team-permission, activity, project, template, or canonical-field
-- metadata changes.
--
-- This is the operational refresh door. It preserves relation identities and
-- every downstream PostgreSQL dependency. Script 10 is the installation/schema
-- migration build and must not be replayed for routine refreshes.

\set ON_ERROR_STOP on
\pset pager off
\pset null 'NULL'
\timing on

SET statement_timeout = '5min';

SELECT pg_advisory_lock(
    hashtextextended('ref_core:activity_template_semantics:refresh', 0)
);

\echo 'refresh=activity_template_scope'
REFRESH MATERIALIZED VIEW CONCURRENTLY
    ref_core.activity_template_scope;
ANALYZE ref_core.activity_template_scope;

\echo 'refresh=activity_semantic_role'
REFRESH MATERIALIZED VIEW CONCURRENTLY
    ref_core.activity_semantic_role;
ANALYZE ref_core.activity_semantic_role;

\echo 'refresh=activity_template_semantic_role'
REFRESH MATERIALIZED VIEW CONCURRENTLY
    ref_core.activity_template_semantic_role;
ANALYZE ref_core.activity_template_semantic_role;

SELECT pg_advisory_unlock(
    hashtextextended('ref_core:activity_template_semantics:refresh', 0)
);

RESET statement_timeout;

SELECT
    'activity_template_scope'::text AS object_name,
    count(*) AS row_count,
    max(activity_template_scope_build_timestamp) AS build_timestamp
FROM ref_core.activity_template_scope
UNION ALL
SELECT
    'activity_semantic_role',
    count(*),
    max(activity_semantic_role_build_timestamp)
FROM ref_core.activity_semantic_role
UNION ALL
SELECT
    'activity_template_semantic_role',
    count(*),
    max(activity_template_semantic_role_build_timestamp)
FROM ref_core.activity_template_semantic_role
ORDER BY object_name;

\timing off
