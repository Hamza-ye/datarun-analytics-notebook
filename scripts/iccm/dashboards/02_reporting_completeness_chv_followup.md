# Reporting Completeness & CHV Follow-up Dashboard

Date: 2026-06-29
Status: planning brief

## Contract Position

This is the first operational Superset dashboard to build from
[00_chv_reporting_operations_contract.md](/home/hamza/datarun_analytics/scripts/iccm/dashboards/00_chv_reporting_operations_contract.md).
It is the place where the CHV reporting source, scope, grain, period semantics,
and follow-up statuses become visible before executive or trend dashboards depend
on the numbers.

Contract guardrails:

- CHV completeness is the canonical reporting/adoption control.
- Missing CHV reporting is not zero service delivery.
- Rostered-not-yet-reporting CHVs are separated from CHVs with app/prior
  reporting signals who missed the selected period.
- TFC monthly reports may appear only as a labeled support/fallback or
  reconciliation signal.
- Daily case and awareness expectations must not be mixed with monthly stock
  expectations unless the view explicitly labels the mixed score.
- Every KPI must drill to expected CHV/reporting-period rows or source events.

## Dashboard Job

This dashboard is the operational follow-up surface for CHV app adoption and
reporting behavior. It answers who is on the roster, who appears app-ready from
available user/activation fields, who was expected to report, who reported, who
missed, and where the reporting pattern is becoming a management problem.

This should be the first operational dashboard built because the credibility of
case, awareness, and stock analysis depends on understanding reporting coverage.

## Primary Audience

| audience | reason they open this dashboard | likely action |
| --- | --- | --- |
| District coordinators | Find CHVs or catchments that need follow-up | Contact CHVs, supervisors, or catchment focal points |
| TFC supervisors | See CHVs under their support area with repeated non-reporting or no observed app use | Plan supervision or direct support |
| M&E officers | Assess reporting reliability | Decide whether a period/geography can be used for reporting |
| Data team | Investigate reporting exceptions | Review late, duplicate, or out-of-period submissions |

## Decision Questions

| decision | question the dashboard must answer | primary metric family |
| --- | --- | --- |
| Who needs immediate follow-up? | Which CHVs have missing expected reports in the selected period? | Missing count |
| Who has not yet entered the app reporting stream? | Which rostered CHVs have no observed submissions, no user, or no activated user where roster fields support it? | Roster/adoption |
| Which areas have weak reporting? | Which districts/catchments have the lowest completeness rate? | Completeness rate |
| Is the problem recent or persistent? | Which CHVs are repeatedly missing across days/months? | Repeated missing periods |
| Which reporting stream is weak? | Are gaps concentrated in case, awareness, or stock reporting? | Work type completeness |
| Are reported submissions clean? | Are there late, multiple, or out-of-period submissions? | Completeness quality flags |

## Primary Superset Datasets

| dataset | source table | time column | dashboard use |
| --- | --- | --- | --- |
| CHV Completeness | `iccm_work.chv_completeness_fact` | `expected_period_start_date` | Main dashboard source |
| CHV Submitted Work Drilldown | `iccm_work.chv_submitted_work_fact` | `business_date` | Source/event detail after a user selects a CHV or period |
| CHV Roster | `iccm_work.chv_assignment_roster` | none | Roster, assignment, user, and activation context |
| CHV Monthly TFC Support | `iccm_work.chv_monthly_tfc_support_fact` | `business_month` | Optional support/fallback indicator after aggregation to a comparable month grain |

Default analytical view:

- case register completeness uses `work_type = 'case_register'` and
  `expected_period_type = 'day'`
- the default case-register period is current month-to-date
- stock completeness uses `work_type = 'stock_consumption'` and
  `expected_period_type = 'month'`
- daily and monthly expectations are shown in separate sections or controlled
  through explicit filters
- TFC support is compared only at CHV-month, catchment-month, or district-month
  grain and is never merged into CHV canonical completeness totals

## Metric Set

| metric | expression |
| --- | --- |
| Expected submissions | `sum(expected_submission_count)` |
| Actual submissions | `sum(actual_submission_count)` |
| Completeness rate | `sum(actual_submission_count)::numeric / nullif(sum(expected_submission_count), 0)` |
| Missing expected rows | `sum(CASE WHEN missing_flag THEN 1 ELSE 0 END)` |
| Complete expected rows | `sum(CASE WHEN complete_flag THEN 1 ELSE 0 END)` |
| Reported expected rows | `sum(CASE WHEN reported_flag THEN 1 ELSE 0 END)` |
| Multiple submission rows | `sum(CASE WHEN multiple_submission_flag THEN 1 ELSE 0 END)` |
| Late/out-of-period rows | `sum(CASE WHEN late_or_out_of_period_flag THEN 1 ELSE 0 END)` |
| Rostered CHV teams | distinct `chv_team_uid` from roster |
| CHV teams with users | `sum(CASE WHEN team_has_user_flag THEN 1 ELSE 0 END)` at roster grain |
| Activated users | `sum(team_activated_user_count)` at roster grain |
| TFC fallback available rows | count of comparable CHV-month or district-month rows where CHV reporting is missing and TFC support exists |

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

### Section 1: Completeness Status

Purpose: show whether reporting is strong enough for the selected scope.

Charts:

1. Completeness rate KPI
2. Expected submissions KPI
3. Actual submissions KPI
4. Missing expected rows KPI
5. Multiple submission rows KPI
6. Late/out-of-period rows KPI

### Section 1A: Roster And App-Readiness Context

Purpose: separate non-reporting follow-up from rollout/adoption follow-up.

Charts:

1. Rostered CHV teams by district
2. CHV teams with users and activated users where roster fields support it
3. CHV teams with any observed app submission
4. District table comparing rostered CHVs, activated users, and reporting CHVs

If actual app-install status exists in a different source later, add it here;
until then, user and activated-user fields are only operational proxies.

Recommended comparison: current selected period versus previous equivalent
period.

### Section 2: Completeness Over Time

Purpose: show whether reporting is improving, worsening, or unstable.

Charts:

1. Daily completeness trend for case register
2. Daily completeness trend for awareness
3. Monthly completeness trend for stock consumption
4. Actual versus expected submission trend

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
- expected submissions
- actual submissions
- completeness rate
- missing expected rows
- multiple submission rows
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
- roster user / activated-user context where available
- work type
- expected period start
- expected period end
- expected count
- actual count
- missing flag
- completeness quality flag

Repeated-missing logic can be built in Superset where possible, but a SQL
dataset may be better if users need "missed 3 or more expected periods in the
last 7 days" style rules.

### Section 4A: TFC Support / Reconciliation Indicator

Purpose: show whether a CHV/month or district/month has supervisor-reported TFC
support data when CHV reporting is missing.

Charts:

1. Missing CHV rows with TFC fallback indicator
2. District-month table showing CHV expected/submitted/missing beside TFC
   support report count
3. Side-by-side values only after both lanes are aggregated to a common month
   grain

Do not label TFC values as CHV-reported. Until a formal conflict threshold is
approved, use `comparison_needed` rather than `conflict_needs_review`.

### Section 5: Submission Exception Review

Purpose: separate normal non-reporting follow-up from data quality follow-up.

Charts:

1. Multiple submission exception table
2. Late/out-of-period exception table
3. Completeness quality flag breakdown
4. Link or filtered table into submitted-work drilldown

This section should help an M&E officer decide whether the problem is field
follow-up, data correction, or interpretation.

## Filters

| filter | default | applies to |
| --- | --- | --- |
| Expected period date range | current month-to-date | all completeness charts |
| Work type | case register | all completeness charts |
| Expected period type | based on selected work type | all completeness charts |
| Governorate | all | geography and CHV tables |
| District | all | geography and CHV tables |
| Catchment | all | catchment and CHV tables |
| CHV team/code | all | CHV tables and drilldown |
| Missing flag | all, with quick filter for true | follow-up worklists |
| Quality flags | all | exception review |
| Roster/app-readiness flags | all | roster and adoption sections |
| Source status | CHV canonical, TFC fallback available, comparison needed | support/reconciliation section |

## Interaction Flow

1. User selects work type and period.
2. User checks completeness status and trend.
3. User identifies weak district/catchment.
4. User opens CHV follow-up worklist for that scope.
5. User checks TFC support/fallback only for missing CHV reporting or comparison
   review.
6. User checks exception review if counts look inconsistent.
7. User drills into submitted-work records only when source-level detail is
   needed.

## Superset Build Order

1. Build completeness dataset metrics.
2. Build roster/adoption metrics from `chv_assignment_roster`.
3. Build KPI band and roster/app-readiness section.
4. Build trend charts for each work type/period type.
5. Build district and catchment ranking views.
6. Build CHV follow-up worklist.
7. Add TFC fallback indicator only after the comparable month-grain query is
   reviewed.
8. Add exception tables.
9. Add drilldown link or filtered submitted-work table.

## Acceptance Criteria

- A supervisor can produce a follow-up list for a district and period in under
  two filter changes.
- Completeness by case, awareness, and stock can be reviewed without mixing
  daily and monthly expectations.
- Rostered CHVs with no observed app reporting, no user, or no activated user
  where fields support it can be separated from routine missing-report follow-up.
- Repeated non-reporting is visible at CHV/catchment level.
- Exceptions such as multiple submissions and late/out-of-period reports are
  visible without overwhelming routine follow-up.
- TFC support/fallback indicators are labeled separately and do not alter CHV
  completeness totals.
- Drilldown rows reconcile to KPI totals for the selected scope, work type, and
  period.
