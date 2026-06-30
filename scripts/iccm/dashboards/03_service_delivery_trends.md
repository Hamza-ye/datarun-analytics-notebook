# Service Delivery Trends Dashboard

Date: 2026-06-30
Status: Wave 6 reset brief

## Dashboard Job

This dashboard explains observed CHV service delivery over time: testing,
positive cases, treatment, referrals, severity, age pattern, and awareness
activity. It is the first dashboard to build because it locks the service
metric definitions used by the executive overview.

## Dashboard Goal

Help M&E, program, surveillance, and district teams explain observed service
trends and geographic variation before those metrics are summarized for
leadership.

This is not a stock follow-up queue, national executive summary, or source-row
audit dashboard.

## Primary Audience

| audience | decision questions they ask | likely action |
| --- | --- | --- |
| M&E officers | Are changes in positives driven by testing volume, positivity, geography, or data quality? | Prepare interpretation and reporting notes. |
| ICCM program managers | Where is service delivery rising, falling, or showing treatment/referral gaps? | Prioritize technical support and program review. |
| Surveillance/technical leads | Are positivity, severe cases, or referral patterns unusual enough to investigate? | Trigger technical review or field validation. |
| District M&E teams | Which catchments or CHVs explain district-level changes, and do source rows support the pattern? | Follow up with local teams or inspect source rows. |

## Primary Dataset

| Superset dataset | ID | source table | time column |
| --- | ---: | --- | --- |
| `iccm_chv_service_volume_month` | 148 | `iccm_work.chv_service_volume_month_fact` | `period_start_date` |
| `iccm_chv_stock_pressure_month` | 149 | `iccm_work.chv_stock_pressure_month_fact` | `period_start_date` |
| `iccm_chv_submitted_work_drilldown` | 143 | `iccm_work.chv_submitted_work_fact` | `business_date` |

Use the service-volume dataset for all main KPI, trend, and geography charts.
Use the stock-pressure dataset only as context beside service interpretation.
Use submitted-work drilldown only after a user selects a CHV, catchment, or
outlier.

## Reporting Mode

This dashboard uses observed monthly service volume. When the selected period
includes the current calendar month, treat it as observed month-to-date.
Absence of a CHV/month row is not zero service activity. Trend interpretation
should compare current month-to-date carefully against prior complete months.

## Audience-Specific Decision Questions

| audience | question | first chart |
| --- | --- | --- |
| M&E officers | Are tested and positive cases changing by month, and is the change broad or localized? | tested and positive cases trend |
| M&E officers | Is positivity changing independently of testing volume? | positivity rate trend |
| Program managers | Are positive and severe cases being treated, referred, or given first dose where recorded? | treatment/referral trend and funnel |
| District M&E teams | Which districts, catchments, or CHVs concentrate burden and need local review? | district and catchment ranking tables |
| Program managers | Is awareness activity visible in the same places where case burden is high? | awareness sessions and beneficiaries trend |
| Surveillance/technical leads | Could stock pressure or date/age quality issues affect interpretation of the trend? | compact RDT/ACT pressure and quality context |

## Metrics

| metric | expression |
| --- | --- |
| Submitted service events | `sum(submitted_event_count)` |
| Active service CHV teams | count distinct `chv_team_uid` |
| Tested cases | `sum(case_tested_count)` |
| Not-tested cases | `sum(case_not_tested_count)` |
| Positive cases | `sum(case_positive_count)` |
| Positivity rate | `sum(case_positive_count)::numeric / nullif(sum(case_tested_count), 0)` |
| Treated cases | `sum(case_managed_treatment_count)` |
| Referral cases | `sum(case_referral_count)` |
| Referral with first dose | `sum(case_referral_with_first_dose_count)` |
| Severe cases | `sum(case_severe_count)` |
| Under-5 cases | `sum(case_under_5_count)` |
| Awareness sessions | `sum(awareness_session_count)` |
| Awareness beneficiaries | `sum(awareness_beneficiaries_total)` |
| Direct treatment stockout cases | `sum(case_treatment_stockout_count)` |

Rates must use summed numerators and denominators.

## Layout

### Section 1: Service KPI Band

Purpose: anchor the selected period and geography.

Charts:

1. Tested cases
2. Positive cases
3. Positivity rate
4. Treated cases
5. Referral cases
6. Severe cases
7. Awareness sessions
8. Awareness beneficiaries

### Section 2: Case Burden And Testing

Purpose: show whether case changes are volume, positivity, or geography driven.

Charts:

1. Tested and positive cases by month
2. Positivity rate by month
3. Tested versus not-tested cases by month
4. Positive species/type stacked by month where useful

### Section 3: Management And Referral

Purpose: show whether positive and severe cases are being managed.

Charts:

1. Positive, treated, and referral cases by month
2. Treatment rate by month
3. Referral and severe cases by district
4. Treatment/referral funnel

The funnel is interpretation support, not a formal performance score until
field users confirm the workflow.

### Section 4: Geographic Concentration

Purpose: identify districts, catchments, and CHVs that need review.

Charts:

1. District ranking table
2. Catchment ranking table
3. Top positive-case districts
4. Highest positivity districts
5. CHV/catchment outlier table

Suggested table columns: governorate, district, catchment, CHV code, tested
cases, positive cases, positivity rate, treated cases, referral cases, severe
cases, awareness beneficiaries, and date/age quality counts.

### Section 5: Awareness Activity

Purpose: compare community activity with reported case burden.

Charts:

1. Awareness sessions by month
2. Awareness beneficiaries by month
3. Beneficiary topic breakdown
4. District table with positive cases and awareness beneficiaries

### Section 6: Drilldown

Purpose: let analysts inspect source rows after a summary outlier is selected.

Charts:

1. CHV monthly service table from `iccm_chv_service_volume_month`
2. Source/event table from `iccm_chv_submitted_work_drilldown`

Do not join source case rows to source awareness or stock rows. Cross-topic
comparison happens at the monthly CHV/catchment grain.

## Filters

| filter | default |
| --- | --- |
| Month range | latest 6 or 12 months |
| Governorate | all |
| District | all |
| Catchment | all |
| CHV team/code | all |
| Quality flags | all |

## Superset Build Order

1. Build KPI cards and monthly case trend from dataset 148.
2. Build district and catchment ranking tables from dataset 148.
3. Add management/referral funnel from dataset 148.
4. Add awareness section from dataset 148.
5. Add a compact stock-pressure context card from dataset 149.
6. Add submitted-work drilldown table from dataset 143.

## Acceptance Criteria

- Every service metric uses `iccm_chv_service_volume_month`.
- Absent service rows are not interpreted as zero service activity.
- A user can explain whether positive-case changes are driven by testing
  volume, positivity, geography, or stock pressure context.
- A user can move from district/catchment summary to source-row drilldown.
