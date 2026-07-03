# Task 03: Widen Supply Product Unit Bridge

Date: 2026-07-03

Status: built and checked in `datarun_meta`.

## Purpose

Move from the RDT-only proof checkpoint to the active product/unit bridge for
all profiled routine and AMDD supply categories.

This avoids turning the product layer into a long RDT-only task while still
keeping uncertain PMQ rules visible as `valid_with_warning`.

## Build And Check

Build:

[01_build_supply_product_unit_bridge.sql](/home/hamza/datarun_analytics/scripts/product/01_build_supply_product_unit_bridge.sql)

Check:

[02_check_supply_product_unit_bridge.sql](/home/hamza/datarun_analytics/scripts/product/02_check_supply_product_unit_bridge.sql)

Database table:

```text
product_work.supply_product_unit_bridge
```

## Result

Executed on 2026-07-03 against `datarun_meta`.

| check | result |
| --- | --- |
| bridge rows | 18 |
| observed routine + AMDD category rows checked | 36,912 |
| observed rows joined to bridge | all |
| routine base quantity versus old MVP convention quantity | matched |
| explicit UOM rows requiring re-profile | 0 |
| check failures | 0 |

Bridge status summary:

| status | rows | meaning |
| --- | ---: | --- |
| `valid` | 14 | RDT, artesunate injection, and ACT rows. |
| `valid_with_warning` | 4 | PMQ rows with decision gates. |

Observed `valid_with_warning` PMQ coverage:

| source slice | source category | rows | submissions | gate |
| --- | --- | ---: | ---: | --- |
| AMDD team receipt | `PMQ15MGTape10Tablets` | 56 | 53 | `supply_product_unit_pmq15_multiplier` |
| AMDD team receipt | `PMQTape10Tablets` | 13 | 12 | `supply_product_unit_pmq_7_5_identity` |
| AMDD team return | `PMQ15MGTape10Tablets` | 21 | 14 | `supply_product_unit_pmq15_multiplier` |
| AMDD team return | `PMQTape10Tablets` | 4 | 4 | `supply_product_unit_pmq_7_5_identity` |
| routine receipt | `PMQ15MGTape10Tablets` | 7 | 7 | `supply_product_unit_pmq15_multiplier` |
| routine receipt | `PMQTape10Tablets` | 5 | 5 | `supply_product_unit_pmq_7_5_identity` |
| routine stocktake | `Primaquin_15_mg_tablet` | 5,610 | 4,879 | `supply_product_unit_pmq15_multiplier` |
| routine stocktake | `Primaquin_7.5_mg_tablet` | 604 | 533 | `supply_product_unit_pmq_7_5_identity` |

## Layering Guard

This widened bridge is still only product/category/unit interpretation.

It must not become:

- source authority for activity, assignment, team, org unit, or custody;
- inventory consumption or balance logic;
- completeness/readiness logic;
- case-stock correlation;
- dashboard or BI metric logic.

The next implementation should be a product-aware routine quantity projection
that joins observed routine stock detail to this bridge. It should preserve raw
quantity and base-unit quantity and carry PMQ `valid_with_warning` status
forward.

## Questions For Hamza

None blocking.
