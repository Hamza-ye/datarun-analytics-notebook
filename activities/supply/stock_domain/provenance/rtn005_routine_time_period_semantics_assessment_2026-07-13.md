# RTN-005 Routine Time And Period Semantics Assessment

Date: 2026-07-13

Status: read-only evidence completed. The program owner accepted the bounded
routine time vocabulary and period-eligibility policy on 2026-07-13; see
[ADR-005](../decisions/ADR-005-ROUTINE-TIME-PERIOD-AND-ELIGIBILITY-SEMANTICS.md).
No SQL, database object, existing contract, or Superset asset was changed.

Pre-acceptance campaign-leakage and quantity-quality review is complete in the
[RTN-005 timing-quality assessment](rtn005_timing_issue_quantity_quality_assessment_2026-07-13.md).
It found no campaign leakage and no cohort-level testing/training pattern.

## Scope

This assessment distinguishes:

- stocktake business/reporting month and conceptual month end;
- receipt recorded movement date;
- unknown physical observation time;
- platform submission-created and last-modified timestamps;
- root-event processing timestamps;
- calendar progression versus analytical finality;
- late and pre-close submissions;
- materialization build time and changing historical evidence; and
- what can and cannot be reproduced historically as of a cutoff.

It does not set a reporting SLA/grace period, expected population, receipt
coverage, correction workflow, or consumer definition of current stock. Those
remain under RTN-006, RTN-007, COR-002, OPS-001, and POS-001.

Every receipt finding in this assessment is restricted to the routine activity
and template pair:

```text
OKP7MWeEEZe / malariaunits_hfs
z0xxGWenaov / hf_receipt_902
```

The same `hf_receipt_902` template UID/code is reused by the
`JD0PHjVL1r5 / amdd202601` campaign. Those 1,414 AMDD submissions have separate
campaign semantics and are not part of the 76 routine receipts profiled here.

## Replica Topology And Evidence Boundary

The program owner clarified the current topology on 2026-07-13:

```text
operational DataRun database
-> periodic Airbyte synchronization
-> remote datarun_meta public schema (automatic)
-> remote datarun_meta pivot schema (manual and sometimes stale)
-> Superset reads remote datarun_meta
-> isolated local database mirrors remote datarun_meta
```

Airbyte-added columns do not exist in the operational database. They are not
submission, movement, correction, effective-time, or business-time evidence.
RTN-005 conclusions therefore do not use `_airbyte_*` values. The `pivot`
schema is also not used; it can lag the automatically synchronized `public`
schema.

The program owner also confirmed that `public.events` and
`public.tall_canonical` are transformed representations of
`public.data_submission`. Their event creation/update timestamps can reflect a
recent transformation replay or backfill. `data_submission.created_date` and
`data_submission.last_modified_date` are the server-recorded submission
creation and modification times.

The assessment uses current `public` source rows mirrored into the local
database, operational platform columns such as `created_date`, versioned form
metadata, and current analytics materialization timestamps.

The retrospective [RTN-001 through RTN-004 dependency audit](rtn001_to_rtn004_airbyte_dependency_audit_2026-07-13.md)
found no accepted earlier decision dependent on Airbyte metadata and removed
the prior diagnostic uses.

## Reproducible Evidence

Profile:

- [RTN-005 local-mirror profile](../discovery/sql/09_profile_rtn_005_routine_time_period_semantics.sql)

Execution:

```text
host: 127.0.0.1
port: 5456
database: datarun_meta
container: datarun_meta_mirror_pg18
execution date: 2026-07-13
database session timezone: Etc/UTC
transaction: session TEMP tables / rollback; no persistent source change
snapshot selection built at: 2026-07-03 20:04:38.774790+00
movement handoff built at: 2026-07-03 20:15:59.794857+00
period inference built at: 2026-07-03 20:23:13.542146+00
latest receipt platform-created time: 2026-06-30 08:03:38.436324
latest stocktake platform-created time: 2026-07-11 23:07:33.421870
```

PostgreSQL does not allow temporary CTAS in a `READ ONLY` transaction. The
profile uses a normal transaction only for `pg_temp` tables declared
`ON COMMIT DROP`, ends with `ROLLBACK`, and changes no persistent object.

Counts are a current local-mirror snapshot, not a frozen operational history.

## Supported Business-Time Meanings

### Routine stocktake

Versioned form metadata shows:

| versions | date field | UI appearance | quantity label |
| --- | --- | --- | --- |
| v1 | `تاريخ الحركة` / movement date | entered date | quantity |
| v2-v3 | `تاريخ الحركة` / movement date | month selector | quantity |
| v4 | `الشهر` / month | month selector | `الرصيد نهاية الشهر` / month-end balance |

This corroborates ADR-002 and the program owner's operational explanation.
The controlled meaning is:

- `business_month`: the selected reporting month;
- conceptual balance time: closing balance for that calendar month;
- stored first-of-month date in month-selector versions: normalized month key;
- source-entered v1 date: retained evidence used to derive the selected month;
  and
- physical count/observation timestamp: unknown.

Neither the first day stored by current versions nor submission-created time is
the physical count timestamp.

### Routine receipt

All ten receipt template versions label `DateOnly` as `تاريخ الحركة`
(`movement date`). All 76 current receipt submissions use version 10:

| submission relation to recorded movement date | submissions |
| --- | ---: |
| same date | 24 |
| 1-7 days after | 40 |
| 8-30 days after | 9 |
| 31-90 days after | 3 |
| recorded movement date after submission | 0 |

The evidence supports treating the field as the **recorded movement-effective
date** for the issuer-entered receipt. It remains a submitted business date,
not independent proof of physical delivery or recipient acknowledgment.
Whether and how receipt movements are allocated to stocktake periods remains
RTN-006.

## Platform Timestamp Findings

Operational server timestamps in `data_submission` and transformation
timestamps in `events` are stored as `timestamp without time zone`. The local
database session runs in UTC, but the stored values do not identify their own
originating timezone. Exact local-day cutoffs cannot be certified until the
server timestamp convention is confirmed.

The current 76 receipt and 6,467 stocktake submissions have populated business
date, created, modified, entry-start, entry-finish, and root-event-created
fields. Ordering is not clean enough to treat every timestamp as the same
business event:

- 65 stocktakes have `created_date` before `finished_entry_time`;
- 12 stocktakes have root-event creation before entry start;
- transformed root-event creation is after submission modification for all 76
  receipts and 6,428 stocktakes; and
- 186 stocktakes and three receipts have transformed root-event creation more
  than one day after submission creation, with maxima above ten days.

Therefore:

- `data_submission.created_date` is platform submission-created metadata;
- `last_modified_date` is current-state modification metadata, not correction
  effective time or correction authority under ADR-004;
- entry start/finish describe platform interaction timing but do not establish
  the business observation time; and
- root-event creation/update is transformation replay/backfill metadata, not a
  stocktake, movement, authoritative submission, or operational event time.

This independently supports ADR-004's removal of root-event and modified time
from correction precedence.

The current legacy selector still contains transformed root-event creation as
a secondary tie-breaker after `data_submission.last_modified_date`. A
sensitivity check over its 28,364 materialized candidate groups found:

- zero groups where transformed event time changes the selected UID compared
  with using submission-created time as the secondary key;
- zero groups with a top modified-time tie that transformed event time could
  break; and
- 12 groups where the legacy modified-time ordering differs from ADR-004's
  submission-created ordering.

Therefore replay/backfill time has no measured selection impact in the current
materialized slice. It remains semantically unsuitable and must not survive in
the later ADR-004 implementation.

## Stocktake Timing Relative To Claimed Month End

Submission-level evidence:

| timing relative to selected period | submissions |
| --- | ---: |
| before selected month began | 17 |
| during selected month before final calendar day | 600 |
| on final calendar day | 385 |
| 0-7 days after period end | 2,456 |
| 8-30 days after period end | 1,560 |
| 31-60 days after period end | 586 |
| 61-90 days after period end | 525 |
| over 90 days after period end | 338 |

The longest post-period delay is approximately 565 days. The latest-created
provisional group impact under ADR-004 is:

| timing | HF/product/month groups |
| --- | ---: |
| before selected month | 50 |
| during month before final day | 2,306 |
| on final day | 1,832 |
| 0-7 days after end | 11,296 |
| 8-30 days after end | 6,719 |
| 31-60 days after end | 3,342 |
| 61-90 days after end | 2,582 |
| over 90 days after end | 2,287 |

Interpretation:

- the 17 before-month submissions are future-month selections already excluded
  by ADR-004;
- an entry made before the final calendar day cannot literally report an
  already observed month-end closing balance and needs review;
- a final-day entry can represent an operational end-of-day count, but physical
  count time is unavailable, so it needs a timing warning; and
- a submission after period end may be late but is not wrong solely because it
  was late.

Do not automatically shift, discard, or rewrite the selected business month.
Timing status qualifies the evidence; operational review/correction supplies
any later resolution.

## Calendar Elapsed Is Not Data Finality

Current SQL assigns:

```text
open   when business_month >= the build's current calendar month
closed when business_month <  the build's current calendar month
```

This rule has three limitations:

1. `closed` says only that the calendar month has elapsed; it does not mean all
   submissions arrived, ambiguities were reviewed, or the value is frozen.
2. `open` combines the current month with invalid future selections. The
   current snapshot/handoff contains 82 such rows extending through December
   2027.
3. Because the value is stored at build time, it becomes stale after a month
   boundary unless the materialization is rebuilt.

No stored-state mismatch exists on 2026-07-13 because all three current
materializations were built in July. That is incidental, not an invariant.

More importantly, using operational `created_date` only:

- 376 stocktake submissions were created after the current selector build;
- 361 of them concern business months already elapsed when the selector was
  built; and
- recognized product evidence from 343 post-build submissions affects 1,869
  HF/product/month candidate groups, including 1,794 already-elapsed groups.

Historical calendar periods therefore continue to change as late/backfilled
submissions are made. Current wording such as “finalized inference” based only
on `period_state = 'closed'` overclaims finality.

Classification:

- `F1` terminology/semantic correction: distinguish calendar state from data
  finality;
- `F2` later narrow correction: future periods must not share current-period
  eligibility under ADR-004; and
- `F3` companion need: explicit timing, freshness, and finality statuses.

## Historical As-Of Limitation

Current source state has one row per submission UID, no source history/audit
table, no version greater than one, and no deleted example. Ninety-six
stocktakes have a modified timestamp different from created time, but their
prior content is not available.

Consequently:

- a current-state query filtered to `created_date <= cutoff` is not a true
  historical as-of reconstruction when an included submission was edited
  later;
- drop/rebuild materializations expose their current build result but do not
  retain prior dataset states; and
- a truthful historical as-of product requires immutable source revisions or
  retained immutable analytical snapshots with declared source state.

Until then, a result may state its **dataset build time** and current mirrored
source context. It must not claim “what DataRun showed at historical cutoff X.”

## Proposed Routine Time Policy

### Controlled time fields

| field/concept | proposed meaning | prohibited implication |
| --- | --- | --- |
| `business_month` | selected stocktake reporting month | physical count date or submission date |
| `business_period_end` | conceptual month-end boundary for the closing balance | observed timestamp |
| receipt `business_date` | submitted recorded movement-effective date | independently verified delivery time |
| `submission_created_at` | platform submission-created timestamp | stock movement/count time |
| `submission_modified_at` | current-state platform modification timestamp | accepted correction/effective time |
| root-event timestamps | transformation replay/backfill metadata | business, submission, or correction precedence |
| `materialized_at` | analytics build time | source completeness or data finality |

### Separate statuses

Replace ambiguous open/closed semantics in the future model with independent
dimensions:

1. `period_calendar_state`
   - `future_period`
   - `in_progress`
   - `elapsed`
2. `submission_timing_status`
   - `before_selected_period`
   - `during_period_before_final_day`
   - `on_final_calendar_day`
   - `after_period_end`, with latency days/bucket
3. `analytical_time_eligibility`
   - `provisional`
   - `eligible_with_warning`
   - `review_required`
   - `excluded`
4. `data_finality_status`
   - remain `not_defined` until reporting SLA, expected population, correction,
     and refresh policy are accepted.

Proposed treatment:

| condition | time eligibility |
| --- | --- |
| future selected period / submitted before selected month | excluded under ADR-004 |
| submitted during selected month before final day | provisional, review required, excluded from finalized arithmetic |
| submitted on final calendar day | eligible with timing warning after the month elapses |
| submitted after period end | eligible from time perspective with explicit latency; other ADR-004 and later-gate rules still apply |
| elapsed calendar month | calculation may be eligible, but never call the data frozen/final solely from calendar state |

No numeric reporting grace period is proposed. Evidence shows substantial
0-7, 8-30, 31-90, and over-90-day behavior, but frequency cannot define the
business deadline. OPS-001/RTN-007 require an operational decision before a
lateness SLA or finalization cutoff is certified.

## Accepted RTN-005 Decisions

The program owner accepted these bounded meanings on 2026-07-13:

1. For `malariaunits_hfs / hf_receipt_902` only, treat receipt `DateOnly` as the
   submitted recorded movement-effective date without claiming independent
   physical delivery confirmation or importing AMDD campaign semantics.
2. Replace future-model `open/closed` meaning with separate calendar,
   submission-timing, analytical-eligibility, and not-yet-defined finality
   statuses.
3. Apply the pre-close/final-day/post-close eligibility treatments above.
4. Accept that true historical as-of reconstruction is unsupported until
   immutable source revisions or retained analytical snapshots exist.

All four are recorded in ADR-005. They unblock the remaining routine review
without inventing a reporting deadline or freezing late evidence.

## Questions That Can Wait

- What timezone do operational `timestamp without time zone` fields represent?
  Until answered, do not certify exact local-time deadlines; month-level
  business dates remain usable.
- What reporting grace period or operational close process should define late,
  overdue, reviewed, and frozen? Route to RTN-007/OPS-001.
- What correction representation should supply correction-effective time?
  Route to COR-002 under ADR-004.

## Next Step

RTN-005 is closed by ADR-005. Begin read-only RTN-006 receipt
coverage/allocation. Implementation remains a later bounded task.
