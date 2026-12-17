# Task 8 CHV Monthly TFC Support Fact Build

Date: 2026-06-29

Database object created:

- `iccm_work.chv_monthly_tfc_support_fact`

Scripts:

- [13_build_chv_monthly_tfc_support_fact.sql](../archive/2026-07-02_pre_upstream_contract_work/13_build_chv_monthly_tfc_support_fact.sql)
- [14_check_chv_monthly_tfc_support_fact.sql](../archive/2026-07-02_pre_upstream_contract_work/14_check_chv_monthly_tfc_support_fact.sql)

## Build Decision

This is a support and reconciliation lane, separate from CHV-submitted work.

Source:

- `pivot.fact_chv_monthly_data_tfc`

Project/activity filter:

- `activity_uid = 'XOfojOXGhhn'`

Grain:

- monthly TFC `submission_uid` + target CHV org unit.

Rules:

- coordinator team is the actor.
- target CHV org unit is the subject.
- target CHV code is normalized from `assigned_org_unit_code` by keeping digits
  and stripping one leading `9` for this lane.
- form-entered `month` is the business month.
- `start_time`, `created_at`, and `submission_creation_time` are retained as
  operational timestamps.
- this fact is not a source of current daily CHV activity.

## Reconciliation

The pivot was refreshed during this work. These counts are from the snapshot used
for the build.

| measure | source | fact | delta |
| --- | ---: | ---: | ---: |
| rows | 1,240 | 1,240 | 0 |
| events | 1,240 | 1,240 | 0 |
| submissions | 1,240 | 1,240 | 0 |
| target CHV org units | 332 | 332 | 0 |
| coordinator teams | 17 | 17 | 0 |

Integrity checks:

| check | count |
| --- | ---: |
| duplicate `source_row_id` | 0 |
| duplicate submission + target grain | 0 |
| rows without business date | 0 |
| rows without calendar | 0 |
| rows without current roster match | 0 |

## Monthly Profile

| business month | reports | target CHV codes | coordinator teams | mRDT tested | confirmed positive | treated | referred | mRDT consumed | ACT consumed | education sessions | education beneficiaries |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| 2026-01-01 | 291 | 290 | 15 | 3,252 | 611 | 580 | 26 | 3,235 | 581 | 1,579 | 12,573 |
| 2026-02-01 | 246 | 246 | 14 | 2,720 | 508 | 479 | 33 | 2,702 | 482 | 1,284 | 10,340 |
| 2026-03-01 | 229 | 228 | 12 | 2,214 | 418 | 372 | 47 | 2,181 | 372 | 1,201 | 9,692 |
| 2026-04-01 | 255 | 254 | 14 | 2,624 | 585 | 462 | 122 | 3,515 | 465 | 1,446 | 10,842 |
| 2026-05-01 | 219 | 219 | 10 | 2,126 | 312 | 218 | 85 | 2,135 | 219 | 1,129 | 8,596 |

## Date And Stockout Profile

Date quality:

| date quality flag | rows | min business-date/start-day diff | max business-date/start-day diff |
| --- | ---: | ---: | ---: |
| `OK` | 1,240 | -158 | -25 |

Stockout flags:

| reports | mRDT stockout reports | ACT stockout reports | mRDT stockout null reports | ACT stockout null reports |
| ---: | ---: | ---: | ---: | ---: |
| 1,240 | 8 | 31 | 1,230 | 1,205 |

The many null stockout flag values are retained as reported. They should not be
treated as false without a form or program rule confirming that interpretation.

## Downstream Rules

- Use this fact for monthly district/coordinator reconciliation and support
  metrics.
- Use `chv_submitted_work_fact` and `chv_period_fact` for current CHV work
  activity.
- Compare TFC support metrics to CHV submitted work at CHV-period or
  catchment-period grain.
- Do not directly join monthly TFC rows to case, awareness, or stock detail rows
  at row level.

## Task 8 Completion

Task 8 is complete.

Next task:

- Task 9: assess whether there is a validated catchment-to-HF path before
  creating any HF intersection slice.
