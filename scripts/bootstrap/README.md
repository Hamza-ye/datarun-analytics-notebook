# DB bootstrap scripts

## Purpose

These files are for first-pass metadata discovery before building analytics objects.

## Run order

1. Verify SSH/network access to the PostgreSQL VM.
2. Execute:
   `psql -h 192.168.1.210 -U dbverify -d datarun_meta -f scripts/bootstrap/introspect_db_metadata.sql`
3. Save the output to a session note.
4. Paste verified join keys into `AGENT_SESSION_CONTEXT.md`.

## Why this exists

- Reduces repeated schema scans across sessions.
- Forces first-class metadata checks before table/view/MV design.
- Supports safe joins by requiring FK-first validation, not column-name guessing.
