# HF Inventory Time And Population Model

Date: 2026-07-14

Status: accepted bounded Sequence 4 model for the active HF inventory delivery.
It consumes accepted routine and AMDD meanings and introduces no new source
assessment, reporting policy, product denominator, or historical-as-of claim.

## Purpose

Define only the time and row-population semantics required to connect campaign
opening stock, routine monthly stock observations, and recorded routine top-ups
in the HF inventory model.

## Supported Time Roles

| role | accepted meaning | use |
| --- | --- | --- |
| routine business month | User-selected closing-balance month; the stored first-of-month value is a month key. | Selected-month identity and consecutive-month comparison. |
| routine closing effective date | Last calendar day of the business month. | Position ordering and routine interval boundary; not a claimed physical count timestamp. |
| campaign visit date | AMDD `DateOnly` on the accepted target-HF visit components. | Effective date of the campaign stocktake, campaign delivery, and derived opening projection. |
| routine opening effective date | Campaign visit date, after the accepted campaign delivery. | Beginning basis for subsequent routine tracking. |
| routine receipt effective date | Routine `hf_receipt_902.DateOnly`. | Allocate the recorded top-up to an exact interval. |
| submission created/modified time | Server-recorded source timing and latency. | Trace, latency, and source watermark only. |
| source watermark | Maximum source submission created/modified standing consumed by the build, recorded per source scope. | States which mutable source standing the output represents. |
| build watermark | Timestamp at which the projection was built. | Reproducibility and age calculation. |

Airbyte timestamps and transformed event/tall timestamps have no business-time,
grouping, selection, tie-breaking, or correction role.

## HF Stock Position Methods

Every exposed position names one method. There is no unqualified `current
stock` field.

### Selected-month routine closing

Grain:

```text
target HF + product + business month + selection-rule version
```

The quantity is the accepted routine monthly observation under ADR-003 through
ADR-005. Its business effective date is month-end. Competing-different,
within-submission-different, future, and pre-close evidence produces status and
trace but no accepted selected-month quantity. Missing evidence never creates
zero or a carried-forward value.

### Latest-reported routine closing

Grain:

```text
target HF + product + latest-selection-rule version + source/build watermarks
```

Select the accepted routine monthly observation with the greatest closing
effective date in the current consumed source standing. This is latest
accepted reported closing stock, not historical as-of reconstruction,
correction authority, or proof that no later unrecorded stock change occurred.

Carry:

- latest business month and closing effective date;
- position age in days at the build watermark;
- month age relative to the build month;
- submission latency and quality/competition status; and
- complete selected and competing source trace.

### Campaign-derived official routine opening

Grain:

```text
campaign + target HF + product + comparison unit + campaign visit date
```

When both visit-aligned components are usable:

```text
official routine opening stock
= remaining consumable AMDD stocktake
  + accepted AMDD campaign receipt
```

The projection is effective after delivery on the campaign visit date. It
retains campaign, stocktake, and receipt trace. Damage remains a separate fact
and is not subtracted again. Missing, competing, unit-unresolved,
aggregation-review, or date-mismatched components leave opening quantity
unavailable rather than zero.

### Latest supported HF stock position

For analysis that needs the most recent supported HF position, compare:

- accepted routine monthly closings by closing effective date; and
- usable campaign-derived routine openings by opening effective date.

Select the greatest effective date and retain `position_method` as
`routine_month_closing` or `campaign_opening`. A later opening starts a new
forward projection interval; it does not alter or correct earlier facts or
projections. If different supported methods compete on the same effective date
and their ordering cannot be established at date grain, retain both with
`same_date_position_competition` and publish no single numeric latest position.

## HF Inventory Intervals

For each accepted routine monthly closing, choose the greatest usable position
basis strictly before its closing effective date.

### Opening-to-closing interval

When the greatest prior basis is a campaign opening:

```text
opening-to-closing residual
= official routine opening stock
  + eligible recorded routine top-ups with effective date in
    (opening effective date, current month-end]
  - current accepted routine closing stock
```

The campaign receipt is already inside opening stock and is never copied into
the routine top-up interval. A routine top-up on the opening date cannot be
ordered relative to the after-delivery opening at date grain; retain it as
`opening_date_topup_order_unresolved` and exclude it from finalized interval
arithmetic.

### Closing-to-closing interval

When the greatest prior basis is the accepted closing for the immediately
preceding business month:

```text
monthly residual
= previous accepted routine closing stock
  + eligible recorded routine top-ups with effective date in
    (previous month-end, current month-end]
  - current accepted routine closing stock
```

If the prior routine closing is not calendar-consecutive and no later campaign
opening provides a new basis, publish a gap state and no residual. Never fill,
carry forward, divide across missing months, or use a pre-opening routine close
after a later campaign opening has started the next projection interval.

For either interval, preserve the signed residual, nonnegative apparent-
consumption quantity, and unexplained-increase magnitude separately under the
accepted routine rule. The result is not actual consumption or a complete
ledger.

## Active Row Population

The HF inventory model creates rows only from accepted or preserved evidence:

- routine stock-observation candidates and accepted monthly observations;
- routine recorded top-up candidates;
- usable or status-bearing campaign opening components/projections; and
- derived interval and latest-position keys supported by those inputs.

Inventory observation, position, and interval rows do not cross-join the
1,512-HF roster to products; absence in those fact/projection families remains
neither zero nor inapplicable. The separate reporting-coverage companion may
cross-join the declared roster only to the accepted HF/month obligation, exact
universal mRDT/ACT items, and primaquine-family item. Due/late/finality and
selective-product denominators remain outside that companion.

## Current-Standing And Historical Boundary

Outputs represent the mutable source standing consumed at their recorded
source and build watermarks. A later rebuild may change an elapsed month when
late/backfilled source evidence appears. The model does not claim what DataRun
showed at a prior arbitrary cutoff and does not use Airbyte or transformation
time to simulate that history.

## Sequence 4 Exit

For the active HF inventory slice:

- selected-month closing meaning is accepted;
- latest-reported routine closing meaning is accepted;
- latest supported HF position method is accepted;
- campaign opening alignment to routine intervals is accepted;
- exact routine top-up interval allocation is accepted;
- source/build watermark and position-age meanings are accepted; and
- bounded reporting-population expansion is accepted; historical-as-of
  reconstruction, due/finality policy, and selective-product applicability
  remain explicitly nonblocking.

Sequence 5 may now specify the small HF inventory logical contract. It may not
reopen routine or AMDD assessment unless a required active-output meaning is
unsupported by this model and its accepted inputs.
