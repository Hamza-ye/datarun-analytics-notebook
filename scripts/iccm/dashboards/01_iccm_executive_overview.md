# ICCM Executive Overview Dashboard

Date: 2026-06-29
Status: planning brief

## Dashboard Job

This dashboard gives leadership a fast view of ICCM/CHV program health. It
answers whether service delivery is changing, whether stock pressure may affect
interpretation, and which districts need management attention this month.

This dashboard should be built after the stock pressure and service trend views
are accepted. It is a strategic summary, with links or filters that lead users
into the operational dashboards for follow-up.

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
| Is the current reporting base usable? | Are observed CHV service volume and stock signals sufficient to interpret the month? | Reporting confidence |
| Where should leadership look first? | Which districts combine high burden, weak stock pressure signals, or poor treatment/referral signals? | District ranking |
| Is case burden changing? | Are tested and positive cases increasing or decreasing by month? | Case trend |
| Are positive cases being managed? | How many positives are treated or referred? | Treatment and referral |
| Is community activity visible? | Are awareness sessions and beneficiaries being reported? | Awareness activity |
| Are supply/support issues visible at headline level? | Are stock reports, stock consumption, or support visits showing operational constraints? | Stock/support summary |

## Primary Superset Datasets

| dataset | source table | time column | dashboard use |
| --- | --- | --- | --- |
| CHV Period Metrics | `iccm_work.chv_period_fact` | `period_start_date` | Headline service, awareness, stock, and monthly trends |
| CHV Stock Pressure Month | `iccm_work.chv_stock_pressure_month_fact` | `period_start_date` | Planned stock pressure and latest-position summary |
| CHV Supervision Visits | `iccm_work.chv_supervision_visit_fact` | `business_date` | Light support signal |
| CHV Monthly TFC Support | `iccm_work.chv_monthly_tfc_support_fact` | `business_month` | Light district/coordinator support signal |

Default analytical view:

- `chv_period_fact.period_type = 'month'`
- reporting confidence comes from observed reporting volume, date/data quality,
  and stock pressure context
- no expected-period reporting KPI is used in the executive view
- geography defaults to all governorates/districts, with filters available
- supervision and TFC remain support lanes and must not be merged into
  CHV-submitted totals

## Metric Set

### Reporting Confidence And Stock Pressure

| metric | expression |
| --- | --- |
| Active reporting units | `sum(active_reporting_flag)` or distinct CHV count where supported by chart grain |
| Stock reports | `sum(stock_report_count)` |
| Direct treatment stockout cases | `sum(case_treatment_stockout_count)` |
| Tested with weak RDT position | from planned `chv_stock_pressure_month_fact` |
| Positive with weak ACT position | from planned `chv_stock_pressure_month_fact` |

Do not use `chv_completeness_fact`, expected-period counts, or missing-report
flags in this dashboard.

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
| RDT stocktake | `sum(stock_rdt_stocktake_quantity)` |
| ACT stocktake | `sum(stock_act_stocktake_quantity_without_extreme)` |
| Supervision visits | `sum(visit_count)` |
| TFC support reports | count of monthly TFC support submissions in the separate support lane |

## Layout Plan

### Section 1: Leadership KPI Band

Purpose: let a user understand the month in under one minute.

Charts:

1. Active reporting CHV teams
2. Stock reports
3. Tested cases
4. Positive cases
5. Positivity rate
6. Treated cases
7. Referred cases
8. Direct treatment stockout cases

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
to more testing, true burden shift, reporting volume changes, or stock pressure
that needs checking.

### Section 3: District Priority View

Purpose: rank districts by where management attention is needed.

Charts:

1. District table with tested cases, positive cases, positivity rate, treatment
   count, referral count, awareness beneficiaries, stock report count, direct
   stockout cases, and stock pressure flags where available
2. District bar chart for top positive-case districts
3. District bar chart for highest stock pressure risk

Suggested conditional formatting:

- weak stock pressure signal
- high positivity
- high referrals
- low treatment count relative to positives

### Section 4: Stock Pressure Snapshot

Purpose: make the executive numbers self-explanatory.

Charts:

1. Stock reports by month
2. Direct treatment stockout cases by month
3. Tested cases with weak RDT position by district
4. Positive cases with weak ACT position by district

This section should be compact. Detailed follow-up belongs in the Stock Pressure
dashboard. Stocktake-derived indicators are pressure/risk context, not confirmed
stockout.

### Section 5: Operational Constraint Snapshot

Purpose: surface whether stock or support may explain performance issues.

Charts:

1. Stock report count and stocktake quantity by month
2. District stock summary table
3. Supervision visit count by month
4. TFC support report count by month

This is a summary lane, not the place for full stock reconciliation or
CHV-versus-TFC metric comparison.

## Filters

| filter | default | applies to |
| --- | --- | --- |
| Month range | latest 6 months | all time-series sections |
| Governorate | all | all geography-aware charts |
| District | all | all geography-aware charts |
| Catchment | all | detail-capable charts |
| Period type | month | CHV Period Metrics |

## Interaction Flow

1. User lands on KPI band and sees current month status.
2. User checks monthly trend to understand direction.
3. User opens district priority section to identify where attention is needed.
4. User uses dashboard links or shared filters to move into:
   - Stock Pressure & CHV Follow-up for stock risk.
   - Service Delivery Trends for case and awareness analysis.
   - Stock / Support / Data Quality for operational explanation.

## Superset Build Order

1. Build this after the Stock Pressure and Service Delivery dashboards
   have accepted metric definitions.
2. Create the `CHV Period Metrics` dataset with monthly default filters.
3. Create the `CHV Stock Pressure Month` dataset after the replacement table is
   built.
4. Build KPI band from period and stock pressure datasets.
5. Build monthly trend charts from `chv_period_fact`.
6. Build district priority table.
7. Add compact stock/support summary as separate lanes.
8. Configure cross-dashboard filters and links.

## Acceptance Criteria

- A leadership user can identify the top districts needing attention without
  opening another dashboard.
- Every headline rate uses a summed numerator and summed denominator.
- Stock pressure is visible near the headline service metrics.
- No expected-period reporting metric is used.
- TFC and supervision are visibly separate support signals.
- The dashboard can be filtered by month, governorate, district, and catchment.
- Operational details are summarized but not allowed to crowd out the executive
  view.
