# LSM 2026 Serving-Surface Runtime

Date: 2026-07-15

Status: six exact materialized serving surfaces deployed and refresh-validated;
repeat browser acceptance pending

## Browser Evidence

The first review of dashboard `194` proved that native tabs deferred inactive
charts. The default readiness charts completed, and later tab selections sent
only their owning chart requests. Native-filter option queries still traversed
all compatible live calculation views, however, and individual chart/filter
requests took roughly 40–70 seconds. The entomology summary table continued for
more than 72 seconds after browser closure and was canceled by its observed
backend PID. PostgreSQL stayed active and returned from roughly 1.08 GB to 638
MiB current service memory after the orphan was canceled.

This evidence made tabs plus a quality-only serving projection insufficient.
Removing filters, weakening chart types, changing semantic grains, or raising
runtime resource/time limits was not selected.

## Exact Serving Conversion

The six contracted public Superset names are now populated materialized views
over internal calculation views carrying the same name plus `_source`:

- `lsm_submission_status_workday`: 642 rows / 642 stable keys;
- `lsm_field_progress_workday`: 606 / 606;
- `lsm_supervision_progress_workday`: 522 / 522;
- `lsm_larvicide_reported_workday`: 524 / 524;
- `lsm_entomology_observation_summary`: 21 / 21; and
- `lsm_data_quality_issue`: 14 / 14.

Every public object is populated, has one valid unique key index, and retains
its existing Superset SQL, dataset ID, columns, grain, metrics, filters, and
chart presentation. The transactional conversion completed in 116 seconds
with one backend, a 1.45 GB PostgreSQL service peak, and approximately 703 MiB
after completion.

## Refresh Acceptance

[`11_refresh_lsm_serving_projections.sql`](../scripts/11_refresh_lsm_serving_projections.sql) refreshes the six projections
concurrently and sequentially, so readers retain the last successful rows and
only one layered calculation consumes memory at a time. The controlled refresh
completed in 118 seconds with a 1.46 GB peak and approximately 715 MiB after
completion; all six row counts remained unchanged.

No PostgreSQL or Superset resource, timeout, cache, async-query, or secret
setting changed. Repeat browser review is the remaining runtime acceptance.
