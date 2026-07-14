# Task 6 Stocktake Completeness Fact

Date: 2026-06-29

Status: superseded historical note. The active
`supply_work.supply_stocktake_completeness_fact` was rebuilt from canonical
observed work on 2026-07-02 and no longer carries old current-payload columns.
Use
[task14_close_legacy_json_path_2026-07-02.md](/home/hamza/datarun_analytics/activities/supply/provenance/task14_close_legacy_json_path_2026-07-02.md)
for current row counts and source disposition.

Created object:

- `supply_work.supply_stocktake_completeness_fact`

Scripts:

- [12_build_supply_stocktake_completeness_fact.sql](/home/hamza/datarun_analytics/scripts/supply/12_build_supply_stocktake_completeness_fact.sql)
- [13_check_supply_stocktake_completeness_fact.sql](/home/hamza/datarun_analytics/scripts/supply/13_check_supply_stocktake_completeness_fact.sql)

## Contract

The surface is monthly reporting completeness for regular HF stocktake only.

Grain:

```text
current active hf_msr assignment + month
```

Expectation scope:

```text
current_active_hf_msr_assignment
```

The denominator is the current active `hf_msr` assignment roster from
`supply_work.supply_regular_assignment_roster`. This is intentionally a current
roster expectation. It does not try to reconstruct historical assignment
start/end lifecycle before that lifecycle is validated.

Missing rows in this table mean missing stocktake reports. They must not be
treated as zero stock, zero consumption, or a quantity fact.

## Result

The table includes:

- expected monthly stocktake rows by active HF stocktake assignment.
- calendar fields for month-level BI grouping.
- actual root stocktake submission counts.
- detail payload counts, so root-only or stale-payload submissions remain
  visible.
- flags for reported, complete, missing, multiple submissions, current period
  pending, and denominator eligibility.

The current month is included but marked `period_complete_flag = false` and
`denominator_eligible_flag = false`. Default completeness percentages should
filter to `denominator_eligible_flag = true`.

Rows: 9,072.

Period window:

- `2026-01-01` through `2026-06-01`.
- January through May 2026 are denominator-eligible completed months.
- June 2026 is present as the current incomplete month.

Complete-month denominator:

- 1,512 active HF stocktake assignments per month.
- 7,560 expected facility-month reports across January-May 2026.
- 4,127 reported facility-months.
- 3,433 missing facility-months.
- Complete-period reporting rate: 54.59%.

Current incomplete month:

- 1,512 expected rows for June 2026.
- 73 facility-months have already reported.
- 1,439 facility-months remain pending and are not denominator eligible.

## Validation

Checks returned zero duplicate keys, zero duplicate grain rows, zero missing
calendar rows, zero missing stock org units, zero missing districts, and zero
disabled actor teams.

Active-scope stocktake root coverage reconciles:

| measure | source active scope | completeness covered | delta |
| --- | ---: | ---: | ---: |
| root events | 5,511 | 5,511 | 0 |
| submissions | 5,511 | 5,511 | 0 |

There is one additional January-June 2026 source stocktake root submission from
a now-deleted assignment. It is intentionally outside the current active
assignment denominator and remains available in
`supply_work.supply_regular_stock_event_fact`.

Monthly results:

| period | complete? | expected rows | reported rows | missing rows | reporting % |
| --- | --- | ---: | ---: | ---: | ---: |
| 2026-01 | yes | 1,512 | 691 | 821 | 45.70 |
| 2026-02 | yes | 1,512 | 685 | 827 | 45.30 |
| 2026-03 | yes | 1,512 | 692 | 820 | 45.77 |
| 2026-04 | yes | 1,512 | 1,148 | 364 | 75.93 |
| 2026-05 | yes | 1,512 | 911 | 601 | 60.25 |
| 2026-06 | no | 1,512 | 73 | 0 | not denominator eligible |

Quality status rows:

| status | rows | actual submissions |
| --- | ---: | ---: |
| `MISSING_STOCKTAKE` | 3,433 | 0 |
| `REPORTED_OK` | 1,887 | 1,887 |
| `REPORTED_DATE_QUALITY_ISSUE` | 1,539 | 1,539 |
| `MULTIPLE_STOCKTAKES` | 663 | 1,932 |
| `REPORTED_ROOT_ONLY_OR_STALE_PAYLOAD` | 38 | 47 |
| `CURRENT_PERIOD_INCOMPLETE` | 1,512 | 106 |

## Use

Good uses:

- monthly stocktake reporting completeness by facility, district, or
  governorate.
- finding facilities that did not submit the expected monthly stocktake.
- separating missing reports from submitted reports that contain no current
  detail payload.
- tracking multiple stocktake submissions in one facility-month.

Not valid:

- using missing reports as zero stock.
- using this table as the source for stock balances or receipt quantities.
- treating this first version as a historical assignment lifecycle model.

## Later Door Left Open

The inferred-consumption path remains separate. If it is built later, it should
use selected stocktake snapshots plus receipts from
`supply_work.supply_regular_stock_event_fact`, not this completeness surface and
not the monthly period mart.
