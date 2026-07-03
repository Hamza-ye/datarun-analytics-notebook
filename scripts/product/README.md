# Product Layer Index

This folder owns product and unit strategy for downstream analytics.

It is separate from [../upstream/](/home/hamza/datarun_analytics/scripts/upstream)
on purpose. The upstream/reference layer defines source identity, scope,
bridges, and relationships. The product layer defines product identity,
submitted product/category bridges, unit conventions, base-unit multipliers,
and product-decision gates.

The current supply product/unit bridge covers all profiled routine and AMDD
supply product categories. PMQ 15 mg and PMQ 7.5 mg are split into distinct
valid product keys in this bridge. ITN, ICCM, consumption, completeness, and BI
remain outside this product contract until their own pass brings them through
the right boundary.

## Boundary

Product-layer work may define:

- product identity candidates.
- submitted category/value to product bridges.
- product families and reporting groups.
- submitted unit, base unit, and multiplier conventions.
- minimal product/unit quality status and decision gates.
- read-only stress tests over observed detail rows.

Product-layer work must not define:

- source authority for activity, assignment, target lists, teams, org units, or
  custody.
- observed event extraction rules already owned by the platform source
  contract.
- stock balances, consumption, reconciliation, campaign closeout, or inventory
  ledger rules.
- completeness, readiness, correlation, BI metrics, or dashboard marts.

## Issue And Audit Boundary

Issues are exceptions, not the main product surface.

Product and projection tables should expose only the minimal status needed for
safe joins and downstream filtering. They should not grow broad audit columns
for every possible data-quality concern. Heavy issue tracking, audit trails,
review queues, and remediation workflow belong to a separate issue/audit
surface when that work is deliberately started.

Fixes should happen at the lowest layer that owns the problem. Higher
layers should inherit the correction through the bridge, projection, or source
surface, and the previously surfaced issue should disappear from normal outputs.
Issues should not block unrelated progress unless they affect the slice being
used for a downstream decision.

## Current Entry Points

Files are listed in workflow order:

- [PRODUCT_LAYER_TRIAGE_2026-07-03.md](/home/hamza/datarun_analytics/scripts/product/PRODUCT_LAYER_TRIAGE_2026-07-03.md)
- [FIRST_VERTICAL_SLICE_SUPPLY_PRODUCT_TO_BI_2026-07-03.md](/home/hamza/datarun_analytics/scripts/product/FIRST_VERTICAL_SLICE_SUPPLY_PRODUCT_TO_BI_2026-07-03.md)
- [00_profile_rdt_product_source_quantity_context_assumptions.sql](/home/hamza/datarun_analytics/scripts/product/00_profile_rdt_product_source_quantity_context_assumptions.sql) - historical RDT proof for the first multiplier/context mechanics.
- [task01_rdt_product_source_quantity_context_profile_2026-07-03.md](/home/hamza/datarun_analytics/scripts/product/task01_rdt_product_source_quantity_context_profile_2026-07-03.md) - historical RDT proof note.
- [SUPPLY_PRODUCT_UNIT_CONTRACT.md](/home/hamza/datarun_analytics/scripts/product/SUPPLY_PRODUCT_UNIT_CONTRACT.md)
- [01_build_supply_product_unit_bridge.sql](/home/hamza/datarun_analytics/scripts/product/01_build_supply_product_unit_bridge.sql)
- [02_check_supply_product_unit_bridge.sql](/home/hamza/datarun_analytics/scripts/product/02_check_supply_product_unit_bridge.sql)
- [task02_supply_product_unit_bridge_2026-07-03.md](/home/hamza/datarun_analytics/scripts/product/task02_supply_product_unit_bridge_2026-07-03.md)
- [task03_widen_supply_product_unit_bridge_2026-07-03.md](/home/hamza/datarun_analytics/scripts/product/task03_widen_supply_product_unit_bridge_2026-07-03.md)
- [task04_close_pmq_product_unit_gates_2026-07-03.md](/home/hamza/datarun_analytics/scripts/product/task04_close_pmq_product_unit_gates_2026-07-03.md)
- [../supply/task22_routine_stock_product_quantity_projection_2026-07-03.md](/home/hamza/datarun_analytics/scripts/supply/task22_routine_stock_product_quantity_projection_2026-07-03.md) - first product-aware supply-domain projection using this bridge.
- [../supply/task23_campaign_team_movement_product_quantity_projection_2026-07-03.md](/home/hamza/datarun_analytics/scripts/supply/task23_campaign_team_movement_product_quantity_projection_2026-07-03.md) - AMDD campaign product-aware projection using this bridge.
- [../upstream/LAYER_SURFACE_RECONCILIATION_2026-07-03.md](/home/hamza/datarun_analytics/scripts/upstream/LAYER_SURFACE_RECONCILIATION_2026-07-03.md) - current cross-domain layer and naming reconciliation before inventory/ledger.

## Working Rule

Treat old supply and ICCM product, stock, completeness, and mart work as
context only. Do not transfer old mappings, CASE expressions, dashboard labels,
or consumption formulas into this layer unless they pass through the current
boundary and decision-gate process.

The routine stock and AMDD campaign product quantity projections have been
built under [../supply/](/home/hamza/datarun_analytics/scripts/supply). They
prove the bridge can feed supply-domain projections without defining
consumption.

Layer naming and future activity onboarding are governed by
[../upstream/REFERENCE_LIST_LAYERING_CONTRACT.md](/home/hamza/datarun_analytics/scripts/upstream/REFERENCE_LIST_LAYERING_CONTRACT.md)
and the current closure map in
[../upstream/LAYER_SURFACE_RECONCILIATION_2026-07-03.md](/home/hamza/datarun_analytics/scripts/upstream/LAYER_SURFACE_RECONCILIATION_2026-07-03.md).
Product work should not create one bridge per activity when the source category
and quantity context can be carried as bridge columns.

## Current Moving Order

This is the active order for the next work. Do not skip ahead by pulling old
mart, completeness, or embedded product logic into the current path.

Completed in `fbbbd66`:

- Removed product-meaning leakage from lower routine layers.
- `supply_routine_stock_movement_observed_detail` keeps raw submitted category and
  quantity evidence.
- `supply_routine_stock_movement_authority_projection` keeps authority context.
- Product keys, families, multipliers, and base-unit quantities come from the
  product bridge/projection path.

Completed in Wave 2a:

- Routine stock/team context for product quantity now comes through
  `supply_routine_stock_movement_authority_projection`, not the observed event
  fact.

Completed in the AMDD campaign product quantity slice:

- `supply_campaign_team_movement_product_quantity_projection` joins observed
  AMDD receipt/return detail rows to campaign authority context and the product
  bridge.
- Campaign authority still does not own product/base-unit meaning.
- This projection is checked and usable as current evidence, but its embedded
  observed extraction is transitional until the layer reconciliation wave is
  complete.

Next:

1. Reconcile layer boundaries and surface naming before inventory/ledger work.
   - Observed extraction should not own `ref_core` context, product bridge
     meaning, or ledger behavior.
   - Activity/template scope should usually be carried as data columns, not as
     new table names.
2. Define the inventory/ledger handoff strategy.
   - This is where stocktake selection, receipt windows, returns, late reports,
     multiple stocktakes, and completeness findings can be pulled in
     deliberately.
   - `supply_hf_reporting_completeness_month_mvp` has useful semantics, but it
     is not an input to product projection or lower-layer source extraction.
3. Create only a small BI handoff QA after the inventory/ledger boundary is
   accepted.
   - It should check coverage and usability, not encode dashboard metrics.
