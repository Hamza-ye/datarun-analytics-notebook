# ADR-005: Accept Routine Time, Period, And Eligibility Semantics

Date: 2026-07-13

Status: accepted by the program owner after RTN-005 evidence and the bounded
campaign-leakage/quantity-quality audit. This decision defines semantic
treatment; it does not authorize implementation or certify current outputs.

## Context

Routine stocktake records a selected business month representing target-HF
closing balance for that month. The source does not record the physical count
timestamp. Submission creation can occur before, on, or long after the claimed
month-end, and elapsed periods can gain later/backfilled evidence on rebuild.

The existing `closed` label describes calendar position only. It cannot prove
reporting completeness, review, correction, immutability, or data finality.
True historical source state also cannot be reconstructed because retained
immutable source revisions or analytical snapshots are not currently
available.

RTN-005 proved that campaign rows did not enter the routine profile. The same
receipt template is reused across activities, but exact activity/template
identity excludes AMDD. Timing-issue stocktake quantities are broadly
operationally plausible and do not show a cohort-level testing/training
pattern. Plausible quantities nevertheless do not resolve incompatible or
unknown timing.

The program owner accepted all four recommendations on 2026-07-13.

## Decision

### Routine receipt movement date

For `malariaunits_hfs / hf_receipt_902` only, treat receipt `DateOnly` as the
submitted recorded movement-effective date.

- It is MU-entered movement evidence recorded on the target HF's behalf.
- It is not independent HF acknowledgement or physical delivery confirmation.
- It gives no routine meaning to AMDD or warehouse-movement uses of the same
  template.
- Absence of a receipt remains absence of recorded receipt evidence, not proof
  that no delivery occurred.

### Independent time and data statuses

Future contracts must separate:

1. calendar state: `future`, `in_progress`, or `elapsed`;
2. submission timing: before-period, pre-close, final-day, or post-close with
   explicit latency;
3. analytical eligibility: provisional, warning, review required, excluded,
   or eligible subject to other gates; and
4. data finality, which remains undefined until completeness, correction,
   refresh, SLA, and operational close rules are accepted.

No single `open/closed` field may represent all four concepts.

### Stocktake timing treatment

| submission relationship to selected month | accepted treatment |
| --- | --- |
| created before selected month begins | preserve and flag; exclude from finalized arithmetic; never shift month automatically |
| created during selected month before final day | provisional and review required; exclude from finalized month-end arithmetic |
| created on final calendar day | eligible from the time dimension after month elapses, with timing warning because physical count time is unknown |
| created after period end | eligible from the time dimension with explicit latency; ADR-004 and later completeness/receipt/gap gates still apply |

No numeric grace period or finalization cutoff is inferred from observed
submission frequency.

### Historical as-of limitation

True historical “what DataRun showed at cutoff X” reconstruction is currently
unsupported. Consumer outputs may state source/build watermarks and current
source standing. They must not claim historical source state unless immutable
source revisions or retained immutable analytical snapshots are introduced.

## Timestamp Boundary

- `data_submission.created_date` and `last_modified_date` are server-recorded
  submission timestamps, subject to the still-unconfirmed originating timezone
  convention.
- Airbyte metadata is replica/sync metadata, not domain time.
- `events` and `tall_canonical` are transformed outputs; transformed event
  creation/modification can represent replay or backfill and is not business,
  observation, movement, submission, or correction-effective time.

## Consequences

1. RTN-005 closes and RTN-006 receipt coverage/allocation becomes active.
2. Existing SQL, materialized objects, and Superset assets remain investigative;
   this ADR authorizes no mutation.
3. Later contract design must expose independent statuses and full timing/source
   trace rather than silently dropping timing-problem rows.
4. Late evidence may change an elapsed period on rebuild and must remain
   visible with latency.
5. Reporting grace period, exact operational timezone, correction-effective
   time, completeness, and finality remain separately gated and nonblocking.

## Evidence

- [RTN-005 time/period assessment](../provenance/rtn005_routine_time_period_semantics_assessment_2026-07-13.md)
- [RTN-005 timing-quality and campaign-leakage assessment](../provenance/rtn005_timing_issue_quantity_quality_assessment_2026-07-13.md)
- [RTN-005 time profile](../discovery/sql/09_profile_rtn_005_routine_time_period_semantics.sql)
- [RTN-005 timing-quality profile](../discovery/sql/10_profile_rtn_005_timing_issue_quantity_quality.sql)
- Program-owner acceptance received 2026-07-13
