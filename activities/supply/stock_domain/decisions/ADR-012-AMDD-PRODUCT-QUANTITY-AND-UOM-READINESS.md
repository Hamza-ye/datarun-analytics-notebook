# ADR-012: Accept AMDD Product, Quantity, And UOM Readiness

Date: 2026-07-14

Status: accepted by the program owner after AMDD-005 independent,
version-aware local-mirror profiling and direct unit confirmation. This ADR
accepts a bounded source-labelled unit rule and explicit exception states; it
authorizes no physical implementation.

## Context

AMDD-005 preserved 17,714 product/quantity repeat details from 2,892 active
submissions. All details have a product and numeric quantity, 5,584 quantities
are recorded zero, and none are negative.

Exact template-version inspection corrected one important evidence boundary:
the canonical field inventory retains historical UOM fields, but current
`wh_stocktake_901` versions 11 and 12 do not declare a UOM. The 101 old UOM
values retained in 20 early version-12 stocktakes are therefore stale-shape
source evidence, not current-form unit authority.

The program owner confirmed that unit meaning follows the explicit source code
and user-facing label, without a target-HF/store override. The later inventory
answer established primaquine only for the routine receipt/stocktake context;
AMDD primaquine remains a separate unresolved unit question.

## Decision

1. Accept the exact repeat-detail grain, raw product/category, raw numeric
   quantity, recorded zero, exact stamped template-version shape, recorded UOM
   when present, and complete source trace as the AMDD-005 evidence handoff.
2. Accept the nine product identities that converge with routine evidence.
   Accept artesunate suppository as a separate product from artesunate
   injection; its observed incompatible invoice pair remains review-only.
3. When a submitted version declares and records a UOM, treat the internally
   compatible product + UOM pair as unit-bearing. Otherwise use the accepted
   explicit source category/label:
   - `MRDT` and `DRDT`: individual cassette/test, multiplier 1;
   - `MRDT25`: pack of 25 mRDT cassettes/tests, base multiplier 25;
   - `DRDT10`: pack of 10 dRDT cassettes/tests, base multiplier 10;
   - ACT20/40/60/80: matching strip/full course, multiplier 1;
   - `ARTINJ`: injection ampoule, multiplier 1; and
   - `ARTSUPP`: suppository, multiplier 1.
4. Apply that rule across accepted AMDD holder contexts. Do not reinterpret a
   product code by holder role or infer a unit from quantity distribution.
5. Preserve stale-version fields, product values outside the currently
   reconstructable version option set, and incompatible product/UOM pairs as
   explicit review states. They remain source evidence but do not silently
   establish stock effect.
6. Keep primaquine identities/raw quantities unit-unresolved. Keep the single
   `DRDT25` return alias unresolved rather than mapping it to `DRDT10`.
7. Treat the current bridge as investigative. Its AMDD stocktake mappings for
   1,068 `MRDT25` details and 543 `DRDT10` details conflict with this accepted
   rule and require a later authorized, reconciled correction.

## Consequences

- AMDD-005 closes.
- The direct-HF alias gate narrows from 43 rows to the 19 PMQ rows and one
  `DRDT25` row. The 23 generic RDT receipt rows have accepted ×1 unit meaning
  but retain source-option warnings.
- The 101 stale-shape stocktake UOM values, 20 stale-shape invoice UOM values,
  and three incompatible invoice pairs remain visible and non-authoritative.
- No SQL object, product bridge, source row, AMDD accountability calculation,
  or consumer surface is changed by this decision.
- AMDD-006 becomes the next bounded read-only pass: observation grain,
  competing submissions, stocktake selection, and correction treatment.

## Evidence

- [AMDD-005 assessment](../provenance/amdd005_product_quantity_uom_readiness_assessment_2026-07-13.md)
- [AMDD-005 version-aware profile](../discovery/sql/18_profile_amdd_005_product_quantity_uom_readiness.sql)
- [Routine product/UOM decision](ADR-003-ROUTINE-PRODUCT-UNITS-AND-APPLICABILITY-BOUNDARY.md)
- Program-owner unit confirmation received 2026-07-14
