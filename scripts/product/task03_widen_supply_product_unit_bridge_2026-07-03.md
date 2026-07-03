# Task 03: Widen Supply Product Unit Bridge

Date: 2026-07-03

Status: built and checked in `datarun_meta`.

## Purpose

Move from the RDT-only proof checkpoint to the active product/unit bridge for
all profiled routine and AMDD supply categories.

This avoided turning the product layer into a long RDT-only task. PMQ was
later closed as distinct 15 mg and 7.5 mg product keys in task 04.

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
| observed routine + AMDD category rows checked | 37,170 |
| observed rows joined to bridge | all |
| routine base quantity versus old MVP convention quantity | matched |
| explicit UOM rows requiring re-profile | 0 |
| check failures | 0 |

Bridge status summary:

| status | rows | meaning |
| --- | ---: | --- |
| `valid` | 18 | RDT, artesunate injection, ACT, and PMQ rows after task 04 closure. |
| `valid_with_warning` | 0 | No current product/unit warning gates. |

PMQ closure coverage retained by the bridge:

| source slice | source category | rows | submissions | product key |
| --- | --- | ---: | ---: | --- |
| AMDD team receipt | `PMQ15MGTape10Tablets` | 56 | 53 | `primaquine_15mg` |
| AMDD team receipt | `PMQTape10Tablets` | 13 | 12 | `primaquine_7_5mg` |
| AMDD team return | `PMQ15MGTape10Tablets` | 21 | 14 | `primaquine_15mg` |
| AMDD team return | `PMQTape10Tablets` | 4 | 4 | `primaquine_7_5mg` |
| routine receipt | `PMQ15MGTape10Tablets` | 7 | 7 | `primaquine_15mg` |
| routine receipt | `PMQTape10Tablets` | 5 | 5 | `primaquine_7_5mg` |
| routine stocktake | `Primaquin_15_mg_tablet` | 5,646 | 4,913 | `primaquine_15mg` |
| routine stocktake | `Primaquin_7.5_mg_tablet` | 608 | 536 | `primaquine_7_5mg` |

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
quantity and base-unit quantity without reintroducing product CASE logic.

## Questions For Hamza

None blocking.
