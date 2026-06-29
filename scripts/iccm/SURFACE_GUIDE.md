# ICCM / CHV Analytics Surface Guide

Date: 2026-06-29

This is the user guide for building Superset datasets, dashboards, and ad hoc
analytics from the current ICCM/CHV surface.

Use the tables in:

```sql
iccm_work
```

Do not build routine dashboards directly from `public`, `pivot`, or the legacy
pre-2026 `iccm` schema unless you are doing source QA.

## Short Answer

For most dashboard work:

- use `iccm_work.chv_period_fact` for CHV activity, cases, awareness, stock,
  trends, and district rollups.
- use `iccm_work.chv_completeness_fact` for reporting completeness and missing
  submissions.
- use `iccm_work.chv_submitted_work_fact` only when you need event-level
  drilldown or source reconciliation.
- use `iccm_work.chv_assignment_roster` for the current CHV roster and
  catchment hierarchy.
- use `iccm_work.chv_supervision_visit_fact` for supervision visits where CHVs
  are the target.
- use `iccm_work.chv_monthly_tfc_support_fact` for monthly district/coordinator
  TFC support reports.
- use `iccm_work.chv_hf_catchment_support_slice` only when an analysis needs the
  CHV catchment to HF relationship.

The main rule is simple: CHV-submitted work, completeness, supervision, monthly
TFC support, and HF relationships have different grains. Do not combine them
into one row-level table.

## Surface Map

```mermaid
flowchart TB
  ROSTER[chv_assignment_roster<br/>current CHV assignment/catchment roster]
  SUBMITTED[chv_submitted_work_fact<br/>atomic CHV-submitted work]
  PERIOD[chv_period_fact<br/>daily/monthly CHV reporting mart]
  COMPLETE[chv_completeness_fact<br/>expected vs actual reporting]
  SUP[chv_supervision_visit_fact<br/>CHV as supervision target]
  TFC[chv_monthly_tfc_support_fact<br/>monthly district/coordinator support]
  HF[chv_hf_catchment_support_slice<br/>CHV catchment to HF support slice]

  ROSTER --> SUBMITTED
  SUBMITTED --> PERIOD
  ROSTER --> COMPLETE
  SUBMITTED --> COMPLETE
  ROSTER --> HF
  PERIOD -. aggregate before HF grouping .-> HF
  COMPLETE -. aggregate before HF grouping .-> HF

  SUP -. support lane only .-> PERIOD
  TFC -. reconciliation lane only .-> PERIOD
```

## Current Build Snapshot

These counts are from the current built tables on 2026-06-29. They are useful
for orientation, not as permanent expected counts.

| table | rows | entity count | catchments | min date | max date |
| --- | ---: | ---: | ---: | --- | --- |
| `chv_assignment_roster` | 2,699 | 2,048 CHV teams | 2,406 |  |  |
| `chv_submitted_work_fact` | 7,281 | 237 CHV teams | 247 | 2025-02-09 | 2026-06-29 |
| `chv_period_fact` | 3,121 | 237 CHV teams | 247 | 2025-02-01 | 2026-06-29 |
| `chv_completeness_fact` | 1,037,113 | 2,048 CHV teams | 2,406 | 2025-11-01 | 2026-06-29 |
| `chv_supervision_visit_fact` | 473 | 241 target CHV codes |  | 2025-11-02 | 2025-12-30 |
| `chv_monthly_tfc_support_fact` | 1,240 | 332 target CHV codes |  | 2026-01-01 | 2026-05-01 |
| `chv_hf_catchment_support_slice` | 2,670 | 2,019 CHV teams | 2,406 |  |  |

Useful breakdowns:

| section | label | rows | secondary count |
| --- | --- | ---: | ---: |
| submitted work | `awareness` | 1,227 | 1,227 submissions |
| submitted work | `case_register` | 4,125 | 4,125 submissions |
| submitted work | `stock_consumption` | 1,929 | 439 submissions |
| period fact | `day` | 2,617 | 237 CHV teams |
| period fact | `month` | 504 | 237 CHV teams |
| completeness | `awareness:day` | 509,076 | 1,041 reported expected rows |
| completeness | `case_register:day` | 509,091 | 2,049 reported expected rows |
| completeness | `stock_consumption:month` | 18,946 | 222 reported expected rows |
| supervision | `supervision_502` | 228 | 228 visits |
| supervision | `supporting_supervision_501` | 245 | 245 visits |
| HF support | `MATCHED_RESOLVED_HF` | 2,669 | 2,405 catchments |
| HF support | `UNMATCHED_CHV_CATCHMENT` | 1 | 1 catchment |

## Table Choice

| question | start from | why |
| --- | --- | --- |
| Which CHVs are actively reporting? | `chv_completeness_fact` or `chv_period_fact` | Completeness answers expected vs actual. Period fact answers observed activity. |
| Which CHVs did not report? | `chv_completeness_fact` | Missing CHVs only appear in the expected-period surface. |
| How many cases were tested, positive, treated, or referred? | `chv_period_fact` | Metrics are already aggregated by CHV/catchment/period. |
| What happened in a specific submitted form? | `chv_submitted_work_fact` | Atomic source-row/event grain with lineage. |
| How many awareness sessions or beneficiaries were reported? | `chv_period_fact` | Awareness metrics are additive at period grain. |
| Are stock reports, balances, received quantities, or consumption changing? | `chv_period_fact` | Stock metrics are exposed by period without row-level joins to cases. |
| Which CHVs were supervised? | `chv_supervision_visit_fact` | CHV is the target, supervisor team is the actor. |
| What did district/coordinator TFC reports say for a CHV/month? | `chv_monthly_tfc_support_fact` | Monthly support/reconciliation lane. |
| How can CHV catchments be viewed by administering HF? | `chv_hf_catchment_support_slice` | Use only after aggregation to CHV/catchment period. |
| What is the current CHV roster and catchment hierarchy? | `chv_assignment_roster` | Current system assignment/catchment surface. |

## Core Rules

Missing reporting is not zero work.

- A missing daily case report is a completeness gap, not confirmed zero cases.
- A missing awareness report is a completeness gap, not confirmed zero sessions.
- A missing stock report is a completeness gap, not confirmed zero stock
  movement.

Use ratios from sums, not averages of row-level rates.

Examples:

```sql
sum(case_positive_count)::numeric / nullif(sum(case_tested_count), 0)
```

```sql
sum(CASE WHEN complete_flag THEN 1 ELSE 0 END)::numeric
  / nullif(sum(expected_submission_count), 0)
```

For `chv_completeness_fact`, use covered expected rows over expected rows for
reporting coverage. Keep `sum(actual_submission_count)` as submitted report
volume; it can exceed expected rows when multiple valid submissions occur in one
expected period.

Do not make row-level cross-topic joins.

- Do not join individual case rows to stock rows.
- Do not join awareness rows to case rows.
- Do not union supervision or TFC support rows into CHV-submitted work.
- Do not attach HF directly to atomic submitted-work rows.

For cross-topic analytics, aggregate to CHV-period or catchment-period first,
then compare metrics at that common grain.

## Table Reference

### `chv_assignment_roster`

Use for current CHV roster, catchment assignments, user counts, and org-unit
rollups.

Grain:

- one current-system CHV assignment scope.
- `assignment_scope_key` is the unique row key.
- includes explicit `team_without_assignment` rows for configured CHV teams that
  currently have no catchment assignment.

Common fields:

- CHV identity: `chv_team_uid`, `chv_team_code`, `chv_code_current`,
  `chv_team_name`
- assignment: `assignment_scope_key`, `assignment_scope_type`,
  `assignment_uid`, `assignment_active_flag`, `roster_active_flag`
- geography: `catchment_org_unit_uid`, `catchment_org_unit_code`,
  `catchment_org_unit_name`, `district_org_unit_code`,
  `district_org_unit_name`, `governorate_org_unit_code`,
  `governorate_org_unit_name`
- quality flags: `team_many_users_flag`, `team_code_duplicate_flag`,
  `catchment_missing_flag`, `team_many_active_assignments_flag`,
  `catchment_many_active_chv_assignments_flag`

Use `chv_team_uid` or `assignment_scope_key` for stable current-system joins.
Use `chv_code_current` as an operational label. CHV codes can be reused when a
new CHV takes over a past CHV code.

### `chv_submitted_work_fact`

Use for atomic CHV-submitted work and source drilldown.

Grain:

- one source row/event from CHV-submitted work.
- unique source identity: `event_id` and `source_row_id`.

Work types:

- `awareness`
- `case_register`
- `stock_consumption`

Time fields:

- primary analytical date: `business_date`
- month: `business_month`
- weekly support: `iso_year`, `iso_week_no`, `iso_week_start_date`,
  `iso_week_end_date`
- operational timestamps: `start_time`, `created_at`,
  `submission_creation_time`

Important metric families:

- awareness: `awareness_session_count`, `awareness_beneficiaries_total`,
  `awareness_beneficiaries_lsm`, `awareness_beneficiaries_itns_usage`,
  `awareness_beneficiaries_malaria_transmission`
- cases: `case_tested_flag`, `case_positive_flag`, `case_positive_pf_flag`,
  `case_positive_pv_flag`, `case_positive_mixed_flag`, `case_simple_flag`,
  `case_severe_flag`, `case_managed_treatment_flag`, `case_referral_flag`,
  `case_referral_with_first_dose_flag`, `case_treatment_stockout_flag`,
  `case_prescribed_quantity`
- age quality: `case_age_quality_flag`, `case_age_years_at_visit`,
  `case_age_band`
- stock: `stock_report_count`, `stock_commodity_row_count`,
  `stock_previous_balance`, `stock_received`, `stock_consumed`,
  `stock_redistributed`, `stock_lost_corrupt`, `stock_stocktake_quantity`,
  `stock_ending_balance`, `stock_is_rdt`, `stock_is_act`
- QA: `business_date_quality_flag`, `stock_quantity_quality_flag`,
  `stock_stocktake_extreme_flag`, `roster_match_flag`

Most dashboards should use `chv_period_fact` instead of this table. Use this
table when users need source-level drilldown, detailed QA, or form-level lineage.

### `chv_period_fact`

Use as the main analytics table for routine CHV dashboards.

Grain:

- `period_type`
- `period_start_date`
- CHV team
- assignment/catchment

Current period types:

- `day`
- `month`

Time fields:

- primary Superset time column: `period_start_date`
- period end: `period_end_date`
- calendar fields: `greg_year`, `greg_month`, `iso_year`, `iso_week_no`,
  `iso_week_start_date`, `iso_week_end_date`

Core dimensions:

- `chv_team_uid`, `chv_team_code`, `chv_code_current`, `chv_team_name`
- `assignment_scope_key`, `assigned_assignment_uid`
- `catchment_org_unit_code`, `catchment_org_unit_name`
- `district_org_unit_code`, `district_org_unit_name`
- `governorate_org_unit_code`, `governorate_org_unit_name`

Core metrics:

- reporting: `submitted_event_count`, `submission_count`,
  `active_reporting_flag`
- awareness: `awareness_session_count`, `awareness_beneficiaries_total`
- cases: `case_tested_count`, `case_not_tested_count`,
  `case_test_negative_count`, `case_positive_count`,
  `case_positive_pf_count`, `case_positive_pv_count`,
  `case_positive_mixed_count`, `case_simple_count`, `case_severe_count`,
  `case_managed_treatment_count`, `case_referral_count`,
  `case_referral_with_first_dose_count`, `case_treatment_stockout_count`,
  `case_under_5_count`, age-band counts
- stock: `stock_report_count`, `stock_commodity_row_count`,
  `stock_received`, `stock_consumed`, `stock_redistributed`,
  `stock_lost_corrupt`, `stock_stocktake_quantity`,
  `stock_ending_balance`, RDT/ACT-specific stock fields
- quality: `business_date_quality_issue_count`,
  `case_age_quality_issue_count`, `stock_quantity_quality_issue_count`,
  `stock_multiple_reports_flag`, `stock_stocktake_extreme_flag`

This table already carries the CHV/catchment/district/governorate dimensions
needed for most dashboards, so you usually do not need to join it to the roster.

### `chv_completeness_fact`

Use for expected vs actual reporting, missing CHVs, and reporting compliance.

Grain:

- one expected CHV/catchment/work type/expected period row.

Expected periods:

- case register: daily
- awareness: daily
- stock consumption: monthly

Time fields:

- primary Superset time column: `expected_period_start_date`
- period end: `expected_period_end_date`
- calendar fields: `greg_year`, `greg_month`, `iso_year`, `iso_week_no`,
  `iso_week_start_date`

Core metrics:

- `expected_submission_count`
- `actual_submission_count`
- `actual_event_count`
- `actual_case_row_count`
- `actual_awareness_session_count`
- `actual_stock_report_count`
- `actual_stock_commodity_row_count`
- `reported_flag`
- `complete_flag`
- `missing_flag`
- `multiple_submission_flag`
- `late_or_out_of_period_flag`
- `completeness_quality_flag`

Recommended Superset metrics:

```sql
sum(expected_submission_count)
```

```sql
sum(CASE WHEN complete_flag THEN 1 ELSE 0 END)
```

```sql
sum(CASE WHEN complete_flag THEN 1 ELSE 0 END)::numeric
  / nullif(sum(expected_submission_count), 0)
```

```sql
sum(actual_submission_count)
```

```sql
sum(CASE WHEN missing_flag THEN 1 ELSE 0 END)
```

Filter by `work_type` and `expected_period_type` before comparing
completeness. Daily case completeness and monthly stock completeness should not
be averaged together unless the business question explicitly asks for an
overall mixed reporting score.

`actual_submission_count` is submitted report volume. Do not use it as the
coverage numerator for expected-period reporting unless the dashboard explicitly
labels the result as a submission-volume ratio.

### `chv_supervision_visit_fact`

Use for supervision visits and frequent-visit analysis.

Grain:

- one supervision visit, identified by source table + `submission_uid` + target
  CHV org unit.

Roles:

- `supervisor_*` fields identify the actor team.
- `target_chv_*` fields identify the CHV being supervised.

Time fields:

- primary Superset time column: `business_date`
- month: `business_month`
- operational timestamps: `start_time`, `created_at`,
  `submission_creation_time`

Core metrics:

- `visit_count`
- `detail_event_count`
- supervision-observed sums such as `malaria_tested_cases_sum`,
  `malaria_positive_cases_sum`, `suspected_malaria_cases_sum`,
  `awareness_sessions_sum`, stock quantities, `stockout_days_sum`, and delivered
  material counts.

Do not treat these values as CHV-submitted work. They are support observations
from supervision forms.

### `chv_monthly_tfc_support_fact`

Use for district/coordinator monthly TFC support reporting and reconciliation.
TFC supervisors also report monthly values for the same broad service families
that CHVs submit through the app: cases, testing, positives, treatment,
referrals, stock, and education/awareness. Treat this as the supervisor-reported
monthly mirror lane, not as CHV-submitted work.

Grain:

- one monthly TFC support report submission + target CHV org unit.

Roles:

- `coordinator_*` fields identify the reporting actor.
- `target_chv_*` fields identify the CHV subject.

Time fields:

- primary Superset time column: `business_month`
- source business date: `business_date`

Core metrics:

- cases: `probable_cases`, `mrdt_tested_cases`, `confirmed_positive_cases`,
  `simple_malaria_cases_tfc`, `severe_malaria_cases_tfc`,
  `treated_cases_tfc`, `referred_cases_tfc`
- stock: `mrdt_opening_tfc`, `mrdt_received_tfc`, `mrdt_consumed_tfc`,
  `mrdt_discarded_tfc`, `mrdt_redistributed_tfc`, `mrdt_closing_tfc`,
  `mrdt_stockout_tfc`, corresponding ACT fields
- education: `lsm_educ_sessions`, `itns_usage_educ_sessions`,
  `malaria_transmission_educ_sessions`, `education_sessions_total`,
  `education_beneficiaries_total`

Use this table to compare supervisor-reported monthly values with
CHV-submitted work at CHV-month or catchment-month grain. Do not join it to
individual case or stock rows.

### `chv_hf_catchment_support_slice`

Use for HF-facing grouping and CHV catchment/HF intersection questions.

Grain:

- CHV roster assignment/catchment + resolved HF facility.

Join path:

- `chv_assignment_roster.catchment_org_unit_code`
- to deduplicated `surveillance_audit.hf_catchment_bridge.ppc_code`

Core fields:

- CHV/catchment: `assignment_scope_key`, `chv_team_uid`,
  `chv_code_current`, `catchment_org_unit_code`, `catchment_org_unit_name`,
  district/governorate fields
- HF: `hf_code`, `hf_name`, `hf_type`, `hf_owner`
- quality: `hf_match_status`, `unmatched_chv_catchment_flag`,
  `ppc_has_multiple_facilities_flag`, `district_code_mismatch_flag`,
  `bridge_rows_collapsed_count`

Current status:

- 2,669 matched resolved rows.
- 1 unmatched CHV catchment row.
- no current CHV catchment maps to multiple facilities after deduplication.

Safe use:

- use this table after aggregating CHV work or completeness to CHV/catchment
  period.
- use `hf_match_status` as a filter or QA breakdown.
- if `ppc_has_multiple_facilities_flag` becomes true after a future refresh,
  review HF rollups before publishing dashboards because metrics may duplicate.

## Superset Dataset Suggestions

Create these datasets first:

| Superset dataset | source table | time column | default filters |
| --- | --- | --- | --- |
| CHV Period Metrics | `iccm_work.chv_period_fact` | `period_start_date` | `period_type = 'month'` for administration, `period_type = 'day'` for daily activity |
| CHV Completeness | `iccm_work.chv_completeness_fact` | `expected_period_start_date` | choose one `work_type` and one `expected_period_type` |
| CHV Submitted Work Drilldown | `iccm_work.chv_submitted_work_fact` | `business_date` | one `work_type` at a time |
| CHV Roster | `iccm_work.chv_assignment_roster` | none | `roster_active_flag = true` when viewing active roster |
| CHV Supervision Visits | `iccm_work.chv_supervision_visit_fact` | `business_date` | optional `visit_type` |
| CHV Monthly TFC Support | `iccm_work.chv_monthly_tfc_support_fact` | `business_month` | none |
| CHV HF Catchment Support | `iccm_work.chv_hf_catchment_support_slice` | none | `hf_match_status = 'MATCHED_RESOLVED_HF'` for normal HF grouping |

Recommended metrics for `CHV Period Metrics`:

```sql
sum(submission_count)
```

```sql
sum(case_tested_count)
```

```sql
sum(case_positive_count)
```

```sql
sum(case_positive_count)::numeric / nullif(sum(case_tested_count), 0)
```

```sql
sum(case_managed_treatment_count)
```

```sql
sum(case_referral_count)
```

```sql
sum(awareness_session_count)
```

```sql
sum(awareness_beneficiaries_total)
```

```sql
sum(stock_received)
```

```sql
sum(stock_consumed)
```

Recommended metrics for `CHV Completeness`:

```sql
sum(expected_submission_count)
```

```sql
sum(CASE WHEN complete_flag THEN 1 ELSE 0 END)
```

```sql
sum(CASE WHEN complete_flag THEN 1 ELSE 0 END)::numeric
  / nullif(sum(expected_submission_count), 0)
```

```sql
sum(actual_submission_count)
```

```sql
sum(CASE WHEN missing_flag THEN 1 ELSE 0 END)
```

## Safe Join Patterns

Most dashboards should not need physical joins because `chv_period_fact` and
`chv_completeness_fact` already include CHV, catchment, district, and
governorate fields.

When HF grouping is needed, use a Superset SQL dataset that aggregates first,
then joins to `chv_hf_catchment_support_slice`.

Example monthly cases by HF:

```sql
WITH period_metrics AS (
    SELECT
        period_start_date,
        assignment_scope_key,
        catchment_org_unit_code,
        sum(case_tested_count) AS case_tested_count,
        sum(case_positive_count) AS case_positive_count,
        sum(case_managed_treatment_count) AS case_managed_treatment_count
    FROM iccm_work.chv_period_fact
    WHERE period_type = 'month'
    GROUP BY
        period_start_date,
        assignment_scope_key,
        catchment_org_unit_code
)
SELECT
    p.period_start_date,
    h.hf_code,
    h.hf_name,
    h.district_org_unit_code,
    h.district_org_unit_name,
    sum(p.case_tested_count) AS case_tested_count,
    sum(p.case_positive_count) AS case_positive_count,
    sum(p.case_managed_treatment_count) AS case_managed_treatment_count
FROM period_metrics p
JOIN iccm_work.chv_hf_catchment_support_slice h
    ON h.assignment_scope_key = p.assignment_scope_key
WHERE h.hf_match_status = 'MATCHED_RESOLVED_HF'
  AND NOT h.ppc_has_multiple_facilities_flag
GROUP BY
    p.period_start_date,
    h.hf_code,
    h.hf_name,
    h.district_org_unit_code,
    h.district_org_unit_name;
```

Example monthly case-report completeness by HF:

```sql
WITH completeness AS (
    SELECT
        date_trunc('month', expected_period_start_date)::date AS reporting_month,
        assignment_scope_key,
        work_type,
        expected_period_type,
        sum(expected_submission_count) AS expected_submission_count,
        sum(CASE WHEN complete_flag THEN 1 ELSE 0 END) AS covered_expected_count,
        sum(actual_submission_count) AS submitted_report_volume
    FROM iccm_work.chv_completeness_fact
    WHERE work_type = 'case_register'
      AND expected_period_type = 'day'
    GROUP BY
        date_trunc('month', expected_period_start_date)::date,
        assignment_scope_key,
        work_type,
        expected_period_type
)
SELECT
    c.reporting_month,
    h.hf_code,
    h.hf_name,
    sum(c.expected_submission_count) AS expected_submission_count,
    sum(c.covered_expected_count) AS covered_expected_count,
    sum(c.covered_expected_count)::numeric
        / nullif(sum(c.expected_submission_count), 0) AS reporting_coverage_rate,
    sum(c.submitted_report_volume) AS submitted_report_volume
FROM completeness c
JOIN iccm_work.chv_hf_catchment_support_slice h
    ON h.assignment_scope_key = c.assignment_scope_key
WHERE h.hf_match_status = 'MATCHED_RESOLVED_HF'
  AND NOT h.ppc_has_multiple_facilities_flag
GROUP BY
    c.reporting_month,
    h.hf_code,
    h.hf_name;
```

## Date Rules

Use the form-entered business date whenever the table provides it.

| table | primary date for BI |
| --- | --- |
| `chv_submitted_work_fact` | `business_date` |
| `chv_period_fact` | `period_start_date` |
| `chv_completeness_fact` | `expected_period_start_date` |
| `chv_supervision_visit_fact` | `business_date` |
| `chv_monthly_tfc_support_fact` | `business_month` |
| `chv_assignment_roster` | no analytical date |
| `chv_hf_catchment_support_slice` | no analytical date |

Weekly fields use ISO weeks from `dims.dim_calendar`; weeks start on Monday.
Monthly reporting uses Gregorian months.

## Refresh And Validation Order

After upstream `public` and `pivot` refreshes, rebuild in this order:

```bash
psql -d datarun_meta -v ON_ERROR_STOP=1 -f scripts/iccm/03_build_chv_assignment_roster.sql
psql -d datarun_meta -v ON_ERROR_STOP=1 -f scripts/iccm/04_check_chv_assignment_roster.sql
psql -d datarun_meta -v ON_ERROR_STOP=1 -f scripts/iccm/05_build_chv_submitted_work_fact.sql
psql -d datarun_meta -v ON_ERROR_STOP=1 -f scripts/iccm/06_check_chv_submitted_work_fact.sql
psql -d datarun_meta -v ON_ERROR_STOP=1 -f scripts/iccm/07_build_chv_period_fact.sql
psql -d datarun_meta -v ON_ERROR_STOP=1 -f scripts/iccm/08_check_chv_period_fact.sql
psql -d datarun_meta -v ON_ERROR_STOP=1 -f scripts/iccm/09_build_chv_completeness_fact.sql
psql -d datarun_meta -v ON_ERROR_STOP=1 -f scripts/iccm/10_check_chv_completeness_fact.sql
psql -d datarun_meta -v ON_ERROR_STOP=1 -f scripts/iccm/11_build_chv_supervision_visit_fact.sql
psql -d datarun_meta -v ON_ERROR_STOP=1 -f scripts/iccm/12_check_chv_supervision_visit_fact.sql
psql -d datarun_meta -v ON_ERROR_STOP=1 -f scripts/iccm/13_build_chv_monthly_tfc_support_fact.sql
psql -d datarun_meta -v ON_ERROR_STOP=1 -f scripts/iccm/14_check_chv_monthly_tfc_support_fact.sql
psql -d datarun_meta -v ON_ERROR_STOP=1 -f scripts/iccm/16_build_chv_hf_catchment_support_slice.sql
psql -d datarun_meta -v ON_ERROR_STOP=1 -f scripts/iccm/17_check_chv_hf_catchment_support_slice.sql
```

Before rebuilds that depend on pivots, run the source-readiness profile if
freshness is uncertain:

```bash
psql -d datarun_meta -v ON_ERROR_STOP=1 -f scripts/iccm/01_profile_iccm_context.sql
```

The HF support slice depends on the existing surveillance HF catchment bridge:

```text
surveillance_audit.hf_catchment_bridge
```

If the surveillance bridge is rebuilt or changed, rerun the ICCM HF support
slice check before publishing HF-facing dashboards.

## Known Caveats

- The `public` schema is the current system sync and can be fresher than pivot
  facts. Rebuild surfaces after upstream refreshes when current numbers matter.
- The legacy `iccm` schema is pre-2026 historical context, not the current CHV
  identity source.
- CHV codes are operational labels and can be reused. Use `chv_team_uid` and
  `assignment_scope_key` where stable current-system identity matters.
- CHVs without submissions are completeness issues and are represented in
  `chv_completeness_fact`, not as zero rows in submitted work.
- Stock reporting is mostly monthly, but not enforced. Multiple stock reports in
  a period are retained and flagged.
- Some columns can expose user labels, phone numbers, or target names. Hide
  those columns in general Superset datasets unless a dashboard explicitly needs
  them and access is appropriate.
- HF relationships are support/intersection analytics. They should not redefine
  CHV work grain or CHV catchment assignment.
