# Task 0 Source Readiness

Date: 2026-06-29

Script run:

- [01_profile_iccm_context.sql](/home/hamza/datarun_analytics/activities/iccm/scripts/01_profile_iccm_context.sql)

No database objects were created.

## Decision

Do not build final submitted-work facts from the current pivot rows yet.

Reason: `public.events` is ahead of the pivot facts for current CHV work,
especially stock consumption. The pivot facts remain useful for metric mapping,
contract design, and relationship profiling, but the final build should wait for
pivot refresh or use an explicitly approved exception strategy.

Task 1 can proceed because surface contracts, grains, date rules, and metric
families do not require fresh pivot row counts.

## Project Scope

Project:

- `public.project.uid = H3aZm36ZGMF`

Activities:

| activity_uid | activity_code | active | teams | assignments | role |
| --- | --- | --- | ---: | ---: | --- |
| `ukOZze4TzAU` | `chvsreports` | yes | 2,048 | 2,670 | CHV-submitted daily work |
| `XOfojOXGhhn` | `chvs_monthly_reports_tfc` | yes | 71 | 1,710 | district/coordinator monthly TFC support |
| `RXcOzWO4HhD` | `iccm_supervision_nov_2025` | no | 20 | 530 | supervision support |
| `oBne891mA9n` | `CHV` | no | 1 | 2 | old/routine CHV input |

## Freshness

Project-scoped `public.events` versus pivot fact event IDs:

| pivot fact | pivot event IDs | public event IDs | public missing from pivot | pivot missing from public | pivot max start | public max start |
| --- | ---: | ---: | ---: | ---: | --- | --- |
| `fact_chv_monthly_data_tfc` | 1,209 | 1,240 | 31 | 0 | 2026-06-20 | 2026-06-26 |
| `fact_iccm_awarness_sessions` | 1,207 | 1,227 | 20 | 0 | 2026-06-21 | 2026-06-27 |
| `fact_iccm_cases_register` | 4,041 | 4,125 | 84 | 0 | 2026-06-21 | 2026-06-28 |
| `fact_iccm_stock_consumption` | 1,406 | 1,929 | 523 | 0 | 2026-03-30 | 2026-06-27 |
| `fact_iccm_supervision_502` | 6,729 | 6,729 | 0 | 0 | 2025-12-09 | 2025-12-09 |
| `fact_iccm_supporting_supervision_501` | 811 | 811 | 0 | 0 | 2025-12-26 | 2025-12-26 |

Interpretation:

- Supervision pivot facts are in parity with `public.events`.
- CHV-submitted pivot facts are stale relative to `public.events`.
- Stock consumption has the largest freshness gap and should not be used for a
  final build until refreshed or explicitly exception-handled.

## Relationship Consistency

Pivot-to-public match checks:

| fact | rows | project rows | unmatched activity | unmatched template | unmatched team | unmatched assignment | unmatched org unit | unmatched event | unmatched submission |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| `fact_chv_monthly_data_tfc` | 1,211 | 1,209 | 0 | 0 | 0 | 0 | 0 | 0 | 0 |
| `fact_iccm_awarness_sessions` | 1,207 | 1,207 | 0 | 0 | 0 | 0 | 0 | 0 | 0 |
| `fact_iccm_cases_register` | 4,042 | 4,041 | 0 | 0 | 0 | 0 | 0 | 0 | 0 |
| `fact_iccm_stock_consumption` | 1,406 | 1,406 | 0 | 0 | 0 | 0 | 0 | 0 | 0 |
| `fact_iccm_supervision_502` | 6,729 | 6,729 | 0 | 0 | 0 | 0 | 0 | 0 | 0 |
| `fact_iccm_supporting_supervision_501` | 811 | 811 | 0 | 0 | 0 | 0 | 0 | 0 | 0 |

Assignment consistency:

- `assigned_assignment_uid` resolves to the same team and org unit carried on
  each pivot row for every scanned fact.
- `public.events` to `public.data_submission` consistency is clean for 16,061
  project event rows: no submission, team, org-unit, assignment, activity, or
  template mismatches.

## CHV-Submitted Work Shape

Project-scoped pivot rows:

| work type | rows | events | submissions | submitted CHVs | catchments | date range | grain note |
| --- | ---: | ---: | ---: | ---: | ---: | --- | --- |
| awareness sessions | 1,207 | 1,207 | 1,207 | 156 | 168 | 2025-11-28 to 2026-06-21 | one row per event/submission |
| case register | 4,041 | 4,041 | 4,041 | 225 | 234 | 2025-11-26 to 2026-06-21 | one row per event/submission |
| stock consumption | 1,406 | 1,406 | 326 | 115 | 119 | 2025-11-28 to 2026-03-30 | source detail rows under submission; median 6 rows/submission, max 23 |

## Completeness Baseline

Current CHV assignment completeness against `public.events`:

| metric | value |
| --- | ---: |
| configured CHV teams | 2,048 |
| configured with active assignment | 2,019 |
| configured without active assignment | 29 |
| teams with public submission | 237 |
| assigned teams without public submission | 1,782 |
| active assignment links | 2,666 |
| active assigned catchments | 2,403 |
| active catchments with submission | 247 |
| active catchments without submission | 2,156 |

Interpretation:

- Non-submitting assigned CHVs/catchments are a real completeness issue.
- These gaps belong in `iccm_work.chv_completeness_fact`, not as zero rows in
  `iccm_work.chv_submitted_work_fact`.

## Next Step

Proceed to Task 1: lock surface contracts.

Task 1 should explicitly preserve:

- build-input decision: final facts wait for pivot refresh or exception
  approval;
- business-date priority by template;
- ISO/Monday weekly convention from `dims.dim_calendar.iso_year` and
  `iso_week_no`;
- separate submitted-work, completeness, supervision, and monthly TFC grains.

