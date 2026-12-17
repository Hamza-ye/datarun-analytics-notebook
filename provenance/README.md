# DB bootstrap scripts

## Current status

This folder is historical/bootstrap context.

Active malaria surveillance work now lives in:

- [../surveillance/README.md](../activities/surveillance/README.md)

Do not add or run new malaria surveillance analytical surfaces here unless the
work is strictly bootstrap discovery or historical parity documentation.

Some historical SQL in this folder can still recreate old analytics materialized
views. Those files predate the current surveillance contracts and may carry
stale source-year, naming, and unresolved-code behavior. Treat them as evidence
only; active rebuilds belong in `scripts/surveillance/`.

## Purpose

These files are for first-pass metadata discovery before building analytics objects.

## Run order

1. Verify SSH/network access to the PostgreSQL VM.
2. Execute:
   `psql -h 192.168.1.210 -U dbverify -d datarun_meta -f provenance/introspect_db_metadata.sql`
3. Save the output to a session note.
4. Paste verified join keys into [`archive/repository-context/AGENT_SESSION_CONTEXT.md`](../archive/repository-context/AGENT_SESSION_CONTEXT.md).

## Why this exists

- Reduces repeated schema scans across sessions.
- Forces first-class metadata checks before table/view/MV design.
- Supports safe joins by requiring FK-first validation, not column-name guessing.
