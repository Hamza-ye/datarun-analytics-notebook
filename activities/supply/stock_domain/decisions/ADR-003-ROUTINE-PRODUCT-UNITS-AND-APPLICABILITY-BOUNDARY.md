# ADR-003: Accept Routine Product Units And Applicability Boundary

Date: 2026-07-14

Status: accepted from source metadata, RTN-003 profiling, and inventory-staff
confirmation. All nine routine product identities and their receipt/stocktake
comparison units are accepted. HF-product applicability remains separate.

## Context

RTN-003 found that all fresh routine receipt and stocktake categories map to
nine stable product identities. RDT and artesunate have named physical units,
but ACT and primaquine currently use `current_convention_unit` in the bridge.

Inventory staff confirmed:

- routine receipt `ACT20`, `ACT40`, `ACT60`, and `ACT80` quantity `1` means one
  strip/blister/full treatment course, matching stocktake `بالشريط`; and
- routine receipt `ARTINJ` quantity `1` means one 60 mg ampoule/vial;
- routine receipt `PMQ15MGTape10Tablets` and `PMQTape10Tablets` quantity `1`
  means one strip containing 10 tablets; and
- routine stocktake `Primaquin_15_mg_tablet` and
  `Primaquin_7.5_mg_tablet` quantity `1` means one individual tablet.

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
| primaquine 15 mg | strip of 10 tablets | individual tablet | tablet | receipt ×10; stocktake ×1 |
| primaquine 7.5 mg | strip of 10 tablets | individual tablet | tablet | receipt ×10; stocktake ×1 |

The primaquine rule is explicitly routine-context evidence. It does not by
itself establish AMDD campaign return, Team movement, or stocktake units.

## Current-Implementation Consequence

The current bridge still marks ACT and primaquine placeholder-unit rows
`valid`, and current downstream routine calculations may consume them.

- ACT requires a later semantic bridge correction from
  `current_convention_unit` to a named strip/blister/course unit. Its confirmed
  multiplier remains `1`, so this should not change numeric quantities.
- Primaquine requires a later bridge correction from the placeholder unit and
  receipt multiplier `1` to tablet base unit with receipt multiplier `10` and
  stocktake multiplier `1`. Existing unit-dependent primaquine results remain
  investigative until that correction is authorized and reconciled.

This ADR does not authorize an immediate bridge edit, replay, deletion, or
downstream rebuild. A later bounded correction task must assess impacted objects
and preserve before/after reconciliation.

## Applicability

RTN-003 found no accepted HF-product applicability authority. This is routed to
RTN-007. It does not block closure of product identity/UOM because absence of a
row remains neither zero nor inapplicable.

## Consequences

1. RTN-003 closes with physical comparison units for all nine routine products.
2. RTN-004 monthly snapshot/correction assessment becomes active.
3. Any later bridge correction must version the decision and reconcile affected
   routine and AMDD/shared downstream surfaces before publication.

## Evidence

- [RTN-003 assessment](../provenance/rtn003_routine_product_uom_applicability_assessment_2026-07-13.md)
- [RTN-003 profile](../discovery/sql/07_profile_rtn_003_routine_product_uom_applicability.sql)
- Inventory-staff ACT/artesunate answers received 2026-07-13
- Inventory-staff routine primaquine answer received 2026-07-14
