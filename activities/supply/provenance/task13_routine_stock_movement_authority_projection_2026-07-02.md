# Task 13 Routine Stock Movement Authority Projection

Date: 2026-07-02

Created object:

- `supply_work.supply_routine_stock_movement_authority_projection`

Scripts:

- [24_build_supply_routine_stock_movement_authority_projection.sql](/home/hamza/datarun_analytics/activities/supply/scripts/24_build_supply_routine_stock_movement_authority_projection.sql)
- [25_check_supply_routine_stock_movement_authority_projection.sql](/home/hamza/datarun_analytics/activities/supply/scripts/25_check_supply_routine_stock_movement_authority_projection.sql)

## Purpose

Continue routine authority projection work from the observed-work surface built
from the platform source contract instead of the old JSON-backed stock fact.

The table is an authority-annotated routine stock movement projection, not a
final inventory ledger. It keeps the three layer questions separate:

| question | input in this projection |
| --- | --- |
| observed work | `supply_routine_stock_movement_observed_detail` |
| assignment-scope context | `ref_core.relationship` with `relationship_type = 'assignment_scope'` |
| planned receipt target HF | `ref_core.target_list` with `source_authority_key = 'supply_routine_receipt_scope'` |
| receipt source MU | `ref_core.relationship` with `relationship_type = 'team_position_source_mu_context'` |
| receipt target-HF to MU route/group context | `ref_core.relationship` with `relationship_type = 'target_org_unit_mu_route_group_context'` |
| stocktake target HF identity bridge | stock org-unit code to `dims.dim_health_facilities` or explicit warning bridge |

## Result

Build output: `36,179` detail rows.

Movement grain:

| movement | detail rows | submissions | assignments | target HFs | commodities |
| --- | ---: | ---: | ---: | ---: | ---: |
| receipt | 182 | 76 | 74 | 74 | 9 |
| stocktake | 36,498 | 5,566 | 1,272 | 1,272 | 9 |

Authority status:

| movement | authority status | target HF status | route context | rows |
| --- | --- | --- | --- | ---: |
| receipt | `valid` | `valid` | `same_mu` | 172 |
| receipt | `valid_with_warning` | `valid` | `no_target_mu_route_group` | 5 |
| receipt | `valid_with_warning` | `valid` | `cross_mu_route` | 3 |
| receipt | `valid_with_warning` | `valid_with_warning` | `no_target_mu_route_group` | 2 |
| stocktake | `valid` | `valid` | null | 35,188 |
| stocktake | `valid_with_warning` | `valid_with_warning` | null | 1,310 |

Target HF bridge methods:

| movement | target HF match method | rows | target HFs |
| --- | --- | ---: | ---: |
| receipt | `dims_hf_code` | 180 | 73 |
| receipt | `platform_org_unit_code_warning_bridge` | 2 | 1 |
| stocktake | `dims_hf_code` | 35,188 | 1,225 |
| stocktake | `platform_org_unit_code_warning_bridge` | 1,310 | 47 |

There are no unresolved rows.

Receipt target-list pressure test:

| check | result |
| --- | ---: |
| receipt detail rows | 182 |
| rows with `ref_core.target_list` key | 182 |
| distinct receipt target-list keys | 74 |
| rows with expected source authority | 182 |
| rows missing target-list key | 0 |
| historical target HF code/name/method/status mismatches vs retired input | 0 |
| historical authority status mismatches vs retired input | 0 |

Receipt source-MU relationship pressure test:

| check | result |
| --- | ---: |
| receipt detail rows | 182 |
| rows with `ref_core.relationship` source-MU key | 182 |
| distinct source-MU relationship keys | 3 |
| rows with expected source authority | 182 |
| rows missing source-MU relationship key | 0 |
| historical source-MU uid/code/name/status mismatches vs retired input | 0 |
| historical authority status mismatches vs retired input | 0 |

Receipt route/group relationship pressure test:

| check | result |
| --- | ---: |
| receipt detail rows | 182 |
| rows with route/group relationship key | 175 |
| distinct route/group relationship keys | 72 |
| rows with expected route/group source authority | 175 |
| unexpected missing route/group relationship rows | 0 |
| `same_mu` rows | 172 |
| `cross_mu_route` rows | 3 |
| `no_target_mu_route_group` rows | 7 |
| `ambiguous_target_mu_route_group` rows | 0 |

One-time closure parity against the retired combined authority input passed
with 182 receipt rows and 0 mismatches after mapping old
`*_catchment` status labels to the new `*_route_group` labels. Do not keep the
old table as a future comparison path.

## Closure Evidence From Completed Authority Check

Authority outcomes are stable:

| movement | coverage mismatch | authority status mismatch | authority source mismatch | target HF mismatch | route context mismatch |
| --- | ---: | ---: | ---: | ---: | ---: |
| receipt | 0 | 0 | 0 | 0 | 0 |
| stocktake | 0 | 0 | 0 | 0 | 0 |

The only differences are `223` stocktake detail rows with changed metric
eligibility and quantity. These are the rows recovered by the canonical
observed-work source where the old JSON-backed fact had
`MISSING_CURRENT_PAYLOAD`.

## Decision

Use `supply_routine_stock_movement_authority_projection` for the product
quantity projection step.

The projection no longer depends on
`supply_work.supply_routine_mu_authority_input`. Mark that old combined input
as removal-bound and keep its scripts archived.

Mark `supply_regular_stock_event_fact` as removal-bound legacy evidence. It
should not be used as an input for new downstream work after this checkpoint.

## 2026-07-03 Routine Authority Boundary Cleanup

Assignment-scope enrichment is no longer carried by
`supply_routine_stock_movement_observed_detail` and into this authority projection.
The projection preserves the existing routine authority output columns
(`actor_team_code`, `stock_org_unit_uid`, `stock_org_unit_code`,
`stock_org_unit_name`) while sourcing them from `ref_core.relationship`.

Routine product quantity now consumes those columns from this projection,
keeping observed extraction source-faithful.

Treat the old `supply_routine_ledger_join_trial_canonical` name as
removal-bound. Do not use it as a validation, comparison, or downstream input
path.

## Questions for Hamza

None for this task.
