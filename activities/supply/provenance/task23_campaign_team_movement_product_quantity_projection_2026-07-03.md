# Task 23: Campaign Team Movement Product Quantity Projection

Date: 2026-07-03

Status: built and checked in `datarun_meta`.

## Purpose

Create the AMDD campaign product-aware quantity projection after the routine
product quantity path proved the bridge pattern.

This projection keeps the grain at one observed AMDD receipt/return detail row
and adds only:

- campaign authority context from
  `supply_work.supply_campaign_team_movement_authority_projection`;
- reviewed product/unit meaning from `supply_work.supply_product_unit_bridge`;
- raw source quantity beside base-unit quantity;
- minimal product quantity status.

It is not an inventory ledger, stock balance, consumption method, campaign
closeout, custody policy, completeness surface, BI mart, or `ref_core`
promotion.

## Build And Check

Build:

[40_build_supply_campaign_team_movement_product_quantity_projection.sql](/home/hamza/datarun_analytics/activities/supply/scripts/40_build_supply_campaign_team_movement_product_quantity_projection.sql)

Check:

[41_check_supply_campaign_team_movement_product_quantity_projection.sql](/home/hamza/datarun_analytics/activities/supply/scripts/41_check_supply_campaign_team_movement_product_quantity_projection.sql)

Database table:

```text
supply_work.supply_campaign_team_movement_product_quantity_projection
```

## Result

Executed on 2026-07-03 against `datarun_meta`.

| movement | rows | submissions | assignments | selected teams | store org units | products |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| campaign team receipt | 536 | 83 | 21 | 65 | 21 | 9 |
| campaign team return | 197 | 31 | 13 | 21 | 13 | 9 |

Quantity totals:

| movement | source quantity | base-unit quantity |
| --- | ---: | ---: |
| campaign team receipt | 167,715 | 750,456 |
| campaign team return | 4,726 | 17,182 |

Check result:

| check | result |
| --- | --- |
| projection rows | 733 |
| duplicate projection keys | 0 |
| missing authority projection joins | 0 |
| product quantity status | all `valid` |
| unresolved product quantity rows | 0 |
| ambiguous source category/quantity values | 0 |
| explicit UOM rows | 0 |
| product decision gates | 0 |
| check failures | 0 |

## Boundary

This table is the candidate supply-domain projection for product-aware AMDD
campaign receipt/return detail rows.

It consumes campaign authority and product bridge context. It does not add
product meaning to the campaign authority projection, and it does not promote
campaign relationships into `ref_core`.

Current reconciliation note: this build also extracts observed AMDD
category/quantity detail rows directly from platform source tables. That is
checked transition evidence, not the durable reason to create one observed
extraction path per activity.

## Next Work

The next boundary is layer surface reconciliation for accepted routine and AMDD
product quantity rows. That wave must settle observed extraction, authority
projection, product quantity, and naming conventions before inventory/ledger
work decides movement signs, inventory state, reconciliation rules, and whether
HF reporting completeness findings are needed as downstream monitoring inputs.
