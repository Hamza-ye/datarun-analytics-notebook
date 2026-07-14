# Task 17 Drop Supply Removal-Bound Objects

Date: 2026-07-02

## Purpose

Remove supply `supply_work` objects that were already marked
`removal_bound`, so old paths cannot be reused as validation, comparison, or
downstream inputs.

## Script

- [30_drop_supply_removal_bound_objects.sql](/home/hamza/datarun_analytics/activities/supply/scripts/30_drop_supply_removal_bound_objects.sql)

The script uses `DROP TABLE IF EXISTS` without `CASCADE`. A remaining database
dependency would block the drop.

## Pre-Drop Gate

The dependency gate found seven live supply removal-bound tables and no
PostgreSQL dependencies:

| object | size |
| --- | ---: |
| `supply_regular_assignment_roster` | 3560 kB |
| `supply_regular_stock_event_fact` | 46 MB |
| `supply_routine_mu_authority_input` | 2048 kB |
| `supply_routine_hf_bridge_review` | 56 kB |
| `supply_routine_ledger_join_trial` | 16 MB |
| `supply_facility_commodity_period_fact` | 12 MB |
| `supply_stocktake_completeness_fact` | 9088 kB |

The old `supply_regular_stock_canonical_value_projection`,
`supply_regular_stock_event_fact_canonical_trial`, and
`supply_hf_reporting_scope_input` objects were already absent.

## Result

The drop completed successfully.

Post-drop checks:

| check | result |
| --- | ---: |
| live supply removal-bound objects | 0 |
| view/materialized view/function references | 0 |
| PostgreSQL rewrite dependencies | 0 |
| work-schema unclassified live objects | 0 |
| live candidate objects | 10 |
| live removal-bound objects | 9 |

Current live `supply_work` objects are only:

- `supply_hf_reporting_completeness_month_mvp`
- `supply_hf_reporting_observed_overlay`
- `supply_routine_authority_exception`
- `supply_routine_authority_exception_active`
- `supply_routine_stock_movement_authority_projection`
- `supply_routine_stock_movement_observed_detail`

## Questions for Hamza

None.
