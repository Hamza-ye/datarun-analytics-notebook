# Task 6 CHV Completeness Fact Build

Date: 2026-06-29

Database object created:

- `iccm_work.chv_completeness_fact`

Scripts:

- [09_build_chv_completeness_fact.sql](/home/hamza/datarun_analytics/scripts/iccm/09_build_chv_completeness_fact.sql)
- [10_check_chv_completeness_fact.sql](/home/hamza/datarun_analytics/scripts/iccm/10_check_chv_completeness_fact.sql)

## Build Decision

The completeness fact uses:

- `iccm_work.chv_assignment_roster` for expected CHV/team/catchment scopes.
- `iccm_work.chv_submitted_work_fact` for actual submissions/events.
- `dims.dim_calendar` for daily and monthly expected periods.

Current-system data window:

- start: 2025-11-26
- end: 2026-06-29

The start is the earliest `submission_creation_time::date` in the submitted-work
fact. This avoids generating false missing rows back to old/back-entered
business dates. One case business date before 2025-11-26 remains in the atomic
submitted-work fact but is outside this completeness window.

Expected periods:

- case register: daily.
- awareness: daily.
- stock consumption: monthly.

Assignment scopes start at the later of:

- the current-system data start date.
- the assignment creation date.

Actual submitted work before the assignment-derived expected start is preserved
as:

- `completeness_quality_flag = 'ACTUAL_BEFORE_EXPECTED_START'`
- `expected_submission_count = 0`

This keeps actual reconciliation complete without adding missing rows before the
expected start.

## Grain

One row per:

- `expected_period_type`
- `expected_period_start_date`
- `work_type`
- `assignment_scope_key`

## Row Counts

| work_type | period | rows | expected submissions | actual submissions | reported rows | complete rows | missing rows |
| --- | --- | ---: | ---: | ---: | ---: | ---: | ---: |
| `awareness` | day | 509,076 | 509,024 | 1,227 | 1,041 | 1,005 | 508,019 |
| `case_register` | day | 509,091 | 509,024 | 4,124 | 2,049 | 1,998 | 507,026 |
| `stock_consumption` | month | 18,946 | 18,941 | 439 | 222 | 221 | 18,720 |

Total rows:

- 1,037,113

## Integrity Checks

| check | count |
| --- | ---: |
| duplicate `completeness_fact_key` | 0 |
| duplicate completeness grain | 0 |
| expected rows without roster scope | 0 |
| rows without calendar | 0 |

## Actual Reconciliation

All actual events inside the completeness data window reconcile to the
completeness fact.

| work_type | period | actual distinct submissions | completeness actual submissions | actual events | completeness actual events | event delta |
| --- | --- | ---: | ---: | ---: | ---: | ---: |
| `awareness` | day | 1,227 | 1,227 | 1,227 | 1,227 | 0 |
| `case_register` | day | 4,124 | 4,124 | 4,124 | 4,124 | 0 |
| `stock_consumption` | month | 439 | 439 | 1,929 | 1,929 | 0 |

Note: case register has 4,124 actual submissions inside the completeness window
because one back-entered business date is before 2025-11-26.

## Quality Flag Counts

| quality flag | awareness day | case day | stock month |
| --- | ---: | ---: | ---: |
| `ACTUAL_BEFORE_EXPECTED_START` | 36 | 51 | 1 |
| `COMPLETE` | 173 | 238 | 76 |
| `MISSING` | 501,755 | 500,762 | 18,488 |
| `MULTIPLE_SUBMISSIONS` | 119 | 869 | 73 |
| `NOT_EXPECTED_INACTIVE_ASSIGNMENT` | 16 | 16 | 4 |
| `REPORTED_WITH_DATE_QUALITY_ISSUE` | 713 | 891 | 72 |
| `TEAM_WITHOUT_ASSIGNMENT` | 6,264 | 6,264 | 232 |

The large missing counts are expected because daily completeness is generated
for every active CHV assignment scope across the current-system window. Missing
rows are reporting gaps, not zero work facts.

## Team Without Assignment

The 29 configured CHV teams without assignments are included as completeness
issues:

| work_type | period | rows | expected submissions | missing rows |
| --- | --- | ---: | ---: | ---: |
| `awareness` | day | 6,264 | 6,264 | 6,264 |
| `case_register` | day | 6,264 | 6,264 | 6,264 |
| `stock_consumption` | month | 232 | 232 | 232 |

These rows have no catchment/district rollup because no assignment exists.

## Downstream Rules

- Use this surface for reporting completeness only.
- Do not use completeness rows as zero case, zero awareness, or zero stock
  activity rows.
- Use `in_expected_scope_flag` and `expected_submission_count` when calculating
  completeness rates.
- Use `completeness_quality_flag` to separate missing, no-assignment,
  actual-before-start, inactive-assignment, multiple-submission, and date-quality
  cases.
- For district rollups, exclude `TEAM_WITHOUT_ASSIGNMENT` rows unless the
  reporting question explicitly asks for unassigned configured CHVs.

## Task 6 Completion

Task 6 is complete.

Next task:

- Task 7: build `iccm_work.chv_supervision_visit_fact`.
