# Task 10 Routine Ledger Join Trial

Date: 2026-07-02

Status: superseded historical note. This trial used the legacy JSON-backed
stock fact. Use
`supply_work.supply_routine_ledger_join_trial_canonical` for active MVP work.

Created object:

- `supply_work.supply_routine_ledger_join_trial`

Scripts:

- [20_build_supply_routine_ledger_join_trial.sql](/home/hamza/datarun_analytics/scripts/supply/20_build_supply_routine_ledger_join_trial.sql)
- [21_check_supply_routine_ledger_join_trial.sql](/home/hamza/datarun_analytics/scripts/supply/21_check_supply_routine_ledger_join_trial.sql)

## Purpose

Run the first narrow join trial from regular stock event facts into the routine
authority surface.

This is not a final ledger. It checks whether current receipt and stocktake
detail rows can carry enough authority/list context for downstream work without
hard-coding domain roles.

## Dependency Refresh

Before building this trial, the dependency tables were refreshed from current
public data:

| object | refreshed rows |
| --- | ---: |
| `supply_work.supply_regular_assignment_roster` | 3,991 |
| `supply_work.supply_regular_stock_event_fact` | 41,863 |
| `supply_work.supply_routine_ledger_join_trial` | 35,871 detail rows |

## Result

Movement grain:

| movement | detail rows | submissions | assignments | target HFs | commodities |
| --- | ---: | ---: | ---: | ---: | ---: |
| receipt | 182 | 76 | 74 | 74 | 9 |
| stocktake | 35,689 | 5,446 | 1,270 | 1,270 | 9 |

Authority status:

| movement | authority status | target HF status | route context | rows |
| --- | --- | --- | --- | ---: |
| receipt | `valid` | `valid` | `same_mu` | 172 |
| receipt | `valid_with_warning` | `valid` | `no_target_mu_catchment` | 5 |
| receipt | `valid_with_warning` | `valid` | `cross_mu_route` | 3 |
| receipt | `valid_with_warning` | `valid_with_warning` | `no_target_mu_catchment` | 2 |
| stocktake | `valid` | `valid` | null | 34,400 |
| stocktake | `valid_with_warning` | `valid_with_warning` | null | 1,289 |

Target HF bridge methods:

| movement | target HF match method | rows | target HFs |
| --- | --- | ---: | ---: |
| receipt | `dims_hf_code` | 180 | 73 |
| receipt | `platform_org_unit_code_mvp_bridge` | 2 | 1 |
| stocktake | `dims_hf_code` | 34,400 | 1,223 |
| stocktake | `platform_org_unit_code_mvp_bridge` | 1,289 | 47 |

There are no `unresolved` rows in the join trial. This means current submitted
receipt rows do not hit the unresolved team `1202` source-MU case.

## Interpretation

The routine receipt join validates the current MVP authority shape for submitted
receipt detail rows:

- source MU comes only from reviewed team-user/user-group authority.
- target HF comes from assignment target bridge.
- route warnings stay visible.
- target catchment does not fill missing source MU.

The stocktake side validates only target HF bridging from stocktake assignment
org units. It does not infer MU custody.

## Questions for Hamza

1. Should the 47 stocktake target HFs missing from `dims.dim_health_facilities`
   be reviewed together with the 36 receipt target HFs, or kept as a separate
   stocktake HF bridge review list?
