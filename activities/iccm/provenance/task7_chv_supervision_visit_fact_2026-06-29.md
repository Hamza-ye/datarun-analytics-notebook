# Task 7 CHV Supervision Visit Fact Build

Date: 2026-06-29

Database object created:

- `iccm_work.chv_supervision_visit_fact`

Scripts:

- [11_build_chv_supervision_visit_fact.sql](../archive/2026-07-02_pre_upstream_contract_work/11_build_chv_supervision_visit_fact.sql)
- [12_check_chv_supervision_visit_fact.sql](../archive/2026-07-02_pre_upstream_contract_work/12_check_chv_supervision_visit_fact.sql)

## Build Decision

This is a support lane, separate from CHV-submitted work.

Sources:

- `pivot.fact_iccm_supervision_502`
- `pivot.fact_iccm_supporting_supervision_501`

Grain:

- source table + `submission_uid` + target CHV org unit.

Rules:

- distinct `submission_uid` is the visit identity.
- pivot rows are detailed rows inside visits, not visits themselves.
- target CHV is the assigned org unit, not the supervisor team.
- target CHV code is extracted from digits in `assigned_org_unit_code`.
- no raw notes, phone numbers, village free text, or broad source payload column
  is exposed.

## Reconciliation

| source table | source rows | fact detail rows | source events | fact events | source submissions | fact visits | source targets | fact targets |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| `pivot.fact_iccm_supervision_502` | 6,729 | 6,729 | 6,729 | 6,729 | 228 | 228 | 222 | 222 |
| `pivot.fact_iccm_supporting_supervision_501` | 811 | 811 | 811 | 811 | 245 | 245 | 241 | 241 |

Integrity checks:

| check | count |
| --- | ---: |
| duplicate `source_row_id` | 0 |
| duplicate visit grain | 0 |
| rows without business date | 0 |
| rows without calendar | 0 |

## Visit Profile

| source table | visits | target CHV codes | visits matching current roster | target codes matching current roster | min business date | max business date | median detail rows | max detail rows |
| --- | ---: | ---: | ---: | ---: | --- | --- | ---: | ---: |
| `pivot.fact_iccm_supervision_502` | 228 | 222 | 227 | 221 | 2025-11-25 | 2025-12-29 | 32 | 82 |
| `pivot.fact_iccm_supporting_supervision_501` | 245 | 241 | 244 | 240 | 2025-11-02 | 2025-12-30 | 3 | 11 |

The only target code not matching the current CHV roster is:

| target_chv_code_norm | source tables | visits |
| --- | ---: | ---: |
| `180163` | 2 | 2 |

## Date Quality

| date quality flag | supervision 502 visits | supporting supervision 501 visits |
| --- | ---: | ---: |
| `AFTER_START_DATE` | 8 | 18 |
| `BEFORE_START_DATE` | 171 | 116 |
| `OK` | 49 | 111 |

This uses the form-entered `dateandtime` field as `business_date`, with
`start_time` kept as an operational timestamp.

## Downstream Rules

- Count visits with `visit_count` or distinct `submission_uid`.
- Use `detail_event_count` to understand form detail volume, not visit volume.
- Compare to CHV submitted work through explicit target CHV code/date or support
  analysis, not by row-level joins.
- Do not union this table into `chv_submitted_work_fact`.

## Task 7 Completion

Task 7 is complete.

Next task:

- Task 8: build `iccm_work.chv_monthly_tfc_support_fact`.
