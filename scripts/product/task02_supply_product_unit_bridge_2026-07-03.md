# Task 02: Supply Product Unit Bridge

Date: 2026-07-03

Status: superseded by widened all-profiled bridge build/check.

This note records the first RDT-only bridge checkpoint. It is historical
evidence, not the current active bridge boundary. The active bridge was widened
after task 21 evidence showed the risk was concentrated in PMQ and could be
handled with `valid_with_warning` status instead of blocking all products.

## Purpose

Implement the first RDT-only product/unit bridge without widening the product
contract. This proved the bridge/check mechanics before the bridge was widened.

Build:

[01_build_supply_product_unit_bridge.sql](/home/hamza/datarun_analytics/scripts/product/01_build_supply_product_unit_bridge.sql)

Check:

[02_check_supply_product_unit_bridge.sql](/home/hamza/datarun_analytics/scripts/product/02_check_supply_product_unit_bridge.sql)

Database table:

```text
product_work.supply_product_unit_bridge
```

## Scope

At this checkpoint, the bridge contained only the four valid RDT rows from
[SUPPLY_PRODUCT_UNIT_CONTRACT.md](/home/hamza/datarun_analytics/scripts/product/SUPPLY_PRODUCT_UNIT_CONTRACT.md):

| source category | source quantity context | product | submitted unit | base unit | multiplier |
| --- | --- | --- | --- | --- | ---: |
| `MRDT25` | `movement_quantity` | `mrdt` | `pack_25_cassettes` | `cassette` | 25 |
| `mrdt_cassette` | `stocktake_balance` | `mrdt` | `cassette` | `cassette` | 1 |
| `DRDT10` | `movement_quantity` | `drdt` | `pack_10_cassettes` | `cassette` | 10 |
| `drdt_cassette` | `stocktake_balance` | `drdt` | `cassette` | `cassette` | 1 |

## Check Result

Executed on 2026-07-03 against `datarun_meta`.

| check | result |
| --- | --- |
| bridge rows | 4 |
| observed RDT rows joined | all |
| bridge base quantity versus old MVP convention quantity | matched |
| explicit UOM values requiring re-profile | 0 |
| check failures | 0 |

Observed join summary:

| movement | source category | rows | submissions | bridge base quantity |
| --- | --- | ---: | ---: | ---: |
| receipt | `MRDT25` | 71 | 71 | 28,375 |
| receipt | `DRDT10` | 48 | 48 | 520 |
| stocktake | `mrdt_cassette` | 5,571 | 5,203 | 1,458,521 |
| stocktake | `drdt_cassette` | 1,028 | 931 | 41,940 |

## Boundary

This checkpoint does not define source extraction, target scope, custody,
inventory consumption, completeness, correlation, dashboards, or BI marts.

The active product-layer implementation should use the widened bridge in
`01_build_supply_product_unit_bridge.sql`, not this checkpoint's RDT-only row
set.

## Questions For Hamza

None blocking.
