# RTN-003 Routine Product, UOM, And Applicability Assessment

Date: 2026-07-13

Status: read-only evidence completed. Product identities and confirmed
RDT/artesunate/ACT units are accepted in ADR-003. RTN-003 closes with
primaquine explicitly non-unit-effect-ready pending confirmation. HF-product
applicability has no current accepted authority and is routed to RTN-007.

## Scope

This assessment independently profiles:

- routine receipt and stocktake source categories;
- active form labels and option metadata;
- product identity and cross-context equivalence;
- submitted and base-unit evidence;
- fresh source coverage against the current bridge and projection; and
- any authoritative facility-product applicability source.

It does not modify the current bridge, projection, contracts, database objects,
or downstream calculations.

## Reproducible Evidence

Profile:

- [RTN-003 read-only profile](../discovery/sql/07_profile_rtn_003_routine_product_uom_applicability.sql)

Execution:

```text
host: 127.0.0.1
port: 5456
database: datarun_meta
container: datarun_meta_mirror_pg18
execution date: 2026-07-13
transaction: read only / rollback
bridge loaded at: 2026-07-12 03:17:04.833355+00
routine product projection built at: 2026-07-03 16:57:36.895012+00
```

Counts are dated evidence. The operational mirror continues to grow.
Airbyte-added fields were not used in product, unit, or applicability
conclusions; see the
[RTN-001 to RTN-004 dependency audit](rtn001_to_rtn004_airbyte_dependency_audit_2026-07-13.md).

## Product Identity Findings

Fresh source contains nine receipt categories and nine corresponding stocktake
categories. All 18 category/context combinations map to the same nine product
identities currently used by the bridge:

```text
mrdt
drdt
artesunate_injection
act20
act40
act60
act80
primaquine_15mg
primaquine_7_5mg
```

The source distinguishes primaquine 15 mg from primaquine 7.5 mg. No evidence
supports collapsing them into one product. No fresh routine category is
unmapped.

The deleted receipt option `DRDT25` remains visible in option metadata but is
not an active option and has no fresh routine detail row. Source presence in
metadata does not make it a current routine rule.

Product identity classification: `F0` for the nine current routine products.
The current bridge's product-key distinctions are supported.

## Active Source Unit Evidence

Neither active routine template has a current explicit UOM field, and no fresh
detail row carries an explicit UOM value. The unit must therefore come from an
accepted category/context convention.

The active option labels provide this evidence:

| product | receipt label evidence | stocktake label evidence | current bridge |
| --- | --- | --- | --- |
| mRDT | pack of 25 malaria tests | individual strip/cassette | pack ×25 to cassette; stocktake ×1 |
| dRDT | pack of 10 dengue tests | individual strip/cassette | pack ×10 to cassette; stocktake ×1 |
| artesunate injection | injection | 60 mg ampoule | ampoule ×1 in both contexts |
| ACT20/40/60/80 | strength/product only; no receipt unit stated | per strip | placeholder unit ×1 in both contexts |
| primaquine 15 mg | strip of 10 tablets | per tablet | placeholder unit ×1 in both contexts |
| primaquine 7.5 mg | strip of 10 tablets | per tablet | placeholder unit ×1 in both contexts |

The RDT labels support the current pack-to-cassette multipliers. Artesunate
labels do not conflict with the current ampoule rule.

ACT and primaquine use `current_convention_unit` as both submitted and base
unit. That value is a placeholder, not a physical unit. It prevents a reviewer
from determining whether receipt and stocktake quantities are dimensionally
comparable.

Primaquine has a direct label mismatch that requires confirmation. If receipt
quantity `1` means one strip of 10 tablets while stocktake quantity `1` means
one tablet, the movement multiplier must be `10` and the base unit must be
`tablet`. If receipt users enter tablet counts despite the strip label, the
multiplier remains `1`. Source data alone cannot choose between these meanings.

Unit classification:

- RDT and artesunate: `F0` under the current bounded convention;
- ACT and primaquine: `F5` unresolved business meaning; and
- any proven incorrect multiplier after confirmation: reclassify narrowly to
  `F2` and assess downstream impact before changing the bridge.

## Fresh Source Impact

| role | fresh detail rows | named physical-unit rows | placeholder-unit rows |
| --- | ---: | ---: | ---: |
| receipt | 182 | 121 | 61 |
| stocktake | 39,047 | 8,007 | 31,040 |

The placeholder is not a marginal edge case. It affects most routine stocktake
detail rows because ACT and primaquine are common products.

The current product projection marks all of its rows eligible even when the
unit is `current_convention_unit`:

| role | projection rows | placeholder-unit rows |
| --- | ---: | ---: |
| receipt | 182 | 61 |
| stocktake | 36,498 | 29,020 |

The projection is also 2,549 stocktake detail rows behind the current replica
snapshot. This is expected-source-growth/readiness evidence under
OPS-001, not proof of a product mapping defect. The fresh RTN-003 profile still
shows all new categories joining the same bridge rules.

## Product Applicability Finding

The two active product fields use a shared fixed option set per template and
have no field rules declaring HF-specific products. Current assignment target
scope contains 3,990 receipt/stocktake HF rows, but it is form-level scope, not
HF-product scope.

The profile found:

- no product/applicability declaration in `ref_core.source_authority_registry`;
- no accepted product/applicability column candidate in current `public`,
  `dims`, or `ref_core` schemas; and
- zero accepted HF-product applicability rows.

Observed product presence varies substantially by product and HF. That may
reflect applicability, stock availability, reporting behavior, or omission.
Observed participation cannot choose among them and must not create an expected
product denominator.

Primary classification: `F4` missing source fact for facility-product
applicability. A future accepted applicability authority/population surface is
an `F3` companion need under RTN-007.

Safe default:

- absence of a product row means no recorded row;
- it does not mean zero balance;
- it does not mean the product is inapplicable; and
- it does not mean the HF was expected to report that product.

## Questions Requiring Business Confirmation

Inventory staff answered the ACT and artesunate questions on 2026-07-13. The
primaquine question remains open but is handled by explicit exclusion rather
than a guessed conversion.

### ACT receipt unit

For each of `ACT20`, `ACT40`, `ACT60`, and `ACT80` in routine
`hf_receipt_902`, what does entered quantity `1` mean?

- one strip/blister/full treatment course, matching stocktake `بالشريط`;
- one tablet;
- one box/carton; or
- another named unit.

**Answered:** one strip/blister/full treatment course, matching the stocktake
strip unit. Accept multiplier `1` with a real named unit instead of
`current_convention_unit`.

### Primaquine receipt and stocktake units

For `PMQ15MGTape10Tablets` and `PMQTape10Tablets` in routine receipt, does
quantity `1` mean one strip containing 10 tablets? For stocktake
`Primaquin_*_mg_tablet`, does quantity `1` mean one individual tablet?

If both answers are yes, accept tablet as base unit with receipt multiplier
`10` and stocktake multiplier `1`.

**Pending:** do not choose either multiplier. Preserve product identity/raw
quantity and exclude primaquine from unit-dependent cross-context arithmetic.

### Artesunate confirmation

Does routine receipt `ARTINJ` quantity `1` mean one 60 mg ampoule/vial? Current
evidence supports this rule, so confirmation is useful but not presently
contradicted.

**Answered:** yes. Accept ampoule/vial with multiplier `1`.

### HF-product applicability

Is every assigned routine HF expected to report all nine products, or does the
expected list vary by facility type/service? If it varies, identify the
operational authority that defines the applicable product set.

## Accepted Safe Treatment

- Preserve all nine product identities.
- Preserve raw source category and quantity.
- Retain current RDT and artesunate named-unit rules as bounded reviewed rules.
- Accept ACT receipt/stocktake comparison in one strip/blister/full-treatment
  unit with multiplier `1`.
- Accept artesunate receipt/stocktake comparison in ampoules/vials with
  multiplier `1`.
- Do not certify primaquine cross-context arithmetic as physically
  unit-complete; keep it non-unit-effect-ready until confirmed.
- Do not patch the bridge or replay downstream objects during this assessment.
- Do not derive HF-product applicability from observations or the template's
  global option list.
- Do not replay downstream objects during this assessment.

## Next Step

Proceed to RTN-004. When the primaquine answer arrives, update ADR-003 and plan
the narrow bridge/downstream correction from the confirmed unit rule. Product
applicability remains explicitly unavailable under RTN-007.
