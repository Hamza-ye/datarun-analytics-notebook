# Task 21: TFC Monthly Support Metric Period

Date: 2026-07-06
Status: current-path candidate built and checked.

## Purpose

Build the separate TFC monthly support metric surface so TFC-reported monthly
aggregates are visible for management monitoring and reconciliation without
mixing them into direct CHV-submitted service metrics.

This surface uses the current path only:

- `iccm_work.iccm_observed_participation_context`.
- active `public.tall_canonical`.
- active `public.events`.

Archived `chv_*` tables, pivots, and old dashboard surfaces are not inputs and
do not define this model.

## SQL Added

- [../47_build_iccm_tfc_monthly_support_metric_period.sql](../scripts/47_build_iccm_tfc_monthly_support_metric_period.sql)
- [../48_check_iccm_tfc_monthly_support_metric_period.sql](../scripts/48_check_iccm_tfc_monthly_support_metric_period.sql)

## Accepted Boundary

Accepted TFC-reported monthly support values:

- probable cases, tested cases, PF/PV/mixed and confirmed positives.
- simple/severe, treated, and referred case counts.
- TFC-reported RDT and ACT opening, received, consumed, discarded,
  redistributed, closing, and stockout indicators.
- TFC-reported education sessions and beneficiaries.

Excluded from this table:

- direct CHV-submitted service values.
- reporting completeness/readiness claims.
- stock ledger/custody interpretation.
- population, incidence, or denominator-based metrics.

Target CHV, TFC team, target district, admin context, and warning status are
preserved as filterable context.

## Check Results

Build result:

| item | value |
| --- | ---: |
| table rows | 1,432 |
| TFC teams | 18 |
| target CHV codes | 358 |
| target CHV teams | 358 |
| target districts | 18 |
| min report month | 2026-01-01 |
| max report month | 2026-06-01 |

Source coverage:

| observed status | context status | source rows | surface source rows | delta |
| --- | --- | ---: | ---: | ---: |
| valid | valid | 1,430 | 1,430 | 0 |
| valid | valid_with_warning | 5 | 5 | 0 |

Metric totals matched current-path field extraction with zero deltas:

| metric | value |
| --- | ---: |
| probable cases | 15,506 |
| mRDT tested cases | 15,387 |
| confirmed positive cases | 3,365 |
| PF cases | 3,121 |
| PV cases | 174 |
| mixed cases | 70 |
| simple malaria cases | 3,331 |
| severe malaria cases | 47 |
| treated cases | 3,022 |
| referred cases | 339 |
| mRDT received | 39,712 |
| mRDT consumed | 16,234 |
| mRDT stockout reports | 8 |
| ACT received | 5,891 |
| ACT consumed | 3,024 |
| ACT stockout reports | 34 |
| LSM education sessions | 2,505 |
| LSM education beneficiaries | 19,584 |
| ITN usage education sessions | 2,651 |
| ITN usage education beneficiaries | 21,196 |
| malaria transmission education sessions | 2,478 |
| malaria transmission education beneficiaries | 20,089 |

Status profile:

| status | rows | source work items | note |
| --- | ---: | ---: | --- |
| valid | 1,427 | 1,430 | checked support rows |
| valid_with_warning | 5 | 5 | target CHV has multiple assignment districts |

Invariant checks all returned zero issues:

- duplicate keys.
- duplicate declared grain.
- negative reported metrics.
- positive-case component mismatch.
- future month without warning status.
- metric-value count exceeding source count.

## Resulting Standing

`iccm_work.iccm_tfc_monthly_support_metric_period` is a checked current-path
candidate for TFC-reported monthly support/reconciliation metrics. It can feed
management monitoring and QA dashboards when clearly labelled as TFC-reported
support values.

The next comparison surface can join this table to monthly rollups from
`iccm_service_metric_period` by target CHV and report month. That comparison
must remain a source-comparison/QA view, not a replacement for either source.
