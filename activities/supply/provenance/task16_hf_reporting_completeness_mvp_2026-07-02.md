# Task 16 HF Reporting Completeness Candidate

Date: 2026-07-02

Current objects:

- `ref_core.target_list` with
  `source_authority_key = 'supply_hf_stocktake_reporting_scope'`
- `supply_work.supply_hf_reporting_observed_overlay`
- `supply_work.supply_hf_reporting_completeness_month_mvp`

The `_mvp` suffix remains only because the month surface is a temporary parked
downstream completeness candidate. It is not an inventory, ledger, product, or
accepted BI contract.

Historical note: the first pass created
`supply_work.supply_hf_reporting_scope_input`. It has been replaced by
`ref_core.target_list` and is removal-bound.

Current build note: `28_build_supply_hf_reporting_completeness_mvp.sql` drops
`supply_work.supply_hf_reporting_scope_input`; the check confirms the table no
longer exists.

Scripts:

- [27_profile_supply_hf_reporting_completeness_slice.sql](/home/hamza/datarun_analytics/activities/supply/scripts/27_profile_supply_hf_reporting_completeness_slice.sql)
- [28_build_supply_hf_reporting_completeness_mvp.sql](/home/hamza/datarun_analytics/activities/supply/scripts/28_build_supply_hf_reporting_completeness_mvp.sql)
- [29_check_supply_hf_reporting_completeness_mvp.sql](/home/hamza/datarun_analytics/activities/supply/scripts/29_check_supply_hf_reporting_completeness_mvp.sql)

## Purpose

Test the third reference-list stress-test slice: expected monthly HF stocktake
reporting.

This is not a stock ledger. It separates:

| question | source |
| --- | --- |
| HF reporting denominator | active `public.assignment` scope for `hf_msr` / `wh_stocktake_hf_901`, after assignment form and team permission eligibility |
| HF identity | `dims.dim_health_facilities.hf_code`, with platform org-unit-code bridge rows kept as warnings |
| observed reporting numerator | active root stocktake events from `public.events` plus canonical date/projection evidence from `public.tall_canonical` |

`dims.dim_health_facilities` is the wider HF identity universe, not the supply
reporting denominator. Facilities become expected supply stocktake reporters
through assignment scope; future supply inclusion should appear as assignment
rows.

The build follows
[PLATFORM_CANONICAL_SOURCE_CONTRACT.md](/home/hamza/datarun_analytics/upstream/PLATFORM_CANONICAL_SOURCE_CONTRACT.md):
no pivots and no raw `data_submission.form_data`.

The stocktake form `DateOnly` value is treated as the reporting month after
month normalization, not as the physical stock-count day. Stocktake and receipt
dates will matter later for inventory/consumption reconciliation, but this
slice only answers expected monthly reporting versus observed monthly
reporting.

## Result

Target-list denominator:

| measure | count |
| --- | ---: |
| eligible HF stocktake assignments | 1,512 |
| eligible teams | 1,505 |
| target org units | 1,512 |
| `dims.dim_health_facilities` HF bridges | 1,461 |
| platform org-unit-code warning bridge rows | 51 |
| unresolved target-list rows | 0 |
| current scope min/max assignment created date | 2026-01-21 / 2026-06-25 |
| active assignments created on 2026-01-21 | 1,496 of 1,512 |
| active assignments created after 2026-01-21 | 16 |

Observed overlay:

| measure | count |
| --- | ---: |
| active stocktake root events / submissions | 6,051 |
| observed assignments | 1,277 |
| observed actor teams | 1,271 |
| active detail events | 36,573 |
| active tall rows | 127,839 |
| observed roots with active tall values missing | 0 |

Observed date status:

| status | root events |
| --- | ---: |
| valid | 6,032 |
| future date | 6 |
| pre-2025 date | 13 |

The build does not treat late entry as a reporting warning. For monthly
reporting, a late/back-entered stocktake can still be valid evidence for the
selected reporting month.

Observed pre-2026 reports are kept in
`supply_work.supply_hf_reporting_observed_overlay`. They are not included in
the expected/missing surface for the current monitoring slice.

`assignment.created_date` is not reporting effectivity. It is platform record
setup evidence. `assignment.start_day` is not used for this HF monthly
reporting slice.

Observed pre-2026 reporting months currently present in the overlay:

| month | observed roots | observed assignments |
| --- | ---: | ---: |
| 2024-11 | 12 | 5 |
| 2024-12 | 1 | 1 |
| 2025-01 | 1 | 1 |
| 2025-02 | 1 | 1 |
| 2025-03 | 1 | 1 |
| 2025-04 | 2 | 2 |
| 2025-05 | 1 | 1 |
| 2025-07 | 1 | 1 |
| 2025-12 | 2 | 2 |

Reporting completeness month candidate:

| measure | count |
| --- | ---: |
| month rows, January-July 2026 | 10,584 |
| complete-month denominator rows, January-June 2026 | 9,072 |
| complete-month reported rows | 4,587 |
| complete-month missing rows | 4,485 |
| current-month pending rows, July 2026 | 1,503 |
| observed January-July roots outside current scope | 1 |

Complete-month reporting rates:

| month | reported | missing | reporting % |
| --- | ---: | ---: | ---: |
| 2026-01 | 691 | 821 | 45.70 |
| 2026-02 | 685 | 827 | 45.30 |
| 2026-03 | 693 | 819 | 45.83 |
| 2026-04 | 1,155 | 357 | 76.39 |
| 2026-05 | 949 | 563 | 62.76 |
| 2026-06 | 414 | 1,098 | 27.38 |

The one observed January-July root outside current scope belongs to deleted
assignment `jZYtQZss2Sz` for org unit `1704016`; it remains observed evidence
and is not part of the current denominator.

## Created-Date And Window Correction

`assignment.created_date` was profiled after review. It is platform row setup
timing, not expectation-start timing:

| created date | active eligible assignments |
| --- | ---: |
| 2026-01-21 | 1,496 |
| 2026-02-15 | 1 |
| 2026-03-29 | 1 |
| 2026-04-08 | 3 |
| 2026-04-30 | 1 |
| 2026-05-02 | 6 |
| 2026-05-04 | 1 |
| 2026-05-12 | 1 |
| 2026-05-15 | 1 |
| 2026-06-25 | 1 |

Some later-created assignment rows already have observed reports for earlier
reporting months. Therefore the current candidate policy is:

```text
current active assignment scope
x declared current monitoring reporting-month window
```

`assignment.start_day` is not used for this HF monthly reporting slice.
Pre-2026 observed stocktake months stay in the observed overlay as back-entry
source rows, but they do not generate missing-report rows in the current
monitoring surface.

Current monitoring-window counts from the rebuilt table checks:

| measure | count |
| --- | ---: |
| reporting window | 2026-01 through 2026-07 |
| expected rows | 10,584 |
| complete-month denominator rows, 2026-01 through 2026-06 | 9,072 |
| complete-month reported rows | 4,587 |
| complete-month missing rows | 4,485 |
| current-month pending rows, July 2026 | 1,503 |
| observed roots inside monitoring window outside current scope | 1 |

The observed root inside the monitoring window but outside current scope is
deleted assignment `jZYtQZss2Sz`, for reporting month 2026-01. The 2025-12 row
for the same deleted assignment remains in the observed overlay but is outside
the current monitoring completeness window.

The remote `supply_work.supply_hf_reporting_completeness_month_mvp` table was
rebuilt with this corrected policy, and the check script returned `0`
duplicate/invariant issues.

## Checks

All invariant checks returned `0` issues:

- duplicate target-list keys;
- duplicate target-list assignment UIDs;
- target-list rows without target org unit;
- duplicate observed keys;
- duplicate observed root events;
- observed rows without active tall values;
- duplicate reporting completeness keys;
- duplicate reporting completeness grain;
- denominator-eligible unresolved target-list rows.

## Interpretation

This slice passes the separation test:

- assignment scope defines the denominator;
- facility identity is a bridge with quality state;
- observed root events define reporting numerator;
- missing reports are explicit rows, not absent observed rows;
- current-month pending rows are not counted in complete-month denominator;
- stock quantities and consumption fields are not part of this reporting
  surface.

Including pre-2026 observed stocktake months has no problem at the observed
overlay layer. The denominator remains the current active assignment scope, not
the full `dims.dim_health_facilities` registry. The reporting-month window is a
declared policy surface and must not be inferred from assignment
`created_date`, `start_day`, or old observed back-entry months.

## Questions for Hamza

None for this pass.
