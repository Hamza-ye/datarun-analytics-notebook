# Al Jawf Dengue July/August 2026 Operational Topology Profile

Date: 2026-07-27

Status: current source, reference, repeat-tree, and proposed-BI feasibility
profile. This defines the boundary for the next dengue contract. It is not the
fact build, a target-list declaration, an aggregate metric table, or a
dashboard specification.

## Scope And Authority

```text
source_project_id = 01JYF3WWHD1SZS669QNGS16JTB
project_uid       = lOFNXGnsxzr
activity_uid      = VtTAdEjwDOb
activity_code     = dengue_outbreak_investigation_aljawf_jul_aug_2026
```

Shared source and reference semantics remain governed by:

- `PLATFORM_CANONICAL_SOURCE_CONTRACT.md`;
- `REFERENCE_LIST_LAYERING_CONTRACT.md`; and
- `ACTIVITY_OPERATIONAL_TOPOLOGY_DISCOVERY_PLAYBOOK.md`.

The management-provided `dashboard_data.html` is presentation intent with
synthetic data. It helps prioritize the initial BI story, but its values,
teams, targets, thresholds, coordinates, and formulas are not source
authority.

## Settled Campaign Rules

The campaign calendar is driven by the current
`activity.start_date::date`. The configured source value is
`2026-07-26 21:00:00`, so the current operational date anchor is
`2026-07-26`.

The owner-defined campaign window is nine calendar days:

```text
[activity.start_date::date, activity.start_date::date + 9 days)
```

The inclusive current dates are 2026-07-26 through 2026-08-03. Fogging uses
three cycles:

| cycle | campaign days | date offsets |
| --- | --- | --- |
| 1 | 1–3 | 0–2 |
| 2 | 4–6 | 3–5 |
| 3 | 7–9 | 6–8 |

The submitted fogging-cycle option is the fact dimension. The expected cycle
derived from the calendar is quality evidence only.

There is no current source for planned indoor houses, planned outdoor square
metres, planned larval-source totals, or entomology quota/cadence. Those gaps
do not block observed reporting. They do block physical-work completion
percentages.

## Current Source Checkpoint

The replayable read-only profile completed against
`postgresql.lab / datarun_meta` at:

```text
database timestamp: 2026-07-26 23:21:43.026045+00
database timezone:  Etc/UTC
```

Airbyte columns are not business time or activity freshness authority. This
profile uses source identities, source-created/modified lifecycle evidence,
configured activity dates, and submitted operational dates.

Current platform counts:

| source | current standing |
| --- | ---: |
| assignments | 83 total; 78 active; 5 deleted |
| activity teams | 10 |
| active assignment targets | 39 |
| active submissions | 6 |
| active events | 20: 6 roots and 14 repeats |
| active canonical values | 186 |
| event instances without canonical values | 0 |
| duplicate active canonical value keys | 0 |

All 39 assignment targets resolve through their parent, district, and Al Jawf
governorate hierarchy. Nine have a reusable point; 30 do not.

## Current Planned Topology

| teams | assignment capability | targets |
| --- | --- | ---: |
| 101–102 | indoor and outdoor entomology | 13 shared targets |
| 201 | outdoor fogging | 13 |
| 301–307 | old indoor fogging form and larval control | 39 |

There are no activity-scoped managed-team relationships and no Team or OrgUnit
selection fields in the six candidate templates. The source therefore does
not provide a supervisor relationship. Team UID/code remains the operational
persona dimension; current user occupancy does not create supervision or merge
teams.

### Template Scope

`ref_core.activity_template_scope` was refreshed in place at
`2026-07-26 23:13:18.753495+00` and now exposes six activity/template rows:

| role candidate | template UID | template code | assignment rows / teams / targets | add-permission teams | reference status |
| --- | --- | --- | --- | ---: | --- |
| indoor daily worker performance | `YJ1Gc0rxZty` | `fog_spray_1060101_indoor_daily_team_performance` | 0 / 0 / 0 | 7 | `permission_without_assignment` |
| old indoor building execution | `kU2nFDxt3IK` | `fog_spray_10601_indoor` | 39 / 7 / 39 | 0 | `assignment_without_add_permission` |
| outdoor fogging | `Jz1s5O9J5CF` | `fog_spray_10602_outdoor` | 13 / 1 / 13 | 1 | `assignment_and_permission_eligible` |
| indoor entomology | `ONIaOpzoYAe` | `indoor_ent_surveillance_101` | 26 / 2 / 13 | 2 | `assignment_and_permission_eligible` |
| outdoor entomology | `Ls9TW9eSlYH` | `outdoor_ent_surveillance_102` | 26 / 2 / 13 | 2 | `assignment_and_permission_eligible` |
| larval control | `BoEmHvJUEpb` | `outdoor_lsm_103v2` | 39 / 7 / 39 | 7 | `assignment_and_permission_eligible` |

The source changed after the 2026-07-26 zero-row profile. Teams 301–307 lost
permission for the assigned old indoor form and gained permission for a new
daily worker-performance form that has not been added to the assignments.
This is a source configuration transition, not an analytics role decision.

## What The Shared Reference Layer Does Here

No new dengue-specific reference table is needed.

| existing surface | dengue use |
| --- | --- |
| `ref_core.activity_template_scope` | Shows current assignment/form/permission alignment and template structure. It does not select or discard observed facts. |
| `ref_core.relationship` | Supplies current assignment scope and current team occupancy. It does not rewrite the team, target, or assignment recorded on a submission. |
| `ref_core.platform_org_unit` and shared admin references | Supply stable target identity and target → local area → district → governorate context. |
| `ref_core.platform_org_unit_point` | Supplies the nine reusable target points without copying or inventing coordinates. |
| `ref_core.target_list_snapshot_membership` | Will hold insert-once fogging go-live target membership once the indoor form configuration is resolved. |
| `ref_core.target_list` | Will expose named current and go-live target membership used for fogging reporting coverage. It currently has zero dengue rows. |

The target list holds target membership only. Three cycle expectations are
derived by crossing each accepted fogging target with cycle options 1–3; they
do not require another reference table.

Larval and entomology target lists are not required for the initial observed
output because the owner has not declared a quota or completeness
denominator.

## Observed Participation And Event Trees

The first six active submissions are now available:

| template | roots | repeat roles and rows |
| --- | ---: | --- |
| indoor daily worker performance | 1 | `spray_workers`: 2 |
| old indoor building execution | 0 | none observed |
| outdoor fogging | 1 | `fogged_area`: 2 |
| larval control | 2 | `larvalHabitats`: 4 |
| indoor entomology | 1 | `habitats`: 2; `adultClassification`: 2 |
| outdoor entomology | 1 | `habitats`: 2 |

The platform lineage is unambiguous:

```text
root event:
    event_type = 'root'
    event_id = submission_uid
    parent_event_id IS NULL

repeat event:
    event_type = 'repeat'
    event_ce_id identifies the repeat canonical element
    parent_event_id = root event_id
```

All six submissions carry a recorded assignment UID, team UID, org-unit UID,
and template UID. The recorded assignment UIDs no longer resolve to
`public.assignment`, and none of the three observed target org units appears
in the activity's 39 current assignment targets. All recorded teams still have
current add permission for their submitted templates.

Three of the six submitted operational dates precede the campaign start date.
Several free-text values explicitly say `test`, but the source has no durable
test-submission flag. These rows are useful conformance evidence; their
campaign-total treatment needs the owner decision recorded below.

## Repeat Meaning And Parent Context

| template/event role | row meaning | parent context copied onto the row |
| --- | --- | --- |
| old indoor root | one indoor fogging submission | submission/team/target and root fogging answers |
| `foggingDetails` | one recorded building detail | date, cycle, control type, location label, workers, pumps, pesticide and fuel totals |
| indoor daily root | one team/day/cycle performance submission | submission/team/target, spray date, submitted campaign day, cycle |
| `spray_workers` | one worker-performance detail | all indoor-daily root answers |
| outdoor fogging root | one outdoor fogging submission | submission/team/target, date, cycle, control type, location label |
| `fogged_area` | one reported sprayed-area detail | all outdoor-fogging root answers |
| larval root | one larval-control submission | submission/team/target, date/time, control type, location label |
| `larvalHabitats` | one habitat/source-type observation carrying a submitted source count | all larval root answers |
| indoor-entomology root | one inspected building/sampling submission | building, date, rooms, people, collection method, conditions, adult-presence and surveillance context |
| indoor `habitats` | one indoor habitat-type count group | all indoor-entomology root answers |
| `adultClassification` | one adult-species classification group | all indoor-entomology root answers |
| outdoor-entomology root | one outdoor sampling submission | date and surveillance context |
| outdoor `habitats` | one outdoor habitat observation/count group | all outdoor-entomology root answers |

The first indoor-entomology observation settles the earlier
`HabitatsExplored` question. A `habitats` repeat contains an
`IndoorHabitatType` plus numeric `HabitatsExplored` and `HabitatsPositive`
answers. The two current repeats report `2 explored / 1 positive` and
`5 explored / 2 positive`. Therefore:

- the repeat row is not one individually inspected container;
- `HabitatsExplored` is the submitted count for the habitat type represented
  by that repeat; and
- `HabitatsPositive` is the submitted positive count for any mosquito larvae,
  as confirmed by the owner.

Species fields can classify a record as containing an Aedes/dengue-vector
selection. They cannot allocate an undivided positive count among multiple
selected species. BI labels must preserve that distinction.

## Atomic Fact Shape

The primary fact grain is:

```text
one active (submission_uid, event_id)
```

Root and repeat events coexist in one wide materialized fact. The row contract
is:

1. A root row contains its root answers.
2. Every repeat row receives a copy of all answers from its parent root.
3. A repeat row also contains its own repeat-local answers.
4. Sibling repeat answers are not copied across repeat roles.
5. Repeat-container JSON is not an analytical measure; typed canonical child
   values are used.
6. `event_type` and `event_role` make every count and calculation an explicit
   filter.

This deliberately prevents the null-parent-answer problem. It also means a
root measure must be aggregated only with `event_type = 'root'`; repeat-local
measures must be aggregated only with their matching `event_role`.

### Common Dimensions

These dimensions are copied to every applicable root and repeat row:

- project and activity identity;
- template UID, template version UID, operational lane, `event_type`, and
  `event_role`;
- submission UID, event ID, parent event ID, and repeat index;
- recorded assignment UID, team UID/code/name, and target org-unit UID/code/name;
- target local area, district, and governorate;
- submitted operational date, derived campaign day, and campaign-window
  context; and
- submitted cycle on fogging rows, plus submitted campaign day on the new
  indoor daily form.

The recorded assignment UID is retained as lineage but is not used to replace
the recorded team or target with a current assignment. Supervisor is omitted
because no source relationship exists. It can be added later if a real
relationship is configured.

Form-specific fields remain available on their applicable event roles. The
primary fact does not add Airbyte columns, source audit timestamps, convenience
quality flags, or dashboard aggregates.

## Source-Exact Measures Available

| lane | safe initial measures |
| --- | --- |
| indoor daily performance | reported houses sprayed, worker-detail rows, pump units, diesel litres, petrol litres; sliced by team/date/day/cycle/target/admin geography |
| old indoor execution, if retained | recorded building rows, rooms, population, root worker/pump/pesticide/fuel quantities |
| outdoor fogging | sprayed-area detail rows, submitted length and width, reported rectangular area `length × width`, pumps, workers, pesticide and fuel quantities |
| larval control | submitted breeding-habitat count, larval-stage presence, species, intervention type, product quantities, dimensions, community participation |
| indoor entomology | inspected building roots, rooms, people slept, explored habitat count, positive habitat count for any mosquito larvae, adult collected/fed/gravid counts, adult and larval species |
| outdoor entomology | habitat rows and submitted habitat count, size, larval presence, L4/pupa density per dip, species, wetness/environment context, sample-to-lab status |

Species expansion and WHO-style HI/CI/BI calculations belong in a thin
derived/BI layer. The atomic fact retains all required source answers; no
aggregate materialization is needed.

Plan-dependent totals, remaining quantities, physical completion percentages,
traffic-light thresholds, and complete maps remain unavailable. Fogging
target/cycle reporting coverage becomes available after the target-list
configuration is resolved and snapshotted.

## Minimal Active Model

```text
public.data_submission
+ public.events
+ public.tall_canonical
+ canonical template metadata
             |
             v
existing ref_core identity/scope/geography
             |
             v
one materialized dengue_event_fact
  one row per active submission event
  parent root answers copied to repeat rows
  all source fields available at their applicable role
  only a small accepted set of derived metric columns
             |
             +--> optional regular species-expansion view
             +--> separate regular dengue_quality_issue view
             |
             v
Superset datasets and query-time dashboard aggregation
```

Physical additions:

- no new dengue reference table;
- one materialized atomic fact;
- no materialized aggregate tables or views;
- at most one regular species-expansion view if required by the management
  species chart; and
- one separate regular quality view, not quality columns on the fact.

The operational refresh door will refresh `ref_core` only when reference
configuration changes, refresh the one dengue fact in place, run conservation
and role checks, then validate BI queries.

## Owner Questions Before The Build

1. **Indoor form transition:** is
   `fog_spray_1060101_indoor_daily_team_performance` intended to replace
   `fog_spray_10601_indoor` for the same 39 team/target assignments, or should
   both forms remain active? The source currently assigns the old form but
   permits and records the new form.
2. **First six submissions:** are the six current submissions deliberate test
   entries? All three observed targets are outside the 39 current assignment
   targets, three operational dates precede campaign day 1, and several values
   say `test`.

Recommended source correction:

- if the new indoor form replaces the old form, replace the old UID in the 39
  assignment form arrays;
- if both are required, add the new UID to the 39 assignments and restore old
  form permission; and
- remove or durably identify test submissions upstream rather than teaching BI
  to recognize free-text test values.

Until those answers are settled, extraction can include both indoor templates
and preserve all six observations, but a fixed indoor reporting denominator
and production campaign totals must not be declared.

## Next Sequence

1. Record the two owner answers and reconcile the source configuration.
2. Refresh `ref_core.activity_template_scope`.
3. Add named indoor/outdoor fogging current and go-live target-list rules to
   the existing reference layer and capture the go-live membership once.
4. Land the atomic fact contract with the parent-answer propagation rule and
   exact field aliases.
5. Build the single materialized fact and separate regular quality view.
6. Validate event/value conservation, all event roles, out-of-window rows,
   target membership, and source option resolution.
7. Add the minimum Superset dataset calculations and dashboard charts needed
   to approach the management HTML without unsupported claims.

## Verification Artifact

Replayable read-only queries:

`activities/dengue campaign/scripts/00_profile_dengue_campaign_operational_topology.sql`

The script completed successfully against `postgresql.lab / datarun_meta` on
2026-07-27 and creates no objects.
