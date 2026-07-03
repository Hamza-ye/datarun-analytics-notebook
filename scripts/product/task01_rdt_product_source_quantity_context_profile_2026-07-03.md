# Task 01: RDT Product Source Quantity Context Profile

Date: 2026-07-03

Status: completed profile; historical proof for the widened product/unit
bridge.

## Purpose

Validate the RDT product/unit assumptions before creating a product contract or
bridge. This profile checks the active routine stock observed detail only:

```text
supply_work.supply_routine_stock_movement_observed_detail
```

It does not define consumption, ledger balances, completeness, or BI metrics.

## Profile Script

[00_profile_rdt_product_source_quantity_context_assumptions.sql](/home/hamza/datarun_analytics/scripts/product/00_profile_rdt_product_source_quantity_context_assumptions.sql)

Executed against `datarun_meta` on 2026-07-03.

## Result

The narrow RDT assumptions held for the current observed routine stock rows.

| check | result |
| --- | --- |
| RDT detail rows | 6,718 |
| unexpected category/source quantity context rows | 0 |
| product key parity mismatches against old embedded CASE output | 0 |
| base quantity parity mismatches against old embedded CASE output | 0 |
| normalization-status parity mismatches | 0 |
| non-OK quantity rows | 0 |
| non-OK commodity rows | 0 |

Observed category/source quantity context summary:

| movement | source category | source quantity context | rows | submissions | base-unit quantity |
| --- | --- | --- | ---: | ---: | ---: |
| receipt | `MRDT25` | movement quantity, pack of 25 cassettes | 71 | 71 | 28,375 |
| receipt | `DRDT10` | movement quantity, pack of 10 cassettes | 48 | 48 | 520 |
| stocktake | `mrdt_cassette` | stocktake balance, cassette | 5,571 | 5,203 | 1,458,521 |
| stocktake | `drdt_cassette` | stocktake balance, cassette | 1,028 | 931 | 41,940 |

## UOM Boundary

Routine receipt metadata has a `wh_uom` element, but the current observed data
has zero submitted UOM values. Routine stocktake metadata has no `wh_uom`
element.

For this slice, unit meaning must therefore come from reviewed source category
plus source quantity context, not from observed explicit UOM values.

If explicit UOM values appear later, they should be profiled at the product
boundary before overriding the category/source quantity context rule.

## Consumption Boundary

Stocktake rows sometimes carry reported `consumed_quantity`:

| source category | stocktake rows | rows with reported consumed quantity |
| --- | ---: | ---: |
| `mrdt_cassette` | 5,571 | 1,664 |
| `drdt_cassette` | 1,028 | 293 |

This profile treats reported consumed quantity as source evidence only. It does
not accept it as the consumption method. Consumption remains a future
inventory/ledger decision.

## Decision

This profile proved the first source-context and multiplier mechanics. The
active product/unit bridge now covers all profiled routine and AMDD categories;
PMQ 15 mg and PMQ 7.5 mg were later closed as distinct valid product keys.

## Questions For Hamza

None blocking.
