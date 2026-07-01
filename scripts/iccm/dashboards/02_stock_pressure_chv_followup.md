# Stock Pressure & CHV Follow-up Dashboard

Date: 2026-06-30
Status: Wave 6 reset brief

## Dashboard Job

This dashboard helps operations teams find CHVs, catchments, and districts
where service volume is happening with weak, stale, zero, or absent known stock
position. It treats stocktake-derived signals as pressure/risk context. Direct
stockout is only the case-register treatment stockout field.

## Dashboard Goal

Give district coordinators, CHV supervisors, and supply/logistics teams a
monthly follow-up queue for CHVs whose observed service activity should be
reviewed against the latest known RDT/ACT stock position.

This is not a national performance dashboard or a general service trend
dashboard.

## Primary Audience

| audience | decision questions they ask | likely action |
| --- | --- | --- |
| District coordinators | Which catchments or CHVs should I follow up on this month because cases appear beside weak stock signals? | Contact CHVs, facilities, or supervisors and track follow-up. |
| CHV supervisors | Which CHVs have tested, positive, or treated cases with stale, zero, or absent latest stock position? | Plan CHV support, source check, or field visit. |
| Supply/logistics team | Where are RDT/ACT pressure signals concentrated, and are stock observations recent enough to trust? | Plan resupply review or investigate stock records. |
| M&E officers | Could stock pressure explain low testing, low treatment, or unusual district trends? | Add interpretation caveats or request operational review. |

## Primary Dataset

| Superset dataset | ID | source table | time column |
| --- | ---: | --- | --- |
| `iccm_chv_stock_pressure_month` | 152 | `iccm_work.chv_stock_pressure_month_fact` | `period_start_date` |
| `iccm_chv_service_volume_month` | 154 | `iccm_work.chv_service_volume_month_fact` | `period_start_date` |
| `iccm_chv_submitted_work_drilldown` | 150 | `iccm_work.chv_submitted_work_fact` | `business_date` |

Use dataset 152 for stock pressure, latest RDT/ACT position, stock report
activity, and stock-risk worklists. Use dataset 154 only for service context.
Use dataset 150 for source stock report and case detail.

## Reporting Mode

This dashboard uses observed monthly stock pressure. When the selected period
includes the current calendar month, treat it as observed month-to-date. A CHV
with no stock report in a month is not automatically missing or failed; stock
pressure comes from cases compared with the latest known stock position as of
month end or current month-to-date.

## Audience-Specific Decision Questions

| audience | question | primary output |
| --- | --- | --- |
| District coordinators | Which districts and catchments combine observed cases with weak RDT or ACT position? | district priority view |
| CHV supervisors | Which CHV-months should be contacted first based on case volume, direct stockout, and weak latest stock position? | CHV/month worklist |
| Supply/logistics team | Where did case forms directly record treatment stockout, and is it clustered by geography? | direct stockout trend and table |
| Supply/logistics team | Are latest RDT/ACT observations recent enough to support interpretation, or are they stale? | stock age distribution |
| Data/M&E officers | Which stock reports are repeated, extreme, low quality, or require source-row review? | source data review |

## Metrics

| metric | expression or source |
| --- | --- |
| Tested cases | `sum(case_tested_count)` |
| Positive cases | `sum(case_positive_count)` |
| Treated cases | `sum(case_managed_treatment_count)` |
| Direct treatment stockout cases | `sum(case_treatment_stockout_count)` |
| Stock reports | `sum(stock_report_count)` |
| Commodity rows | `sum(stock_commodity_row_count)` |
| RDT stocktake quantity | `sum(stock_rdt_stocktake_quantity)` |
| ACT stocktake quantity | `sum(stock_act_stocktake_quantity_without_extreme)` |
| Tested with weak RDT position | `sum(CASE WHEN tested_with_weak_rdt_position_flag THEN case_tested_count ELSE 0 END)` |
| Positive with weak/partial ACT position | `sum(CASE WHEN positive_with_weak_or_partial_act_position_flag THEN case_positive_count ELSE 0 END)` |
| Treated with weak/partial ACT position | `sum(CASE WHEN treated_with_weak_or_partial_act_position_flag THEN case_managed_treatment_count ELSE 0 END)` |

The pressure sums are follow-up counts, not confirmed stockout counts.

## Layout

### Section 1: Stock Pressure Status

Purpose: show whether selected-period service volume has weak stock support.

Charts:

1. Tested cases
2. Positive cases
3. Direct treatment stockout cases
4. Stock reports
5. Tested cases with weak RDT position
6. Positive cases with weak/partial ACT position
7. Latest RDT stock age distribution
8. Latest ACT stock age distribution

### Section 2: District Priority View

Purpose: identify where follow-up should start.

Charts:

1. District table with tested, positive, treated, direct stockout, stock
   reports, latest stock age, and pressure counts
2. District bar chart for tested cases with weak RDT position
3. District bar chart for positive cases with weak/partial ACT position

### Section 3: CHV Follow-up Worklist

Purpose: provide a concrete supervisor queue.

Suggested columns: month, governorate, district, catchment, CHV code, tested
cases, positive cases, treated cases, direct stockout cases, latest RDT
stocktake, latest RDT age days, latest ACT stocktake, latest ACT age days,
stock reports, no-prior flags, stale flags, zero-latest flags, partial ACT
flag, and repeated stock report flag.

### Section 4: Stock Position Trend

Purpose: show stock report activity and latest known stock position over time.

Charts:

1. Stock reports by month
2. RDT stocktake quantity by month
3. ACT stocktake quantity without extreme by month
4. Stock age distribution by month
5. Commodity position breadth distribution

### Section 5: Source Data Review

Purpose: separate operational follow-up from source correction.

Charts:

1. Stock quantity issue table
2. Extreme stocktake table
3. Repeated stock reports table
4. Source/event drilldown table

## Superset Chart Catalog

### Dataset Calculated Metrics

Create these calculated metrics on dataset `152`
`iccm_chv_stock_pressure_month` where Superset chart controls need reusable
pressure calculations.

| metric name | SQL expression | format | use |
| --- | --- | --- | --- |
| `tested_cases_with_weak_rdt_position` | `SUM(CASE WHEN tested_with_weak_rdt_position_flag THEN case_tested_count ELSE 0 END)` | integer | RDT pressure cards, bars, tables. |
| `positive_cases_with_weak_or_partial_act_position` | `SUM(CASE WHEN positive_with_weak_or_partial_act_position_flag THEN case_positive_count ELSE 0 END)` | integer | ACT pressure cards, bars, tables. |
| `treated_cases_with_weak_or_partial_act_position` | `SUM(CASE WHEN treated_with_weak_or_partial_act_position_flag THEN case_managed_treatment_count ELSE 0 END)` | integer | ACT treatment pressure cards/tables. |
| `weak_rdt_tested_share` | `SUM(CASE WHEN tested_with_weak_rdt_position_flag THEN case_tested_count ELSE 0 END)::numeric / NULLIF(SUM(case_tested_count), 0)` | percent | RDT pressure share. |
| `weak_or_partial_act_positive_share` | `SUM(CASE WHEN positive_with_weak_or_partial_act_position_flag THEN case_positive_count ELSE 0 END)::numeric / NULLIF(SUM(case_positive_count), 0)` | percent | ACT pressure share. |
| `direct_stockout_case_share` | `SUM(case_treatment_stockout_count)::numeric / NULLIF(SUM(case_positive_count), 0)` | percent | Direct stockout context. |
| `stock_reporting_chv_months` | `SUM(CASE WHEN stock_report_count > 0 THEN 1 ELSE 0 END)` | integer | Stock reporting activity. |
| `multiple_stock_report_chv_months` | `SUM(CASE WHEN stock_multiple_reports_flag THEN 1 ELSE 0 END)` | integer | Source review queue. |

Do not label the weak-position metrics as confirmed stockout. Confirmed
stockout is only `SUM(case_treatment_stockout_count)`.

### Section 1: Stock Pressure Status

| chart title | viz | dataset | metric/calculation | time | notes |
| --- | --- | --- | --- | --- | --- |
| Tested Cases | Big Number with trendline | 152 | `SUM(case_tested_count)` | `period_start_date`, `P1M` | Service volume under RDT pressure review. |
| Positive Cases | Big Number with trendline | 152 | `SUM(case_positive_count)` | `period_start_date`, `P1M` | ACT pressure denominator. |
| Direct Treatment Stockout Cases | Big Number with trendline | 152 | `SUM(case_treatment_stockout_count)` | `period_start_date`, `P1M` | Confirmed direct stockout from case form. |
| Stock Reports | Big Number with trendline | 152 | `SUM(stock_report_count)` | `period_start_date`, `P1M` | Observed stock reporting activity. |
| Tested With Weak RDT Position | Big Number with trendline | 152 | `tested_cases_with_weak_rdt_position` | `period_start_date`, `P1M` | Follow-up count, not confirmed stockout. |
| Positive With Weak/Partial ACT Position | Big Number with trendline | 152 | `positive_cases_with_weak_or_partial_act_position` | `period_start_date`, `P1M` | Follow-up count. |
| Weak RDT Tested Share | Big Number with trendline | 152 | `weak_rdt_tested_share` | `period_start_date`, `P1M` | Use as risk share. |
| Weak/Partial ACT Positive Share | Big Number with trendline | 152 | `weak_or_partial_act_positive_share` | `period_start_date`, `P1M` | Use as risk share. |

### Section 2: District Priority View

| chart title | viz | dataset | group | metric/calculation | notes |
| --- | --- | --- | --- | --- | --- |
| District Stock Pressure Table | Table | 152 | `governorate_org_unit_name`, `district_org_unit_name` | tested, positive, treated, direct stockout, stock reports, latest stock age fields, weak RDT/ACT metrics | Sort by weak ACT positives or weak RDT tested. |
| Weak RDT Cases By District | Bar | 152 | `district_org_unit_name` | `tested_cases_with_weak_rdt_position` | Limit top 10 or 20. |
| Weak/Partial ACT Positive Cases By District | Bar | 152 | `district_org_unit_name` | `positive_cases_with_weak_or_partial_act_position` | Main ACT follow-up ranking. |
| Direct Stockout By District | Bar | 152 | `district_org_unit_name` | `SUM(case_treatment_stockout_count)` | Confirmed stockout only. |

### Section 3: CHV Follow-up Worklist

| chart title | viz | dataset | columns | notes |
| --- | --- | --- | --- | --- |
| CHV Stock Follow-up Worklist | Table | 152 | `period_start_date`, governorate, district, catchment, `chv_code_current`, tested, positive, treated, direct stockout, latest RDT/ACT stocktake, stock age days, weak flags, stock reports | Primary supervisor queue. |
| No Prior Stock Position Worklist | Table | 152 | CHV/month/geography plus `tested_cases_no_prior_rdt_position`, `positive_cases_no_prior_act_position`, stock observed flags | Helps separate no-observation from zero stock. |
| Stale Stock Position Worklist | Table | 152 | CHV/month/geography plus stale 31d/62d flags and case counts | Use 31d default, 62d alternate review. |
| Zero Latest Stock Worklist | Table | 152 | CHV/month/geography plus zero latest RDT/ACT flags and case counts | Stocktake-derived risk, not confirmed stockout. |

### Section 4: Stock Position Trend

| chart title | viz | dataset | x / group | metric/calculation | notes |
| --- | --- | --- | --- | --- | --- |
| Stock Reports By Month | Time-series line | 152 | x: `period_start_date`, grain `P1M` | `SUM(stock_report_count)` | Observed stock-reporting activity. |
| RDT Stocktake By Month | Time-series line | 152 | x: `period_start_date`, grain `P1M` | `SUM(stock_rdt_stocktake_quantity)` | Latest/reported stock context. |
| ACT Stocktake By Month | Time-series line | 152 | x: `period_start_date`, grain `P1M` | `SUM(stock_act_stocktake_quantity_without_extreme)` | Excludes extreme ACT80 stocktake. |
| Latest RDT Stock Age Distribution | Histogram or table | 152 | bucket `latest_rdt_stock_age_days` | count rows or CHV-months | Shows freshness. |
| Latest ACT Stock Age Distribution | Histogram or table | 152 | bucket `latest_act_newest_stock_age_days` | count rows or CHV-months | Shows ACT freshness. |
| Commodity Breadth Distribution | Table or bar | 152 | `latest_stock_commodity_count`, `latest_act_commodity_count` | count rows | Shows whether stock position is broad or partial. |

### Section 5: Source Data Review

| chart title | viz | dataset | metric/columns | notes |
| --- | --- | --- | --- | --- |
| Repeated Stock Reports | Table | 152 | CHV/month/geography, `stock_report_count`, `stock_multiple_reports_flag`, `multiple_stock_report_chv_months` | Source review queue. |
| Stock Quantity Issues | Table | 152 | CHV/month/geography, `stock_quantity_quality_issue_count`, `stock_quantity_quality_issue_flag` | Quantity correction queue. |
| Extreme Stocktake Rows | Table | 152 | CHV/month/geography, `stock_stocktake_extreme_count`, `stock_stocktake_extreme_flag`, ACT80 fields | Explain extreme stocktake exclusions. |
| Source Stock Report Drilldown | Table | 150 | `business_date`, `work_type`, CHV/geography, `event_id`, `submission_uid`, stock source fields | Filter `work_type = stock_consumption`. |

## Filters

| filter | default |
| --- | --- |
| Month range | latest 6 months |
| Governorate | all |
| District | all |
| Catchment | all |
| CHV team/code | all |
| Stock age threshold | 31 days for default pressure, 62 days as alternate review |
| Quality flags | all |

## Superset Build Order

1. Build stock pressure KPI cards from dataset 152.
2. Build district priority table and pressure bars from dataset 152.
3. Build CHV/month follow-up worklist from dataset 152.
4. Add source drilldown table from dataset 150.
5. Add a service-context card or link to the service dashboard using dataset
   154.

## Acceptance Criteria

- Stockout and stock pressure are visually and semantically separate.
- A supervisor can find CHVs with cases and weak stock position within two
  filters.
- Stock age and latest known position are visible beside pressure counts.
- Source rows are available for data review without changing dashboard totals.
