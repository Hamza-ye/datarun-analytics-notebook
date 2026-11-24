-- Read-only login for the ITN Excel workbooks (roadmap B8.0, B8). Run only on the owner's go:
--   ssh nmcp@postgresql.lab "sudo -u postgres psql -X -d datarun_meta -v ON_ERROR_STOP=1" < activities/itn/operations/create_itn_reader_role.sql
-- It creates the role without a password. The owner then sets one interactively on the server (never in the
-- repository, a command line or chat):  sudo -u postgres psql -d datarun_meta -c '\password itn_reader'
-- Remote access also needs a pg_hba.conf entry for the chosen route (WireGuard address or the nginx stream); that is
-- the owner's or IT's step.

\set ON_ERROR_STOP on
BEGIN;

DO $$ BEGIN
    IF NOT EXISTS (SELECT 1 FROM pg_roles WHERE rolname = 'itn_reader') THEN
        CREATE ROLE itn_reader LOGIN NOSUPERUSER NOCREATEDB NOCREATEROLE NOINHERIT CONNECTION LIMIT 60;
    END IF;
END $$;

COMMENT ON ROLE itn_reader IS 'Read-only login for the ITN operation-room Excel workbooks: reads itn_work only.';

-- Every session is read-only and a runaway refresh is stopped after a minute.
ALTER ROLE itn_reader SET default_transaction_read_only = on;
ALTER ROLE itn_reader SET statement_timeout = '60s';
ALTER ROLE itn_reader SET idle_in_transaction_session_timeout = '5min';

GRANT CONNECT ON DATABASE datarun_meta TO itn_reader;
GRANT USAGE ON SCHEMA itn_work TO itn_reader;
GRANT SELECT ON ALL TABLES IN SCHEMA itn_work TO itn_reader;  -- tables, views and materialized views
ALTER DEFAULT PRIVILEGES IN SCHEMA itn_work GRANT SELECT ON TABLES TO itn_reader;

COMMIT;
