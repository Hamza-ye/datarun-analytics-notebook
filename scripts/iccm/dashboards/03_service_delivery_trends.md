# Service Delivery Trends Dashboard

Date: 2026-06-29
Status: planning brief

## Contract Dependency

This dashboard depends on the first operational contract in
[00_chv_reporting_operations_contract.md](/home/hamza/datarun_analytics/scripts/iccm/dashboards/00_chv_reporting_operations_contract.md).
It should not be used to define whether a CHV reported; it consumes accepted
completeness and reporting status definitions from the operational dashboard.

Trend guardrails:

- CHV app submissions are the canonical service-delivery lane.
- TFC monthly values are a supervisor-reported mirror and reconciliation lane.
- CHV and TFC values can be compared only at CHV-month, catchment-month,
  district-month, or another explicitly named common grain.
- Completeness must be visible near trend interpretation because reporting
  coverage can explain apparent service changes.
- Missing CHV reporting is not a zero case, zero treatment, or zero awareness
  signal.

## Dashboard Job

This dashboard explains what CHVs are reporting through the app and what TFC
supervisors are reporting monthly about service delivery over time: testing,
positive cases, treatment, referrals, severity, age patterns, and
awareness/education activity.

The dashboard is for analytical review, not only headline monitoring. It should
help users see whether changes are broad program shifts, localized district
patterns, or CHV/catchment-specific issues.

## Primary Audience

| audience | reason they open this dashboard | likely action |
| --- | --- | --- |
| ICCM program managers | Track service delivery and disease burden | Prioritize technical support or program review |
| M&E analysts | Analyze trends and geography | Prepare interpretation for reports |
| Surveillance/technical leads | Review testing and positivity patterns | Investigate unusual increases or decreases |
| District teams and TFC supervisors | Compare catchments, CHVs, and supervisor-reported monthly values | Follow up with teams showing unusual patterns |

## Decision Questions

| decision | question the dashboard must answer | primary metric family |
| --- | --- | --- |
| Is burden changing? | Are tested and positive cases changing over time in CHV app submissions and TFC monthly reports? | Case trend by reporting lane |
| Is testing coverage changing? | Are tested and not-tested case counts moving differently? | Testing status |
| Is positivity concentrated? | Which districts/catchments have high positivity? | Positivity rate |
| Are positive cases managed? | Are positives treated, referred, or given first dose where expected? | Treatment/referral |
| Are severe cases visible? | Where are severe cases or referrals concentrated? | Severity/referral |
| Are children represented differently? | Are under-5 or age-band counts changing? | Age mix |
| Is awareness activity aligned with need? | Are awareness sessions/beneficiaries visible in high-burden areas? | Awareness |
| Are reporting lanes aligned? | Where do TFC supervisor monthly values and CHV app submissions diverge? | CHV vs TFC comparison |

## Primary Superset Datasets

| dataset | source table | time column | dashboard use |
| --- | --- | --- | --- |
| CHV Period Metrics | `iccm_work.chv_period_fact` | `period_start_date` | Main case, awareness, and trend source |
| CHV Monthly TFC Support | `iccm_work.chv_monthly_tfc_support_fact` | `business_month` | Supervisor monthly mirror for cases, treatment, referral, stock, and education |
| CHV Completeness | `iccm_work.chv_completeness_fact` | `expected_period_start_date` | Reporting context beside trend interpretation |
| CHV Submitted Work Drilldown | `iccm_work.chv_submitted_work_fact` | `business_date` | Source/event detail after a user selects a CHV or outlier |

Default analytical view:

- monthly trend view uses `period_type = 'month'`
- daily activity view uses `period_type = 'day'`
- users should be able to switch period type intentionally

## Metric Set

### Cases and Testing

| metric | expression |
| --- | --- |
| Tested cases | `sum(case_tested_count)` |
| Not tested cases | `sum(case_not_tested_count)` |
| Negative cases | `sum(case_test_negative_count)` |
| Positive cases | `sum(case_positive_count)` |
| Positivity rate | `sum(case_positive_count)::numeric / nullif(sum(case_tested_count), 0)` |
| PF positive | `sum(case_positive_pf_count)` |
| PV positive | `sum(case_positive_pv_count)` |
| Mixed positive | `sum(case_positive_mixed_count)` |

### TFC Monthly Case Mirror

| metric | expression |
| --- | --- |
| TFC probable cases | `sum(probable_cases)` |
| TFC tested cases | `sum(mrdt_tested_cases)` |
| TFC confirmed positives | `sum(confirmed_positive_cases)` |
| TFC positivity rate | `sum(confirmed_positive_cases)::numeric / nullif(sum(mrdt_tested_cases), 0)` |
| TFC treated cases | `sum(treated_cases_tfc)` |
| TFC referred cases | `sum(referred_cases_tfc)` |
| TFC education sessions | `sum(education_sessions_total)` |
| TFC education beneficiaries | `sum(education_beneficiaries_total)` |

### Management and Referral

| metric | expression |
| --- | --- |
| Simple cases | `sum(case_simple_count)` |
| Severe cases | `sum(case_severe_count)` |
| Treated cases | `sum(case_managed_treatment_count)` |
| Referral cases | `sum(case_referral_count)` |
| Referral with first dose | `sum(case_referral_with_first_dose_count)` |
| Treatment stockout during case | `sum(case_treatment_stockout_count)` |
| Treatment rate | `sum(case_managed_treatment_count)::numeric / nullif(sum(case_positive_count), 0)` |
| Referral rate | `sum(case_referral_count)::numeric / nullif(sum(case_positive_count), 0)` |

### Age and Awareness

| metric | expression |
| --- | --- |
| Under-5 cases | `sum(case_under_5_count)` |
| Awareness sessions | `sum(awareness_session_count)` |
| Awareness beneficiaries | `sum(awareness_beneficiaries_total)` |
| LSM beneficiaries | `sum(awareness_beneficiaries_lsm)` |
| ITN usage beneficiaries | `sum(awareness_beneficiaries_itns_usage)` |
| Malaria transmission beneficiaries | `sum(awareness_beneficiaries_malaria_transmission)` |

## Layout Plan

### Section 1: Service Delivery KPI Band

Purpose: anchor the selected period and geography.

Charts:

1. CHV app-submitted tested cases
2. CHV app-submitted positive cases
3. TFC supervisor-reported tested and positive cases
4. Positivity rate by reporting lane
5. Treated and referral cases by reporting lane
6. Severe cases
7. Awareness sessions
8. Awareness/education beneficiaries by reporting lane

Include a small completeness card beside the KPI band so users interpret trends
with reporting coverage in mind.

### Section 2: Case Burden and Testing Trends

Purpose: show trend movement and whether testing volume explains changes.

Charts:

1. CHV app-submitted tested versus positive cases by month
2. TFC supervisor-reported tested versus positive cases by month
3. Positivity rate by month and reporting lane
4. Tested versus not-tested cases from CHV app submissions
5. Positive species/type stacked chart where data supports it

Useful split controls:

- governorate
- district
- catchment
- CHV team

### Section 3: Case Management and Referral

Purpose: show whether positive and severe cases are being managed correctly.

Charts:

1. CHV app-submitted treated cases and positive cases over time
2. TFC supervisor-reported treated cases and positive cases over time
3. Referral cases over time by reporting lane
4. Severe cases and referral cases by district
5. Treatment/referral funnel:
   - positive cases
   - treated cases
   - referred cases
   - referral with first dose

The funnel is a program interpretation view; it should be validated with the
field team before being used as a formal performance score.

### Section 3A: CHV App Versus TFC Monthly Comparison

Purpose: help TFC supervisors and M&E teams identify whether differences are
program signal, app adoption/reporting gaps, or reconciliation issues.

Charts:

1. District-month table with CHV app-submitted tested/positive/treated/referred
   beside TFC supervisor-reported tested/positive/treated/referred
2. CHV-month comparison table where `target_current_chv_team_uid` resolves to
   the current roster
3. Difference or ratio columns for tested, positives, treated, referrals, and
   education/awareness beneficiaries

This comparison must aggregate both lanes to a common CHV-month or
district-month grain before comparing.

### Section 4: Geographic Concentration

Purpose: identify where burden and performance signals concentrate.

Charts:

1. District ranking table
2. Catchment ranking table
3. District bar chart for positive cases
4. District bar chart for positivity rate
5. CHV/catchment outlier table

Suggested ranking table columns:

- governorate
- district
- catchment
- CHV code
- tested cases
- positive cases
- positivity rate
- treated cases
- referral cases
- severe cases
- awareness beneficiaries
- business date quality issue count

### Section 5: Awareness Activity

Purpose: connect community activity with reported case burden.

Charts:

1. Awareness sessions by month
2. Awareness beneficiaries by month
3. Beneficiary topic breakdown where useful
4. District table comparing positives and awareness beneficiaries

This section helps users ask whether high-burden districts are also receiving
visible community activity.

### Section 6: Drilldown

Purpose: let analysts inspect a selected CHV/catchment without leaving the
dashboard flow.

Charts:

1. CHV monthly detail table from `chv_period_fact`
2. Source/event table from `chv_submitted_work_fact`, filtered by selected CHV,
   date range, and work type

The source/event table should be placed after summary charts because most users
will not need it for routine trend review.

## Filters

| filter | default | applies to |
| --- | --- | --- |
| Period date range | latest 6 or 12 months | trend and ranking charts |
| Period type | month | main trend charts |
| Governorate | all | all geography-aware charts |
| District | all | all geography-aware charts |
| Catchment | all | catchment and CHV charts |
| CHV team/code | all | drilldown and outlier charts |
| Reporting lane | CHV app, TFC monthly, or side-by-side | trend and comparison charts |
| Quality issue flags | all | ranking and drilldown |

## Interaction Flow

1. User checks KPI band and completeness context.
2. User reviews case burden and positivity trend.
3. User checks treatment/referral section if positives or severe cases rise.
4. User uses geographic concentration tables to find districts or catchments.
5. User reviews awareness activity for the same geography.
6. User drills into CHV/catchment detail only when investigating outliers.

## Superset Build Order

1. Confirm the first operational completeness slice is accepted for the selected
   work types and period semantics.
2. Build case and awareness metrics on `CHV Period Metrics`.
3. Build TFC monthly case, treatment, referral, and education metrics.
4. Build KPI band and trend lines with CHV app and TFC monthly lanes separated.
5. Build district/catchment ranking tables.
6. Add CHV app versus TFC monthly comparison at district-month and CHV-month
   grain where roster resolution allows it.
7. Add treatment/referral funnel after lane definitions are clear.
8. Add awareness/education activity section.
9. Add completeness context card or compact trend.
10. Add submitted-work drilldown table.

## Acceptance Criteria

- A user can explain whether positive-case changes are driven by testing volume,
  positivity, or reporting coverage.
- Treatment and referral patterns are visible by time and district.
- Awareness activity can be compared with case burden.
- CHV app-submitted and TFC supervisor-reported monthly values can be compared
  without merging their grains.
- CHV/catchment outliers can be identified without using source-row data first.
- Apparent trend changes can be checked against completeness before users treat
  them as service-delivery changes.
