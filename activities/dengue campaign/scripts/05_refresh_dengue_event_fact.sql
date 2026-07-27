-- Refresh only the installed atomic dengue event fact in place.
--
-- Operators use refresh_dengue_operational_analytics.sh, which runs the
-- shared reference refresh, plan load, this refresh, and both checks.

\set ON_ERROR_STOP on
\pset pager off
\pset null 'NULL'
\timing on

SET statement_timeout = '10min';

DO $$
BEGIN
    IF NOT EXISTS (
        SELECT 1
        FROM pg_class relation
        JOIN pg_namespace namespace
            ON namespace.oid = relation.relnamespace
        WHERE namespace.nspname = 'dengue_work'
          AND relation.relname = 'dengue_event_fact'
          AND relation.relkind = 'm'
    ) THEN
        RAISE EXCEPTION
            'dengue_work.dengue_event_fact is not an installed materialized view';
    END IF;

    IF NOT EXISTS (
        SELECT 1
        FROM pg_class relation
        JOIN pg_namespace namespace
            ON namespace.oid = relation.relnamespace
        JOIN pg_index index_definition
            ON index_definition.indrelid = relation.oid
        WHERE namespace.nspname = 'dengue_work'
          AND relation.relname = 'dengue_event_fact'
          AND index_definition.indisunique
          AND index_definition.indisvalid
          AND index_definition.indpred IS NULL
          AND index_definition.indexprs IS NULL
    ) THEN
        RAISE EXCEPTION
            'dengue_event_fact has no valid concurrent-refresh unique index';
    END IF;
END
$$;

SELECT pg_advisory_lock(
    hashtextextended('dengue_work:event_fact:refresh', 0)
);

REFRESH MATERIALIZED VIEW CONCURRENTLY
    dengue_work.dengue_event_fact;
ANALYZE dengue_work.dengue_event_fact;

SELECT pg_advisory_unlock(
    hashtextextended('dengue_work:event_fact:refresh', 0)
);

RESET statement_timeout;
\timing off
