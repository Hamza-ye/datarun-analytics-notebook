# Product Layer Index

This folder owns product and unit strategy for downstream analytics.

It is separate from [../upstream/](/home/hamza/datarun_analytics/scripts/upstream)
on purpose. The upstream/reference layer defines source identity, scope,
bridges, and relationships. The product layer defines product identity,
submitted product/category bridges, unit conventions, base-unit multipliers,
and product-decision gates.

No product contract is accepted yet.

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

Fixes should happen at the lowest accepted layer that owns the problem. Higher
layers should inherit the correction through the bridge, projection, or source
surface, and the previously surfaced issue should disappear from normal outputs.
Issues should not block unrelated progress unless they affect the slice being
accepted.

## Current Entry Points

Start with:

- [PRODUCT_LAYER_TRIAGE_2026-07-03.md](/home/hamza/datarun_analytics/scripts/product/PRODUCT_LAYER_TRIAGE_2026-07-03.md)
- [FIRST_VERTICAL_SLICE_RDT_PRODUCT_TO_BI_2026-07-03.md](/home/hamza/datarun_analytics/scripts/product/FIRST_VERTICAL_SLICE_RDT_PRODUCT_TO_BI_2026-07-03.md)

## Working Rule

Treat old supply and ICCM product, stock, completeness, and mart work as
context only. Do not transfer old mappings, CASE expressions, dashboard labels,
or consumption formulas into this layer unless they pass through the current
boundary and decision-gate process.

The first likely contract is a supply product/unit contract, but it should be
created only after the triage is reviewed.
