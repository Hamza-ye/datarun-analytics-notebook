# Stock / Support / Data Quality Dashboard

Date: 2026-06-30
Status: Wave 6 reset brief

## Dashboard Job

This dashboard explains operational constraints around ICCM/CHV service
metrics: stock pressure, stock reporting, supervision/support activity, TFC
support signals, and source data quality. It is an explanation and review
dashboard, not the canonical service-trend dashboard.

## Dashboard Goal

Help logistics, district support, data-quality, and M&E users explain why a
service or stock signal needs follow-up, while keeping stock, support, and
source-quality questions in separate lanes.

This dashboard is intentionally lane-based: stock/logistics, support, and data
quality are separate sections with different audiences.

## Primary Audience

| audience | decision questions they ask | likely action |
| --- | --- | --- |
| Supply/logistics team | Are RDT/ACT stock reports and stocktake quantities usable, and where are stock records unusual? | Plan resupply review or correct stock records. |
| District support team | Are TFC or supervision support activities visible in areas with operational pressure? | Prioritize support visits or coordinator follow-up. |
| Data quality reviewers | Which source records have date, age, stock quantity, repeated-report, or extreme-stocktake issues? | Create a correction/review queue. |
| M&E officers | Which operational constraints should be mentioned when interpreting service trends? | Add interpretation notes or route issues to operations. |

## Primary Dataset

| Superset dataset | ID | source table | time column |
| --- | ---: | --- | --- |
| `iccm_chv_stock_pressure_month` | 149 | `iccm_work.chv_stock_pressure_month_fact` | `period_start_date` |
| `iccm_chv_service_volume_month` | 148 | `iccm_work.chv_service_volume_month_fact` | `period_start_date` |
| `iccm_chv_submitted_work_drilldown` | 143 | `iccm_work.chv_submitted_work_fact` | `business_date` |
| `iccm_chv_monthly_tfc_support` | 144 | `iccm_work.chv_monthly_tfc_support_fact` | `business_month` |

Use stock pressure as the main lane. Add service metrics only where they help
explain stock pressure. Keep TFC support values labeled as support or
reconciliation, not CHV-submitted service totals.

## Reporting Mode

This dashboard uses observed monthly stock, service, and support signals. When
the selected period includes the current calendar month, treat it as observed
month-to-date. Do not turn absent source rows into zero activity, and do not
merge TFC support values into CHV-submitted service totals.

## Audience-Specific Decision Questions

| audience | question | source |
| --- | --- | --- |
| Supply/logistics team | Which CHVs have cases but weak, stale, zero, or absent latest stock position? | dataset 149 |
| Supply/logistics team | Are reported stock quantities usable for operational review, or do quantity issues require correction first? | dataset 149 and source drilldown |
| Data quality reviewers | Which repeated reports, extreme stocktake values, date issues, or age issues need source-row review? | dataset 149 and source drilldown |
| M&E officers | Could stock pressure or stock data quality explain low testing, low treatment, or unusual district trends? | datasets 148 and 149 at monthly CHV/catchment grain |
| District support team | Is TFC or supervision support visible in the same districts or catchments where operational pressure is high? | dataset 144 and optional supervision dataset |
| Data quality reviewers | Which exact source records should be sent to the correction or verification workflow? | dataset 143 |

## Metrics

### Stock And Pressure

| metric | expression |
| --- | --- |
| Stock reports | `sum(stock_report_count)` |
| Commodity rows | `sum(stock_commodity_row_count)` |
| RDT stocktake quantity | `sum(stock_rdt_stocktake_quantity)` |
| ACT stocktake quantity | `sum(stock_act_stocktake_quantity_without_extreme)` |
| Direct treatment stockout cases | `sum(case_treatment_stockout_count)` |
| Tested with weak RDT position | `sum(CASE WHEN tested_with_weak_rdt_position_flag THEN case_tested_count ELSE 0 END)` |
| Positive with weak/partial ACT position | `sum(CASE WHEN positive_with_weak_or_partial_act_position_flag THEN case_positive_count ELSE 0 END)` |
| Stock quantity quality issues | `sum(stock_quantity_quality_issue_count)` |
| Extreme stocktake rows | `sum(stock_stocktake_extreme_count)` |

### Support

| metric | source |
| --- | --- |
| TFC support reports | `sum(support_report_count)` from dataset 144 |
| TFC-reported tested/positive/treated/referred | `sum(mrdt_tested_cases)`, `sum(confirmed_positive_cases)`, `sum(treated_cases_tfc)`, `sum(referred_cases_tfc)` from dataset 144 |
| TFC-reported RDT/ACT movement | TFC `mrdt_*_tfc` and `act_*_tfc` stock movement fields from dataset 144 |
| Supervision visits | separate supervision dataset when saved |

## Layout

### Section 1: Stock And Support Status

Purpose: give operations teams a selected-period overview, with current month
understood as observed month-to-date.

Charts:

1. Direct treatment stockout cases
2. Stock reports
3. Tested cases with weak RDT position
4. Positive cases with weak/partial ACT position
5. RDT stocktake quantity
6. ACT stocktake quantity without extreme
7. TFC support reports
8. Optional supervision visits

### Section 2: Stock Pressure Context

Purpose: distinguish direct stockout, weak stock position, stale stock
observation, and stock report activity.

Charts:

1. Direct treatment stockout trend
2. District stock pressure table
3. CHV/month table for weak RDT/ACT position
4. Latest stock age distribution

### Section 3: Commodity Movement

Purpose: show reported RDT/ACT movement and stocktake values.

Charts:

1. RDT received, consumed, ending balance, and stocktake by month
2. ACT received, consumed, ending balance, and stocktake by month
3. Stock movement by district
4. Quantity issue and extreme stocktake table

### Section 4: Service Constraint Review

Purpose: explain service anomalies using stock pressure at common monthly grain.

Charts:

1. Tested cases versus latest RDT stock position by district/month
2. Positive cases versus latest ACT stock position by district/month
3. Treatment stockout during case count by district
4. CHV/month service and stock-pressure table

### Section 5: TFC And Supervision Support

Purpose: show support activity without changing CHV-submitted metric meaning.

Charts:

1. TFC support reports by month
2. TFC support summary by district
3. TFC-reported stock movement by month
4. Optional supervision visits by month and target district

### Section 6: Data Quality Review

Purpose: create a concrete review queue.

Charts:

1. Business date quality issue table
2. Case age quality issue table
3. Stock quantity quality issue table
4. Source/event drilldown table

## Filters

| filter | default |
| --- | --- |
| Month range | latest 6 months |
| Governorate | all |
| District | all |
| Catchment | all |
| CHV team/code | all |
| Stock pressure flags | all |
| Quality flags | all |

## Superset Build Order

1. Build stock pressure status and context from dataset 149.
2. Build commodity movement and quality tables from dataset 149.
3. Add source drilldown from dataset 143.
4. Add service constraint review using datasets 148 and 149 at monthly
   CHV/catchment grain.
5. Add TFC support lane from dataset 144.
6. Add supervision only after its Superset dataset is saved and checked.

## Acceptance Criteria

- Operations users can find weak stock position by district, catchment, and CHV.
- Stock pressure, direct stockout, and data-quality issues are separate.
- TFC values remain support/reconciliation values.
- Source rows are available for review without changing aggregate totals.
- Support activity is visible without redefining CHV-submitted service metrics.
