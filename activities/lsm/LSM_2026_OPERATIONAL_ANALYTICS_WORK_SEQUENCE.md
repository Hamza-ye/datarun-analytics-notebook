# LSM 2026 Operational Analytics Work Sequence

Date: 2026-07-15

Status: active execution sequence for the July 2026 LSM activity. Steps 15
through 23 have landed and passed their recorded remote database and Superset
acceptance. Step 16's optional pace/behind-target classification remains
deferred until operations asks for it or supplies a pace rule.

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

- Durable LSM analytical rules: [`activities/lsm/contracts/`](contracts/).
- Dated evidence and execution results: [`activities/lsm/provenance/`](provenance/).
- Replayable profile/build/check SQL: [`activities/lsm/scripts/`](scripts/).
- Dashboard specification and saved-asset traceability:
  [`activities/lsm/dashboards/`](dashboards/).
- Concise activity routing: [`activities/lsm/README.md`](README.md).
- Work-schema disposition:
  [`upstream/WORK_SCHEMA_DISPOSITION_AUDIT.md`](../../upstream/WORK_SCHEMA_DISPOSITION_AUDIT.md) and
  [`upstream/03_check_work_schema_disposition.sql`](../../upstream/03_check_work_schema_disposition.sql).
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
refresh before the daily check. The seven public dashboard surfaces refresh
sequentially from their internal calculation views so one layered calculation
uses memory at a time; the insert-once go-live snapshot remains stable.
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

## Step 10 - Profile Follow-On Semantic Composition

Complete two read-only, replayable profiles before changing an LSM contract,
database object, dataset, filter, chart, or dashboard.

The metric-field compatibility profile must inventory only fields consumed by
the accepted LSM metrics across every observed template version. For each
field, compare canonical element ID/path, data and semantic type, repeat
parentage, option/reference meaning, unit meaning, cardinality, and downstream
contribution. Prove conservation from active submission through event and tall
canonical value into the owning detail and serving grain. A version-number
difference or an added/omitted unrelated field is not an incompatibility.

The filter and occupancy composition profile must establish:

- the exact already-implemented native-filter and chart cross-filter behavior,
  so follow-on work extends or corrects the saved dashboard rather than assumes
  a missing implementation;
- the exact meaning, value domain, and compatible chart scope of every current
  native filter across all seven LSM datasets;
- workday code, ordering, name, and derived-date equivalence across form
  families and observed versions;
- separate geography cardinality (`governorate -> district -> target` where
  the grain supports it) and current-responsibility cardinality
  (`operational supervisor -> field team`);
- zero/one/many governorates, districts, and targets per team and supervisor;
- overlap among reporting, field, selected, submitting, entomology, and
  supervisor team roles without treating overlap as authority to merge roles;
- larvicide rows whose selected field team is legitimately not applicable;
- zero/one/many active occupants per in-scope team-position, users occupying
  more than one team-position, blank/duplicate first names, login uniqueness,
  activation state, deterministic display-label candidates, and safe delimiter
  behavior for multi-occupant labels;
- every chart-emitted cross-filter dimension and the receiving charts for
  which the same role and identifier have the same meaning; and
- whether the installed Superset table visualization can emit and receive the
  accepted anchored-dimension cross-filters, including any configuration that
  is available only through app context or the web interface.

Use `ref_core.team_user_occupancy` and `ref_core.app_user` as current occupancy
and display enrichment. Team UID remains the operational persona/position key;
user UID remains account occupancy. Do not infer a primary occupant, duplicate
metric rows through a one-to-many join, expose email, or reinterpret current
occupancy as historical submitter identity. First name is required presentation
context. Carry app-user login in the dataset layer for lineage and
disambiguation, but do not place it in dashboard tables or filters by default.

Record one dated assessment with a recommended canonical field-role mapping,
filter compatibility matrix, cascade graph, occupant representation, and only
the alternatives that evidence cannot settle. Do not change live behavior in
this step.

Pause only if the profile finds:

1. a consumed field whose business meaning changed across observed versions;
2. a many-to-many hierarchy that requires a choice affecting metric grain;
3. multiple occupants where the source cannot support the requested person
   presentation without a representation choice; or
4. a requested global filter that requires a new target-grain fact rather than
   a row-preserving enrichment.

## Step 11 - Land Canonical, Filter, And Occupancy Contracts

Patch the owning LSM contracts and dashboard specification from the accepted
Step 10 evidence before changing SQL.

The contracts must declare:

- the canonical ID/path field-role mapping used by each metric and any narrowly
  required compatibility migration;
- one conformed native-filter definition per business axis: semantic
  perspective, stable selector, readable label, compatible dataset column,
  chart/tab scope, cascade parent, and null/not-applicable behavior;
- shared anchored dimensions apply across compatible charts even when those
  charts use different datasets; dataset identity is never the semantic scope;
- two independent default cascades: geographic `Governorate -> District` and
  current responsibility `Operational Supervisor -> Team`; no edge may
  cross those hierarchies without profiled authority;
- cascade direction follows the accepted dimension relationship, while filter
  panel ordering is a configurable presentation preference. Land and validate
  geography-first as the initial order, and prove that responsibility-first
  (starting with Operational Supervisor) can be selected later without a
  database or metric-semantic change;
- Workday as the operational-day native control; form remains explicit in its
  owning charts/datasets without expanding the native filter panel;
- one prominent Team control mapped to reporting team on submission status,
  field team on field/supervision/larvicide/intervention, and submitting team on
  entomology, while the role-specific source columns remain distinct;
- team-position UID as responsibility identity and current app-user occupancy
  as display/filter enrichment only;
- deterministic zero/one/many-occupant display and fallback behavior, including
  a stable delimiter-joined first-name fallback for multiple occupants,
  disambiguation of duplicate names, and dataset-level login lineage;
- the same role-safe compatibility matrix for chart cross-filter clicks as for
  native filters; and
- table charts carry the same accepted stable selector and readable-label
  columns at dataset level, so role-safe cross-filtering can be enabled, scoped,
  or disabled in Superset without redesigning the serving surfaces.

A missing axis must leave unrelated charts unchanged. Do not fabricate a
scalar geography for a multi-geography team or explode an aggregate fact to add
a filter. Warehouse opening/closing rows remain visible by default; when a Team
value is selected, they correctly fall outside that selected-team context.
The shared Team control does not erase the role-specific dataset columns.

## Step 12 - Build And Check Row-Preserving Composition

Implement the accepted contracts as targeted slices:

1. replace metric field selection that depends on `safe_name` alone with the
   accepted canonical field-role mapping, while retaining safe names and labels
   as trace/display context;
2. build one row-preserving LSM team-position display context from the existing
   reference occupancy surfaces, with occupant count/status, deterministic
   first/display labels, sorted delimiter-joined first names and logins for
   multi-occupant teams, and team fallback; add a separate team-user bridge only
   if Step 10 proves a consumer that can use its one-row-per-occupant grain
   safely;
3. propagate role-specific display and conformed filter columns through the
   internal calculation views and six existing public serving grains without
   changing their keys or additive semantics; and
4. add only the dataset derivation columns required for the five accepted
   prominent controls and management-readable tables.

Checks must prove canonical-value and event conservation, one display-context
row per team-position, exact occupancy-row conservation behind that context,
unchanged serving keys and row counts except for an accepted semantic
correction, unchanged aggregate measures under identical filters, zero-state
preservation, consistent labels for the same role/key across surfaces, and the
complete filter/cascade/cross-filter compatibility matrix.

Because existing materialized views do not acquire new `SELECT *` columns on
refresh, deploy schema additions through a tracked replacement-and-swap or
equivalent checked migration. Keep the last accepted serving rows readable and
do not leave a partially upgraded Superset contract.

## Step 13 - Deploy, Refresh, And Reconcile The Database Boundary

Apply the tracked contract/build/check chain to remote `datarun_meta`, run the
manual sequential serving refresh after a confirmed canonical source sync, and
reconcile the seven serving surfaces at their declared grains. Record the source
watermark, version coverage, occupancy cardinalities, before/after keys and
measures, refresh runtime, and acceptance results in dated provenance.

Do not change PostgreSQL or Superset resources, timeouts, cache, or async-query
settings for this work. If remote access is temporarily unavailable, continue
repository SQL, local syntax, and representative checks where useful, then
replay and accept on the remote database before Superset mutation.

## Step 14 - Integrate And Accept Superset Presentation

After Step 13 passes:

1. update dataset SQL/metadata, readable column labels, descriptions, and
   reusable metrics without recreating unchanged Superset metadata on ordinary
   data refreshes;
2. configure the exact accepted native-filter targets, chart/tab exclusions,
   cascade parents, null behavior, and role-safe cross-filter scopes;
3. validate shared anchored-dimension filtering across different datasets, not
   merely among visuals backed by one dataset;
4. enable and scope table-chart cross-filter emission/receipt where the accepted
   Superset table capability supports it. If automation cannot persist the
   capability, retain the exact dataset readiness and stop at the exact manual
   UI action rather than substitute a disconnected or weaker interaction;
5. lead team/supervisor presentation with the accepted person display label
   while retaining stable team/user identifiers and app-user login in the
   dataset layer for lineage and disambiguation; do not show login in dashboard
   tables or filters unless a later explicit presentation requirement selects
   it;
6. add the management-story components specified in the dashboard authority
   and perform the final presentation polish through preview-first MCP
   automation;
7. use the scoped Superset app-context workflow when MCP lacks a first-class
   native-filter or layout operation; if neither automation path can preserve
   the accepted presentation safely, stop at the exact manual UI action rather
   than substitute a weaker chart or filter design;
8. validate geography-first and responsibility-first filter-panel ordering
   against the same cascade/target matrix, retaining geography-first as the
   initial saved preference unless management selects otherwise;
9. validate one affected filter and chart group at a time, then one deferred
   tab at a time, before repeat whole-dashboard browser acceptance; and
10. strengthen the tracked validator and asset registry for the complete filter
   matrix, cascade graph, column metadata, chart scopes, saved IDs, ownership,
   and presentation state.

Do not add manuals, instructions, notes, or placeholders to the dashboard.

## Step 15 - Land The Accepted Management Dashboard Story

Work in this order and continue after each check passes:

1. patch the owning operational contract and dashboard specification with the
   accepted campaign-to-date landing, seven-tab story, minimal-table rule, and
   reported supply/movement claim;
2. profile the exact field-detail grain and intervention option resolution
   needed by the field-risk and response visuals;
3. build and check one field-risk/response materialized projection and one
   distinct-detail intervention-category companion without copying the
   existing supervisor or team progress grains;
4. add both projections to the sequential manual refresh and prove key
   uniqueness, detail conservation, ratio inputs, unit separation, filter
   composition, and bounded runtime on remote `datarun_meta`;
5. create or update only the Superset datasets and charts required by the
   accepted story, using previews and same-grain SQL reconciliation;
6. migrate dashboard `194` through a bounded layout/filter operation that
   preserves unrelated saved chart settings and user edits; never run the
   bootstrap full-dashboard replayer against the existing dashboard;
7. place the Supervisor Progress and Team Progress principal tables on separate
   full rows and validate their role-safe cross-filter emission and receipt;
8. validate one tab at a time, then the campaign-to-date landing, Workday
   narrowing, common filter cascades, and deferred loading; and
9. record saved-asset changes and dated acceptance evidence, review the diff,
   stage explicit paths, and commit the completed slice.

The remote database build, manual refresh, nine dataset contracts, 29-chart
semantic/metadata validation, 18-chart sequential query validation, bounded
seven-tab migration, five native-filter scopes, ownership, and metadata-only
dashboard validation passed on 2026-07-17.
Browser visual review remains the final acceptance activity; it may adjust
layout or presentation through the UI without replaying the bounded migrations.

Pause only for a source ambiguity that changes an accepted metric, a materially
different serving-grain choice, an unsupported Superset presentation that
requires the user's exact manual UI action, or unavailable remote services
after all repository work that can proceed safely is complete.

## Step 16 - Complete The Management Language And Operational Story

The 2026-07-17 evidence review accepted that the saved calculations are
structurally sound while several technical terms and management-story gaps
remain visible. This step owns their completion; later sessions must not reopen
whether the gaps exist before continuing the sequence.

### Accepted terminology boundary

Technical SQL and lineage names may retain `go_live`, `snapshot`, `detail`, and
`direct` where they precisely describe capture lifecycle, repeated-event grain,
or provenance. They are not suitable as unexplained dashboard language.

Use these presentation meanings consistently:

| technical concept | accepted operational presentation |
| --- | --- |
| fixed go-live snapshot target scope | Campaign Start Target List |
| current live target scope | Current Target List |
| cumulative snapshot targets reached | Campaign Locations Reached |
| snapshot progress ratio | Campaign Locations Reached (%) |
| direct field evidence | Field Team Report or Field Team Progress, according to the measure |
| field `detail` | Breeding-Source Inspection |
| entomology `detail` | Habitat Observation or Adult Mosquito Observation according to repeat family |
| larvicide `detail` | Movement Record |
| supervision `detail` | Team Report Entry |
| quality `detail` | Affected Source Record |

`Intervention Type` means the selected `breedingsources.lsm_type` option. The
current option authority is:

| source option | accepted presentation |
| --- | --- |
| `temporary` | Temporary Source Management (Drainage) |
| `permanent` | Permanent Source Management (Filling/Removal) |
| `larviciding` | Larvicide Application |

`Intervention Recorded` is broader than `Intervention Type Selected`: it means
that an inspection has at least one selected intervention type, a positive
Temphos quantity, or a positive growth-regulator quantity. Use `Positive Source
With Intervention` and `Positive Sources With Intervention (%)` for the
positive-source subset and ratio. Do not use `response` for these measures.

Supervisor-reported temporary/permanent management totals are aggregate
management outputs at selected-team/workday grain. Field intervention types are
inspection-level observations. Keep both visible and labelled by source; never
merge their counts or imply that they reconcile one-for-one.

### Accepted management completion

The target composition must additionally make these values plain without
changing existing grains or manufacturing performance truth:

- campaign-start location total, locations reached, locations remaining, and
  percentage reached;
- the same four measures for each field team under its operational supervisor;
- daily field-team locations reached, field-team reporting status, latest field
  team report, latest supervisor report, and reconciliation status;
- exact latest operational report time as well as elapsed hours;
- compact reporting coverage by form and workday;
- breeding-source positivity with positive and answered inspection counts
  visible alongside the ratio;
- inspections with any recorded intervention and positive inspections with an
  intervention, with numerator and denominator visible alongside each ratio;
- comparable Temphos-applied and growth-regulator-applied inspection counts,
  while their mL and gram quantities stay in separate charts;
- intervention activity by workday, field team, supervisor, target location,
  breeding-source type, and intervention type where the selected view or filter
  applies; and
- supervisor-reported temporary/permanent source management, initiative/local-
  authority action, tires collected, supporting community teams, and community
  participants by workday, field team, and supervisor.

The old `Reported Management Outputs` raw table is not accepted as the target
presentation. Reuse its existing supervision grain and measures in purposeful
charts and compact supervisor/team drill context. The currently empty official-
or-community supporting-party field remains available in the dataset and
truthfully empty; it does not gate the populated management outputs.

Campaign and team target progress count a target location after at least one
accepted field-work record. They do not claim complete coverage inside that
location. The source currently provides no daily team quota. Therefore expose
coverage and remaining locations now, but do not label a team ahead, behind, on
track, good, or poor until an explicit pace rule is selected.

### Execution order

Work in this order and continue automatically after each check passes:

1. patch the operational contract and dashboard specification with this
   accepted terminology, source distinction, visible-measure set, and pace
   boundary;
2. replace durable field-risk `response` metric names with `intervention`
   names through build/check SQL, serving columns, Superset metadata, chart
   definitions, validators, and user guides; retain no ambiguous visible alias;
3. add aggregate-safe remaining-location and plainly visible team/campaign
   progress measures using the existing campaign-pulse and supervision grains;
4. expose the accepted intervention numerator/denominator and product-treated
   inspection measures without multiplying multi-select categories or mixing
   mass and volume;
5. use the existing supervision grain for source-management and community-
   participation charts; profile only the exact saved query shapes needed and
   do not add a duplicate database view merely for layout;
6. update the repository-owned manual refresh/check path, apply the SQL change
   to remote `datarun_meta`, refresh sequentially, and reconcile keys, counts,
   ratios, units, and current source advancement;
7. update Superset datasets and charts through bounded metadata/chart/layout
   operations that preserve the five native filters, seven deferred tabs,
   user layout edits, role distinctions, and exact query contexts;
8. validate each changed chart and tab sequentially, record asset changes and
   dated acceptance evidence, update both user guides, review the diff, stage
   explicit paths, and commit the completed slice; and
9. after all unblocked work is live, pause for the operational selection that
   defines any later behind-target or required-pace measure.

For the pace selection, present only evidence-backed alternatives: an explicit
team/day quota supplied by operations, an explicitly accepted equal campaign-
day trajectory, or continued display of percentage/remaining locations without
a status label. This is the only planned semantic pause in Step 16.

Step 16 is accepted when technical terms remain confined to technical surfaces,
all visible labels use the operational vocabulary above, campaign/team progress
is readable without mental division, intervention and supervisor-reported
management outputs remain separate and source-faithful, the listed management
visuals pass same-grain SQL reconciliation, and no pace grade has been invented.

## Step 17 - Add The Breeding-Source Size Profile

The 2026-07-17 field request supplied an example daily large-water-surface
worksheet but did not yet define the current campaign's `large` classification
or its follow-up columns. The worksheet export remains outside this step until
operations confirms that meaning. Behind/on-track classification remains
separately deferred under Step 16.

The active field form records categorical length, width, and depth bands rather
than exact measurements. Therefore this step must not calculate surface area,
volume, an estimated size, or a large-source count. It adds one management
visual that exposes the observed size-band distribution without making any of
those claims:

- title: `Breeding Sources By Length And Width`;
- presentation: native categorical heatmap;
- axes: resolved length band and width band in operational order;
- measure: breeding-source inspection records; and
- scope: production field inspections for which the size questions apply.

The live evidence contains 2,574 production field-inspection rows: all 2,196
rows from the nine size-applicable breeding-source types have length, width,
and depth bands, while all 378 rows without bands are the intentional form
branches for household water-storage containers (236) and tires (142). Exclude
those two non-applicable branches from this chart only. They remain visible in
the existing breeding-source, positivity, and intervention charts.

Work in this order:

1. build one narrow materialized size-profile projection with the existing
   workday, responsibility, target and geography dimensions plus resolved
   length, width, and depth option identity, readable band labels, stable
   ordering, and an additive inspection count;
2. keep the existing field-risk projection and Superset dataset unchanged.
   Refining that aggregate's grain would change its non-additive per-group
   submission count even though its inspection measures conserve, so a bounded
   companion is the smaller and safer contract;
3. prove the new key remains unique and its inspection count conserves the
   applicable production detail rows exactly without copying positivity,
   intervention, product, or submission measures;
4. add explicit size applicability/completeness checks so an intentional form
   branch is not reported as missing data;
5. refresh the remote projection through the repository-owned manual sequence
   and reconcile the heatmap cells to the accepted production detail grain;
6. create one Superset dataset over the checked size projection and only the
   specified native heatmap; do not substitute a table, area estimate,
   thresholded KPI, or weaker chart;
7. add the chart to `Breeding Sources And Field Interventions` through a
   bounded live-state patch that preserves all existing charts, filter
   targets/scopes/cascades, the user's horizontal filter-panel orientation,
   current layout edits, publication, ownership, and chart query contexts;
8. validate the new chart, confirm every existing field-risk asset remained
   unchanged, update the dashboard specification, user guides, asset registry,
   and dated acceptance evidence, then review, stage explicit paths, and
   commit.

Pause only if the active option identity cannot be resolved without ambiguity,
the size-profile grain fails conservation, the native heatmap cannot preserve the
specified categorical presentation, or the live dashboard state cannot be
patched without overwriting a user edit. The later daily export must receive
its own targeted sequence after operations defines `large`, intervention
follow-up date, and executing-party meaning.

Step 17 passed on 2026-07-17. The remote projection conserved all applicable
inspection rows, the saved native heatmap query passed, and the bounded live
patch preserved the existing dashboard and horizontal filter orientation.
The dated acceptance evidence is
[lsm013](provenance/lsm013_breeding_source_size_dashboard_2026-07-17.md).

## Step 18 - Materialize Target-Level Field And Supervision Facts

The accepted evidence and design are recorded in
[lsm014](provenance/lsm014_target_level_event_fact_profile_2026-07-18.md).
This step closes the missing pay-once path from exact current field/supervision
events to target-level operational drill-through. It does not create one
universal wide fact across the five forms, replace the canonical public source
path with `pivot`, or add generic audit surfaces.

### Fixed semantic boundaries

Field and supervision forms keep separate facts because their grains and
meanings differ:

```text
public submissions/events/tall canonical
-> materialized field and supervision event facts
-> village/workday and reported-team projections
-> existing aggregate metric projections
-> thin person-readable dashboard compositions
-> Superset
```

The field event fact has one row per active field submission UID + active
event ID and an explicit `event_role` of `submission_root` or
`breeding_source_inspection`. Root answers and inspection answers remain
separate; root rows must never be counted as inspections.

The village/workday projection has one row per field assignment + target
location + configured workday. It begins with the complete target-list
population, retains targets with no reports, aggregates every accepted
submission for that key, and unions observed outside-target work without
discarding it. It must not silently choose only the latest submission.

The supervision event fact has one row per active supervision submission UID +
active event ID and an explicit `event_role` of `submission_root` or
`reported_team_entry`. The reported-team projection remains one row per
supervision submission UID + selected-team detail event. Any later latest-row
selection remains an explicit metric-layer rule.

Operational responsibility and administrative geography are independent.
Field geography is resolved from each recorded or target-list target org unit.
A supervisor team or field team may validly span multiple districts and
multiple governorates. No fact or dashboard composition may infer one
governorate or district from team identity, duplicate a supervisor/team report
across its targets, or manufacture geography merely to make a filter apply.
Supervision rows may retain their recorded submission org-unit context, but it
must stay separately named and must not be presented as the selected field
team's complete geographic scope.

### Village/workday operational meaning

The projection exposes these management reporting states:

| status | meaning |
| --- | --- |
| `not_reported` | no accepted production field submission for the assignment/Workday |
| `reported_no_breeding_sources` | every accepted root answer says no and there are no inspection events |
| `reported_sources_with_inspections` | a root answer says sources are present and at least one inspection is preserved |
| `reported_sources_without_inspection_details` | a root answer says sources are present but no inspection event is available |
| `multiple_reports_mixed_source_answers` | repeated submissions contain conflicting yes/no root answers |

The first four are operational reporting states. The mixed state is necessary
to prevent conflicting submissions from being silently simplified. Other
root/detail contradictions remain in the blocking acceptance or existing
quality surface rather than expanding the management projection with generic
flags.

Target membership uses:

| status | meaning |
| --- | --- |
| `campaign_start_and_current_target` | present in both accepted target lists |
| `removed_after_campaign_start` | present only in the Campaign Start Target List |
| `added_after_campaign_start` | present only in the Current Target List |
| `reported_outside_target_scope` | observed work has no membership in either list |

Required village measures are submission count, inspection count, reported
source count, larval-answer and positive counts, positivity ratio, intervention
and positive-with-intervention counts and ratios, Temphos millilitres,
growth-regulator grams, first/latest source and submission times, and daily/
cumulative reached indicators. A reported-no-sources row has zero inspections
and a null positivity ratio because it has no applicable denominator.

The target-level surface carries Workday, Governorate, District, Operational
Supervisor, Field Team, and Target Location. Target Location is initially a
table and cross-filter dimension, not a sixth permanent native filter.

### Sequenced work and acceptance

Work in this order and continue automatically after each check passes:

1. patch the observed and operational contracts with the accepted fact grains,
   root/detail separation, repeated-submission behavior, geography boundary,
   target statuses, measures, and non-goals;
2. build and index the materialized field event fact from the accepted
   canonical observed path, including submission/form times, workday metadata,
   recorded assignment/team/target, target geography, current supervisor,
   recorded creator identity, current team/supervisor occupants, target-list
   memberships, root breeding-source presence, and every applicable typed
   inspection value with option identity and readable labels;
3. prove field source-event conservation, one row per submission/event,
   root/detail role correctness, canonical-value compatibility, submitter and
   occupant row preservation, target-geography provenance, repeated-submission
   preservation, source isolation, and bounded build/query runtime;
4. build and index the complete village/workday zero-state projection, union
   outside-target observations, and prove its key, target-list conservation,
   reporting-state truth table, null-safe ratios, repeated-report aggregation,
   workday derivation, and five shared management dimensions;
5. build and index the supervision event fact and submission-level
   reported-team projection, preserving submitting supervisor, actual creator,
   selected team, reported measures, times, lineage, current responsibility
   context, and recorded submission geography without assigning a fabricated
   team geography;
6. prove supervision event/detail conservation, selected-team identity,
   duplicate-submission preservation, person enrichment, applicable Workday/
   Supervisor/Team filters, and the deliberate absence of inferred District or
   Target axes;
7. benchmark the new materializations, add them to the repository-owned
   sequential manual refresh before dependent metrics, and extend refresh
   acceptance so a source advance is acknowledged only after these facts and
   projections pass;
8. rebase existing field and supervision metric calculations one surface at a
   time, requiring exact before/after keys and measures before removing any old
   calculation path; a failed equivalence leaves that metric on its existing
   source and does not block unrelated completed slices;
9. add Superset datasets with complete column/metric metadata and conformed
   filter mappings, then add a deferred `Village Progress` tab with one compact
   status visual and one full-width target table; preserve the current live
   dashboard layout, horizontal filter orientation, saved chart queries, units,
   role distinctions, and user edits;
10. review the existing Supervisor Progress drill against the new
    submission-level projection and make any presentation change as a separate
    explicit choice rather than silently replacing it; and
11. validate saved queries, exports, cross-filtering, dashboard layout, source
    conservation, refresh runtime, and current source advancement; update the
    guides, registry, README routing, dated acceptance evidence, and commit
    bounded slices with explicit staging.

Pause only for an unresolved canonical field incompatibility, a failed
conservation/equivalence invariant, a materially different target-status or
dashboard-placement choice, an unsupported Superset presentation requiring the
user's exact manual action, or unavailable remote services after all safe
repository work has been completed. Ordinary source advancement, repeated
submissions, zero-report targets, and cross-boundary team scope do not pause
this sequence.

Step 18 is accepted only when the materialized event facts are the checked
pay-once inputs for the target-level projections, village status includes
zero-report and repeated-report truth, existing metrics remain equivalent,
manual refresh remains replayable, and management can drill from the five
shared dimensions to a target location without fabricated geography or
weakened presentation.

The field-event-fact slice passed remote acceptance on 2026-07-18. It
materialized 8,795 active events from 4,735 submissions and conserved all
64,335 canonical values, including a canonical event-value payload that
preserves compatible future field additions without widening the fact first.
All grain, role, identity, geography, membership, known-field, and forbidden-
dependency checks passed. The dated evidence is
[lsm015](provenance/lsm015_field_event_fact_acceptance_2026-07-18.md).

The field-team target/workday slice also passed remote acceptance on
2026-07-18. It materialized the complete 8,971-target by six-workday
population, conserved every current production report and inspection, and
contains no general audit/quality columns. The manual refresh now rebuilds the
field event fact before this dependent target status. The dated evidence is
[lsm016](provenance/lsm016_village_workday_status_acceptance_2026-07-18.md).

### Field intervention selection and metric-source review

Continue the field-only path before supervision:

1. materialize one row per production breeding-source inspection + selected
   intervention choice from the checked field event fact;
2. retain the stable option UID/code and current English/Arabic names when
   option metadata is available; a newly observed raw choice remains visible
   under a deterministic code until its separately synced metadata resolves,
   without blocking field-data refresh;
3. retain Workday, target geography, Operational Supervisor, Field Team,
   Target Location, and breeding-source type;
4. expose only an additive selected-inspection count on the expanded grain;
   do not copy habitat, positivity, submission, or product-quantity measures
   that a multi-select expansion could multiply;
5. prove selected-item conservation, unique event/choice grain, bilingual
   option resolution, common-dimension preservation, and exact equivalence to
   the currently served intervention-type count;
6. add the expansion to the sequential manual refresh immediately after the
   field event fact; and
7. inventory every currently visible non-supervision dashboard measure and
   classify it as a direct field-fact Superset metric, an intervention-
   selection metric, a complete target/workday metric, or a separate form/
   domain metric. Benchmark representative queries before deciding whether an
   existing aggregate can become a thin projection or be retired.

This review changes no current Superset dataset, chart, filter, or dashboard.
Existing metric sources remain live until a separately tracked rebase proves
exact equivalence. Supervisor facts, supervisor-reported metrics, and the
field-versus-supervisor comparison remain parked until this field-only review
is accepted.

This field-only continuation passed remote acceptance on 2026-07-18. The
selection companion conserved 3,698 selected choices, matched the existing
intervention metric exactly, and tolerates separately synced option metadata
without blocking current field data. The metric-source profile proved exact
field-risk equivalence and confirmed the event fact, intervention selection,
and complete target/workday fact as the three clean field BI sources. The
dated evidence and metric map are
[lsm017](provenance/lsm017_field_intervention_selection_and_metric_source_audit_2026-07-18.md).
No Superset asset changed; the rebase remains a separate targeted slice.

## Step 19 - Promote The Three Field Management Sources

This step lands the checked field management surface before supervision work
resumes. It does not create a combined field analytical fact, add synthetic
target rows to the atomic event fact, or place another regular view above the
materialized serving sources.

The fixed field BI boundary is:

```text
public submissions/events/tall canonical
-> lsm_work.lsm_field_event_fact
   -> field output, risk, intervention-coverage, product, and freshness metrics

accepted target lists + assignment.start_day + field event fact
-> lsm_work.lsm_village_workday_status
   -> target denominator, zero state, reporting status, and progress metrics

lsm_work.lsm_field_event_fact
-> lsm_work.lsm_field_intervention_selection
   -> selected intervention-type metrics

the three materialized owners
-> direct Superset datasets with dataset metrics
```

Superset must read these materialized owners directly. Do not add a BI-facing
regular view, a view-over-view composition, or a fourth aggregate that repeats
their measures. Shared dimensional columns are intentionally conformed across
the three grains. Exact field-event evidence has one canonical calculation
path; the target/workday materialization may carry only its contracted
additive rollup so unreported and reported target rows can share one
management/export surface.

### Metric ownership

`lsm_field_event_fact` owns:

- production field submissions and reporting field teams from
  `submission_root` rows;
- breeding-source inspections, reported source totals, indoor LSM, sample
  collection, and larval results from `breeding_source_inspection` rows;
- positivity and intervention-coverage numerators and denominators;
- Temphos millilitres, growth-regulator grams, and product-applied inspection
  counts;
- exact field submission/form times; and
- submitted length, width, and depth categories.

`lsm_village_workday_status` owns:

- Campaign Start and Current Target List denominators;
- target/workday zero state and repeated-report-aware reporting status;
- daily and cumulative reached targets, remaining targets, and target progress;
- configured and reporting field-team coverage;
- target-level first/latest field-report context; and
- planned-versus-actual workday analysis; and
- the minimal target/workday rollup of reported-source, larval-result,
  intervention, and product additive measures sourced from the field event
  fact for the complete target export.

It must not independently resolve submitted values or store ratios. Its
additive output inputs are computed only from `lsm_field_event_fact` while
joining the target zero state. The event fact remains the exact evidence and
inspection-grain analytical owner.

`lsm_field_intervention_selection` owns only one additive selected-inspection
count at inspection + intervention-option grain. No event measure may be copied
onto this multi-select grain.

Ordinary counts, sums, distinct counts, maxima, and ratio-of-sums are Superset
dataset metrics. SQL retains only typed-value resolution, target zero-state
construction, repeated-report status, daily/cumulative reached state,
planned-day derivation, and multi-select expansion.

### Planned and actual workdays

The accepted remote profile found `public.assignment.start_day` to be a
non-null integer from 1 through 6 for all 8,971 accepted field targets. It is a
planned campaign-day order, not a date or an option UID.

Add these conformed planned-day columns to the field event fact and target
status:

- `planned_workday_order`;
- `planned_workday_name`;
- `planned_workday_date`, derived as
  `activity.start_date::date + planned_workday_order - 1`; and
- `is_planned_workday` on the target/workday grain.

The submitted Workday remains the actual operational workday. The existing
target by six-workday population is a campaign timeline; it must not be
described as six expected reports for every target. Planned-versus-actual
reporting is descriptive only. This step does not add a behind/on-track grade.

### Current chart map

The following current charts are fully mappable to the three field owners:

| charts | owner |
| --- | --- |
| `O01-O04`, `O07-O09`, `T01` | target/workday status |
| `F04`, `FR01-FR04`, `FR06-FR10` | field event fact |
| `FR05` | intervention selection |
| `FR11` | field event fact plus stable size-option ordering |

The following charts have a field-owned part and a separately parked part:

| chart | field-owned part | parked part |
| --- | --- | --- |
| `O06` | hours since latest field report | supervisor-report freshness |
| `O10` | latest field report time | latest supervisor report time |
| `S02` | target progress, submissions, and field freshness grouped by supervisor | supervisor reporting and source-reported comparison |
| `S04` | target progress, submissions, and field freshness by team | supervision report context |
| `S06` | temporary, permanent, and larvicide interventions from field inspections | initiative-led and local-authority management |
| `R02` | field-form reporting teams | full cross-form readiness |

`O05`, `S01`, `S07`, `S08`, community-team/person counts, heavy-equipment
needs, tires collected, and named executing/supporting parties are not
calculable from field-team evidence. Larvicide movement, entomology, and
quality charts remain on their separate accepted domain sources.

### Bounded execution

Continue automatically through these slices after each acceptance passes.
Review, stage explicit paths, and commit every slice before starting the next.

#### 19A - Lock contracts and planned-day dimensions

1. patch the operational contract, dashboard specification, and current checks
   with the three exclusive metric owners and the no-view-stack boundary;
2. add the four planned-day columns to the field event fact and target status;
3. add stable length/width/depth option ordering needed by `FR11`; and
4. rebuild and validate remotely.

Acceptance requires unchanged event grain, submission/event and canonical-value
conservation, all accepted target assignments resolving one planned day, date-
only planned/actual semantics, and unchanged existing field measures.

Step 19A passed remotely on 2026-07-18. The atomic fact retained 8,795 events
and 64,335 canonical values; all 8,971 accepted targets resolved one planned
day; the 53,826 target/workday rows and 3,698 intervention selections
conserved. All 38 blocking checks passed before the atomic deployment committed.
The dated evidence is
[lsm018](provenance/lsm018_planned_workday_field_context_2026-07-18.md).

#### 19B - Bound the target/workday management materialization

1. retain target membership, common dimensions, planned/actual workdays,
   reporting status, first/latest report context, and daily/cumulative target
   reach;
2. carry only the additive target/workday field-event inputs required to put
   unreported status, reported sources, positivity inputs, intervention inputs,
   and product use in one target management/export row;
3. keep positivity and intervention ratios out of SQL as curated Superset
   ratio-of-sums metrics;
4. update its checks to prove target-list conservation, repeated-report status,
   null-safe zero state, cumulative distinct-target behavior, and outside-target
   preservation; and
5. rebuild it after the field event fact through the manual refresh sequence.

Acceptance requires one complete target-level export surface, exact
field-event-to-target-rollup conservation, no stored ratios, and unchanged
target/progress results.

Step 19B passed remotely on 2026-07-18. The slim materialization retained all
53,826 target/workday rows, 8,971 targets, 4,728 production submissions, 4,054
inspection events required for status, and 4,353 cumulatively reached targets.
All 15 blocking checks passed, including the required absence of the 12
duplicated inspection-output/ratio/product columns. The dated evidence is
[lsm019](provenance/lsm019_slim_target_workday_status_2026-07-18.md).

The management/export boundary was then tightened without adding a surface:
nine additive field-event measures were restored to the existing
target/workday materialization and the three stored ratios remained removed.
The event fact remains their canonical evidence and selector path. Step 19C
must attach target-export ratios as dataset metrics over these additive inputs.

#### 19C - Install the three direct Superset datasets

Create or update curated datasets directly over:

1. `lsm_work.lsm_field_event_fact`;
2. `lsm_work.lsm_village_workday_status`; and
3. `lsm_work.lsm_field_intervention_selection`.

Attach the ordinary field metrics to the datasets, including explicit root or
inspection role predicates and ratio-of-sums formulas. Configure identical
Workday, Governorate, District, Operational Supervisor, Field Team, Target
Location, and applicable Planned Workday semantics. Do not change charts or
dashboard layout in this slice.

Acceptance requires complete column/metric metadata, fast representative
queries, correct units and null denominators, and filter-value compatibility
across the three datasets.

Step 19C passed remotely on 2026-07-18. The three direct physical datasets
expose the 133-column exact field event fact, 72-column target
management/export surface, and 56-column intervention-selection bridge with
24, 34, and 2 repository-managed metrics respectively. Full read-only Superset
metadata acceptance and compact MCP listing/query acceptance passed. No chart
or dashboard asset changed. The dated evidence is
[lsm021](provenance/lsm021_field_management_superset_datasets_2026-07-18.md).

#### 19D - Rebase field output and risk

Rebase `F04` and `FR01-FR11` to the field event and intervention-selection
datasets. Preserve every chart type, axis, unit, label, saved filter, query
context, and cross-filter behavior. `FR11` must remain the specified native
heatmap; unsupported automation produces a named manual handoff, not a weaker
chart.

Acceptance requires exact old/new measures at full scope and representative
Workday, geography, supervisor, team, target, source-type, and intervention-
type filters.

Step 19D passed remotely on 2026-07-18. `F04`, `FR01-FR04`, and
`FR06-FR11` now read the direct field-event dataset; `FR05` reads the direct
intervention-selection dataset. The old field-risk and intervention groups
matched exactly. Every nonzero workload and size cell from the older
materializations was preserved; the direct fact also exposed one newer
10-inspection team/workday group that those two stale materializations had not
yet reached. All 12 saved chart queries completed sequentially in 154-366 ms.
Chart types, axes, labels, units, horizontal filters, scopes, layout, and the
manual Raw Data tab were preserved. The dated evidence is
[lsm022](provenance/lsm022_direct_field_chart_rebase_2026-07-18.md).

#### 19E - Rebase target and team progress

Rebase `O01-O04`, `O07-O09`, and `T01` to the target/workday dataset. Add the
planned-versus-actual day analysis and the deferred target drill with one
compact status visual and one full-width table. Target Location remains a
cross-filter and drill dimension rather than a permanent sixth native control.

Preserve the user's horizontal native-filter orientation, dashboard layout,
chart heights, publication, ownership, and manual edits. Do not run or replay
the full-dashboard creation script.

Acceptance requires correct zero-report visibility, selected-day and
campaign-to-date progress, target export, common filters, cross-filtering, and
no behind/on-track claim.

Step 19E passed remotely on 2026-07-18. The eight existing target/progress
charts now read the physical target/workday dataset. The Team Progress tab also
has one complete reporting-status visual, one planned-versus-actual Workday
heatmap, and one full-width target results/export table. The accepted 8,971
targets each retain six workday rows and one planned day; all old target
progress values were preserved, and all 11 saved queries passed in 209-476 ms.
The existing dashboard is frozen at this boundary by user decision. Steps 19F
and 19G are not to be applied to dashboard 194; their useful source-demotion
questions will be reconsidered only in the separately planned minimal
three-dataset dashboard. The dated evidence is
[lsm023](provenance/lsm023_direct_target_progress_2026-07-18.md).

#### 19F - Rebase field-owned mixed-chart measures

Status: parked from dashboard 194 by the Step 19E stop decision.

Move the field-owned portions of `O06`, `O10`, `S02`, `S04`, `S06`, and `R02`
to the new field sources without coalescing supervisor evidence into missing
field evidence. Keep the separately parked claims visibly distinct and on
their current source until the supervisor or cross-form pass supplies their
replacement.

Acceptance requires that grouping field evidence by Operational Supervisor
does not turn supervisor submissions into the metric source or fabricate
team geography.

#### 19G - Demote replaced paths and shorten refresh

Status: parked pending the separately planned three-dataset dashboard and a
fresh dependency inventory; do not mutate dashboard 194 under this step.

1. prove that no live field chart references the old field-progress,
   field-risk, intervention-JSON, or size calculation path;
2. remove only those replaced field calculations and refresh steps;
3. retain mixed campaign, cross-form, or supervision surfaces only for
   still-parked non-field claims;
4. run the shortened manual refresh and all field/Superset acceptance checks;
   and
5. update README routing, dataset/chart registry, user guides, and dated
   acceptance evidence.

The final field refresh chain is the field event fact followed by the
target/workday status and intervention-selection materializations. It contains
no new BI-facing regular view and no duplicated field metric owner.

Pause only for a failed source-conservation or exact-equivalence invariant, an
ambiguous planned-day/source semantic, a required presentation that automation
cannot preserve, a live patch that would overwrite a user edit, or an
unavailable remote service after all repository work has been completed. A
newly advancing source, a target with no report, a repeated report, or missing
supervisor-only evidence does not block unrelated field slices.

Step 19 is accepted when the three direct materialized datasets own every
mappable field metric, planned and actual workdays remain distinct, all
affected charts and filters pass, replaced field calculations no longer run,
and the unresolved supervisor/cross-form metrics remain narrowly parked rather
than approximated.

## Step 20 - Build The Separate Campaign Performance Dashboard

Status: completed on 2026-07-18; dashboard 194 remained frozen

The accepted design is the bounded three-tab combination documented in the
[Campaign Performance Dashboard Specification](dashboards/LSM_2026_CAMPAIGN_PERFORMANCE_DASHBOARD_SPEC.md):

1. `Campaign Brief`;
2. `Responsibility`; and
3. `Risk And Action`.

It creates one new draft dashboard from physical datasets 200–202. It does not
modify the existing dashboard, add supervisor-form evidence, or claim
freshness, cost-effectiveness, causal impact, full within-location coverage, a
large-source classification, or behind/on-track performance.

### 20A - Lock the exact presentation and source contracts

1. map every selected visual to one of datasets 200–202 and an existing
   curated metric;
2. confirm its chart type and limitations against Superset 6.1.0, installed
   native examples, and the underlying ECharts behavior;
3. define the horizontal native filters, independent cascades, cross-filter
   roles, deferred-tab layout, draft state, and named manual-handoff rule; and
4. retain one full-width target table as the only permanent table.

Acceptance is the checked implementation specification with no unresolved
metric, grain, unit, time, or role ambiguity.

### 20B - Profile the exact chart queries

Run the bounded
[campaign-performance profile](scripts/32_profile_lsm_campaign_performance_dashboard.sql)
over the three remote physical sources:

1. reconcile campaign reach, remaining, reporting, daily progress, and status;
2. reconcile supervisor, team, governorate, and district denominators before
   calculating ratios;
3. reconcile planned-versus-actual days and zero-report target rows;
4. reconcile source-type positivity and positive-source intervention
   coverage, categorical size, multi-select intervention counts, and product
   units; and
5. record query runtime without a concurrent dashboard load or broad
   benchmark.

Pause if a selected metric cannot be conserved from its declared source or if
the remote database becomes unavailable. Slowness alone does not authorize a
new dataset or weaker metric.

### 20C - Prepare one-time creation and validation controls

Create repository-owned app-context automation that:

1. is a dry run unless its explicit apply environment variable is set;
2. refuses an existing dashboard title, slug, or stable chart title;
3. requires physical datasets 200–202 and their checked columns/metrics;
4. creates persisted native query contexts, a deferred three-tab layout, five
   horizontal filters, compatible cross-filter scopes, and the selected
   owners;
5. always leaves the new dashboard unpublished;
6. has no update/replay mode; and
7. fingerprints dashboard 194 before and after without mutating it.

Create a separate read-only validator that discovers the new asset by stable
slug, checks the exact metadata contract, and executes chart queries one at a
time.

### 20D - Create and accept the remote draft

Proceed only while the database, Superset web deployment, and MCP/application
path are stable enough for bounded commands.

1. run the creation script in rollback-only mode;
2. create the draft once;
3. query each saved chart sequentially and stop after a connection failure
   rather than retrying the full set;
4. validate numerator/denominator, common filters, both cascades,
   cross-filter roles, units, target-table search/export access, deferred tabs,
   ownership, and unpublished state; and
5. leave any unsupported exact chart as the named manual handoff declared in
   the specification.

Dashboard 194 and its current charts must have unchanged fingerprints.

### 20E - Record the review handoff

Record the dashboard and chart IDs in the LSM MCP work registry and create one
dated acceptance checkpoint containing:

- the live asset inventory and draft URL;
- exact source datasets and successful chart-query results;
- dashboard 194 preservation evidence;
- any named manual UI action still required; and
- the explicit statement that publication remains with the user.

Update only the necessary activity/dashboard routing indexes. Commit the
specification, automation, and live acceptance in bounded slices.

Step 20 is accepted. Draft dashboard 197 contains sixteen isolated charts over
physical datasets 200–202, three deferred tabs, five horizontal common filters,
and owners `admin` and `adel`. It remains unpublished. All saved queries passed
sequentially, dashboard 194 contains none of the new charts, and no manual
presentation handoff was required. The live evidence and review boundary are
recorded in
[lsm024](provenance/lsm024_campaign_performance_dashboard_2026-07-18.md).

## Step 21 - Correct Field Context And Assignment/Workday Semantics

Status: accepted on remote; see
[lsm025](provenance/lsm025_field_context_and_assignment_workday_acceptance_2026-07-19.md)

This step resolves the evidence collected after Steps 19 and 20 without adding
another database fact, weakening the three accepted source grains, or changing
dashboard 194. It keeps `safe_name` as the readable selector inside the fixed
field template because the current template has no duplicate safe names or
paths and every consumed field resolves to one observed canonical element.
Canonical element identity remains available on consumed typed fields and the
accepted long observed-value surface remains the complete canonical value
source.

The target/workday surface is a periodic responsibility panel:

```text
one assignment UID
x one configured campaign Workday
= one assignment/Workday status row
```

An assignment already determines its activity, field team, and target org
unit. Team and target are therefore row attributes and validation
relationships, not additional grain keys. `assignment.start_day` is the
planned Workday attribute; the configured/selected Workday is the daily status
axis. All accepted submissions and inspection events for one assignment and
selected Workday aggregate into that row. The other configured Workdays retain
zero-report state.

The same target org unit may validly have multiple active assignment UIDs under
different teams. Assignment metrics describe responsibility and count
assignment UID. Location metrics describe the physical target and count
distinct `target_org_unit_uid`. A target shared by teams may appear in each
responsibility group, so grouped unique-location results are non-additive
across those groups.

### 21A - Refresh dynamic target membership separately

Keep `ref_core.target_list` refresh outside the hourly/manual LSM serving
refresh. Add one upstream-owned, repository-replayable manual refresh command
for use only after a settled assignment, team-permission, or form-eligibility
source change. Use the existing unique target-list key to replace the
materialization concurrently and analyze it; do not run the full reference
build or couple this refresh to every field-data advance.

Run the separate refresh once for the currently observed 142 intentional
second-team assignment memberships before rebuilding the dependent target
surface. At the profiled source state, acceptance expects 9,113 active eligible
assignment memberships over 8,971 distinct target org-unit UIDs. Do not
hardcode those counts.

Acceptance requires exact equality between active, form-eligible source
assignments and current target-list membership after the reference source has
settled. Soft-deleted assignments leave current membership. The fixed
campaign-start snapshot remains unchanged, and accepted submissions recorded
against a later inactive assignment remain available from the field fact.

### 21B - Slim and correct the field event fact

Patch [`22_build_lsm_field_event_fact.sql`](scripts/22_build_lsm_field_event_fact.sql) and its contract/checks as one bounded
slice:

1. keep one row per active field submission UID + active event ID and preserve
   `submission_root` versus `breeding_source_inspection`;
2. keep the accepted per-template `safe_name` selectors;
3. remove `canonical_values_json` and any event-value-count column used only to
   validate that duplicate JSON payload;
4. retain the consumed typed values, their existing canonical element IDs,
   event/submission lineage, and the long `lsm_observed_value` path for exact
   canonical values not projected into the fact;
5. resolve the root `presence_of_breeding_sites` once per submission and repeat
   that answer in the existing presence column on the root and every child
   inspection, without copying root tall values into the child event;
6. add only `sources_present_without_inspection_flag`, equal to one on a root
   answering yes with no inspection child and zero otherwise;
7. add the current Arabic breeding-source-type label from option metadata
   alongside UID, code, and the existing readable label; and
8. add no generic uncertainty, warning, quality, or audit columns.

Acceptance compares every consumed typed column directly with its canonical
source, proves root-answer propagation to every child, proves that no child
belongs to a false root, dynamically reconciles the known yes-without-detail
state, and preserves event, submission, creator, assignment, responsibility,
geography, Workday, and unit semantics. The observed count of 174
yes-without-detail submissions is evidence, not an expected constant.

### 21C - Make assignment and location measures explicit

Patch [`24_build_lsm_village_workday_status.sql`](scripts/24_build_lsm_village_workday_status.sql) and its checks without creating
another target composition:

1. declare and uniquely index the functional grain as assignment UID +
   configured Workday UID;
2. retain team, supervisor, target UID/code/name, geography, and planned day as
   attributes validated through the assignment relationship;
3. use denominator-eligible campaign-start/current memberships for zero-state
   population and retain accepted observed work from assignments no longer in
   current scope;
4. keep only the additive submission, inspection, positive, intervention,
   product, and operational-time inputs needed for target drill/export;
5. rename the current daily/cumulative assignment flags so they state
   assignment reporting rather than unique-location reach;
6. derive the minimal target-level cumulative reached flag across assignment
   UIDs sharing one `target_org_unit_uid`, while retaining assignment-level
   reporting credit for the team that submitted;
7. retain the evidenced reporting states, including mixed repeated answers and
   sources reported without inspection details; and
8. remove the visible source-presence-missing fallback after settled-source
   acceptance proves the mandatory answer invariant. An invariant failure
   belongs in the blocking check, not as a management status.

No ratio, percentage, remaining-total calculation, or other expression that
Superset can safely calculate from these base values is stored in SQL.

Acceptance proves:

- one live assignment creates one row for each of the six configured Workdays;
- only the matching selected Workday receives a submission's additive values;
- repeated submissions and inspections aggregate once into their
  assignment/Workday row;
- assignment reporting never credits another team;
- campaign unique-location reach deduplicates target UID across assignments;
- soft deletion removes unreported live zero state without discarding valid
  recorded work; and
- target codes repeated across Workdays or valid assignment memberships are
  attributes of the same target, not duplicate org-unit identities.

### 21D - Revalidate the intervention-selection bridge

Rebuild `lsm_field_intervention_selection` after the corrected field fact.
Keep its one inspection + one selected intervention-option grain and its
English/Arabic intervention labels. Add the Arabic breeding-source-type label
inherited from the owning inspection. Copy no inspection count, product
quantity, ratio, or other multiplicable measure into the bridge.

Acceptance requires exact event/choice conservation, zero duplicate
event/choice keys, complete current option resolution, nonblank available
Arabic labels, and unchanged selected-intervention totals.

### 21E - Rebuild and validate the database path

Run the separate target-list refresh first only when reference configuration
has advanced. Then rebuild, in dependency order:

```text
team identity
-> field event fact
-> intervention selection
-> assignment/Workday status
-> still-dependent serving projections
```

Update `23`, `25`, `27`, and the three-source checks to validate the corrected
grains and measures against one settled Airbyte source snapshot. Source
advancement during a run requires replay after settlement, not a new data
quality flag. Record bounded build and representative query times without a
whole-dashboard load.

Pause only for failed source conservation, a consumed-field semantic
incompatibility, a mandatory-answer violation after the source has settled, or
an unavailable remote database after repository work is complete.

### 21F - Curate safe virtual Superset semantics

Convert datasets 200–202 in place to virtual Superset datasets whose SQL is
only `SELECT *` from their three materialized database owners. Preserve the
dataset IDs so their existing charts remain attached. Apply all applicable
calculations as virtual Superset metrics or calculated columns; create no
physical SQL object for presentation.

For the assignment/Workday dataset:

1. make every location metric count distinct `target_org_unit_uid`;
2. make every responsibility metric explicitly count assignment UID, team UID,
   or supervisor UID according to its name;
3. calculate daily unique reach from targets with reporting in the selected
   Workday and cumulative unique reach from the target cumulative flag;
4. keep positivity and intervention coverage as ratios of summed numerators
   and denominators, never averages of row ratios;
5. keep Temphos millilitres and growth-regulator grams separate;
6. remove or stop exposing vague `Count`, `Reached`, raw cumulative, and generic
   row-count choices;
7. make only valid dimensions groupable/filterable and keep technical lineage
   unavailable as ordinary chart dimensions; and
8. add concise metric/column descriptions that name their entity, period,
   denominator, and non-additive behavior where applicable.

Update the field and intervention datasets with the Arabic breeding-source
type label and remove the dropped JSON metadata. Validate every managed metric
through Superset and its rendered SQL. Certification or metric folders are not
required and no Superset feature flag or runtime setting changes in this step.

### 21G - Create the two bounded drill charts without dashboard mutation

Do not update any dashboard layout, metadata, native filter, tab, ownership, or
publication state. Inspect the user's current charts and dashboard additions
read-only and validate their semantics where they consume a changed
column/metric. Patch an existing chart only when the Step 21 dataset correction
would otherwise leave its saved query semantically wrong or broken.

Create these two unattached charts for the user to place manually:

1. a full-width Target Location Summary grouped by
   `target_org_unit_uid`, with readable geography, assignment/team context,
   reported Workdays, submissions, inspections, positivity inputs and ratio,
   interventions, separately unitized product quantities, campaign reach, and
   latest report time; and
2. a full-width Assignment Responsibility Summary grouped by
   `assignment_uid`, with target, team, supervisor, planned day, actual
   reporting days, reporting status, outputs, and latest report time.

Both tables use the existing horizontal filters, support target/team
cross-filtering where semantically applicable, and export the grouped result.
Do not add another permanent target filter, decorative indicators, generic
audit information, dashboard notes, or a weaker substitute chart. Do not add
either chart to a dashboard; report their stable titles and IDs for manual
placement.

Acceptance requires one row per target in the first summary, one row per
assignment in the second, exact filtered totals, correct shared-target
behavior, correct selected/all-Workday semantics, successful exports, and
sequential saved-query acceptance. All dashboards must have unchanged
fingerprints.

### 21H - Publish the standalone dataset semantics guide last

Only after the final SQL names, Superset metrics, and two summaries pass,
create a concise standalone
[`activities/lsm/LSM_VILLAGE_WORKDAY_STATUS_USAGE_GUIDE.md`](LSM_VILLAGE_WORKDAY_STATUS_USAGE_GUIDE.md). It stays outside
the Superset dashboard and is suitable for the user to distribute or retain
separately.

The guide must explain:

- what one assignment/Workday row means and why each live assignment has six
  rows;
- planned Workday versus selected/actual Workday;
- which context repeats and which submitted measures aggregate once;
- assignment responsibility versus unique target-location identity;
- how shared targets and soft-deleted/reassigned assignments behave;
- safe additive, distinct-entity, cumulative, ratio, status, product-unit, and
  intervention-selection metric use;
- which groupings are non-additive or require a selected/as-of Workday; and
- one short worked example showing a single assignment across six days and a
  target shared by two teams.

It must use the final visible metric names, remain operational rather than
audit-oriented, and link to the owning contract instead of becoming a second
semantic authority. Add only the necessary README route after the guide
exists. Review and stage explicit paths, record dated acceptance, and commit
the bounded database, Superset, and guide slices with normal repository commit
flow.

Step 21 is accepted when the three field datasets conserve their declared
sources, the assignment/Workday grain and unique-location distinction are
unambiguous, unsafe metric names and expressions are absent, the two unattached
drill charts pass, every dashboard remains unchanged, and the
standalone semantics guide describes the accepted implementation exactly.

## Step 22 - Materialize The Supervision Event Fact

This step completes the supervision half of the event-fact boundary accepted
in Step 18. It creates one exact source projection for the supervision form,
one virtual Superset dataset over that materialization, and only metrics that
remain truthful on the un-reconciled submitted-entry grain. It does not change
a dashboard, attach a chart, select a latest report, reconcile supervisor
values against field evidence, or replace the field fact as the canonical
source for field-calculable results.

### 22A - Lock the supervision event grain and source fields

`lsm_work.lsm_supervision_event_fact` has one row per active supervision
submission UID + active event ID. `event_role` is `submission_root` or
`reported_team_entry`. Root Workday, visit date, submission/form times,
submitting supervisor, and creator context repeat onto the reported-team
entries. A selected field team is present only on a reported-team entry
because one submission may contain several teams.

The fact reads the accepted observed submission/value path plus active events.
It does not read `lsm_supervision_observed_detail`, `pivot`, raw form JSON, or a
metric projection. Preserve the submitted typed values for cumulative covered,
cumulative remaining, source-reported performance, temporary/permanent/
initiative/local-authority source management, sources requiring heavy
equipment, tires collected, supporting community teams and participants, and
official/community supporting parties. The supporting-parties field is
mandatory free text and must be read from the canonical text value, not JSON.

Retain submission/event/version identity, consumed canonical element IDs,
recorded assignment and explicitly named submission org-unit context,
submitting supervisor and selected-team UID/code/name, recorded creator, and
current supervisor/team occupant first names, logins, and user UIDs. Add no
canonical-value JSON payload, generic audit columns, derived SQL ratio, latest
row, or fabricated target context.

### 22B - Build and accept the materialized fact

Add the build and parity check as the next numbered LSM SQL scripts. The check
snapshots active source submissions, events, and canonical values once and
proves:

1. exact source-event conservation and unique fact/submission-event keys;
2. one root per active submission and exact root/reported-team roles;
3. exact typed-value parity for every consumed field, including supporting
   parties from `value_text`;
4. root Workday/date context repeated without changing detail values;
5. selected Team retained exactly on reported-team entries and absent on roots;
6. recorded creator and current occupant enrichment preserves every event row;
7. separate submissions for the same supervisor/team/Workday remain separate;
8. no dependency on `pivot`, raw form JSON, the old supervision detail view,
   or a metric projection; and
9. bounded build and representative filtered-query runtime.

Add the fact to the repository-owned manual refresh after team identity and
before dependent supervision serving projections. The reference target-list
refresh remains separate.

Pause only for failed event/value conservation, a newly observed incompatible
template version, a source field that no longer has the profiled type or event
role, or an unavailable remote database after repository work is complete.

### 22C - Preserve only applicable common dimensions

The conformed supervision dimensions are:

```text
Workday
Operational Supervisor
Team
```

The recorded submitting-assignment organization unit and its governorate
remain explicitly named source context. District and subdistrict context are
not provided because they are not attributes of a governorate-level
supervision assignment. This source context is not the selected field team's
target geography. A field team may span multiple districts or governorates,
so the fact and Superset dataset must not expose Governorate, District, or
Target Location as conformed supervision filters, infer one from team
identity, or duplicate a reported-team entry across target assignments.

No multi-select bridge is built in this step. The current form has one
SelectOne Workday, one Team reference, numeric fields, and free-text supporting
parties; it has no SelectMany field.

### 22D - Create one virtual Superset dataset and safe metrics

Create one virtual Superset dataset whose SQL is only:

```sql
SELECT *
FROM lsm_work.lsm_supervision_event_fact
```

Curate source-grain counts for supervision submissions, reported-team entries,
supervisors reporting, and distinct field teams reported. Curate explicitly
named submitted-entry sums for temporary, permanent, initiative, local-
authority, heavy-equipment, tires, supporting-community-team, and community-
participant outputs. Keep official/community parties as submitted text.

Cumulative covered, remaining, and source-reported performance stay available
as columns but receive no default additive metric: they are team/Workday
snapshots and must not be summed across Workdays. Repeated team/Workday reports
remain source-visible and are not silently collapsed. Any latest-report
selection, multi-team cumulative composition, field comparison, or
reconciliation remains a later targeted projection.

Apply complete column/metric descriptions, primary Workday datetime, and only
the three applicable common filter mappings. Validate the saved virtual SQL,
metadata, bounded queries, raw-text export, person labels, and metric
expressions. Create or update no chart, dashboard, layout, native filter,
owner, publication state, or presentation asset.

### 22E - Close the bounded slice

Record current dynamic counts, conservation results, build/query runtime,
virtual dataset ID, curated metric set, and the deliberate geography/latest-
report exclusions in dated provenance. Update only the owning contracts,
README route, refresh operations text, and Superset asset registry. Review the
diff, stage explicit paths, and commit the database and Superset/acceptance
slices separately.

Step 22 is accepted when the materialized fact conserves every active
supervision event and consumed typed value, the supporting-parties text is
visible, the virtual dataset exposes complete metadata and safe metrics, the
manual refresh replays the fact in dependency order, and all dashboard assets
remain unchanged.

Accepted on 2026-07-19. The remote materialization, 16-check parity suite,
concurrent refresh, virtual Superset dataset `204`, 95-column metadata,
12 curated metrics, bounded MCP queries, and zero-chart isolation are recorded
in
[lsm026](provenance/lsm026_supervision_event_fact_acceptance_2026-07-19.md).
Submitting-assignment geography is exposed only as explicitly named source
context; selected-team target geography remains outside this event grain.

## Step 23 - Add Reusable Organization-Unit Geography And LSM Location Maps

Status: accepted on 2026-07-19. The shared point reference, two virtual map
datasets, and three unattached draft charts passed the recorded acceptance.
The existing Yemen tile endpoint had an expired TLS certificate, so the charts
use Superset's built-in OpenStreetMap fallback pending visual review.

This step adds one shared organization-unit point reference and three bounded
LSM map charts. It does not add coordinates to LSM facts, infer individual
breeding-source GPS positions, change an existing dashboard, create a
governorate progress choropleth, or introduce a new physical LSM metric table.

### 23A - Build the shared point reference

Create a materialized `ref_core.platform_org_unit_point` at one platform
organization-unit UID. Join `ref_core.platform_org_unit.org_unit_code` to
`dims.m_villages_locations.location_ppc_code`, retain WGS84 longitude and
latitude plus a Point geometry, and accept only coordinates within the Yemen
source extent. The source code and platform org-unit code are unique; the
build must not multiply organization units.

Add a unique UID index, code index, spatial index, a parity check, and a
separate concurrent refresh script. This reference refresh is manual and
independent from the hourly LSM observation refresh.

The accepted point companion is reusable by future activities that target the
same organization units. LSM virtual datasets join it by target org-unit UID.

### 23B - Create the two virtual LSM map datasets

Create:

```text
LSM Field Observation Location Map
LSM Intervention Location Map
```

The field-observation map dataset is a virtual SQL projection over production
`breeding_source_inspection` rows from
`lsm_work.lsm_field_event_fact` plus the shared point companion. It retains
the event key, Workday, target, target-derived geography, Operational
Supervisor, Field Team, source type, submitted length/width/depth bands,
larval result, intervention-presence count, and person-readable responsibility
columns. Its principal metric is distinct inspected event count.

The intervention map dataset is a virtual SQL projection over
`lsm_work.lsm_field_intervention_selection` plus the shared point companion.
It retains one inspection/intervention choice, bilingual labels, common
dimensions, source type, and `selected_inspection_count`. It contains no
copied event quantities or positivity measures.

Both datasets use numeric longitude and latitude, filter null locations, and
keep the established common dimension names. Curated calculations remain
Superset dataset metrics or calculated columns unless the map plugin cannot
express a required post-group category safely.

### 23C - Create three draft map charts

Create these charts without attaching them to any existing dashboard:

1. `LM01 · Intervention Types By Target Location`
   - Deck.gl Scatterplot;
   - categorical color by the three intervention types;
   - location tooltip with intervention count, target, Workday, source type,
     Team, and Supervisor;
   - an Intervention Type filter can isolate overlapping multi-select choices.
2. `LM02 · Breeding-Source Size Bands By Target Location`
   - use the submitted categorical length, width, and depth bands;
   - no derived area, volume, or large-source grade;
   - choose Scatter or a flat Hex concentration presentation only after the
     saved query proves which one remains readable with repeated sources at
     the same village coordinate.
3. `LM03 · Breeding-Source-Type Concentration`
   - flat Deck.gl Hex map;
   - summed distinct inspection weight;
   - source-type filtering and target/location tooltip context;
   - no 3D extrusion.

Use the existing Yemen tile URL. OSM is only a tested fallback. Configure map
charts as native-filter receivers and not cross-filter emitters. Superset MCP
does not advertise Deck.gl chart schemas; use the supported Superset UI/save
path or an exact repository-owned chart definition. Do not substitute a
weaker non-map chart because of automation.

### 23D - Validate and close

Validate:

1. exact point-reference uniqueness and source-coordinate parity;
2. current LSM target/event/selection coordinate coverage;
3. event and selection counts before and after the virtual joins;
4. Workday, Governorate, District, Supervisor, and Team filter semantics;
5. intervention-type, source-type, and size-band category parity;
6. row limits, query runtime, tile loading, viewport, legends, and tooltips;
7. no implication of source-level GPS precision;
8. no chart query that multiplies intervention selections or event measures;
   and
9. unchanged fingerprints for existing dashboards.

Record the dynamic acceptance counts, dataset/chart IDs, query runtimes, and
any manual visual handoff in dated provenance and the Superset asset registry.
Review the diff, stage explicit paths, and commit the shared reference and LSM
map slices in bounded commits.

After the three point/concentration maps are accepted, the reusable
governorate boundary-part reference may be built as a separate continuation.
It does not consume an initial management chart slot unless a reviewed
polygon metric adds value beyond the target-location maps.

## Step 24 - Refine Source-Size Screening And Concentration Maps

Status: accepted on 2026-07-19. Dataset `205` owns the calculated screening
category, chart `728` uses it without implying an equipment decision, and
chart `729` uses readable 5-km flat Hex cells. Category conservation, exact
saved-query replay, draft isolation, and unchanged dashboard fingerprints are
recorded in
[lsm028](provenance/lsm028_geospatial_map_refinement_2026-07-19.md).

This step changes only virtual dataset `205` metadata and draft charts `728`
and `729`. It does not change a physical SQL surface, LM01, a dashboard,
native filters, or chart attachment state.

### 24A - Curate the size-screening category

Add one Superset calculated column to
`lsm_field_observation_location_map`. Categorize each size-applicable
inspection as:

1. `Multiple large dimensions` when at least two submitted bands are
   length greater than 10 m, width greater than 10 m, or depth greater than
   2 m;
2. `Large footprint` when length or width is in its highest band after the
   first category;
3. `Deep source` when depth is in its highest band after the first two
   categories; or
4. `No large dimension` otherwise.

The category is a screening aid. It must not be named or described as
`Wheel Loader Required`, an exact measurement, area, volume, or confirmed
equipment need. Retain the exact submitted length, width, and depth bands in
the LM02 tooltip.

### 24B - Correct the Hex concentration presentation

Keep LM03 as a flat Deck.gl Hex map. Set its cell radius to 5,000 metres and
remove Breeding Source Type from the aggregated cell tooltip. Breeding Source
Type remains a dataset/native-filter dimension for selecting one or a small
group of types. Do not replace the concentration cells with points or add 3D
extrusion.

### 24C - Apply and accept the bounded update

Use guarded repository automation to:

1. update LM02's title, description, color dimension, params, and exact saved
   query context;
2. update only LM03's radius, tooltip, params, and exact saved query context;
3. execute both saved queries;
4. prove the four LM02 categories are mutually exclusive and conserve every
   mapped size-applicable inspection;
5. confirm both charts remain draft/unattached and every dashboard fingerprint
   is unchanged; and
6. record the accepted dataset/chart state in dated provenance and the asset
   registry.

Step 24 is accepted when dataset `205` owns the checked calculated metadata,
LM02 and LM03 render their intended saved query grains, and no dashboard or
unrelated chart changes.

## Step 25 - Add Bilingual Size-Screening Companions

Status: accepted on 2026-07-20. Dataset `205` now exposes scalar English and
Arabic category/rule metadata. Unattached charts `734` and `735` provide the
four-row bilingual glossary/count table and inspection-share donut. Saved
queries, category conservation, distinct-location semantics, common filter
metadata, categorical cross-filter emission, LM02/LM03 filter reception, and
unchanged dashboard fingerprints are recorded in
[lsm029](provenance/lsm029_geospatial_screening_companions_2026-07-20.md).

This step does not change virtual SQL, a physical database surface, an
existing chart, or a dashboard.

### 25A - Add bilingual calculated metadata

Retain `large_source_screening_category` as the English category and add:

```text
large_source_screening_category_ar
large_source_screening_rule_en
large_source_screening_rule_ar
```

Use scalar Superset calculated columns rather than JSON. Both categories are
groupable and filterable. The rule columns are groupable for the glossary and
not exposed as redundant filters.

### 25B - Create the two unattached companions

Create:

1. `LM04 · Potential Large-Source Screening Guide And Counts`
   - four-row aggregate table;
   - English and Arabic category/rule columns;
   - distinct mapped inspection and target-location counts;
   - no totals because locations can appear in multiple categories.
2. `LM05 · Potential Large-Source Inspection Share`
   - donut grouped by the mutually exclusive English category;
   - mapped size-applicable inspection count only;
   - category, count, and percentage labels;
   - no location measure.

Once attached and included in filter scope, both charts can receive compatible
native filters and emit the scalar screening category as a cross-filter. Keep
them unattached for reviewed placement.

### 25C - Validate and close

Prove that the table and donut contain the same four inspection categories,
their counts conserve the mapped size-applicable population, bilingual labels
and rules are non-null, common dimensions remain filterable, LM02 and LM03
accept category and Workday filters, and every dashboard remains unchanged.

## Completion

The sequence is complete when the remote `lsm_work` path, selected metrics,
Superset datasets/charts/dashboard, first-production validation, daily checks,
canonical/version field roles, conformed native filters, team-position occupant
presentation, and saved-asset registry are all live and mutually consistent;
every unresolved item is visible and narrowly owned; and management/M&E can use
person-readable team/supervisor progress views for normal operational feedback
from Day 1 through closeout. The assignment/Workday dataset must also have
accepted unique-location and responsibility semantics plus its standalone
usage guide.
