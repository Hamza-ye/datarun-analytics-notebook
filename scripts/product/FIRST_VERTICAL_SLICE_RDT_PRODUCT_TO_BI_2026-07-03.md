# First Vertical Slice: RDT Product To BI

Date: 2026-07-03

Status: strategy note, not a product contract or implementation.

## Goal

Prove one narrow product path from platform source rows to a BI-ready output
without clumping product identity, observed work, reference scope, inventory
logic, and dashboard metrics.

The first slice is routine supply RDT quantities:

```text
MRDT25 / mrdt_cassette
DRDT10 / drdt_cassette
```

This is the right first slice because:

- the active routine observed fact currently hard-codes these product mappings
  and pack-to-base multipliers;
- RDT has a real unit mismatch: receipt values are pack-coded while stocktake
  values are cassette/test-unit coded;
- the product meaning and multipliers are already the least ambiguous part of
  the product profile;
- it proves the bridge/multiplier/projection mechanics before widening the
  surface to products with open decisions;
- the result is useful later for RDT tests versus RDT consumption, without
  building that downstream analysis now.

## End-To-End Shape

| step | layer | input | output | stop rule |
| --- | --- | --- | --- | --- |
| 1 | platform source | metadata + `events` + `tall_canonical` + submission state | source-faithful routine stock detail rows with raw category and raw quantity | Do not assign product meaning here. |
| 2 | reference layer | `ref_core.target_list`, `ref_core.relationship`, HF bridges | target/source/reference context for the observed rows | Do not define product, quantity, or consumption here. |
| 3 | product layer | raw source category values and reviewed product/unit rules | product/category bridge and base-unit multiplier | Do not create event rows, stock balances, or BI aggregates here. |
| 4 | projection layer | observed detail rows + reference context + product bridge | product-aware stock movement projection with raw and base-unit quantities | Do not infer consumption or select inventory snapshots here. |
| 5 | inventory/ledger layer | product-aware receipts and stocktakes | selected stocktake snapshots and receipt-between-snapshot inputs | Do not call the output final consumption until selection/reconciliation rules are accepted. |
| 6 | analytics layer | accepted inventory/ledger or projection outputs | aggregate monitoring tables or views | Do not redefine product/unit or target-list authority here. |
| 7 | BI layer | analytics outputs | metrics, filters, dashboards | BI uses named metrics and ratio-of-sums; it does not encode product bridges or ledger rules. |

Issue/audit surfaces are separate from the main path. This slice should expose
only the minimal status needed to know whether a product row joined and whether
the base-unit quantity is usable. It should not add broad audit columns for
every possible inconsistency. If a richer review queue is needed, that becomes
its own issue/audit contract later.

## What We Prove First

The first implementation should prove only this:

```text
raw RDT source category
-> reviewed product bridge
-> base-unit quantity
-> product-aware routine stock movement projection
-> small BI-readiness QA summary
```

The BI-readiness QA summary is not a dashboard. It is a final-layer test that
answers whether the slice can safely reach BI later:

- receipt pack rows converted to cassette base units;
- stocktake cassette rows kept as cassette base units;
- raw quantities preserved beside base-unit quantities;
- unmapped or low-confidence product rows minimally visible;
- no hidden product CASE logic remains in the projection path being tested.

## Intended Artifact Order

0. `00_profile_rdt_product_value_role_assumptions.sql`
   - Validates the RDT category/value-role and multiplier assumptions before
     contract wording.
1. `SUPPLY_PRODUCT_UNIT_CONTRACT.md`
   - Defines bridge grain, required fields, quality states, and accepted versus
     provisional product/unit rules.
2. `01_build_supply_product_unit_bridge.sql`
   - Builds the smallest candidate bridge for reviewed source category values.
   - First accepted rows should be RDT only unless the contract explicitly
     includes the other products.
3. `02_check_supply_product_unit_bridge.sql`
   - Checks one-row-per-source-category, multiplier validity, quality states,
     and observed source coverage.
4. Product-aware routine quantity projection
   - Joins raw observed stock detail to the bridge.
   - Replaces reliance on embedded `commodity_key` / `quantity_convention_units`
     CASE logic from the observed fact.
5. RDT BI-readiness QA view or check
   - Shows product/base-unit coverage and source row counts.
   - Stops before consumption, correlation, dashboard design, or stock pressure.

Exact database schema names are not fixed by this note. A candidate build may
use a work schema first. Durable promotion should happen only after checks pass
and the contract is accepted.

## What Not To Do In This Slice

Do not:

- build a full product master for all commodities;
- resolve PMQ gates or pull PMQ into this slice;
- build stock consumption;
- infer ledger balances;
- recreate retired period marts;
- build case-stock correlation;
- build completeness/readiness outputs;
- patch campaign custody or reference-layer rules;
- move ITN or ICCM stock/product assumptions into the bridge without a fresh
  profile through the current platform source contract.

## Cleanup Target

The active routine observed fact may keep raw source fields and source-quality
columns. The migration target is to stop treating these MVP fields as product
authority:

```text
commodity_key
commodity_family
quantity_convention_units
quantity_normalization_status
```

Those meanings should come from the product bridge or the product-aware
projection once the first product contract is accepted.

This does not mean product problems should be hidden. It means a product issue
is surfaced once, at the owning bridge/projection boundary, with enough status
to route or exclude it. After the lower layer is fixed, downstream products
inherit the corrected row instead of carrying permanent workaround columns.

## Parking Criteria For The Slice

This slice is parkable when:

- product contract states the RDT bridge and multiplier rules;
- build/check proves all observed routine RDT rows resolve as expected;
- product-aware projection preserves raw and base-unit quantities;
- old hard-coded RDT CASE logic is no longer the path used by new downstream
  work;
- unresolved or non-RDT products are visibly out of scope or gated;
- next layer has a clear handoff for inventory/ledger strategy.

## Questions For Hamza

None blocking before drafting the product/unit contract.
