# Task 18 Campaign Team Movement Authority Projection

Date: 2026-07-03

Created object:

- `supply_work.supply_campaign_team_movement_authority_projection`

Scripts:

- [31_build_supply_campaign_team_movement_authority_projection.sql](/home/hamza/datarun_analytics/activities/supply/scripts/31_build_supply_campaign_team_movement_authority_projection.sql)
- [32_check_supply_campaign_team_movement_authority_projection.sql](/home/hamza/datarun_analytics/activities/supply/scripts/32_check_supply_campaign_team_movement_authority_projection.sql)

## Purpose

Create the first campaign/team-movement domain projection from the clarified
campaign custody boundary.

Current slice:

```text
activity UID: JD0PHjVL1r5
activity label: amdd202601
templates:
- KyX2QVNHAy5 / wh_team_receipt_902
- PBPpagrcHRm / wh_team_returns_904
```

The build uses UIDs as selectors. Codes are carried as labels only.

The table is a domain projection candidate. It is not a ledger, stock balance,
campaign closeout, final custody policy, or generic `ref_core` relationship.

It keeps these lanes separate:

| question | input in this projection |
| --- | --- |
| observed movement row | active `public.data_submission` + `public.events` + `public.tall_canonical` Team field value |
| planned store/work context | `public.assignment.org_unit_id -> public.org_unit.id -> public.org_unit.uid` |
| observed store/work context | `data_submission.org_unit_uid` |
| AMDD property corroboration | `assignment.properties_map.wh_org_unit_uid` and `team.properties_map.wh_org_unit_uid` |
| selected stock-holding team | `tall_canonical.value_ref_uid` where field semantic type is `Team` |
| managed-team relation | `public.team_managed_teams` |

No product quantities are included. This is intentional; quantity movement,
balance reconciliation, returns policy, and closeout stay downstream/future.

## Result

Build output: `115` rows.

Movement grain:

| template | movement role | rows | submissions | assignments | submitting teams | selected teams | store org units |
| --- | --- | ---: | ---: | ---: | ---: | ---: | ---: |
| `wh_team_receipt_902` | `team_receipt` | 84 | 84 | 21 | 21 | 65 | 21 |
| `wh_team_returns_904` | `team_return` | 31 | 31 | 13 | 13 | 21 | 13 |

Authority status:

| template | authority status | rows |
| --- | --- | ---: |
| `wh_team_receipt_902` | `valid` | 84 |
| `wh_team_returns_904` | `valid` | 31 |

All component statuses were `valid`:

- form eligibility.
- planned store/work context.
- observed store/work context.
- AMDD assignment property corroboration.
- AMDD team property corroboration.
- selected Team resolution.
- managed-team relation.
- selected team active assignment in the same activity.

Store/work context classification:

| template | store org-unit class | rows | store org units |
| --- | --- | ---: | ---: |
| `wh_team_receipt_902` | `mu_group_match` | 50 | 10 |
| `wh_team_receipt_902` | `admin_level_org_unit` | 20 | 6 |
| `wh_team_receipt_902` | `health_facility_bridge` | 10 | 4 |
| `wh_team_receipt_902` | `name_suggests_mu_without_group` | 4 | 1 |
| `wh_team_returns_904` | `mu_group_match` | 24 | 7 |
| `wh_team_returns_904` | `admin_level_org_unit` | 3 | 3 |
| `wh_team_returns_904` | `health_facility_bridge` | 3 | 2 |
| `wh_team_returns_904` | `name_suggests_mu_without_group` | 1 | 1 |

Source coverage:

| template | active source submissions | submissions with projection row | missing projection row |
| --- | ---: | ---: | ---: |
| `wh_team_receipt_902` | 84 | 84 | 0 |
| `wh_team_returns_904` | 31 | 31 | 0 |

Invariant checks:

| check | issue count |
| --- | ---: |
| duplicate projection key | 0 |
| duplicate submission/team field rows | 0 |
| assignment target not observed store | 0 |
| unresolved authority | 0 |
| missing assignment target UID | 0 |
| missing selected team same-activity assignment | 0 |
| missing selected team UID | 0 |
| missing team-managed link | 0 |

## Decision

Keep `supply_campaign_team_movement_authority_projection` as the AMDD campaign
team movement domain projection candidate.

This result supports the current campaign boundary:

```text
assignment target store/work context
+ observed submission org unit
+ selected Team value
+ managed-team relationship
```

AMDD `wh_org_unit_uid` properties are fully aligned in this slice, but remain
corroborating evidence rather than the generic rule. That keeps generic
campaign promotion open for ITN or another campaign slice without making ITN a
prerequisite for AMDD-specific work.

## Next Viable Work

1. Register the new object in the work-schema disposition audit as a
   `domain_projection_candidate`.
2. Run the disposition check and keep unclassified live objects at zero.
3. For AMDD-specific next work, define the AMDD-only observed extraction,
   accepted inputs, movement/custody or closeout boundary, and status semantics
   before consuming this projection as an inventory or closeout input.
4. For generic campaign `ref_core` promotion only, compare AMDD with ITN or
   another campaign slice. Do not build observed ITN movement until ITN
   submissions/events/tall are synced.

## Questions for Hamza

None for the AMDD projection. ITN observed movement remains a separate slice
and depends on whether its submissions/projections are synced into this
database.
