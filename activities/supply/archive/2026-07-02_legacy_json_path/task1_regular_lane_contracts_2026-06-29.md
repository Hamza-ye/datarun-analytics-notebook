# Task 1 Regular Supply Lane Contracts

Date: 2026-06-29

Script:

- [02_profile_supply_regular_contracts.sql](/home/hamza/datarun_analytics/scripts/supply/02_profile_supply_regular_contracts.sql)

No database objects were created.

## Contract Status

The regular lane can proceed to build after Task 2 commodity/UOM profiling.

Resolved:

- target schema: `supply_work`
- first build lane: regular health facility supply only
- primary build source: `public.events` plus current
  `public.data_submission.form_data`; pivots are references for profiling and
  reconciliation.
- root rows remain in the atomic fact with `row_role = 'root'`
- quantity metrics should filter to `row_role = 'detail'`
- monthly completeness is not forced into the first build

Still profiling-gated:

- commodity family mapping
- UOM normalization, especially mRDT pack-vs-smallest-unit behavior
- whether monthly stocktake completeness has a clean enough expectation scope

## Contract Profile Results

### Atomic Grain

The first contract profile used pivot rows to validate event identity. Task 1A
then confirmed the build source should be public event/submission data.

| source table | movement type | rows | distinct event IDs | duplicate event ID delta | submissions | assignments | org units |
| --- | --- | ---: | ---: | ---: | ---: | ---: | ---: |
| `pivot.fact_hf_receipt_902` | `receipt` | 255 | 255 | 0 | 75 | 73 | 73 |
| `pivot.fact_wh_stocktake_hf_901` | `stocktake` | 38,816 | 38,816 | 0 | 5,541 | 1,258 | 1,258 |

`source_table + event_id` is valid as the atomic row identity.

### Root And Detail Rows

| source table | submissions | one-root submissions | no-root submissions | multi-root submissions | submissions without detail | median detail rows | max detail rows | detail rows without root parent |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| `pivot.fact_hf_receipt_902` | 75 | 75 | 0 | 0 | 0 | 2 | 10 | 0 |
| `pivot.fact_wh_stocktake_hf_901` | 5,541 | 5,541 | 0 | 0 | 445 | 6 | 51 | 0 |

Every regular submission has exactly one root row. Stocktake has 445 root-only
submissions with no commodity detail rows, so root rows must remain visible for
reporting activity and completeness-style questions.

### Assignment Context

| activity code | assignment rows | duplicate assignment delta | teams | org units | deleted assignments | rows without org-unit level | level-4 rows |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| `hf_msr` | 1,515 | 0 | 1,505 | 1,513 | 3 | 15 | 1,500 |
| `malariaunits_hfs` | 2,476 | 0 | 22 | 1,105 | 0 | 14 | 2,462 |

### Observed Org-Unit Rollups

| movement type | observed org units | org units without level | level-4 org units | without district rollup | without governorate rollup | districts | governorates |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| `receipt` | 73 | 3 | 70 | 0 | 0 | 13 | 4 |
| `stocktake` | 1,258 | 13 | 1,245 | 0 | 0 | 120 | 10 |

Org-unit level can be null, but parent traversal still resolves district and
governorate for observed regular-lane org units.

### Date-Quality Buckets

| movement type | row role | date quality | rows |
| --- | --- | --- | ---: |
| `receipt` | detail | `FAR_FROM_CREATED_DATE` | 4 |
| `receipt` | detail | `OK` | 176 |
| `receipt` | root | `FAR_FROM_CREATED_DATE` | 3 |
| `receipt` | root | `OK` | 72 |
| `stocktake` | detail | `FAR_FROM_CREATED_DATE` | 12,217 |
| `stocktake` | detail | `FUTURE_DATE` | 44 |
| `stocktake` | detail | `OK` | 20,927 |
| `stocktake` | detail | `PRE_2025_DATE` | 87 |
| `stocktake` | root | `FAR_FROM_CREATED_DATE` | 2,057 |
| `stocktake` | root | `FUTURE_DATE` | 7 |
| `stocktake` | root | `OK` | 3,464 |
| `stocktake` | root | `PRE_2025_DATE` | 13 |

## Global Conventions

Schema:

- `supply_work`

Calendar:

- first reporting period: month.
- optional later period: day, if receipt timing analysis needs it.
- monthly periods should use Gregorian month start dates.
- ISO week fields can be added later only if weekly supply analysis becomes
  needed.

Business date:

- `business_date` comes from `tx_date` when parseable.
- operational timestamps remain separate:
  - `start_time`
  - `created_at`
  - `updated_at`
  - `submission_creation_time`

Date-quality flags:

- `BLANK`
- `UNPARSEABLE`
- `FUTURE_DATE`
- `PRE_2025_DATE`
- `FAR_FROM_CREATED_DATE`
- `OK`

Roles:

- `actor_team_*`: the team submitting the form.
- `stock_org_unit_*`: the assigned org unit where stock is being received or
  reported.
- `district_*` / `governorate_*`: hierarchy rollups from the stock org unit.

Lineage fields that should survive regular-lane facts:

- `source_system`
- `source_table`
- `source_row_id`
- `event_id`
- `parent_event_id`
- `submission_uid`
- `activity_uid`
- `template_uid`
- `assigned_team_uid`
- `assigned_assignment_uid`
- `assigned_org_unit_uid`

## Surface Contracts

### `supply_work.supply_regular_assignment_roster`

Role:

- minimum assignment/org-unit context for regular receipt and stocktake lanes.

Source:

- `public.activity`
- `public.team`
- `public.assignment`
- `public.org_unit`

Scope:

- activity `OKP7MWeEEZe` (`malariaunits_hfs`)
- activity `c1bnCUk9Ywi` (`hf_msr`)

Grain:

- one row per regular-lane assignment.
- natural key: `activity_uid + assignment_uid`.
- `assignment_uid` is unique in the current profile, but keep `activity_uid` in
  the key because this roster intentionally spans two activities.

Core fields:

- `activity_uid`
- `activity_code`
- `assignment_uid`
- `assignment_deleted`
- `actor_team_uid`
- `actor_team_code`
- `stock_org_unit_uid`
- `stock_org_unit_code`
- `stock_org_unit_level`
- stock org-unit parent/district/governorate rollups
- quality flags for missing team, missing org unit, missing level, deleted
  assignment, and missing rollup

Avoid:

- user/contact details unless a later dashboard explicitly needs them.

### `supply_work.supply_regular_stock_event_fact`

Role:

- atomic source of regular HF receipt and HF stocktake work.

Primary sources:

- `public.events`
- active `public.data_submission`
- selected current `data_submission.form_data` paths

Pivot references:

- `pivot.fact_hf_receipt_902` scoped to activity `OKP7MWeEEZe`
- `pivot.fact_wh_stocktake_hf_901` scoped to activity `c1bnCUk9Ywi`

Grain:

- one public event row.
- unique key: `source_row_id = 'public.events:' || event_id`.

Movement types:

- `receipt`
- `stocktake`

Row roles:

- `root`: submission/header event, no commodity quantity.
- `detail`: commodity quantity row.

Quantity fields:

- preserve raw `qty`.
- expose `quantity_convention_units` after Task 2:
  - `MRDT25`: `qty * 25`
  - `DRDT10`: `qty * 10`
  - `mrdt_cassette` / `drdt_cassette`: `qty`
  - non-RDT rows: `qty`, with normalization status still visible.
- expose `quantity_normalization_status`.
- expose movement-specific raw quantities:
  - receipt detail rows: inbound/received raw quantity.
  - stocktake detail rows: reported stock balance raw quantity.
- RDT trend/comparison metrics should use `quantity_convention_units`, not raw
  receipt pack counts.

Commodity fields:

- preserve raw category payload value.
- preserve or derive category UID/label only after Task 2 validates the option
  mapping path.
- add commodity key/family from the Task 2 regular-lane inline mapping.
- source current detail payload paths:
  - receipt: `invoice.invoiceDetails[].wh_category`
  - stocktake: `invoice.invoiceDetails[].wh_category_hf`

Date fields:

- `business_date`
- `business_month`
- `business_date_source = 'form:tx_date'`
- `business_date_quality_flag`
- operational timestamps

Quality fields:

- root/detail flags.
- detail payload quality flag:
  - `ROOT_ROW`
  - `OK`
  - `MISSING_CURRENT_PAYLOAD`
- date-quality flag.
- quantity missing/non-detail flags.
- roster/assignment match flag.
- future UOM-normalization status after Task 2.

Allowed downstream use:

- source drilldown.
- period aggregation.
- receipt and stocktake trend analysis after aggregation.

Not allowed:

- treating receipt and stocktake rows as a complete inventory ledger.
- comparing mRDT receipt quantities to stocktake balances after unit conversion
  unless Task 2 validates conversion rules.
- filling missing current detail payload values from pivots by default; this can
  count stale/replaced stocktake detail rows.

### `supply_work.supply_facility_commodity_period_fact`

Role:

- routine reporting mart for facility/commodity/month supply analytics.

Source:

- aggregate from `supply_regular_stock_event_fact`.

First grain:

- `period_type = 'month'`
- `period_start_date`
- `stock_org_unit_uid`
- commodity key/family after Task 2

Metrics:

- reporting:
  - receipt submissions
  - stocktake submissions
  - detail row counts
  - active reporting flags
- receipt:
  - receipt raw quantity
  - receipt event/detail counts
- stocktake:
  - reported balance raw quantity
  - stocktake event/detail counts
  - count of root-only stocktake submissions
- quality:
  - date-quality issue counts
  - multiple stocktake reports per facility/month/commodity
  - unnormalized UOM-sensitive quantity flags

Rules:

- receipt quantities and stocktake balances stay separate.
- do not infer ending balance from receipt minus consumption.
- do not hide multiple stocktake submissions; flag them.

### `supply_work.supply_stocktake_completeness_fact`

Status:

- conditional, not forced into the first build.

Role:

- expected-vs-actual monthly HF stocktake reporting, if the expectation scope is
  clean enough.

Possible grain:

- expected stock org unit + month.

Build only after validating:

- which `hf_msr` assignments are expected to report.
- reliable expected data window.
- how to handle deleted assignments and org units with null level.
- how root-only stocktake submissions should count for reporting completeness.

Rules:

- missing stocktake report is a completeness gap, not zero stock.
- completeness should not change stock quantity metrics.

## Task 1 Completion

Task 1 is complete.

Task 1A source-path addendum is also complete and should be read before
implementation:

- [task1a_public_payload_path_2026-06-29.md](/home/hamza/datarun_analytics/activities/supply/archive/2026-07-02_legacy_json_path/task1a_public_payload_path_2026-06-29.md)

Next task:

- Task 2: narrow commodity and UOM mapping before building the regular stock
  event fact.
