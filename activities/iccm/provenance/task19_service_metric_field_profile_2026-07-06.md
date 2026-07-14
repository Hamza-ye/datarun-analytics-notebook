# Task 19: Service Metric Field Profile

Date: 2026-07-06
Status: field profile complete; metric surface not yet built.

## Purpose

Profile the exact current-path `tall_canonical` fields that could feed the
first `iccm_service_metric_period` candidate. This note records field evidence
only. It does not accept metric semantics or build a BI surface.

Boundary contract:

- [../ICCM_DASHBOARD_DATABASE_SURFACE_CONTRACT.md](../ICCM_DASHBOARD_DATABASE_SURFACE_CONTRACT.md)

## SQL Added

- [../43_profile_iccm_service_metric_fields.sql](../scripts/43_profile_iccm_service_metric_fields.sql)
- [../44_profile_iccm_service_metric_candidate_summary.sql](../scripts/44_profile_iccm_service_metric_candidate_summary.sql)

## Direct Awareness Fields

Direct CHV awareness rows map cleanly to session type and beneficiary count.

| session type | sessions | beneficiary field | beneficiaries |
| --- | ---: | --- | ---: |
| `malarial_transmission` | 446 | `malaria_transmission_awareds` | 5,892 |
| `itns_usage` | 428 | `itns_usage_awareds` | 6,250 |
| `lsm` | 411 | `lsm_awareds` | 5,842 |

The direct awareness form also has complete submitted activity-date coverage:

| field | rows | submissions | min date | max date |
| --- | ---: | ---: | --- | --- |
| `sessiondate` | 1,285 | 1,285 | 2025-11-28 | 2026-07-28 |

## Direct Case-Register Fields

Direct CHV case-register rows map cleanly to case, test, result, severity, and
treatment/referral candidate measures.

| measure | evidence |
| --- | ---: |
| case rows | 4,274 |
| rows with `is_test_preformed` | 4,274 |
| test performed `yes` | 4,247 |
| test performed `no` | 27 |
| rows with `testresult` | 4,247 |
| `negative` results | 3,323 |
| `pf` results | 865 |
| `pv` results | 36 |
| `mixed` results | 23 |
| confirmed positive results (`pf` + `pv` + `mixed`) | 924 |
| severity `SIMPLE` | 910 |
| severity `SEVERE` | 14 |
| rows with treatment option | 871 |
| treatment `stockout` rows | 3 |
| pregnant true rows | 130 |

Other option distributions:

| field | option | rows |
| --- | --- | ---: |
| `chv_cm_type_no` | `treatment` | 870 |
| `chv_cm_type_no` | `referral` | 52 |
| `chv_cm_type_no` | `referral_with_first_dose` | 2 |
| `detectiontype` | `REACTIVE` | 560 |
| `detectiontype` | `ACTIVE` | 364 |
| `gender` | `FEMALE` | 2,628 |
| `gender` | `MALE` | 1,646 |

The direct case-register form has complete submitted activity-date coverage:

| field | rows | submissions | min date | max date |
| --- | ---: | ---: | --- | --- |
| `visitdate` | 4,274 | 4,274 | 2025-02-09 | 2026-07-05 |

## Direct Stock-Consumption Fields

Direct CHV stock-consumption rows expose product identity and stocktake values,
but the movement quantity fields are not clean enough to use as accepted stock
metrics in the first service metric surface.

| field | rows | submissions | repeat instances | sum / issue |
| --- | ---: | ---: | ---: | --- |
| `amd_iccm` | 1,549 | 434 | 1,549 | product option present for five ICCM products |
| `stocktake_quantity` | 1,546 | 433 | 1,546 | max value `716449966`; sum dominated by likely bad value |
| `qunatity_consumed` | 3 | 1 | 3 | only 3 rows, from 1 submission |
| `quantity_from_previous_month` | 3 | 1 | 3 | only 3 rows, from 1 submission |
| `quantity_endofmonth` | 3 | 1 | 3 | only 3 rows, from 1 submission |
| `newsupply` | 3 | 1 | 3 | only 3 rows, from 1 submission |
| `lostcorrupt` | 3 | 1 | 3 | only 3 rows, from 1 submission |
| `redistributed_quantity` | 3 | 1 | 3 | only 3 rows, from 1 submission |

Product options present:

| product option | rows |
| --- | ---: |
| `mrdt_cassette` | 335 |
| `act80_tape` | 323 |
| `act20_tape` | 305 |
| `act60_tape` | 298 |
| `act40_tape` | 288 |

The direct stock-consumption form has submitted month coverage, but this does
not make the movement quantities usable yet:

| field | rows | submissions | min date | max date |
| --- | ---: | ---: | --- | --- |
| `month` | 451 | 451 | 2025-11-28 | 2026-06-30 |

## TFC Monthly Support Fields

TFC monthly reports have robust numeric aggregate fields for reconciliation and
supporting review, including tested, positive, treated, referral, education,
RDT, and ACT measures. They are not direct CHV submitted service rows and must
not be mixed into direct CHV service metrics without a separate source label.

Examples from the current profile:

| field | submissions | sum |
| --- | ---: | ---: |
| `probable_cases` | 1,435 | 15,506 |
| `mrdt_tested_cases` | 1,435 | 15,387 |
| `pf_cases` | 1,407 | 3,121 |
| `pv_cases` | 1,407 | 174 |
| `mixed_cases` | 1,407 | 70 |
| `treated_cases_tfc` | 807 | 3,022 |
| `referred_cases_tfc` | 807 | 339 |
| `mrdt_consumed_tfc` | 1,435 | 16,234 |
| `act_consumed_tfc` | 1,435 | 3,024 |

## Recommended Next Decision

Build the first `iccm_service_metric_period` only from direct CHV case-register
and awareness rows, using submitted activity-date fields as the metric date:

- awareness: `sessiondate`.
- case register: `visitdate`.

Carry submission timestamps separately for source freshness/QA. Exclude direct
stock-consumption metrics from the first service metric surface until the repeat
movement quantity issue is understood or corrected. If TFC monthly support is
needed urgently, build it as a separate, clearly labelled reconciliation/support
surface rather than mixing it into direct CHV metrics.

## Open Questions

1. Should the first `iccm_service_metric_period` proceed with direct CHV
   awareness and case-register metrics only, using submitted activity-date
   fields as the metric period source?
2. Should TFC monthly support aggregates be built now as a separate labelled
   reconciliation surface, or wait until the direct CHV service metric table is
   accepted?
