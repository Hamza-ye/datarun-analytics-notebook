# Task 02: Supply Product Unit Bridge

Date: 2026-07-03

Status: built and checked in `datarun_meta`.

## Purpose

Implement the first accepted product/unit bridge without widening the product
contract.

Build:

[01_build_supply_product_unit_bridge.sql](/home/hamza/datarun_analytics/scripts/product/01_build_supply_product_unit_bridge.sql)

Check:

[02_check_supply_product_unit_bridge.sql](/home/hamza/datarun_analytics/scripts/product/02_check_supply_product_unit_bridge.sql)

Database table:

```text
product_work.supply_product_unit_bridge
```

## Scope

The bridge currently contains only the four accepted RDT rows from
[SUPPLY_PRODUCT_UNIT_CONTRACT.md](/home/hamza/datarun_analytics/scripts/product/SUPPLY_PRODUCT_UNIT_CONTRACT.md):

| source category | value role | product | submitted unit | base unit | multiplier |
| --- | --- | --- | --- | --- | ---: |
| `MRDT25` | `receipt_quantity` | `mrdt` | `pack_25_cassettes` | `cassette` | 25 |
| `mrdt_cassette` | `stocktake_balance` | `mrdt` | `cassette` | `cassette` | 1 |
| `DRDT10` | `receipt_quantity` | `drdt` | `pack_10_cassettes` | `cassette` | 10 |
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

This bridge is product/unit authority for the accepted RDT slice only. It does
not define source extraction, target scope, custody, inventory consumption,
completeness, correlation, dashboards, or BI marts.

The next product-layer implementation should be a product-aware routine stock
quantity projection that joins observed routine detail rows to this bridge. It
should preserve raw quantities beside base-unit quantities and expose only the
minimal product/unit status from the contract.

## Questions For Hamza

None blocking.
