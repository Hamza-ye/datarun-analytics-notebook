# LSM 2026 Operational Analytics Work Sequence

Date: 2026-07-15

Status: active execution sequence for the July 2026 LSM activity.

## Goal

Deliver a source-traceable operational dashboard that lets management and M&E
track LSM work progress and team performance from the first production sync,
compare observed work with a valid planned-scope question where available, and
see the responsible supervisor and field team so they can give feedback through
their normal communication channels.

The dashboard must work before every form has production data. Configured forms
with no observations must show a truthful zero state rather than fail or
disappear.

## Fixed Source Boundary

```text
project_uid  = LHE9ACwYBAH
activity_uid = GipTtuKF85W

field template              = Eelt7ZePvz0
supervision template        = QIMwgBqVsqW
larvicide movement template = gGyX1CVnOaw
outdoor entomology template = Ls9TW9eSlYH
indoor entomology template  = ONIaOpzoYAe
```

Use the accepted Step 0 topology profile as dated source/configuration evidence.
Use `ref_core.activity_template_scope` for activity/template eligibility and
`ref_core.relationship` for generic assignment scope.

The current activity UID and current template-version canonical fields define
the live analytical contract. Previous LSM activities and older compatible form
versions may be profiled as evidence for value shapes, repeat cardinality,
missingness, candidate metrics, and chart behavior. They must not enter the
current activity's facts, scope, denominators, or dashboard totals and must not
override a current field definition.

## Execution Protocol

Work in the sequence below and continue automatically after a step passes its
checks. Complete all safe work before pausing.

Pause only when:

1. investigation cannot settle a semantic question required by the next
   calculation;
2. investigation produces material selection choices or alternatives for the
   user;
3. a source or contract invariant fails and cannot be resolved safely from the
   available surfaces;
4. a shared reference change has materially different viable designs; or
5. target database or Superset access blocks further useful work.

Do not pause because production rows are not yet available, a configured form
has zero rows, counts have advanced, or a warning can remain visible with an
explicit quality status. Do not add routine review/approval checkpoints between
contract, SQL, deployment, dataset, chart, and dashboard work.

The expected user pause is after the bounded metric investigation in Step 1.
Present recommended metrics and only the unresolved selections that evidence
cannot settle. Once selected here, encode them in the owning contracts and
continue with landing work.

## Authority And Artifact Homes

- Durable LSM analytical rules: `activities/lsm/contracts/`.
- Dated evidence and execution results: `activities/lsm/provenance/`.
- Replayable profile/build/check SQL: `activities/lsm/scripts/`.
- Dashboard specification and saved-asset traceability:
  `activities/lsm/dashboards/`.
- Concise activity routing: `activities/lsm/README.md`.
- Work-schema disposition:
  `upstream/WORK_SCHEMA_DISPOSITION_AUDIT.md` and
  `upstream/03_check_work_schema_disposition.sql`.
- Shared reference behavior: the owning upstream contract, build, check, and
  checkpoint files.

Current counts and timestamps belong in dated provenance or live surfaces, not
durable contracts or the README.

## Step 0 - Preflight

Read the repository and upstream authorities in their declared order, the LSM
brief, Step 0 profile, this sequence, and the Superset operating instructions.
Inspect `git status` and preserve unrelated work.

Run a read-only target smoke check that confirms:

- target database identity and timestamp;
- unique project/activity/template UID resolution;
- `ref_core.activity_template_scope` contains all five expected eligible
  template pairs;
- active assignment targets still resolve internal ID to org-unit UID; and
- active submission/event/tall joins remain structurally valid.

Continue on ordinary source advancement. Pause only for a structural conflict
with the accepted source boundary.

## Step 1 - Investigate And Select The Useful Metric Set

Create:

```text
activities/lsm/scripts/01_profile_lsm_2026_observed_source.sql
activities/lsm/scripts/02_profile_lsm_2026_metric_candidates.sql
activities/lsm/provenance/lsm001_metric_selection_assessment_<YYYY-MM-DD>.md
```

Run read-only against the intended target. Use current metadata first, current
training/test rows as structural evidence, and previous campaigns using the same
template UIDs or compatible canonical paths as comparison evidence only.

### Source investigation

Profile:

- current-version canonical IDs/paths, data and semantic types, repeat parents,
  option sets, reference types, labels, and current-version coverage;
- root and detail event families for field work, supervision, larvicide
  journal, indoor entomology, and outdoor entomology;
- active submission/event/value conservation and duplicate keys;
- work-day and source-date fields;
- Team/Option/OrgUnit reference resolution;
- assignment, target, managed-team, supervisor, and geography axes;
- production/training classification candidates;
- current versus go-live-snapshot planned-scope choices;
- field inspection, treatment, intervention, quantity, and status values;
- supervisor team-summary values and relationship to direct field reporting;
- larvicide product, unit, movement, opening, delivered, consumed, returned,
  remaining, and closing values; and
- indoor/outdoor entomology measures and possible pre/post evidence.

### Metric research

Research the most useful and actionable metrics for this activity, including:

- source and dashboard freshness;
- configuration/readiness by team, supervisor, form, and target;
- submissions by work day, form, team, supervisor, target, and geography;
- distinct targets worked and cumulative progress against a valid named scope;
- field breeding-source workload and accepted inspection/treatment/intervention
  outputs;
- field-team pace, output, timeliness, repeat/detail quality, and data-quality
  signals at aggregation-safe grains;
- supervisor reporting and selected-team progress, kept separate from direct
  field truth unless a reconciliation rule is selected;
- larvicide reported quantities and consistency signals, keeping raw product/
  unit contexts separate until conversion and inventory rules are selected;
- indoor/outdoor entomology activity and comparison candidates; and
- team/supervisor views that help management and M&E identify who needs normal
  operational feedback.

For every candidate metric record:

```text
management/M&E question
business value and action it supports
source fields and current template version
grain and key
numerator and denominator, if any
time/work-day rule
aggregation rule
zero/missing/correction behavior
quality and exclusion behavior
drill-through lineage
whether it is safe for Day 1
alternatives and tradeoffs
recommendation
```

Do not manufacture performance thresholds merely to label teams. Prefer clear
progress, pace, timeliness, workload, outcome, and data-quality measures. If a
threshold or comparison is useful, explain its operational purpose and evidence
instead of making it a recurring selection gate.

### Selection pause

Before pausing, complete the evidence document and recommend:

1. a compact Day-1 metric set;
2. optional next metrics that add material value;
3. the production/training rule;
4. current live scope versus go-live snapshot for cumulative progress;
5. daily versus cumulative target expectation;
6. any field or supervision interpretation that source evidence cannot settle;
7. any larvicide unit/inventory alternatives; and
8. the entomology pre/post rule or a specific evidence path to settle it.

Ask the user only about the remaining choices. After the user selects or
clarifies them, update the dated decision evidence and continue. Do not create a
second generic metric-selection gate later.

## Step 2 - Land The Owning Contracts

Create:

```text
activities/lsm/contracts/LSM_2026_OPERATIONAL_ANALYTICS_CONTRACT.md
activities/lsm/contracts/LSM_OBSERVED_LAYER_CONTRACT.md
```

Create narrower product/inventory or entomology contracts only when their rules
cannot live cleanly in the operational analytics contract.

The operational contract must define the selected questions, metrics, grains,
time rules, axes, denominators, zero states, quality behavior, drill-through,
dashboard composition, and explicit non-goals.

The observed contract must define the five template UID selectors, active-data
filters, metadata/value precedence, submission/value/detail grains, repeat and
reference behavior, production classification, recorded context, current-
version behavior, older-version lineage, zero-row behavior, and dependencies.

Verification:

- every selected metric maps to accepted source/reference inputs;
- observed, planned-scope, authority, product, inventory, metric, and BI
  responsibilities remain separate;
- previous campaigns remain evidence only;
- current-version fields own the live model; and
- contracts contain durable rules rather than current counts.

Continue directly to reference composition and implementation.

## Step 3 - Complete The Required Reference Composition

Use existing generic surfaces first:

- `ref_core.activity_template_scope` for eligibility;
- `ref_core.relationship` / `assignment_scope` for assignment relationships;
- recorded submission context for source lineage; and
- current managed-team links as explicitly current projection context.

Add a shared reference change only when the selected metrics need it:

- promote managed-team selectability into a generic relationship if a reusable
  planned relationship consumer requires it;
- add a named `ref_core.target_list` membership for a selected denominator
  question; and
- add an explicit go-live snapshot mechanism if management needs a stable
  campaign denominator while assignments can change.

Do not create `lsm_work.lsm_operational_scope`. If two materially different
reference designs remain after investigation, present the alternatives and
pause once. Otherwise patch the owning upstream SQL/docs/checks and continue.

## Step 4 - Build The Zero-Row-Safe LSM Foundation

Create:

```text
activities/lsm/scripts/03_build_lsm_observed_and_readiness.sql
activities/lsm/scripts/04_check_lsm_observed_and_readiness.sql
activities/lsm/provenance/lsm002_observed_and_readiness_build_<YYYY-MM-DD>.md
```

Create `lsm_work` and these candidate surfaces:

| surface | lane | grain |
| --- | --- | --- |
| `lsm_work.lsm_scope_readiness_projection` | `domain_projection_candidate` | one eligible assignment + template |
| `lsm_work.lsm_observed_submission` | `observed_work_candidate` | one active submission UID |
| `lsm_work.lsm_observed_value` | `observed_work_candidate` | one active submission + canonical element + instance |
| `lsm_work.lsm_field_work_observed_detail` | `observed_work_candidate` | one breeding-source detail event |
| `lsm_work.lsm_supervision_observed_detail` | `observed_work_candidate` | one supervision detail event |
| `lsm_work.lsm_larvicide_movement_observed_detail` | `observed_work_candidate` | one larvicide journal event |
| `lsm_work.lsm_entomology_observed_detail` | `observed_work_candidate` | one indoor/outdoor detail event and repeat family |

Use metadata + active `data_submission` + active `events` +
`tall_canonical`. Preserve all platform lineage, current-version field identity,
recorded assignment/team/target context, reference UIDs/types, typed/raw values,
workday, dates, and production classification. Keep no-detail submissions and
valid zero-row interfaces.

The readiness projection consumes accepted reference/source scope and labels
its current/snapshot time perspective. It does not create new authority.

Checks must prove dynamic source conservation, declared-key uniqueness,
repeat/event integrity, zero-row behavior, unresolved visibility, current versus
recorded separation, and dependency isolation from pivots, raw JSON as the
durable path, other work schemas, and removal-bound objects.

## Step 5 - Build Authority, Metric, And Quality Surfaces

Create:

```text
activities/lsm/scripts/05_build_lsm_authority_projections.sql
activities/lsm/scripts/06_check_lsm_authority_projections.sql
activities/lsm/scripts/07_build_lsm_operational_metrics.sql
activities/lsm/scripts/08_check_lsm_operational_metrics.sql
activities/lsm/provenance/lsm003_operational_metric_build_<YYYY-MM-DD>.md
```

Build row-conserving authority projections for field, supervision, larvicide,
and entomology details. Keep recorded/current assignment, submitting/selected
team, selected/managed relationship, operational responsibility, and
administrative geography distinct.

Build the selected metric set. Default dashboard-serving surfaces are:

```text
lsm_work.lsm_submission_status_workday
lsm_work.lsm_field_progress_workday
lsm_work.lsm_supervision_progress_workday
lsm_work.lsm_larvicide_reported_workday
lsm_work.lsm_entomology_observation_summary
lsm_work.lsm_data_quality_issue
```

Adjust names or split surfaces only when the selected grain requires it. Raw
larvicide components remain separate from product conversion/inventory until
their contract is selected. Supervisor reports remain separate from field truth
unless a reconciliation rule is selected. Entomology phase remains explicit.

Checks must prove row conservation, aggregation safety, denominator integrity,
zero-state behavior, quality visibility, and reconciliation independently by
target governorate, target district, operational supervisor, and field team.

## Step 6 - Close Database Governance And Deploy

In the same implementation pass:

- classify every live `lsm_work` object in the work-schema disposition
  authority/check;
- align object names, lanes, SQL comments, DB comments, contracts, checks, and
  README routing;
- run local syntax/representative checks when useful without refreshing the
  mirror;
- run a read-only target preflight;
- apply the tracked builds to remote `datarun_meta`;
- run targeted and global checks on the target; and
- record target timestamp, source/object counts, issue counts, and exact scripts
  in dated provenance.

Continue to BI when checks pass. Do not wait for nonzero production rows.

## Step 7 - Specify And Land Superset Assets

Create:

```text
activities/lsm/dashboards/README.md
activities/lsm/dashboards/LSM_2026_OPERATIONAL_DASHBOARD_SPEC.md
activities/lsm/dashboards/MCP_WORK_REGISTRY.md
```

Dashboard title:

```text
LSM July 2026 - Daily Operations
```

The specification must map the selected metrics into these sections:

1. freshness and readiness;
2. daily observed operations;
3. field progress and performance;
4. supervision;
5. larvicide reporting/inventory where selected;
6. entomology;
7. team/supervisor progress for normal management feedback; and
8. data quality and source drill-through.

Filters should include production classification, workday, source date,
governorate, district, supervisor, field team, target, template, and quality
status where applicable.

Follow the repository Superset workflow:

1. check MCP health and inspect existing assets;
2. confirm the active `datarun_meta` database connection;
3. create virtual datasets over checked `lsm_work` surfaces;
4. add complete column descriptions, datetime configuration, and reusable
   metrics through the scoped metadata workflow;
5. obtain chart-type schemas and generate previews;
6. reconcile preview data to checked SQL and verify zero states;
7. save named charts that match the specification;
8. create and arrange the dashboard;
9. configure supported filters and a visible freshness indicator; and
10. record every saved dataset/chart/dashboard ID or UUID in the LSM registry.

Do not wait for production rows. Use readiness data, segregated training/test
rows, schemas, and SQL fixtures to validate empty and non-empty chart behavior.

## Step 8 - Validate The First Production Sync

Create:

```text
activities/lsm/scripts/09_check_lsm_first_production_sync.sql
activities/lsm/provenance/lsm004_first_production_sync_<YYYY-MM-DD>.md
```

On the first owner-recognized production sync, verify classification,
submission/event/value/repeat conservation, references, current version,
workday/date, recorded/current context, each metric grain, dataset visibility,
chart totals, filters, drill-through, and freshness.

If a new value exposes a semantic ambiguity, retain it visibly with a warning,
complete unaffected checks, and ask only the narrow question that cannot be
settled from the surface.

## Step 9 - Operate Day 1 Through Closeout

Run a replayable daily check for freshness, conservation, new versions/fields/
options, classification, scope changes, unresolved references, corrections,
metric reconciliation, and dashboard reconciliation.

After each completed canonical source advance, run the tracked exact serving
refresh before the daily check. The refresh applies only to the materialized
quality serving projection; ordinary operational views see committed source
changes directly, and the insert-once go-live snapshot remains stable.
Use the repository-owned source-advance controller for routine operation so
hourly campaign syncs and six-hour normal syncs do not require a hardcoded
campaign-length switch or redundant materialization.

At end of Day 1, review the selected progress/performance metrics with M&E and
management using real data. Treat this as calibration of already-landed work,
not a reason to restart the architecture. Patch only the owning contract,
build/check, dataset metadata, or chart when evidence changes a rule.

Before closeout, land any selected mature larvicide inventory/reconciliation and
entomology pre/post surfaces under their own rules, then update datasets and
charts through the same preview/check/registry sequence.

## Completion

The sequence is complete when the remote `lsm_work` path, selected metrics,
Superset datasets/charts/dashboard, first-production validation, daily checks,
and saved-asset registry are all live and mutually consistent; every unresolved
item is visible and narrowly owned; and management/M&E can use team/supervisor
progress views for normal operational feedback from Day 1 through closeout.
