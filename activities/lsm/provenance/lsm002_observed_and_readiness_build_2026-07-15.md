# LSM 2026 Observed And Readiness Build

Date: 2026-07-15

Status: validated on local mirror; remote replay pending

## Purpose And Boundary

This checkpoint records the first checked `lsm_work` foundation for July 2026
LSM operations. It covers source-faithful observed submissions, canonical
values, role-specific detail projections, and zero-row-safe assignment/form
readiness. It does not yet contain authority reconciliations, operational
metric aggregates, remote deployment, or Superset assets.

The implementation is commit `c938d30` and consists of:

- [`activities/lsm/scripts/03_build_lsm_observed_and_readiness.sql`](../scripts/03_build_lsm_observed_and_readiness.sql); and
- [`activities/lsm/scripts/04_check_lsm_observed_and_readiness.sql`](../scripts/04_check_lsm_observed_and_readiness.sql).

## Execution

The scripts were run on 2026-07-15 at approximately 06:25 Asia/Riyadh against
the owner-authorized disposable local mirror:

```text
container: datarun_meta_mirror_pg18
database:  datarun_meta
user:      postgres
engine:    PostgreSQL 18 mirror container
standing:  validated_on_local_mirror
```

The mirror was not refreshed and no freshness comparison was performed. The
execution sequence was:

1. remove only the build script's outer transaction markers, execute all DDL
   inside an explicit transaction, and roll it back;
2. replay the unchanged tracked build and commit it locally; and
3. execute the tracked check, whose temporary result table and reporting state
   are rolled back after its assertion block.

The first check execution correctly rejected two base-table `SELECT *`
dependencies because PostgreSQL expanded technical replication/transformation
columns into the view definitions. The build was narrowed to explicit source
columns and replayed. The final execution passed every blocking invariant.

## Final Local Standing

Seven views are live in local `lsm_work`:

| surface | rows | standing |
| --- | ---: | --- |
| `lsm_observed_submission` | 43 | source-conserved |
| `lsm_observed_value` | 976 | source-conserved and unique canonical grain |
| `lsm_field_work_observed_detail` | 6 | detail-event conserved |
| `lsm_supervision_observed_detail` | 0 | valid Day-1 zero state |
| `lsm_larvicide_movement_observed_detail` | 0 | valid Day-1 zero state |
| `lsm_entomology_observed_detail` | 45 | 27 indoor and 18 outdoor details |
| `lsm_scope_readiness_projection` | 9,099 | zero-row-safe current assignment/form scope |

The 43 active submissions reconcile to 94 active events, including 43 roots
and 51 details, and to 976 canonical values. No submission, canonical value,
detail event, or readiness-grain duplicate was found. No active-submission
canonical value was orphaned from its active event.

Production classification at this checkpoint is:

| role | classification | phase | submissions |
| --- | --- | --- | ---: |
| field work | `training_test` | `not_applicable` | 6 |
| indoor entomology | `production` | `pre_campaign` | 25 |
| outdoor entomology | `production` | `pre_campaign` | 12 |

The accepted entomology baseline is therefore visible as 37 production
submissions. It is not treated as a closed final count: later-arriving active
submissions whose selected source date falls inside the accepted baseline
window join the same phase on rebuild.

## Readiness And Scope

The readiness surface contains 8,971 eligible field assignment/form rows and
128 eligible non-field rows. Every configured role has a queryable interface
before production observations arrive. Supervision and larvicide movement each
have ten `not_yet_observed` readiness rows rather than disappearing.

All 8,971 current field assignments resolve to the current live target list and
the captured go-live snapshot at this checkpoint. Their insert-once snapshot
capture timestamp is uniform. Snapshot/live membership remains separately
labelled so later additions and removals can be exposed without changing the
stable headline denominator.

## Operational Time And Dependency Result

Submission creation, form start/finish, and the team-selected workday/source
date are the only operational-time inputs in this layer. The final checks found
zero output columns and zero view-definition uses of Airbyte extraction fields
or event/tall transformation timestamps.

Dependencies are limited to the accepted `public` canonical source/metadata
tables, `ref_core.activity_template_scope`, `ref_core.relationship`,
`ref_core.target_list`, and lower `lsm_work` views. No pivot, previous-activity
fact, other work schema, raw submission JSON path, or removal-bound object is a
dependency.

## Visible Warnings

Five observed submission rows carry `valid_with_warning` because they use
field form version 34 rather than current version 36. These are part of the six
field training/test submissions and remain available for lineage and quality
review. They do not enter production metrics. Readiness contains zero warning
or unresolved rows at this checkpoint.

## Next Checkpoint

Build and check the authority, metric, and quality surfaces from this
foundation. Then register all live `lsm_work` objects in the shared work-schema
disposition authority before remote replay. Remote counts may advance normally;
the same dynamic checks, rather than these evidence counts, determine whether
the replay passes.
