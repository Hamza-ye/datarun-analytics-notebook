# LSM Four-Surface Refresh Acceptance

Date: 2026-07-26

Environment: `postgresql.lab / datarun_meta` and live Superset

## Accepted Boundary

The operational refresh door now refreshes only these finalized materialized
surfaces, in dependency order:

```text
lsm_field_event_fact
lsm_supervision_event_fact
lsm_field_intervention_selection
lsm_village_workday_status
```

The four owning build scripts remain installation/schema-migration paths.
Routine operation uses in-place concurrent refresh through
[`scripts/11_refresh_lsm_serving_projections.sql`](../scripts/11_refresh_lsm_serving_projections.sql). Other installed LSM
materialized views and regular views were not rebuilt or removed.

## Remote Result

The current LSM target list was first refreshed concurrently through
[`upstream/12_refresh_ref_core_target_list.sql`](../../../upstream/12_refresh_ref_core_target_list.sql). Its current-live membership
became 9,133 eligible assignments across 8,971 target locations.

The four-surface refresh then completed with:

| surface | rows | preserved OID |
| --- | ---: | ---: |
| `lsm_field_event_fact` | 18,392 | 1,608,424 |
| `lsm_supervision_event_fact` | 735 | 1,871,687 |
| `lsm_field_intervention_selection` | 7,826 | 1,638,422 |
| `lsm_village_workday_status` | 54,798 | 1,638,542 |

Every surface retained a valid unconditional unique index for concurrent
refresh. The `lsm_work` schema still contained 13 materialized views and 34
regular views after the run. Analyze timestamps on all nine excluded
materialized views remained unchanged.

All blocking findings in checks 23, 34, 27, and 25 were zero. Check 23 also
reported one non-blocking source contradiction: submission `grvoErmJDNz`
answers false for source presence at its root while retaining one child
inspection. Both submitted statements remain visible; the serving fact does
not rewrite either value.

The intervention-selection check no longer compares against the excluded
legacy intervention-category dashboard materialization. Its active grain,
selection conservation, owning-event dimensions, labels, and measure-column
checks remain blocking.

## BI Read-Only Acceptance

The live Superset checks passed for:

- datasets 200–202 and their target, event, and intervention queries; and
- dataset 204 and its workday-output, supporting-party, and person-dimension
  queries.

No Superset asset, dataset, chart, dashboard, or filter was changed.
