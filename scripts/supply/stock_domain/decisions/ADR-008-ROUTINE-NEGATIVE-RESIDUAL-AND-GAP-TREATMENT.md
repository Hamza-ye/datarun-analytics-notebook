# ADR-008: Accept Routine Negative Residual And Gap Treatment

Date: 2026-07-13

Status: accepted by the program owner after RTN-008 strict source
reconstruction. This ADR defines bounded derived and consumer semantics; it
does not authorize implementation, create operational cases, or close the
campaign opening/reset gate.

## Context

ADR-003 through ADR-007 define unit-ready products, monthly observation
selection, time eligibility, exceptional routine top-ups, and the HF/month
population boundary. Applying those decisions to fresh source evidence yields
17,184 consecutive accepted-observation windows and 787 negative signed
residuals.

The strict count is one higher than the RTN-006 diagnostic because ADR-006
excludes one repeated-line receipt candidate from finalized arithmetic. Its
recorded `+10` remains preserved as review-required evidence rather than
silently affecting the result.

Within the declared January-June 2026 baseline, 1,168 pairs of adjacent accepted
observations are not calendar-consecutive. They contain 1,335 intervening
HF/product/month gap states. Current evidence can distinguish no HF submission
as of, product not observed, timing-ineligible evidence, competing different
quantities, and within-submission ambiguity. It cannot turn these states into
monthly values, due/late judgments, or product-applicability conclusions.

The program owner accepted all five recommended treatments on 2026-07-13.

## Decision

### Negative signed residual meaning

For consecutive accepted monthly observations, preserve:

```text
signed routine residual
= previous accepted closing balance
  + eligible recorded routine top-ups in the interval
  - current accepted closing balance
```

A negative result is named:

```text
unexplained stock increase under bounded routine evidence
```

It is not negative actual consumption. It does not prove a missing routine
receipt, campaign movement, correction, recount, or entry error. Those remain
candidate explanations until accepted evidence reconciles the row.

### Separate quantity semantics

Future contracts must keep these values distinct:

- `signed_routine_residual`: the exact signed bounded result;
- `residual_sign_status`: positive, zero, or negative;
- `routine_apparent_consumption_quantity`: the signed result only when it is
  nonnegative; `NULL` for an unresolved negative row; and
- `unexplained_increase_quantity`: the absolute residual magnitude only when
  the signed result is negative.

Do not convert a negative row to zero consumption. Zero would assert a value
that current evidence does not establish.

### Aggregation and trace

- Do not let unresolved negative residuals reduce apparent-consumption totals.
- Publish nonnegative apparent-consumption total, excluded-negative count, and
  unexplained-increase magnitude as separate measures.
- Aggregate quantities only within compatible product/base-unit grains.
- Preserve both stocktake endpoints, every interval receipt candidate, warning
  status, product/unit, and business period for trace.
- Magnitude can prioritize investigation within a product/unit, but it cannot
  define a universal severity threshold or establish cause.

Negative residuals may become analytical issue candidates. They are not
operational cases until Sequence 8 accepts lifecycle, ownership, correction,
and reconciliation contracts.

### Nonconsecutive gap treatment

Finalized monthly inference requires calendar-consecutive accepted monthly
observations.

- A nonconsecutive interval produces no finalized monthly apparent
  consumption.
- Never fill an intervening month with zero, carry a balance forward, divide a
  multi-period change, or pretend accepted endpoints are consecutive.
- Preserve a gap interval with both endpoints, every intervening business
  month, its evidence status, source candidate UIDs, and gap length.
- Keep `no_hf_submission_as_of`, product-not-observed, timing-ineligible,
  competing, and within-submission-ambiguous states separate.
- Due/finality and product applicability may enrich these states later under
  `POL-003` and `REF-001`; they do not rewrite the source-evidence status.

### Investigation-only multi-period comparison

A nonconsecutive interval may expose:

```text
multi_period_routine_recorded_topup_adjusted_comparison
```

only in an investigation context. It describes the whole endpoint interval,
is not monthly consumption, cannot enter monthly totals or trends, and cannot
be allocated across intervening months.

### Campaign context boundary

Among the 787 negative windows, 539 have earlier January AMDD receipt context
for the same holder/product, 248 have no independently unit-ready match, and zero have a ready
AMDD receipt inside the routine monthly interval. Prior campaign context does
not attribute a later movement or establish the official opening/reset
equation. `POS-002` remains open.

## Current-Implementation Consequence

The July 3 legacy routine inference contains 1,488 negative rows and predates
ADR-003 through ADR-008. It remains investigative.

This ADR authorizes no SQL, materialization, contract, or BI mutation. A later
contract/build task must reconcile the strict signed, nonnegative, negative,
and gap-state counts and retain complete trace.

## Consequences

1. RTN-008 closes.
2. Signed evidence remains preserved without allowing unresolved negatives to
   masquerade as consumption or cancel positive consumption aggregates.
3. Nonconsecutive gaps remain visible and diagnosable without fabricated
   monthly values.
4. Stockout, replenishment, due/finality, applicability, operational cases,
   correction, and official campaign opening remain in their named later
   gates.
5. RTN-009 routine handoff and divergence consolidation becomes the next
   read-only Sequence 1 gate.

## Evidence

- [RTN-008 assessment](../provenance/rtn008_negative_gap_interpretation_assessment_2026-07-13.md)
- [RTN-008 reproducible profile](../discovery/sql/13_profile_rtn_008_negative_gap_interpretation.sql)
- [ADR-006 receipt treatment](ADR-006-ROUTINE-RECEIPT-COVERAGE-ALLOCATION-AND-STATUS.md)
- [ADR-007 population/reporting states](ADR-007-ROUTINE-HF-MONTH-POPULATION-AND-REPORTING-STATES.md)
- Program-owner acceptance received 2026-07-13
