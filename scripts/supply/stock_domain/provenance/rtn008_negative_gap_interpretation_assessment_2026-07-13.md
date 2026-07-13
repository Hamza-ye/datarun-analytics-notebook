# RTN-008 Negative And Gap Interpretation Assessment

Date: 2026-07-13

Status: read-only evidence completed. The program owner accepted all five
recommended treatments on 2026-07-13; see
[ADR-008](../decisions/ADR-008-ROUTINE-NEGATIVE-RESIDUAL-AND-GAP-TREATMENT.md).
No persistent database object, existing contract, source record, or Superset
asset was changed.

## Questions

1. What does a negative value from the accepted bounded routine residual mean?
2. How should it be named, aggregated, displayed, and routed without hiding the
   signed evidence or claiming a cause?
3. What can be said when two accepted observations are separated by one or more
   calendar months without an accepted intervening observation?
4. Which gap reasons can be distinguished without inventing due/late status or
   HF/product applicability?

## Reproducible Profile

- [RTN-008 negative/gap profile](../discovery/sql/13_profile_rtn_008_negative_gap_interpretation.sql)

Execution:

```text
host: isolated local mirror
container: datarun_meta_mirror_pg18
database: datarun_meta
latest bounded replay date: 2026-07-14
transaction: session TEMP tables / rollback
persistent changes: none
routine receipt submissions: 76
routine stocktake submissions: 6,467
latest stocktake server creation: 2026-07-11 23:07:33.42187
chronology: submitted business month, receipt movement-effective date, and
            data_submission server creation time only where ADR-005 requires it
excluded chronology: Airbyte and transformed-event timestamps
```

Counts are dated evidence and will change as the operational source is synced.

## Accepted Inputs And Explicit Exclusions

The reconstruction applies:

- ADR-003 accepted physical comparison units for all nine routine products;
- ADR-004 identical-repeat, differing-repeat, and competing-UID treatment;
- ADR-005 elapsed-period and timing eligibility;
- ADR-006 exceptional routine-top-up allocation and review-required receipt
  exclusion; and
- ADR-007 accepted HF/month meanings and January-2026 declared roster baseline.

It does not:

- call a negative residual negative actual consumption;
- cap, repair, or infer the cause of a negative residual;
- infer across a calendar gap;
- call `no_submission_as_of` missing, late, or overdue;
- infer product applicability from observed rows;
- turn the January AMDD campaign into an official opening equation; or
- consume the stale routine inference/completeness objects as authority.

## Strict Reconstruction Versus Legacy Counts

The July 3 legacy materialization contains 19,308 rows and 1,488 negative rows.
It predates ADR-003 through ADR-007 and remains investigative.

Fresh accepted-input reconstruction produces:

| evidence | count |
| --- | ---: |
| accepted stable HF/product/month observations | 26,379 |
| month groups excluded for competing different quantities | 396 |
| month groups with no time-and-quantity-eligible candidate | 2,488 |
| accepted consecutive observation windows | 17,184 |
| positive signed residual | 6,257 |
| zero signed residual | 10,140 |
| negative signed residual | 787 |

RTN-006 reports 786 negative residuals before the final ADR-006 collision-safe
treatment was applied. The strict count is one higher because one repeated-line
ACT40 receipt candidate is now correctly preserved as review-required but
excluded from finalized arithmetic. Removing its unsupported `+10` effect
exposes one additional negative residual. This is a deliberate rule consequence,
not source growth or a silent redefinition.

## What A Negative Residual Means

For consecutive accepted observations, the bounded signed value is:

```text
previous accepted closing balance
+ eligible recorded routine top-ups in the interval
- current accepted closing balance
```

A negative result means only:

> The accepted current closing balance exceeds the previous accepted closing
> balance plus the eligible routine top-ups recorded in this bounded lane.

It is therefore an **unexplained stock increase under bounded routine evidence**.
It is not negative actual consumption and does not prove a missing routine
receipt form. Possible causes remain hypotheses: stock already delivered at the
campaign boundary but absent from the earlier closing, another unmodeled inflow,
recount, adjustment, correction, wrong-month entry, or other source error.

### Evidence context of the 787 negative windows

| context | windows |
| --- | ---: |
| no eligible positive routine top-up | 785 |
| eligible positive routine top-up exists but is insufficient | 2 |
| includes an excluded review-required repeated-line receipt | 1 |
| previous accepted balance is zero | 139 |
| previous accepted balance is positive | 648 |
| endpoint has a final-day timing warning | 106 |
| endpoint has multiple same-value candidate UIDs | 106 |

Warnings overlap and do not establish cause. The endpoints remain accepted
observations under ADR-004/ADR-005; their warning status must remain visible.

Negative windows by product are:

| product | negative windows |
| --- | ---: |
| mRDT | 213 |
| ACT20 | 120 |
| ACT40 | 98 |
| ACT60 | 101 |
| ACT80 | 105 |
| dRDT | 12 |
| artesunate injection | 5 |
| primaquine 15 mg | 127 |
| primaquine 7.5 mg | 6 |

Magnitude must be interpreted only within product/unit. Cross-product quantity
sums are meaningless. The largest individual unexplained increase is 4,850
primaquine 15 mg tablets; the largest mRDT example is 2,000 cassettes and the
largest artesunate example is 900 ampoules. Magnitude alone
cannot distinguish a valid inflow from a correction or entry error and cannot
create a universal severity policy.

### Campaign context remains non-causal

Of the 787 negative windows:

- 539 have a ready January AMDD receipt for the same holder/product only before
  the monthly interval; and
- 248 have no independently unit-ready AMDD receipt for the same
  holder/product, including routine primaquine rows whose AMDD unit remains
  unresolved.

Zero have a ready AMDD receipt inside the February-June interval. The 539 prior
matches support the confirmed cleanup/beginning-basis operational context. They
do not authorize moving January quantities into a later routine interval or
prove that the earlier closing omitted campaign stock. Formal opening/reset
authority remains at `POS-002`.

## Recommended Negative Treatment

Preserve separate quantities and statuses:

| value/status | treatment |
| --- | --- |
| `signed_routine_residual` | Preserve the exact signed bounded result. |
| `residual_sign_status` | Distinguish positive, zero, and negative. |
| `routine_apparent_consumption_quantity` | Populate only when the signed residual is nonnegative; use `NULL`, not zero, for a negative unresolved row. |
| `unexplained_increase_quantity` | Populate as the absolute magnitude only when the signed residual is negative. |
| evidence context | Preserve endpoint warnings, routine-receipt status, source UIDs, period, product, and unit. |

For aggregates:

- never let negative unresolved rows reduce a positive apparent-consumption
  total;
- never convert a negative row to zero consumption;
- report nonnegative apparent-consumption total, excluded-negative row count,
  and unexplained-increase magnitude as separate measures;
- aggregate quantities only inside a compatible product/base unit; and
- keep every row drillable to both stocktake endpoints and all interval receipt
  candidates.

This is safer than one signed chart total, which allows unresolved increases to
cancel apparent consumption, and safer than `greatest(value, 0)`, which falsely
states that observed consumption was zero.

Negative rows can become analytical issue candidates. They must not be called
operational cases until Sequence 8 accepts case lifecycle, ownership, and
correction/reconciliation linkage.

## Nonconsecutive Observation Gaps

Within the declared January-June 2026 baseline, adjacent accepted observations
produce 1,168 nonconsecutive intervals:

| intervening calendar months | intervals |
| ---: | ---: |
| 1 | 1,057 |
| 2 | 68 |
| 3 | 30 |
| 4 | 13 |

These intervals contain 1,335 intervening HF/product/month evidence gaps across
the nine routine products. Fifty-nine additional nonconsecutive
intervals begin before the declared January-2026 baseline and remain preserved
source history, not current baseline gap evidence.

The 1,335 intervening gap months classify as:

| gap evidence status | HF/product/months | meaning boundary |
| --- | ---: | --- |
| `no_hf_submission_as_of` | 383 | No HF stocktake submission is recorded for the month as of the profile; not yet missing/late. |
| `hf_submission_received_product_not_observed` | 241 | An HF submission exists but this product is not observed; not missing or inapplicable. |
| `product_evidence_timing_ineligible_only` | 518 | Product evidence exists, but only in an ADR-005-ineligible timing state. |
| `product_evidence_competing_different_quantities` | 116 | Time-eligible candidates disagree and ADR-004 excludes a finalized observation. |
| `product_evidence_within_submission_ambiguous` | 77 | A submission contains different repeated quantities and has no defensible observation. |

This decomposition demonstrates that `missing month` would be an unsafe single
label. Most gaps contain some submission or product evidence; the reason it
cannot supply a finalized monthly observation is materially different.

## Recommended Gap Treatment

1. Finalized monthly inference requires calendar-consecutive accepted monthly
   observations. A gap interval does not produce monthly apparent consumption.
2. Never fill a missing month with zero, carry a balance forward, divide a
   multi-period change evenly, or treat adjacent accepted observations as
   calendar-consecutive.
3. Preserve a traceable gap interval with both endpoint observations, each
   intervening business month, evidence status, candidate UIDs, and gap length.
4. A bounded multi-period endpoint comparison may be exposed only in an
   investigation surface, labeled `multi_period_routine_recorded_topup_adjusted_comparison`.
   It is not a monthly value and must not enter routine monthly totals or trends.
5. Keep `no_hf_submission_as_of`, product-not-observed, timing-ineligible, and
   ambiguous/competing states separate. Later due and applicability policies
   may enrich them without rewriting the evidence classification.

Only six of the 1,168 multi-period intervals contain an eligible recorded routine
top-up. Their endpoint comparisons are 85 negative, 562 zero, and 521 positive.
Those signs describe the whole multi-period interval only; none can be allocated
to an intervening month from current evidence.

## Finding Classification

| finding | classification | consequence |
| --- | --- | --- |
| Negative value labeled or aggregated as consumption | `F1` semantic/naming risk | Use signed residual plus separate nonnegative apparent-consumption and unexplained-increase fields. |
| Repeated-line receipt included in finalized residual | `F2` target-rule defect | Preserve as review-required and exclude until reviewed or explicitly corrected. |
| Negative reason, magnitude, trace, and aggregation measures absent | `F3` missing companion surface | Add companion status/trace in later contract design. |
| Complete causal explanation for most negative rows | `F4` missing movement/adjustment/correction evidence | Keep cause unresolved; future facts may reconcile it. |
| Negative display/default aggregation behavior | `F5` consumer-semantic decision | Accept the recommended split before a consumer contract. |
| Existing exclusion of nonconsecutive monthly inference | `F0` safe principle | Retain it under the accepted observation policy. |
| Gap reason and trace absent | `F3` missing companion surface | Add explicit interval and intervening-month evidence states later. |

## Deferred Work Has Explicit Destinations

RTN-008 does not abandon adjacent concerns:

- stockout and near-stockout remain `POL-001`, after position and demand-basis
  semantics exist;
- replenishment remains `POL-002`, after target stock, horizon, lead time,
  safety stock, pack, and approval semantics exist;
- due/late/finality is now explicitly tracked by `POL-003`;
- HF/product applicability is now explicitly tracked by `REF-001`, with AMDD
  assignment target metadata recorded as a candidate authority requiring
  validation;
- operational case/correction/reconciliation work remains `COR-001` and
  `COR-002` in Sequence 8;
- the campaign opening/reset contract remains `POS-002` during AMDD/shared
  position modeling; and
- physical SQL and BI work remains Sequences 5-10 after acceptance gates.

True historical as-of reconstruction and recovery of overwritten same-UID
content cannot be produced from the present replica because prior states were
not retained. Future immutable revision history or retained analytical
snapshots can support those capabilities prospectively, but cannot recreate
already-lost historical content.

## Accepted Decision

The program owner accepted these five treatments on 2026-07-13:

1. Name a negative signed residual `unexplained stock increase under bounded
   routine evidence`, never negative actual consumption.
2. Preserve the signed value, but keep nonnegative apparent consumption and
   unexplained-increase magnitude separate; a negative row receives `NULL`, not
   zero, for the apparent-consumption quantity.
3. Do not aggregate unresolved negatives into apparent-consumption totals;
   disclose their count and compatible-unit magnitude separately.
4. Exclude nonconsecutive intervals from finalized monthly inference while
   preserving reasoned gap-month trace.
5. Allow only a clearly labeled, investigation-only multi-period endpoint
   comparison; never allocate it across missing months.

ADR-008 closes RTN-008. Acceptance authorizes later contract design, not current
implementation. RTN-009 routine handoff and divergence consolidation is next.
