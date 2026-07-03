# First Vertical Slice: Supply Product To BI

Date: 2026-07-03

Status: strategy note, not a downstream contract or BI implementation.

## Goal

Prove a product path from platform source rows to a BI-ready output without
clumping product identity, observed work, reference scope, inventory logic, and
dashboard metrics.

RDT was used first to prove the bridge/multiplier mechanism. The active product
slice now covers all profiled routine and AMDD supply categories. PMQ rows stay
`valid_with_warning` instead of blocking the whole surface.

## End-To-End Shape

| step | layer | input | output | stop rule |
| --- | --- | --- | --- | --- |
| 1 | platform source | metadata + `events` + `tall_canonical` + submission state | source-faithful stock detail rows with raw category and raw quantity | Do not assign product meaning here. |
| 2 | reference layer | `ref_core.target_list`, `ref_core.relationship`, HF bridges, campaign authority candidates | target/source/reference context for observed rows | Do not define product, quantity, or consumption here. |
| 3 | product layer | raw source category values and reviewed product/unit rules | product/category bridge and base-unit multiplier | Do not create event rows, stock balances, or BI aggregates here. |
| 4 | projection layer | observed detail rows + reference context + product bridge | product-aware stock movement projection with raw and base-unit quantities | Do not infer consumption or select inventory snapshots here. |
| 5 | inventory/ledger layer | product-aware receipts, returns, and stocktakes | selected stocktake snapshots and movement-between-snapshot inputs | Do not call the output settled consumption until selection/reconciliation rules are settled. |
| 6 | analytics layer | approved inventory/ledger or projection outputs | aggregate monitoring tables or views | Do not redefine product/unit or target-list authority here. |
| 7 | BI layer | analytics outputs | metrics, filters, dashboards | BI uses named metrics and ratio-of-sums; it does not encode product bridges or ledger rules. |

Issue/audit surfaces are separate from the main path. This slice should expose
only the minimal status needed to know whether a product row joined and whether
the base-unit quantity is usable. It should not add broad audit columns for
every possible inconsistency.

## What This Slice Proves

```text
raw supply source category
-> reviewed product bridge
-> base-unit quantity
-> product-aware stock movement projection
-> small BI-readiness QA summary
```

The BI-readiness QA summary is not a dashboard. It only answers whether the
slice can safely reach BI later:

- pack-coded receipt/movement rows convert to base units where needed;
- stocktake balance rows keep their valid base convention;
- raw quantities stay beside base-unit quantities;
- `valid_with_warning` PMQ rows remain visible with their decision gates;
- no hidden product CASE logic remains in the projection path being tested.

## Artifact Order

1. `00_profile_rdt_product_source_quantity_context_assumptions.sql`
   - Proved the first RDT category/source quantity context and multiplier assumptions.
2. `SUPPLY_PRODUCT_UNIT_CONTRACT.md`
   - Defines bridge grain, required fields, quality states, valid rows, and
     `valid_with_warning` PMQ rows for all profiled supply categories.
3. `01_build_supply_product_unit_bridge.sql`
   - Builds the profiled supply product/unit bridge.
4. `02_check_supply_product_unit_bridge.sql`
   - Checks one-row-per-source-category/source quantity context, multiplier validity,
     quality states, observed source coverage, and explicit-UOM drift.
5. Product-aware routine quantity projection
   - Joins raw observed routine stock detail to the bridge.
   - Replaces reliance on embedded `commodity_key` / `quantity_convention_units`
     CASE logic from the observed fact.
6. Product-aware AMDD quantity projection
   - Joins observed AMDD movement detail to the same bridge after the routine
     projection shape is proven.
7. BI-readiness QA view or check
   - Shows product/base-unit coverage and source row counts.
   - Stops before consumption, correlation, dashboard design, or stock pressure.

Exact database schema names are not fixed by this note. A candidate build may
use a work schema first. Durable promotion should happen only after checks pass
and the contract is settled.

## What Not To Do In This Slice

Do not:

- build a full product master;
- close PMQ gates by assumption;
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
projection.

This does not mean product problems should be hidden. A product issue is
surfaced once, at the owning bridge/projection boundary, with enough status to
route or exclude it. After the lower layer is fixed, downstream products inherit
the corrected row instead of carrying permanent workaround columns.

## Parking Criteria For The Slice

This slice is parkable when:

- product contract states all profiled supply category/unit rules;
- bridge/check proves current routine and AMDD observed rows resolve;
- product-aware routine projection preserves raw and base-unit quantities;
- PMQ rows are included but remain visibly `valid_with_warning`;
- old hard-coded product CASE logic is no longer the path used by new
  downstream work;
- next layer has a clear handoff for inventory/ledger strategy.

## Questions For Hamza

None blocking.
