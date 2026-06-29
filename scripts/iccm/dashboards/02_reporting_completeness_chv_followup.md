# Reporting Completeness & CHV Follow-up Dashboard

Date: 2026-06-29
Status: planning brief

## Dashboard Job

This dashboard is the operational follow-up surface for reporting behavior. It
answers who was expected to report, who reported, who missed, and where the
reporting pattern is becoming a management problem.

This should be the first operational dashboard built because the credibility of
case, awareness, and stock analysis depends on understanding reporting coverage.

## Primary Audience

| audience | reason they open this dashboard | likely action |
| --- | --- | --- |
| District coordinators | Find CHVs or catchments that need follow-up | Contact CHVs, supervisors, or catchment focal points |
| CHV supervisors | See repeated non-reporting | Plan supervision or direct support |
| M&E officers | Assess reporting reliability | Decide whether a period/geography can be used for reporting |
| Data team | Investigate reporting exceptions | Review late, duplicate, or out-of-period submissions |

## Decision Questions

| decision | question the dashboard must answer | primary metric family |
| --- | --- | --- |
| Who needs immediate follow-up? | Which CHVs have missing expected reports in the selected period? | Missing count |
| Which areas have weak reporting? | Which districts/catchments have the lowest reporting coverage rate? | Coverage rate |
| Is the problem recent or persistent? | Which CHVs are repeatedly missing across days/months? | Repeated missing periods |
| Which reporting stream is weak? | Are gaps concentrated in case, awareness, or stock reporting? | Work type completeness |
| Are reported submissions clean? | Are there late, out-of-period, or work-type-specific multiple-submission conditions? | Completeness quality flags |

## Primary Superset Datasets

| dataset | source table | time column | dashboard use |
| --- | --- | --- | --- |
| CHV Completeness | `iccm_work.chv_completeness_fact` | `expected_period_start_date` | Main dashboard source |
| CHV Submitted Work Drilldown | `iccm_work.chv_submitted_work_fact` | `business_date` | Source/event detail after a user selects a CHV or period |
| CHV Roster | `iccm_work.chv_assignment_roster` | none | Roster context when a separate roster lookup is needed |

Default analytical view:

- case register completeness uses `work_type = 'case_register'` and
  `expected_period_type = 'day'`
- stock completeness uses `work_type = 'stock_consumption'` and
  `expected_period_type = 'month'`
- daily and monthly expectations are shown in separate sections or controlled
  through explicit filters
- reporting coverage is based on expected-period rows, not raw submission
  volume
- `actual_submission_count` remains useful as submitted report volume and can
  exceed expected rows, especially for case register

## Metric Set

| metric | expression |
| --- | --- |
| Expected reporting periods | `sum(expected_submission_count)` |
| Covered reporting periods | `sum(CASE WHEN complete_flag THEN 1 ELSE 0 END)` |
| Reporting coverage rate | `sum(CASE WHEN complete_flag THEN 1 ELSE 0 END)::numeric / nullif(sum(expected_submission_count), 0)` |
| Submitted report volume | `sum(actual_submission_count)` |
| Missing expected rows | `sum(CASE WHEN missing_flag THEN 1 ELSE 0 END)` |
| Complete expected rows | `sum(CASE WHEN complete_flag THEN 1 ELSE 0 END)` |
| Reported expected rows | `sum(CASE WHEN reported_flag THEN 1 ELSE 0 END)` |
| Multiple-submission review rows | `sum(CASE WHEN multiple_submission_flag THEN 1 ELSE 0 END)`, interpreted by `work_type` |
| Late/out-of-period rows | `sum(CASE WHEN late_or_out_of_period_flag THEN 1 ELSE 0 END)` |

Metric rules:

- Use `in_expected_scope_flag` for routine coverage and ranking views.
- Exclude `TEAM_WITHOUT_ASSIGNMENT` rows from district/catchment rollups unless
  the question is specifically about unassigned configured CHVs.
- Do not use `sum(actual_submission_count)` as the coverage numerator for daily
  case-register reporting.
- Treat case-register multiple submissions as workload/source volume context
  unless an owner-approved duplicate rule exists.

Useful dimensions:

- `work_type`
- `expected_period_type`
- `expected_period_start_date`
- `expected_period_end_date`
- `chv_team_uid`
- `chv_team_code`
- `chv_code_current`
- `chv_team_name`
- `assignment_scope_key`
- `catchment_org_unit_code`
- `catchment_org_unit_name`
- `district_org_unit_code`
- `district_org_unit_name`
- `governorate_org_unit_code`
- `governorate_org_unit_name`

## Layout Plan

### Section 1: Reporting Coverage Status

Purpose: show whether reporting is strong enough for the selected scope.

Charts:

1. Reporting coverage rate KPI
2. Expected reporting periods KPI
3. Covered reporting periods KPI
4. Missing expected rows KPI
5. Submitted report volume KPI
6. Late/out-of-period rows KPI

Recommended comparison: current selected period versus previous equivalent
period.

Multiple-submission counts should not be placed in the headline KPI band for
case-register completeness. Put them in the review section with work-type
context.

### Section 2: Completeness Over Time

Purpose: show whether reporting is improving, worsening, or unstable.

Charts:

1. Daily completeness trend for case register
2. Daily completeness trend for awareness
3. Monthly completeness trend for stock consumption
4. Submitted volume versus covered expected-period trend

For daily charts, a 7-day rolling average can help supervisors see pattern
without hiding exact daily gaps.

### Section 3: District and Catchment Heatmap

Purpose: identify weak geographies quickly.

Charts:

1. District completeness heatmap by week/month
2. Catchment completeness table ranked by lowest completeness
3. Governorate/district drilldown bar chart

Suggested table columns:

- governorate
- district
- catchment
- expected reporting periods
- covered reporting periods
- reporting coverage rate
- submitted report volume
- missing expected rows
- late/out-of-period rows

### Section 4: CHV Follow-up Worklist

Purpose: give supervisors a concrete list to act on.

Charts:

1. Missing CHV table
2. Repeated-missing CHV table
3. CHV reporting history table for selected CHV

Suggested missing CHV table columns:

- district
- catchment
- CHV code
- CHV team name
- work type
- expected period start
- expected period end
- expected count
- covered flag
- actual count as submitted report volume
- missing flag
- completeness quality flag

Repeated-missing logic can be built in Superset where possible, but a SQL
dataset may be better if users need "missed 3 or more expected periods in the
last 7 days" style rules.

### Section 5: Submission Exception Review

Purpose: separate normal non-reporting follow-up from data quality follow-up.

Charts:

1. Late/out-of-period exception table
2. Completeness quality flag breakdown
3. Multiple-submission review table split by work type
4. Link or filtered table into submitted-work drilldown

This section should help an M&E officer decide whether the problem is field
follow-up, data correction, workload interpretation, or source-date
interpretation.

Multiple-submission interpretation:

- `case_register`: usually volume/workload context unless a duplicate rule is
  approved.
- `stock_consumption`: review more closely because stock reporting is monthly.
- `awareness`: review with activity/session expectations before labeling as an
  error.

## Filters

| filter | default | applies to |
| --- | --- | --- |
| Expected period date range | latest complete month or latest 30 days | all completeness charts |
| Work type | case register | all completeness charts |
| Expected period type | based on selected work type | all completeness charts |
| Expected scope | in expected scope | routine coverage and ranking charts |
| Governorate | all | geography and CHV tables |
| District | all | geography and CHV tables |
| Catchment | all | catchment and CHV tables |
| CHV team/code | all | CHV tables and drilldown |
| Missing flag | all, with quick filter for true | follow-up worklists |
| Quality flags | all | exception review |

## Interaction Flow

1. User selects work type and period.
2. User checks completeness status and trend.
3. User identifies weak district/catchment.
4. User opens CHV follow-up worklist for that scope.
5. User checks submitted volume when coverage and activity do not align.
6. User checks exception review if counts look inconsistent.
7. User drills into submitted-work records only when source-level detail is
   needed.

## Superset Build Order

1. Build completeness dataset coverage and submitted-volume metrics.
2. Build KPI band.
3. Build trend charts for each work type/period type.
4. Build district and catchment ranking views.
5. Build CHV follow-up worklist.
6. Add exception tables.
7. Add drilldown link or filtered submitted-work table.

## Acceptance Criteria

- A supervisor can produce a follow-up list for a district and period in under
  two filter changes.
- Completeness by case, awareness, and stock can be reviewed without mixing
  daily and monthly expectations.
- Repeated non-reporting is visible at CHV/catchment level.
- Late/out-of-period reports are visible without overwhelming routine follow-up.
- Multiple submissions are visible with work-type interpretation and are not
  treated as a default case-register error.
- Coverage rates use covered expected rows over expected rows, not submitted
  volume over expected rows.
