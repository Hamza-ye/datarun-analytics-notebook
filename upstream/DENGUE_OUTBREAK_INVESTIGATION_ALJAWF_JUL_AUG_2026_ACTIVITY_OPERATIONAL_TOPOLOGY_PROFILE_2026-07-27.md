# Al Jawf Dengue July/August 2026 Operational Topology Profile

Date: 2026-07-27

Status: current source, reference, repeat-tree, planning-input, and proposed-BI
feasibility profile. This is dated evidence for the owning dengue analytics
contract. It is not the fact build, target-plan load, aggregate metric table,
or dashboard specification.

## Scope And Authority

```text
source_project_id = 01JYF3WWHD1SZS669QNGS16JTB
project_uid       = lOFNXGnsxzr
activity_uid      = VtTAdEjwDOb
activity_code     = dengue_outbreak_investigation_aljawf_jul_aug_2026
```

Shared source and reference semantics remain governed by:

- [`PLATFORM_CANONICAL_SOURCE_CONTRACT.md`](PLATFORM_CANONICAL_SOURCE_CONTRACT.md);
- [`REFERENCE_LIST_LAYERING_CONTRACT.md`](REFERENCE_LIST_LAYERING_CONTRACT.md); and
- [`ACTIVITY_OPERATIONAL_TOPOLOGY_DISCOVERY_PLAYBOOK.md`](ACTIVITY_OPERATIONAL_TOPOLOGY_DISCOVERY_PLAYBOOK.md).

The management-provided [`dashboard_data.html`](../activities/dengue%20campaign/suggested%20initial%20bi%20facing%20by%20managment/dashboard_data.html) is presentation intent with
synthetic data. It prioritizes the initial BI story, but its values, teams,
targets, thresholds, coordinates, and formulas are not source authority.

## Settled Owner Rules

### Campaign calendar

The campaign has not yet started operationally. The current configured
`activity.start_date` is `2026-07-26 21:00:00`, but it may still change.

All campaign dates must be derived at refresh/query time from the current
`activity.start_date::date`; no independently maintained end date is allowed.
The campaign window is:

```text
[activity.start_date::date, activity.start_date::date + 9 days)
```

Fogging cycles are:

| cycle | campaign days | offsets from start date |
| --- | --- | --- |
| 1 | 1–3 | 0–2 |
| 2 | 4–6 | 3–5 |
| 3 | 7–9 | 6–8 |

The submitted fogging-cycle option is the fact dimension. The date-derived
expected cycle is separate quality evidence.

### Active templates

A template is active for this activity only when it is present on both:

```text
active assignment.forms
AND
the assigned team's ADD_SUBMISSIONS form permission
```

Repository text from an earlier source state does not keep a removed template
active. Current source configuration always wins after the source is
reconciled.

### Event rows

The primary analytical grain is one active `(submission_uid, event_id)`.
Root and repeat events remain in one table, distinguished by `event_type` and
`event_role`.

Every repeat row receives:

- all answers from its parent root;
- all applicable common dimensions; and
- its own repeat-local answers.

Parent answers are not replaced with nulls. Sibling-repeat answers are not
copied across roles. Root-level measures are counted with
`event_type = 'root'`; repeat measures are counted only through their matching
`event_role`.

### Test observations

The activity owner directed three users to submit free-form test entries:

```text
777184249
777700164
773347456
```

All six current active submissions are declared tests:

```text
BLaj6WKwCHg
Pw6IPUIMllh
g0QfrZYgkMu
lqO2r2vk0tM
doaQ6bHMDQV
PvPrsNg54va
```

They may be used to validate field layout, repeat behavior, option resolution,
and output parity. They are not campaign observations or BI totals. Production
extraction will exclude these exact submission UIDs; it will not permanently
exclude the three users or infer test state from free text.

## Post-Sync Source Checkpoint

The source was manually synchronized by the owner. The replayable profile then
completed against `postgresql.lab / datarun_meta` at:

```text
database timestamp: 2026-07-26 23:52:45.221822+00
database timezone:  Etc/UTC
```

Airbyte columns are transport metadata. They are not business time, template
authority, or campaign freshness evidence.

Current platform counts:

| source | current standing |
| --- | ---: |
| assignments | 222 total; 204 active; 18 deleted |
| activity teams | 10 |
| active assignment targets | 68 |
| declared test submissions | 6 |
| test events | 20: 6 roots and 14 repeats |
| test canonical values | 186 |
| test event instances without canonical values | 0 |
| duplicate active test value keys | 0 |

All six test submissions now resolve to active assignments and exact current
team/target/template eligibility.

## Current Active Topology

`ref_core.activity_template_scope` was refreshed in place after the manual
source sync at `2026-07-26 23:51:17.593641+00`.

Exactly five current templates are active:

| lane | template UID | template code | assignment rows | teams | targets | reference status |
| --- | --- | --- | ---: | ---: | ---: | --- |
| indoor daily fogging performance | `YJ1Gc0rxZty` | `fog_spray_1060101_indoor_daily_team_performance` | 68 | 7 | 68 | `assignment_and_permission_eligible / valid` |
| outdoor fogging | `Jz1s5O9J5CF` | `fog_spray_10602_outdoor` | 68 | 1 | 68 | `assignment_and_permission_eligible / valid` |
| indoor entomology | `ONIaOpzoYAe` | `indoor_ent_surveillance_101` | 68 | 2 | 68 | `assignment_and_permission_eligible / valid` |
| outdoor entomology | `Ls9TW9eSlYH` | `outdoor_ent_surveillance_102` | 68 | 2 | 68 | `assignment_and_permission_eligible / valid` |
| larval control | `BoEmHvJUEpb` | `outdoor_lsm_103v2` | 68 | 7 | 68 | `assignment_and_permission_eligible / valid` |

Team/target allocation:

| teams | current capability | target allocation |
| --- | --- | --- |
| 101–102 | both entomology templates | 34 targets each; 68 unique |
| 201 | outdoor fogging | 68 |
| 301–307 | indoor daily fogging and larval control | 10, 10, 14, 7, 7, 4, and 16 targets |

There are no activity-scoped managed-team relationships and no Team or OrgUnit
selection fields in the five active templates. The source therefore does not
provide a supervisor relationship. Team UID/code remains the operational
persona dimension.

The 68 assignment targets have complete platform hierarchy resolution. Twenty
have a shared/reusable point; 48 do not.

The coordinate gap is exact at this checkpoint:

| local area / district | targets without coordinates | exact target-code set |
| --- | ---: | --- |
| الغيل / Al Ghayl | 5 | `1608210010101`–`1608210010105` |
| همدان / Al Hazm | 18 | `1605210010101`–`1605210010109` and `1605210010111`–`1605210010119` |
| الروض / Al Khalq | 9 | `1609210010101`–`1609210010109` |
| المصلوب / Al Maslub | 7 | `1607210010101`–`1607210010107` |
| المتون / Al Maton | 9 | `1606210010101`–`1606210010109` |

The two Al Hazm targets `1605210010110` and `1605210010120` have coordinates.
All 11 additional `معميره` targets also have coordinates.

## Supplied Target Workbook

The owner promoted the `target` sheet in:

```text
.review/خط سير الرش الضبابي الجوف 2026.xlsx
```

as planning evidence from which the required columns may be selected and
loaded into the campaign schema. The `.review` workbook itself will not become
a runtime database dependency. The accepted columns will first be extracted
into a tracked activity input with a reproducible loader.

Workbook standing:

| check | result |
| --- | ---: |
| target rows | 57 |
| distinct target codes | 57 |
| target codes resolving exactly to `public.org_unit.code` | 57 |
| duplicate or unresolved target codes | 0 |
| planned houses | 7,421 |
| planned population | 45,922 |

Indoor route distribution:

| team | targets | planned houses | planned population |
| --- | ---: | ---: | ---: |
| 301 | 10 | 1,104 | 5,720 |
| 302 | 10 | 1,097 | 5,712 |
| 303 | 14 | 1,615 | 15,272 |
| 304 | 7 | 468 | 2,593 |
| 305 | 7 | 1,066 | 6,311 |
| 306 | 4 | 941 | 4,759 |
| 307 | 5 | 1,130 | 5,555 |

All 57 workbook targets are present in the 68 current assignments. Their
45,922 planned population is the shared population protection target for
every operational lane, while their 7,421 planned houses are an indoor-only
denominator. The 11 additional assignments are the complete `معميره` group
under Al Maton, all assigned to team 307:

```text
16062110600 through 16062110610
```

One outdoor test submission uses `16062110601`. The 11 targets have reusable
coordinates but no supplied population or indoor-house values.

The smallest proposed planning input is one
`dengue_work.dengue_target_plan` row per activity and target, carrying only:

- activity UID;
- resolved target org-unit UID and source code;
- planned houses; and
- planned population.

Team, name, administrative hierarchy, and point context come from current
DataRun/reference sources rather than being duplicated from the workbook.
Cycle rows are derived by crossing the accepted target plan with cycles 1–3;
they are not stored as another planning table.

## Manual Pivot Evidence

The five matching `pivot.fact_{template.code}` tables currently contain the
same six test submissions and 20 event rows as the canonical source:

| pivot example | roots | repeats |
| --- | ---: | ---: |
| indoor daily fogging | 1 | 2 |
| outdoor fogging | 1 | 2 |
| indoor entomology | 1 | 4 |
| outdoor entomology | 1 | 2 |
| larval control | 2 | 4 |

The pivots demonstrate the desired wide-row behavior: root answers, recorded
team/target context, and option labels/UIDs are copied onto repeat rows.

They remain example and parity evidence only because:

- refresh is manually requested;
- canonical dates are often rendered as text;
- they include transport/audit columns not wanted in the dengue fact; and
- canonical active-source filtering and typed values still come from
  `data_submission + events + tall_canonical`.

No build or refresh depends on the pivot tables.

## Active Event Trees

| template/event role | event-row meaning | parent answers copied onto repeats |
| --- | --- | --- |
| indoor daily root | one team/day/cycle performance submission | spray date, submitted campaign day, cycle, team, target |
| `spray_workers` | one worker-performance detail | all indoor-daily root answers |
| outdoor fogging root | one outdoor fogging submission | date, cycle, control type, location, team, target |
| `fogged_area` | one reported sprayed-area detail | all outdoor-fogging root answers |
| larval root | one larval-control submission | date/time, control type, location, team, target |
| `larvalHabitats` | one habitat/source-type observation carrying a submitted source count | all larval root answers |
| indoor-entomology root | one inspected building/sampling submission | building, date, rooms, people, method, conditions, surveillance context, team, target |
| indoor `habitats` | one indoor habitat-type count group | all indoor-entomology root answers |
| `adultClassification` | one adult-species classification group | all indoor-entomology root answers |
| outdoor-entomology root | one outdoor sampling submission | date, surveillance context, team, target |
| outdoor `habitats` | one outdoor habitat observation/count group | all outdoor-entomology root answers |

The test observations confirm that an indoor `habitats` repeat contains an
`IndoorHabitatType` plus numeric `HabitatsExplored` and
`HabitatsPositive` answers. The repeat row is not one individually inspected
container.

`HabitatsPositive` means positive for any mosquito larvae. Species fields may
classify a record as containing an Aedes/dengue-vector selection, but they
cannot allocate an undivided positive count among multiple selected species.

## Reference And Analytical Boundary

Existing shared reference surfaces provide:

- active activity/template eligibility from
  `ref_core.activity_template_scope`;
- current assignment and occupancy relationships from
  `ref_core.relationship`;
- stable platform target identity and hierarchy;
- reusable target points; and
- option/reference identity.

The supplied workbook adds activity-owned planning values, not observed facts.
Its selected rows will live once in `dengue_work.dengue_target_plan`; the same
57 rows will not be copied into another dengue reference table. If a future
shared consumer requires named `ref_core.target_list` exposure, it can be
derived from the owning plan without duplicating membership storage.

## Minimal Physical Model

```text
tracked selected target-plan input
             |
             v
dengue_work.dengue_target_plan
  regular table, one activity + target
  population shared across all lanes
  planned houses limited to indoor fogging

public.data_submission
+ public.events
+ public.tall_canonical
+ canonical metadata
+ existing ref_core context
             |
             v
dengue_work.dengue_event_fact
  one materialized view
  one active non-test submission event
  root answers copied onto repeat rows
  all source fields available at their applicable role
  only accepted row-level derived measures
             |
             +--> optional regular species-expansion view, only if BI needs it
             |
             v
Superset datasets and query-time aggregation
```

Physical additions:

- one new schema: `dengue_work`;
- one small regular target-plan table;
- one materialized atomic event fact;
- no materialized dashboard aggregates;
- at most one regular species-expansion view, only if BI needs it; and
- no campaign-time audit or quality surface.

## Source-Exact Measures Available

| lane | safe initial measures |
| --- | --- |
| indoor daily fogging | reported houses sprayed, worker-detail rows, pump units, diesel litres, petrol litres; sliced by team/date/day/cycle/target/geography |
| outdoor fogging | sprayed-area detail rows, submitted length and width, reported rectangular area `length × width`, pumps, workers, pesticide and fuel quantities |
| larval control | submitted breeding-habitat count, larval-stage presence, species, intervention type, product quantities, dimensions, community participation |
| indoor entomology | inspected building roots, rooms, people slept, explored habitat count, positive habitat count for any mosquito larvae, adult collected/fed/gravid counts, adult and larval species |
| outdoor entomology | habitat rows and submitted habitat count, size, larval presence, L4/pupa density per dip, species, wetness/environment context, sample-to-lab status |

Species expansion and WHO-style HI/CI/BI calculations belong in a thin
derived/BI layer. The atomic fact retains their source inputs; no aggregate
materialization is required.

Plan-dependent outdoor-area, larval, and entomology quotas remain unavailable.
Traffic-light thresholds and complete maps remain unsupported.

## Settled Planning Boundary

The initial, deliberately patchable interpretation is:

- the 68 current assignment targets remain operationally eligible according to
  their active template paths;
- the workbook's 57 rows define only the initial indoor-fogging house plan;
- the 11 additional `معميره` targets remain eligible but have no indoor-house
  denominator until management supplies or confirms one;
- the 57-row plan does not limit outdoor fogging, larval control, or
  entomology;
- each target's planned-house value applies independently to every fogging
  cycle; and
- this yields 7,421 unique planned houses, 7,421 planned house visits per
  cycle, and 22,263 planned target-house-cycle visits across three cycles.

The plan stays separate from observed events. A later scope decision therefore
changes the target-plan input and dependent BI metrics without redefining or
rebuilding event semantics.

No source question currently blocks implementation. Any later ambiguity
discovered while building must be surfaced to the activity owner before a new
semantic dependency is introduced.

## Verification Artifact

Replayable read-only queries:

`activities/dengue campaign/scripts/00_profile_dengue_campaign_operational_topology.sql`

The script completed successfully against the fully synchronized
`postgresql.lab / datarun_meta` source on 2026-07-27 and creates no objects.
