# Task 10 TFC/CHV Reference Slice Profile

Date: 2026-07-02

Profile script:

- [../26_profile_iccm_tfc_chv_reference_slice.sql](/home/hamza/datarun_analytics/scripts/iccm/26_profile_iccm_tfc_chv_reference_slice.sql)

## Purpose

Start the second MVP slice for the generic reference-list strategy.

This pass treats existing `scripts/iccm/` docs and `iccm_work` tables as
evidence and historical context only. The source-authority profile starts from
`public` activity, team, assignment, org unit, team user, submission, events,
and tall projections.

Pivots are intentionally not used as source authority here. They are manually
refreshed and should be assumed stale unless a specific refresh was just
verified. For this MVP, observed participation and future observed facts should
come from active `public.events` / `public.tall_canonical` with
`public.data_submission` state.

The slice being tested is:

```text
CHV team-position identity
-> CHV active catchment assignment scope
-> TFC assignment target org units
-> TFC target to CHV bridge
-> admin/district quality states
-> observed participation overlay
```

## What The Profile Proves

The same separation used by the supply MVP appears to fit this slice:

| question | source role that answers it |
| --- | --- |
| CHV identity/persona | `public.team` in `chvsreports` |
| CHV planned catchment scope | non-deleted `public.assignment` in `chvsreports` |
| TFC/coordinator planned target scope | non-deleted `public.assignment` in `chvs_monthly_reports_tfc` |
| TFC target-to-CHV bridge | normalized TFC target `org_unit.code` to CHV `team.code` |
| user/name context | `team_user` / `app_user` occupancy only |
| observed reporting | active `public.events` / `public.tall_canonical`, with `data_submission` state |

Observed reporting is much smaller than planned scope, so it cannot be the
target-list authority.

## Key Counts

Current activity scope:

| activity | active | enabled teams | active assignments | active target org units |
| --- | --- | ---: | ---: | ---: |
| `chvsreports` | yes | 2,048 | 2,666 | 2,403 |
| `chvs_monthly_reports_tfc` | yes | 71 | 1,699 | 1,699 |
| `iccm_supervision_nov_2025` | no | 20 | 530 | 265 |
| `CHV` | no | 1 | 2 | 2 |

CHV catchment scope:

| measure | count |
| --- | ---: |
| enabled CHV teams | 2,048 |
| enabled teams without assignment | 29 |
| teams with active assignment | 2,019 |
| active assignment rows | 2,666 |
| active catchments | 2,403 |
| active districts | 75 |
| active assignments missing district | 0 |
| teams with one district | 2,010 |
| teams with multiple districts | 9 |

Team occupancy:

| activity | teams without user | teams with many users |
| --- | ---: | ---: |
| `chvsreports` | 1 | 31 |
| `chvs_monthly_reports_tfc` | 0 | 4 |

Template/form eligibility:

| activity/template | active submissions | active assignments with form | teams with add permission |
| --- | ---: | ---: | ---: |
| `chvsreports` / `iccm_awarness_sessions` | 1,255 | 2,666 | 2,048 |
| `chvsreports` / `iccm_cases_register` | 4,212 | 2,666 | 2,048 |
| `chvsreports` / `iccm_stock_consumption` | 446 | 2,666 | 2,048 |
| `chvs_monthly_reports_tfc` / `chv_monthly_data_tfc` | 1,302 | 1,699 | 71 |

Observed participation vs planned scope:

| activity | active assignments | active assignment teams | observed teams | observed assignments | observed org units |
| --- | ---: | ---: | ---: | ---: | ---: |
| `chvsreports` | 2,666 | 2,019 | 237 | 252 | 248 |
| `chvs_monthly_reports_tfc` | 1,699 | 71 | 17 | 334 | 334 |

TFC target-to-CHV bridge:

| status | assignment rows | TFC teams | target CHV codes | matched CHV teams |
| --- | ---: | ---: | ---: | ---: |
| `valid` | 1,665 | 71 | 1,665 | 1,665 |
| `unresolved_no_chv_team_code_match` | 19 | 9 | 19 | 0 |
| `valid_with_warning_chv_multiple_districts` | 9 | 4 | 9 | 9 |
| `valid_with_warning_target_vs_chv_district_mismatch` | 6 | 3 | 6 | 6 |

Projection coverage:

| template | active submissions | submissions without active root event | active events without tall values |
| --- | ---: | ---: | ---: |
| `chv_monthly_data_tfc` | 1,302 | 0 | 0 |
| `iccm_awarness_sessions` | 1,255 | 3 | 0 |
| `iccm_cases_register` | 4,212 | 7 | 0 |
| `iccm_stock_consumption` | 446 | 1 | 0 |
| `iccm_supervision_502` | 228 | 0 | 0 |
| `iccm_supporting_supervision_501` | 245 | 0 | 0 |

The active events that exist all have tall values. The small gap is active
submissions without active root events in CHV-submitted templates.

## Candidate MVP Surfaces

Do not build a final shared `ref_core` layer yet. For the second slice, the
small MVP should mirror the supply approach:

1. `iccm_tfc_chv_scope_input`
   - one active TFC assignment target row.
   - carries TFC team-position, target platform org unit, normalized CHV code,
     matched CHV team-position if present, and bridge/admin quality status.

2. `iccm_tfc_chv_authority_exception`
   - small reviewed exception layer only for unresolved/ambiguous TFC target
     bridges, explicit excludes, or approved district/admin overrides.

3. `iccm_chv_scope_input`
   - one CHV team-position/catchment assignment row, plus optionally enabled
     CHV teams without assignment as unresolved identity/scope rows.

4. Later observed overlay
   - active event/tall participation by CHV/TFC template, joined to the scope
     inputs without becoming denominator authority.

## Early Interpretation

The second slice supports the generic contract:

- identity is CHV/TFC team-position.
- planned scope is assignment.
- observed participation is events/tall.
- code matching is a bridge with explicit quality states.
- admin district is a relationship quality signal, not the identity key.

The old `iccm_work.chv_admin_context` already points in this direction, but it
is an inferred final context surface. The MVP should rebuild the authority input
from `public` with smaller fields and clearer quality states before promoting
anything generic.

## Questions for Hamza

1. For the MVP CHV denominator/scope, should enabled CHV teams without active
   assignment be included as `unresolved_no_assignment`, or should the active
   scope surface include only the 2,019 CHV teams with active assignment and
   keep the 29 teams as registry-only issues?
2. Is the normalized TFC target bridge approved for MVP use:
   `target org_unit.code` strips one leading `9` and matches CHV
   `team.code`?
3. Should the 15 matched-but-warning TFC target rows stay
   `valid_with_warning` for MVP, while the 19 no-CHV-team matches stay
   `unresolved`, or should any district mismatch block the relationship?
4. Should the 11 active CHV submissions without active root events be treated
   as projection gaps and excluded from observed facts until events appear, or
   should we investigate them before building the observed overlay?
