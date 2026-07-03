# Task 04: Close PMQ Product Unit Gates

Date: 2026-07-03

Status: built and checked in `datarun_meta`.

## Purpose

Close the PMQ product/unit gates created during the widened supply bridge pass.

Hamza confirmed:

- `PMQ15MGTape10Tablets` and `Primaquin_15_mg_tablet` are `primaquine_15mg`;
- `PMQTape10Tablets` and `Primaquin_7.5_mg_tablet` are `primaquine_7_5mg`.

For the current MVP bridge, both use the same source/category convention unit
with multiplier `1`.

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
| bridge rows with `valid` status | 18 |
| bridge rows with decision gates | 0 |
| observed routine + AMDD category rows checked | 37,170 |
| observed rows joined to bridge | all |
| explicit UOM rows requiring re-profile | 0 |
| check failures | 0 |

Because the active routine observed fact still carries MVP product fields, the
PMQ 7.5 label was also aligned there from `primaquine_other_or_7_5mg` to
`primaquine_7_5mg`. The routine observed fact and routine movement authority
projection were rebuilt and checked after that change.

PMQ rows in the active bridge:

| source category | source quantity context | product key | status | gate |
| --- | --- | --- | --- | --- |
| `PMQ15MGTape10Tablets` | `movement_quantity` | `primaquine_15mg` | `valid` |  |
| `Primaquin_15_mg_tablet` | `stocktake_balance` | `primaquine_15mg` | `valid` |  |
| `PMQTape10Tablets` | `movement_quantity` | `primaquine_7_5mg` | `valid` |  |
| `Primaquin_7.5_mg_tablet` | `stocktake_balance` | `primaquine_7_5mg` | `valid` |  |

## Boundary

This closes only the current supply product/unit bridge gates for PMQ.

It does not define:

- product master attributes beyond this bridge;
- physical tablet-pack semantics outside the current MVP convention;
- stock consumption;
- ledger balances;
- campaign custody;
- BI metrics.

## Next Work

Use the bridge in a product-aware routine stock quantity projection so new
downstream work stops relying on embedded product CASE logic from the observed
fact.

## Questions For Hamza

None.
