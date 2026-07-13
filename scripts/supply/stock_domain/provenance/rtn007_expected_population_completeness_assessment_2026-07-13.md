# RTN-007 Expected Population And Completeness Assessment

Date: 2026-07-13

Status: read-only evidence completed. The program owner accepted the bounded
HF/month obligation, declared January-2026 roster baseline, and reporting-state
model on 2026-07-13; see
[ADR-007](../decisions/ADR-007-ROUTINE-HF-MONTH-POPULATION-AND-REPORTING-STATES.md).
Due policy and HF/product applicability remain excluded. No SQL, persistent
database object, existing contract, or Superset asset was changed.

## Questions

1. Does each currently eligible `hf_msr / wh_stocktake_hf_901` target HF have
   exactly one monthly stocktake reporting obligation at HF grain, regardless
   of assignment/team access routes?
2. From what month, and under what effective-dated roster, was each HF expected
   to report?
3. When does a previous-month report become due, late, or overdue?
4. Is every HF expected to report every product, or is there an authoritative
   HF/product applicability source?
5. How should received submissions with timing, repeated-line, or competing
   evidence differ from analytically usable month-end observations?

## Reproducible Profile

- [RTN-007 expected-population/completeness profile](../discovery/sql/12_profile_rtn_007_expected_population_completeness.sql)

Execution:

```text
host: isolated local mirror
container: datarun_meta_mirror_pg18
database: datarun_meta
execution date: 2026-07-13
transaction: session TEMP tables / rollback
persistent changes: none
source stocktake submissions: 6,467
latest source submission creation: 2026-07-11 23:07:33.42187
chronology: data_submission server time and submitted business month
excluded chronology: Airbyte and transformed-event timestamps
remote validation attempt: unavailable because postgresql.lab DNS did not resolve
```

The relevant local source standing matches the previously validated remote
watermark from RTN-005/RTN-006. Counts remain dated evidence and can increase.

## Existing Candidate Is Evidence, Not Authority

The parked completeness candidate currently assumes:

- current active form/permission-eligible assignments are the denominator;
- each assignment is expected for every month from January 2026 through the
  current calendar month;
- any active root submission for the selected month counts as reported;
- every elapsed calendar month is denominator-eligible/complete; and
- no submission in an elapsed month means `missing_report`.

Those rules were deliberately reopened by the stock-domain assessment. The
candidate was built on 2026-07-04 and currently carries 6,058 additive
submissions, while source now contains 6,467 active submissions. It is stale and
does not implement ADR-004/ADR-005 report-quality/time semantics.

## Current Expected-HF Scope

Current `ref_core.target_list` standing for
`supply_hf_stocktake_reporting_scope` is structurally clean:

| evidence | count |
| --- | ---: |
| target-list rows | 1,512 |
| assignments | 1,512 |
| teams | 1,505 |
| target org units | 1,512 |
| durable current HF keys | 1,512 |
| valid identity rows | 1,461 |
| platform-code warning identities | 51 |
| unresolved identities | 0 |

Every current HF has exactly one assignment and one target org unit. Therefore,
assignment-month and HF-month counts happen to be numerically identical today.
That does not make assignment the durable business grain. Assignment and team
remain access/provenance routes; the proposed reporting obligation grain is HF
plus business month if operations confirms one report per HF/month.

The 51 platform-code warning identities can remain visible current-scope
members because each has a stable target org-unit UID/code. They must not be
silently described as fully conformed HF-master identities.

## Historical Scope Effectivity Is Unsupported

The replica contains current assignment rows, not immutable membership history.
Assignment `created_date`, `last_modified_date`, `start_day`, deletion state,
forms, and team permissions expose current platform standing but do not define
historical reporting effectivity.

Evidence:

- 1,496 current assignments were created during January 2026; later additions
  extend through June 25;
- 51 submissions select a business month before their current assignment's
  creation month;
- 27 assignments have such prior-month evidence; and
- two active submissions use assignments outside the current target list.

Back-entry can legitimately produce a selected month before platform setup, so
assignment creation time cannot be used as reporting start. Conversely, the
current roster cannot be projected backward to January merely because a parked
candidate declared January as its start.

Conclusion: current target-list scope is a credible current/as-of population
snapshot. Historical expected HF/month completeness is uncertified until one of
these exists:

1. effective-dated assignment/target-list history;
2. retained immutable monthly roster snapshots; or
3. an explicit program declaration that names the roster and effective period
   to apply retrospectively.

The program owner subsequently supplied option 3: today's 1,512-HF active
roster is the declared expected roster from January 2026. This is a program
policy baseline, not reconstructed assignment history.

### Deleted assignment routes

A focused follow-up found three deleted assignment routes:

- two target org units have active replacement assignments and therefore remain
  in current HF scope;
- one target org unit has no replacement and is no longer a current target;
- that no-replacement route retains two active historical submissions for
  December 2025 and January 2026; and
- the deleted rows have `deleted = true` but no `deleted_at`, so an exact
  removal-effective month cannot be reconstructed.

Deletion removes the route/HF from current and prospective target scope when no
active replacement exists. It does not delete or invalidate prior submissions.
Because removal effectivity is unavailable, the no-replacement HF remains
historical observed-outside-current-scope evidence rather than receiving a
fabricated expected-through-removal interval.

## Submission Received Is Not The Same As Usable Observation

All 6,467 active submissions are preserved participation evidence. ADR-005 time
treatment separates them:

| timing state | submissions |
| --- | ---: |
| after period end | 5,465 |
| final calendar day warning | 385 |
| before final day / review | 576 |
| before selected month / excluded | 9 |
| selected current business month | 26 |
| selected future business month | 6 |

Thus a reporting model needs at least two numerator concepts:

- `submission_received_as_of`: active source submission exists for HF/month;
- `time_eligible_observation_as_of`: at least one submission can represent the
  closing observation from the time dimension.

ADR-004 repeated/competing quantity treatment and product/quantity quality must
remain additional statuses. A received submission can satisfy participation
without creating a finalized stock observation.

## Current-Scope Retrospective Pressure Test

The table below applies today's 1,512-HF roster backward only as a diagnostic.
It is not certified historical completeness.

| business month | any submission | time-eligible observation | timing-issue only | no submission as of | any-submission % | time-eligible % |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| January | 691 | 691 | 0 | 821 | 45.70% | 45.70% |
| February | 685 | 680 | 5 | 827 | 45.30% | 44.97% |
| March | 693 | 661 | 32 | 819 | 45.83% | 43.72% |
| April | 1,158 | 1,066 | 92 | 354 | 76.59% | 70.50% |
| May | 971 | 845 | 126 | 541 | 64.22% | 55.89% |
| June | 699 | 594 | 105 | 813 | 46.23% | 39.29% |

These percentages demonstrate why one numerator flag is insufficient. They do
not establish that the current roster was expected in each historical month.

## Missing, Late, Pending, And Final Are Not Yet Supported

The user selects the business month whose closing balance is being reported,
normally the previous month. The current candidate instead generates the
current calendar business month and treats it as a pending expected report. At
the July 13 assessment date, 26 submissions selected July and six selected a
future month; ADR-005 treats these as in-progress/future timing evidence, not a
normal finalized reporting expectation.

Late/backfilled entry is substantial. January submissions arrived as much as
148 days after January month-end; February as much as 100 days; March as much as
90 days. No source field or accepted policy supplies a due date, grace period,
operational close, or finalization cutoff.

Safe current labels are therefore:

- `expected_scope_current_as_of` for the current roster snapshot;
- `submission_received_as_of`;
- `no_submission_as_of`;
- `received_only_timing_issue`;
- `time_eligible_observation_as_of`;
- `multiple_or_competing_submission_evidence`;
- `scope_effectivity_unknown`; and
- `due_status_not_defined`.

Do not use `missing`, `late`, `overdue`, `complete`, or `final` until roster
effectivity and reporting deadline/close policy are accepted.

## Product Applicability Remains Unsupported

All observed stocktake product codes map to the nine known product identities,
but current reports vary from zero to nine products:

| distinct products present in an observed HF/month | observed HF/months |
| ---: | ---: |
| 0 | 54 |
| 1–4 | 117 |
| 5 | 308 |
| 6 | 3,540 |
| 7 | 430 |
| 8 | 166 |
| 9 | 324 |

Observed participation varies sharply by product—for example, mRDT appears for
1,261 current-scope HFs, while artesunate appears for 268. This may reflect
applicability, stock availability, optional entry, service mix, zero-stock
omission, or reporting behavior. Observation cannot decide among them.

Conclusion:

- reporting completeness can be modeled at HF/month once expected-HF scope and
  effectivity are accepted;
- HF/product/month completeness is unsupported;
- product absence is neither zero, missing, nor inapplicable; and
- a global option list proves selectable products, not facility applicability.

## Finding Classification

| finding | classification | consequence |
| --- | --- | --- |
| Current assignment target list as current population snapshot | `F0` reusable with bounded meaning | Preserve current scope and identity warnings. |
| Assignment-month object grain | `F1` semantic/grain risk | Specify durable obligation at HF/month; current 1:1 counts happen to coincide. |
| Current roster retroactively applied from January | `F5` unsupported historical-policy decision | Use `scope_effectivity_unknown` until history or declaration exists. |
| Elapsed month automatically called complete/missing | `F1` semantic error plus `F5` deadline policy | Separate as-of participation from due/finality. |
| One `reported_flag` for all submissions | `F3` missing companion statuses | Separate received participation from observation usability. |
| Current month generated as expected closing period | `F1` period-model error | Previous-month convention and due state must be explicit. |
| HF/product completeness inferred from observed rows/global options | `F4` missing authority | Do not generate product denominator. |
| Parked materialization stale relative to source | `F2` operational freshness issue | Do not use current counts as certified current reporting. |

## Accepted RTN-007 Decisions

The program owner accepted these structural decisions on 2026-07-13:

1. Use `HF + business_month` as the reporting-obligation grain; retain
   assignment/team keys as scope and submission lineage.
2. Treat current active target-list membership as current/as-of expected scope,
   not automatically as historical scope.
3. Separate submission participation, time/quality eligibility, due status, and
   finality. Until a deadline exists, use `no_submission_as_of`, not `missing`.
4. Generate no current/future closing-period expectation merely because it is
   the current calendar month. The latest possible completed business month is
   the previous month; whether it is due remains policy-controlled.
5. Keep completeness at HF/month only. Do not generate HF/product/month
   expected rows until an applicability authority exists.
6. Preserve current-scope warning identities, out-of-scope historical
   submissions, competing submissions, and timing issues in trace/status
   surfaces.
7. Keep the current `_mvp` object parked and uncertified; any later replacement
   must be as-of-watermarked and implement ADR-004/ADR-005.

ADR-007 records all seven with the confirmed HF/month obligation and declared
January-2026 current-roster baseline. Due policy and product applicability are
explicitly parked.

## Questions For The Program Owner

### Required to certify expected HF/month scope

1. Does every HF currently targeted by an eligible `hf_msr` assignment owe one
   routine stocktake report for every business month, regardless of which team
   or user submits it?
2. Was that obligation intended to apply to the same current HF roster from
   January 2026, or should historical expectation remain unknown until an
   effective-dated roster/program declaration is available?

Program-owner answers received 2026-07-13:

- yes, one obligation per eligible target HF/business month; the HF team is the
  routine submitter, while assignment/team/user remain access and lineage; and
- yes, use today's 1,512-HF active roster as the declared expected baseline from
  January 2026. Deleted assignments are no longer current target routes; prior
  source evidence remains preserved.

### May be parked safely

3. What is the due/late/overdue rule for a previous-month stocktake? Until this
   is answered, `no_submission_as_of` remains nonjudgmental and no completeness
   percentage is certified.
4. What source defines which products each HF is expected to stock/report? Until
   answered, product completeness remains unsupported without blocking
   HF/month participation work.

## Next Step

RTN-007 is closed by ADR-007. Begin RTN-008 negative-and-gap interpretation.
RTN-008 must not consume the parked `_mvp`, call `no_submission_as_of` missing,
or infer HF/product applicability.
