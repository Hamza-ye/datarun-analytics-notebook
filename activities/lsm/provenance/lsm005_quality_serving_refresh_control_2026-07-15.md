# LSM 2026 Quality Serving Refresh Control

Date: 2026-07-15

Status: exact quality serving projection and automatic source-advance refresh
control deployed on `postgresql.lab`

## Deployed Boundary

`lsm_work.lsm_data_quality_issue` remains the public Superset surface with its
existing columns, stable issue key, one-issue-code-plus-lineage grain, and
visible diagnostic semantics. It is now the exact materialized projection of
internal calculation view `lsm_work.lsm_data_quality_issue_source`.

Only this LSM surface needs a submission-data refresh. The other six Superset
datasets read ordinary views and see committed canonical source changes on
their next query. Stable go-live snapshot membership remains insert-once, and
shared materialized reference authority stays under its owning reference
workflow.

## Refresh Control

Repository commit `eb2eaf7` owns:

- the relevant canonical source signature query;
- the ten-minute sync-settle guard;
- the exact concurrent refresh command;
- the source-unchanged skip state;
- the systemd service/timer; and
- the replayable target installer.

The timer checks every 15 minutes. It therefore follows advancing hourly
campaign syncs and six-hour normal syncs without hardcoding campaign duration.
Airbyte extraction metadata is private control input only; it is not exposed
as dashboard time, freshness, ordering, or a metric tie-breaker.

## Target Acceptance

The read-only source signature completed in 89 ms and returned one private
two-field control row. The committed timer installed as enabled/active and the
first service run completed successfully. Its state file is owned by
`postgres:postgres`, mode `0600`, and contains only the last successfully
applied signature. An immediate second run returned `status=unchanged`, proving
that an unchanged sync does not repeat the expensive refresh.

After acceptance, PostgreSQL remained active/running with a successful service
result and approximately 598 MiB current memory. No PostgreSQL or Superset
resource, timeout, cache, async-query, or secret setting changed.

Repository commit `e35b4ae` owns the serving conversion and exact refresh SQL.
Its controlled acceptance retained 14/14 unique issue rows; Q02 returned all
14 raw-lineage rows in 261 ms instead of reaching the prior 55-second timeout.
