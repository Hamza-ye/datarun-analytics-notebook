# Task 2 Metric And Form Mapping

Date: 2026-06-29

This is the first-pass metric, date, and selected form metadata mapping for the
CHV-submitted work lane. It uses only the selected pivot columns and selected
template metadata needed for the planned surfaces.

No database objects were created.

## Scope

Templates:

| work_type | pivot table | template_uid | template name |
| --- | --- | --- | --- |
| `awareness` | `pivot.fact_iccm_awarness_sessions` | `RQlMiMcukid` | community awareness sessions |
| `case_register` | `pivot.fact_iccm_cases_register` | `KcsA3KETRbY` | Malaria Case Registration and Management |
| `stock_consumption` | `pivot.fact_iccm_stock_consumption` | `zglED4TsbTh` | stock/medicine/RDT usage |

Activity scope:

- `ukOZze4TzAU`

Build status:

- Mapping can proceed.
- Final fact builds still wait for pivot refresh or an approved freshness
  exception because Task 0 found stale CHV-submitted pivot facts.

## Metadata Sources Used

Selected field labels and types came from:

- `public.canonical_element`
- `public.canonical_element_config`
- `public.option_set`
- `public.option_value`

No general form metadata table should be created from this. Use narrow joins or
inline mappings for the selected fields only.

## Business Date Mapping

| work_type | source field | canonical_element type | parse rule | output |
| --- | --- | --- | --- | --- |
| `awareness` | `sessiondate` | `TIMESTAMP` | ISO-like string to `date` | `business_date` |
| `case_register` | `visitdate` | `TIMESTAMP` | ISO-like string to `date` | `business_date` |
| `stock_consumption` | `month` | `TIMESTAMP` | ISO-like string to `date`; also `date_trunc('month', parsed_date)` | `business_date`, `business_month` |

Date profile from current project-scoped pivot rows:

| work_type | rows | min business date | max business date | same as `start_time::date` | before start date | after start date | min day diff | max day diff |
| --- | ---: | --- | --- | ---: | ---: | ---: | ---: | ---: |
| `awareness` | 1,207 | 2025-11-28 | 2026-06-28 | 324 | 822 | 61 | -120 | 29 |
| `case_register` | 4,041 | 2025-02-09 | 2026-06-29 | 1,306 | 2,617 | 118 | -388 | 47 |
| `stock_consumption` | 1,406 | 2025-11-28 | 2026-03-30 | 770 | 532 | 104 | -55 | 34 |

Rules:

- Use the parsed form-entered date as `business_date` when parseable.
- Keep `start_time`, `created_at`, and `submission_creation_time` for lineage,
  latency, and date-quality checks.
- Add `business_date_quality_flag`.
- Recommended first flags:
  - `OK`
  - `BLANK`
  - `UNPARSEABLE`
  - `BEFORE_START_DATE`
  - `AFTER_START_DATE`
  - `DATE_DIFF_GT_31D`
- For stock, `month` is not always day 1. Use the parsed date as
  `business_date` and `date_trunc('month', parsed_date)::date` as
  `business_month`.

## Option Sets

Use these selected option sets only:

| field | option_set_uid | values |
| --- | --- | --- |
| `gender` | `Bu2LhXFDicp` | `MALE`, `FEMALE` |
| `detectiontype` | `FtwwG67U6Oj` | `ACTIVE`, `REACTIVE` |
| `is_test_preformed` | `zK7EdFCwpx9` | `yes`, `no` |
| `testresult` | `ue98fTGAZQ7` | `negative`, `pf`, `pv`, `mixed` |
| `severity` | `RieZO0vRBtG` | `SIMPLE`, `SEVERE` |
| `treatment` | `lsURbzwRd53` | `act20`, `act40`, `act60`, `act80`, `stockout` |
| `chv_cm_type_no` | `jSnemJ8SIAf` | `treatment`, `referral_with_first_dose`, `referral` |
| `chv_session_type` | `bHFSj8zpJhh` | `itns_usage`, `lsm`, `malarial_transmission` |
| `amd_iccm` | `xDAaZ6BmjbX` | `mrdt_cassette`, `act20_tape`, `act40_tape`, `act60_tape`, `act80_tape` |

Implementation rule:

- Store raw value and UID when available.
- Use the code/value above for normalized fields.
- Do not create a persistent option dimension unless more templates require it.

## Awareness Mapping

Source fields:

- `sessiondate`
- `chv_session_type`
- `lsm_awareds`
- `itns_usage_awareds`
- `malaria_transmission_awareds`

Current distribution:

| session type | rows | beneficiary field | beneficiary sum |
| --- | ---: | --- | ---: |
| `malarial_transmission` | 420 | `malaria_transmission_awareds` | 5,597 |
| `itns_usage` | 401 | `itns_usage_awareds` | 5,828 |
| `lsm` | 386 | `lsm_awareds` | 5,576 |

Atomic fact fields:

- `awareness_session_count = 1`
- `awareness_topic_code = chv_session_type`
- `awareness_beneficiaries_lsm = lsm_awareds`
- `awareness_beneficiaries_itns_usage = itns_usage_awareds`
- `awareness_beneficiaries_malaria_transmission = malaria_transmission_awareds`
- `awareness_beneficiaries_total = COALESCE(lsm_awareds,0) + COALESCE(itns_usage_awareds,0) + COALESCE(malaria_transmission_awareds,0)`

Aggregation rule:

- sum counts and beneficiary fields.
- topic counts use filtered sums/counts by `awareness_topic_code`.

## Case Register Mapping

Source fields:

- `visitdate`
- `age`
- `gender`
- `pregnant`
- `is_test_preformed`
- `testresult`
- `severity`
- `detectiontype`
- `treatment`
- `chv_cm_type_no`
- `prescribed_quantity`

Current project-scoped profile:

| metric | value |
| --- | ---: |
| case rows | 4,041 |
| tested yes | 4,021 |
| tested no | 20 |
| positive total (`pf/pv/mixed`) | 883 |
| positive `pf` | 826 |
| positive `pv` | 34 |
| positive `mixed` | 23 |
| negative | 3,138 |
| simple cases | 869 |
| severe cases | 14 |
| managed as treatment (`chv_cm_type_no='treatment'`) | 833 |
| referrals (`referral/referral_with_first_dose`) | 50 |
| medicine-given treatment rows (`act20/40/60/80`) | 831 |
| treatment stockout rows | 3 |
| prescribed quantity total | 500 |

Atomic fact fields:

- `case_row_count = 1`
- `case_tested_flag = is_test_preformed = 'yes'`
- `case_not_tested_flag = is_test_preformed = 'no'`
- `case_test_negative_flag = testresult = 'negative'`
- `case_positive_flag = testresult IN ('pf','pv','mixed')`
- `case_positive_pf_flag = testresult = 'pf'`
- `case_positive_pv_flag = testresult = 'pv'`
- `case_positive_mixed_flag = testresult = 'mixed'`
- `case_simple_flag = severity = 'SIMPLE'`
- `case_severe_flag = severity = 'SEVERE'`
- `case_detection_active_flag = detectiontype = 'ACTIVE'`
- `case_detection_reactive_flag = detectiontype = 'REACTIVE'`
- `case_managed_treatment_flag = chv_cm_type_no = 'treatment'`
- `case_referral_flag = chv_cm_type_no IN ('referral','referral_with_first_dose')`
- `case_referral_with_first_dose_flag = chv_cm_type_no = 'referral_with_first_dose'`
- `case_medicine_given_flag = treatment IN ('act20','act40','act60','act80')`
- `case_treatment_stockout_flag = treatment = 'stockout'`
- `case_prescribed_quantity = prescribed_quantity`
- `case_pregnant_flag = pregnant IS TRUE`

Aggregation rule:

- boolean flags aggregate with `SUM(CASE WHEN flag THEN 1 ELSE 0 END)`.
- `case_prescribed_quantity` aggregates with `SUM`, but keep it lower
  confidence until treatment quantity semantics are reviewed. Current values
  are sparse and inconsistent by ACT size.

Age / DOB handling:

- `mcase.age` is labeled "Age" in metadata but is stored as a 24-character
  ISO-like timestamp string.
- The first 10 characters parse as a DOB-like date for all 4,125 current case
  rows.
- 30 rows have derived DOB after visit date, so derived age needs a quality
  flag.
- Do not expose raw DOB in the reporting surface.
- First-pass case metrics may include:
  - `case_age_years_at_visit`
  - `case_age_band`
  - `case_under_5_flag`
  - `case_age_quality_flag`

Fields to keep as attributes but not first-pass additive metrics:

- `name`
- `comment`
- raw `age` / raw DOB.

## Stock Consumption Mapping

Source fields:

- `month`
- `amd_iccm`
- `quantity_from_previous_month`
- `newsupply`
- `qunatity_consumed`
- `redistributed_quantity`
- `lostcorrupt`
- `stocktake_quantity`
- `quantity_endofmonth`

Commodity values:

| commodity | meaning |
| --- | --- |
| `mrdt_cassette` | malaria RDT cassette |
| `act20_tape` | ACT 20 tape |
| `act40_tape` | ACT 40 tape |
| `act60_tape` | ACT 60 tape |
| `act80_tape` | ACT 80 tape |

Current project-scoped stock profile:

| commodity | rows | submissions | previous balance | received | consumed | redistributed | lost/corrupt | stocktake | ending balance |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| `mrdt_cassette` | 236 | 218 | 15 | 0 | 5 | 0 | 0 | 29,112 | 10 |
| `act80_tape` | 226 | 203 | 0 | 0 | 0 | 0 | 0 | 1,597 | 0 |
| `act20_tape` | 209 | 194 | 5 | 0 | 1 | 0 | 0 | 1,433 | 0 |
| `act60_tape` | 209 | 195 | 0 | 0 | 0 | 0 | 0 | 1,339 | 0 |
| `act40_tape` | 200 | 186 | 5 | 0 | 1 | 0 | 0 | 1,092 | 4 |

There are 326 root stock submission rows with `amd_iccm IS NULL`. They should be
retained for submission/report counting but excluded from commodity quantity
metrics.

Atomic fact fields:

- `stock_report_count = 1` for stock root/submission-level counting.
- `stock_commodity_code = amd_iccm`
- `stock_is_commodity_row = amd_iccm IS NOT NULL`
- `stock_is_root_row = amd_iccm IS NULL`
- `stock_previous_balance = quantity_from_previous_month`
- `stock_received = newsupply`
- `stock_consumed = qunatity_consumed`
- `stock_redistributed = redistributed_quantity`
- `stock_lost_corrupt = lostcorrupt`
- `stock_stocktake_quantity = stocktake_quantity`
- `stock_ending_balance = quantity_endofmonth`
- commodity flags/groups:
  - `stock_is_rdt = amd_iccm = 'mrdt_cassette'`
  - `stock_is_act = amd_iccm IN ('act20_tape','act40_tape','act60_tape','act80_tape')`

Aggregation rule:

- stock quantities aggregate by commodity and period with `SUM`.
- stock report counts should count distinct `submission_uid` or root rows,
  depending on the output:
  - submitted-work fact: preserve both root and commodity rows.
  - period fact: expose `stock_submission_count = COUNT(DISTINCT submission_uid)`
    and commodity row counts separately.

Stockout rule:

- Do not derive definitive stockout days from this table in first pass.
- Candidate indicators such as ending balance equals zero can be exposed as
  quality/support flags, but not as confirmed stockout metrics until reviewed.
- Case-register `treatment = 'stockout'` is a separate patient-level treatment
  stockout signal.

## Period Fact Metric Families

First-pass period mart should include:

Reporting/activity:

- `submitted_event_count`
- `submission_count`
- `active_reporting_flag`
- work-type submission/event counts.

Awareness:

- session counts by topic.
- beneficiary sums by topic.
- total beneficiaries.

Cases:

- case rows/patient rows.
- tested, not tested.
- negative, total positive, positive PF/PV/mixed.
- simple/severe.
- active/reactive detection.
- treatment-managed, medicine-given, referrals, referral with first dose.
- treatment stockout rows.

Stock:

- stock submissions.
- stock commodity row count.
- RDT and ACT commodity quantities.
- previous balance, received, consumed, redistributed, lost/corrupt, stocktake,
  ending balance.
- multiple stock reports in period flag.

## Low-Confidence Or Deferred Items

These should not block Task 3, but should be handled carefully:

- Pivot freshness: final facts still wait for pivot refresh or exception.
- `case_prescribed_quantity`: retain and sum, but do not use as a primary
  treatment-quality metric yet.
- `age`: keep raw; parse/band later if reporting needs it.
- stockout from stock balances: expose only as candidate/support flag until
  owner review.
- form metadata: keep narrow; do not create a full metadata mart.

## Task 2 Completion

Task 2 is complete for first-pass build purposes.

Next task:

- Task 3: build `iccm_work.chv_assignment_roster`.
