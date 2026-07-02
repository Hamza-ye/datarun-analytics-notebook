# Decision Gate Register

Date started: 2026-07-03

Status: non-contract register.

This file records provisional decisions that should not block current MVP work
but must be triggered before a later durable surface is accepted.

Use this register when an item is:

- important enough that it should not live only in chat;
- not settled enough to patch a contract;
- likely to be triggered by later product, projection, BI, or domain work.

Do not use this file as a progress log. Keep each gate short, link to the
evidence note, and close or replace the gate when the decision is accepted.

## Gates

| gate key | status | scope | provisional default | trigger | close condition | evidence |
| --- | --- | --- | --- | --- | --- | --- |
| `supply_product_unit_pmq15_multiplier` | `provisional_open` | supply product/unit bridge | Treat `PMQ15MGTape10Tablets` and `Primaquin_15_mg_tablet` as the same `primaquine_15mg` product with multiplier `1` for candidate work only. | Before accepting the supply product/unit bridge, quantity projection, inventory calculation, or BI metric using PMQ normalized units. | Confirm with domain team whether multiplier `1` is correct, or replace with accepted multiplier. | [task21_supply_product_unit_conventions_2026-07-03.md](/home/hamza/datarun_analytics/scripts/supply/task21_supply_product_unit_conventions_2026-07-03.md) |
| `supply_product_unit_pmq_7_5_identity` | `provisional_open` | supply product/unit bridge | Keep `PMQTape10Tablets` and `Primaquin_7.5_mg_tablet` under candidate key `primaquine_7_5mg_candidate`; do not finalize name or split yet. | Before accepting the supply product/unit bridge, quantity projection, inventory calculation, or BI metric using PMQ normalized units. | Confirm whether this should be renamed, split, or accepted as one product/unit bridge row set. | [task21_supply_product_unit_conventions_2026-07-03.md](/home/hamza/datarun_analytics/scripts/supply/task21_supply_product_unit_conventions_2026-07-03.md) |

