# Task 26: Routine Inventory Movement Handoff Build Plan

Date: 2026-07-03

Status: built and checked in `datarun_meta`.

## Purpose

Build the second routine inventory-path SQL surface:

```text
supply_work.supply_routine_inventory_movement_handoff
```

This surface brings accepted routine receipt quantity rows and selected routine
stocktake snapshots into one inventory handoff shape for later inference work.
It is not a balance table, inferred consumption surface, completeness output,
or BI mart.

## Sequence From Current Standing

1. Build movement handoff rows from accepted receipt detail rows and selected
   stocktake snapshots.
2. Check grain, row counts, signs, period state, warning visibility, and
   dependency isolation.
3. Commit the movement handoff.
4. Build inferred/apparent consumption only after movement handoff checks pass.
5. Pause before completeness/readiness dependency, BI outputs, campaign
   inventory, ICCM stock work, or generalized inventory naming.

## Output Grain

Receipt movement rows:

```text
one row per accepted routine receipt product quantity projection row
```

Stocktake snapshot rows:

```text
one row per selected routine stocktake snapshot
```

The output should carry a `handoff_row_type` value:

- `receipt_movement`
- `stocktake_snapshot`

## Accepted Input Tables

Use only:

- `supply_work.supply_routine_stock_product_quantity_projection`
- `supply_work.supply_routine_stocktake_snapshot_selection`

Do not consume:

- `supply_work.supply_hf_reporting_completeness_month_mvp`
- AMDD/campaign surfaces
- ICCM surfaces
- archived legacy JSON-path facts, period marts, or ledger trials
- removal-bound objects

## Eligibility Rules

Receipt rows are eligible when:

```sql
movement_type = 'receipt'
AND authority_status IN ('valid', 'valid_with_warning')
AND product_quantity_eligible_flag = true
```

Stocktake snapshot rows are eligible from
`supply_routine_stocktake_snapshot_selection`.

If unresolved or product-ineligible receipt rows appear in a future run, they
are not eligible for core handoff and must be reported by the check.

`valid_with_warning` rows remain eligible. Warning context stays visible.

## Quantity And Sign Rules

Receipt rows:

- `movement_sign = 1`
- `movement_base_unit_quantity = base_unit_quantity`
- `snapshot_base_unit_quantity = NULL`

Stocktake snapshot rows:

- `movement_sign = NULL`
- `movement_base_unit_quantity = NULL`
- `snapshot_base_unit_quantity = selected_snapshot_base_unit_quantity`

Stocktake rows are stock-on-hand snapshots, not movements.

## Period State

Carry the accepted simple calendar period state:

```text
period_state = 'open'   when business_month >= date_trunc('month', CURRENT_DATE)
period_state = 'closed' when business_month <  date_trunc('month', CURRENT_DATE)
```

For receipt rows, derive this directly from the receipt `business_month`.
For stocktake rows, carry the selected snapshot `period_state`.

Finalized inference outputs must exclude `period_state = 'open'` by default,
but this handoff may retain open-period rows as nonfinal handoff evidence.

## Required Columns

The output must carry enough shared context for inference without becoming a
large audit surface:

- `inventory_movement_handoff_key`
- `handoff_row_type`
- `target_hf_code`
- `target_hf_name`
- `stock_org_unit_uid`
- `stock_org_unit_code`
- `stock_org_unit_name`
- `product_key`
- `product_family`
- `base_unit_key`
- `business_date`
- `business_month`
- `period_state`
- `source_submission_uid`
- `source_event_id`
- `authority_status`
- `source_status`
- `movement_sign`
- `movement_base_unit_quantity`
- `snapshot_base_unit_quantity`
- `source_row_key`
- `source_surface`
- `handoff_status`

`source_status` should preserve row-level warning context. `handoff_status`
should use:

- `eligible`
- `eligible_with_warning`

## Check Requirements

The check script must prove:

1. output keys are unique;
2. receipt handoff row count equals eligible routine receipt product rows;
3. stocktake handoff row count equals selected stocktake snapshots;
4. receipt movement signs and quantities match the accepted rule;
5. stocktake snapshot rows have no movement sign and carry selected snapshot
   quantities;
6. period state follows the accepted calendar rule;
7. warning rows remain visible as `eligible_with_warning`;
8. unresolved or ineligible receipt rows are counted and reported;
9. no dependency exists on parked completeness, AMDD/campaign, ICCM, archived,
   or removal-bound objects.

## Expected Current Profile

The current profile expects approximately:

| evidence | count |
| --- | ---: |
| eligible receipt movement rows | 182 |
| selected stocktake snapshot rows | 28,364 |
| total handoff rows | 28,546 |
| receipt `valid_with_warning` rows | 10 |
| selected stocktake `selected_with_warning` rows | 15,330 |
| open-period stocktake snapshot rows | 82 |

These are live evidence, not permanent thresholds. Checks should assert
contract invariants, not exact historical counts.

## Stop Points

Stop before writing SQL if any of these appear:

- the handoff needs completeness/readiness denominator logic;
- stocktake rows need a movement sign;
- receipt source or holder semantics require a different contract;
- unresolved receipt rows cannot be excluded and reported cleanly;
- inferred consumption logic starts to leak into this handoff.

No open question blocks the movement handoff build.

## Build And Check Result

Build:

- [44_build_supply_routine_inventory_movement_handoff.sql](/home/hamza/datarun_analytics/activities/supply/scripts/44_build_supply_routine_inventory_movement_handoff.sql)

Check:

- [45_check_supply_routine_inventory_movement_handoff.sql](/home/hamza/datarun_analytics/activities/supply/scripts/45_check_supply_routine_inventory_movement_handoff.sql)

Database table:

```text
supply_work.supply_routine_inventory_movement_handoff
```

Executed on 2026-07-03 against `datarun_meta`.

| handoff_row_type | period_state | handoff_status | rows |
| --- | --- | --- | ---: |
| receipt_movement | closed | eligible | 172 |
| receipt_movement | closed | eligible_with_warning | 10 |
| stocktake_snapshot | closed | eligible | 13,034 |
| stocktake_snapshot | closed | eligible_with_warning | 15,248 |
| stocktake_snapshot | open | eligible_with_warning | 82 |

Check result:

| check | result |
| --- | --- |
| total handoff rows | 28,546 |
| receipt movement rows | 182 |
| stocktake snapshot rows | 28,364 |
| duplicate handoff keys | 0 |
| receipt row count vs eligible product rows | matched |
| stocktake row count vs selected snapshots | matched |
| receipt quantity/sign/source lineage | matched |
| stocktake quantity/source lineage | matched |
| blocking receipt input rows | 0 |
| missing required values | 0 |
| period-state mismatch | 0 |
| hidden warning conditions | 0 |
| unexpected source surfaces | 0 |
| missing source event or product quantity keys | 0 |
| check failures | 0 |

This surface is the checked routine-only movement handoff. The next safe
routine inventory step is inferred/apparent period inference from this handoff;
do not add completeness/readiness, BI, campaign, or ICCM dependencies to that
step without a separate accepted contract.
