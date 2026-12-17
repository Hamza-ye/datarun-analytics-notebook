# Local Mirror Database Workflow

Date: 2026-07-12

Status: active program workflow supplied by the program owner. The local mirror
is the primary database work environment while remote SSH/Superset connectivity
is unreliable.

## Environment

Container:

```text
datarun_meta_mirror_pg18
```

Connection:

```text
host: 127.0.0.1
port: 5456
database: datarun_meta
user: postgres
authentication: local trust / no password
JDBC: jdbc:postgresql://127.0.0.1:5456/datarun_meta
```

The program owner states that this container is an isolated mirror of the
remote `datarun_meta` database at the current handoff standing point.

The current topology is:

```text
operational DataRun database
-> periodic Airbyte synchronization
-> remote datarun_meta public schema (automatic)
-> remote datarun_meta pivot schema (manual and sometimes stale)
-> isolated local datarun_meta mirror
```

Superset reads the remote `datarun_meta` database. Source/reference/submission
rows in `public` are expected to increase as normal operations and periodic
synchronization continue. The local database is not the operational database
and is not a frozen test fixture.

Airbyte-added columns are technical replication metadata that do not exist in
the operational database. They must not be used as submission, movement,
correction, observation, or business-effective time. If recorded for technical
replica diagnostics, label them as sync metadata and never domain evidence.
The manually refreshed `pivot` schema may be stale and must not override current
`public` evidence.

Within `public`, `events` and `tall_canonical` are transformation products of
`data_submission`. Event creation/update timestamps can reflect transformation
replay or backfill. Treat `data_submission.created_date` and
`data_submission.last_modified_date` as the server-recorded submission times;
do not substitute transformed event time for them.

## Container Operations

```bash
docker ps --filter name=datarun_meta_mirror_pg18
docker stop datarun_meta_mirror_pg18
docker start datarun_meta_mirror_pg18
```

When host `psql` is unavailable, run versioned SQL through the container:

```bash
docker exec -i datarun_meta_mirror_pg18 \
  psql -v ON_ERROR_STOP=1 -U postgres -d datarun_meta \
  < path/to/versioned.sql
```

## Working Rules

1. Repository SQL and contracts remain the durable source of changes.
2. Read-only assessments use `BEGIN TRANSACTION READ ONLY` and `ROLLBACK`.
3. Later authorized builds, checks, and deletes are performed on the isolated
   mirror first.
4. A local build result is labeled `validated_on_local_mirror`; it is not
   labeled `applied_remote` or `production_replayed`.
5. Every local mutation must be reproducible from committed, reviewed SQL. Do
   not use one-off manual DDL/DML as the durable implementation path.
6. Record the mirror database identity, PostgreSQL version, run time, script
   commit, result counts, and the current platform-created/modified range in
   provenance. Replica sync metadata may be recorded separately but is not
   domain chronology.
7. Keep source-data changes out of the analytics modeling workflow unless a
   separately authorized source-correction task requires them.
8. Destructive/local cleanup SQL follows the same accepted contract and review
   requirements as remote cleanup.
9. Do not classify source-row growth after an analytics build as a defect by
   itself. Assess whether derived objects satisfy their declared refresh SLA or
   as-of contract; if no such contract exists, record a freshness/readiness gap.

## Remote Deployment Checkpoint

When remote connectivity returns, applying local work remotely is a separate
controlled checkpoint:

```text
confirm remote identity and freshness
-> compare required source/reference assumptions with the local evidence
-> review the committed SQL and dependency order
-> apply builds/deletes in the accepted order
-> run checks and row reconciliations remotely
-> compare local and remote results
-> update provenance with remote timestamps and counts
-> commit the deployment/replay standing if documentation changed
```

Do not assume exact row-count equality when either local or remote replica state
advanced after the comparison snapshot. Distinguish expected source growth
from contract/check failures. Record platform-created/modified ranges and
materialization times; keep any sync diagnostics explicitly non-domain.

Superset changes remain separate from database deployment. Before any Superset
work, follow the repository MCP enablement/playbook documents required by
[`AGENTS.md`](../../../../AGENTS.md).
