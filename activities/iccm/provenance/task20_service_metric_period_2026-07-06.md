# Task 20: Direct CHV Service Metric Period

Date: 2026-07-06
Status: current-path candidate built and checked.

## Purpose

Build the first `iccm_service_metric_period` candidate for direct CHV service
metrics after the observed participation and context split.

This surface uses the current path only:

- `iccm_work.iccm_observed_participation_context`.
- active `public.tall_canonical`.
- active `public.events`.
- checked TFC responsibility context from
  `iccm_work.iccm_tfc_chv_authority_input`.

Archived `chv_*` tables, pivots, and old dashboard surfaces were used only as
historical context while choosing field names. They are not inputs and do not
define this model.

## SQL Added

- [../45_build_iccm_service_metric_period.sql](../scripts/45_build_iccm_service_metric_period.sql)
- [../46_check_iccm_service_metric_period.sql](../scripts/46_check_iccm_service_metric_period.sql)

## Accepted Boundary

Accepted direct CHV service values:

- awareness sessions and beneficiaries from `sessiondate`,
  `chv_session_type`, `malaria_transmission_awareds`,
  `itns_usage_awareds`, and `lsm_awareds`.
- case-register rows and case/test/result/treatment/referral/severity/gender
  measures from `visitdate` and checked case-register canonical fields.

Excluded from this table:

- direct stock-consumption metrics.
- TFC monthly report values.
- reporting completeness/readiness.
- stock ledger/custody.
- population, incidence, or denominator-based metrics.

TFC responsibility is carried as filterable context where a current target
relationship exists. It is not treated as a TFC-submitted service value.

## Check Results

Build result:

| item | value |
| --- | ---: |
| table rows | 3,238 |
| CHV teams | 234 |
| assignments | 249 |
| catchments | 244 |
| assignment districts | 49 |
| TFC teams in responsibility context | 47 |
| min service date | 2025-02-09 |
| max service date | 2026-07-28 |

Source coverage:

| work type | context status | source rows | surface source rows | delta |
| --- | --- | ---: | ---: | ---: |
| awareness | unresolved | 4 | 4 | 0 |
| awareness | valid | 1,281 | 1,281 | 0 |
| awareness | valid_with_warning | 4 | 4 | 0 |
| case_register | unresolved | 10 | 10 | 0 |
| case_register | valid | 4,223 | 4,223 | 0 |
| case_register | valid_with_warning | 51 | 51 | 0 |

Accepted metric totals matched current-path field extraction with zero deltas:

| metric | value |
| --- | ---: |
| awareness sessions | 1,285 |
| awareness beneficiaries | 17,984 |
| case rows | 4,274 |
| tested cases | 4,247 |
| not tested cases | 27 |
| negative cases | 3,323 |
| positive cases | 924 |
| PF cases | 865 |
| PV cases | 36 |
| mixed cases | 23 |
| severe cases | 14 |
| active detection cases | 364 |
| reactive detection cases | 560 |
| managed treatment cases | 870 |
| referral cases | 54 |
| treatment stockout cases | 3 |
| pregnant cases | 130 |

Status profile:

| status | source work items | metric-value work items | note |
| --- | ---: | ---: | --- |
| unresolved | 14 | 0 | active submissions without active root events |
| valid | 5,499 | 5,499 | accepted direct CHV service values |
| valid_with_warning | 60 | 60 | assignment-district mismatch or future activity date |

Diagnostic date context:

| diagnostic | rows |
| --- | ---: |
| future activity date | 5 |
| activity vs entry-start difference over 31 days | 459 |
| activity date before entry start | 3,686 |
| activity date after entry start | 185 |

Delayed entry is diagnostic context only. It is not a warning status by itself
because delayed CHV entry is a normal operational condition.

Invariant checks all returned zero issues:

- duplicate service metric keys.
- duplicate declared grain.
- negative additive metrics.
- metric-value count mismatch.
- positive-case component mismatch.
- tested/not-tested count exceeding case rows.
- future-dated rows missing warning status.
- TFC join row multiplication.

## Resulting Standing

`iccm_work.iccm_service_metric_period` is a checked current-path candidate for
direct CHV awareness and case-register service metrics. It is suitable as the
first accepted database input for an ICCM management dashboard that needs direct
CHV service volume and burden visibility.

The next ICCM surface should not rebuild the removed `chv_*` chain. Remaining
fronts should use separate boundaries:

- TFC monthly support/reconciliation.
- reporting completeness/readiness against the CHV target list.
- direct stock-consumption repair or stock-specific support surface.
- CHV scope/quality summary for non-reporting or unresolved responsibility
  review.
