# Task 12 Routine Stock Movement Observed Detail

Date: 2026-07-02

Created object:

- `supply_work.supply_routine_stock_movement_observed_detail`

Scripts:

- [22_build_supply_routine_stock_movement_observed_detail.sql](/home/hamza/datarun_analytics/activities/supply/scripts/22_build_supply_routine_stock_movement_observed_detail.sql)
- [23_check_supply_routine_stock_movement_observed_detail.sql](/home/hamza/datarun_analytics/activities/supply/scripts/23_check_supply_routine_stock_movement_observed_detail.sql)

## Purpose

This established the observed-work source for routine receipt and stocktake.

The legacy `supply_regular_stock_event_fact` is now closed as a removal-bound
historical artifact. It must not be used as an input for active work.

## Build Shape

The build creates a narrow temporary observed-value stage first:

| object | role |
| --- | --- |
| `routine_stock_movement_observed_value_stage` | Temporary build stage with one row per relevant routine stock field value from `tall_canonical`, with field role, source element/path lineage, typed value, and option resolution. |
| `supply_routine_stock_movement_observed_detail` | One row per routine receipt/stocktake event, with root/detail lineage from `events` and business values from the temporary observed-value stage. |

Current reconciliation note: assignment-scope enrichment is no longer carried by
this observed-work surface. Assignment-scope context now belongs behind the
authority/projection boundary.

The support projection is indexed by:

- `(submission_uid, instance_key, movement_type, field_role)`
- `(movement_type, field_role, canonical_element_id)`

This is a domain-local performance tactic for the build. The stage is not
persisted as a `supply_work` surface, does not change the source contract, and
does not create a shared authority layer.

## Result

Build output:

| object | rows |
| --- | ---: |
| temporary observed-value stage | 91,308 |
| `supply_routine_stock_movement_observed_detail` | 42,795 |

Event coverage matches the active source events exactly:

| movement | role | source events | observed events | delta |
| --- | --- | ---: | ---: | ---: |
| receipt | root | 76 | 76 | 0 |
| receipt | detail | 182 | 182 | 0 |
| stocktake | root | 6,039 | 6,039 | 0 |
| stocktake | detail | 36,498 | 36,498 | 0 |

Projection field coverage:

| movement | field role | projection rows | submissions | instances |
| --- | --- | ---: | ---: | ---: |
| receipt | `business_date` | 76 | 76 | 76 |
| receipt | `commodity` | 182 | 76 | 182 |
| receipt | `quantity` | 182 | 76 | 182 |
| receipt | `receipt_voucher_number` | 76 | 76 | 76 |
| stocktake | `business_date` | 6,039 | 6,039 | 6,039 |
| stocktake | `commodity` | 36,498 | 5,566 | 36,498 |
| stocktake | `consumed_quantity` | 11,520 | 1,734 | 11,520 |
| stocktake | `quantity` | 36,498 | 5,566 | 36,498 |

No duplicate value groups were observed in this projection.

## Closure Evidence From Completed Parity Check

Event coverage matched exactly:

| movement | role | old rows | observed rows | old only | observed only |
| --- | --- | ---: | ---: | ---: | ---: |
| receipt | root | 76 | 76 | 0 | 0 |
| receipt | detail | 182 | 182 | 0 | 0 |
| stocktake | root | 5,916 | 5,916 | 0 | 0 |
| stocktake | detail | 35,689 | 35,689 | 0 | 0 |

Business dates match exactly.

All receipt values match exactly.

The only value differences are 223 stocktake detail rows:

| old fact state | observed detail state | rows |
| --- | --- | ---: |
| `MISSING_CURRENT_PAYLOAD` for detail, quantity, and commodity | `OK` for detail, quantity, and commodity | 223 |

These are rows where `events` and `tall_canonical` have active canonical values,
but the old JSON-backed fact could not find the detail row in current
`data_submission.form_data`. This supports the upstream contract decision:
`tall_canonical` is the better default value source for durable downstream
surfaces.

## Decision

The platform-source-contract path is viable for this routine receipt/stocktake
slice.

Use `supply_routine_stock_movement_observed_detail` as the observed-work
source for active routine work. The JSON-backed fact is removal-bound
historical evidence only.

The old persistent `supply_regular_stock_canonical_value_projection` and
`supply_regular_stock_event_fact_canonical_trial` names are removal-bound. The
active object uses `routine` because this slice follows the routine stock-work
authority path, not a campaign or temporary custody path.

Latest rebuild keeps assignment-scope enrichment out of this observed-work
surface. `supply_work.supply_routine_stock_movement_authority_projection`
reads assignment-scope context from `ref_core.relationship` when authority
context is needed.
One-time closure parity against the retired roster passed for 42,218 observed rows
with 0 mismatches across assignment key, team, target org unit, district,
governorate, and assignment active/deleted flags.

This parity result settles the source of assignment-scope evidence. It does not
settle assignment scope as an observed-extraction responsibility.

## 2026-07-03 Routine Authority Boundary Cleanup

The boundary cleanup moved `assignment_scope_key`, actor team enrichment, stock org-unit
authority context, district/governorate rollups, and roster-match flags out of
`supply_routine_stock_movement_observed_detail`.

The observed surface still carries source event/submission assignment, team,
org-unit, activity, template, business-date, category, quantity, and source
quality fields. It no longer joins `ref_core.relationship`.

Routine authority and product quantity scripts now consume stock/team context
from `supply_routine_stock_movement_authority_projection`, not from the
observed detail surface.

## Questions for Hamza

None for this task.
