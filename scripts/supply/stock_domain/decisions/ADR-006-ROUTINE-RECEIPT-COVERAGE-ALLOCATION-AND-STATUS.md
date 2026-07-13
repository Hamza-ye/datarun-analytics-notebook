# ADR-006: Accept Routine Receipt Coverage, Allocation, And Status

Date: 2026-07-13

Status: accepted by the program owner after RTN-006 source profiling,
campaign-context correlation, and an explicit legacy-anchoring audit. This ADR
defines bounded semantics; it does not authorize implementation or certify
current routine inference outputs.

## Context

Routine `malariaunits_hfs / hf_receipt_902` records accountable MU-to-target-HF
dispatch/delivery evidence on the HF's behalf. Operations confirmed that it is
not periodic and is not intended as a complete inbound-supply stream. AMDD
campaign planning normally supplies estimated HF need until the next campaign;
routine receipts are rare urgent top-ups.

Fresh evidence contains 76 routine receipt submissions for 73 currently
resolved HFs. After applying the confirmed routine primaquine conversion, 47
of 17,184 defensible consecutive HF/product windows have a routine receipt
row; 44 have positive effect and three have zero effect. There are 784 stock
increases without routine receipt evidence.

The one January AMDD campaign does not directly explain those 784 increases as
in-window movements. Every increase interval is February through June; 538 have
an earlier January campaign receipt for the same holder/product outside the
interval, and 246 have no independently unit-ready campaign match. An earlier balance that failed
to reflect campaign stock is a review hypothesis, not a later campaign
movement.

Current data contains one repeated product-line receipt group, no HF/month with
multiple receipt UIDs, and no same-holder/date/payload collision. The policy
therefore distinguishes observed behavior from future collision-safe model
requirements.

The program owner accepted the five revised treatments on 2026-07-13.

## Decision

### Exception-lane coverage

Routine receipt is recorded exceptional urgent-top-up evidence, not periodic
or complete inbound-supply reporting.

- Absence is `no_recorded_routine_topup`.
- Do not calculate routine receipt completeness.
- Do not interpret absence as missing reporting, zero inbound supply, or proof
  that no delivery occurred.
- Preserve AMDD provenance separately until the shared-domain phase accepts a
  cross-domain position model.

### Effective-date allocation

Between accepted monthly closing observations, allocate a routine receipt when:

```text
movement_effective_date > previous month-end
and movement_effective_date <= current month-end
```

Use server submission creation time for latency/provenance, not allocation.
Late entry may revise an elapsed interval on rebuild under ADR-005.

### Trace-preserving movement and collision treatment

Preserve every receipt UID and detail event as a separate recorded movement
candidate.

- Non-colliding movements inside the interval may be summed.
- A repeated product inside one submission is represented by its recorded
  line-total with all event lines retained, but remains review-required.
- Same-holder/date/payload collision-like UIDs remain separate preserved
  candidates and review-required.
- Do not automatically include repeated/collision-like candidates in finalized
  arithmetic.
- Never infer duplication, deduplication, correction, supersession, or merging
  from similarity alone.
- Later implementation must prove multiple top-ups and collision behavior with
  explicit synthetic tests because current production evidence does not
  exercise them.

### Receipt evidence statuses

Future contracts must distinguish at least:

- `no_recorded_routine_topup`;
- `recorded_positive_topup`;
- `recorded_zero_effect_only`;
- `recorded_topup_review_required`; and
- `recorded_topup_unresolved_holder_or_unit`.

A row-count status such as current `has_receipt_rows` is insufficient because a
recorded row may have zero stock effect or unresolved identity/unit.

### Derived-claim boundary

The bounded routine-only residual is
`routine-recorded-topup-adjusted apparent consumption`:

```text
previous accepted closing balance
+ eligible recorded routine top-ups in the interval
- current accepted closing balance
```

It is not actual consumption, a complete inbound-movement reconstruction, or a
complete between-campaign ledger. Preserve negative residuals as investigation
evidence. Do not place January AMDD quantities into February-June receipt
windows merely because the same holder/product participated in the campaign.

## Current-Implementation Consequence

Current July 3 routine materializations predate ADR-003 through ADR-006. Their
receipt-window status, primaquine unit conversion, stocktake selection/time treatment,
and apparent-consumption results remain investigative. This ADR authorizes no
database rebuild or consumer change.

Any later implementation task must:

- apply ADR-003 unit conversions and ADR-004/ADR-005 observation eligibility;
- preserve line/UID trace and explicit reason statuses;
- reconcile positive, zero, review-required, unresolved, and absent counts;
- test multiple top-ups and collisions synthetically; and
- keep campaign facts in their provenance lane until a shared-domain contract
  explicitly consumes them.

## Consequences

1. RTN-006 closes and RTN-007 expected-population/completeness becomes active.
2. Routine receipt receives no periodic reporting denominator.
3. The 784 unexplained increases remain investigation evidence for RTN-008 and
   later cross-domain reconciliation; they are not labeled missing routine
   receipt forms or later campaign movements.
4. The unresolved historical target-HF reference remains a bounded exception
   and does not block policy closure.
5. AMDD/routine shared opening, boundary, and position authority remains a
   later gate rather than being solved inside Sequence 1 routine assessment.

## Evidence

- [RTN-006 assessment](../provenance/rtn006_routine_receipt_coverage_allocation_assessment_2026-07-13.md)
- [RTN-006 reproducible profile](../discovery/sql/11_profile_rtn_006_receipt_coverage_allocation.sql)
- [ADR-003 product/unit boundary](ADR-003-ROUTINE-PRODUCT-UNITS-AND-APPLICABILITY-BOUNDARY.md)
- [ADR-004 selection/correction boundary](ADR-004-ROUTINE-STOCKTAKE-SELECTION-AND-CORRECTION-POLICY.md)
- [ADR-005 time/period boundary](ADR-005-ROUTINE-TIME-PERIOD-AND-ELIGIBILITY-SEMANTICS.md)
- Program-owner acceptance received 2026-07-13
