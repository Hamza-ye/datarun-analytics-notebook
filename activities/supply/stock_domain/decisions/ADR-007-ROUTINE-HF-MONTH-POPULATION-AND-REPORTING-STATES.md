# ADR-007: Accept Routine HF-Month Population And Reporting States

Date: 2026-07-13

Status: accepted by the program owner after RTN-007 source profiling and the
deleted-assignment follow-up, then narrowed for reporting coverage on
2026-07-14. Reporting due/late policy and selective-product applicability
remain excluded. The parked `_mvp` object remains uncertified.

## Context

Routine stocktake reporting uses `hf_msr / wh_stocktake_hf_901`. Current
eligible scope contains 1,512 assignment routes mapping one-to-one to 1,512
target HFs. The program owner confirmed that every eligible target HF owes one
routine stocktake report for each business month. The HF team submits it;
assignment, team, and user identify access and lineage rather than separate
reporting obligations.

The source has no immutable assignment-membership history. The program owner
therefore supplied an explicit retrospective policy declaration: today's
1,512-HF active roster is the expected baseline from January 2026.

Three deleted assignment routes exist. Two target org units have active
replacement assignments. One has no replacement and is no longer a current
target, but retains two historical submissions. No deleted route has a populated
`deleted_at`, so exact removal-month effectivity cannot be reconstructed.

Observed submission participation and usable closing observations differ. For
June 2026, 699 baseline HFs have a submission as of 2026-07-13, while 594 have a
time-eligible observation and 105 have timing-issue evidence only. No accepted
due date/grace rule or HF/product applicability authority exists.

## Decision

### Reporting-obligation grain

The routine stocktake reporting obligation grain is:

```text
target HF + business month
```

- Expect exactly one obligation per eligible target HF/month.
- Multiple assignment/team/user routes do not create multiple obligations.
- Multiple submissions remain competing/repeated evidence for one obligation.
- Preserve assignment, HF team, submitting user, and submission keys as scope
  and source lineage.

### Declared retrospective population

Accept today's 1,512-HF active eligible roster as the program-declared expected
baseline for business months beginning January 2026.

This is a declared policy baseline, not reconstructed historical platform
membership. Outputs must identify the roster snapshot/declaration version and
as-of date.

For assignment transitions:

- an active eligible assignment route places its HF in current scope;
- a deleted route with an active replacement does not remove the HF;
- a deleted route without an active replacement is outside current and
  prospective scope;
- deletion never erases historical submissions; and
- without a deletion effective timestamp or retained roster history, do not
  invent an exact historical transition month for removed HFs.

Future roster changes require effective-dated membership or retained immutable
roster snapshots to preserve reproducible historical denominators.

### Separate reporting-state dimensions

Future contracts must separate:

1. expected-scope membership under the declared roster;
2. `submission_received_as_of` participation;
3. time/quality eligibility for a closing observation under ADR-004/ADR-005;
4. multiple/competing submission evidence;
5. due/late/overdue state; and
6. finality.

Until a due policy exists, use `no_submission_as_of` rather than `missing`,
`late`, or `overdue`. Calendar elapsed does not create due status or finality.

An as-of consumer may publish clearly named and watermarked measures such as:

- `submission_coverage_as_of`;
- `time_eligible_observation_coverage_as_of`;
- `timing_issue_only_count`; and
- `no_submission_as_of_count`.

It must not label them timely/final reporting completeness.

### Business-period boundary

The selected business month is the reported closing-balance month. Under the
accepted previous-month convention, the latest possible completed business
month is the month before the current calendar month. Do not generate the
current/future selected month as an ordinary finalized closing-period
expectation. Whether the previous month is already due remains separately
policy-controlled.

### Bounded product applicability

The program-owner declaration accepts mRDT, all four ACT bands, and primaquine
as universal routine reporting families for the declared roster.

- Exact HF/product/month obligations are accepted for mRDT and
  ACT20/40/60/80.
- Primaquine is accepted only at product-family reporting grain: recognized
  15 mg or 7.5 mg evidence satisfies the family-reporting item. Quantities and
  consumption remain strength-specific elsewhere.
- dRDT, artesunate injection, and primaquine strength-specific applicability
  remain selective and do not enter the denominator.
- Observed product presence and global form options never create
  applicability.

The accepted bounded coverage companion may therefore generate HF/month rows,
the five exact universal-product rows, and one primaquine-family row. Product
absence outside those accepted items remains neither zero, missing, nor
inapplicable.

### Evidence preservation and publication readiness

Preserve:

- 51 current platform-code warning identities;
- two active submissions outside current assignment scope;
- deleted-route historical submissions;
- timing-problem and current/future selected-month evidence;
- competing submissions and product/quantity warnings; and
- source and roster/build watermarks.

The existing `supply_hf_reporting_completeness_month_mvp` remains parked and
uncertified because it is stale, applies current assignment scope historically
without the new declaration/version semantics, conflates participation with
report usability, treats calendar elapsed as complete/missing, and generates
the current calendar business month.

## Accepted Current Evidence Snapshot

Using the declared 1,512-HF January-2026 baseline, the 2026-07-13 as-of pressure
test becomes accepted dated coverage evidence—not a permanent threshold:

| business month | submission coverage as of | time-eligible observation coverage as of |
| --- | ---: | ---: |
| January | 45.70% | 45.70% |
| February | 45.30% | 44.97% |
| March | 45.83% | 43.72% |
| April | 76.59% | 70.50% |
| May | 64.22% | 55.89% |
| June | 46.23% | 39.29% |

These are as-of coverage measures. They are not timely/final completeness
percentages because no due/close policy exists.

## Consequences

1. RTN-007 closes with due-policy and selective-product-applicability
   exclusions.
2. RTN-008 negative-and-gap interpretation becomes active.
3. The current 1,512-HF roster supports versioned HF/month and bounded
   universal-product as-of coverage from January 2026.
4. No consumer may call `no_submission_as_of` missing/late or infer product
   applicability.
5. A later due-policy answer can reopen only due/late/finality semantics.
6. A later selective-product authority can add only the missing dRDT,
   artesunate-injection, and primaquine-strength denominators without changing
   the accepted HF/month or universal-product rows.
7. Any future membership change requires retained effective-dated/snapshot
   scope so historical denominators do not silently rewrite.

## Evidence

- [RTN-007 assessment](../provenance/rtn007_expected_population_completeness_assessment_2026-07-13.md)
- [RTN-007 reproducible profile](../discovery/sql/12_profile_rtn_007_expected_population_completeness.sql)
- [ADR-004 selection/correction policy](ADR-004-ROUTINE-STOCKTAKE-SELECTION-AND-CORRECTION-POLICY.md)
- [ADR-005 time/period semantics](ADR-005-ROUTINE-TIME-PERIOD-AND-ELIGIBILITY-SEMANTICS.md)
- Program-owner answers received 2026-07-13
