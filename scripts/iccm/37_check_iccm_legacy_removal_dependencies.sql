-- Check whether removal-bound legacy ICCM objects still have PostgreSQL
-- dependencies.
--
-- This is read-only. It does not drop anything.

\pset null 'NULL'

\echo '1) Removal-bound legacy objects'
WITH legacy_names AS (
    SELECT *
    FROM (
        VALUES
            ('chv_assignment_roster'),
            ('chv_submitted_work_fact'),
            ('chv_service_volume_month_fact'),
            ('chv_stock_pressure_month_fact'),
            ('chv_reporting_readiness_month_fact'),
            ('chv_supervision_visit_fact'),
            ('chv_monthly_tfc_support_fact'),
            ('chv_hf_catchment_support_slice'),
            ('chv_admin_context')
    ) AS t(object_name)
)
SELECT
    n.nspname AS schema_name,
    c.relname AS object_name,
    c.relkind AS object_kind,
    pg_size_pretty(pg_total_relation_size(c.oid)) AS total_size,
    obj_description(c.oid, 'pg_class') AS object_comment
FROM pg_class c
JOIN pg_namespace n
    ON n.oid = c.relnamespace
JOIN legacy_names l
    ON l.object_name = c.relname
WHERE n.nspname = 'iccm_work'
ORDER BY c.relname;

\echo '2) View, materialized view, and function references'
WITH legacy_names AS (
    SELECT *
    FROM (
        VALUES
            ('chv_assignment_roster'),
            ('chv_submitted_work_fact'),
            ('chv_service_volume_month_fact'),
            ('chv_stock_pressure_month_fact'),
            ('chv_reporting_readiness_month_fact'),
            ('chv_supervision_visit_fact'),
            ('chv_monthly_tfc_support_fact'),
            ('chv_hf_catchment_support_slice'),
            ('chv_admin_context')
    ) AS t(object_name)
),
view_refs AS (
    SELECT
        'view_definition_text' AS dependency_type,
        v.schemaname AS dependent_schema,
        v.viewname AS dependent_object,
        NULL::text AS dependent_kind,
        l.object_name AS referenced_legacy_object
    FROM pg_views v
    JOIN legacy_names l
        ON v.definition ILIKE '%' || l.object_name || '%'

    UNION ALL

    SELECT
        'matview_definition_text',
        mv.schemaname,
        mv.matviewname,
        NULL::text,
        l.object_name
    FROM pg_matviews mv
    JOIN legacy_names l
        ON mv.definition ILIKE '%' || l.object_name || '%'
),
proc_refs AS (
    SELECT
        'function_definition_text' AS dependency_type,
        np.nspname AS dependent_schema,
        p.proname AS dependent_object,
        NULL::text AS dependent_kind,
        l.object_name AS referenced_legacy_object
    FROM pg_proc p
    JOIN pg_namespace np
        ON np.oid = p.pronamespace
    JOIN legacy_names l
        ON p.prosrc ILIKE '%' || l.object_name || '%'
)
SELECT *
FROM view_refs
UNION ALL
SELECT *
FROM proc_refs
ORDER BY
    dependency_type,
    dependent_schema,
    dependent_object,
    referenced_legacy_object;

\echo '3) PostgreSQL rewrite dependencies'
WITH legacy AS (
    SELECT
        c.oid,
        n.nspname,
        c.relname
    FROM pg_class c
    JOIN pg_namespace n
        ON n.oid = c.relnamespace
    WHERE n.nspname = 'iccm_work'
      AND c.relname IN (
          'chv_assignment_roster',
          'chv_submitted_work_fact',
          'chv_service_volume_month_fact',
          'chv_stock_pressure_month_fact',
          'chv_reporting_readiness_month_fact',
          'chv_supervision_visit_fact',
          'chv_monthly_tfc_support_fact',
          'chv_hf_catchment_support_slice',
          'chv_admin_context'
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
WITH legacy_names AS (
    SELECT *
    FROM (
        VALUES
            ('chv_assignment_roster'),
            ('chv_submitted_work_fact'),
            ('chv_service_volume_month_fact'),
            ('chv_stock_pressure_month_fact'),
            ('chv_reporting_readiness_month_fact'),
            ('chv_supervision_visit_fact'),
            ('chv_monthly_tfc_support_fact'),
            ('chv_hf_catchment_support_slice'),
            ('chv_admin_context')
    ) AS t(object_name)
),
text_refs AS (
    SELECT 1
    FROM pg_views v
    JOIN legacy_names l
        ON v.definition ILIKE '%' || l.object_name || '%'

    UNION ALL

    SELECT 1
    FROM pg_matviews mv
    JOIN legacy_names l
        ON mv.definition ILIKE '%' || l.object_name || '%'

    UNION ALL

    SELECT 1
    FROM pg_proc p
    JOIN legacy_names l
        ON p.prosrc ILIKE '%' || l.object_name || '%'
),
rewrite_refs AS (
    SELECT 1
    FROM pg_class c
    JOIN pg_namespace n
        ON n.oid = c.relnamespace
    JOIN pg_depend dep
        ON dep.refobjid = c.oid
    JOIN pg_rewrite rw
        ON rw.oid = dep.objid
    WHERE n.nspname = 'iccm_work'
      AND c.relname IN (
          'chv_assignment_roster',
          'chv_submitted_work_fact',
          'chv_service_volume_month_fact',
          'chv_stock_pressure_month_fact',
          'chv_reporting_readiness_month_fact',
          'chv_supervision_visit_fact',
          'chv_monthly_tfc_support_fact',
          'chv_hf_catchment_support_slice',
          'chv_admin_context'
      )
      AND dep.deptype IN ('n', 'a')
),
refs AS (
    SELECT * FROM text_refs
    UNION ALL
    SELECT * FROM rewrite_refs
)
SELECT
    count(*) AS dependency_rows,
    CASE
        WHEN count(*) = 0 THEN 'drop_ready_after_external_consumers_are_checked'
        ELSE 'blocked_by_postgresql_dependencies'
    END AS removal_gate_status
FROM refs;
