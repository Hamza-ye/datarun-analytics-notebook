# ICCM Executive Overview Dashboard

Date: 2026-06-29
Status: planning brief

## Dashboard Job

This dashboard gives leadership a fast view of ICCM/CHV program health. It
answers whether reporting is usable, where service delivery is changing, and
which districts need management attention this month.

The dashboard should work as the front door into the ICCM analytics package:
one page for strategic orientation, with links or filters that lead users into
the more operational dashboards.

## MVP Cut

| priority | include |
| --- | --- |
| MVP | KPI band: completeness, active reporting CHVs, tested cases, positive cases, positivity rate, treated cases, referred cases, awareness beneficiaries. |
| MVP | Monthly trends: tested and positive cases, positivity rate, treated/referral counts, awareness beneficiaries. |
| MVP | District priority table combining completeness and service metrics at district-month grain. |
| MVP | Compact confidence/operations snapshot: missing reports, stock reports, supervision visits, TFC support reports. |
| review | Previous-month comparisons, conditional formatting thresholds, and cross-dashboard links. |
| later | Detailed stock reconciliation, source-event drilldown, HF-facing rollups, and formal performance scores. |

Likely virtual dataset:

- `ICCM CHV | Executive District Month Summary`, aggregating period metrics and
  completeness metrics to district-month before presenting a combined priority
  table.

## Primary Audience

| audience | reason they open this dashboard | likely action |
| --- | --- | --- |
| Program leadership | Understand overall service and reporting status | Prioritize review meetings, field support, or resource allocation |
| Governorate/district leadership | Compare their area with others | Investigate weak districts or catchments |
| Senior M&E | Check whether headline indicators are credible | Decide whether results can be shared upward |
| Partners/donors | See a concise program picture | Discuss progress, constraints, and support needs |

## Decision Questions

| decision | question the dashboard must answer | primary metric family |
| --- | --- | --- |
| Is the current reporting base strong enough? | What percentage of expected reports were submitted? | Reporting completeness |
| Where should leadership look first? | Which districts combine weak completeness, high burden, or poor treatment/referral signals? | District ranking |
| Is case burden changing? | Are tested and positive cases increasing or decreasing by month? | Case trend |
| Are positive cases being managed? | How many positives are treated or referred? | Treatment and referral |
| Is community activity visible? | Are awareness sessions and beneficiaries being reported? | Awareness activity |
| Are supply/support issues visible at headline level? | Are stock reports, stock consumption, or support visits showing operational constraints? | Stock/support summary |

## Primary Superset Datasets

| dataset | source table | time column | dashboard use |
| --- | --- | --- | --- |
| CHV Period Metrics | `iccm_work.chv_period_fact` | `period_start_date` | Headline service, awareness, stock, and monthly trends |
| CHV Completeness | `iccm_work.chv_completeness_fact` | `expected_period_start_date` | Reporting confidence and completeness summary |
| CHV Supervision Visits | `iccm_work.chv_supervision_visit_fact` | `business_date` | Light support signal |
| CHV Monthly TFC Support | `iccm_work.chv_monthly_tfc_support_fact` | `business_month` | Light district/coordinator support signal |

Default analytical view:

- `chv_period_fact.period_type = 'month'`
- completeness summarized to month before presenting alongside monthly service
  metrics
- geography defaults to all governorates/districts, with filters available

## Metric Set

### Reporting Confidence

| metric | expression |
| --- | --- |
| Expected reports | `sum(expected_submission_count)` |
| Submitted reports | `sum(actual_submission_count)` |
| Completeness rate | `sum(actual_submission_count)::numeric / nullif(sum(expected_submission_count), 0)` |
| Missing expected reports | `sum(CASE WHEN missing_flag THEN 1 ELSE 0 END)` |

Completeness should be displayed by work type because case, awareness, and stock
expectations do not share the same reporting period.

### Service Delivery

| metric | expression |
| --- | --- |
| Submitted events | `sum(submitted_event_count)` |
| Active reporting units | `sum(active_reporting_flag)` or distinct CHV count where supported by chart grain |
| Tested cases | `sum(case_tested_count)` |
| Positive cases | `sum(case_positive_count)` |
| Positivity rate | `sum(case_positive_count)::numeric / nullif(sum(case_tested_count), 0)` |
| Treated cases | `sum(case_managed_treatment_count)` |
| Referred cases | `sum(case_referral_count)` |
| Awareness sessions | `sum(awareness_session_count)` |
| Awareness beneficiaries | `sum(awareness_beneficiaries_total)` |

### Operational Signal

| metric | expression |
| --- | --- |
| Stock reports | `sum(stock_report_count)` |
| Stock consumed | `sum(stock_consumed)` |
| Stock ending balance | `sum(stock_ending_balance)` |
| Supervision visits | `sum(visit_count)` |
| TFC support reports | count of monthly support submissions, depending on Superset dataset definition |

## Layout Plan

### Section 1: Leadership KPI Band

Purpose: let a user understand the month in under one minute.

Charts:

1. Completeness rate by selected reporting type
2. Active reporting CHV teams
3. Tested cases
4. Positive cases
5. Positivity rate
6. Treated cases
7. Referred cases
8. Awareness beneficiaries

Design note: each KPI should include comparison to previous month where
Superset supports it cleanly.

### Section 2: Monthly Program Trend

Purpose: show whether program activity and burden are moving together.

Charts:

1. Monthly tested cases and positive cases, dual-axis or two aligned line charts
2. Monthly positivity rate
3. Monthly treatment and referral counts
4. Monthly awareness sessions and beneficiaries

Expected read: leadership should quickly see whether rising positives are due
to more testing, true burden shift, or reporting changes that need checking.

### Section 3: District Priority View

Purpose: rank districts by where management attention is needed.

Charts:

1. District table with completeness rate, tested cases, positive cases,
   positivity rate, treatment count, referral count, awareness beneficiaries,
   stock report count
2. District bar chart for top positive-case districts
3. District bar chart for lowest completeness districts

Suggested conditional formatting:

- low completeness
- high positivity
- high referrals
- low treatment count relative to positives

### Section 4: Reporting Confidence Snapshot

Purpose: make the executive numbers self-explanatory.

Charts:

1. Completeness by work type and month
2. Completeness by district heatmap
3. Missing expected reports by district

This section should be compact. Detailed follow-up belongs in the Reporting
Completeness dashboard.

### Section 5: Operational Constraint Snapshot

Purpose: surface whether stock or support may explain performance issues.

Charts:

1. Stock report count and stock consumption by month
2. District stock summary table
3. Supervision visit count by month
4. TFC support report count by month

This is a summary lane, not the place for full stock reconciliation.

## Filters

| filter | default | applies to |
| --- | --- | --- |
| Month range | latest 6 months | all time-series sections |
| Governorate | all | all geography-aware charts |
| District | all | all geography-aware charts |
| Catchment | all | detail-capable charts |
| Work type | case register for default completeness card | completeness charts |
| Period type | month | CHV Period Metrics |

## Interaction Flow

1. User lands on KPI band and sees current month status.
2. User checks monthly trend to understand direction.
3. User opens district priority section to identify where attention is needed.
4. User uses dashboard links or shared filters to move into:
   - Reporting Completeness & CHV Follow-up for missing reporting.
   - Service Delivery Trends for case and awareness analysis.
   - Stock / Support / Data Quality for operational explanation.

## Superset Build Order

1. Create the `CHV Period Metrics` dataset with monthly default filters.
2. Create the `CHV Completeness` dataset with reusable completeness metrics.
3. Build KPI band from period and completeness datasets.
4. Build monthly trend charts from `chv_period_fact`.
5. Build district priority table.
6. Add compact stock/support summary.
7. Configure cross-dashboard filters and links.

## Acceptance Criteria

- A leadership user can identify the top districts needing attention without
  opening another dashboard.
- Every headline rate uses a summed numerator and summed denominator.
- Completeness is visible near the headline service metrics.
- The dashboard can be filtered by month, governorate, district, and catchment.
- Operational details are summarized but not allowed to crowd out the executive
  view.
