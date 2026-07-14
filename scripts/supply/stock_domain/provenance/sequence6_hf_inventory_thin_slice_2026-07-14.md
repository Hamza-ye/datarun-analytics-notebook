# Sequence 6 HF Inventory Thin Slice

Date: 2026-07-14

Status: accepted. The bounded HF inventory contract has been proved end to end
on the local mirror and Sequence 7 durable implementation is authorized.

## Scope

The slice executed the accepted logic for:

- routine HF/product stock-observation candidates and accepted closings;
- exceptional routine HF receipt/top-up movements;
- AMDD target-HF stocktake, campaign receipt, and damage components;
- campaign-derived official routine opening stock;
- supported HF stock positions; and
- campaign-opening-to-closing and consecutive-month intervals.

It did not assess or implement store closeout, reporting completeness,
correction workflow, stockout/replenishment policy, historical as-of state, or
BI.

## Execution

The reproducible profile is
[22_profile_sequence6_hf_inventory_thin_slice.sql](../discovery/sql/22_profile_sequence6_hf_inventory_thin_slice.sql).
It ran against the local `datarun_meta` PostgreSQL 18 mirror using only
session-local temporary tables and indexes inside a rolled-back transaction.
No persistent database object or source row changed.

Consumed source watermarks:

| source context | max submission created | max submission modified |
| --- | --- | --- |
| AMDD | `2026-02-12 13:31:35.117932` | `2026-02-12 13:31:35.117932` |
| routine | `2026-07-03 19:07:40.210323` | `2026-07-03 19:07:40.210323` |

## Result

Routine observation results at HF/product/business-month grain:

| status | rows |
| --- | ---: |
| usable | 20,056 |
| usable with warning | 5,351 |
| review required | 651 |
| excluded | 2,306 |

The review-required rows include 405 competing-different-quantity groups and
253 differing-repeat groups. Excluded groups expose no finalized quantity.

Routine movement results preserve 176 usable positive top-ups, four usable
recorded zero-effect top-ups, and one repeated-product-line submission as
review-required with no finalized movement effect. The real source contains no
eligible interval with multiple distinct top-up submissions; the accepted
synthetic test proved that two eligible movements add while one collision-like
candidate remains excluded.

AMDD opening results after applying the accepted source-labelled RDT rules and
excluding unresolved AMDD primaquine/stale-shape evidence:

| status | rows |
| --- | ---: |
| usable | 5,461 |
| usable with warning | 156 |
| review required | 3,580 |

The review population retains missing, unavailable, competing, stale-shape,
and unit-unresolved component states without converting them to zero. Damage
is linked as a separate component and does not enter the opening formula.

The position/interval slice produced 3,857 usable campaign-opening-based
intervals and 16,267 usable consecutive-routine intervals, including 1,273
signed negative residuals. It also retained 5,283 missing/nonconsecutive-basis
rows with no residual. A real accepted routine top-up example reconciled as:

```text
0 cassette prior close
+ 50 cassette routine top-up
- 49 cassette current close
= 1 cassette signed residual
```

A traceable AMDD opening example reconciled as:

```text
0 ACT20 courses remaining-consumable stocktake
+ 4 ACT20 courses campaign receipt
= 4 ACT20 courses official routine opening
- 4 ACT20 courses January routine close
= 0 signed residual
```

Its separately recorded 7-course damage quantity remains linked and is not
subtracted again.

## Invariant Results

All checks passed:

| check | result |
| --- | --- |
| 36,498 routine stock-observation source rows conserved | pass |
| 182 routine top-up source rows conserved | pass |
| 16,517 AMDD HF component source rows conserved | pass |
| logical key uniqueness | pass |
| campaign opening formula | pass |
| interval formula | pass |
| damage excluded from opening arithmetic | pass |
| unavailable rows expose no numeric result | pass |
| unresolved AMDD primaquine produces no usable opening | pass |
| synthetic additive/collision behavior | pass |

Complete source submission and detail-event identifiers were retained for the
representative opening, routine top-up, and closing rows.

## Sequence 7 Entry

No business meaning required by the active HF outputs remains open. Sequence 7
may materialize the proved fact/projection chain using the retained observed
detail and reference adapters, accepted unit corrections, deterministic rule
versions, source/build watermarks, indexes, and idempotent checks.

The durable build must not certify the existing Task36/Task37 consumer outputs
or reopen routine/AMDD assessment. It owns only the bounded HF inventory
surfaces and their invariant checks.
