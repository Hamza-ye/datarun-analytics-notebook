# AMDD-005 Product, Quantity, And UOM Readiness Assessment

Date: 2026-07-13

Status: source-read-only assessment complete; bounded treatments and one
stocktake-unit question await program-owner review. No persistent database or
consumer object was changed.

## Owned Question

Which product identities, recorded quantity fields, submitted or implied
units, and product/UOM readiness states are supported for each accepted AMDD
source/holder context?

Inputs are the accepted AMDD-003 source lanes, AMDD-004 eligibility-bundle
holder contexts, canonical source metadata and observations, the accepted
routine product/UOM boundary, and the current product/unit bridge as comparison
evidence. The output is a source-preserving readiness classification at exact
AMDD repeat-detail grain.

## Evidence Method

The
[reproducible profile](../discovery/sql/18_profile_amdd_005_product_quantity_uom_readiness.sql)
ran against the local mirror at `2026-07-13 20:37:41+00` in a repeatable-read
transaction. It created session-local tables and ended with `ROLLBACK`.

The profile reconstructs this path:

```text
accepted activity/template lane
-> exact assignment form + assigned-Team permission
-> AMDD-004 eligibility-bundle holder context
-> active source submission
-> active repeat-detail event
-> canonical product + quantity + recorded UOM values
-> current bridge comparison
-> accepted routine structural comparison
```

The six technical stop checks passed:

- template UID/code agreement;
- unique active submission UID;
- unique repeat-detail event UID;
- exact detail-event conservation;
- product/quantity repeat-parent agreement; and
- bridge-present status always carries a bridge product key.

## Source Shape And Natural Grain

The eight AMDD source templates expose 21 relevant canonical fields:

- eight product-category fields;
- eight numeric quantity fields; and
- five recorded-UOM fields.

All product and quantity fields share the same repeat parent within their
template. `inbound_receipt_902`, `stock_transfer_905`, and
`wh_team_returns_904` have no UOM field. The other five templates have a UOM
field, although a populated value is uncommon outside invoice evidence.

The source population contains:

| measure | result |
| --- | ---: |
| active submissions | 2,892 |
| repeat-detail rows | 17,714 |
| movement-quantity details | 10,137 |
| stocktake-balance details | 7,577 |
| submissions with no repeat detail | 94 |
| details missing product | 0 |
| details missing or nonnumeric quantity | 0 |
| movement zero-quantity details | 1,090 |
| stocktake zero-quantity details | 4,494 |
| negative-quantity details | 0 |

The natural observed grain is:

```text
activity UID
+ template UID/version
+ submission UID
+ repeat-detail event UID
+ canonical product field/value
+ canonical quantity field/raw numeric value
+ canonical UOM field/value when recorded
```

Zero is a recorded quantity. A no-detail submission remains submission-level
source evidence and produces no product-quantity fact.

## Product Identity Evidence

The current bridge covers 17,615 of 17,714 details. Its covered rows resolve to
nine product identities:

- mRDT;
- dRDT;
- artesunate 60 mg injection;
- ACT20, ACT40, ACT60, and ACT80; and
- primaquine 15 mg and primaquine 7.5 mg.

The identity comparison is independently coherent with the accepted routine
handoff. At current bridge product + quantity-context + base-unit grain, all
nine identities occur in both AMDD and routine movement evidence, and all nine
occur in both AMDD and routine stocktake evidence. Raw stocktake option codes
differ between the two templates, but the product identities converge through
the same reviewed bridge rows.

This supports a shared later product dimension and shared observation/movement
fact families while retaining domain, activity, template, raw category, and
quantity-context provenance.

## Current Bridge Coverage

| quantity context | bridge state | details | submissions | distinct raw categories |
| --- | --- | ---: | ---: | ---: |
| movement | row present; recorded UOM also present | 100 | 36 | 5 |
| movement | row present; source template has no UOM field | 213 | 33 | 9 |
| movement | row present; UOM field absent or unpopulated on the detail | 9,725 | 1,523 | 9 |
| movement | bridge gap | 99 | 52 | 5 |
| stocktake | row present; recorded UOM also present | 101 | 20 | 8 |
| stocktake | row present; UOM field unpopulated on the detail | 7,476 | 1,175 | 9 |

The 99 movement bridge-gap details are fully explained by these raw source
categories:

| lane | category | details | readiness |
| --- | --- | ---: | --- |
| direct-HF receipt | `MRDT` | 20 | existing direct-HF alias unit gate |
| direct-HF receipt | `DRDT` | 3 | existing direct-HF alias unit gate |
| direct-HF receipt | `PMQ` | 19 | existing direct-HF alias unit gate |
| direct-HF damaged/expired removal | `DRDT25` | 1 | existing direct-HF alias unit gate |
| invoice | `MRDT` | 30 | exact recorded invoice UOM available |
| invoice | `DRDT` | 6 | exact recorded invoice UOM available |
| invoice | `PMQ` | 19 | exact recorded invoice UOM available |
| invoice | `ARTSUPP` | 1 | distinct unmapped product/UOM pair |

The direct-HF subtotal is 43 details, exactly matching the existing
`AMDD-002-direct-hf-movement-alias-uom` gate. The invoice subtotal is 56
details. Invoice rows carry recorded UOM and therefore require a product +
recorded-UOM rule rather than a category-only fallback.

## Recorded UOM Evidence

Only 257 details carry a recorded UOM value:

- all 156 invoice details; and
- 101 target-holder stocktake details.

The invoice evidence contains two internally inconsistent pairs, both in
submission `J0kBh7ChKWF`, assignment `aMDXOm0e4n1`:

| detail event | product | recorded UOM | raw quantity |
| --- | --- | --- | ---: |
| `01KE7FZ5CQ0X547CCXA29DP4X3` | `ACT60` | `ACT80Tape` | 3 |
| `01KE7FZ5CQ2AYASRR1GHFX1C7N` | `MRDT` | `DRDTKit25Test` | 2 |

The other recorded invoice combinations align by their source option codes,
including ACT treatment bands, artesunate ampoules, RDT kit sizes, and the two
primaquine strip strengths. The two rows above require source review and remain
raw evidence.

## Unit Readiness By Source Family

### Category-implied movement units

The plan-style movement categories align structurally with the accepted routine
rules:

| source category | supported product/unit candidate |
| --- | --- |
| `MRDT25` | mRDT pack of 25 tests; cassette/test comparison base |
| `DRDT10` | dRDT pack of 10 tests; cassette/test comparison base |
| `ACT20`, `ACT40`, `ACT60`, `ACT80` | matching strip/blister/full-treatment unit; multiplier 1 |
| `ARTINJ` | 60 mg ampoule/vial; multiplier 1 |

These codes occur in target receipt/removal, store-team receipt/return, and the
two currently parked middle-chain templates. Product/UOM readiness is
independent of the later movement-side interpretation.

The two primaquine category codes identify distinct strengths, but the accepted
routine decision does not yet establish their physical comparison unit. Their
identity and raw quantity are ready; unit-dependent cross-context arithmetic is
not.

### Stocktake units

The current bridge treats all AMDD `wh_stocktake_901` RDT categories as
individual cassette/test balances with multiplier 1, including `MRDT25` and
`DRDT10`. It treats ACT and primaquine as `current_convention_unit` with
multiplier 1. This rule came from
[Task40](../../provenance/task40_amdd_stocktake_uom_gate_closure_2026-07-12.md),
whose own status says user review was not done; source observations cannot
prove the physical counting convention because 7,476 of 7,577 stocktake
details have no recorded UOM value.

The product identities and raw stocktake quantities are supported. Acceptance
of physical stocktake units requires the program-owner/domain confirmation
stated below.

### Current bridge disposition

The current bridge is useful evidence and its nine product identities survive
the independent comparison. Its physical-unit state is not yet the complete
AMDD-005 handoff:

- ACT still uses the placeholder `current_convention_unit` instead of the
  accepted named strip/blister/course unit;
- primaquine rows are marked `valid` although the accepted routine boundary
  excludes unit-dependent primaquine arithmetic;
- the 43 direct-HF alias rows have no bridge rule;
- the 56 explicit-UOM invoice rows have no product+UOM rule; and
- the stocktake smallest-unit convention lacks program-owner review.

This is a later narrow contract/bridge correction after AMDD-005 acceptance,
not a replacement product model created by this assessment.

## Classification

| finding | classification | disposition |
| --- | --- | --- |
| Exact 17,714-row observed detail grain and source trace | `F0` surviving fact structure | Carry into the AMDD handoff. |
| Nine core product identities converge with routine | `F0` surviving product identity | Accept as the shared identity candidates. |
| Named non-primaquine movement units align with accepted routine meanings | `F0` supported cross-domain rule | Accept after program-owner review. |
| Primaquine physical comparison unit | `F5` unresolved business meaning | Preserve identity/raw quantity; keep unit-dependent effect unavailable. |
| Forty-three direct-HF alias details | `F5` existing lane-specific unit gate | Preserve as unresolved under `AMDD-002`. |
| Fifty-six invoice bridge gaps with recorded UOM | `F3` missing product+recorded-UOM bridge rule | Preserve exact pairs for later contract work. |
| Two inconsistent invoice product/UOM pairs | `F1` source-data review issue | Preserve exact trace; exclude from an accepted pair rule. |
| Task40 stocktake multiplier-1 convention | `F5` unreviewed business meaning | Confirm holder-wide physical counting convention. |
| Placeholder ACT and valid primaquine bridge statuses | `F2` narrow later bridge correction | Reconcile after the bounded meanings are accepted. |

## Proposed Bounded Treatments

1. Accept repeat-detail source grain, raw product/category, raw numeric quantity,
   recorded zero, recorded UOM when present, and full trace as the AMDD product
   evidence handoff.
2. Accept the nine core product identities as structurally compatible with the
   routine handoff while preserving raw domain-specific category codes.
3. Accept the named non-primaquine category-implied movement units shown above;
   keep the two primaquine identities raw/unit-unresolved.
4. Keep the 43 direct-HF alias details under the existing AMDD-002 unit gate;
   use no category fallback for them.
5. Treat invoice product + recorded-UOM as the unit-bearing source pair, retain
   `ARTSUPP` as a distinct unmapped product, and route the two inconsistent
   pairs to source review.
6. Treat the current bridge as comparison evidence pending a later bounded
   correction; stocktake physical-unit readiness follows the answer below.

## Open Decision Required For Closure

For AMDD `wh_stocktake_901`, in both target-only and store-only holder contexts,
does entered quantity mean the smallest physical counting unit—individual
mRDT/dRDT cassette or test even when the category code is `MRDT25`/`DRDT10`,
ACT strip/course, and artesunate ampoule—with multiplier 1?

Primaquine can remain excluded from unit-dependent arithmetic while its
separate question is unanswered. If the answer above is not uniform across
target and store holders, identify the holder-specific convention.

## Next Repository Step

After program-owner review, record the accepted treatments in an AMDD-005 ADR
and close or narrow the stocktake-unit status. AMDD-006 then owns observation
grain, competing submissions, stocktake selection, and correction treatment.
