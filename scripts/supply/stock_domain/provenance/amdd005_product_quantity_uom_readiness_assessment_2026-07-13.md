# AMDD-005 Product, Quantity, And UOM Readiness Assessment

Date: 2026-07-14

Status: accepted through
[ADR-012](../decisions/ADR-012-AMDD-PRODUCT-QUANTITY-AND-UOM-READINESS.md)
after source-read-only, version-aware local-mirror profiling and direct
program-owner unit confirmation. No persistent database or consumer object was
changed.

## Owned Question

Which product identities, recorded quantity fields, submitted or implied
units, and product/UOM readiness states are supported for each accepted AMDD
source/holder context?

Inputs are the accepted AMDD-003 source lanes, AMDD-004 eligibility-bundle
holder contexts, canonical observations, exact submitted template versions,
the routine product/UOM boundary, and the current product/unit bridge as
comparison evidence. The output is a source-preserving readiness
classification at exact AMDD repeat-detail grain.

## Evidence Method

The
[reproducible profile](../discovery/sql/18_profile_amdd_005_product_quantity_uom_readiness.sql)
last replayed against the local mirror at `2026-07-13 21:52:01+00`
(`2026-07-14 00:52:01+03`) in a repeatable-read transaction. It created only
session-local tables and ended with `ROLLBACK`.

The profile follows:

```text
accepted activity/template lane
-> exact assignment form + assigned-Team permission
-> accepted AMDD holder context
-> active source submission + exact stamped template version
-> active repeat-detail event
-> canonical product + quantity + recorded UOM values
-> submitted-version shape and current option-membership reconstruction
-> current bridge and accepted routine comparison
```

All seven technical stop checks returned zero, including detail-event
conservation and resolution of a declared product and quantity field for every
observed submission version.

## Source Shape And Natural Grain

The canonical metadata retains an all-version inventory of 21 relevant fields:
eight product fields, eight quantity fields, and five historical UOM fields.
That inventory is not the form shape of every submission. The corrected profile
reads `data_template_version.fields` for each submission's stamped version.

This distinction is material for `wh_stocktake_901`:

- active evidence comprises 1,217 submissions, from `2026-01-09 13:18:50` to
  `2026-02-12 13:15:28`;
- version 11 contributed three submissions and version 12 contributed 1,214;
- versions 11 and 12 both declare product and quantity but no UOM field; and
- 101 details in 20 early target-HF version-12 submissions nevertheless retain
  an old UOM value. They occurred from January 10 through January 13 and are
  classified `recorded_uom_not_in_declared_version_shape`, not as ordinary
  version-12 UOM evidence.

The same check contains 20 invoice details from four version-9 submissions
whose recorded UOM is absent from the declared version-9 shape. A separate
current-state option-membership warning covers 123 movement details: 43
direct-HF aliases and 80 older invoice category values. Because option values
are mutable, this warning describes current reconstructability; it does not by
itself prove that an historical submission was operationally invalid.

The observed population is:

| measure | result |
| --- | ---: |
| active submissions | 2,892 |
| repeat-detail rows | 17,714 |
| movement-quantity details | 10,137 |
| stocktake-balance details | 7,577 |
| submissions with no repeat detail | 94 |
| details missing product | 0 |
| details missing or nonnumeric quantity | 0 |
| zero-quantity details | 5,584 |
| negative-quantity details | 0 |

The natural observed grain is:

```text
activity UID
+ template UID/version
+ submission UID
+ repeat-detail event UID
+ canonical product field/raw value
+ canonical quantity field/raw numeric value
+ canonical UOM field/raw value when recorded
```

Zero is an observed quantity. A no-detail submission remains submission-level
evidence and produces no product-quantity fact.

## Product Identity Evidence

The current bridge resolves 17,615 details to nine identities also present in
routine evidence: mRDT, dRDT, artesunate 60 mg injection, ACT20, ACT40, ACT60,
ACT80, primaquine 15 mg, and primaquine 7.5 mg. Raw category codes remain
source provenance.

`ARTSUPP` is a distinct artesunate-suppository product, not an injection alias.
Its only AMDD detail is preserved, but its recorded `ARTINJAmpoule` UOM makes
that specific product/UOM pair inconsistent and not effect-ready.

The supported identity convergence is sufficient for later shared product
references and observation/movement fact families. It does not merge AMDD and
routine facts or accept the current bridge's physical-unit choices.

## Accepted Unit Rule

Unit meaning follows the source value encoded and shown to the user; holder
context does not override that value.

When a submitted version declares and records a UOM, the product + recorded-UOM
pair is the unit-bearing source pair and must be internally compatible.
Otherwise, an accepted explicit category code/label supplies the unit:

| source value | submitted unit | comparison base | multiplier |
| --- | --- | --- | ---: |
| `MRDT` | individual mRDT cassette/test | mRDT cassette/test | 1 |
| `DRDT` | individual dRDT cassette/test | dRDT cassette/test | 1 |
| `MRDT25` | pack of 25 mRDT cassettes/tests | mRDT cassette/test | 25 |
| `DRDT10` | pack of 10 dRDT cassettes/tests | dRDT cassette/test | 10 |
| `ACT20`, `ACT40`, `ACT60`, `ACT80` | matching strip/full treatment course | same ACT band strip/course | 1 |
| `ARTINJ` | artesunate injection ampoule | ampoule | 1 |
| `ARTSUPP` | artesunate suppository | suppository | 1 |

This rule applies in target-HF, store, and other accepted source contexts. It
does not turn a stale field, an incompatible product/UOM pair, or an unknown
alias into accepted effect evidence.

Primaquine 15 mg and 7.5 mg identities remain available with raw quantities,
but their cross-context physical comparison unit remains unresolved. The one
`DRDT25` return alias is not silently converted to the current `DRDT10`
category and remains a review case.

## Version And Pair Exceptions

The 257 recorded-UOM details consist of 156 invoice details and 101 stale-shape
stocktake details. Three invoice product/UOM combinations are internally
inconsistent:

| product | recorded UOM | details | disposition |
| --- | --- | ---: | --- |
| `ACT60` | `ACT80Tape` | 1 | preserve and review |
| `MRDT` | `DRDTKit25Test` | 1 | preserve and review |
| `ARTSUPP` | `ARTINJAmpoule` | 1 | preserve and review |

The first two occur in submission `J0kBh7ChKWF`; the suppository/injection
pair occurs in a separate invoice. All three remain traceable source evidence
and are excluded from accepted unit conversion.

For a declared invoice UOM, compatible RDT pack codes carry their recorded pack
size even though the product category is generic. For example,
`MRDT/MRDTKit25Test` is a 25-test pack when the pair is shape-valid and
compatible. Generic `MRDT` or `DRDT` without a declared recorded UOM remains an
individual cassette/test under the accepted rule.

## Current Bridge Disposition

The current bridge is comparison evidence, not the accepted AMDD handoff.
Most importantly, it currently assigns multiplier 1 to 1,611 pack-coded
stocktake details that the accepted rule assigns ×25 or ×10:

| category | target-HF details | store details | total |
| --- | ---: | ---: | ---: |
| `MRDT25` | 1,035 | 33 | 1,068 |
| `DRDT10` | 513 | 30 | 543 |

It also retains placeholder ACT unit names, marks primaquine unit effects
`valid`, lacks product+recorded-UOM invoice rules, and lacks direct-HF generic
alias rules. These are bounded later contract/bridge corrections; AMDD-005
does not mutate the bridge or authorize downstream replay.

The earlier 43-row direct-HF alias gate is narrowed by the accepted rule:

- 20 `MRDT` and three `DRDT` receipt details now have accepted unit meaning ×1,
  while retaining their source-option warning;
- 19 `PMQ` receipt details remain unit-unresolved; and
- one `DRDT25` return detail remains an unaccepted stale alias.

## Classification

| finding | classification | disposition |
| --- | --- | --- |
| Exact 17,714-row detail grain and trace | `F0` surviving fact structure | Carry into the AMDD handoff. |
| Nine bridge identities converge with routine | `F0` surviving identity | Accept as shared identity candidates with raw codes retained. |
| Source-labelled non-primaquine units | `F0` accepted bounded rule | Use the accepted precedence and multipliers above in later contracts. |
| Primaquine comparison unit | `F5` unresolved business meaning | Preserve identity/raw quantity; keep unit-dependent effects unavailable. |
| 121 stale-version-shape details | `F1` source-shape review | Preserve exact trace; do not use stale UOM as ordinary version evidence. |
| Three incompatible invoice pairs | `F1` source-data review | Exclude from accepted conversion. |
| Current AMDD stocktake RDT multipliers | `F2` narrow bridge defect | Correct and reconcile only at the authorized contract/build stage. |
| Missing invoice pair and direct-alias rules | `F3` missing companion rules | Specify after this semantic gate, preserving warnings and exclusions. |

## Accepted Bounded Treatments

1. Preserve repeat-detail grain, raw category, raw numeric quantity, recorded
   zero, recorded UOM, exact submitted-version shape, and full trace.
2. Accept the supported product identities as structurally compatible with the
   routine handoff while preserving source-specific category codes.
3. Accept the source-labelled non-primaquine unit rule and precedence above;
   keep primaquine identity/raw quantity but exclude its unit-dependent effect.
4. Narrow the direct-HF alias gate to PMQ and `DRDT25`; retain the resolved
   generic RDT rows' option-membership warning.
5. Treat a shape-valid product + recorded-UOM pair as unit-bearing, keep
   artesunate suppository distinct, and exclude the three incompatible pairs.
6. Treat the current bridge as investigative comparison evidence and carry its
   bounded defects to later contract/implementation reconciliation.

## Next Repository Step

AMDD-005 is closed through ADR-012. AMDD-006 owns observation grain,
competing submissions, stocktake selection, and correction treatment. It may
consume these accepted identities and readiness statuses but must not reopen
the unit rule merely because a current bridge row differs.
