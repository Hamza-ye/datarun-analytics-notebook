# Supply Product Unit Contract

Status: current supply product/unit bridge contract for profiled supply product
categories. This is not a product master.

This contract defines the product/unit boundary for supply source category
values observed in routine stock work, AMDD campaign team receipt/return, and
provisional AMDD stocktake rows.

This contract defines only:

- reviewed source category value to product identity;
- reviewed source category value to submitted unit;
- submitted unit to base unit multiplier;
- minimal product/unit status needed for safe downstream joins.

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
supply_work.supply_routine_stock_movement_observed_detail
activities/supply/scripts/35_profile_supply_product_unit_conventions.sql
activities/supply/provenance/task21_supply_product_unit_conventions_2026-07-03.md
activities/supply/scripts/52_profile_supply_amdd_observed_reference_consumption.sql
upstream/AMDD_CAMPAIGN_SOURCE_AUTHORITY_WORKSHEET.md
```

The old `commodity_key`, `commodity_family`, `quantity_convention_units`, and
`quantity_normalization_status` fields from the routine observed detail were
transition parity evidence from the proof build. They are now retired from the
active observed-work and authority projections. Product identity and base-unit
quantity come from this bridge and product-aware projection outputs.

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
| `provisional_smallest_uom_stocktake` | Retired for the current AMDD boundary path. Use only if a future accepted source context truly has unsettled stocktake unit meaning. |

## Contract Rows

| source category value | source quantity context | product key | product family | submitted unit | base unit | multiplier | status | reason | gate |
| --- | --- | --- | --- | --- | --- | ---: | --- | --- | --- |
| `MRDT25` | `movement_quantity` | `mrdt` | `mRDT` | `pack_25_cassettes` | `cassette` | 25 | `valid` | `reviewed_category_unit_rule` |  |
| `mrdt_cassette` | `stocktake_balance` | `mrdt` | `mRDT` | `cassette` | `cassette` | 1 | `valid` | `reviewed_category_unit_rule` |  |
| `MRDT25` | `stocktake_balance` | `mrdt` | `mRDT` | `cassette` | `cassette` | 1 | `valid` | `reviewed_category_unit_rule` |  |
| `MRDT` | `stocktake_balance` | `mrdt` | `mRDT` | `cassette` | `cassette` | 1 | `valid` | `reviewed_category_unit_rule` |  |
| `DRDT10` | `movement_quantity` | `drdt` | `dRDT` | `pack_10_cassettes` | `cassette` | 10 | `valid` | `reviewed_category_unit_rule` |  |
| `drdt_cassette` | `stocktake_balance` | `drdt` | `dRDT` | `cassette` | `cassette` | 1 | `valid` | `reviewed_category_unit_rule` |  |
| `DRDT10` | `stocktake_balance` | `drdt` | `dRDT` | `cassette` | `cassette` | 1 | `valid` | `reviewed_category_unit_rule` |  |
| `DRDT` | `stocktake_balance` | `drdt` | `dRDT` | `cassette` | `cassette` | 1 | `valid` | `reviewed_category_unit_rule` |  |
| `ARTINJ` | `movement_quantity` | `artesunate_injection` | `artesunate_injection` | `ampoule` | `ampoule` | 1 | `valid` | `reviewed_category_unit_rule` |  |
| `Artesunate_60_mg_ampoule` | `stocktake_balance` | `artesunate_injection` | `artesunate_injection` | `ampoule` | `ampoule` | 1 | `valid` | `reviewed_category_unit_rule` |  |
| `ARTINJ` | `stocktake_balance` | `artesunate_injection` | `artesunate_injection` | `ampoule` | `ampoule` | 1 | `valid` | `reviewed_category_unit_rule` |  |
| `ACT20` | `movement_quantity` | `act20` | `ACT` | `current_convention_unit` | `current_convention_unit` | 1 | `valid` | `current_convention_unit` |  |
| `act20_tape` | `stocktake_balance` | `act20` | `ACT` | `current_convention_unit` | `current_convention_unit` | 1 | `valid` | `current_convention_unit` |  |
| `ACT20` | `stocktake_balance` | `act20` | `ACT` | `current_convention_unit` | `current_convention_unit` | 1 | `valid` | `current_convention_unit` |  |
| `ACT40` | `movement_quantity` | `act40` | `ACT` | `current_convention_unit` | `current_convention_unit` | 1 | `valid` | `current_convention_unit` |  |
| `act40_tape` | `stocktake_balance` | `act40` | `ACT` | `current_convention_unit` | `current_convention_unit` | 1 | `valid` | `current_convention_unit` |  |
| `ACT40` | `stocktake_balance` | `act40` | `ACT` | `current_convention_unit` | `current_convention_unit` | 1 | `valid` | `current_convention_unit` |  |
| `ACT60` | `movement_quantity` | `act60` | `ACT` | `current_convention_unit` | `current_convention_unit` | 1 | `valid` | `current_convention_unit` |  |
| `act60_tape` | `stocktake_balance` | `act60` | `ACT` | `current_convention_unit` | `current_convention_unit` | 1 | `valid` | `current_convention_unit` |  |
| `ACT60` | `stocktake_balance` | `act60` | `ACT` | `current_convention_unit` | `current_convention_unit` | 1 | `valid` | `current_convention_unit` |  |
| `ACT80` | `movement_quantity` | `act80` | `ACT` | `current_convention_unit` | `current_convention_unit` | 1 | `valid` | `current_convention_unit` |  |
| `act80_tape` | `stocktake_balance` | `act80` | `ACT` | `current_convention_unit` | `current_convention_unit` | 1 | `valid` | `current_convention_unit` |  |
| `ACT80` | `stocktake_balance` | `act80` | `ACT` | `current_convention_unit` | `current_convention_unit` | 1 | `valid` | `current_convention_unit` |  |
| `PMQ15MGTape10Tablets` | `movement_quantity` | `primaquine_15mg` | `primaquine` | `current_convention_unit` | `current_convention_unit` | 1 | `valid` | `current_convention_unit` |  |
| `Primaquin_15_mg_tablet` | `stocktake_balance` | `primaquine_15mg` | `primaquine` | `current_convention_unit` | `current_convention_unit` | 1 | `valid` | `current_convention_unit` |  |
| `PMQ15MGTape10Tablets` | `stocktake_balance` | `primaquine_15mg` | `primaquine` | `current_convention_unit` | `current_convention_unit` | 1 | `valid` | `current_convention_unit` |  |
| `PMQTape10Tablets` | `movement_quantity` | `primaquine_7_5mg` | `primaquine` | `current_convention_unit` | `current_convention_unit` | 1 | `valid` | `current_convention_unit` |  |
| `Primaquin_7.5_mg_tablet` | `stocktake_balance` | `primaquine_7_5mg` | `primaquine` | `current_convention_unit` | `current_convention_unit` | 1 | `valid` | `current_convention_unit` |  |
| `PMQTape10Tablets` | `stocktake_balance` | `primaquine_7_5mg` | `primaquine` | `current_convention_unit` | `current_convention_unit` | 1 | `valid` | `current_convention_unit` |  |
| `PMQ` | `stocktake_balance` | `primaquine_7_5mg` | `primaquine` | `current_convention_unit` | `current_convention_unit` | 1 | `valid` | `current_convention_unit` |  |

## Unit Rule

For this contract, base-unit quantity is:

```text
source quantity * base_unit_multiplier
```

Routine receipt and AMDD receipt/return metadata may contain `wh_uom` fields,
but the profiled observed data had zero submitted UOM rows. Routine stocktake
metadata has no `wh_uom` field. Therefore this contract uses reviewed source
category plus source quantity context as the unit authority.

AMDD `wh_stocktake_901` uses movement-style category values in the stocktake
balance field. For the current AMDD boundary path, the reviewed stocktake
labels and current convention support multiplier `1` for `MRDT`, `MRDT25`,
`DRDT`, `DRDT10`, explicit PMQ tape categories, and generic `PMQ` stocktake
balance rows. This means RDT stocktake quantities are interpreted as cassettes,
and PMQ/ACT-family stocktake quantities use the current convention unit.

Receipt/movement rows still keep their reviewed movement unit rules:
`MRDT25` movement quantity is a 25-cassette pack, and `DRDT10` movement
quantity is a 10-cassette pack. Do not apply those receipt pack multipliers to
stocktake balances.

If a future store-point stocktake source is evidenced to record kit/pack
counts, model that as a new accepted holder-role/source quantity context or a
new reviewed bridge rule. Do not keep the current HF-boundary stocktake bridge
ambiguous without evidence of an actual data error.

If explicit UOM values appear later, they must be profiled at this boundary
before they change the valid unit rule.

Do not clear or block AMDD stocktake unit rows by `template_version_no` alone.
The current AMDD profile after this cleanup shows the remaining warning-gated
rows are mostly `template_version_no = 12`, with only three rows on version 11.
Template version is review context unless a later source contract declares
version-specific unit meaning.

This bridge is meant to be correction-resilient. If a later product/unit detail
is refined for the current supply bridge, fix the bridge or the consuming
supply product quantity projection and let downstream outputs inherit the
corrected value. Do not duplicate defensive product assumptions in inventory,
analytics, or BI layers.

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

- direct-HF AMDD movement aliases `MRDT`, `DRDT`, `PMQ`, and `DRDT25` under
  `movement_quantity` until a lane-safe alias/unit rule is accepted;
- ITN product projection until observed submissions/events/tall are synced and
  profiled;
- ICCM product or stock-consumption projection;
- stock consumption, ledger balances, reconciliation, or closeout;
- case-stock correlation and BI metrics.

## Questions For Hamza

None blocking for the current bridge rows. The current AMDD stocktake unit gate
is closed for active HF-boundary analytics. The direct-HF AMDD movement alias
decision remains outside this contract until `amdd_hf_movement_alias_unit_confirmation`
is closed or deliberately carried.
