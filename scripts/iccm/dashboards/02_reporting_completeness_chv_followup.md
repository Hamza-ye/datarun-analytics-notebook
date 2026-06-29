# Reporting Completeness & CHV Follow-up Dashboard

Date: 2026-06-29
Status: planning brief

Updated 2026-06-30: first dashboard scope is monthly CHV-canonical coverage and
CHV service volume. TFC support/reconciliation is deferred from the first metric
set.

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
- TFC monthly reports are not part of the first dashboard metric set. They may
  be profiled only for future operational scoping or later reconciliation.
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
| Which areas have weak reporting? | Which districts/catchments have the lowest CHV-day coverage rate? | CHV-day coverage |
| Is the problem recent or persistent? | Which CHVs are repeatedly missing across days/months? | Repeated missing periods |
| Which reporting stream is weak? | Are gaps concentrated in case, awareness, or stock reporting? | Work type completeness |
| Are reported submissions clean? | Are there late or out-of-period submissions? | Completeness quality flags |
| What service volume was reported? | How many case submissions, tests, positives, treatments, and referrals were CHV-submitted in the month? | CHV period metrics |

## Primary Superset Datasets

| dataset | source table | time column | dashboard use |
| --- | --- | --- | --- |
| CHV Completeness | `iccm_work.chv_completeness_fact` | `expected_period_start_date` | Main coverage source, aggregated to reporting month |
| CHV Period Metrics | `iccm_work.chv_period_fact` | `period_start_date` | Monthly CHV-submitted service volume |
| CHV Submitted Work Drilldown | `iccm_work.chv_submitted_work_fact` | `business_date` | Source/event detail after a user selects a CHV or period |
| CHV Roster | `iccm_work.chv_assignment_roster` | none | Roster, assignment, user, and activation context |
| CHV Monthly TFC Support | `iccm_work.chv_monthly_tfc_support_fact` | `business_month` | Deferred from first dashboard metrics |

TFC operational scope note:

- TFC may later provide a filter-only target CHV-month scope, but not a metric
  lane in the first dashboard.
- The current filter profile is recorded in
  [tfc_chv_operational_filter_profile_2026-06-30.md](/home/hamza/datarun_analytics/scripts/iccm/dashboards/tfc_chv_operational_filter_profile_2026-06-30.md).
- If this filter is added later, use distinct target CHV-month/team rows and
  filter CHV coverage by `reporting_month` and `chv_team_uid`. Do not join TFC
  report rows directly to CHV coverage rows.

Default analytical view:

- case register completeness uses `work_type = 'case_register'` and
  `expected_period_type = 'day'`
- the first dashboard reporting period is Gregorian `reporting_month`
- the default case-register view is the latest complete month
- current month-to-date can be added only as a clearly labeled quick view
- stock completeness uses `work_type = 'stock_consumption'` and
  `expected_period_type = 'month'`
- daily and monthly expectations are shown in separate sections or controlled
  through explicit filters
- TFC support is deferred and is never merged into CHV canonical completeness
  totals

## Metric Set

| metric | expression |
| --- | --- |
| Expected CHV-days | `sum(expected_submission_count)` after aggregating daily case-register rows to `reporting_month` |
| Reported CHV-days | `sum(CASE WHEN reported_flag THEN 1 ELSE 0 END)` |
| CHV-day coverage rate | `sum(CASE WHEN reported_flag THEN 1 ELSE 0 END)::numeric / nullif(sum(expected_submission_count), 0)` |
| Missing CHV-days | `sum(CASE WHEN missing_flag THEN 1 ELSE 0 END)` |
| Complete expected rows | `sum(CASE WHEN complete_flag THEN 1 ELSE 0 END)` when a complete-row count is explicitly needed |
| Late/out-of-period rows | `sum(CASE WHEN late_or_out_of_period_flag THEN 1 ELSE 0 END)` |
| Case submissions | `sum(case_submission_count)` from `chv_period_fact` where `period_type = 'month'` |
| Cases tested | `sum(case_tested_count)` from monthly `chv_period_fact` |
| Positive cases | `sum(case_positive_count)` from monthly `chv_period_fact` |
| Treated cases | `sum(case_managed_treatment_count)` from monthly `chv_period_fact` |
| Referred cases | `sum(case_referral_count)` from monthly `chv_period_fact` |
| Rostered CHV teams | distinct `chv_team_uid` from roster |
| CHV teams with users | `sum(CASE WHEN team_has_user_flag THEN 1 ELSE 0 END)` at roster grain |
| Activated users | `sum(team_activated_user_count)` at roster grain |
| Same-day multiple case-submission CHV-days | optional workload context only; not a default exception KPI |

Useful dimensions:

- `work_type`
- `expected_period_type`
- `reporting_month` derived from `expected_period_start_date`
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

### Section 1: Monthly CHV Coverage Status

Purpose: show whether reporting is strong enough for the selected scope.

Charts:

1. CHV-day coverage rate KPI
2. Expected CHV-days KPI
3. Reported CHV-days KPI
4. Missing CHV-days KPI
5. Late/out-of-period rows KPI

### Section 1B: Monthly CHV Case-Register Volume

Purpose: show CHV-submitted service volume without using volume as coverage.

Charts:

1. Case submissions KPI
2. Cases tested KPI
3. Positive cases KPI
4. Treated cases KPI
5. Referred cases KPI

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

1. Monthly CHV-day coverage trend for case register
2. Monthly CHV-day coverage trend for awareness, when added
3. Monthly completeness trend for stock consumption, separately labeled
4. Monthly CHV service volume trend from `chv_period_fact`

Daily source rows may support drilldown, but the first dashboard trend should
stay monthly.

### Section 3: District and Catchment Heatmap

Purpose: identify weak geographies quickly.

Charts:

1. District coverage heatmap by reporting month
2. Catchment coverage table ranked by lowest CHV-day coverage
3. Governorate/district drilldown bar chart

Suggested table columns:

- governorate
- district
- catchment
- expected CHV-days
- reported CHV-days
- CHV-day coverage rate
- missing CHV-days
- case submissions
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
- actual count, for source-row drilldown only
- missing flag
- completeness quality flag

Repeated-missing logic can be built in Superset where possible, but a SQL
dataset may be better if users need "missed 3 or more expected periods in the
last 7 days" style rules.

### Section 4A: Deferred TFC Scope Filter

Purpose: keep the future TFC operational-scope option explicit without adding
TFC support or reconciliation metrics to the first dashboard.

Deferred filter only:

1. Optional `has_tfc_scope_for_month` filter.
2. Optional TFC coordinator/team filter based on a distinct target CHV-month
   scope map.

Do not build this section in the first dashboard.

### Section 5: Submission Exception Review

Purpose: separate normal non-reporting follow-up from data quality follow-up.

Charts:

1. Late/out-of-period exception table
2. Completeness quality flag breakdown
3. Optional same-day multiple case-submission workload table, clearly labeled
   and not treated as duplicate/error by default
4. Link or filtered table into submitted-work drilldown

This section should help an M&E officer decide whether the problem is field
follow-up, data correction, or interpretation.

## Filters

| filter | default | applies to |
| --- | --- | --- |
| Reporting month | latest complete Gregorian month | all first-dashboard charts |
| Work type | case register | all completeness charts |
| Expected period type | based on selected work type | all completeness charts |
| Governorate | all | geography and CHV tables |
| District | all | geography and CHV tables |
| Catchment | all | catchment and CHV tables |
| CHV team/code | all | CHV tables and drilldown |
| Missing flag | all, with quick filter for true | follow-up worklists |
| Quality flags | all | exception review |
| Roster/app-readiness flags | all | roster and adoption sections |
| Source status | CHV canonical | TFC support/reconciliation is deferred |

## Interaction Flow

1. User selects work type and reporting month.
2. User checks completeness status and trend.
3. User identifies weak district/catchment.
4. User opens CHV follow-up worklist for that scope.
5. User checks monthly service volume beside coverage.
6. User checks exception review if counts look inconsistent.
7. User drills into submitted-work records only when source-level detail is
   needed.

## Superset Build Order

1. Build monthly CHV coverage dataset metrics.
2. Build roster/adoption metrics from `chv_assignment_roster`.
3. Build monthly CHV service volume metrics from `chv_period_fact`.
4. Build KPI bands and roster/app-readiness section.
5. Build district and catchment ranking views.
6. Build CHV follow-up worklist.
7. Add exception tables.
8. Add drilldown link or filtered submitted-work table.
9. Add TFC support/reconciliation only after a later owner decision.

## Acceptance Criteria

- A supervisor can produce a follow-up list for a district and period in under
  two filter changes.
- Completeness by case, awareness, and stock can be reviewed without mixing
  daily and monthly expectations.
- Rostered CHVs with no observed app reporting, no user, or no activated user
  where fields support it can be separated from routine missing-report follow-up.
- Repeated non-reporting is visible at CHV/catchment level.
- Late/out-of-period reports are visible without overwhelming routine
  follow-up.
- Same-day multiple case submissions are not treated as a default quality error.
- TFC support/fallback indicators are not part of the first dashboard and do
  not alter CHV completeness totals if added later.
- Drilldown rows reconcile to KPI totals for the selected scope, work type, and
  period.
