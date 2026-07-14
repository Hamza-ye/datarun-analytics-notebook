# Task 23: Scope Quality Summary

Date: 2026-07-06
Status: current-path candidate built and checked.

## Purpose

Build a management reporting visibility surface for questions such as:

- which CHVs have no observed source row in a reporting month.
- which CHVs have direct CHV service rows, TFC monthly rows, both, or neither.
- which current CHV scope rows have no checked TFC responsibility.
- how those states group by TFC, district, and CHV.

This is not final reporting completeness/readiness. It is a visibility and QA
surface that makes the gaps visible without inventing a due-calendar contract.

## SQL Added

- [../51_build_iccm_scope_quality_summary.sql](../scripts/51_build_iccm_scope_quality_summary.sql)
- [../52_check_iccm_scope_quality_summary.sql](../scripts/52_check_iccm_scope_quality_summary.sql)

## Accepted Boundary

Inputs:

- current CHV identity/scope from `iccm_work.iccm_chv_scope_input`.
- current TFC target responsibility from
  `iccm_work.iccm_tfc_chv_authority_input`.
- admin-district context from `iccm_work.iccm_chv_admin_district_input`.
- source presence and monthly values from
  `iccm_work.iccm_chv_tfc_monthly_service_comparison`.

Grain:

- one CHV/reporting-month visibility row.

Month policy:

- reporting months are distinct months observed in
  `iccm_chv_tfc_monthly_service_comparison`.
- this is a visibility month set, not a final official reporting calendar.

Target universe:

- current CHV scope keys.
- current TFC target responsibility keys.
- observed-source keys from the comparison surface.

Accepted outputs:

- `scope_visibility_status`.
- `reporting_visibility_status`.
- `management_attention_status`.
- `no_source_observed_for_month`.
- `missing_tfc_responsibility`.
- source-presence flags for direct CHV and TFC monthly rows.
- comparison deltas and selected direct/TFC metrics where source rows exist.
- scope, TFC, and admin status context.

Excluded:

- final reporting completeness/readiness.
- official reporting calendar or deadline policy.
- stock ledger/custody interpretation.
- denominators, population, or incidence.
- archived `chv_*`, pivot, or legacy dashboard surfaces.

## Check Results

Build result:

| item | value |
| --- | ---: |
| table rows | 20,670 |
| distinct keys | 20,670 |
| CHV join keys | 2,067 |
| CHV teams | 2,048 |
| TFC teams | 71 |
| districts | 74 |
| observed months | 10 |
| min month | 2025-02-01 |
| max month | 2026-07-01 |

Scope/reporting visibility:

| scope/reporting state | rows | CHV keys |
| --- | ---: | ---: |
| current scope with TFC responsibility, no source observed | 14,974 | 1,680 |
| current scope without TFC responsibility, no source observed | 3,676 | 368 |
| current scope with TFC responsibility, TFC monthly only | 1,338 | 343 |
| current scope with TFC responsibility, direct CHV only | 394 | 185 |
| TFC target without current CHV scope, no source observed | 190 | 19 |
| both sources with value difference | 90 | 60 |
| both sources with no attention flag | 4 | 3 |
| current scope without TFC responsibility, direct CHV only | 4 | 3 |

Universe seed composition:

| current scope | TFC target responsibility | observed source | CHV keys |
| --- | --- | --- | ---: |
| yes | yes | no | 1,161 |
| yes | yes | yes | 519 |
| yes | no | no | 365 |
| no | yes | no | 19 |
| yes | no | yes | 3 |

Source totals from `iccm_chv_tfc_monthly_service_comparison` preserve with zero
deltas:

| metric | value |
| --- | ---: |
| comparison rows | 1,830 |
| direct source work items | 5,559 |
| direct case rows | 4,274 |
| direct awareness sessions | 1,285 |
| TFC source work items | 1,435 |
| TFC probable cases | 15,506 |
| TFC education sessions | 7,634 |

Invariant checks all returned zero issues:

- generated shape.
- duplicate key.
- duplicate grain.
- comparison rows missing from summary.
- no-source rows carrying source counts.
- missing-TFC flag mismatch.
- invalid reporting status.
- source total delta.

## Resulting Standing

`iccm_work.iccm_scope_quality_summary` is a checked current-path candidate for
management reporting visibility and QA. It can support urgent monitoring of
no-source CHV/month rows and missing TFC responsibility by TFC/district.

It must remain separate from final reporting completeness/readiness until a
separate due-calendar and readiness contract is accepted.
