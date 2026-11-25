-- Checks of the column descriptions (inputs/itn_column_descriptions.csv, published by 44). Every column the outputs
-- read has a label and description, every description row names such a column, every threshold it cites exists,
-- and the column comments are current. Integrity rows stop the build. Read-only.

\set ON_ERROR_STOP on
BEGIN;
SET LOCAL statement_timeout = '5min';
CREATE TEMP TABLE itn_check (check_name text, severity text, failing bigint, sample text) ON COMMIT DROP;

INSERT INTO itn_check
SELECT 'every output column has a label and description', 'integrity', count(*),
       string_agg(relation || '.' || column_name, ', ' ORDER BY relation, ordinal)
FROM :"tgt".itn_column_text WHERE description IS NULL;

INSERT INTO itn_check
SELECT 'every description row names an output column', 'integrity', count(*),
       string_agg(d.column_name || coalesce(nullif(' (' || d.relation || ')', ' ()'), ''), ', ')
FROM :"tgt".itn_column_description d
WHERE NOT EXISTS (SELECT 1 FROM :"tgt".itn_column_text t
                  WHERE t.column_name = d.column_name AND d.relation IN ('', t.relation));

INSERT INTO itn_check
SELECT 'every threshold a description cites exists', 'integrity', count(*),
       string_agg(relation || '.' || column_name, ', ' ORDER BY relation, ordinal)
FROM :"tgt".itn_column_text WHERE description ~ '\{[a-z0-9_]+(:%)?\}';

INSERT INTO itn_check
SELECT 'column comments are the current descriptions (rerun 44 after a rebuild)', 'integrity', count(*),
       string_agg(r.relname || '.' || t.column_name, ', ' ORDER BY r.relname, t.ordinal)
FROM :"tgt".itn_column_text t
CROSS JOIN LATERAL (VALUES (t.relation), (t.relation || '_v')) AS r(relname)
CROSS JOIN LATERAL (SELECT to_regclass(format('%I.%I', :'tgt', r.relname)) AS oid) c
JOIN pg_catalog.pg_attribute a ON a.attrelid = c.oid AND a.attname = t.column_name
WHERE t.description IS NOT NULL AND col_description(c.oid, a.attnum) IS DISTINCT FROM t.description;

SELECT check_name, severity, failing, coalesce(left(sample, 200), '') AS sample FROM itn_check ORDER BY severity, check_name;

\echo 'Described columns'
SELECT relation, count(*) AS columns, count(*) FILTER (WHERE description IS NOT NULL) AS described
FROM :"tgt".itn_column_text GROUP BY relation ORDER BY relation;

DO $$ BEGIN
    IF EXISTS (SELECT 1 FROM itn_check WHERE severity = 'integrity' AND failing > 0) THEN
        RAISE EXCEPTION 'ITN column description checks failed: see the integrity rows above';
    END IF;
END $$;
ROLLBACK;
