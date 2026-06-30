# Task 5 CHV Period Fact Build

Date: 2026-06-29

Database object created:

- `iccm_work.chv_period_fact`

Scripts:

- [07_build_chv_period_fact.sql](/home/hamza/datarun_analytics/scripts/iccm/07_build_chv_period_fact.sql)
- [08_check_chv_period_fact.sql](/home/hamza/datarun_analytics/scripts/iccm/08_check_chv_period_fact.sql)

## Build Decision

The period fact is derived only from:

- `iccm_work.chv_submitted_work_fact`

It does not create missing expected periods. Missing CHV reporting belongs in:

- `iccm_work.chv_completeness_fact`

First delivery includes:

- `period_type = 'day'`
- `period_type = 'month'`

Weekly periods remain optional later and should follow ISO/Monday if added.

## Grain

One row per:

- `period_type`
- `period_start_date`
- `chv_team_uid`
- `assigned_assignment_uid`
- `catchment_org_unit_uid`

## Row Counts

| period_type | rows | CHV teams | assignments | catchments | min period | max period |
| --- | ---: | ---: | ---: | ---: | --- | --- |
| `day` | 2,617 | 237 | 251 | 247 | 2025-02-09 | 2026-06-29 |
| `month` | 504 | 237 | 251 | 247 | 2025-02-01 | 2026-06-01 |

Total rows:

- 3,121

## Integrity Checks

| check | count |
| --- | ---: |
| duplicate `period_fact_key` | 0 |
| duplicate period grain | 0 |
| rows without calendar | 0 |
| rows without roster | 0 |

## Reconciliation To Atomic Fact

Both day and month aggregates reconcile to the atomic fact for additive metrics.

| period_type | submitted event delta | case row delta | awareness session delta | stock report delta | stock commodity row delta | stock extreme row delta |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| `day` | 0 | 0 | 0 | 0 | 0 | 0 |
| `month` | 0 | 0 | 0 | 0 | 0 | 0 |

Important: `submission_count` is distinct within each period row and should not
be summed across rows without considering the reporting question.

## Metric Totals

| period_type | tested cases | positive cases | referrals | under-5 cases | age quality issues | awareness beneficiaries | stocktake raw | stocktake without extreme |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| `day` | 4,098 | 899 | 52 | 781 | 30 | 17,309 | 716,496,097.009 | 46,131.009 |
| `month` | 4,098 | 899 | 52 | 781 | 30 | 17,309 | 716,496,097.009 | 46,131.009 |

The stocktake raw value includes the one ACT80 extreme row from Task 4. The
period fact carries:

- `stock_stocktake_extreme_count`
- `stock_stocktake_extreme_flag`
- `stock_quantity_quality_issue_count`
- `stock_quantity_quality_issue_flag`
- raw and without-extreme stocktake columns.

## Downstream Rules

- Use `period_type` explicitly in every query.
- Use `stock_report_count` / `stock_submission_count` to decide whether stock
  quantity fields are meaningful for a period row.
- Use without-extreme stocktake columns for routine stock trend charts unless
  the analysis explicitly wants raw submitted values.
- Do not treat missing period rows as zero activity; use completeness for that.
- Do not aggregate this table together with completeness as if they share the
  same numerator semantics.

## Task 5 Completion

Task 5 is complete.

Next task:

- Task 6: build `iccm_work.chv_completeness_fact`.
