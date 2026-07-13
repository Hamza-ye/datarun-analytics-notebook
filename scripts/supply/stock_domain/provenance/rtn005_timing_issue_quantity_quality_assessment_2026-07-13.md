# RTN-005 Timing-Issue Quantity And Campaign-Leakage Assessment

Date: 2026-07-13

Status: read-only pre-acceptance audit completed. No AMDD campaign submission
leaked into RTN-005 counts. Timing-issue quantities look predominantly like
real operational stocktakes with date-selection, repeated-entry, and backfill
behavior—not a testing/training population. No policy is accepted by this note.

## Questions

1. Did reuse of receipt or stocktake forms allow AMDD campaign submissions into
   RTN-005?
2. Do pre-period, pre-close, or late stocktake quantities look operationally
   plausible or testing/training-like?
3. Does the detailed evidence change the four proposed RTN-005 decisions?

## Reproducible Profile

- [RTN-005 timing-quality profile](../discovery/sql/10_profile_rtn_005_timing_issue_quantity_quality.sql)

Execution:

```text
host: 127.0.0.1
port: 5456
database: datarun_meta
container: datarun_meta_mirror_pg18
execution date: 2026-07-13
transaction: session TEMP tables / rollback
persistent changes: none
chronology: data_submission server times only
excluded chronology: Airbyte and transformed-event timestamps
```

## Campaign Leakage Result

RTN-005 filters exact activity/template pairs:

```text
routine receipt:
  OKP7MWeEEZe / malariaunits_hfs
  z0xxGWenaov / hf_receipt_902

routine stocktake:
  c1bnCUk9Ywi / hf_msr
  eKCIxhng48k / wh_stocktake_hf_901
```

The current source contexts are:

| activity/template context | active submissions | RTN-005 treatment |
| --- | ---: | --- |
| routine `malariaunits_hfs / hf_receipt_902` | 76 | included as routine receipt |
| AMDD `amdd202601 / hf_receipt_902` | 1,414 | excluded |
| `warehouse_movement / hf_receipt_902` | 2 | excluded |
| routine `hf_msr / wh_stocktake_hf_901` | 6,467 | included as routine stocktake |
| AMDD `amdd202601 / wh_stocktake_901` | 1,217 | excluded |
| historical generic `hf_msr / wh_stocktake_901` | 56 | excluded |
| `warehouse_movement / wh_stocktake_901` | 25 | excluded |
| explicit `test25 / wh_stocktake_901` | 1 | excluded |

The receipt template UID is genuinely reused, but the activity UID prevents
semantic leakage. The routine stocktake is not the same template as the AMDD
stocktake: `wh_stocktake_hf_901 / eKCIxhng48k` and
`wh_stocktake_901 / QBVcGxiko2q` are distinct.

Invariant result:

- 76 routine receipts included;
- 1,416 same-template non-routine receipts excluded;
- 6,467 routine stocktakes included;
- zero use of the routine stocktake template outside `hf_msr`; and
- 1,217 distinct AMDD stocktakes excluded.

Conclusion: no campaign leakage affected the RTN-005 counts or findings.

## Timing Cohorts

| cohort | submissions | holders | product snapshots |
| --- | ---: | ---: | ---: |
| before selected month | 17 | 14 | 97 |
| during selected month before final day | 600 | 347 | 3,306 |
| final calendar day | 385 | 252 | 2,174 |
| 0-7 days after period end | 2,456 | 990 | 13,701 |
| 8-30 days after period end | 1,560 | 752 | 8,340 |
| 31-60 days late | 586 | 506 | 3,364 |
| 61-90 days late | 525 | 424 | 3,203 |
| over 90 days late | 338 | 321 | 2,032 |

## Quantity Reasonableness

The profile builds per-product baselines from final-day through 30-day reports,
then compares timing cohorts without summing repeated balance rows. Identical
repeats contribute one value; differing repeats remain ambiguous under ADR-004.

| cohort | median | p95 | maximum | extreme-high flags | ambiguous repeated values |
| --- | ---: | ---: | ---: | ---: | ---: |
| before selected month | 15.5 | 515.0 | 1,058 | 0 | 1 |
| during month before final day | 10.0 | 319.1 | 3,117 | 6 | 16 |
| final day | 8.0 | 250.0 | 2,440 | 2 | 24 |
| 0-7 days after end | 10.0 | 312.0 | 5,400 | 15 | 132 |
| 8-30 days after end | 11.0 | 346.0 | 5,361 | 7 | 77 |
| 31-60 days late | 10.0 | 250.0 | 5,330 | 4 | 18 |
| 61-90 days late | 11.0 | 233.35 | 3,511 | 2 | 9 |
| over 90 days late | 10.0 | 250.0 | 2,555 | 4 | 10 |

The timing-issue medians and p95 values overlap ordinary reporting cohorts.
Extreme-high flags are rare in every cohort, and the future/pre-period cohort
has none. Product-specific distributions likewise remain recognizable: ACT,
mRDT, dRDT, artesunate, and primaquine values do not collapse into uniform
ones, arbitrary sequences, or one synthetic scale.

Quantity conclusion: the values are generally plausible stock quantities.
Timing quality can still make a record ineligible as a claimed month-end
observation; plausible quantity does not repair an impossible or uncertain
period relationship.

## Testing/Training Signal Review

The transparent signals were:

- target/team/org-unit name containing test/training/demo/dummy indicators;
- entry duration at or below 60 seconds;
- all product quantities equal to one;
- same creator/day/product-quantity fingerprint repeated across at least five
  distinct holders; and
- extreme product-relative quantity.

Results:

- zero test/training name signals in every cohort;
- zero same-day quantity-fingerprint clusters spanning five HFs;
- zero multi-signal testing/training review candidates in every cohort;
- low top-creator concentration: 0.76%-3.67% except the 17-row future cohort,
  where the maximum is two submissions / 11.76%; and
- creators, teams, and holders are widely distributed rather than concentrated
  in one trainer or test account.

Short entry sessions are common in very late cohorts:

| cohort | submissions | entry duration <= 60 seconds | share |
| --- | ---: | ---: | ---: |
| 0-7 days after end | 2,456 | 278 | 11.3% |
| 8-30 days after end | 1,560 | 255 | 16.3% |
| 31-60 days late | 586 | 326 | 55.6% |
| 61-90 days late | 525 | 377 | 71.8% |
| over 90 days late | 338 | 252 | 74.6% |

Because these short entries are spread across hundreds of creators/HFs, have
plausible product distributions, and lack repeated cross-HF fingerprints, the
best-supported interpretation is rapid backlog/backfill entry. It is not proof
of physical count timing or correctness, but it does not look like a centralized
training/test exercise.

The 17 before-selected-month submissions include obvious period-entry errors:
some select April/May/December 2027 while submitted in May/June 2026. Most carry
diverse plausible quantities. One December 2027 submission contains three
quantities of one and merits manual review, but it does not make the cohort a
training population.

Conclusion: classify timing cohorts as operational evidence with timing and
entry-quality issues, not as testing/training data. Do not delete or globally
exclude them as fake.

## Later Same-Month Evidence

| pre-close cohort | defensible product snapshots | later same-month candidate | later same quantity | later different quantity |
| --- | ---: | ---: | ---: | ---: |
| before selected month | 96 | 47 | 27 | 20 |
| during month before final day | 3,290 | 989 | 704 | 285 |
| final day | 2,150 | 338 | 290 | 48 |

Final-day later submissions occur after a median of about 25 minutes and are
usually the same value. That is consistent with repeated submission/entry
behavior and supports warning rather than wholesale rejection of final-day
stocktakes.

The 285 differing later candidates for early-month reports and 48 for final-day
reports are material review signals. They do not prove which value is correct;
ADR-004 already excludes differing candidates from finalized arithmetic.

## Possible Opening-Balance Carry-Forward

Early-month values equal the previous month's latest-created candidate in
63.64% of comparisons where a previous-month candidate exists. However this is
not unique to early-month reporting:

| cohort | equal to previous month |
| --- | ---: |
| during month before final day | 63.64% |
| final day | 58.63% |
| 0-7 days after end | 56.35% |
| 8-30 days after end | 57.15% |
| 31-60 days late | 62.96% |
| 61-90 days late | 61.67% |

Unchanged stock, repeated values, missing movement, or copied/opening-balance
entry can all produce equality. The modest increase for early-month rows is
consistent with the user's hypothesis but does not validate it. Do not
automatically shift the month or reclassify these quantities as opening stock.

## Recommended Choices And Implications

### 1. Routine receipt movement date

**Recommendation:** for `malariaunits_hfs / hf_receipt_902` only, accept
`DateOnly` as the submitted recorded movement-effective date.

If accepted:

- RTN-006 may assess allocation using that recorded date;
- the value remains issuer-entered evidence, not independent HF confirmation;
- AMDD and warehouse-movement uses of the same form receive no routine meaning;
  and
- a missing receipt still does not prove no delivery occurred.

If not accepted, routine receipt period allocation remains unresolved and
RTN-006 cannot safely accept its existing month window.

### 2. Separate calendar state, timing, eligibility, and finality

**Recommendation:** replace the future-model meaning of one `open/closed` flag
with independent statuses.

If accepted:

- `future`, `in_progress`, and `elapsed` describe calendar position only;
- timing status records pre-close/final-day/late behavior;
- analytical eligibility records provisional/review/excluded treatment;
- finality remains undefined until SLA, completeness, correction, and refresh
  policy exist; and
- existing tables remain investigative until a later authorized refactor.

This prevents future-dated rows from being hidden inside `open` and prevents an
elapsed month from being presented as complete or frozen.

### 3. Timing eligibility treatment

**Before selected month — exclude.** The claimed month-end has not begun, and
the cohort includes obvious 2027 period-selection errors. Preserve every row
for review; do not delete or shift its month automatically.

**During month before final day — provisional/review required and excluded from
finalized arithmetic.** Quantities look plausible, but a month-end balance
cannot already have been physically observed. Acceptance prevents plausible
numbers from overriding the time contradiction while allowing later review.

**Final calendar day — eligible with warning after the month elapses.** These
can be operational end-of-day counts. Most later same-month candidates are
rapid and unchanged. Physical count time remains unknown, so the warning stays.

**After period end — eligible from the time dimension with explicit latency.**
Late/backfilled quantities look operationally plausible. No arbitrary 7/30/90
day cutoff is promoted into truth. ADR-004 ambiguity and later completeness,
receipt, and gap rules still apply.

Acceptance does not mutate current SQL. A later contract/build task would add
statuses and may remove rows from certified arithmetic; it would preserve them
in trace and QA surfaces.

### 4. Historical as-of limitation

**Recommendation:** accept that true historical as-of reconstruction is not
currently supported.

If accepted:

- consumers receive dataset build/current-source context, not a false claim of
  “what DataRun showed at cutoff X”;
- late/backfilled submissions remain able to change elapsed periods on rebuild;
  and
- true historical state requires immutable source revisions or retained
  immutable analytical snapshots.

Rejecting this limitation would authorize a historical claim the current
source cannot reproduce.

## Assessment Conclusion

The additional audit strengthens rather than changes the four RTN-005
recommendations:

- no AMDD leakage exists;
- timing-issue quantities are broadly reasonable;
- there is no cohort-level evidence of testing/training data;
- pre-close timing remains semantically incompatible with an already observed
  month-end balance even when the number is plausible; and
- late reporting should be visible, not discarded or called final.
