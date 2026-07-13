# ADR-004: Accept Routine Stocktake Selection And Correction Policy

Date: 2026-07-13

Status: accepted by the program owner from RTN-004 evidence and the proposed
severity-based policy. This decision defines analytical treatment; it does not
authorize an implementation or claim that DataRun currently records correction
lineage.

## Context

RTN-004 found two separate problems in the current routine stocktake selector:

1. repeated product rows inside one submission are summed even though the
   accepted fact is one closing balance and no additive batch/lot subgrain
   exists; and
2. a latest-modified submission is selected even when multiple UIDs contain
   different quantities, although the source supplies no correction or
   supersession authority.

The local mirror contains no submission history/audit table, no version greater
than one, no deleted stocktake example, and no explicit predecessor/successor
link at the recorded watermark. A changed `last_modified_date` exposes current
state only and cannot reconstruct earlier content or prove review.

The program owner confirmed the full recommended policy on 2026-07-13.

## Decision

Separate immutable source evidence, provisional monitoring selection, and
finalized analytical eligibility.

### Candidate treatment

| condition | monitoring treatment | finalized analytical treatment |
| --- | --- | --- |
| one product row in one submission | use the recorded quantity | eligible subject to later time, receipt, population, and gap gates |
| repeated rows with identical quantities inside one submission | use the identical quantity once; retain all event IDs and emit a warning | eligible with duplicate warning |
| repeated rows with different quantities inside one submission | expose every candidate; do not create a submission-level quantity | excluded; operational review required |
| multiple submission UIDs with the same defensible candidate quantity | choose one deterministic representative for compact display; retain all UIDs and emit a warning | the stable quantity may be eligible with competition warning |
| multiple submission UIDs with different candidate quantities | latest-created may appear only as a visibly provisional candidate alongside all alternatives | excluded; operational review required |
| selected future month | preserve and flag | excluded |
| selected creation month or older month | preserve the selected-month closing-balance meaning and timing status | never shift the month automatically |
| deleted row plus a new same-grain row without an explicit link | label as `possible_replacement_unlinked` | do not infer supersession |

For compact monitoring only, use:

```text
created_date DESC, submission_uid DESC
```

This is a deterministic presentation order, not a statement that the selected
row is corrected, reviewed, accepted, authoritative, or reconciled.

### Required status and trace

Any later semantic surface implementing this policy must preserve:

- all contributing submission UIDs and detail event IDs;
- candidate, repeated-row, and distinct-quantity counts;
- first/last creation and modification timestamps;
- selected-month relationship;
- reason codes for every warning, review requirement, and exclusion;
- a quality status such as `clear`, `warning`, `review_required`, or
  `excluded`; and
- a purpose status distinguishing `provisional_monitoring` from
  `finalized_eligible`.

No ambiguous value may enter finalized apparent consumption, discrepancy,
reconciliation, or stock-position arithmetic merely because a deterministic
representative can be displayed.

## Correction And Supersession Boundary

The source currently has no accepted correction path. Until one exists:

- do not use `last_modified_date` as correction precedence;
- do not infer correction from same creator, time proximity, holder, product,
  or selected month;
- do not infer replacement from deletion plus resubmission; and
- retain every submission as source evidence.

A future same-UID editing experience is acceptable only if upstream preserves
immutable revision history sufficient to recover prior content, actor, event
time, reason, and effective period. A future delete-and-resubmit experience
must add an explicit predecessor/successor relationship. Either representation
requires a separately accepted upstream and analytical contract.

## Defect And Companion-Surface Classification

- Summing repeated product rows is accepted as an `F2` narrow defect.
- Describing a deterministic latest selection as corrected or reconciled truth
  is an `F1` semantic/documentation error.
- Quality/review output is an `F3` missing companion surface.
- Auditable correction lineage is an `F4` missing source fact.
- The future upstream correction mechanism remains an `F5` decision, but it
  does not block routine reassessment under this policy.

## Consequences

1. RTN-004 closes.
2. The current selector remains investigative and uncertified for duplicate
   sums and competing different-quantity candidates.
3. This ADR does not authorize SQL, database, contract, or Superset changes.
4. A later bounded correction task must specify the replacement contract,
   assess downstream impact, replay invariants, and reconcile before/after
   results.
5. RTN-005 time/period semantics becomes the next active read-only assessment.
6. Primaquine raw stocktake evidence remains in scope; ADR-003 excludes only
   unit-dependent cross-context effects.

## Evidence

- [RTN-004 assessment](../provenance/rtn004_routine_stocktake_selection_correction_assessment_2026-07-13.md)
- [RTN-004 reproducible profile](../discovery/sql/08_profile_rtn_004_stocktake_selection_correction_timeline.sql)
- Program-owner acceptance received 2026-07-13
