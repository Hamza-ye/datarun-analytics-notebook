# Decision Gate Register

Date started: 2026-07-03

Status: non-contract register.

This file records open gated decisions that should not block current MVP work
but should be triggered before a later durable surface is settled.

Use this register when an item is:

- important enough that it should not live only in chat;
- not settled enough to patch a contract;
- likely to be triggered by later product, projection, BI, or domain work.

Do not use this file as a progress log. Keep each gate short, link to the
evidence note, and close or replace the gate when the decision is settled.

## Gates

| gate key | status | scope | gated default | trigger | close condition | evidence |
| --- | --- | --- | --- | --- | --- | --- |
| `supply_product_unit_pmq15_multiplier` | `provisional_open` | supply product/unit bridge | Treat `PMQ15MGTape10Tablets` and `Primaquin_15_mg_tablet` as the same `primaquine_15mg` product with multiplier `1` for candidate projections only. | Before using PMQ15 rows without the warning gate in inventory calculation, analytics, BI metric, or any PMQ-sensitive management output. | Confirm with domain team whether multiplier `1` is correct, or replace with a reviewed multiplier. | [task21_supply_product_unit_conventions_2026-07-03.md](/home/hamza/datarun_analytics/scripts/supply/task21_supply_product_unit_conventions_2026-07-03.md) |
| `supply_product_unit_pmq_7_5_identity` | `provisional_open` | supply product/unit bridge | Keep `PMQTape10Tablets` and `Primaquin_7.5_mg_tablet` under candidate key `primaquine_7_5mg_candidate`; do not settle name or split yet. | Before using PMQ 7.5 rows without the warning gate in inventory calculation, analytics, BI metric, or any PMQ-sensitive management output. | Confirm whether this should be renamed, split, or settled as one product/unit bridge row set. | [task21_supply_product_unit_conventions_2026-07-03.md](/home/hamza/datarun_analytics/scripts/supply/task21_supply_product_unit_conventions_2026-07-03.md) |
| `case_stock_overlap_reference_slice_boundary` | `provisional_open` | HF/CHV case-stock overlap identity and scope readiness | Treat case-stock overlap as a future reference slice for shared identities, source-system bridges, and in-scope membership only. Do not calculate consumption, reconciliation, period alignment, correlation, or BI metrics in `ref_core`. | Before starting management-facing case-stock correlation, RDT-consumption comparison, anti-malarial-consumption comparison, or external case-source integration work. | Profile and settle the minimal HF/CHV identity, bridge, and source-scope readiness contract, or deliberately move the work to a downstream contract with reviewed inputs. | [MVP_REFERENCE_PATTERN_COMPARISON.md](/home/hamza/datarun_analytics/scripts/upstream/MVP_REFERENCE_PATTERN_COMPARISON.md) |
