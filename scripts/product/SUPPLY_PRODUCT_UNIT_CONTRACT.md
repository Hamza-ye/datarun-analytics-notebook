# Supply Product Unit Contract

Status: MVP contract for profiled supply product categories.

This contract defines the product/unit boundary for supply source category
values observed in routine stock work and AMDD campaign team receipt/return.

It is not a product master, inventory ledger, consumption method, completeness
surface, campaign closeout rule, or BI metric contract.

## Boundary

The product layer owns:

- reviewed source category value to product identity;
- reviewed source category value to submitted unit;
- submitted unit to base unit multiplier;
- minimal product/unit status needed for safe downstream joins.

The product layer does not own:

- observed event extraction;
- activity, assignment, target-list, team, org-unit, or custody authority;
- stocktake selection, receipt cycle selection, balance reconciliation, or
  consumption calculation;
- completeness, readiness, correlation, dashboards, or aggregate marts.

## Source Inputs

Inputs must come from the current platform-source path:

```text
public.events
public.tall_canonical
public.data_submission
public.canonical_element
public.data_template
public.data_template_version
```

Observed evidence for this contract comes from:

```text
supply_work.supply_routine_stock_event_fact_canonical
scripts/supply/35_profile_supply_product_unit_conventions.sql
scripts/supply/task21_supply_product_unit_conventions_2026-07-03.md
```

The existing `commodity_key`, `commodity_family`, `quantity_convention_units`,
and `quantity_normalization_status` fields in the routine observed fact are
parity evidence from the MVP build. They are not durable product authority for
new downstream work.

## Bridge Grain

A product/unit bridge row is reviewed at this grain:

```text
source_system
source_category_value
source_quantity_context
```

`source_quantity_context` is required because the same category family may be
submitted through different source quantity fields. It is a source-field
context used to protect unit conversion, not a domain/business role. Current
contexts are:

| source quantity context | meaning |
| --- | --- |
| `movement_quantity` | quantity on receipt, return, issue, or similar movement rows where the category value carries the submitted unit. |
| `stocktake_balance` | stocktake `wh_quantity` balance field. |

A stocktake detail row may also carry source-reported `consumed_quantity`.
That field is source evidence only until an inventory/ledger contract decides
how to use it.

Do not add date-effective rules until a real source convention change requires
them.

## Rule Status

| status | meaning |
| --- | --- |
| `valid` | product identity and unit multiplier are usable for current downstream work. |
| `valid_with_warning` | row is usable for candidate projections, but the reason must stay visible. |

`rule_status_reason` carries the specific warning or confirmation:

| reason | meaning |
| --- | --- |
| `reviewed_category_unit_rule` | reviewed category/source quantity context rule. |
| `current_convention_unit` | current submitted/base convention is valid for projection. |
| `pmq_multiplier_pending_confirmation` | PMQ15 multiplier is not settled for PMQ-sensitive outputs. |
| `pmq_identity_pending_confirmation` | PMQ 7.5 identity/name split is not settled for PMQ-sensitive outputs. |

## Contract Rows

| source category value | source quantity context | product key | product family | submitted unit | base unit | multiplier | status | reason | gate |
| --- | --- | --- | --- | --- | --- | ---: | --- | --- | --- |
| `MRDT25` | `movement_quantity` | `mrdt` | `mRDT` | `pack_25_cassettes` | `cassette` | 25 | `valid` | `reviewed_category_unit_rule` |  |
| `mrdt_cassette` | `stocktake_balance` | `mrdt` | `mRDT` | `cassette` | `cassette` | 1 | `valid` | `reviewed_category_unit_rule` |  |
| `DRDT10` | `movement_quantity` | `drdt` | `dRDT` | `pack_10_cassettes` | `cassette` | 10 | `valid` | `reviewed_category_unit_rule` |  |
| `drdt_cassette` | `stocktake_balance` | `drdt` | `dRDT` | `cassette` | `cassette` | 1 | `valid` | `reviewed_category_unit_rule` |  |
| `ARTINJ` | `movement_quantity` | `artesunate_injection` | `artesunate_injection` | `ampoule` | `ampoule` | 1 | `valid` | `reviewed_category_unit_rule` |  |
| `Artesunate_60_mg_ampoule` | `stocktake_balance` | `artesunate_injection` | `artesunate_injection` | `ampoule` | `ampoule` | 1 | `valid` | `reviewed_category_unit_rule` |  |
| `ACT20` | `movement_quantity` | `act20` | `ACT` | `current_convention_unit` | `current_convention_unit` | 1 | `valid` | `current_convention_unit` |  |
| `act20_tape` | `stocktake_balance` | `act20` | `ACT` | `current_convention_unit` | `current_convention_unit` | 1 | `valid` | `current_convention_unit` |  |
| `ACT40` | `movement_quantity` | `act40` | `ACT` | `current_convention_unit` | `current_convention_unit` | 1 | `valid` | `current_convention_unit` |  |
| `act40_tape` | `stocktake_balance` | `act40` | `ACT` | `current_convention_unit` | `current_convention_unit` | 1 | `valid` | `current_convention_unit` |  |
| `ACT60` | `movement_quantity` | `act60` | `ACT` | `current_convention_unit` | `current_convention_unit` | 1 | `valid` | `current_convention_unit` |  |
| `act60_tape` | `stocktake_balance` | `act60` | `ACT` | `current_convention_unit` | `current_convention_unit` | 1 | `valid` | `current_convention_unit` |  |
| `ACT80` | `movement_quantity` | `act80` | `ACT` | `current_convention_unit` | `current_convention_unit` | 1 | `valid` | `current_convention_unit` |  |
| `act80_tape` | `stocktake_balance` | `act80` | `ACT` | `current_convention_unit` | `current_convention_unit` | 1 | `valid` | `current_convention_unit` |  |
| `PMQ15MGTape10Tablets` | `movement_quantity` | `primaquine_15mg` | `primaquine` | `current_convention_unit` | `current_convention_unit` | 1 | `valid_with_warning` | `pmq_multiplier_pending_confirmation` | `supply_product_unit_pmq15_multiplier` |
| `Primaquin_15_mg_tablet` | `stocktake_balance` | `primaquine_15mg` | `primaquine` | `current_convention_unit` | `current_convention_unit` | 1 | `valid_with_warning` | `pmq_multiplier_pending_confirmation` | `supply_product_unit_pmq15_multiplier` |
| `PMQTape10Tablets` | `movement_quantity` | `primaquine_7_5mg_candidate` | `primaquine` | `current_convention_unit` | `current_convention_unit` | 1 | `valid_with_warning` | `pmq_identity_pending_confirmation` | `supply_product_unit_pmq_7_5_identity` |
| `Primaquin_7.5_mg_tablet` | `stocktake_balance` | `primaquine_7_5mg_candidate` | `primaquine` | `current_convention_unit` | `current_convention_unit` | 1 | `valid_with_warning` | `pmq_identity_pending_confirmation` | `supply_product_unit_pmq_7_5_identity` |

## Unit Rule

For this contract, base-unit quantity is:

```text
source quantity * base_unit_multiplier
```

Routine receipt and AMDD receipt/return metadata may contain `wh_uom` fields,
but the profiled observed data had zero submitted UOM rows. Routine stocktake
metadata has no `wh_uom` field. Therefore this contract uses reviewed source
category plus source quantity context as the unit authority.

If explicit UOM values appear later, they must be profiled at this boundary
before they change the valid unit rule.

This bridge is meant to be correction-resilient. If a later product/unit detail
is refined, fix the bridge or product projection at this layer and let
downstream outputs inherit the corrected value. Do not duplicate defensive
product assumptions in inventory, analytics, or BI layers.

## Minimal Projection Status

Product-aware projections should expose only the status needed to route rows:

| status | meaning |
| --- | --- |
| `valid` | source category and source quantity context match a valid bridge row. |
| `valid_with_warning` | row joined a usable bridge row with warning reason and possibly a gate. |
| `unmapped_source_category` | source category is not in the bridge. |
| `unexpected_source_quantity_context` | source category exists in the bridge but appears in an unsupported source quantity context. |
| `unusable_quantity` | quantity is missing or cannot be parsed by the observed source layer. |

Do not add broad audit columns here. If row-level review workflow is needed,
that belongs to a separate issue/audit surface.

## Current Exclusions

The following are outside this contract:

- ITN product projection until observed submissions/events/tall are synced and
  profiled;
- ICCM product or stock-consumption projection;
- stock consumption, ledger balances, reconciliation, or closeout;
- case-stock correlation and BI metrics.

## Questions For Hamza

None blocking.
