# Task 16 HF Reporting Readiness MVP

Date: 2026-07-02

Created objects:

- `supply_work.supply_hf_reporting_scope_input`
- `supply_work.supply_hf_reporting_observed_overlay`
- `supply_work.supply_hf_reporting_readiness_month_mvp`

Scripts:

- [27_profile_supply_hf_reporting_readiness_slice.sql](/home/hamza/datarun_analytics/scripts/supply/27_profile_supply_hf_reporting_readiness_slice.sql)
- [28_build_supply_hf_reporting_readiness_mvp.sql](/home/hamza/datarun_analytics/scripts/supply/28_build_supply_hf_reporting_readiness_mvp.sql)
- [29_check_supply_hf_reporting_readiness_mvp.sql](/home/hamza/datarun_analytics/scripts/supply/29_check_supply_hf_reporting_readiness_mvp.sql)

## Purpose

Test the third reference-list MVP slice: HF reporting/readiness denominator.

This is not a stock ledger. It separates:

| question | source |
| --- | --- |
| HF reporting denominator | active `public.assignment` scope for `hf_msr` / `wh_stocktake_hf_901`, after assignment form and team permission eligibility |
| HF identity | `dims.dim_health_facilities.hf_code`, with platform org-unit-code bridge rows kept as warnings |
| observed reporting numerator | active root stocktake events from `public.events` plus canonical date/projection evidence from `public.tall_canonical` |

The build follows
[PLATFORM_CANONICAL_SOURCE_CONTRACT.md](/home/hamza/datarun_analytics/scripts/upstream/PLATFORM_CANONICAL_SOURCE_CONTRACT.md):
no pivots and no raw `data_submission.form_data`.

## Result

Scope input:

| measure | count |
| --- | ---: |
| eligible HF stocktake assignments | 1,512 |
| eligible teams | 1,505 |
| target org units | 1,512 |
| `dims.dim_health_facilities` HF bridges | 1,461 |
| platform org-unit-code MVP bridge rows | 51 |
| unresolved scope rows | 0 |

Observed overlay:

| measure | count |
| --- | ---: |
| active stocktake root events / submissions | 5,929 |
| observed assignments | 1,274 |
| observed actor teams | 1,268 |
| active detail events | 35,771 |
| active tall rows | 124,506 |
| observed roots with active tall values missing | 0 |

Observed date status:

| status | root events |
| --- | ---: |
| valid | 5,910 |
| future date | 6 |
| pre-2025 date | 13 |

The build does not treat "business date far from submission-created date" as a
readiness warning. For monthly reporting, late/back-entry can still be valid
coverage evidence.

Readiness month MVP:

| measure | count |
| --- | ---: |
| month rows, January-July 2026 | 10,584 |
| complete-month denominator rows, January-June 2026 | 9,072 |
| complete-month reported rows | 4,496 |
| complete-month missing rows | 4,576 |
| current-month pending rows, July 2026 | 1,505 |
| observed January-July roots outside current scope | 1 |

Complete-month reporting rates:

| month | reported | missing | reporting % |
| --- | ---: | ---: | ---: |
| 2026-01 | 691 | 821 | 45.70 |
| 2026-02 | 685 | 827 | 45.30 |
| 2026-03 | 693 | 819 | 45.83 |
| 2026-04 | 1,154 | 358 | 76.32 |
| 2026-05 | 942 | 570 | 62.30 |
| 2026-06 | 331 | 1,181 | 21.89 |

The one observed January-July root outside current scope belongs to deleted
assignment `jZYtQZss2Sz` for org unit `1704016`; it remains observed evidence
and is not part of the current denominator.

## Checks

All invariant checks returned `0` issues:

- duplicate scope keys;
- duplicate scope assignment UIDs;
- scope rows without target org unit;
- duplicate observed keys;
- duplicate observed root events;
- observed rows without active tall values;
- duplicate readiness keys;
- duplicate readiness grain;
- denominator-eligible unresolved scope rows.

## Interpretation

This slice passes the MVP separation test:

- assignment scope defines the denominator;
- facility identity is a bridge with quality state;
- observed root events define reporting numerator;
- missing reports are explicit rows, not absent facts;
- current-month pending rows are not counted in complete-month denominator;
- stock quantities and consumption fields are not part of this readiness
  surface.

## Questions for Hamza

- Should the MVP reporting window start remain `2026-01-01`, or should the
  durable surface use an explicit reporting-calendar/source-authority table?
