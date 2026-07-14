# Task 21 Supply Product Unit Conventions

Date: 2026-07-03

Created object:

- None.

Script:

- [35_profile_supply_product_unit_conventions.sql](/home/hamza/datarun_analytics/activities/supply/scripts/35_profile_supply_product_unit_conventions.sql)

## Purpose

Profile whether routine supply and AMDD campaign movement category values can
share one small product/unit bridge.

This is a read-only profile. It does not create a product master, ledger,
balance, mart, durable bridge, or reference table.

## Domain Decision

Routine and campaign category values point to the same product concepts.

The bridge should be shared across routine supply and AMDD campaign movement.
The remaining risk is whether explicit UOM values appear later. Current
observed rows have no explicit UOM values, so the bridge uses reviewed source
category plus source quantity context.

## Profile Result

Observed detail rows profiled:

| source slice | template | detail rows | submissions | distinct categories | unmapped rows | explicit UOM rows |
| --- | --- | ---: | ---: | ---: | ---: | ---: |
| AMDD campaign team receipt | `wh_team_receipt_902` | 536 | 83 | 9 | 0 | 0 |
| AMDD campaign team return | `wh_team_returns_904` | 197 | 31 | 9 | 0 | 0 |
| routine receipt | `hf_receipt_902` | 182 | 76 | 9 | 0 | 0 |
| routine stocktake | `wh_stocktake_hf_901` | 36,498 | 5,566 | 9 | 0 | 0 |

Risk checks:

| check | rows |
| --- | ---: |
| rows without candidate convention | 0 |
| rows without category | 0 |
| rows without quantity | 0 |
| rows with explicit UOM | 0 |
| rows with duplicate source values | 0 |
| rows using pack-to-base multiplier | 294 |
| option values without resolved option UID | 845 |
| rows with open product/unit gate | 0 |

Shared product candidates:

| product key | source values | base unit | rows | raw quantity | candidate base quantity |
| --- | --- | --- | ---: | ---: | ---: |
| `mrdt` | `MRDT25`, `mrdt_cassette` | cassette | 5,819 | 1,497,557 | 2,095,685 |
| `drdt` | `DRDT10`, `drdt_cassette` | cassette | 1,164 | 44,850 | 69,627 |
| `artesunate_injection` | `ARTINJ`, `Artesunate_60_mg_ampoule` | ampoule | 859 | 26,463 | 26,463 |
| `act20` | `ACT20`, `act20_tape` | current convention unit | 5,673 | 143,078 | 143,078 |
| `act40` | `ACT40`, `act40_tape` | current convention unit | 5,773 | 94,257 | 94,257 |
| `act60` | `ACT60`, `act60_tape` | current convention unit | 5,790 | 121,161 | 121,161 |
| `act80` | `ACT80`, `act80_tape` | current convention unit | 5,930 | 285,068 | 285,068 |
| `primaquine_15mg` | `PMQ15MGTape10Tablets`, `Primaquin_15_mg_tablet` | current convention unit | 5,769 | 158,008 | 158,008 |
| `primaquine_7_5mg` | `PMQTape10Tablets`, `Primaquin_7.5_mg_tablet` | current convention unit | 636 | 5,802 | 5,802 |

## Boundary Decision

Keep this out of campaign custody authority and routine authority projections.

The correct next layer is a small supply product/unit bridge that can be
consumed by later quantity projections. It should not be buried inside
`supply_campaign_team_movement_authority_projection`, and it should not remain
as hard-coded CASE logic once we move into quantity/BI work.

## Remaining Work At This Layer

Status update: the product/unit bridge was created under `scripts/supply`
after this profile. PMQ 15 mg and PMQ 7.5 mg were then closed as distinct
valid product keys in the active bridge.

1. Replace hard-coded commodity CASE logic in routine/campaign quantity
   projections with that bridge.
2. Preserve raw category value, product key, submitted unit, base unit,
   multiplier, and rule status.
3. Do not add product warning gates unless new evidence changes the bridge
   convention.
4. After the bridge is validated, move product quantities into the product or
   projection layer, not the upstream/custody authority layer.

## Decision Gates

None open for this profile after PMQ closure.

## Questions for Hamza

None blocking for current product work.
