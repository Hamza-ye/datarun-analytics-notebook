# Dengue Operational Analytics Contract

Date: 2026-07-27

Status: accepted for implementation

## Goal

Provide the smallest source-faithful surface that can support the initial
management dashboard and flexible drill-through during the nine-day campaign.
Aggregation belongs in Superset queries, not in additional materialized
tables.

The dated
[topology profile](../../upstream/DENGUE_OUTBREAK_INVESTIGATION_ALJAWF_JUL_AUG_2026_ACTIVITY_OPERATIONAL_TOPOLOGY_PROFILE_2026-07-27.md)
is the evidence behind this contract. Shared source and reference behavior
continues to be governed by the upstream platform contracts.

## Accepted Source Path

```text
public data_template + canonical_element metadata
public data_submission + events + tall_canonical
existing ref_core identity, eligibility, relationship, and geography
tracked indoor target-plan input
```

`pivot.fact_*` is example and parity evidence only. Raw submission JSON and
Airbyte transport columns are not inputs.

## Current Template Selectors

Only templates currently present on both an active assignment's `forms` path
and that assignment team's `ADD_SUBMISSIONS` permission are accepted:

| lane | template UID |
| --- | --- |
| indoor daily fogging | `YJ1Gc0rxZty` |
| outdoor fogging | `Jz1s5O9J5CF` |
| indoor entomology | `ONIaOpzoYAe` |
| outdoor entomology | `Ls9TW9eSlYH` |
| larval control | `BoEmHvJUEpb` |

A removed template is no longer active even if an old repository note or test
submission still mentions it. A topology change must be reconciled before the
fact definition is migrated.

## Campaign Calendar

`public.activity.start_date::date` is day 1 whenever the surface is refreshed
or queried. The window is `[start_date, start_date + 9 days)`.

| cycle | campaign days | date offsets |
| --- | --- | --- |
| 1 | 1–3 | 0–2 |
| 2 | 4–6 | 3–5 |
| 3 | 7–9 | 6–8 |

No independent campaign end date is stored.

## Planning Surface

`dengue_work.dengue_target_plan` has one row per
`(activity_uid, target_org_unit_uid)` and stores only:

- target code used by the supplied workbook bridge;
- planned population protection target, shared by every campaign lane; and
- planned houses, used only as the indoor-fogging denominator.

The two values are independently nullable. A population-only target does not
enter the indoor target-cycle query, and population is not repeated into that
query. This preserves one table without coupling the two planning scopes.

The 68 current DataRun targets are the campaign target universe and all are
eligible for the five operational lanes. The supplied 57 rows provide a
45,922 population protection target across those targets and the indoor house
plan. The 11 additional `معميره` targets currently have neither a source
population target nor an indoor-house denominator; they remain campaign
targets and are not excluded from observed work.

Each target's planned houses apply independently to cycles 1, 2, and 3. The
plan therefore represents 7,421 unique houses, 7,421 planned visits per cycle,
and 22,263 target-house-cycle visits. Cycle rows are derived at query time and
are not stored.

The plan is not joined into the materialized event fact. A one-row-per-current
campaign-target Superset query surface left joins `planned_population` and
reusable reference coordinates. It intentionally omits `planned_houses`;
indoor houses remain confined to the target-cycle query.

## Observed Surface

`dengue_work.dengue_event_fact` has one materialized row per active,
non-test `(submission_uid, event_id)`.

- `event_type` is `root` or `repeat`.
- `event_role` gives the template-specific row meaning.
- every repeat row carries its parent root answers and all applicable common
  dimensions;
- repeat-local answers remain only on their own repeat role;
- sibling-repeat answers are never combined;
- root counts require `event_type = 'root'`; and
- detail measures require their matching `event_role`.

Applicable common dimensions include activity, lane, template/version,
submission, event, recorded assignment, team, target, administrative
hierarchy, operation date, campaign day, and fogging cycle. No supervisor
dimension is manufactured because the current source has no supervisor
relationship.

The Superset query layer may enrich both accepted datasets with current
delimiter-joined team-user first names from
`ref_core.team_user_occupancy`. This is current team occupancy used for
management filtering, not historical attribution and not a new reference
authority.

The fact exposes source measures at their submitted grain plus only simple
row-level derivations whose meaning is fixed, such as outdoor rectangular area
`length × width`. It contains no aggregate totals, traffic-light thresholds,
audit columns, quality flags, or Airbyte metadata.

These six owner-declared test submissions are excluded exactly:

```text
BLaj6WKwCHg
Pw6IPUIMllh
g0QfrZYgkMu
lqO2r2vk0tM
doaQ6bHMDQV
PvPrsNg54va
```

The submitting users remain eligible for production data.

## Metrics Boundary

Initial BI may derive source-exact counts and sums for indoor/outdoor fogging,
larval work, and indoor/outdoor entomology from the atomic fact. Planned
indoor-house coverage may join the target plan. The campaign target query may
sum known planned population once per org-unit target without event, lane, or
cycle duplication.

The following remain open, not blocking:

- planned outdoor area;
- planned larval-source count;
- entomology sampling quota or cadence;
- management traffic-light thresholds; and
- complete mapping for targets without coordinates.

WHO-style indices and species-expanded measures may be added as thin
query/view expressions after the required display is selected. They do not
justify another materialized aggregate.

## Physical Surface And Refresh Doors

Initial persistent objects:

```text
dengue_work.dengue_target_plan   regular table
dengue_work.dengue_event_fact    materialized view
```

There is no campaign-time audit or quality surface. Compact deployment checks
validate only that the loader and materialized fact conserve their declared
source rows and keys.

The frequent operational observation door will:

1. refresh `dengue_event_fact` concurrently;
2. run its compact acceptance checks; and
3. leave Superset-facing relation identities unchanged.

Assignment, team, target, permission, and user relations are regular views over
the synced platform source; they are not materialized-refresh steps.

The separate manual campaign-scope/reference door is used after settled
configuration, coordinate, or tracked plan changes. It will:

1. refresh shared activity/template reference semantics;
2. refresh shared organization-unit points;
3. load and check the tracked target plan in place; and
4. invoke the operational observation door so reference values copied into the
   fact are current.

Build scripts are installation/schema-migration tools. Operational refreshes
must not drop or recreate the live fact.

## Implementation Sequence

1. Load and accept the 57-row population/indoor-house target input.
2. Build the atomic event fact and validate it against canonical test shapes
   while production remains empty.
3. Add separate in-place observation and manual reference refresh doors.
4. Create one Superset dataset over the atomic fact, one indoor target-cycle
   dataset for planned houses, and one campaign-target dataset for shared
   population and coordinates.
5. Reproduce the minimal management view using query-time calculations.
6. Surface any newly discovered semantic question before adding another
   persistent dependency.
