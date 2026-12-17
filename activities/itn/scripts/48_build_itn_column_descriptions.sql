-- ITN column descriptions: publish inputs/itn_column_descriptions.csv (loaded into itn_column_description) as the
-- texts the outputs show (itn_column_text) and as database column comments.
-- Contract: activities/itn/ITN_OPERATIONAL_ANALYTICS_CONTRACT.md (Inputs). Checked by 49_check_itn_column_descriptions.sql.
-- Rebuilding a relation drops its comments, so this step runs after every build of the described relations: in the
-- build, after load-inputs, and in the server's self-repair (operations/refresh_itn.sh).

\set ON_ERROR_STOP on
BEGIN;
SET LOCAL statement_timeout = '5min';

-- A description may cite a threshold as {parameter}, or {parameter:%} for a ratio shown as a percentage, so the text
-- always shows the value in force and the value has one home (inputs/itn_parameter.csv).
CREATE OR REPLACE FUNCTION :"tgt".itn_fill_parameters(t text, p jsonb) RETURNS text
    LANGUAGE plpgsql IMMUTABLE PARALLEL SAFE AS $$
DECLARE
    m text[];
BEGIN
    FOR m IN SELECT regexp_matches(t, '\{([a-z0-9_]+)(:%)?\}', 'g') LOOP
        IF p ? m[1] THEN
            t := replace(t, '{' || m[1] || coalesce(m[2], '') || '}',
                         CASE WHEN m[2] IS NULL THEN p ->> m[1]
                              ELSE trim_scale(round((p ->> m[1])::numeric * 100, 1))::text || '%' END);
        END IF;
    END LOOP;
    RETURN t;
END $$;
COMMENT ON FUNCTION :"tgt".itn_fill_parameters(text, jsonb) IS
  'Replaces {parameter} and {parameter:%} in a column description with the value in force; unknown names are kept.';

-- The relations the outputs read. A column's row for its relation wins over the row without a relation.
CREATE OR REPLACE VIEW :"tgt".itn_column_text AS
WITH described(relation) AS (
    VALUES ('itn_assignment_context'), ('itn_visit_fact'), ('itn_household_fact'), ('itn_household_pair'),
           ('itn_locality_progress'), ('itn_team_progress'), ('itn_refresh_log'), ('itn_stock_movement_fact'),
           ('itn_stock_team_day'), ('itn_stock_warehouse_day'), ('itn_stock_transfer'), ('itn_locality_lineage'),
           ('itn_list_entry'), ('itn_stock_pile')
), parameters AS (
    SELECT jsonb_object_agg(parameter, value) AS p
    FROM :"tgt".itn_parameter WHERE phase = 0 AND day = 0 AND scope = ''
), cols AS (
    SELECT d.relation, a.attname::text AS column_name, a.attnum AS ordinal
    FROM described d
    JOIN pg_catalog.pg_namespace n ON n.nspname = :'tgt'
    JOIN pg_catalog.pg_class c ON c.relnamespace = n.oid AND c.relname = d.relation
    JOIN pg_catalog.pg_attribute a ON a.attrelid = c.oid AND a.attnum > 0 AND NOT a.attisdropped
), texts AS (
    SELECT k.relation, k.column_name, k.ordinal,
           coalesce(s.label_en, g.label_en) AS label_en,
           coalesce(s.label_ar, g.label_ar) AS label_ar,
           :"tgt".itn_fill_parameters(coalesce(s.description_en, g.description_en), x.p) AS description_en,
           :"tgt".itn_fill_parameters(coalesce(s.description_ar, g.description_ar), x.p) AS description_ar
    FROM cols k
    CROSS JOIN parameters x
    LEFT JOIN :"tgt".itn_column_description s ON s.column_name = k.column_name AND s.relation = k.relation
    LEFT JOIN :"tgt".itn_column_description g ON g.column_name = k.column_name AND g.relation = ''
)
SELECT relation, column_name, ordinal, label_en, label_ar, description_en, description_ar,
       description_en || E'\n' || description_ar AS description
FROM texts;
COMMENT ON VIEW :"tgt".itn_column_text IS
  'One row per column of the relations the outputs read: its English and Arabic label and description, thresholds '
  'filled in. description is the English line, then the Arabic line: the column comment, the Superset hover text '
  'and the Excel header note.';

-- The comments, on each relation and on its plain view (*_v) for Excel.
SELECT format('COMMENT ON COLUMN %I.%I.%I IS %L', :'tgt', r.relname, t.column_name, t.description)
FROM :"tgt".itn_column_text t
CROSS JOIN LATERAL (VALUES (t.relation), (t.relation || '_v')) AS r(relname)
WHERE t.description IS NOT NULL
  AND to_regclass(format('%I.%I', :'tgt', r.relname)) IS NOT NULL
ORDER BY r.relname, t.ordinal
\gexec

COMMIT;
