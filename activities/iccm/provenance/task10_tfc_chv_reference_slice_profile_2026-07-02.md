# Task 10 TFC/CHV Reference Slice Profile

Date: 2026-07-02

Profile script:

- [../26_profile_iccm_tfc_chv_reference_slice.sql](/home/hamza/datarun_analytics/activities/iccm/scripts/26_profile_iccm_tfc_chv_reference_slice.sql)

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

## Clarified Domain Semantics

CHV, TFC, district administration, and work-area catchments must not be collapsed
into one role.

- A CHV is a `team` when acting as the reporting actor that receives templates,
  assignments, and access.
- A CHV can also be an `org_unit` when another role, such as a TFC, targets that
  CHV as the subject/scope of work.
- Current TFC target org-unit codes use a leading `9` before the CHV code. The
  MVP bridge can strip one leading `9` and match to CHV `team.code`, but this
  remains an explicit bridge rule, not implicit identity collapse.
- Every CHV has a district administrative context in the domain, even when the
  current DataRun assignment catchment crosses or falls under another district.
- CHV assignments represent working/service area villages/catchments where
  CHVs test and treat cases. They are not automatically the CHV's durable
  administrative home.
- TFC responsibility is a district/coordinator relationship and may not cover
  every CHV. Missing current TFC assignment evidence is not proof that a CHV has
  no administrative district.
- `public.team_managed_teams` can be a future explicit responsibility source if
  maintained for this domain, but current profiling found no relevant CHV/TFC
  rows.
- Legacy paper monthly rows in `iccm.chv_malaria_data` are historical
  CHV/month reporting continuity by CHV code and district. They do not encode
  TFC, but they are useful evidence for stable CHV identity and district
  continuity.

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

Additional identity/admin evidence:

| evidence | result |
| --- | ---: |
| `public.team_managed_teams` rows touching CHV/TFC/supervision activities | 0 |
| TFC target rows whose target-code prefix matches parent district | 1,698 of 1,699 |
| TFC target rows whose TFC-code prefix matches target-CHV-code prefix | 1,696 of 1,699 |
| CHV teams with one assignment district and matching CHV-code prefix | 1,992 |
| CHV teams with one assignment district but prefix mismatch | 18 |
| CHV teams with multiple assignment districts and prefix matching one | 9 |
| legacy `iccm.chv_malaria_data` CHV codes | 2,450 |
| legacy CHV codes overlapping current CHV teams | 1,827 |
| legacy CHV codes overlapping current TFC targets | 1,487 |
| legacy CHV codes with multiple legacy district codes | 0 |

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

1. `iccm_chv_scope_input`
   - one active CHV catchment assignment row.
   - plus one unresolved registry row for each enabled CHV team-position with
     no active assignment.
   - keeps CHV identity, work-area catchment scope, and assignment-derived
     district evidence visible but not treated as final admin truth.

2. `iccm_tfc_chv_authority_input`
   - one active TFC assignment target row.
   - carries TFC team-position, target platform org unit, normalized CHV code,
     matched CHV team-position if present, and bridge/admin quality status.
   - represents current TFC target responsibility evidence only.

3. `iccm_tfc_chv_authority_exception`
   - small reviewed exception layer only for unresolved/ambiguous TFC target
     bridges, explicit excludes, approved district/admin overrides, or future
     maintained source decisions.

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
is an inferred final context surface. The MVP rebuilds the authority inputs from
`public` with smaller fields and clearer quality states before promoting
anything generic.

## Questions for Hamza

1. I kept the 29 enabled CHV teams without active assignment as unresolved
   registry/scope rows, not as active catchment rows. Confirm if that is the
   right MVP behavior.
2. I used the normalized TFC target bridge for MVP: strip one leading `9` from
   target `org_unit.code` and match to CHV `team.code`. Confirm if this is
   approved as the current bridge rule.
3. I kept the 15 matched-but-warning TFC target rows as `valid_with_warning`
   and the 19 no-CHV-team matches as `unresolved`. Confirm if district
   mismatch should stay warning rather than blocking the relationship.
4. Should the 11 active CHV submissions without active root events be treated
   as projection gaps and excluded from observed facts until events appear, or
   should we investigate them before building the observed overlay?
