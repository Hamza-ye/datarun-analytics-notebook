# Task 22: Routine Stock Product Quantity Projection

Date: 2026-07-03

Status: built and checked in `datarun_meta`.

## Purpose

Create the first product-aware routine stock projection after the product/unit
bridge was settled.

This projection keeps the grain at one observed routine stock detail row and
adds only:

- routine authority context from the existing authority projection;
- reviewed product/unit meaning from `product_work.supply_product_unit_bridge`;
- raw source quantity beside base-unit quantity;
- minimal product quantity status.

It is not an inventory ledger, consumption method, completeness surface, BI
mart, campaign closeout rule, or stock-balance reconciliation.

## Build And Check

Build:

[36_build_supply_routine_stock_product_quantity_projection.sql](/home/hamza/datarun_analytics/scripts/supply/36_build_supply_routine_stock_product_quantity_projection.sql)

Check:

[37_check_supply_routine_stock_product_quantity_projection.sql](/home/hamza/datarun_analytics/scripts/supply/37_check_supply_routine_stock_product_quantity_projection.sql)

Database table:

```text
supply_work.supply_routine_stock_product_quantity_projection
```

## Result

Executed on 2026-07-03 against `datarun_meta`.

| movement | rows | submissions | assignments | target HFs | products |
| --- | ---: | ---: | ---: | ---: | ---: |
| receipt | 182 | 76 | 74 | 74 | 9 |
| stocktake | 36,255 | 5,530 | 1,272 | 1,272 | 9 |

Check result:

| check | result |
| --- | --- |
| projection rows | 36,437 |
| duplicate projection keys | 0 |
| missing authority projection joins | 0 |
| product quantity status | all `valid` |
| unresolved product quantity rows | 0 |
| stale `primaquine_other_or_7_5mg` keys | 0 |
| product decision gates | 0 |
| bridge base quantity vs old MVP convention quantity | matched |
| check failures | 0 |

## Boundary

This table is the candidate supply-domain projection for product-aware routine
receipt and stocktake detail rows.

New downstream work should use its product/base-unit columns instead of
treating `commodity_key`, `commodity_family`, or `quantity_convention_units`
from the observed fact as product authority.

The observed fact may still carry those fields temporarily as transition
parity evidence until the older MVP fields are removed or demoted in a later
cleanup.

## Next Work

The next product/projection decision is whether to build the AMDD campaign
quantity projection against the same product bridge, or pause here and design
the inventory/ledger handoff for routine stock first.

Do not calculate consumption from this projection until the inventory/ledger
contract defines snapshot selection, movement windows, returns, late reports,
and reconciliation behavior.

## Questions For Hamza

None blocking.
