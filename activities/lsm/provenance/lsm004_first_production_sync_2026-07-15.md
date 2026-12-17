# LSM 2026 First Production Sync

Date: 2026-07-15

Status: first operational production recognized; database reconciliation and
Superset draft validation passed

## Confirmed Production Boundary

Operations confirmed that activity start/end values are campaign dates; the
stored time component is not an operational boundary. Classification uses
`activity.start_date::date`.

- warehouse opening and closing balances recorded before 15 July are official;
- warehouse/field-team movements and field-team work start on 15 July;
- supervision follows the 15 July field-operations boundary;
- pre-campaign entomology before 15 July remains official baseline evidence;
- late reports use their form role and selected source/workday context rather
  than being rejected because they arrived later; and
- `last_modified_date` and Airbyte/event/tall times never change classification.

## Recognized First Production

The remote check recognized two official larvicide opening submissions:

| submission | submission creation | reported opening | normalized value | movement standing |
| --- | --- | ---: | ---: | --- |
| `GULNMwayfqu` | 2026-07-14 19:31:26 | 39 kg Limitor | 39,000 g | official warehouse opening; selected team not applicable |
| `LMbjncj7hEn` | 2026-07-15 09:18:39 | 45 kg Limitor | 45,000 g | official warehouse opening; selected team not applicable |

These are reported warehouse snapshots, not a reconciled inventory balance or
custody ledger. They remain separate from later team-directed journal/return
movements.

## Remote Check Result

[`09_check_lsm_first_production_sync.sql`](../scripts/09_check_lsm_first_production_sync.sql) reported:

```text
first_production_status             operational_production_present
field production submissions       0
supervision production submissions 0
larvicide production submissions   2
entomology production submissions  37
```

All 15 database blocking invariants passed, including form-specific boundary
classification, movement-detail classification, selected workday, recorded
context, authority/metric reconciliation, entomology visit conservation, and
continued zero-state visibility. The daily operations suite also passed all
nine structural blocking checks. Fourteen pre-existing warnings remain visible
and none affects the two official warehouse rows.

## Superset Standing

The saved dashboard is `LSM July 2026 - Daily Operations` (ID `194`,
unpublished). Dataset/chart/dashboard ownership is assigned to `admin`. The
dashboard preserves native and normalized larvicide values and labels the
surface as reported quantities rather than inventory balance.

R02 chart-data validation returned the two observed Day-1 reporting teams.
After the remote PostgreSQL service recovered, the saved dashboard validator
and representative chart-data queries passed. L01 returned the two official
opening submissions as 84 kg Limitor and 84,000 normalized grams. Q02's exact
raw-lineage table remains in place. The one-time overwrite-save for chart `633`
is an external registry handoff, not an instruction panel in the dashboard.

## Runtime Stabilization Standing

Whole-dashboard runtime acceptance is paused. The PostgreSQL host experienced
global OOM kills at `15:33:48` and `16:11:56` UTC. In both events PostgreSQL
recorded the killed backend as Q02's raw query over
`lsm_work.lsm_data_quality_issue`; kernel evidence also showed several other
concurrent PostgreSQL backends using roughly 240–900 MiB each. Superset's web
pod stayed ready, did not restart during either event, and returned datasource
EOF/recovery/refused errors only after PostgreSQL failed.

The datasource host has 6.8 GiB RAM and no swap. Its filesystem has 103 GiB
free, WAL occupies about 801 MiB, archive-status has no backlog, no replication
slot exists, and the kernel reports no disk or filesystem error. No
Airbyte-related PostgreSQL log entry appears on 15 July. The operator's forced
stop/kill commands followed the first OOM and were recovery attempts, not its
initiator; the independent second OOM confirms the failure can recur after a
clean recovery.

The app-context Python scripts changed Superset metadata only; they did not
change pod resources or runtime settings. A live-count validator can add an
independent datasource query stream, so it remains explicit opt-in and must not
run during browser-load profiling.

Cost-only profiling found that Q02 expanded to 1,577 plan nodes, 3,504 JIT
functions, and about 352 MiB of planning memory. An isolated live probe reached
the deliberate 55-second statement timeout with a 1.24 GB PostgreSQL service
peak; PostgreSQL remained active and released the query memory. The exact issue
calculation is now internal view `lsm_data_quality_issue_source`, while the
unchanged public `lsm_data_quality_issue` name is its materialized serving
projection. The transactional first build completed in 65 seconds with a 1.27
GB service peak. All 14 issue keys remained unique and the exact Q02 raw-column
query then returned all 14 rows in 261 ms without a measurable memory increase.

The quality projection is refreshed concurrently through tracked script
[`11_refresh_lsm_serving_projections.sql`](../scripts/11_refresh_lsm_serving_projections.sql), retaining the last successful rows
until the replacement completes. No dataset column, grain, semantic, chart
type, Superset/PostgreSQL resource, timeout, cache, or async setting changed.
The tracked dashboard layout now defers inactive sections through native tabs;
its deployment evidence is recorded in the next Superset checkpoint.
