# Task 22: CHV/TFC Monthly Service Comparison

Date: 2026-07-06
Status: current-path candidate built and checked.

## Purpose

Build a narrow comparison/QA surface that places direct CHV monthly service
rollups beside TFC-reported monthly support values for the same CHV/month.

This is a reconciliation surface for management visibility. It is not a single
source of truth, reporting completeness/readiness, stock ledger/custody,
denominator, or BI mart.

The broader management question "which CHVs are not reporting, by TFC/district,
and where TFC responsibility is missing" remains a separate
`iccm_scope_quality_summary` / reporting visibility surface because it needs a
target list and must generate rows for CHVs with no observed source. This
comparison surface intentionally does not generate those rows.

## SQL Added

- [../49_build_iccm_chv_tfc_monthly_service_comparison.sql](../scripts/49_build_iccm_chv_tfc_monthly_service_comparison.sql)
- [../50_check_iccm_chv_tfc_monthly_service_comparison.sql](../scripts/50_check_iccm_chv_tfc_monthly_service_comparison.sql)

## Accepted Boundary

Inputs:

- direct CHV monthly rollups from
  `iccm_work.iccm_service_metric_period`.
- TFC-reported monthly support values from
  `iccm_work.iccm_tfc_monthly_support_metric_period`.

Grain:

- one CHV/month row when either source has a month-comparable row.
- CHV join key uses checked team UID first and CHV code where team UID is not
  available.

Accepted outputs:

- source presence status: both sources, direct CHV only, or TFC monthly only.
- direct CHV values and TFC-reported values side by side.
- comparable deltas for probable/case rows, tested, positives, PF/PV/mixed,
  simple/severe, treated, referred, and awareness/education volume.
- TFC-reported RDT/ACT support values as TFC-only context.
- source warning and unresolved rollup context.

Excluded:

- target-list reporting completeness/readiness.
- generated rows for CHVs with neither direct service nor TFC monthly source.
- stock ledger/custody interpretation.
- denominators, population, or incidence.
- archived `chv_*`, pivot, or legacy dashboard surfaces.

## Check Results

Build result:

| item | value |
| --- | ---: |
| table rows | 1,830 |
| distinct comparison keys | 1,830 |
| CHV join keys | 522 |
| CHV teams | 522 |
| TFC teams | 50 |
| districts | 51 |
| min month | 2025-02-01 |
| max month | 2026-07-01 |

Source presence:

| status | rows | direct source work items | TFC source work items |
| --- | ---: | ---: | ---: |
| both sources, reported values equal | 4 | 44 | 4 |
| both sources, reported values differ | 90 | 709 | 90 |
| direct CHV only | 398 | 4,806 | 0 |
| TFC monthly only | 1,338 | 0 | 1,341 |

Rows excluded from month comparison:

| source | null period rows | null join-key rows |
| --- | ---: | ---: |
| direct service metric period | 2 | 0 |
| TFC monthly support metric period | 0 | 0 |

The two direct rows without a service period remain visible through the direct
service check. They are not assigned to a synthetic month in this monthly
comparison surface.

Source total preservation:

- direct CHV totals preserve accepted direct monthly source totals with zero
  deltas, including 5,559 metric-value work items, 1,285 awareness sessions,
  17,984 awareness beneficiaries, 4,274 case rows, 4,247 tested cases, and 924
  positives.
- TFC monthly totals preserve accepted TFC support totals with zero deltas,
  including 1,435 source work items, 15,506 probable cases, 15,387 tested
  cases, 3,365 confirmed positives, 3,022 treated cases, and 339 referred
  cases.

Invariant checks all returned zero issues:

- duplicate grain.
- invalid source-presence values.
- rows with neither source.
- deltas on non-both-source rows.
- negative source metrics.
- direct total deltas.
- TFC total deltas.

## Resulting Standing

`iccm_work.iccm_chv_tfc_monthly_service_comparison` is a checked current-path
candidate for CHV/month source comparison and reconciliation. It can feed a QA
or management monitoring dashboard when labelled as comparison evidence.

The separate `iccm_scope_quality_summary` / reporting visibility surface now
carries management questions about CHVs with no observed source rows and missing
TFC responsibility by TFC/district.
