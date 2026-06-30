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
| `iccm_chv_service_volume_month` | 148 | `iccm_work.chv_service_volume_month_fact` | `period_start_date` |
| `iccm_chv_stock_pressure_month` | 149 | `iccm_work.chv_stock_pressure_month_fact` | `period_start_date` |
| `iccm_chv_monthly_tfc_support` | 144 | `iccm_work.chv_monthly_tfc_support_fact` | `business_month` |

Use dataset 148 for headline service KPIs and monthly trends. Use dataset 149
for stock pressure and direct stockout context. Keep TFC as a separate support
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
| Active service CHV teams | count distinct `chv_team_uid` from dataset 148 |
| Submitted service events | `sum(submitted_event_count)` from dataset 148 |
| Tested cases | `sum(case_tested_count)` from dataset 148 |
| Positive cases | `sum(case_positive_count)` from dataset 148 |
| Positivity rate | `sum(case_positive_count)::numeric / nullif(sum(case_tested_count), 0)` from dataset 148 |
| Treated cases | `sum(case_managed_treatment_count)` from dataset 148 |
| Referral cases | `sum(case_referral_count)` from dataset 148 |
| Awareness beneficiaries | `sum(awareness_beneficiaries_total)` from dataset 148 |
| Direct treatment stockout cases | `sum(case_treatment_stockout_count)` from dataset 149 |
| Tested with weak RDT position | flag-filtered case sum from dataset 149 |
| Positive with weak/partial ACT position | flag-filtered case sum from dataset 149 |
| TFC support reports | `sum(support_report_count)` from dataset 144 |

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
3. Save executive KPI cards from dataset 148 and stock-pressure cards from
   dataset 149.
4. Add district priority table.
5. Add compact support lane from dataset 144.

## Acceptance Criteria

- Every leadership number maps to one active Superset dataset and one grain.
- Rates use summed numerators and denominators.
- Stock pressure is visible near the service metrics but is not labeled as
  confirmed stockout unless it comes from the direct case field.
- TFC and supervision remain support signals.
- A leadership user can identify priority districts without opening another
  dashboard.
