-- Reusable metadata scan for first-session DB discovery.
-- Run this against datarun_meta with a user that has catalog visibility.

-- 1) Confirm session
\set ON_ERROR_STOP on
\echo '---- SESSION ----'
SELECT current_database() AS db, current_user AS usr;

-- 2) List schemas and target tables of interest
\echo '---- TARGET TABLES ----'
SELECT table_schema, table_name
FROM information_schema.tables
WHERE table_schema IN ('analytics','gis','pivot','dims','external','public','iccm')
ORDER BY table_schema, table_name;

-- 3) Column inventory (for quick table understanding)
\echo '---- COLUMNS ----'
SELECT
  table_schema,
  table_name,
  ordinal_position,
  column_name,
  data_type,
  is_nullable,
  character_maximum_length
FROM information_schema.columns
WHERE table_schema IN ('analytics','gis','pivot','dims','external','public','iccm')
ORDER BY table_schema, table_name, ordinal_position;

-- 4) Row counts and approximate storage footprint for key tables
\echo '---- ROW COUNTS ----'
SELECT
  nspname AS table_schema,
  relname AS table_name,
  n_live_tup AS row_count_approx,
  pg_size_pretty(pg_total_relation_size(c.oid)) AS total_size
FROM pg_class c
JOIN pg_namespace n ON n.oid = c.relnamespace
WHERE relkind = 'r'
  AND nspname IN ('analytics','gis','pivot','dims','external','public','iccm')
ORDER BY table_schema, table_name;

-- 5) Existing FK constraints (authoritative safe joins)
\echo '---- FOREIGN KEYS ----'
SELECT
  ns_f.nspname AS fk_schema,
  cl_f.relname AS fk_table,
  a.attname AS fk_column,
  ns_t.nspname AS ref_schema,
  cl_t.relname AS ref_table,
  b.attname AS ref_column,
  con.conname AS fk_name
FROM pg_constraint con
JOIN pg_class cl_f ON cl_f.oid = con.conrelid
JOIN pg_namespace ns_f ON ns_f.oid = cl_f.relnamespace
JOIN pg_class cl_t ON cl_t.oid = con.confrelid
JOIN pg_namespace ns_t ON ns_t.oid = cl_t.relnamespace
JOIN unnest(con.conkey) WITH ORDINALITY AS ck(attnum, ord) ON true
JOIN unnest(con.confkey) WITH ORDINALITY AS ckref(attnum, ord) ON ck.ord = ckref.ord
JOIN pg_attribute a ON a.attrelid = con.conrelid AND a.attnum = ck.attnum
JOIN pg_attribute b ON b.attrelid = con.confrelid AND b.attnum = ckref.attnum
WHERE con.contype = 'f'
  AND ns_f.nspname IN ('analytics','gis','pivot','dims','external','public','iccm')
ORDER BY fk_schema, fk_table, fk_name;

-- 6) Candidate join columns (same column name + compatible type across schema objects)
\echo '---- SHARED COLUMN CANDIDATES ----'
WITH cols AS (
  SELECT
    t.table_schema,
    t.table_name,
    c.column_name,
    c.data_type
  FROM information_schema.tables t
  JOIN information_schema.columns c
    ON c.table_schema = t.table_schema
   AND c.table_name = t.table_name
  WHERE t.table_schema IN ('analytics','gis','pivot','dims','external','public','iccm')
)
SELECT
  a.table_schema AS left_schema,
  a.table_name AS left_table,
  b.table_schema AS right_schema,
  b.table_name AS right_table,
  a.column_name AS join_column,
  a.data_type
FROM cols a
JOIN cols b
  ON a.column_name = b.column_name
 AND a.data_type = b.data_type
WHERE a.table_schema < b.table_schema
  AND a.table_name <> b.table_name
ORDER BY a.column_name, a.table_schema, a.table_name;

-- 7) High-priority dimensions and facts (for analytics graph validation)
\echo '---- TABLE CLASSIFICATION (STARTER) ----'
SELECT
  n.nspname AS table_schema,
  c.relname AS table_name,
  CASE
    WHEN c.relname LIKE 'fact_%' THEN 'fact'
    WHEN c.relname LIKE 'dim_%' THEN 'dimension'
    WHEN c.relname LIKE '%calendar%' THEN 'time'
    ELSE 'other'
  END AS starter_role
FROM pg_class c
JOIN pg_namespace n ON n.oid = c.relnamespace
WHERE c.relkind = 'r'
  AND n.nspname IN ('analytics','gis','pivot','dims','external','public','iccm')
ORDER BY starter_role, table_schema, table_name;
