# LSM Observed Layer Contract

Date: 2026-07-15

Status: accepted for build

## Purpose

This contract defines the source-faithful observed layer for the July 2026 LSM
activity. It converts active DataRun submissions, events, and canonical values
into stable grains without inventing planned scope, operational results, or
business reconciliation.

## Accepted Inputs

```text
public.project
public.activity
public.assignment
public.team
public.team_managed_teams
public.org_unit
public.data_template
public.data_template_version
public.canonical_element
public.option_set
public.option_value
public.data_submission
public.events
public.tall_canonical
ref_core.activity_template_scope
ref_core.relationship
ref_core.target_list
```

No pivot table, submission raw JSON, other domain work schema, or observed row
from a previous activity may feed the LSM observed layer.

## Selectors

Only active submissions for activity `GipTtuKF85W` and these template UIDs are
accepted:

| template UID | role |
| --- | --- |
| `Eelt7ZePvz0` | field work |
| `QIMwgBqVsqW` | supervision |
| `gGyX1CVnOaw` | larvicide movement |
| `Ls9TW9eSlYH` | outdoor entomology |
| `ONIaOpzoYAe` | indoor entomology |

The corresponding pair must exist in `ref_core.activity_template_scope`.
Missing eligibility is a quality issue and must not be repaired from observed
rows.

## Active Source Filters

An active submission satisfies:

```text
NOT COALESCE(data_submission.deleted, false)
AND data_submission.deleted_at IS NULL
```

An active event satisfies:

```text
events.deleted_at IS NULL
```

Canonical values are accepted only when joined to an active submission and its
active event through both `submission_uid` and `instance_key = event_id`.
Submission status is retained but null status is not an exclusion.

## Metadata And Value Precedence

1. Template UID selects the form.
2. Submission `template_version_uid` and `template_version_no` describe the
   recorded source version.
3. `canonical_element_id` and `canonical_path` identify the field.
4. Current `data_template.version_uid` and current-version field JSON define
   whether a canonical field is part of the live model.
5. Typed values in `tall_canonical` are preferred for calculation; canonical
   text, number, boolean, JSON, and reference representations remain available
   for lineage.
6. `option_value` resolves an Option UID. Team and OrgUnit semantic references
   resolve against their owning platform registries. An unresolved reference is
   retained and status-bearing.

Field codes/labels are not join authority. The current metadata reconciliation
may normalize a configured `de_` code prefix only to prove that the configured
field maps to the canonical `safe_name`; implementation joins values by
canonical element ID.

## Output Surfaces And Grains

### `lsm_work.lsm_scope_readiness_projection`

One row per eligible active assignment UID + template UID. It contains current
assignment/team/target labels, accepted template role, current-version metadata,
permission/eligibility state, current supervisor context where applicable,
snapshot/live membership, and observation counts. Its time perspective is
explicit. It is a projection of accepted references and does not create scope.

### `lsm_work.lsm_observed_submission`

One row per active submission UID. It contains:

- activity/template/version lineage;
- recorded assignment/team/target context from the submission;
- separately resolved current assignment/team/target context;
- root event ID, workday option/code, source date, creation/modification dates;
- production classification and entomology phase;
- root/detail/value counts; and
- current-version, eligibility, context, and quality statuses.

A submission with no detail event remains present.

### `lsm_work.lsm_observed_value`

One row per active submission UID + canonical element ID + instance key. The
declared key also includes the tall source row ID for defensive traceability,
but the build/check must reject duplicate canonical keys.

It retains root/detail event context, repeat family, current-field flag,
canonical metadata, canonical text/number/boolean/JSON values, reference
UID/type, resolved option/team/org-unit labels where applicable, and all
submission lineage.

### `lsm_work.lsm_field_work_observed_detail`

One row per active field `breedingsources` detail event. Root context and all
current field-work detail values are projected without aggregation. A field
submission with no detail is retained in `lsm_observed_submission`, not
manufactured as a detail.

### `lsm_work.lsm_field_event_fact`

One materialized row per active field submission UID + active event ID. An
explicit `event_role` separates `submission_root` from
`breeding_source_inspection`. It preserves the root answer to
`presence_of_breeding_sites` as submission context on the root and every
inspection row. Every inspection-specific value remains on its own event
instance. The fact retains the consumed typed values, stable option identity,
bilingual breeding-source-type labels, submission/form times, workday
metadata, recorded assignment/team/target context, target-derived geography,
current supervisor context, recorded creator identity, current team-position
occupants, target-list membership, and source lineage. The complete
non-pivoted canonical value set remains authoritative in
`lsm_work.lsm_observed_value`; the fact does not duplicate it as JSON.

This is the pay-once current field-template fact. It is rebuilt from the same
accepted canonical source path as the live observed views. It does not use
`pivot`, combine values from different event instances, select a latest
submission, or manufacture an inspection for a root-only submission.

### `lsm_work.lsm_supervision_event_fact`

One materialized row per active supervision submission UID + active event ID.
An explicit `event_role` separates `submission_root` from
`reported_team_entry`. Root Workday, visit date, submission/form times,
submitting supervisor, and recorded creator context repeat onto every
reported-team entry. Selected Team and submitted management outputs remain
local to their own detail event.

The fact retains the recorded assignment and submission organization unit,
its explicitly named governorate context, submitting supervisor and
selected-team UID/code/name, current team-position occupants and logins,
consumed canonical element IDs, source-reported cumulative fields,
per-workday source-management outputs, community teams and participants,
tires, heavy-equipment needs, and the submitted free-text official/community
supporting parties. District and subdistrict are not attributes of the
governorate-level supervision assignment and are not exposed. The supporting
parties field is a canonical text value, not JSON or an option set.

This is the pay-once current supervision-template fact. It reads the accepted
observed submission/value path plus active events, not
`lsm_supervision_observed_detail`, `pivot`, raw form JSON, or a metric
projection. It selects no latest report, derives no ratio, reconciles no field
evidence, and manufactures no target geography.

### `lsm_work.lsm_supervision_observed_detail`

One row per active supervision `details` event. It preserves submitting
supervisor team, selected team reference, workday/date, cumulative progress
fields, and other raw summary values. No latest-row choice or field-truth
reconciliation occurs here.

### `lsm_work.lsm_larvicide_movement_observed_detail`

One row per active movement `journal` event. It preserves the selected team
when submitted, product, unit, movement, and all six reported quantity
components. A missing Team remains source-faithful here; movement-specific Team
applicability belongs to the authority/metric layer. Product/unit normalization
also belongs to that later layer, not observed source.

### `lsm_work.lsm_entomology_observed_detail`

One row per active indoor/outdoor detail event with explicit repeat family
(`habitats` or `adultClassification`). Root-only entomology visits remain in
`lsm_observed_submission`. Detail values are preserved generically and the
authority layer may project form-specific measures.

## Root And Detail Rules

- `parent_event_id IS NULL` identifies a root event.
- `parent_event_id IS NOT NULL` identifies a detail/repeat event.
- `canonical_element.parent_repeat_id` and the parent canonical element define
  repeat family; event order does not define business identity.
- A repeat container value may exist at the root. It is lineage, not a detail
  measure.
- Detail metric values must be joined by their own `instance_key`; values from
  different repeat instances must never be combined before detail projection.

The current profile has one root event per active submission. The check treats
zero or multiple active roots as a visible invariant failure.

## Recorded And Current Context

Recorded submission fields are source lineage:

```text
assignment_uid
team_uid
org_unit_uid
```

Current assignment context is resolved separately from current
`ref_core.relationship` assignment scope. It may differ after source changes.
The observed layer exposes both and never overwrites recorded context.

Current managed-team links are `current_operational_context`. They can answer
which supervisor currently manages a field team or whether a selected team is
currently reachable. They are not historical evidence of who managed the team
at submission time.

## Version Behavior

Current-version fields own the live metric model. An active submission on an
older version remains in submission/value/detail lineage with
`current_template_version_flag = false`.

An older-version value may feed a live metric only when its canonical element
ID/path is present in the current version with a compatible data/semantic type.
Otherwise it stays observed with `not_in_current_version`. A production row on
an unexpected version creates a quality issue; it is not silently deleted.

## Classification

The observed layer implements the production and entomology rules in
[`LSM_2026_OPERATIONAL_ANALYTICS_CONTRACT.md`](LSM_2026_OPERATIONAL_ANALYTICS_CONTRACT.md):

- field/supervision operational date before `activity.start_date::date`:
  `training_test`;
- field/supervision operational date at/after `activity.start_date::date`:
  `production`, using source date and falling back to submission creation date
  only when source date is missing;
- larvicide opening/closing: `production`, including official pre-start
  warehouse balances;
- other larvicide movements before the activity start date: `training_test`;
- other larvicide movements at/after the activity start date with a selected
  workday: `production`;
- entomology source date from `2026-07-12` up to
  `activity.start_date::date`:
  `production` + `pre_campaign`;
- earlier entomology: `training_test`;
- entomology at/after the activity start date: `production` +
  `during_or_unclassified` until a
  post boundary is accepted; and
- missing applicable source date: `unclassified_missing_source_date`.

Late arrival affects availability recency, not phase, when the source date is
present.

## Corrections And Deletions

The layer is rebuilt from current active source state. It is not an immutable
event history. A corrected submission UID replaces its analytical projection
on rebuild; submission creation, entry start/finish, selected workday/date, and
modification fields preserve available operational/correction context. Airbyte
metadata and event/tall transformation timestamps do not define operational
time, ordering, tie-breaking, quality, or BI fields. Deleted source rows
disappear from active facts and are reconciled by dynamic source-conservation
checks.

No first/last/latest detail selection occurs in observed surfaces.

Multiple active submissions for the same team, target, and workday remain
separate observed facts. A downstream target/workday status may aggregate all
of them, but it must not silently retain only the latest row or allow one
submission's root answer to overwrite another's.

## Zero-Row Behavior

- The schema and every view must build when any or all configured forms have no
  observations.
- Readiness rows are left-joined to observations, so configured forms/teams/
  targets do not disappear.
- Observed/detail surfaces may validly return zero rows.
- A missing numeric value remains null; only metric/readiness projections may
  express a count of observed rows as zero.

## Quality Status

Observed rows carry composable statuses rather than one opaque score. At
minimum expose:

- activity/template eligibility;
- current/older template version;
- current-field compatibility;
- root/detail integrity;
- recorded assignment/team/target resolution;
- recorded/current context match;
- workday/source-date applicability;
- option/reference resolution; and
- production/phase classification.

Unresolved or warning rows remain visible. Only source active filters and fixed
activity/template selectors exclude rows.

## Dependency Isolation

Checks must prove that definitions do not depend on:

- `pivot.*`;
- submission raw JSON as the durable value path;
- another `*_work` schema;
- previous LSM activity UIDs; or
- a removal-bound compatibility object.

## Verification

The observed build check must prove:

1. active submission conservation by template/version;
2. one root event per observed submission;
3. active event and canonical value conservation;
4. unique declared keys;
5. root/detail/repeat-family integrity;
6. no loss of submissions without details;
7. current-field reconciliation and older-version visibility;
8. recorded/current context separation;
9. reference-resolution visibility;
10. production/phase classification behavior, including late baseline arrival;
11. zero-row-safe definitions; and
12. isolation from forbidden dependencies.
