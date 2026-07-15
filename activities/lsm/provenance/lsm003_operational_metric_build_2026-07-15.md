# LSM 2026 Operational Metric Build

Date: 2026-07-15

Status: validated on local mirror; governance registration and remote replay
pending

## Purpose And Boundary

This checkpoint records the checked authority, operational metric, and visible
data-quality surfaces for July 2026 LSM operations. The surfaces are usable
before field, supervision, or larvicide production observations arrive. They
do not yet record shared work-schema disposition, remote deployment, Superset
assets, or first-production reconciliation.

The implementation checkpoints are:

- `e333f74`, which adds the field, supervision, larvicide, and entomology
  authority projections and their checks; and
- `b4be39f`, which adds the six dashboard-serving metric/quality views and
  their acceptance suite.

The replayable files are:

```text
activities/lsm/scripts/05_build_lsm_authority_projections.sql
activities/lsm/scripts/06_check_lsm_authority_projections.sql
activities/lsm/scripts/07_build_lsm_operational_metrics.sql
activities/lsm/scripts/08_check_lsm_operational_metrics.sql
```

## Execution

The final scripts were run on 2026-07-15 at approximately 07:20 Asia/Riyadh
against the owner-authorized disposable local mirror:

```text
container: datarun_meta_mirror_pg18
database:  datarun_meta
user:      postgres
engine:    PostgreSQL 18.4 mirror container
standing:  validated_on_local_mirror
```

The mirror was not refreshed and no freshness comparison was performed. The
metric build was first executed inside an explicit rollback-only transaction,
then applied unchanged. The acceptance script materialized temporary check
inputs, asserted its invariants, reported current evidence, and rolled its
temporary state back.

## Final Local Standing

The authority projections retain one row per observed role-specific detail:

| authority surface | rows | standing |
| --- | ---: | --- |
| `lsm_field_authority_projection` | 6 | conserved; warnings remain visible |
| `lsm_supervision_authority_projection` | 0 | valid zero-row interface |
| `lsm_larvicide_authority_projection` | 0 | valid zero-row interface |
| `lsm_entomology_authority_projection` | 45 | conserved and valid |

The dashboard-serving surfaces contain:

| surface | rows | current role |
| --- | ---: | --- |
| `lsm_submission_status_workday` | 642 | form/team/workday readiness and reporting state |
| `lsm_field_progress_workday` | 606 | field team/geography/workday snapshot and live progress |
| `lsm_supervision_progress_workday` | 522 | supervisor/managed-team/workday reconciliation |
| `lsm_larvicide_reported_workday` | 522 | zero-safe native and normalized product quantities |
| `lsm_entomology_observation_summary` | 21 | explicit baseline/current entomology groups |
| `lsm_data_quality_issue` | 14 | one open issue code plus affected lineage key |

These counts are evidence, not acceptance thresholds. The dynamic checks are
the acceptance authority when source rows, assignments, teams, targets,
workdays, or form metadata advance.

## Day-1 And Scope Behavior

All 606 field rows, 522 supervision rows, 522 larvicide rows, and 642
submission-status rows currently report `not_yet_observed`. They are present
because current readiness or managed-team relationships are crossed with the
six current workday options; no production observation is manufactured.

Each workday exposes 8,971 go-live snapshot targets and 8,971 current live
targets across 101 field team/geography groups. Snapshot and live membership,
daily counts, and cumulative counts remain separate. Future live-scope changes
therefore do not silently rewrite the stable headline denominator.

Supervision keeps the source-reported cumulative ratio, the independently
derived covered ratio, and direct field progress separate. Deterministic latest
report selection uses selected source date, form finish time, submission
creation time, submission UID, and detail event ID. No Airbyte or event/tall
technical time participates.

Larvicide reporting exposes native values beside accepted normalized values:
limitor gram/kilogram normalize to grams and temphos millilitre/litre normalize
to millilitres. The surface provides field-level consistency diagnostics and
makes no inventory-balance claim.

## Entomology Baseline Evidence

The 21 entomology groups reconcile to all 37 official pre-campaign visits and
45 details: 31 habitat details and 14 adult-classification details. Current
reported totals include 33 breeding habitats, 59 indoor habitats explored,
zero indoor habitats reported positive, 53 adults collected, and one outdoor
larval-positive detail. These are raw baseline observations, not a causal or
pre/post effect claim, and later qualifying baseline submissions join on
rebuild.

## Checks And Visible Issues

The authority suite passed all 18 blocking invariants. The operational suite
passed all 22 blocking invariants covering objects, keys, dependencies,
zero-state axes, aggregation-safe counts, snapshot/positivity ratios,
cumulative monotonicity, supervision latest selection and reconciliation,
larvicide normalization, entomology relationships, quality lineage, and the
operational-time boundary.

Fourteen current issues remain deliberately visible and non-blocking:

| issue | count | severity |
| --- | ---: | --- |
| duplicate team/target/form/workday production observations | 7 | warning |
| field root/detail consistency contradictions | 2 | warning |
| noncurrent template version submissions | 5 | warning |

There are no current unresolved issues. Warnings do not remove otherwise valid
rows and are not blended into a performance score.

## Next Checkpoint

Register every live `lsm_work` object in the shared work-schema disposition
authority and check. Then run the read-only remote preflight, replay the tracked
builds on remote `datarun_meta`, execute targeted and global checks, and append
remote evidence to a dated deployment checkpoint before creating Superset
assets.
