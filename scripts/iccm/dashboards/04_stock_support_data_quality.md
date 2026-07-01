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
| `iccm_chv_stock_pressure_month` | 152 | `iccm_work.chv_stock_pressure_month_fact` | `period_start_date` |
| `iccm_chv_service_volume_month` | 154 | `iccm_work.chv_service_volume_month_fact` | `period_start_date` |
| `iccm_chv_submitted_work_drilldown` | 150 | `iccm_work.chv_submitted_work_fact` | `business_date` |
| `iccm_chv_monthly_tfc_support` | 153 | `iccm_work.chv_monthly_tfc_support_fact` | `business_month` |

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
| Supply/logistics team | Which CHVs have cases but weak, stale, zero, or absent latest stock position? | dataset 152 |
| Supply/logistics team | Are reported stock quantities usable for operational review, or do quantity issues require correction first? | dataset 152 and source drilldown |
| Data quality reviewers | Which repeated reports, extreme stocktake values, date issues, or age issues need source-row review? | dataset 152 and source drilldown |
| M&E officers | Could stock pressure or stock data quality explain low testing, low treatment, or unusual district trends? | datasets 154 and 152 at monthly CHV/catchment grain |
| District support team | Is TFC or supervision support visible in the same districts or catchments where operational pressure is high? | dataset 153 and optional supervision dataset |
| Data quality reviewers | Which exact source records should be sent to the correction or verification workflow? | dataset 150 |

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
| TFC support reports | `sum(support_report_count)` from dataset 153 |
| TFC-reported tested/positive/treated/referred | `sum(mrdt_tested_cases)`, `sum(confirmed_positive_cases)`, `sum(treated_cases_tfc)`, `sum(referred_cases_tfc)` from dataset 153 |
| TFC-reported RDT/ACT movement | TFC `mrdt_*_tfc` and `act_*_tfc` stock movement fields from dataset 153 |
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

## Superset Chart Catalog

### Dataset Calculated Metrics

Create these calculated metrics on dataset `152`
`iccm_chv_stock_pressure_month` unless another dataset is named.

| metric name | dataset | SQL expression | format | use |
| --- | ---: | --- | --- | --- |
| `tested_cases_with_weak_rdt_position` | 152 | `SUM(CASE WHEN tested_with_weak_rdt_position_flag THEN case_tested_count ELSE 0 END)` | integer | Stock pressure status and constraint review. |
| `positive_cases_with_weak_or_partial_act_position` | 152 | `SUM(CASE WHEN positive_with_weak_or_partial_act_position_flag THEN case_positive_count ELSE 0 END)` | integer | ACT pressure status and constraint review. |
| `stock_reporting_chv_months` | 152 | `SUM(CASE WHEN stock_report_count > 0 THEN 1 ELSE 0 END)` | integer | Stock reporting activity. |
| `multiple_stock_report_chv_months` | 152 | `SUM(CASE WHEN stock_multiple_reports_flag THEN 1 ELSE 0 END)` | integer | Repeated stock report queue. |
| `stock_quantity_issue_chv_months` | 152 | `SUM(CASE WHEN stock_quantity_quality_issue_flag THEN 1 ELSE 0 END)` | integer | Quantity quality queue. |
| `extreme_stocktake_chv_months` | 152 | `SUM(CASE WHEN stock_stocktake_extreme_flag THEN 1 ELSE 0 END)` | integer | Extreme stocktake queue. |
| `tfc_support_reports` | 153 | `SUM(support_report_count)` | integer | TFC support lane. |

### Section 1: Stock And Support Status

| chart title | viz | dataset | metric/calculation | time | notes |
| --- | --- | ---: | --- | --- | --- |
| Direct Treatment Stockout Cases | Big Number with trendline | 152 | `SUM(case_treatment_stockout_count)` | `period_start_date`, `P1M` | Confirmed direct stockout only. |
| Stock Reports | Big Number with trendline | 152 | `SUM(stock_report_count)` | `period_start_date`, `P1M` | Observed stock reports. |
| Tested With Weak RDT Position | Big Number with trendline | 152 | `tested_cases_with_weak_rdt_position` | `period_start_date`, `P1M` | RDT pressure. |
| Positive With Weak/Partial ACT Position | Big Number with trendline | 152 | `positive_cases_with_weak_or_partial_act_position` | `period_start_date`, `P1M` | ACT pressure. |
| RDT Stocktake Quantity | Big Number with trendline | 152 | `SUM(stock_rdt_stocktake_quantity)` | `period_start_date`, `P1M` | Reported/latest stock context. |
| ACT Stocktake Quantity | Big Number with trendline | 152 | `SUM(stock_act_stocktake_quantity_without_extreme)` | `period_start_date`, `P1M` | Excludes extreme ACT80 stocktake. |
| TFC Support Reports | Big Number with trendline | 153 | `tfc_support_reports` | `business_month`, `P1M` | Support lane only. |

### Section 2: Stock Pressure Context

| chart title | viz | dataset | x / group | metric/calculation | notes |
| --- | --- | ---: | --- | --- | --- |
| Direct Stockout Trend | Time-series line | 152 | `period_start_date`, `P1M` | `SUM(case_treatment_stockout_count)` | Confirmed stockout trend. |
| District Stock Pressure Table | Table | 152 | `governorate_org_unit_name`, `district_org_unit_name` | tested, positive, treated, direct stockout, weak RDT, weak/partial ACT, stock reports, stock age fields | Main logistics summary. |
| CHV Weak Stock Position Table | Table | 152 | CHV/month/geography | case counts, direct stockout, latest RDT/ACT stocktake, age days, no-prior/stale/zero/partial flags | Operational follow-up detail. |
| Latest Stock Age Distribution | Histogram or table | 152 | stock age buckets | count CHV-month rows | Use RDT and ACT age charts separately if clearer. |

### Section 3: Commodity Movement

| chart title | viz | dataset | x / group | metric/calculation | notes |
| --- | --- | ---: | --- | --- | --- |
| RDT Movement By Month | Time-series line | 152 | `period_start_date`, `P1M` | `SUM(stock_rdt_received)`, `SUM(stock_rdt_consumed)`, `SUM(stock_rdt_ending_balance)`, `SUM(stock_rdt_stocktake_quantity)` | CHV-submitted stock fields. |
| ACT Movement By Month | Time-series line | 152 | `period_start_date`, `P1M` | `SUM(stock_act_received)`, `SUM(stock_act_consumed)`, `SUM(stock_act_ending_balance)`, `SUM(stock_act_stocktake_quantity_without_extreme)` | CHV-submitted stock fields. |
| RDT Movement By District | Table | 152 | `district_org_unit_name` | RDT received, consumed, ending balance, stocktake, stock reports | Logistics review. |
| ACT Movement By District | Table | 152 | `district_org_unit_name` | ACT received, consumed, ending balance, stocktake without extreme, stock reports | Logistics review. |
| TFC-Reported RDT/ACT Movement | Time-series line or table | 153 | `business_month`, district | `SUM(mrdt_received_tfc)`, `SUM(mrdt_consumed_tfc)`, `SUM(act_received_tfc)`, `SUM(act_consumed_tfc)` | Label as TFC-reported support/reconciliation. |

### Section 4: Service Constraint Review

| chart title | viz | dataset | group | metric/calculation | notes |
| --- | --- | ---: | --- | --- | --- |
| Tested Cases Vs Latest RDT Position | Table or scatter | 152 | district or CHV/month | `SUM(case_tested_count)`, `SUM(latest_rdt_stocktake_quantity)`, weak RDT metrics | Pressure context, not stockout proof. |
| Positive Cases Vs Latest ACT Position | Table or scatter | 152 | district or CHV/month | `SUM(case_positive_count)`, `SUM(latest_act_stocktake_quantity_without_extreme)`, weak/partial ACT metrics | Pressure context. |
| Treatment Stockout During Case | Bar | 152 | `district_org_unit_name` | `SUM(case_treatment_stockout_count)` | Direct stockout from case forms. |
| Service And Stock CHV-Month Table | Table | 152 | CHV/month/geography | tested, positive, treated, direct stockout, stock reports, latest RDT/ACT, stock age, pressure flags | Safe common grain for service/stock review. |

### Section 5: TFC And Supervision Support

| chart title | viz | dataset | x / group | metric/calculation | notes |
| --- | --- | ---: | --- | --- | --- |
| TFC Support Reports By Month | Time-series line | 153 | `business_month`, `P1M` | `SUM(support_report_count)` | Support volume. |
| TFC Support Summary By District | Table | 153 | `target_current_district_org_unit_names` | support reports, TFC tested, positive, treated, referred, TFC stock movement | Keep labeled TFC-reported. |
| TFC Education Activity | Time-series line | 153 | `business_month`, `P1M` | `SUM(education_sessions_total)`, `SUM(education_beneficiaries_total)` | Support lane. |
| Supervision Visits | Placeholder | future supervision dataset | visit count | Add only after Superset dataset is saved and checked. |

### Section 6: Data Quality Review

| chart title | viz | dataset | metric/columns | notes |
| --- | --- | ---: | --- | --- |
| Business Date Quality Issues | Table | 152 and 154 as needed | `SUM(business_date_quality_issue_count)`, `business_date_quality_issue_flag` by district/CHV/month | Start with stock-pressure dataset for stock-related review. |
| Case Age Quality Issues | Table | 154 or 152 | `SUM(case_age_quality_issue_count)`, `case_age_quality_issue_flag` | Service interpretation queue. |
| Stock Quantity Quality Issues | Table | 152 | `SUM(stock_quantity_quality_issue_count)`, `stock_quantity_issue_chv_months` | Stock source correction queue. |
| Extreme Stocktake Review | Table | 152 | `SUM(stock_stocktake_extreme_count)`, `extreme_stocktake_chv_months`, ACT80 fields | Explains excluded extreme stocktake values. |
| Repeated Stock Reports | Table | 152 | `multiple_stock_report_chv_months`, stock reports, CHV/month/geography | Review repeated stock reports. |
| Source/Event Drilldown | Table | 150 | `business_date`, `work_type`, CHV/geography, `event_id`, `submission_uid`, quality/source fields | Filter from selected CHV/month/work type. |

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

1. Build stock pressure status and context from dataset 152.
2. Build commodity movement and quality tables from dataset 152.
3. Add source drilldown from dataset 150.
4. Add service constraint review using datasets 154 and 152 at monthly
   CHV/catchment grain.
5. Add TFC support lane from dataset 153.
6. Add supervision only after its Superset dataset is saved and checked.

## Acceptance Criteria

- Operations users can find weak stock position by district, catchment, and CHV.
- Stock pressure, direct stockout, and data-quality issues are separate.
- TFC values remain support/reconciliation values.
- Source rows are available for review without changing aggregate totals.
- Support activity is visible without redefining CHV-submitted service metrics.
