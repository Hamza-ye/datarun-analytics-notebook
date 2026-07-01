# Task 12 Regular Stock Event Fact Canonical Trial

Date: 2026-07-02

Created objects:

- `supply_work.supply_regular_stock_canonical_value_projection`
- `supply_work.supply_regular_stock_event_fact_canonical_trial`

Scripts:

- [22_build_supply_regular_stock_event_fact_canonical_trial.sql](/home/hamza/datarun_analytics/scripts/supply/22_build_supply_regular_stock_event_fact_canonical_trial.sql)
- [23_check_supply_regular_stock_event_fact_canonical_trial.sql](/home/hamza/datarun_analytics/scripts/supply/23_check_supply_regular_stock_event_fact_canonical_trial.sql)

## Purpose

This is the first concrete test of whether the upstream platform contract can
replace the older JSON-backed regular stock event fact.

The old `supply_regular_stock_event_fact` is kept as MVP evidence and as a
reconciliation target. This trial rebuilds the same receipt/stocktake event
surface from `public.events` plus `public.tall_canonical` values discovered
through `public.canonical_element`.

## Build Shape

The build creates a narrow canonical projection first:

| object | role |
| --- | --- |
| `supply_regular_stock_canonical_value_projection` | One row per relevant regular stock field value from `tall_canonical`, with field role, `canonical_element_id`, `canonical_path`, typed value, and option resolution. |
| `supply_regular_stock_event_fact_canonical_trial` | One row per regular receipt/stocktake event, with root/detail lineage from `events` and business values from the narrow canonical projection. |

The support projection is indexed by:

- `(submission_uid, instance_key, movement_type, field_role)`
- `(movement_type, field_role, canonical_element_id)`

This is a domain-local performance tactic for the trial. It does not change the
source contract or create a shared authority layer.

## Result

Build output:

| object | rows |
| --- | ---: |
| `supply_regular_stock_canonical_value_projection` | 88,521 |
| `supply_regular_stock_event_fact_canonical_trial` | 41,863 |

Event coverage matches the active source events exactly:

| movement | role | source events | canonical fact events | delta |
| --- | --- | ---: | ---: | ---: |
| receipt | root | 76 | 76 | 0 |
| receipt | detail | 182 | 182 | 0 |
| stocktake | root | 5,916 | 5,916 | 0 |
| stocktake | detail | 35,689 | 35,689 | 0 |

Projection field coverage:

| movement | field role | projection rows | submissions | instances |
| --- | --- | ---: | ---: | ---: |
| receipt | `business_date` | 76 | 76 | 76 |
| receipt | `commodity` | 182 | 76 | 182 |
| receipt | `quantity` | 182 | 76 | 182 |
| receipt | `receipt_voucher_number` | 76 | 76 | 76 |
| stocktake | `business_date` | 5,916 | 5,916 | 5,916 |
| stocktake | `commodity` | 35,689 | 5,446 | 35,689 |
| stocktake | `consumed_quantity` | 10,711 | 1,614 | 10,711 |
| stocktake | `quantity` | 35,689 | 5,446 | 35,689 |

No duplicate value groups were observed in this projection.

## Comparison To Old JSON-Backed Fact

Event coverage matched exactly:

| movement | role | old rows | canonical rows | old only | canonical only |
| --- | --- | ---: | ---: | ---: | ---: |
| receipt | root | 76 | 76 | 0 | 0 |
| receipt | detail | 182 | 182 | 0 | 0 |
| stocktake | root | 5,916 | 5,916 | 0 | 0 |
| stocktake | detail | 35,689 | 35,689 | 0 | 0 |

Business dates match exactly.

All receipt values match exactly.

The only value differences are 223 stocktake detail rows:

| old fact state | canonical trial state | rows |
| --- | --- | ---: |
| `MISSING_CURRENT_PAYLOAD` for detail, quantity, and commodity | `OK` for detail, quantity, and commodity | 223 |

These are rows where `events` and `tall_canonical` have active canonical values,
but the old JSON-backed fact could not find the detail row in current
`data_submission.form_data`. This supports the upstream contract decision:
`tall_canonical` is the better default value source for durable downstream
surfaces.

## Decision

The canonical-source path is viable for this regular receipt/stocktake slice.

Do not replace the old fact silently yet. The next safe move is to point the
routine ledger join trial at `supply_regular_stock_event_fact_canonical_trial`
and compare authority outcomes before renaming or retiring the JSON-backed fact.

## Questions for Hamza

None for this task.
