# Task 4 CHV Submitted-Work Fact Build

Date: 2026-06-29

Database object created:

- `iccm_work.chv_submitted_work_fact`

Scripts:

- [05_build_chv_submitted_work_fact.sql](../archive/2026-07-02_pre_upstream_contract_work/05_build_chv_submitted_work_fact.sql)
- [06_check_chv_submitted_work_fact.sql](../archive/2026-07-02_pre_upstream_contract_work/06_check_chv_submitted_work_fact.sql)

## Build Decision

The fact uses `public.events` as the authoritative event grain and extracts
only selected reporting fields from `public.data_submission.form_data`.

Reason:

- Task 0 found the CHV-submitted pivot facts stale.
- Recheck before build confirmed the pivot lag still exists:
  - awareness: `public.events` has 20 more events than pivot.
  - case register: `public.events` has 83 more events than pivot.
  - stock consumption: `public.events` has 523 more events than pivot.
- The pivot facts remain reconciliation/reference sources, not the build source
  for this fact.

No raw `form_data`, raw DOB, patient name, or comment field is exposed in the
fact.

## Grain

One row per `public.events.event_id`.

Rows included:

| work_type | event type | rows | submissions |
| --- | --- | ---: | ---: |
| `awareness` | `root` | 1,227 | 1,227 |
| `case_register` | `root` | 4,125 | 4,125 |
| `stock_consumption` | `root` | 439 | 439 |
| `stock_consumption` | `repeat` | 1,490 | 422 |

Total fact rows:

- 7,281

## Reconciliation

The fact reconciles exactly to source `public.events` after joining
non-deleted `public.data_submission` rows.

| check | count |
| --- | ---: |
| duplicate `event_id` | 0 |
| duplicate `source_row_id` | 0 |
| rows without roster match | 0 |
| rows without business date | 0 |
| stock repeat events without movement payload | 3 |

Current pivot comparison:

| work_type | fact events | pivot events | fact minus pivot events | fact submissions | pivot submissions | fact minus pivot submissions |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| `awareness` | 1,227 | 1,207 | 20 | 1,227 | 1,207 | 20 |
| `case_register` | 4,125 | 4,042 | 83 | 4,125 | 4,042 | 83 |
| `stock_consumption` | 1,929 | 1,406 | 523 | 439 | 326 | 113 |

Pivot max created dates remain behind:

- awareness: fact 2026-06-27 vs pivot 2026-06-21.
- case register: fact 2026-06-28 vs pivot 2026-06-21.
- stock consumption: fact 2026-06-27 vs pivot 2026-03-30.

## Metric Checks

Awareness:

| topic | rows | beneficiaries |
| --- | ---: | ---: |
| `itns_usage` | 408 | 5,989 |
| `lsm` | 393 | 5,662 |
| `malarial_transmission` | 426 | 5,658 |

Case register:

| metric | count |
| --- | ---: |
| case rows | 4,125 |
| tested | 4,098 |
| positive | 899 |
| referrals | 52 |

Stock stocktake quantities:

| commodity | rows | stocktake quantity | stocktake quantity without extreme |
| --- | ---: | ---: | ---: |
| `act20_tape` | 293 | 2,305.0 | 2,305.0 |
| `act40_tape` | 275 | 1,410.0 | 1,410.0 |
| `act60_tape` | 285 | 1,727.0 | 1,727.0 |
| `act80_tape` | 311 | 716,452,105.0 | 2,139.0 |
| `mrdt_cassette` | 323 | 38,550.009 | 38,550.009 |

The ACT80 value is preserved in the raw parsed quantity field and flagged with:

- `stock_quantity_quality_flag = 'EXTREME_STOCKTAKE_GT_10000'`
- `stock_stocktake_extreme_flag = true`

The period mart should carry this flag forward and avoid silently mixing
quality-screened and raw stock sums.

## Age Field Validation

The case `mcase.age` metadata label is "Age", but the stored value is a
24-character ISO-like timestamp string.

Validation:

- 4,125 case rows have an age value.
- 0 values are numeric.
- all 4,125 values start with a parseable `YYYY-MM-DD` DOB-like date.
- 30 rows have DOB after visit date.

Fact behavior:

- raw DOB is not exposed.
- derived fields are exposed:
  - `case_age_years_at_visit`
  - `case_age_band`
  - `case_under_5_flag`
  - `case_age_quality_flag`

Derived age-band counts:

| age quality | age band | rows |
| --- | --- | ---: |
| `DOB_AFTER_VISIT` | null | 30 |
| `OK` | `<1y` | 194 |
| `OK` | `1-4y` | 587 |
| `OK` | `5-14y` | 1,382 |
| `OK` | `15-49y` | 1,711 |
| `OK` | `50y+` | 221 |

## Date Quality

All rows have a parseable business date. Date quality flags compare the
form-entered business date to `start_time::date`.

Large differences are carried as flags rather than filtered.

## Downstream Rules

- `iccm_work.chv_period_fact` should aggregate only from this fact.
- Stock repeat rows and stock root rows must be handled separately:
  - root rows count stock submissions/reports.
  - repeat rows carry commodity quantities.
- Period stock metrics should expose stock quality flags, especially the ACT80
  extreme stocktake row.
- Completeness should use this fact only as actual submissions/events, not as
  the expected reporting spine.

## Task 4 Completion

Task 4 is complete.

Next task:

- Task 5: build `iccm_work.chv_period_fact`.
