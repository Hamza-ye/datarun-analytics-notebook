-- Refresh the four active, finalized LSM materialized surfaces after the
-- source state selected by the operator has settled.
--
-- The unique indexes created by the owning build scripts let each materialized
-- object retain its previously accepted rows for readers until its new exact
-- result is ready. Objects refresh sequentially so only one layered
-- calculation consumes database memory at a time. The advisory lock prevents
-- overlapping refresh operators.
--
-- Active refresh boundary, in dependency order:
-- - lsm_field_event_fact;
-- - lsm_supervision_event_fact;
-- - lsm_field_intervention_selection; and
-- - lsm_village_workday_status.
--
-- Regular views evaluate live and need no refresh. Every other existing LSM
-- materialization is deliberately outside this operational refresh door and
-- retains its last accepted rows until it is separately migrated or removed.
-- This script changes no dataset columns, metric semantics, chart type, or
-- Superset/PostgreSQL runtime setting.

\set ON_ERROR_STOP on
\pset pager off
\pset null 'NULL'

SET statement_timeout = '5min';
\timing on

DO $$
DECLARE
    missing_or_wrong_type text;
    missing_refresh_index text;
BEGIN
    WITH required(object_name) AS (
        VALUES
            ('lsm_field_event_fact'),
            ('lsm_supervision_event_fact'),
            ('lsm_field_intervention_selection'),
            ('lsm_village_workday_status')
    )
    SELECT string_agg(required.object_name, ', ' ORDER BY required.object_name)
    INTO missing_or_wrong_type
    FROM required
    LEFT JOIN (
        SELECT relation.relname, relation.relkind
        FROM pg_class relation
        JOIN pg_namespace namespace
            ON namespace.oid = relation.relnamespace
        WHERE namespace.nspname = 'lsm_work'
    ) relation
        ON relation.relname = required.object_name
    WHERE relation.relname IS NULL
       OR relation.relkind <> 'm';

    IF missing_or_wrong_type IS NOT NULL THEN
        RAISE EXCEPTION
            'required LSM materialized views missing or wrong type: %',
            missing_or_wrong_type;
    END IF;

    WITH required(object_name) AS (
        VALUES
            ('lsm_field_event_fact'),
            ('lsm_supervision_event_fact'),
            ('lsm_field_intervention_selection'),
            ('lsm_village_workday_status')
    )
    SELECT string_agg(required.object_name, ', ' ORDER BY required.object_name)
    INTO missing_refresh_index
    FROM required
    WHERE NOT EXISTS (
        SELECT 1
        FROM pg_class relation
        JOIN pg_namespace namespace
            ON namespace.oid = relation.relnamespace
        JOIN pg_index index_definition
            ON index_definition.indrelid = relation.oid
        WHERE namespace.nspname = 'lsm_work'
          AND relation.relname = required.object_name
          AND relation.relkind = 'm'
          AND index_definition.indisunique
          AND index_definition.indisvalid
          AND index_definition.indpred IS NULL
          AND index_definition.indexprs IS NULL
    );

    IF missing_refresh_index IS NOT NULL THEN
        RAISE EXCEPTION
            'required LSM concurrent-refresh indexes missing: %',
            missing_refresh_index;
    END IF;
END $$;

SELECT pg_advisory_lock(
    hashtextextended('lsm_work:serving_projections:refresh', 0)
);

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

SELECT pg_advisory_unlock(
    hashtextextended('lsm_work:serving_projections:refresh', 0)
);

RESET statement_timeout;

SELECT 'field_event_fact' AS surface_name, count(*) AS row_count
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
ORDER BY surface_name;

\timing off
