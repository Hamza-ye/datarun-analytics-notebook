# RTN-006 Routine Receipt Coverage And Allocation Assessment

Date: 2026-07-13

Status: read-only evidence completed. The program owner accepted the revised
bounded receipt coverage, allocation, collision-safe movement, status, and
derived-claim treatments on 2026-07-13; see
[ADR-006](../decisions/ADR-006-ROUTINE-RECEIPT-COVERAGE-ALLOCATION-AND-STATUS.md).
No SQL, persistent database object, existing contract, or Superset asset was
changed.

## Questions

1. Is routine `hf_receipt_902` expected to be a complete or periodic record of
   HF inbound supply?
2. How should recorded routine receipts be allocated between monthly closing
   stock observations?
3. How should repeated product lines, multiple top-ups, zero quantities, and
   similar submission UIDs be represented without inventing correction or
   completeness?
4. What can routine-only apparent-consumption arithmetic claim before the AMDD
   and routine domains meet in the shared stock model?

## Operational Answer

The program owner clarified on 2026-07-13:

- routine receipts are not periodic and have no routine completeness
  expectation;
- most between-campaign supply is planned and delivered through AMDD to cover
  estimated HF need until the next campaign; and
- routine receipts are rare, exceptional urgent deliveries, usually to HFs
  near the accountable MU.

This closes the completeness question safely. The routine lane must model
recorded exceptional top-ups. It must not create a periodic receipt denominator
or classify receipt absence as missing reporting, zero total inbound supply, or
proof that no delivery occurred.

AMDD supply remains separate campaign-provenance evidence during Sequence 1.
It is not copied into routine receipt facts. Later shared-domain work must
decide how accepted campaign boundaries and routine top-ups contribute to a
cross-domain position.

## Reproducible Profile

- [RTN-006 receipt coverage/allocation profile](../discovery/sql/11_profile_rtn_006_receipt_coverage_allocation.sql)

Execution standing:

```text
remote connection: restored and checked
remote database: datarun_meta
remote routine receipts: 76
remote routine stocktakes: 6,467
remote latest receipt created: 2026-06-30 08:03:38.436324
remote latest stocktake created: 2026-07-11 23:07:33.42187

full result capture: matching isolated local mirror
container: datarun_meta_mirror_pg18
database: datarun_meta
latest bounded replay date: 2026-07-14
transaction: session TEMP tables / rollback
persistent changes: none
chronology: data_submission server times and submitted movement date only
excluded chronology: Airbyte and transformed-event timestamps
```

Remote and local source standing matched for both exact activity/template
scopes and their latest creation watermarks. The full profile was captured
locally after the remote output channel detached during an expensive temporary
stocktake reconstruction; the remote temporary transaction later ended.

## Exact Scope And Current Source Standing

Routine receipt remains the exact pair:

```text
OKP7MWeEEZe / malariaunits_hfs
z0xxGWenaov / hf_receipt_902
```

Current active evidence contains:

| evidence | count |
| --- | ---: |
| receipt submissions | 76 |
| receipt detail rows | 182 |
| submission/product groups | 181 |
| assignments with any receipt | 74 |
| target HFs with any currently resolved receipt | 73 |
| submitting teams / source-MU contexts | 3 / 3 |
| current configured receipt assignments / target HFs | 2,478 / 1,070 |
| deleted receipt submissions | 0 |
| missing movement date | 0 |
| missing current target-HF reference | 1 submission |

Configured HFs are scope, not a periodic receipt denominator. The 73/1,070
participation ratio must not be presented as receipt reporting completeness.

The unresolved-target submission is `rblY4gxIgmy`, effective 2026-04-24 for
source org-unit code `1817077`. Its source evidence remains preserved, but its
260 accepted-unit quantity across two product groups cannot receive an HF stock
effect until reference identity is restored or accepted.

## Timing And Operational Shape

Receipts span January through June 2026. April contains 55 of 76 submissions;
all other months contain one to seven. No submission was entered before its
movement-effective date. Entry delay ranges from zero to 64 days.

Fifty-nine submissions have entry duration at or below 60 seconds, but the
records use three accountable teams, 73 HFs, plausible product quantities, and
no test/training/demo/dummy name signal. This is consistent with concentrated
MU operational/backlog entry. It is not evidence of a training population and
does not prove physical delivery time.

Per ADR-005, allocation uses submitted movement-effective date. Server creation
time supplies latency and provenance only; it does not move a receipt into a
later business period.

## Product And Quantity Standing

Fresh receipt detail covers the nine known product identities. The accepted
ADR-003 boundary applies:

- all nine routine products can participate under their accepted physical-unit
  rules, including primaquine receipt strip ×10 to tablet and stocktake tablet
  ×1; and
- two artesunate receipt rows record quantity zero and therefore have zero
  inbound effect, even though a receipt row exists.

No negative receipt quantity exists. Positive quantities are operationally
plausible and small, consistent with exceptional top-ups.

## Repeated Lines And Multiple Top-Ups

Of 181 submission/product groups:

- 180 contain one product line;
- one ACT40 group contains two lines, both quantity 5, for a recorded line-total
  of 10; and
- no group contains repeated different quantities.

The source supplies no batch/lot subgrain and no marker proving either duplicate
entry or intended line splitting. Because movement quantities are additive,
the safest non-destructive representation is to preserve both event lines,
expose recorded line-total 10 with a repeated-line warning, and avoid calling
either line a correction or duplicate.

Current evidence contains no HF/month with multiple receipt submission UIDs and
no exact same-HF/date/payload collision. This means real multiple-top-up and
collision behavior is not empirically exercised. The future model must still
support it:

- each distinct active submission UID is a separate recorded movement unless
  explicit correction/supersession evidence says otherwise;
- sum distinct recorded movements inside the accepted interval;
- preserve every UID and detail event ID; and
- warn on same-holder/date/payload collisions without automatically deduplicating
  or merging them.

A later build requires synthetic tests for two top-ups, same-day equal top-ups,
late entry, repeated product lines, zero quantity, and explicit future
correction/supersession.

## Period Allocation Evidence

For two accepted consecutive monthly closing observations, allocate a receipt
when:

```text
movement_effective_date > previous month-end
and movement_effective_date <= current month-end
```

For consecutive months this is equivalent to `movement_month = current
business_month`. Across 17,184 fresh ADR-003-through-ADR-005-compatible consecutive
windows, the exact-date and month-bucket counts disagree in zero windows.

The exact-date contract is preferred because it remains intelligible when later
models consider nonconsecutive observations, campaign boundaries, or an as-of
cutoff. Creation time must not allocate the movement.

## Receipt Coverage Inside Defensible Routine Windows

The fresh comparison applies the accepted primaquine conversion and excludes
ambiguous stocktakes, pre-final-day stocktakes, nonelapsed periods, and
competing monthly stocktakes with different quantities.

| result | count |
| --- | ---: |
| defensible consecutive HF/product windows | 17,184 |
| no recorded routine receipt row | 17,137 |
| at least one recorded routine receipt row | 47 |
| positive recorded routine receipt | 44 |
| zero-effect receipt only | 3 |
| multiple receipt submissions in one window | 0 |
| stock increase with no recorded routine receipt | 784 |
| negative routine-recorded apparent consumption | 786 |

The 784 stock increases without routine receipt do not prove 784 missing routine
forms. A focused campaign correlation below shows that the January campaign
cannot directly explain them as in-window movements. Correction/recount,
adjustment, an unmodeled later inflow, or an earlier balance that failed to
reflect campaign stock may exist. They are investigation evidence and
demonstrate that routine receipt absence cannot be used as complete movement
evidence.

Only 47 of 181 unit-eligible receipt submission/product groups currently enter
a defensible consecutive window:

| allocation status | receipt product groups | submissions | quantity |
| --- | ---: | ---: | ---: |
| matched eligible consecutive window | 47 | 16 | 4,214 |
| current monthly observation exists but eligible previous consecutive observation does not | 47 | 40 | 16,210 |
| eligible current-month observation absent | 85 | 52 | 8,797 |
| target HF unresolved | 2 | 1 | 260 |

Unmatched receipts remain valid movement evidence. They are not deleted merely
because current stocktake evidence cannot consume them in monthly arithmetic.

## Can The January Campaign Explain The 784 Stock Increases?

Not directly under the accepted time semantics.

Ready AMDD target-holder receipt evidence contains 7,326 holder/product/date
groups for 1,305 target holders and seven unit-ready products. Although the
planned campaign window was 2026-01-09 through 2026-01-15, recorded
movement-effective dates extend through 2026-01-19.

Every one of the 784 routine stock-increase windows is a February through June
2026 interval:

| current routine month | stock-increase windows without routine receipt |
| --- | ---: |
| February | 175 |
| March | 144 |
| April | 223 |
| May | 166 |
| June | 76 |

No January AMDD target receipt falls inside any of those monthly intervals:

| campaign correlation | windows |
| --- | ---: |
| campaign receipt for same holder/product exists, but only outside the interval | 538 |
| no independently unit-ready AMDD receipt for the same holder/product | 246 |
| AMDD receipt inside the routine observation interval | 0 |

The 538 prior campaign matches establish campaign context, not a direct
movement explanation. Under the accepted closing-balance convention, January
campaign stock should already be reflected in the January month-end balance.
It can appear to explain a later increase only if the earlier observation did
not reflect stock already delivered—for example because of count timing,
selection/entry error, correction/recount, or delayed recognition. That is an
observation/reconciliation hypothesis and must not be silently converted into
a February–June campaign movement.

The 246 unmatched windows include routine primaquine, whose AMDD units remain
independently unresolved, as well as other unmatched products. This evidence
reinforces the later shared-domain and negative/gap investigations; it does not
authorize importing January AMDD quantities into routine receipt windows.

## Current-Standing Risks

The July 3 materializations contain 182 receipt handoff rows and label 53 old
inference windows `has_receipt_rows`. That standing predates ADR-003 through
ADR-005 and must remain investigative.

Material semantic risks are:

1. `has_receipt_rows` conflates positive inbound effect with zero-quantity
   evidence.
2. Current routine primaquine receipt effects use multiplier `1` rather than
   the accepted strip-to-tablet multiplier `10`.
3. Existing stocktake selection/time rules do not implement ADR-004/ADR-005.
4. “No receipt rows” can be misread as no inbound supply, contrary to the
   confirmed exception-lane operating model.
5. A routine-only residual cannot represent campaign-provisioned stock as a
   complete movement chain.

Classification:

- ambiguous receipt-window naming/status: `F1` semantic/documentation error;
- positive/zero/review/unresolved status and trace: `F3` missing companion
  surface;
- unresolved target reference: bounded reference exception;
- no periodic routine receipt completeness: accepted domain boundary, not a
  missing routine fact; and
- cross-domain campaign-to-routine position: later shared-domain decision, not
  an RTN-006 implementation task.

## Accepted RTN-006 Decisions

1. **Exception-lane coverage.** Accept routine receipt as recorded exceptional
   urgent top-up evidence, not a periodic/complete inbound-supply stream. Label
   absence `no_recorded_routine_topup`; do not create a completeness rate.
2. **Effective-date allocation.** Allocate using
   `(previous month-end, current month-end]` and report entry latency separately.
3. **Trace-preserving movement treatment.** Preserve every receipt UID as a
   separate recorded movement candidate. Sum non-colliding movements inside the
   effective-date interval. Repeated product lines and same-holder/date/payload
   collision-like candidates remain review-required: preserve all evidence but
   do not automatically include them in finalized arithmetic or infer either
   duplication or correction.
4. **Separate receipt statuses.** Distinguish at least:
   `no_recorded_routine_topup`, `recorded_positive_topup`,
   `recorded_zero_effect_only`, `recorded_topup_review_required`, and
   `recorded_topup_unresolved_holder_or_unit`.
5. **Bound the derived claim.** Routine-only arithmetic is
   `routine-recorded-topup-adjusted apparent consumption`, not actual
   consumption or a complete between-campaign stock ledger. Preserve negative
   residuals as investigation evidence. Integrate accepted campaign supply only
   in the later shared-domain phase.

The program owner accepted all five revised choices on 2026-07-13. ADR-006
records them. They preserve real exceptional movements, avoid a false
completeness program, and keep the later AMDD/routine integration gate visible
without blocking Sequence 1.

## Questions That Can Wait

- The one unresolved historical target-HF reference should be repaired by a
  bounded reference task before stock effect, but it does not block policy.
- True correction/supersession representation remains COR-002.
- Cross-domain campaign opening/reset/coverage authority remains POS-002 and
  Sequence 3 work.
- A business reporting SLA is unnecessary for the nonperiodic routine receipt
  lane; submission latency should remain descriptive unless operations later
  defines an exception-response SLA.

## Next Step

RTN-006 is closed by ADR-006. Begin RTN-007 expected-population/completeness
assessment without importing a receipt completeness denominator into it.
