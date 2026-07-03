# Task 21 Supply Product Unit Conventions

Date: 2026-07-03

Created object:

- None.

Script:

- [35_profile_supply_product_unit_conventions.sql](/home/hamza/datarun_analytics/scripts/supply/35_profile_supply_product_unit_conventions.sql)

## Purpose

Profile whether routine supply and AMDD campaign movement category values can
share one small product/unit bridge.

This is a read-only profile. It does not create a product master, ledger,
balance, mart, durable bridge, or reference table.

## Domain Decision

Routine and campaign category values point to the same product concepts.

The bridge should be shared across routine supply and AMDD campaign movement.
The remaining risk is unit convention, not product identity.

## Profile Result

Observed detail rows profiled:

| source slice | template | detail rows | submissions | distinct categories | unmapped rows | explicit UOM rows |
| --- | --- | ---: | ---: | ---: | ---: | ---: |
| AMDD campaign team receipt | `wh_team_receipt_902` | 536 | 83 | 9 | 0 | 0 |
| AMDD campaign team return | `wh_team_returns_904` | 197 | 31 | 9 | 0 | 0 |
| routine receipt | `hf_receipt_902` | 182 | 76 | 9 | 0 | 0 |
| routine stocktake | `wh_stocktake_hf_901` | 35,997 | 5,492 | 9 | 0 | 0 |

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
| rows with open product/unit gate | 6,320 |
| rows with PMQ15 multiplier gate `1` | 5,694 |
| rows with PMQ 7.5 rename/split gate | 626 |

Shared product candidates:

| product key | source values | base unit | rows | raw quantity | candidate base quantity |
| --- | --- | --- | ---: | ---: | ---: |
| `mrdt` | `MRDT25`, `mrdt_cassette` | cassette | 5,743 | 1,483,443 | 2,081,571 |
| `drdt` | `DRDT10`, `drdt_cassette` | cassette | 1,150 | 44,693 | 69,470 |
| `artesunate_injection` | `ARTINJ`, `Artesunate_60_mg_ampoule` | ampoule | 838 | 25,377 | 25,377 |
| `act20` | `ACT20`, `act20_tape` | current convention unit | 5,597 | 141,020 | 141,020 |
| `act40` | `ACT40`, `act40_tape` | current convention unit | 5,696 | 93,171 | 93,171 |
| `act60` | `ACT60`, `act60_tape` | current convention unit | 5,714 | 119,653 | 119,653 |
| `act80` | `ACT80`, `act80_tape` | current convention unit | 5,854 | 281,766 | 281,766 |
| `primaquine_15mg` | `PMQ15MGTape10Tablets`, `Primaquin_15_mg_tablet` | current convention unit, multiplier `1`, `valid_with_warning` | 5,694 | 156,681 | 156,681 |
| `primaquine_7_5mg_candidate` | `PMQTape10Tablets`, `Primaquin_7.5_mg_tablet` | current convention unit, rename/split `valid_with_warning` | 626 | 5,772 | 5,772 |

## Boundary Decision

Keep this out of campaign custody authority and routine authority projections.

The correct next layer is a small supply product/unit bridge that can be
consumed by later quantity projections. It should not be buried inside
`supply_campaign_team_movement_authority_projection`, and it should not remain
as hard-coded CASE logic once we move into quantity/BI work.

## Remaining Work At This Layer

Status update: the product/unit bridge was created under `scripts/product`
after this profile. PMQ remains `valid_with_warning`, but it no longer blocks
routine or campaign quantity projection work.

1. Replace hard-coded commodity CASE logic in routine/campaign quantity
   projections with that bridge.
2. Preserve raw category value, product key, submitted unit, base unit,
   multiplier, and rule status.
3. Keep PMQ rows `valid_with_warning` until the registered gates are closed.
4. After the bridge is validated, move product quantities into the product or
   projection layer, not the upstream/custody authority layer.

## Decision Gates

Tracked in
[DECISION_GATE_REGISTER.md](/home/hamza/datarun_analytics/scripts/upstream/DECISION_GATE_REGISTER.md):

- `supply_product_unit_pmq15_multiplier`: Hamza is about 80 percent sure
  `PMQ15MGTape10Tablets` and `Primaquin_15_mg_tablet` both use multiplier `1`.
  Use this as `valid_with_warning` in candidate projections until PMQ-sensitive
  outputs are ready to drop the warning gate.
- `supply_product_unit_pmq_7_5_identity`: Hamza vaguely recalls
  `PMQTape10Tablets` and `Primaquin_7.5_mg_tablet` were handled as a
  rename/split. Keep this gate open until confirmed.

## Questions for Hamza

None blocking for current MVP work. PMQ confirmation is registered as a later
decision gate.
