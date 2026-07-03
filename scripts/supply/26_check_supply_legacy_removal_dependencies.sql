-- Check whether removal-bound legacy supply objects still have
-- PostgreSQL dependencies.
--
-- This is read-only. It does not drop anything.

\pset null 'NULL'

\echo '1) Removal-bound legacy objects'
SELECT
    n.nspname AS schema_name,
    c.relname AS object_name,
    c.relkind AS object_kind,
    pg_size_pretty(pg_total_relation_size(c.oid)) AS total_size,
    obj_description(c.oid, 'pg_class') AS object_comment
FROM pg_class c
JOIN pg_namespace n
    ON n.oid = c.relnamespace
WHERE n.nspname = 'supply_work'
  AND c.relname IN (
      'supply_routine_stock_event_fact_canonical',
      'routine_stock_canonical_value_projection_stage',
      'supply_regular_assignment_roster',
      'supply_regular_stock_event_fact',
      'supply_regular_stock_canonical_value_projection',
      'supply_regular_stock_event_fact_canonical_trial',
      'supply_routine_mu_authority_input',
      'supply_routine_ledger_join_trial_canonical',
      'supply_routine_ledger_join_trial',
      'supply_routine_hf_bridge_review',
      'supply_hf_reporting_scope_input',
      'supply_facility_commodity_period_fact',
      'supply_stocktake_completeness_fact'
  )
ORDER BY c.relname;

\echo '2) View, materialized view, and function references'
WITH view_refs AS (
    SELECT
        'view_definition_text' AS dependency_type,
        schemaname AS dependent_schema,
        viewname AS dependent_object,
        NULL::text AS dependent_kind
    FROM pg_views
    WHERE definition ILIKE '%supply_routine_stock_event_fact_canonical%'
       OR definition ILIKE '%routine_stock_canonical_value_projection_stage%'
       OR definition ILIKE '%supply_regular_stock_event_fact%'
       OR definition ILIKE '%supply_regular_assignment_roster%'
       OR definition ILIKE '%supply_regular_stock_canonical_value_projection%'
       OR definition ILIKE '%supply_routine_mu_authority_input%'
       OR definition ILIKE '%supply_routine_ledger_join_trial%'
       OR definition ILIKE '%supply_routine_hf_bridge_review%'
       OR definition ILIKE '%supply_hf_reporting_scope_input%'
       OR definition ILIKE '%supply_facility_commodity_period_fact%'
       OR definition ILIKE '%supply_stocktake_completeness_fact%'

    UNION ALL

    SELECT
        'matview_definition_text',
        schemaname,
        matviewname,
        NULL::text
    FROM pg_matviews
    WHERE definition ILIKE '%supply_routine_stock_event_fact_canonical%'
       OR definition ILIKE '%routine_stock_canonical_value_projection_stage%'
       OR definition ILIKE '%supply_regular_stock_event_fact%'
       OR definition ILIKE '%supply_regular_assignment_roster%'
       OR definition ILIKE '%supply_regular_stock_canonical_value_projection%'
       OR definition ILIKE '%supply_routine_mu_authority_input%'
       OR definition ILIKE '%supply_routine_ledger_join_trial%'
       OR definition ILIKE '%supply_routine_hf_bridge_review%'
       OR definition ILIKE '%supply_hf_reporting_scope_input%'
       OR definition ILIKE '%supply_facility_commodity_period_fact%'
       OR definition ILIKE '%supply_stocktake_completeness_fact%'
),
proc_refs AS (
    SELECT
        'function_definition_text' AS dependency_type,
        np.nspname AS dependent_schema,
        p.proname AS dependent_object,
        NULL::text AS dependent_kind
    FROM pg_proc p
    JOIN pg_namespace np
        ON np.oid = p.pronamespace
    WHERE p.prosrc ILIKE '%supply_routine_stock_event_fact_canonical%'
       OR p.prosrc ILIKE '%routine_stock_canonical_value_projection_stage%'
       OR p.prosrc ILIKE '%supply_regular_stock_event_fact%'
       OR p.prosrc ILIKE '%supply_regular_assignment_roster%'
       OR p.prosrc ILIKE '%supply_regular_stock_canonical_value_projection%'
       OR p.prosrc ILIKE '%supply_routine_mu_authority_input%'
       OR p.prosrc ILIKE '%supply_routine_ledger_join_trial%'
       OR p.prosrc ILIKE '%supply_routine_hf_bridge_review%'
       OR p.prosrc ILIKE '%supply_hf_reporting_scope_input%'
       OR p.prosrc ILIKE '%supply_facility_commodity_period_fact%'
       OR p.prosrc ILIKE '%supply_stocktake_completeness_fact%'
)
SELECT *
FROM view_refs
UNION ALL
SELECT *
FROM proc_refs
ORDER BY dependency_type, dependent_schema, dependent_object;

\echo '3) PostgreSQL rewrite dependencies'
WITH legacy AS (
    SELECT
        c.oid,
        n.nspname,
        c.relname
    FROM pg_class c
    JOIN pg_namespace n
        ON n.oid = c.relnamespace
    WHERE n.nspname = 'supply_work'
      AND c.relname IN (
          'supply_routine_stock_event_fact_canonical',
          'routine_stock_canonical_value_projection_stage',
          'supply_regular_assignment_roster',
          'supply_regular_stock_event_fact',
          'supply_regular_stock_canonical_value_projection',
          'supply_regular_stock_event_fact_canonical_trial',
          'supply_routine_mu_authority_input',
          'supply_routine_ledger_join_trial_canonical',
          'supply_routine_ledger_join_trial',
          'supply_routine_hf_bridge_review',
          'supply_hf_reporting_scope_input',
          'supply_facility_commodity_period_fact',
          'supply_stocktake_completeness_fact'
      )
)
SELECT
    nd.nspname AS dependent_schema,
    cd.relname AS dependent_object,
    cd.relkind AS dependent_kind,
    l.relname AS referenced_legacy_object
FROM legacy l
JOIN pg_depend dep
    ON dep.refobjid = l.oid
JOIN pg_rewrite rw
    ON rw.oid = dep.objid
JOIN pg_class cd
    ON cd.oid = rw.ev_class
JOIN pg_namespace nd
    ON nd.oid = cd.relnamespace
WHERE dep.deptype IN ('n', 'a')
ORDER BY dependent_schema, dependent_object, referenced_legacy_object;

\echo '4) Drop readiness from PostgreSQL dependency check'
WITH refs AS (
    SELECT 1
    FROM pg_views
    WHERE definition ILIKE '%supply_routine_stock_event_fact_canonical%'
       OR definition ILIKE '%routine_stock_canonical_value_projection_stage%'
       OR definition ILIKE '%supply_regular_stock_event_fact%'
       OR definition ILIKE '%supply_regular_assignment_roster%'
       OR definition ILIKE '%supply_regular_stock_canonical_value_projection%'
       OR definition ILIKE '%supply_routine_mu_authority_input%'
       OR definition ILIKE '%supply_routine_ledger_join_trial%'
       OR definition ILIKE '%supply_routine_hf_bridge_review%'
       OR definition ILIKE '%supply_hf_reporting_scope_input%'
       OR definition ILIKE '%supply_facility_commodity_period_fact%'
       OR definition ILIKE '%supply_stocktake_completeness_fact%'

    UNION ALL

    SELECT 1
    FROM pg_matviews
    WHERE definition ILIKE '%supply_routine_stock_event_fact_canonical%'
       OR definition ILIKE '%routine_stock_canonical_value_projection_stage%'
       OR definition ILIKE '%supply_regular_stock_event_fact%'
       OR definition ILIKE '%supply_regular_assignment_roster%'
       OR definition ILIKE '%supply_regular_stock_canonical_value_projection%'
       OR definition ILIKE '%supply_routine_mu_authority_input%'
       OR definition ILIKE '%supply_routine_ledger_join_trial%'
       OR definition ILIKE '%supply_routine_hf_bridge_review%'
       OR definition ILIKE '%supply_hf_reporting_scope_input%'
       OR definition ILIKE '%supply_facility_commodity_period_fact%'
       OR definition ILIKE '%supply_stocktake_completeness_fact%'

    UNION ALL

    SELECT 1
    FROM pg_proc p
    WHERE p.prosrc ILIKE '%supply_routine_stock_event_fact_canonical%'
       OR p.prosrc ILIKE '%routine_stock_canonical_value_projection_stage%'
       OR p.prosrc ILIKE '%supply_regular_stock_event_fact%'
       OR p.prosrc ILIKE '%supply_regular_assignment_roster%'
       OR p.prosrc ILIKE '%supply_regular_stock_canonical_value_projection%'
       OR p.prosrc ILIKE '%supply_routine_mu_authority_input%'
       OR p.prosrc ILIKE '%supply_routine_ledger_join_trial%'
       OR p.prosrc ILIKE '%supply_routine_hf_bridge_review%'
       OR p.prosrc ILIKE '%supply_hf_reporting_scope_input%'
       OR p.prosrc ILIKE '%supply_facility_commodity_period_fact%'
       OR p.prosrc ILIKE '%supply_stocktake_completeness_fact%'

    UNION ALL

    SELECT 1
    FROM pg_class c
    JOIN pg_namespace n
        ON n.oid = c.relnamespace
    JOIN pg_depend dep
        ON dep.refobjid = c.oid
    JOIN pg_rewrite rw
        ON rw.oid = dep.objid
    WHERE n.nspname = 'supply_work'
      AND c.relname IN (
          'supply_routine_stock_event_fact_canonical',
          'routine_stock_canonical_value_projection_stage',
          'supply_regular_assignment_roster',
          'supply_regular_stock_event_fact',
          'supply_regular_stock_canonical_value_projection',
          'supply_regular_stock_event_fact_canonical_trial',
          'supply_routine_mu_authority_input',
          'supply_routine_ledger_join_trial_canonical',
          'supply_routine_ledger_join_trial',
          'supply_routine_hf_bridge_review',
          'supply_hf_reporting_scope_input',
          'supply_facility_commodity_period_fact',
          'supply_stocktake_completeness_fact'
      )
      AND dep.deptype IN ('n', 'a')
)
SELECT
    count(*) AS dependency_rows,
    CASE
        WHEN count(*) = 0 THEN 'drop_ready_after_external_consumers_are_checked'
        ELSE 'blocked_by_postgresql_dependencies'
    END AS removal_gate_status
FROM refs;
