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

## Superset Chart Catalog

### Dataset Calculated Metrics

Create these calculated metrics on dataset `148`
`iccm_chv_service_volume_month` where Superset chart controls need rates.

| metric name | SQL expression | format | use |
| --- | --- | --- | --- |
| `positivity_rate` | `SUM(case_positive_count)::numeric / NULLIF(SUM(case_tested_count), 0)` | percent | Positivity KPI and trend. |
| `treatment_rate` | `SUM(case_managed_treatment_count)::numeric / NULLIF(SUM(case_positive_count), 0)` | percent | Management trend and district table. |
| `referral_rate` | `SUM(case_referral_count)::numeric / NULLIF(SUM(case_positive_count), 0)` | percent | Referral trend and district table. |
| `under5_case_share` | `SUM(case_under_5_count)::numeric / NULLIF(SUM(case_row_count), 0)` | percent | Age-mix context. |
| `awareness_beneficiaries_per_positive` | `SUM(awareness_beneficiaries_total)::numeric / NULLIF(SUM(case_positive_count), 0)` | number | Awareness context beside burden. |

Use simple SUM metrics directly from columns for counts.

### Section 1: Service KPI Band

| chart title | viz | dataset | metric/calculation | time | notes |
| --- | --- | --- | --- | --- | --- |
| Tested Cases | Big Number with trendline | 148 | `SUM(case_tested_count)` | `period_start_date`, `P1M` | Main testing volume card. |
| Positive Cases | Big Number with trendline | 148 | `SUM(case_positive_count)` | `period_start_date`, `P1M` | Main burden card. |
| Positivity Rate | Big Number with trendline | 148 | `positivity_rate` | `period_start_date`, `P1M` | Use summed numerator and denominator. |
| Treated Cases | Big Number with trendline | 148 | `SUM(case_managed_treatment_count)` | `period_start_date`, `P1M` | Positive case management volume. |
| Referral Cases | Big Number with trendline | 148 | `SUM(case_referral_count)` | `period_start_date`, `P1M` | Referral burden. |
| Severe Cases | Big Number with trendline | 148 | `SUM(case_severe_count)` | `period_start_date`, `P1M` | Severity signal. |
| Awareness Sessions | Big Number with trendline | 148 | `SUM(awareness_session_count)` | `period_start_date`, `P1M` | Community activity volume. |
| Awareness Beneficiaries | Big Number with trendline | 148 | `SUM(awareness_beneficiaries_total)` | `period_start_date`, `P1M` | Community reach volume. |

### Section 2: Case Burden And Testing

| chart title | viz | dataset | x / group | metric/calculation | notes |
| --- | --- | --- | --- | --- | --- |
| Monthly Tested And Positive Cases | Time-series line | 148 | x: `period_start_date`, grain `P1M` | `SUM(case_tested_count)`, `SUM(case_positive_count)` | First accepted trend chart. |
| Monthly Positivity Rate | Time-series line | 148 | x: `period_start_date`, grain `P1M` | `positivity_rate` | Do not average row-level rates. |
| Tested Versus Not Tested | Time-series line or bar | 148 | x: `period_start_date`, grain `P1M` | `SUM(case_tested_count)`, `SUM(case_not_tested_count)` | Shows testing status mix. |
| Positive Species Mix | Stacked bar | 148 | x: `period_start_date`, grain `P1M` | `SUM(case_positive_pf_count)`, `SUM(case_positive_pv_count)`, `SUM(case_positive_mixed_count)` | Use only if field users value species split. |

### Section 3: Management And Referral

| chart title | viz | dataset | x / group | metric/calculation | notes |
| --- | --- | --- | --- | --- | --- |
| Positive, Treated, And Referred Cases | Time-series line | 148 | x: `period_start_date`, grain `P1M` | `SUM(case_positive_count)`, `SUM(case_managed_treatment_count)`, `SUM(case_referral_count)` | Main management trend. |
| Treatment Rate | Time-series line | 148 | x: `period_start_date`, grain `P1M` | `treatment_rate` | Interpretation metric, not formal performance score yet. |
| Referral Rate | Time-series line | 148 | x: `period_start_date`, grain `P1M` | `referral_rate` | Use beside referral count. |
| Treatment And Referral Funnel | Funnel or bar | 148 | selected period | `SUM(case_positive_count)`, `SUM(case_managed_treatment_count)`, `SUM(case_referral_count)`, `SUM(case_referral_with_first_dose_count)` | Validate with field users before using as score. |
| Severe And Referral Cases By District | Table or bar | 148 | group: `district_org_unit_name` | `SUM(case_severe_count)`, `SUM(case_referral_count)` | Identifies review districts. |

### Section 4: Geographic Concentration

| chart title | viz | dataset | group | metric/calculation | notes |
| --- | --- | --- | --- | --- | --- |
| District Service Ranking | Table | 148 | `governorate_org_unit_name`, `district_org_unit_name` | tested, positive, `positivity_rate`, treated, `treatment_rate`, referred, severe, awareness beneficiaries | Sort by positive cases by default. |
| Catchment Service Ranking | Table | 148 | `district_org_unit_name`, `catchment_org_unit_name`, `chv_code_current` | tested, positive, `positivity_rate`, treated, referred, awareness beneficiaries | Use for district drilldown. |
| Top Positive-Case Districts | Bar | 148 | x: `district_org_unit_name` | `SUM(case_positive_count)` | Limit top 10 or 20. |
| Highest Positivity Districts | Bar or table | 148 | x: `district_org_unit_name` | `positivity_rate`, with `SUM(case_tested_count)` visible | Filter out very low tested counts if needed. |
| CHV/Catchment Outlier Table | Table | 148 | `period_start_date`, `district_org_unit_name`, `catchment_org_unit_name`, `chv_code_current` | tested, positive, `positivity_rate`, treated, referred, quality issue counts | Use as launch point to source drilldown. |

### Section 5: Awareness Activity

| chart title | viz | dataset | x / group | metric/calculation | notes |
| --- | --- | --- | --- | --- | --- |
| Awareness Sessions By Month | Time-series line | 148 | x: `period_start_date`, grain `P1M` | `SUM(awareness_session_count)` | Community activity volume. |
| Awareness Beneficiaries By Month | Time-series line | 148 | x: `period_start_date`, grain `P1M` | `SUM(awareness_beneficiaries_total)` | Community reach. |
| Awareness Topic Mix | Stacked bar | 148 | x: `period_start_date`, grain `P1M` | `SUM(awareness_beneficiaries_lsm)`, `SUM(awareness_beneficiaries_itns_usage)`, `SUM(awareness_beneficiaries_malaria_transmission)` | Topic split where useful. |
| Positives And Awareness By District | Table | 148 | `district_org_unit_name` | `SUM(case_positive_count)`, `SUM(awareness_session_count)`, `SUM(awareness_beneficiaries_total)`, `awareness_beneficiaries_per_positive` | Compares burden and community activity. |

### Section 6: Drilldown

| chart title | viz | dataset | columns | notes |
| --- | --- | --- | --- | --- |
| CHV Monthly Service Detail | Table | 148 | `period_start_date`, governorate, district, catchment, `chv_code_current`, tested, positive, treated, referred, awareness beneficiaries, quality counts | Monthly detail at safe dashboard grain. |
| Submitted Work Source Rows | Table | 143 | `business_date`, `work_type`, CHV code/team, district/catchment, `event_id`, `submission_uid`, source row fields | Use filters from selected CHV/date/work type. |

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
