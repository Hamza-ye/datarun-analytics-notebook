# ICCM Executive Overview Dashboard

Date: 2026-06-30
Status: Wave 6 reset brief

## Dashboard Job

This dashboard gives leadership a compact monthly view of ICCM/CHV program
health. It should summarize accepted service and stock-pressure metrics rather
than invent new ones. Build it after the service trend and stock follow-up
dashboards have been reviewed.

## Dashboard Goal

Help national and governorate leadership decide where management attention,
support, or escalation is needed for the selected period, while showing whether
headline service metrics are interpretable in light of stock pressure and
support signals.

This is not a CHV follow-up worklist, source-data review surface, or detailed
commodity movement dashboard.

## Primary Audience

| audience | decision questions they ask | likely action |
| --- | --- | --- |
| National program leadership | Is the national program picture improving or worsening, and where should leadership focus first? | Prioritize review meetings, escalation, or resource support. |
| Governorate leadership | Which districts in my governorate stand out for burden, treatment/referral gaps, or stock pressure? | Direct district follow-up and request support where needed. |
| Senior M&E officers | Are the headline indicators credible enough for upward reporting, or do they need operational caveats? | Approve interpretation, annotate the report, or request deeper review. |
| Partners/donors | What is the high-level program status, and which constraints could use partner support? | Discuss targeted operational or commodity support. |

## Primary Dataset

| Superset dataset | ID | source table | time column |
| --- | ---: | --- | --- |
| `iccm_chv_service_volume_month` | 154 | `iccm_work.chv_service_volume_month_fact` | `period_start_date` |
| `iccm_chv_reporting_readiness_month` | 155 | `iccm_work.chv_reporting_readiness_month_fact` | `period_start_date` |
| `iccm_chv_stock_pressure_month` | 152 | `iccm_work.chv_stock_pressure_month_fact` | `period_start_date` |
| `iccm_chv_monthly_tfc_support` | 153 | `iccm_work.chv_monthly_tfc_support_fact` | `business_month` |

Use dataset 155 for active-current CHVs, direct-submission rate,
no-reporting-evidence CHVs, and TFC evidence without direct submission. Use
dataset 154 for headline service KPIs and monthly trends. Use dataset 152 for
stock pressure and direct stockout context. Keep TFC as a separate support
signal.

## Reporting Mode

This dashboard summarizes observed monthly data. When the selected period
includes the current calendar month, treat it as observed month-to-date.
Do not present current-month values as a complete-month denominator or as a
failure to report. District priority is based on observed service, stock
pressure, and support signals only.

## Audience-Specific Decision Questions

| audience | question | primary section |
| --- | --- | --- |
| National leadership | What changed in service volume, positivity, treatment, referral, and direct stockout for the selected period? | leadership KPI band |
| National leadership | Which districts combine high burden, weak management signals, or stock pressure and should be reviewed first? | district priority table |
| Governorate leadership | Are my districts moving in the same direction as the national trend, or are any outliers? | monthly service trend and district priority table |
| Senior M&E | Are headline trends credible enough to report, or should stock pressure and data quality temper interpretation? | stock pressure snapshot |
| Partners/donors | Which visible constraints, such as stock pressure or limited support activity, may need external support? | stock pressure and support snapshots |

## Metrics

| metric | source |
| --- | --- |
| Active service CHV teams | count distinct `chv_team_uid` from dataset 154 |
| Active-current CHVs | `active_current_chvs` from dataset 155 |
| Direct-submission CHVs | `direct_submission_chvs` from dataset 155 |
| Direct-submission rate | `direct_submission_rate_active_current_chv` from dataset 155 |
| No-reporting-evidence CHVs | `no_reporting_evidence_chvs` from dataset 155 |
| TFC evidence without direct submission CHVs | `tfc_evidence_without_direct_submission_chvs` from dataset 155 |
| Submitted service events | `sum(submitted_event_count)` from dataset 154 |
| Tested cases | `sum(case_tested_count)` from dataset 154 |
| Positive cases | `sum(case_positive_count)` from dataset 154 |
| Positivity rate | `sum(case_positive_count)::numeric / nullif(sum(case_tested_count), 0)` from dataset 154 |
| Treated cases | `sum(case_managed_treatment_count)` from dataset 154 |
| Referral cases | `sum(case_referral_count)` from dataset 154 |
| Awareness beneficiaries | `sum(awareness_beneficiaries_total)` from dataset 154 |
| Direct treatment stockout cases | `sum(case_treatment_stockout_count)` from dataset 152 |
| Tested with weak RDT position | flag-filtered case sum from dataset 152 |
| Positive with weak/partial ACT position | flag-filtered case sum from dataset 152 |
| TFC support reports | `sum(support_report_count)` from dataset 153 |

## Layout

### Section 1: Leadership KPI Band

Purpose: answer selected-period status quickly, with current month understood as
observed month-to-date.

Charts:

1. Active service CHV teams
2. Submitted service events
3. Tested cases
4. Positive cases
5. Positivity rate
6. Treated cases
7. Referral cases
8. Direct treatment stockout cases

### Section 2: Monthly Program Trend

Purpose: show whether service volume, positivity, and management are moving
together.

Charts:

1. Tested and positive cases by month
2. Positivity rate by month
3. Treated and referral cases by month
4. Awareness sessions and beneficiaries by month

### Section 3: District Priority View

Purpose: rank districts for management attention.

Charts:

1. District table with tested, positive, positivity rate, treated, referral,
   awareness beneficiaries, direct stockout, weak RDT, and weak/partial ACT
   metrics
2. Top positive-case districts
3. Districts with highest stock pressure counts

### Section 4: Stock Pressure Snapshot

Purpose: make headline service metrics interpretable.

Charts:

1. Stock reports by month
2. Direct treatment stockout cases by month
3. Tested cases with weak RDT position by district
4. Positive cases with weak/partial ACT position by district

### Section 5: Support Lane

Purpose: show whether support activity is visible without merging it into CHV
service totals.

Charts:

1. TFC support reports by month
2. Optional supervision visits by month when the Superset dataset is available
3. Compact support table by district

## Superset Chart Catalog

### Dataset Calculated Metrics

Create these calculated metrics where needed. Prefer reusing the same metric
names across dashboards.

| metric name | dataset | SQL expression | format | use |
| --- | ---: | --- | --- | --- |
| `positivity_rate` | 154 | `SUM(case_positive_count)::numeric / NULLIF(SUM(case_tested_count), 0)` | percent | Executive positivity KPI and trend. |
| `treatment_rate` | 154 | `SUM(case_managed_treatment_count)::numeric / NULLIF(SUM(case_positive_count), 0)` | percent | District priority table. |
| `referral_rate` | 154 | `SUM(case_referral_count)::numeric / NULLIF(SUM(case_positive_count), 0)` | percent | District priority table. |
| `direct_submission_rate_active_current_chv` | 155 | `COUNT(DISTINCT chv_team_uid) FILTER (WHERE direct_submission_flag)::numeric / NULLIF(COUNT(DISTINCT chv_team_uid), 0)` | percent | Direct-submission coverage across active-current CHVs. |
| `direct_or_tfc_reporting_evidence_rate_active_current_chv` | 155 | `COUNT(DISTINCT chv_team_uid) FILTER (WHERE direct_or_tfc_reporting_evidence_flag)::numeric / NULLIF(COUNT(DISTINCT chv_team_uid), 0)` | percent | Direct-or-TFC reporting evidence coverage. |
| `tested_cases_with_weak_rdt_position` | 152 | `SUM(CASE WHEN tested_with_weak_rdt_position_flag THEN case_tested_count ELSE 0 END)` | integer | Stock pressure snapshot. |
| `positive_cases_with_weak_or_partial_act_position` | 152 | `SUM(CASE WHEN positive_with_weak_or_partial_act_position_flag THEN case_positive_count ELSE 0 END)` | integer | Stock pressure snapshot. |
| `weak_rdt_tested_share` | 152 | `SUM(CASE WHEN tested_with_weak_rdt_position_flag THEN case_tested_count ELSE 0 END)::numeric / NULLIF(SUM(case_tested_count), 0)` | percent | Stock pressure context. |
| `weak_or_partial_act_positive_share` | 152 | `SUM(CASE WHEN positive_with_weak_or_partial_act_position_flag THEN case_positive_count ELSE 0 END)::numeric / NULLIF(SUM(case_positive_count), 0)` | percent | Stock pressure context. |

### Section 1: Leadership KPI Band

| chart title | viz | dataset | metric/calculation | time | notes |
| --- | --- | ---: | --- | --- | --- |
| Active-Current CHVs | Big Number | 155 | `active_current_chvs` | selected period | Active-current CHV denominator. |
| Direct Submission Rate | Big Number with trendline | 155 | `direct_submission_rate_active_current_chv` | `period_start_date`, `P1M` | Direct CHV-submitted reporting coverage. |
| No Reporting Evidence CHVs | Big Number with trendline | 155 | `no_reporting_evidence_chvs` | `period_start_date`, `P1M` | No direct or TFC evidence. |
| TFC Evidence Without Direct Submission CHVs | Big Number with trendline | 155 | `tfc_evidence_without_direct_submission_chvs` | `period_start_date`, `P1M` | Support evidence without direct CHV submission. |
| Active Service CHV Teams | Big Number | 154 | `COUNT_DISTINCT(chv_team_uid)` | selected period | Observed service activity only. |
| Submitted Service Events | Big Number with trendline | 154 | `SUM(submitted_event_count)` | `period_start_date`, `P1M` | Overall observed service volume. |
| Tested Cases | Big Number with trendline | 154 | `SUM(case_tested_count)` | `period_start_date`, `P1M` | Main testing KPI. |
| Positive Cases | Big Number with trendline | 154 | `SUM(case_positive_count)` | `period_start_date`, `P1M` | Main burden KPI. |
| Positivity Rate | Big Number with trendline | 154 | `positivity_rate` | `period_start_date`, `P1M` | Sum numerator and denominator. |
| Treated Cases | Big Number with trendline | 154 | `SUM(case_managed_treatment_count)` | `period_start_date`, `P1M` | Treatment volume. |
| Referral Cases | Big Number with trendline | 154 | `SUM(case_referral_count)` | `period_start_date`, `P1M` | Referral volume. |
| Direct Treatment Stockout Cases | Big Number with trendline | 152 | `SUM(case_treatment_stockout_count)` | `period_start_date`, `P1M` | Confirmed direct stockout only. |

### Section 2: Monthly Program Trend

| chart title | viz | dataset | x | metric/calculation | notes |
| --- | --- | ---: | --- | --- | --- |
| Tested And Positive Cases By Month | Time-series line | 154 | `period_start_date`, `P1M` | `SUM(case_tested_count)`, `SUM(case_positive_count)` | Main trend. |
| Positivity Rate By Month | Time-series line | 154 | `period_start_date`, `P1M` | `positivity_rate` | Keep near tested/positive trend. |
| Treated And Referral Cases By Month | Time-series line | 154 | `period_start_date`, `P1M` | `SUM(case_managed_treatment_count)`, `SUM(case_referral_count)` | Management trend. |
| Awareness Activity By Month | Time-series line | 154 | `period_start_date`, `P1M` | `SUM(awareness_session_count)`, `SUM(awareness_beneficiaries_total)` | Consider two aligned charts if scale differs. |

### Section 3: District Priority View

| chart title | viz | dataset | group | metric/calculation | notes |
| --- | --- | ---: | --- | --- | --- |
| District Priority Table | Table | 154 plus separate stock-pressure metrics from 152 | `governorate_org_unit_name`, `district_org_unit_name` | tested, positive, `positivity_rate`, treated, `treatment_rate`, referred, awareness beneficiaries; stock pressure shown from separate 152 charts or a reviewed virtual dataset | Do not row-join source records. Use month/district aggregate if combining later. |
| Top Positive-Case Districts | Bar | 154 | `district_org_unit_name` | `SUM(case_positive_count)` | Sort descending, top 10 or 20. |
| District Treatment/Referral Review | Table | 154 | `district_org_unit_name` | positives, treated, `treatment_rate`, referred, `referral_rate` | Management signal. |
| Districts With Highest Stock Pressure | Bar or table | 152 | `district_org_unit_name` | `tested_cases_with_weak_rdt_position`, `positive_cases_with_weak_or_partial_act_position` | Stock pressure context, not confirmed stockout. |

### Section 4: Stock Pressure Snapshot

| chart title | viz | dataset | x / group | metric/calculation | notes |
| --- | --- | ---: | --- | --- | --- |
| Stock Reports By Month | Time-series line | 152 | `period_start_date`, `P1M` | `SUM(stock_report_count)` | Observed stock-reporting activity. |
| Direct Stockout Cases By Month | Time-series line | 152 | `period_start_date`, `P1M` | `SUM(case_treatment_stockout_count)` | Confirmed direct stockout. |
| Weak RDT Tested Cases By District | Bar | 152 | `district_org_unit_name` | `tested_cases_with_weak_rdt_position` | RDT pressure. |
| Weak/Partial ACT Positive Cases By District | Bar | 152 | `district_org_unit_name` | `positive_cases_with_weak_or_partial_act_position` | ACT pressure. |
| Stock Pressure Share Summary | Table | 152 | `district_org_unit_name` | `weak_rdt_tested_share`, `weak_or_partial_act_positive_share`, direct stockout cases | Adds scale context to counts. |

### Section 5: Support Lane

| chart title | viz | dataset | x / group | metric/calculation | notes |
| --- | --- | ---: | --- | --- | --- |
| TFC Support Reports By Month | Time-series line | 153 | `business_month`, `P1M` | `SUM(support_report_count)` | TFC support lane only. |
| TFC Support By District | Table | 153 | `target_current_district_org_unit_names` | `SUM(support_report_count)`, TFC tested/positive/treated/referred fields | Label as TFC-reported. |
| TFC-Reported Stock Movement | Time-series line | 153 | `business_month`, `P1M` | `SUM(mrdt_consumed_tfc)`, `SUM(act_consumed_tfc)` | Support/reconciliation, not CHV source truth. |

## Filters

| filter | default |
| --- | --- |
| Month range | latest 6 months |
| Governorate | all |
| District | all |
| Catchment | all |

## Superset Build Order

1. Build only after service and stock-pressure chart definitions are accepted.
2. Reuse saved charts from the operational dashboards where possible.
3. Save executive KPI cards from dataset 154 and stock-pressure cards from
   dataset 152.
4. Add district priority table.
5. Add compact support lane from dataset 153.

## Acceptance Criteria

- Every leadership number maps to one active Superset dataset and one grain.
- Rates use summed numerators and denominators.
- Stock pressure is visible near the service metrics but is not labeled as
  confirmed stockout unless it comes from the direct case field.
- TFC and supervision remain support signals.
- A leadership user can identify priority districts without opening another
  dashboard.
