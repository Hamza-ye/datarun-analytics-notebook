# DataRun Activity Operational Topology Discovery Playbook

Date: 2026-07-14

Status: reusable read-only onboarding playbook for current and future DataRun
activities.

## Purpose

Use this playbook when a new or unfamiliar DataRun activity must be understood
before domain modeling begins.

Given an activity UID, the profile should answer:

```text
Which operational actors, targets, forms, permissions, selectable entities,
and observed submissions make up this activity, and which candidate meanings
are safe starting inputs for later domain layers?
```

The result is an operational-topology starting point. It is not a domain model,
ledger, denominator, metric, dashboard, or declaration that candidate meanings
are accepted.

This playbook packages DataRun's reusable platform semantics so an activity
owner does not need to explain them again for every activity. The owner should
only need to supply the activity UID, the business purpose if known, and answers
to genuinely activity-specific semantic questions that evidence cannot settle.

## Governing Documents

Read these in order before profiling:

1. [PLATFORM_CANONICAL_SOURCE_CONTRACT.md](PLATFORM_CANONICAL_SOURCE_CONTRACT.md)
2. [REFERENCE_LIST_LAYERING_CONTRACT.md](REFERENCE_LIST_LAYERING_CONTRACT.md)
3. [LAYER_SURFACE_RECONCILIATION_2026-07-03.md](LAYER_SURFACE_RECONCILIATION_2026-07-03.md)
4. [REF_CORE_MINIMAL_SPINE.md](REF_CORE_MINIMAL_SPINE.md)

Those contracts govern this playbook. This document does not replace them.

Do not read activity-specific worksheets such as AMDD, routine supply, or ICCM
by default. Read one only when it covers the same activity or the user requests
an explicit comparison. It may provide corroborating evidence, but never
default roles, topology, field meanings, or algorithms for the new activity.

## Required Input

Minimum input:

```text
activity_uid: required
```

Useful optional input:

```text
known business purpose
owning domain or program
expected activity window
specific questions the later model must answer
known upstream conventions or deliberate workarounds
```

If only a code or name is supplied, resolve it to a unique activity UID and
report the candidates. Do not silently select by code or name.

## Proportionality Rule

This is one discovery pass and one coherent profile, not a sequence of gates.

- Profile only relationships and template structures present in, or materially
  relevant to, the activity.
- Mark a non-applicable graph or field class briefly; do not manufacture a
  section of ceremony around its absence.
- Keep non-blocking warnings visible without turning them into prerequisites.
- Ask the owner only about meanings that evidence cannot settle and that affect
  the next requested layer.
- Do not create database objects, decision registers, addenda, or downstream
  contracts merely to complete this playbook.

The depth of the profile should be proportional to the activity's actual
network. A simple reporting activity should produce a simple topology.

## DataRun Operational Grammar

These meanings apply to every activity unless the platform contract changes.

| source concept | reusable platform meaning | safe profile claim | claim that requires separate domain authority |
| --- | --- | --- | --- |
| `project` | administrative container for activities | the activity belongs to this recorded project | project membership defines domain meaning |
| `activity` | operational workflow, reporting period, or campaign context | activity identity, status, configured dates, and project context | activity alone defines template role, target type, denominator, custody, or metric meaning |
| `data_template` | form shape | template identity and metadata source lane | template code/name alone defines business semantics |
| `assignment` | team/persona assigned to an org unit for an activity | planned operational scope at assignment grain | observed submissions, ownership, custody, or durable target identity |
| `assignment.forms` | forms configured on an assignment | planned template scope for that assignment | the assigned team can necessarily submit without permission evidence |
| `team.form_permissions` | forms and actions available to a team | access/sync and submission eligibility | assignment target membership or observed work |
| `assignment.org_unit_id` | internal FK to the assigned platform org unit | resolve through `org_unit.id`, then carry `org_unit.uid` | compare it directly with an org-unit UID |
| `team` | operational persona or position | activity-scoped team identity and capability context | a person, facility, store, custodian, or domain role by itself |
| `team_user` | occupancy of a team/persona by an app user | current recorded occupancy and lineage | merge two teams because one user occupies both |
| `team_managed_teams` | one team may select/sync another team | planned selectability or managed-team reachability | custody, movement, responsibility, or an observed selection |
| `org_unit` | platform place, target, jurisdiction, or operational context | platform identity, hierarchy, and recorded assignment context | health-facility/store/target role from level, name, or submissions alone |
| `org_unit_group*` | curated classification or membership overlay | declared group membership and its source standing | universal identity, custody, or target authority without a named contract |
| template `Team` field | a form field whose value references a team | field can record a selected team; observed value resolves by UID | every managed team was selected or the selected team owns stock/work |
| template `OrgUnit` field | a form field whose value references an org unit | field can record a selected org unit; observed value resolves by UID | selected org unit is a durable target or custodian without domain review |
| option field | a value selected from an option set | option identity and labels under its option set | label text alone is a stable semantic key |
| `data_submission` | current submitted-form header and state | observed submission, recorded team/assignment/org-unit/template context | planned scope, target denominator, or correction history not retained upstream |
| `events` | transformed event/root/detail lineage | event structure and source trace | business-effective time from transformation time |
| `tall_canonical` | transformed typed field values | observed values resolved through metadata | planned relationships or field semantics inferred only from observed values |
| `pivot.*` | manually refreshed compatibility projection | reconciliation and historical comparison | current source authority or proof of absence |
| `_airbyte_*` columns | replication metadata | sync lineage only | business time, precedence, identity, or domain meaning |
| `properties_map` | activity-specific extension/workaround storage | source evidence after each key is explicitly profiled | generic DataRun relationship contract or default domain authority |

Use platform UIDs as stable selectors. Codes, names, labels, internal IDs, and
property values remain descriptive or lineage fields unless a separate contract
promotes them.

## Topology To Produce

Profile four connected but separate graphs.

### 1. Planned eligibility graph

```text
project
-> activity
-> assignment
-> assigned team/persona
-> assigned target org unit
-> assignment.forms
<-> team.form_permissions
-> eligible activity/template/team/target context
```

An assignment is planned scope even when it has no submission. A submission is
not required for the assignment or target relationship to exist.

### 2. Persona, occupancy, and reachability graph

```text
team/persona
-> team_user occupancy
-> app user

team/persona
-> team_managed_teams
-> selectable team/persona
```

Keep persona, occupant, and selectable-team relationships separate. One user
may occupy multiple personas. One org unit may contain multiple operational
team contexts. Neither case permits collapsing the teams.

### 3. Template and selection graph

```text
eligible template
-> template versions
-> canonical elements
-> repeat structure
-> Team / OrgUnit / Option reference fields
-> possible selection authority
```

For each reference field, distinguish:

- field capability: what entity type the form can record;
- planned selection universe: which entities are selectable according to an
  explicit platform relation such as `team_managed_teams`;
- observed selection: which entity UID appears in submitted values; and
- candidate business meaning: what the selected entity may mean in this
  activity, pending domain confirmation.

### 4. Observed participation graph

```text
active data_submission
-> recorded activity/template/version
-> recorded assignment/team/org unit
-> events root/detail lineage
-> tall_canonical typed values and selected references
```

Observed participation validates, contradicts, or consumes planned topology. It
does not create missing planned identity, eligibility, responsibility, target
membership, or selectability.

## Read-Only Discovery Procedure

### Step 1 — Resolve activity identity and standing

Record:

- project UID, code, name, and disabled state;
- activity UID, code, name, disabled/deleted state where available;
- configured start/end dates;
- created and last-modified source dates;
- current assignment, team, template, and submission counts; and
- database/source watermark used for the profile.

Treat activity dates as configured platform metadata. Describe their candidate
meaning; do not assume they are reporting, campaign, submission, or effective
dates without evidence or owner confirmation.

Declare the topology time perspective explicitly. Current assignment,
permission, occupancy, managed-team, and group relations describe the source
standing at the profile watermark. Do not project them backward onto older
submissions unless immutable revisions, retained snapshots, or another accepted
historical source supports that claim.

### Step 2 — Profile activity/template eligibility

Start from `ref_core.activity_template_scope` when it exists, then reconcile it
to current `public` source rows.

For every activity/template pair, report:

- assignment-form rows and active assignments;
- assigned teams and resolved target org units;
- teams with `ADD_SUBMISSIONS` permission;
- assignment-without-permission and permission-without-assignment differences;
- template disabled/deleted/version standing; and
- canonical field counts, including Team, OrgUnit, Option, Repeat, date/time,
  quantity, and other structurally relevant types.

Template eligibility requires planned assignment-form scope and applicable team
permission evidence where the permission mechanism is present. Activity
membership or observed use alone is insufficient.

Existing `ref_core.activity_semantic_role` and
`ref_core.activity_template_semantic_role` rows are reviewed declarations for
their exact activity/work family. They may describe the profiled activity when
explicitly present, but another activity's declarations are never discovery
defaults.

### Step 3 — Profile assignments and target contexts

At `assignment_uid` grain, preserve:

- activity UID;
- assignment UID and state;
- team UID and state;
- raw `assignment.org_unit_id`;
- resolved `org_unit.uid`, code, name, level, parent context, and state;
- configured assignment forms;
- matching team permissions; and
- any declared group/classification evidence.

Do not classify a target as HF, CHV, store, warehouse, district, or another
domain entity from submissions, names, level, or assignment existence alone.
Produce candidate classifications with their evidence and unresolved status.

### Step 4 — Profile teams, occupancy, and capabilities

At `team_uid` grain, report:

- activity and assignment contexts;
- enabled/disabled standing;
- form permissions and actions;
- team-user occupancy;
- users occupying more than one activity team/persona;
- team assignments to more than one target context;
- managed-team relationships; and
- properties-map keys present, without assigning meaning yet.

The profile may say that a team is eligible for a template or can select a
managed team. It may not call the team a store, distribution team, supervisor,
custodian, reporter, or other domain role until the evidence matrix supports a
candidate interpretation and the domain owner accepts it.

### Step 5 — Profile template structure and selection semantics

Use metadata before values:

```text
data_template
-> data_template_version
-> canonical_element
-> canonical_element_config for output naming only
-> option_set / option_value where relevant
```

For every structurally important element, record:

- canonical element ID and canonical path;
- template and version coverage;
- data type and semantic type;
- repeat parentage;
- labels shown to the user, by language when present;
- option-set identity and values;
- reference entity type; and
- whether current values exist.

For Team fields, compare observed selected team UIDs with activity-scoped
managed-team reachability. Keep unmatched selections visible. The absence of an
observed selection does not invalidate the planned relation.

### Step 6 — Overlay observed participation

Use active `data_submission`, `events`, and `tall_canonical` under the platform
contract. Report by activity/template/assignment/team/target and version:

- active, deleted, and state-relevant submission counts;
- minimum and maximum submission-created and last-modified source timestamps;
- event/root/detail and tall-value reconciliation;
- selected Team/OrgUnit/Option reference coverage;
- observed contexts outside current planned eligibility; and
- templates or planned contexts with no observations.

`event_created_at` and `_airbyte_*` timestamps are transformation/sync metadata.
They must not drive business grouping, precedence, effective time, or tie-breaks.

### Step 7 — Build the candidate semantic evidence matrix

For each proposed activity or template role, provide:

| candidate meaning | grain | supporting platform evidence | contradicting or missing evidence | status | owner question |
| --- | --- | --- | --- | --- | --- |

Use these statuses:

- `platform_fact`: directly established by generic platform relations;
- `candidate_domain_interpretation`: plausible meaning supported by evidence;
- `requires_owner_confirmation`: evidence permits more than one material
  meaning;
- `unresolved_source_gap`: required relation or metadata is missing; and
- `unsupported`: evidence does not support the proposed meaning.

An agent may assign `platform_fact`. It may recommend the other statuses. It
must not convert candidate domain meaning into accepted meaning merely because
one option makes later SQL easier.

### Step 8 — Recommend the next owning layer

Classify each useful output as one of:

- existing generic `ref_core` surface is sufficient;
- new source-authority declaration or relationship candidate is needed;
- domain identity/bridge decision is needed;
- source-faithful observed extraction belongs in the owning domain;
- product/unit, time, movement, denominator, or metric semantics belong in a
  later domain contract; or
- no new surface is required.

Do not build those later layers during topology discovery unless the user
explicitly expands the task.

### Step 9 — Validate and stop

Before handoff, prove:

- activity UID selection is unique;
- assignment targets resolve through the correct internal-ID-to-UID path;
- assignment, team, template, and managed-team grains are unique as declared;
- assignment forms and team permissions are compared separately;
- planned rows with no submissions remain visible;
- observed rows outside planned scope remain visible;
- Team/OrgUnit/Option values resolve by reference UID and type;
- active/deleted filters are explicit;
- current topology is not presented as historical topology without a retained
  historical authority;
- no pivot, `_airbyte_*`, transformation timestamp, observed value, name, or
  code silently became source authority; and
- every proposed meaning uses one of the declared semantic-evidence statuses.

Stop after the topology profile and recommended next-layer boundary. Do not
continue into domain modeling because the network appears understandable.

## Required Deliverable

Default filename:

```text
scripts/upstream/<activity_code>_ACTIVITY_OPERATIONAL_TOPOLOGY_PROFILE_<YYYY-MM-DD>.md
```

The document must be a coherent current position, not a chronological log or a
trail of addenda. It should contain:

1. activity identity and requested business purpose;
2. source standing and profile timestamp;
3. concise operational topology diagram;
4. activity/template eligibility matrix;
5. assignment/team/target matrix;
6. persona occupancy and managed-team reachability;
7. template/reference-field and selection matrix;
8. observed participation overlay;
9. candidate semantic evidence matrix;
10. unresolved owner questions, only where evidence cannot settle meaning;
11. recommended next owning layers and explicit non-goals; and
12. verification performed and queries/scripts used.

Large row lists belong in query output or a companion machine-readable artifact,
not in the narrative document. The main profile should make the activity network
understandable without requiring the reader to reconcile thousands of rows.

## Required Agent Handoff In Chat

Before proceeding to later modeling, surface these points directly to the user:

- what DataRun mechanically establishes;
- the proposed real-world activity picture;
- material interpretations that still need confirmation;
- source gaps that genuinely limit the next layer;
- non-blocking imperfections that can remain visible; and
- the exact recommended next bounded task.

Do not bury a decision needed from the activity owner only in the profile file.

## Failure Modes To Avoid

- Starting from observed submissions and deriving the planned network.
- Copying AMDD, routine, ICCM, or another activity's roles into the new profile.
- Treating no submissions as proof that an assignment, target, or selectable
  relation is wrong.
- Treating a submission as proof that a missing planned relation is correct.
- Collapsing teams because they share a user or org-unit ceiling.
- Treating managed-team reachability as observed work, custody, or movement.
- Treating a selected Team value as planned responsibility.
- Treating `properties_map` as a generic relationship without profiling its
  activity-specific convention.
- Using template names, codes, labels, or current observed categories as stable
  selectors when UIDs and metadata identities exist.
- Letting pivots, `_airbyte_*`, or transformed event timestamps define business
  semantics.
- Applying today's assignments, permissions, occupancy, or managed-team
  relations retroactively to historical submissions without versioned evidence.
- Designing downstream facts, balances, denominators, or dashboards inside the
  topology pass.
- Creating new tables where a read-only profile and existing generic surface
  already answer the question.
- Turning every warning into a blocker or every possible future feature into a
  prerequisite.

## Definition Of Done

The activity topology discovery is complete when a reviewer can answer, without
reading downstream SQL:

```text
Who or what can act?
Against which assigned contexts?
Using which templates?
Under which permissions?
Which other entities can be selected?
What has actually been observed?
Which meanings are platform facts, candidates, or unresolved?
Which later layer owns each remaining question?
```

Completion does not require every domain meaning to be known. It requires the
unknowns to be narrow, visible, correctly owned, and non-blocking unless the next
requested layer truly depends on them.

## Paste-Ready Agent Request

```text
Read scripts/upstream/ACTIVITY_OPERATIONAL_TOPOLOGY_DISCOVERY_PLAYBOOK.md and
its governing contracts completely. Run a read-only operational-topology
profile for activity_uid=<ACTIVITY_UID>.

Treat assignments, forms, team permissions, occupancy, managed-team
reachability, template metadata, reference fields, and observed submissions as
separate evidence classes. Do not derive planned identity or scope from
submissions. Do not inherit roles or algorithms from an activity-specific
worksheet.

Produce the required coherent activity topology profile and surface any owner
questions in chat. Stop after recommending the next owning layer; do not build
domain facts, quantities, denominators, ledgers, metrics, or BI.
```
