-- Validate that the schema split is enforced.

WITH expected_surface(table_name) AS (
  VALUES
    ('malaria_hf_period_fact'),
    ('malaria_hf_year_fact'),
    ('malaria_hf_period_alert_signal'),
    ('malaria_hf_period_dashboard_v2_cache')
),
expected_audit(table_name) AS (
  VALUES
    ('population_villages_2026_raw'),
    ('population_village_year_patch'),
    ('hf_catchment_bridge'),
    ('reporting_hf_scope_status'),
    ('reporting_hf_catchment_status'),
    ('malaria_post_facility_bridge'),
    ('malaria_period_source'),
    ('malaria_post_unmatched_rows'),
    ('malaria_post_unmatched_district_summary'),
    ('malaria_post_unresolved_district_rows'),
    ('malaria_post_unresolved_district_summary'),
    ('malaria_post_source_name_variant_summary'),
    ('malaria_post_synthetic_facility_surface'),
    ('population_village_year_base'),
    ('population_village_year'),
    ('population_ppc_hf_year'),
    ('population_hf_year'),
    ('population_district_year')
),
surface_actual AS (
  SELECT c.relname AS table_name
  FROM pg_class c
  JOIN pg_namespace n ON n.oid = c.relnamespace
  WHERE n.nspname = 'surveillance'
    AND c.relkind = 'r'
),
audit_actual AS (
  SELECT c.relname AS table_name
  FROM pg_class c
  JOIN pg_namespace n ON n.oid = c.relnamespace
  WHERE n.nspname = 'surveillance_audit'
    AND c.relkind = 'r'
),
unexpected_surface AS (
  SELECT table_name FROM surface_actual
  EXCEPT
  SELECT table_name FROM expected_surface
),
missing_surface AS (
  SELECT table_name FROM expected_surface
  EXCEPT
  SELECT table_name FROM surface_actual
),
missing_audit AS (
  SELECT table_name FROM expected_audit
  EXCEPT
  SELECT table_name FROM audit_actual
)
SELECT section, metric, actual, status, notes
FROM (
  SELECT
    'schema_split' AS section,
    'surface_table_count' AS metric,
    (SELECT count(*)::text FROM surface_actual) AS actual,
    CASE WHEN (SELECT count(*) FROM surface_actual) = 4 THEN 'PASS' ELSE 'FAIL' END AS status,
    'Only active BI-facing HF-level and Dashboard V2 presentation surface tables should remain in surveillance' AS notes
  UNION ALL
  SELECT
    'schema_split',
    'unexpected_surface_tables',
    COALESCE((SELECT string_agg(table_name, ', ' ORDER BY table_name) FROM unexpected_surface), ''),
    CASE WHEN (SELECT count(*) FROM unexpected_surface) = 0 THEN 'PASS' ELSE 'FAIL' END,
    'Support/audit tables should not remain in surveillance'
  UNION ALL
  SELECT
    'schema_split',
    'missing_surface_tables',
    COALESCE((SELECT string_agg(table_name, ', ' ORDER BY table_name) FROM missing_surface), ''),
    CASE WHEN (SELECT count(*) FROM missing_surface) = 0 THEN 'PASS' ELSE 'FAIL' END,
    'Expected BI-facing surface tables'
  UNION ALL
  SELECT
    'schema_split',
    'audit_table_count',
    (SELECT count(*)::text FROM audit_actual) AS actual,
    CASE WHEN (SELECT count(*) FROM audit_actual) >= 18 THEN 'PASS' ELSE 'FAIL' END,
    'Rebuild, denominator, source-normalized, patch, and QA tables in surveillance_audit'
  UNION ALL
  SELECT
    'schema_split',
    'missing_audit_tables',
    COALESCE((SELECT string_agg(table_name, ', ' ORDER BY table_name) FROM missing_audit), ''),
    CASE WHEN (SELECT count(*) FROM missing_audit) = 0 THEN 'PASS' ELSE 'FAIL' END,
    'Expected audit/support tables'
) checks
ORDER BY section, metric;
