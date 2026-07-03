# Supply Product Unit Contract

Status: MVP contract for the first product slice.

This contract defines the product/unit boundary for supply source category
values. The first accepted surface is intentionally narrow: routine RDT receipt
and stocktake quantities only.

It is not a product master, inventory ledger, consumption method, completeness
surface, or BI metric contract.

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

Accepted inputs must come from the current platform-source path:

```text
public.events
public.tall_canonical
public.data_submission
public.canonical_element
public.data_template
public.data_template_version
```

For this slice, the observed input is:

```text
supply_work.supply_routine_stock_event_fact_canonical
```

The existing `commodity_key`, `commodity_family`, `quantity_convention_units`,
and `quantity_normalization_status` fields in that observed fact are parity
evidence from the MVP build. They are not durable product authority for new
downstream work.

## Bridge Grain

A product/unit bridge row is reviewed at this grain:

```text
source_system
source_category_value
accepted_value_role
```

`accepted_value_role` is required because the same product family may appear in
different operational value roles. Product/unit rules should not silently treat
a receipt pack category as a stocktake balance category, or the reverse.

For stocktake rows, `stocktake_balance` means the stocktake `wh_quantity`
balance field. A stocktake detail row may also carry source-reported
`consumed_quantity`, but that field is source evidence only until an
inventory/ledger contract decides how to use it.

The bridge may carry implementation fields such as:

```text
product_key
product_family
submitted_unit_key
base_unit_key
base_unit_multiplier
rule_status
decision_gate_id
```

Do not add date-effective rules until a real source convention change requires
them.

## Accepted RDT Rules

| source category value | accepted value role | product key | product family | submitted unit | base unit | multiplier | status |
| --- | --- | --- | --- | --- | --- | ---: | --- |
| `MRDT25` | `receipt_quantity` | `mrdt` | `mRDT` | `pack_25_cassettes` | `cassette` | 25 | accepted |
| `mrdt_cassette` | `stocktake_balance` | `mrdt` | `mRDT` | `cassette` | `cassette` | 1 | accepted |
| `DRDT10` | `receipt_quantity` | `drdt` | `dRDT` | `pack_10_cassettes` | `cassette` | 10 | accepted |
| `drdt_cassette` | `stocktake_balance` | `drdt` | `dRDT` | `cassette` | `cassette` | 1 | accepted |

These rules are accepted because
[task01_rdt_product_value_role_profile_2026-07-03.md](/home/hamza/datarun_analytics/scripts/product/task01_rdt_product_value_role_profile_2026-07-03.md)
found no category/value-role exceptions, no product-key mismatches, no
base-quantity mismatches, and no non-OK quantity/category rows across 6,718
routine RDT detail rows.

## Unit Rule

For the accepted RDT slice, base-unit quantity is:

```text
source quantity * base_unit_multiplier
```

The base unit is `cassette`.

Routine receipt metadata has a `wh_uom` field but the current observed data has
zero submitted UOM values. Routine stocktake metadata has no `wh_uom` field.
Therefore this contract uses reviewed source category plus accepted value role
as the unit authority for this slice.

If explicit UOM values appear later, they must be profiled at this boundary
before they change the accepted unit rule.

## Minimal Status

Product-aware projections should expose only the status needed to route rows:

| status | meaning |
| --- | --- |
| `accepted` | source category and value role match an accepted bridge row. |
| `unmapped_source_category` | source category is not in the bridge. |
| `unexpected_value_role` | source category exists in the bridge but appears in a non-accepted value role. |
| `unusable_quantity` | quantity is missing or cannot be parsed by the observed source layer. |
| `provisional_rule` | bridge row is deliberately allowed for a stress test but is not accepted. |

Do not add broad audit columns here. If row-level review workflow is needed,
that belongs to a separate issue/audit surface.

## Current Exclusions

The following are outside this contract:

- ACT, primaquine, artesunate, and other non-RDT source values;
- PMQ rename/split and multiplier gates;
- AMDD/campaign product projection reuse;
- ITN product projection;
- ICCM product or stock-consumption projection;
- stock consumption, ledger balances, reconciliation, or closeout;
- case-stock correlation and BI metrics.

Excluded rows may be profiled next, but they are not accepted product/unit
rules until this contract is deliberately extended.

## Questions For Hamza

None blocking.
