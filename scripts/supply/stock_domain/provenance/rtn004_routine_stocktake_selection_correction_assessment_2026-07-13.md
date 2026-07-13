# RTN-004 Routine Stocktake Selection And Correction Assessment

Date: 2026-07-13

Status: read-only evidence completed. The program owner accepted the proposed
severity-based, nonblocking snapshot policy on 2026-07-13; recorded in ADR-004.
No SQL, database object, existing contract, or Superset asset was changed.

## Scope

This assessment independently examines:

- repeated product rows inside one routine stocktake submission;
- multiple submissions for one target HF, product, and selected month;
- whether `last_modified_date`, submission version, deletion, or another source
  field can establish correction or supersession;
- whether selected-month behavior is improving as the operational convention is
  enforced; and
- how analytics can remain useful without inventing correction truth.

It treats the current selector and its accepted-looking documentation as
standing evidence, not as authority. It does not decide physical observation
time, expected reporting population, or receipt coverage owned by later gates.

## Operational Context Supplied By The Program Owner

As of 2026-07-13, DataRun does not expose a user edit/update path for these
submissions. Two future approaches remain under consideration:

1. the original submitter edits the same submission UID and only its modified
   time changes; or
2. the original is marked through `deleted_at` and a new submission is sent.

The second approach presently has no known predecessor/successor link. The
first would expose only current state unless immutable version history is added.
Neither is accepted yet.

Some submissions selecting their creation month may be users treating the
value as an opening balance for that month. That explanation is plausible but
unvalidated. The accepted meaning remains the selected month's closing balance
under ADR-002; analytics must not move the observation to another month.

## Reproducible Evidence

Profile:

- [RTN-004 local-mirror profile](../discovery/sql/08_profile_rtn_004_stocktake_selection_correction_timeline.sql)

Execution:

```text
host: 127.0.0.1
port: 5456
database: datarun_meta
container: datarun_meta_mirror_pg18
execution date: 2026-07-13
transaction: session TEMP tables / rollback; no persistent source change
current selection built at: 2026-07-03 20:04:38.774790+00
```

PostgreSQL does not allow the required temporary CTAS operations in a
`READ ONLY` transaction. The profile therefore uses a normal transaction only
for `pg_temp` tables declared `ON COMMIT DROP`, ends with `ROLLBACK`, and makes
no persistent database change.

Counts are dated current-replica evidence. The source mirror grows
periodically. Airbyte-added fields did not affect the source-row choice or any
accepted RTN-004 decision; see the
[RTN-001 to RTN-004 dependency audit](rtn001_to_rtn004_airbyte_dependency_audit_2026-07-13.md).

## Source Correction Capability

The current source contains:

| evidence | result |
| --- | ---: |
| physical submission rows | 6,467 |
| distinct submission UIDs | 6,467 |
| duplicated UID groups | 0 |
| candidate submission history/version/audit tables | 0 |
| active submissions | 6,467 |
| deleted submissions / non-null `deleted_at` | 0 / 0 |
| submissions with version greater than 1 | 0 |
| submissions whose modified time differs from created time | 96 |
| submissions modified by someone other than the creator | 0 |

Of the 96 changed timestamps, 34 differ by under one minute, 59 by one minute
to one hour, two by one hour to one day, and one by more than seven days. Every
row remains version `1`. The profile found no earlier content, correction
reason, explicit corrected-submission UID, or deletion/replacement example.

Consequences:

- `last_modified_date` is a current-state timestamp, not correction authority;
- the source cannot reconstruct what changed in any of the 96 submissions;
- a later modified time cannot prove that a value is reviewed or correct; and
- deletion plus a same-month submission could only be called a possible
  unlinked replacement unless upstream supplies explicit lineage.

Primary classification: `F4` missing source fact for auditable correction
lineage, plus `F5` for the future upstream correction representation.

## Repeated Product Rows Inside One Submission

The fresh source contains 39,047 active detail rows and 36,217
submission/product snapshots.

| shape | snapshots | submissions | rows | current summed quantity | minimum single-row comparison | sum minus minimum row |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| one product row | 34,033 | 5,813 | 34,033 | 2,159,414 | 2,159,414 | 0 |
| repeated rows, identical quantities | 1,897 | 966 | 4,344 | 187,148 | 86,545 | 100,603 |
| repeated rows, different quantities | 287 | 222 | 670 | 36,443 | 7,280 | 29,163 |

The current selector sums rows for the same product inside a submission. The
largest submission contains 13 rows for one product; the largest single
sum-versus-one-row difference is 2,440.

Under ADR-002, the value is one product closing balance for one target HF and
selected month. The form has no accepted batch, lot, location, or other grain
that would make repeated rows additive. Summing them is therefore unsupported,
not a conservative ambiguity treatment.

Classification: `F2` narrow defect in the current duplicate aggregation rule.
The assessment does not patch it; an accepted replacement policy and impact
replay are required first.

## Multiple Submission UIDs For One HF/Product/Month

Fresh candidate groups have these shapes:

| shape | HF/product/month groups |
| --- | ---: |
| one clean submission candidate | 25,172 |
| one candidate containing repeated product rows | 1,440 |
| multiple submissions with the same aggregate quantity | 2,759 |
| multiple submissions with different aggregate quantities | 1,043 |

No competing group contains multiple creators. This consistency can reflect
workflow assignment, but it does not prove that later submissions correct
earlier ones.

Competition is not confined to rapid double-click-like behavior:

| first-to-last creation span | groups | same quantity | different quantity |
| --- | ---: | ---: | ---: |
| under 1 minute | 904 | 733 | 171 |
| 1 minute to 1 hour | 1,025 | 802 | 223 |
| 1 hour to 1 day | 451 | 330 | 121 |
| 1 to 7 days | 587 | 410 | 177 |
| over 7 days | 835 | 484 | 351 |

The longest span is 119 days. These rows can include duplicate submission,
correction intent, selected-month error, or legitimate backfill; source facts
cannot distinguish them.

The current modified-time selector chooses a candidate for all 30,414 fresh
HF/product/month groups, including 1,043 groups with competing quantities and
1,733 selected candidates containing repeated product rows. Created-time and
modified-time ordering disagree in only 12 groups. Determinism is useful for
presentation, but neither ordering creates correction truth.

Classification: `F1` where the current result is described as correction,
reconciliation, or accepted truth; `F5` for precedence among differing
candidates; and `F3` for a companion quality/review surface.

## Convention Timeline

The user reports that the previous-month closing convention is being enforced
gradually. The source trend is consistent with that account:

| submission month / template version | submissions | previous month | creation month | older month | future month |
| --- | ---: | ---: | ---: | ---: | ---: |
| 2026-01 / v1 | 9 | 0 | 9 | 0 | 0 |
| 2026-02 / v1 | 162 | 137 | 22 | 1 | 2 |
| 2026-02 / v2 | 227 | 199 | 20 | 6 | 2 |
| 2026-03 / v2 | 515 | 328 | 92 | 95 | 0 |
| 2026-04 / v2 | 114 | 85 | 1 | 28 | 0 |
| 2026-04 / v3 | 608 | 250 | 286 | 71 | 1 |
| 2026-05 / v3 | 2,419 | 1,191 | 50 | 1,174 | 4 |
| 2026-05 / v4 | 349 | 117 | 212 | 16 | 4 |
| 2026-06 / v4 | 1,345 | 1,017 | 269 | 55 | 4 |
| 2026-07 / v4 | 719 | 624 | 24 | 71 | 0 |

For version 4, previous-month selection rises from 75.61% in June to 86.79%
in July, while creation-month selection falls from 269 to 24 submissions.
This is a useful quality trend, not proof that every creation-month selection
is an opening-balance mistake. A month-end submission may legitimately select
the month being closed, and an older month may be a backfill or correction.

Repeated-product-row submissions remain material in version 4 (19.47% in July
versus 21.34% in June). The month convention improving does not resolve the
separate repeated-row defect.

## Proposed Severity-Based Policy

This policy deliberately separates source preservation, a provisional
monitoring value, and finalized analytical eligibility.

| condition | severity | proposed monitoring treatment | finalized arithmetic |
| --- | --- | --- | --- |
| one row, one submission | clear | use recorded quantity | eligible subject to later gates |
| repeated rows with identical quantities inside one submission | warning | use the identical value once; retain every source event ID | eligible with duplicate warning |
| repeated rows with different quantities inside one submission | high | show all candidates; no submission-level quantity | excluded; review required |
| multiple submissions, same defensible candidate quantity | warning | use one deterministic representative for compact display; retain every UID | value may be eligible with competition warning |
| multiple submissions, different candidate quantities | high | latest-created candidate may be displayed only as provisional, alongside all candidates and warning | excluded; review required |
| selected future month | high | preserve and flag | excluded |
| selected creation month or older month | contextual | preserve accepted selected-month meaning; add timing/convention status | do not shift month automatically |
| deleted row with a new same-grain row but no link | high | label `possible_replacement_unlinked` | do not infer supersession |

For compact monitoring, `created_date DESC, submission_uid DESC` is proposed as
the deterministic representative order. It says only which active submission
was created last. It must not be named `corrected`, `accepted`, `authoritative`,
or `reconciled`.

The future semantic surface should expose at least:

- all contributing submission UIDs and detail event IDs;
- candidate and distinct-quantity counts;
- first/last creation and modification timestamps;
- selected-month relation;
- `clear`, `warning`, `review_required`, and `excluded` status;
- `provisional_monitoring` versus `finalized_eligible` purpose; and
- an explicit reason code for every warning or exclusion.

This lets routine monitoring continue for most groups without allowing
ambiguous values into apparent consumption, discrepancy, reconciliation, or
other finalized arithmetic.

## Required Upstream Correction Contract

The preferred future user experience may safely edit the same submission UID,
but analytics needs immutable history behind that current-state behavior. At a
minimum, an accepted correction model should retain:

- stable submission UID and immutable version/revision identifier;
- before/after values or an immutable prior version;
- corrected detail/event identity;
- correction actor, event time, reason, and effective business period;
- status distinguishing draft, submitted, reviewed, accepted, and rejected as
  applicable; and
- explicit predecessor/successor UID if replacement creates a new submission.

`last_modified_date` alone is insufficient. Deletion plus resubmission without
an explicit link is also insufficient. Analytics should not infer a link from
same submitter, HF, product, month, or time proximity.

## Current Implementation Disposition

- Preserve the existing materialization as standing investigative evidence.
- Do not certify its duplicate sums or differing-candidate selections.
- Do not mutate it during RTN-004 assessment.
- After the proposed policy is accepted, specify a narrow contract/build/check
  change and replay downstream impact before publication.
- Continue preserving primaquine raw stocktake observations; ADR-003's
  primaquine exclusion applies to unit-dependent cross-context effects, not to
  source retention or this snapshot-quality assessment.

Fresh profiling produced 30,414 candidate groups versus 28,364 in the current
materialization, a difference of 2,050. That is expected growth/readiness
evidence from a current source snapshot versus an older materialization, not by
itself a selector defect.

## Accepted Decision

The program owner accepted these recommended business policies on 2026-07-13:

1. **Identical repeated rows:** accept one identical quantity with a warning,
   rather than summing or blocking the group.
2. **Different rows inside one submission:** expose all values and exclude the
   snapshot from finalized arithmetic until review, rather than choosing or
   summing a value.
3. **Different quantities across submission UIDs:** allow latest-created only
   as a visibly provisional monitoring candidate and exclude it from finalized
   arithmetic until review.

The accepted complete decision also includes the same-quantity, timing, future
month, unlinked replacement, status, and trace treatments in the proposed
policy table above. See
[ADR-004](../decisions/ADR-004-ROUTINE-STOCKTAKE-SELECTION-AND-CORRECTION-POLICY.md).

## Next Step

RTN-004 is closed. Begin the read-only RTN-005 time/period assessment.
Implementation remains a later bounded task; acceptance of this policy does
not authorize a database change.
