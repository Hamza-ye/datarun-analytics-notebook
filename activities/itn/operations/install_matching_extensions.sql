-- Matching tools for the ITN household checks (roadmap B5; owner's go, 2026-11-25): fuzzystrmatch (edit distance)
-- and pg_trgm (trigram similarity), in their own schema so that public stays the sync's. Run once on datarun_meta as
-- postgres:
--   ssh nmcp@postgresql.lab "sudo -u postgres psql -X -d datarun_meta" < activities/itn/operations/install_matching_extensions.sql
-- The database's character type is C, under which pg_trgm does not treat Arabic letters as word characters; the
-- checks use fuzzystrmatch's levenshtein, which counts characters whatever the locale (itn014).

\set ON_ERROR_STOP on
BEGIN;
CREATE SCHEMA IF NOT EXISTS extensions;
COMMENT ON SCHEMA extensions IS 'Database extensions used by analytics code (fuzzystrmatch, pg_trgm), kept out of public.';
GRANT USAGE ON SCHEMA extensions TO PUBLIC;
CREATE EXTENSION IF NOT EXISTS fuzzystrmatch SCHEMA extensions;
CREATE EXTENSION IF NOT EXISTS pg_trgm SCHEMA extensions;
COMMIT;

SELECT extname, extnamespace::regnamespace AS schema, extversion FROM pg_extension
WHERE extname IN ('fuzzystrmatch', 'pg_trgm') ORDER BY 1;
