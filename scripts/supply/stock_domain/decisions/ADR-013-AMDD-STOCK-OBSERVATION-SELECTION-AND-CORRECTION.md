# ADR-013: Accept AMDD Stock Observation, Selection, And Correction Semantics

Date: 2026-07-14

Status: accepted by the program owner after AMDD-006 independent local-mirror
profiling, direct confirmation of the stocktake date convention, and review of
the six bounded treatments. This ADR authorizes no physical implementation.

## Context

AMDD-006 preserved 1,217 active `wh_stocktake_901` submissions and 7,577
repeat details. The accepted holder reconstruction classifies 1,173
submissions as target-holder context and 44 as store context; 22 target-holder
submissions have no repeat detail.

The form provides no batch, shelf, sublocation, owner, or other additive
subgrain. Forty-six submission/product candidates repeat one identical value,
while ten contain differing repeated values. Across submissions, the source
contains both repeated dates and multiple dates at campaign, holder-context,
product, and comparison-unit grain.

The program owner confirmed the operational convention that
`wh_stocktake_901.DateOnly`, labelled `تاريخ الحركة`, is the effective date on
which the reported stock quantity was counted or observed. This is a
campaign-scoped observation date, not a routine month or a platform timestamp.

The source mirror contains no immutable revision history. Transformed
event/tall timestamps are replay/transformation metadata. The older physical
selector includes transformed event time as a fallback ordering expression,
but a read-only comparison showed that removing it changes zero of 7,242
current groups under each of its source-date, modified-time, and created-time
orderings.

## Decision

1. Preserve the source-detail grain and form a submission-level product
   observation candidate only at campaign/activity + accepted holder context
   + product identity + comparison unit or unresolved submitted unit +
   submission UID. Keep no-detail submissions as status evidence; do not turn
   them into zero observations.
2. For repeated product/unit rows inside one submission, expose one logical
   quantity when every repeated value is identical, retain every detail, and
   attach a duplicate warning. When repeated values differ, retain every
   detail, classify the candidate review-required, and expose no authoritative
   candidate quantity.
3. Preserve every competing submission. Treat different effective stock-count
   dates as distinct observations. A separately named latest-reported
   observation projection may choose the greatest eligible effective
   observation date while retaining earlier evidence; it does not make the
   earlier rows corrections, establish campaign-final truth, or establish the
   cleanup/opening boundary.
4. At campaign + holder context + product + comparison-unit grain, same-date
   and same-quantity submissions may share one logical reported value with a
   deterministic display representative and complete trace. Same-date and
   different-quantity submissions remain unresolved competition with no
   authoritative selected quantity.
5. Treat submission-created and submission-modified times as platform timing
   only. They or a stable UID may order equivalent rows for deterministic
   presentation but never establish correction or supersession. Exclude
   transformed event/tall timestamps from grouping, business ordering,
   tie-breaking, and correction meaning.
6. Keep the current selected surfaces investigative. Carry their bounded
   grain, repeated-row aggregation, holder-context, time, and unit divergences
   into the planned contract and thin-slice stages rather than patching them
   during the read-only assessment.

## Consequences

- AMDD-006 closes.
- AMDD stocktake observations are campaign-scoped; no routine monthly grain or
  periodicity is introduced.
- A latest-reported projection is supported only as a dated observation
  projection with eligibility/status, not as an official campaign closing,
  reset, or opening balance.
- Current source evidence cannot support correction or supersession claims.
  Same-date quantity conflicts and differing repeated details remain explicit.
- Removing transformed event time is a required later selector-contract
  correction, although it changes no current selected result.
- No SQL object, source row, existing contract, accountability calculation, or
  consumer surface is changed by this decision.
- AMDD-007 becomes the next bounded read-only pass: movement sides, effective
  time, and source coverage.

## Evidence

- [AMDD-006 assessment](../provenance/amdd006_observation_selection_correction_assessment_2026-07-14.md)
- [AMDD-006 reproducible profile](../discovery/sql/19_profile_amdd_006_observation_selection_correction.sql)
- [AMDD holder/counterparty decision](ADR-011-AMDD-HOLDER-COUNTERPARTY-IDENTITY-AND-ROLE.md)
- [AMDD product/quantity/UOM decision](ADR-012-AMDD-PRODUCT-QUANTITY-AND-UOM-READINESS.md)
- Program-owner date-convention confirmation and treatment acceptance received
  2026-07-14
