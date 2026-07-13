# ADR-003: Accept Routine Product Units With Primaquine Exclusion

Date: 2026-07-13

Status: accepted from source metadata, RTN-003 profiling, and inventory-staff
confirmation. Primaquine product identity is accepted, but unit-dependent
effects remain explicitly excluded pending confirmation.

## Context

RTN-003 found that all fresh routine receipt and stocktake categories map to
nine stable product identities. RDT and artesunate have named physical units,
but ACT and primaquine currently use `current_convention_unit` in the bridge.

Inventory staff confirmed:

- routine receipt `ACT20`, `ACT40`, `ACT60`, and `ACT80` quantity `1` means one
  strip/blister/full treatment course, matching stocktake `بالشريط`; and
- routine receipt `ARTINJ` quantity `1` means one 60 mg ampoule/vial.

The primaquine question is still unanswered. Receipt labels describe a strip
of 10 tablets, while stocktake labels describe an individual tablet. Source
data cannot establish whether receipt users enter strip counts or tablet
counts.

## Decision

Accept these bounded routine product/unit meanings:

| product | receipt submitted unit | stocktake submitted unit | comparison base unit | multiplier |
| --- | --- | --- | --- | --- |
| mRDT | pack of 25 tests | cassette/test | cassette/test | receipt ×25; stocktake ×1 |
| dRDT | pack of 10 tests | cassette/test | cassette/test | receipt ×10; stocktake ×1 |
| artesunate 60 mg injection | ampoule/vial | ampoule/vial | ampoule/vial | ×1 in both contexts |
| ACT20 | strip/blister/full treatment course | same strip/blister/course | strip/blister/course | ×1 in both contexts |
| ACT40 | strip/blister/full treatment course | same strip/blister/course | strip/blister/course | ×1 in both contexts |
| ACT60 | strip/blister/full treatment course | same strip/blister/course | strip/blister/course | ×1 in both contexts |
| ACT80 | strip/blister/full treatment course | same strip/blister/course | strip/blister/course | ×1 in both contexts |

Accept `primaquine_15mg` and `primaquine_7_5mg` as distinct product identities,
but do not accept a common physical unit or multiplier across receipt and
stocktake yet.

While primaquine is unresolved:

- preserve raw receipt and stocktake quantities and source labels;
- retain product identity for trace, grouping, and review;
- do not calculate a cross-context base-unit receipt quantity;
- do not use primaquine in receipt-plus-stocktake position, apparent
  consumption, discrepancy, or reconciliation arithmetic; and
- do not guess multiplier `10` solely from the receipt label.

## Why Exclusion Is Safer Than A Provisional Multiplier

Choosing `10` now is plausible but not proven. If users actually enter tablet
counts in the receipt field despite the strip label, multiplying by 10 would
create a tenfold false receipt. Retaining multiplier `1` is equally unsafe if
users enter strips, because it would understate receipt by tenfold when compared
with tablet stocktake.

The exclusion is narrow: it affects unit-dependent primaquine calculations,
not product identity, raw evidence, RDT, artesunate, or ACT.

## Current-Implementation Consequence

The current bridge still marks ACT and primaquine placeholder-unit rows
`valid`, and current downstream routine calculations may consume them.

- ACT requires a later semantic bridge correction from
  `current_convention_unit` to a named strip/blister/course unit. Its confirmed
  multiplier remains `1`, so this should not change numeric quantities.
- Primaquine's current `valid` unit-effect status is not accepted by this ADR.
  Existing unit-dependent primaquine results are investigative/uncertified
  until a later authorized build applies the exclusion or confirmed rule.

This ADR does not authorize an immediate bridge edit, replay, deletion, or
downstream rebuild. A later bounded correction task must assess impacted objects
and preserve before/after reconciliation.

## Applicability

RTN-003 found no accepted HF-product applicability authority. This is routed to
RTN-007. It does not block closure of product identity/UOM because absence of a
row remains neither zero nor inapplicable.

## Consequences

1. RTN-003 closes with an explicit primaquine unit-effect exclusion.
2. RTN-004 monthly snapshot/correction assessment becomes active.
3. When the primaquine answer arrives, reopen only this bounded unit decision:
   - if receipt quantity is strips and stocktake quantity is tablets, accept
     tablet base unit with receipt ×10 and stocktake ×1;
   - if both contexts are already tablet counts, accept tablet ×1 in both; or
   - record another confirmed physical unit/conversion.
4. Any later bridge correction must version the decision and reconcile affected
   routine and AMDD/shared downstream surfaces before publication.

## Evidence

- [RTN-003 assessment](../provenance/rtn003_routine_product_uom_applicability_assessment_2026-07-13.md)
- [RTN-003 profile](../discovery/sql/07_profile_rtn_003_routine_product_uom_applicability.sql)
- Inventory-staff answers received 2026-07-13
