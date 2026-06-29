# CHV Reporting Operations Dashboard Contract

Date: 2026-06-29
Status: first-slice contract

## Dashboard

CHV Reporting Operations

## Audience

| audience | decision posture | likely action |
| --- | --- | --- |
| TFC user / supervisor | Needs to know which CHVs under scope have reported, missed, or need support. | Follow up with CHVs, plan support, or escalate reporting gaps. |
| District or regional supervisor | Needs a scoped operational picture across catchments and CHVs. | Prioritize weak catchments, repeated missing reporters, and rollout gaps. |
| M&E officer | Needs to decide whether current-period metrics are trustworthy. | Review missingness, duplicates, late submissions, and reconciliation flags. |

National leadership and external reporting are not the first audience. They can
use the executive overview only after this operational contract is accepted.

## Access Model

When published, dashboard scope should follow the operational hierarchy. A TFC
user or supervisor should see only the CHVs and catchments under their level;
district, regional, and national users get progressively broader scopes
according to Superset roles and filters. Dashboard filters help navigation, but
they are not a substitute for the authorization model.

## Primary Decision

Identify CHVs under the selected scope who reported, did not report, reported
late, reported more than expected, or require follow-up because TFC support data
exists while CHV-submitted reporting is missing.

## Canonical Source

CHV reports are the canonical operational source for CHV-submitted service,
case, awareness, and CHV stock metrics.

Primary tables:

- `iccm_work.chv_completeness_fact`
- `iccm_work.chv_period_fact`
- `iccm_work.chv_submitted_work_fact`
- `iccm_work.chv_assignment_roster`

## Supporting Sources

TFC monthly data is a support and reconciliation lane. It may be shown when CHV
reporting is missing or needs comparison, but it must be labeled as
TFC-reported and must not overwrite CHV-submitted facts.

Supporting tables:

- `iccm_work.chv_monthly_tfc_support_fact`
- `iccm_work.chv_supervision_visit_fact`
- `iccm_work.chv_hf_catchment_support_slice`, only for HF grouping after safe
  aggregation to CHV/catchment period

## Reporting Grain

The first slice uses this grain:

```text
CHV assignment scope x work type x expected reporting period x operational scope
```

Concrete key fields:

- `assignment_scope_key`
- `chv_team_uid`
- `chv_code_current`
- `catchment_org_unit_code`
- `district_org_unit_code`
- `governorate_org_unit_code`
- `work_type`
- `expected_period_type`
- `expected_period_start_date`
- `expected_period_end_date`

Do not compare or combine support lanes until both sides are aggregated to a
common CHV-month, catchment-month, district-month, or selected equivalent grain.

## Reporting Period

| work type | period type | first-slice rule |
| --- | --- | --- |
| `case_register` | day | Daily expected reporting row from `chv_completeness_fact`. |
| `awareness` | day | Daily expected reporting row from `chv_completeness_fact`. |
| `stock_consumption` | month | Monthly expected reporting row from `chv_completeness_fact`. |
| TFC monthly support | month | Support lane only, aligned to CHV-month or district-month for comparison. |

Time semantics:

- The selected period filter uses `expected_period_start_date` for completeness.
- The default first-slice period is current month-to-date for daily
  completeness.
- CHV activity trends use `period_start_date`.
- Submitted-work drilldown uses `business_date`.
- TFC monthly support uses `business_month`.
- Operational timestamps such as `start_time`, `created_at`, and
  `submission_creation_time` are lineage and freshness fields, not the default
  reporting period.

Late threshold:

- First slice uses the existing `late_or_out_of_period_flag`.
- If a calendar cutoff rule is later approved, add it to the completeness
  surface or a named SQL dataset before using it in charts.

## Implementation Boundary

Use Superset for dashboard assembly, chart configuration, filters, and
dashboard-specific virtual datasets. Recommend a durable `iccm_work` change only
when the dashboard exposes a reusable source/fact need that would otherwise
force complex, duplicated, or fragile Superset logic. Existing `iccm_work`
surfaces remain the starting point.

## Role Classification

| lane | role | rule |
| --- | --- | --- |
| CHV submitted work | Canonical operational source | Default source for service delivery, case, awareness, and CHV stock metrics. |
| CHV completeness | Canonical reporting/adoption control | Shows expected vs actual, missing reports, newly rostered or not-yet-reporting CHVs, and reporting rollout gaps. Missing is not zero work. |
| CHV roster | Canonical current assignment/adoption context | Defines CHV/catchment/district scope; user and activation fields are app-readiness proxies, not proof of work. |
| TFC monthly reports | Support and reconciliation lane | Supervisor-reported monthly values for CHVs under their level. Useful for monitoring and gap review, but not a replacement for CHV-submitted facts. |
| TFC fallback | Conditional interpretation aid | Can be shown when CHV has no report, but must be labeled as TFC-reported and excluded from CHV canonical totals. |
| Supervision visits | Support lane | Shows supervision activity; not CHV service delivery. |
| HF support slice | Grouping/support lane | Use only after CHV metrics are aggregated to safe grain. |
| CHV to health facility | Provisional catchment path | Use catchments until a stronger explicit relation is introduced. |

## Status Labels

The first dashboard should expose these statuses where the source data supports
them. Names should stay stable across later dashboards.

| status | meaning | likely source |
| --- | --- | --- |
| `reported_by_chv` | CHV-submitted reporting exists for the expected row. | `reported_flag = true` |
| `missing_chv_report` | Expected CHV reporting row has no CHV-submitted report. | `missing_flag = true` |
| `rostered_not_yet_reporting` | CHV is in the roster but has no observed app reporting or app-readiness signal. | roster plus submitted-work history |
| `joined_missing_report` | CHV has an app-readiness or prior reporting signal but missed the selected expected period. | roster plus completeness |
| `repeated_missing_report` | CHV missed multiple expected periods under a reviewed lookback rule. | completeness lookback query |
| `late_or_out_of_period` | Submission exists but timing or business date needs review. | `late_or_out_of_period_flag = true` |
| `multiple_chv_submissions` | More than expected CHV submissions exist for the expected period. | `multiple_submission_flag = true` |
| `tfc_fallback_available` | TFC monthly support exists while CHV reporting is missing for the comparable month. | TFC support compared at CHV-month or district-month grain |
| `conflict_needs_review` | CHV and TFC monthly values both exist but materially diverge under an approved comparison rule. | named reconciliation query |
| `out_of_scope` | CHV is outside the user-selected operational scope. | filters and role-based Superset access |

`conflict_needs_review` needs an explicit threshold before it is used as a
formal metric. Until then, show side-by-side values and call the status
`comparison_needed`.

## Core Metrics

| metric | definition |
| --- | --- |
| Expected CHV reports | `sum(expected_submission_count)` |
| CHV reports submitted | `sum(actual_submission_count)` |
| CHV reporting completeness percent | `sum(actual_submission_count)::numeric / nullif(sum(expected_submission_count), 0)` |
| Missing CHV report rows | `sum(CASE WHEN missing_flag THEN 1 ELSE 0 END)` |
| Late or out-of-period rows | `sum(CASE WHEN late_or_out_of_period_flag THEN 1 ELSE 0 END)` |
| Multiple submission rows | `sum(CASE WHEN multiple_submission_flag THEN 1 ELSE 0 END)` |
| Reported CHV activity | `sum(submitted_event_count)` from `chv_period_fact` where activity counts are needed |
| Rostered CHV teams | distinct `chv_team_uid` or `assignment_scope_key`, selected deliberately for the view |
| CHV teams with users | `sum(CASE WHEN team_has_user_flag THEN 1 ELSE 0 END)` at roster grain |
| Activated users | `sum(team_activated_user_count)` at roster grain |
| TFC fallback rows | count of comparable CHV-month or district-month rows where CHV missing and TFC support exists |

Rate rule:

- Always compute rates from summed numerators and denominators.
- Do not average row-level rates unless the dashboard explicitly labels the
  calculation as an unweighted average.

## Required Filters

| filter | default | notes |
| --- | --- | --- |
| Reporting period | current month-to-date for daily completeness | Daily and monthly periods must stay distinguishable. |
| Work type | `case_register` for first completeness view | Users can switch to awareness or stock. |
| Expected period type | derived from work type | Prevent daily and monthly expectation mixing. |
| Governorate | all within user scope | Must follow operational scope and authorization. |
| District | all within selected governorate | Required for TFC/regional users. |
| Catchment | all | Required for CHV follow-up. |
| CHV | all | Required for worklist and drilldown. |
| Reporting status | all, quick filter for missing | Uses stable status labels. |
| Source status | CHV canonical, TFC support/fallback, comparison needed | Must not imply merged truth. |
| Freshness/quality | all | Use quality flags for review. |

## Required Drilldown

Every aggregate must have a path to one of these:

- expected CHV/reporting-period rows from `chv_completeness_fact`
- CHV period rows from `chv_period_fact`
- atomic source events from `chv_submitted_work_fact`
- TFC support rows from `chv_monthly_tfc_support_fact`, when a TFC lane is used

The first operational worklist should include:

- governorate
- district
- catchment
- CHV code
- CHV team name
- work type
- expected period start and end
- expected submission count
- actual submission count
- missing flag
- late or out-of-period flag
- multiple submission flag
- roster user and activation context where available
- TFC support/fallback indicator where comparable monthly support exists

## Freshness And Trust Checks

Show or document:

- source table refresh date or latest source business date
- selected reporting period
- selected work type and expected period type
- completeness quality flag distribution
- current build caveat for source freshness if pivot/public freshness gaps still
  affect a source lane

## Acceptance Checks

Before the dashboard becomes authoritative:

- scoped expected reporting rows equal scoped roster assignment count multiplied
  by the selected expected periods for the chosen expectation rule.
- reported expected rows plus missing expected rows reconcile to expected rows where
  completeness flags define that equation.
- no CHV assignment scope is counted twice for the same work type and expected
  period.
- daily case and awareness expectations are not mixed with monthly stock
  expectations unless explicitly labeled.
- TFC fallback never overwrites CHV canonical values.
- filters do not change totals by accidentally dropping out-of-scope rows
  without showing the changed scope.
- drilldown rows reconcile to KPI totals.
- missing CHV reports are not displayed as zero service, zero cases, zero
  awareness, or zero stock.

## First Superset Slice

Build only this first:

1. Completeness KPI band for selected work type and period.
2. Roster/app-readiness context.
3. District and catchment completeness ranking.
4. Missing CHV follow-up worklist.
5. Late, multiple, and out-of-period exception table.
6. Optional TFC fallback indicator after a reviewed CHV-month or district-month
   comparison query exists.

Do not start with national trends, multi-page executive storytelling, or complex
predictive indicators. Those depend on this contract being accepted.

## Non-goals For First Slice

- Full national analytics.
- Long-term trend analysis.
- Complex predictive indicators.
- Final reconciliation workflow.
- Production-grade policy dashboard.
- Pixel-perfect dashboard layout.
- Blended CHV and TFC totals.
