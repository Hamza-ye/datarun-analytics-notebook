# Task 19 ITN Phase 3 Campaign Planned-Scope Pressure Test

Date: 2026-07-03

Created object:

- None.

Script:

- [33_profile_itn_phase3_campaign_planned_scope.sql](/home/hamza/datarun_analytics/activities/supply/scripts/33_profile_itn_phase3_campaign_planned_scope.sql)

## Purpose

Record ITN Phase 3 planned-scope metadata as its own campaign comparison slice
without building observed ITN movement.

This note is evidence for later generic campaign reference-layer promotion. It
does not gate AMDD-specific candidate work or require AMDD to wait for observed
ITN submissions/events/tall.

Current ITN slice:

```text
activity: fKKNnWExj5l
code: ITNs_2024_PHASE_3
templates:
- A3Ao5Dsxyac / itns_issue__wh_template
- pBLU5LcKCVF / itns_quantities_review_and_reconciliation
- oHpNiSgUOT4 / itns_reciept__holder_team_template
- Tcf3Ks9ZRpB / itns_distribution__team_template
```

The profile uses activity/template UIDs as selectors. Codes and team-code/name
groupings are diagnostic evidence only, not durable source keys.

Public ITN submissions, events, and tall rows are not synced into this database.
This pass uses only activity, template metadata, assignment scope,
team form permissions, assignment target org units, and `team_managed_teams`.

It does not create a `supply_work` table and does not define a ledger, stock
balance, closeout, final custody policy, or observed movement fact.

## Result

Activity/projection availability:

| item | value |
| --- | ---: |
| eligible template-assignment rows | 5,846 |
| distinct active assignments | 5,778 |
| eligible teams | 336 |
| eligible target org units | 5,458 |
| active ITN submissions in this DB | 0 |
| active ITN events in this DB | 0 |
| active ITN tall rows in this DB | 0 |

The activity is disabled in the platform snapshot. For this profile that means
historical/closed activity context, not an observed movement failure.

Template lanes:

| role | template | Team fields | eligible rows | teams | target org units | target levels | properties maps |
| --- | --- | ---: | ---: | ---: | ---: | --- | ---: |
| `manager_issue` | `itns_issue__wh_template` | 1 | 63 | 63 | 41 | 4 | 0 |
| `manager_review_reconciliation` | `itns_quantities_review_and_reconciliation` | 1 | 63 | 63 | 41 | 4 | 0 |
| `holder_team_receipt` | `itns_reciept__holder_team_template` | 0 | 278 | 273 | 46 | 4, 5 | 0 |
| `field_distribution` | `itns_distribution__team_template` | 0 | 5,442 | 273 | 5,417 | 5 | 0 |

Team reference fields exist only on manager-side templates:

| role | template | canonical path |
| --- | --- | --- |
| `manager_issue` | `itns_issue__wh_template` | `dtsitnsledger.team` |
| `manager_review_reconciliation` | `itns_quantities_review_and_reconciliation` | `dataReview.teamnumber` |

Managed-team coverage:

| role | template | eligible teams | teams with managed teams | reachable managed teams |
| --- | --- | ---: | ---: | ---: |
| `manager_issue` | `itns_issue__wh_template` | 63 | 63 | 270 |
| `manager_review_reconciliation` | `itns_quantities_review_and_reconciliation` | 63 | 63 | 270 |
| `holder_team_receipt` | `itns_reciept__holder_team_template` | 273 | 0 | 0 |
| `field_distribution` | `itns_distribution__team_template` | 273 | 0 | 0 |

Manager-side reachable teams cover 269 of the 273 field-side eligible teams in
both field lanes. Four field-side teams are eligible for holder receipt and
field distribution but are not reachable from any manager-side managed-team
link:

| team UID | team code | team name |
| --- | --- | --- |
| `Pw5MahkwX6f` | `496` | `team_496` |
| `qGS5XxIQpF6` | `497` | `team_497` |
| `hNdjgNEmzBH` | `498` | `team_498` |
| `MX71iWURCbm` | `499` | `team_499` |

Activity-scoped role grouping:

| name class | code class | role class | reachability | teams | managed-team links | code range |
| --- | --- | --- | --- | ---: | ---: | --- |
| `name_dts` | `code_lt_800` | `manager_side` | not reachable from manager | 56 | 258 | 80-136 |
| `name_dts` | `code_gte_800` | `manager_side` | not reachable from manager | 7 | 12 | 836-842 |
| `name_other` | `code_lt_800` | `field_side_only` | reachable from manager | 269 | 0 | 401-674 |
| `name_other` | `code_lt_800` | `field_side_only` | not reachable from manager | 4 | 0 | 496-499 |

AMDD versus ITN lane comparison:

| slice | rows | templates | assignments | teams | target org units | selected/reachable teams | rows with properties | rows with observed store context |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| AMDD observed projection | 115 | 2 | 21 | 21 | 21 | 67 | 115 | 115 |
| ITN Phase 3 planned scope | 5,846 | 4 | 5,778 | 336 | 5,458 | 270 | 0 | 0 |

## Decision

ITN Phase 3 supports the same broad campaign movement/reference boundary, but
not the same concrete source path as AMDD.

Reusable lanes that survived both slices:

- activity + template + assignment forms + team form permission define planned
  template eligibility.
- assignment target org unit is the planned store/work/area context and must be
  resolved through `assignment.org_unit_id -> org_unit.id -> org_unit.uid`.
- `team` remains an operational persona/position.
- `team_managed_teams` is a candidate managed/selectable-team relationship,
  but its exact meaning is activity/template specific.
- properties maps cannot be required by the generic pattern because ITN does
  not populate them.

The four field-side teams outside manager-side managed-team links should be
surfaced as edge/gap rows under the planned relationship policy. They should
not redefine the overall algorithm. If they are legitimate cases where a field
team is also the storage actor, the future relationship/projection should carry
an explicit warning or exception status. If they are source maintenance gaps,
the platform source should be patched.

Lanes that remain unavailable for ITN until sync:

- observed submitted store/work context.
- observed selected Team values.
- observed quantity movement.
- observed return/receipt/reconciliation behavior.

## Boundary Implication

Do not promote a generic campaign custody model into `ref_core` yet.

The next safe generalization is a candidate relationship shape, not a ledger:

```text
campaign template eligibility
-> team-position
-> assignment target org-unit context
-> optional managed/selectable team-position relation
-> optional observed overlay when submissions/events/tall exist
```

AMDD can continue as an AMDD-only slice when a future contract declares its
accepted inputs and custody/inventory/closeout boundary. ITN can only test
planned scope and managed-team structure until its observed source projections
are synced.

## Questions for Hamza

None for this metadata-only pass. Observed ITN submissions/projections are
still needed before classifying specific field-team-as-store cases.
