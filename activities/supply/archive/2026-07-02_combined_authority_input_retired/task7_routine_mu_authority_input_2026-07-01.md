# Task 7 Routine MU Authority Input

Date: 2026-07-01
Last updated: 2026-07-02

Created object:

- `supply_work.supply_routine_mu_authority_input`

Scripts:

- [14_build_supply_routine_mu_authority_input.sql](/home/hamza/datarun_analytics/scripts/supply/14_build_supply_routine_mu_authority_input.sql)
- [15_check_supply_routine_mu_authority_input.sql](/home/hamza/datarun_analytics/scripts/supply/15_check_supply_routine_mu_authority_input.sql)

## Purpose

Build the first MVP authority input for the routine MU -> HF supply slice.

Scope:

- routine receipt activity `malariaunits_hfs`.
- one row per active `malariaunits_hfs` assignment that is eligible for
  `hf_receipt_902` through both `assignment.forms` and `team.form_permissions`.
- MU side keyed by the MU `public.org_unit.uid` stored in
  `public.org_unit_group.properties_map`.

This is a learning surface and not the final reference-layer contract.

## Source Decision

Use the public source path for generation:

```text
public.team
-> public.team.form_permissions allows hf_receipt_902 ADD_SUBMISSIONS
-> public.assignment.forms includes hf_receipt_902
-> public.team_user
-> public.app_user
-> public.user_group_users
-> public.user_group
-> matched public.org_unit_group
-> public.org_unit_group.properties_map.ou_uid
-> public.org_unit
```

The `dims` tables remain evidence/comparison inputs:

- `dims.dim_malaria_unit_user_group`
- `dims.dim_malaria_unit_assigned_ous`

Public source equivalence checks on 2026-07-01:

| check | result |
| --- | --- |
| MU org-unit groups resolving to `public.org_unit` | 11 of 11 |
| `org_unit_group_members` vs `dim_malaria_unit_assigned_ous` | 29,474 matched, 0 delta |
| `user_group_users` vs `dim_malaria_unit_user_group` | 33 matched, 0 delta |

## Result

| measure | count |
| --- | ---: |
| rows | 2,476 |
| distinct assignments | 2,476 |
| templates | 1: `hf_receipt_902` |
| teams | 22 |
| MU org units | 11 |
| target HF keys | 1,105 |
| target HFs matched by `dims.dim_health_facilities.hf_code` | 1,069 |
| target HFs bridged by platform org-unit code | 36 |

Authority status:

| status | rows |
| --- | ---: |
| `valid` | 2,044 |
| `valid_with_warning` | 323 |
| `unresolved` | 109 |

Status breakdown:

| authority status | MU context | target HF | route context | rows |
| --- | --- | --- | --- | ---: |
| `valid` | `valid` | `valid` | `same_mu` | 2,044 |
| `valid_with_warning` | `valid` | `valid` | `cross_mu_route` | 243 |
| `unresolved` | `no_mu_user_group` | `valid` | `no_team_mu_context` | 99 |
| `valid_with_warning` | `valid` | `valid_with_warning` | `same_mu` | 54 |
| `valid_with_warning` | `valid` | `valid_with_warning` | `cross_mu_route` | 12 |
| `unresolved` | `no_mu_user_group` | `valid_with_warning` | `no_team_mu_context` | 10 |
| `valid_with_warning` | `valid` | `valid_with_warning` | `no_target_mu_catchment` | 8 |
| `valid_with_warning` | `valid` | `valid` | `no_target_mu_catchment` | 6 |

Target HF bridge methods:

| method | rows | target org units |
| --- | ---: | ---: |
| `dims_hf_code` | 2,392 | 1,069 |
| `platform_org_unit_code_mvp_bridge` | 84 | 36 |

Team `1202` source-MU status:

| source MU status | target MU group | target MU code | target HF method | rows |
| --- | --- | --- | --- | ---: |
| `no_mu_user_group` | `oug_mu_abbs_unit` | `1704021` | `dims_hf_code` | 88 |
| `no_mu_user_group` | `oug_mu_qanawos` | `1806018` | `dims_hf_code` | 11 |
| `no_mu_user_group` | `oug_mu_abbs_unit` | `1704021` | `platform_org_unit_code_mvp_bridge` | 10 |

## Interpretation

The provisional routine authority path is strong enough for the first MVP ledger
join:

- 21 of 22 routine receipt teams resolve directly to an MU org unit through
  team-user/user-group evidence.
- team `1202` is receipt-eligible, but its user has no MU user-group evidence;
  its source MU remains unresolved. Target catchment evidence is retained only
  as route/review evidence.
- target HF matching covers all 1,105 active routine target org units after the
  temporary platform org-unit-code bridge.
- cross-MU route rows remain `valid_with_warning`, not hidden.

The next pass should use this surface to join routine receipt rows while keeping
warning and unresolved rows visible. The `platform_org_unit_code_mvp_bridge`
rows should stay behind the HF bridge review gate. When triggered, each row
should either disappear after `dims.dim_health_facilities` is updated and the
generated surfaces are rebuilt, or become a reviewed `target_hf_bridge`
exception. Do not patch or bridge them silently.

## Questions for Hamza

None for the current MVP pass. Team `1202` stays unresolved until the platform
user-group membership is corrected or a manual source-MU exception is approved.
