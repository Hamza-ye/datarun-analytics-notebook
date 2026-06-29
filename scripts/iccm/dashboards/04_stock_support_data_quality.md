# Stock / Support / Data Quality Dashboard

Date: 2026-06-29
Status: planning brief

## Dashboard Job

This dashboard explains operational constraints around the ICCM/CHV program:
stock reporting and movement, supervision/support activity, reconciliation
signals, and data quality issues that affect interpretation.

It is the dashboard users open when service delivery numbers need explanation:
for example, low testing, treatment gaps, high stockout signals, missing stock
reports, or unusual source data.

## Primary Audience

| audience | reason they open this dashboard | likely action |
| --- | --- | --- |
| Supply/logistics team | Review RDT/ACT movement and stock risk | Plan resupply or investigate abnormal balances |
| District support team | See where supervision/support is happening | Prioritize field visits or coordinator follow-up |
| Supervisors | Check stock and support context for CHVs | Follow up with CHVs or facilities |
| Data quality reviewers | Identify data issues before publication | Investigate dates, duplicates, stock quantity issues |
| M&E analysts | Explain unusual service-delivery trends | Link low activity to stock, support, or data context |

## Decision Questions

| decision | question the dashboard must answer | primary metric family |
| --- | --- | --- |
| Where is stock reporting weak? | Which CHVs/catchments missed monthly stock reports? | Stock completeness |
| Where is commodity movement unusual? | Which CHVs report high consumption, low balance, losses, or extreme stocktake values? | Stock movement |
| Could testing/treatment be constrained? | Are RDT/ACT stock signals weak in areas with cases? | RDT/ACT stock |
| Where is support happening? | Which CHVs/catchments received supervision or TFC support? | Support activity |
| Which data needs review? | Which records have date, age, stock, multiple-report, or HF match issues? | Data quality |
| How should operations follow up? | Which district/CHV issues should be reviewed first? | Exception worklist |

## Primary Superset Datasets

| dataset | source table | time column | dashboard use |
| --- | --- | --- | --- |
| CHV Period Metrics | `iccm_work.chv_period_fact` | `period_start_date` | Stock metrics and quality flags at CHV period grain |
| CHV Completeness | `iccm_work.chv_completeness_fact` | `expected_period_start_date` | Stock reporting completeness |
| CHV Supervision Visits | `iccm_work.chv_supervision_visit_fact` | `business_date` | Supervision support lane |
| CHV Monthly TFC Support | `iccm_work.chv_monthly_tfc_support_fact` | `business_month` | District/coordinator support and reconciliation lane |
| CHV HF Catchment Support | `iccm_work.chv_hf_catchment_support_slice` | none | HF-facing grouping after metrics are aggregated |

Default analytical view:

- stock period metrics use `period_type = 'month'`
- stock completeness uses `work_type = 'stock_consumption'`
- support and TFC sections remain separate from CHV-submitted stock metrics
- HF-facing views are optional and must aggregate CHV metrics before joining to
  the HF catchment support slice
- routine stocktake charts should prefer quality-screened stocktake fields where
  available; raw stocktake values remain available for data-quality review

## Metric Set

### Stock Movement

| metric | expression |
| --- | --- |
| Stock reports | `sum(stock_report_count)` |
| Commodity rows | `sum(stock_commodity_row_count)` |
| Stock received | `sum(stock_received)` |
| Stock consumed | `sum(stock_consumed)` |
| Stock redistributed | `sum(stock_redistributed)` |
| Stock lost/corrupt | `sum(stock_lost_corrupt)` |
| Stocktake quantity | prefer `sum(stock_stocktake_quantity_without_extreme)` for routine charts; use raw `sum(stock_stocktake_quantity)` only in quality review |
| Ending balance | `sum(stock_ending_balance)` |

Use RDT- and ACT-specific stock fields where the period fact exposes them. Those
commodity-specific metrics should receive priority over generic stock totals in
operational sections.

### Stock Reporting Completeness

| metric | expression |
| --- | --- |
| Expected stock reports | `sum(expected_submission_count)` |
| Covered stock reporting periods | `sum(CASE WHEN complete_flag THEN 1 ELSE 0 END)` |
| Stock reporting coverage rate | `sum(CASE WHEN complete_flag THEN 1 ELSE 0 END)::numeric / nullif(sum(expected_submission_count), 0)` |
| Submitted stock report volume | `sum(actual_submission_count)` |
| Missing stock reporting rows | `sum(CASE WHEN missing_flag THEN 1 ELSE 0 END)` |
| Multiple stock submissions | `sum(CASE WHEN multiple_submission_flag THEN 1 ELSE 0 END)` |

### Support and Quality

| metric | source |
| --- | --- |
| Supervision visits | `sum(visit_count)` from `chv_supervision_visit_fact` |
| TFC reported tested/positive/treated/referred cases | `chv_monthly_tfc_support_fact` |
| TFC reported RDT/ACT stock movement | `chv_monthly_tfc_support_fact` |
| Business date quality issues | `sum(business_date_quality_issue_count)` |
| Case age quality issues | `sum(case_age_quality_issue_count)` |
| Stock quantity quality issues | `sum(stock_quantity_quality_issue_count)` |
| Multiple stock reports | `sum(CASE WHEN stock_multiple_reports_flag THEN 1 ELSE 0 END)` from monthly `chv_period_fact` |
| Extreme stocktake flags | `sum(CASE WHEN stock_stocktake_extreme_flag THEN 1 ELSE 0 END)` |

Support metrics must stay in their own sections. TFC-reported values are
monthly supervisor/coordinator support values, not CHV-submitted stock or case
metrics.

## Layout Plan

### Section 1: Stock and Support Status

Purpose: give operations teams a current-month picture.

Charts:

1. Stock reporting coverage rate
2. Stock reports
3. RDT consumed
4. RDT ending balance
5. ACT consumed
6. ACT ending balance
7. Supervision visits
8. TFC support reports

If commodity-specific RDT/ACT fields require naming confirmation in Superset,
build the generic stock KPIs first and then replace them with commodity-specific
cards. Keep support KPIs visually separated from CHV-submitted stock KPIs.

### Section 2: Stock Reporting Completeness

Purpose: distinguish missing stock reporting from reported low stock movement.

Charts:

1. Monthly stock reporting coverage trend
2. District stock reporting coverage ranking
3. Missing stock report CHV table
4. Multiple stock submission table

Suggested missing stock table columns:

- governorate
- district
- catchment
- CHV code
- expected month
- expected submission count
- covered flag
- actual submission count as submitted stock report volume
- missing flag
- completeness quality flag

### Section 3: Commodity Movement

Purpose: show reported stock movement and identify unusual patterns.

Charts:

1. Received, consumed, and ending balance by month
2. RDT movement by district
3. ACT movement by district
4. Stock loss/corrupt quantity table
5. Stocktake quantity outlier table

Suggested operational table columns:

- district
- catchment
- CHV code
- stock reports
- received
- consumed
- redistributed
- lost/corrupt
- stocktake quantity without extreme
- raw stocktake quantity where needed for review
- ending balance
- stock quantity quality issue count
- stock stocktake extreme flag

### Section 4: Service Constraint Review

Purpose: help users explain low testing or treatment using stock context.

Charts:

1. Tested cases versus stock consumed by district/month
2. Positive cases versus ACT consumed by district/month
3. Treatment stockout during case count by district
4. CHV-month table combining case counts and stock metrics from
   `chv_period_fact`

This section should use one common grain from `chv_period_fact`: CHV/catchment
period. It should not require support fact joins for the first build.

### Section 5: Supervision and TFC Support

Purpose: show whether field support is reaching the areas that need it.

Charts:

1. Supervision visits by month
2. Supervision visits by target district/CHV
3. TFC support reports by month
4. TFC support summary by district, clearly labeled as TFC-reported
5. Optional support coverage table for CHV/month after the common monthly grain
   is reviewed

TFC reconciliation can become a later enhancement if users need side-by-side
comparison between CHV-submitted monthly totals and TFC-reported values.
Do not directly join TFC support rows to CHV case, awareness, or stock detail
rows.

### Section 6: Data Quality Exceptions

Purpose: create a review queue for analysts before figures are published.

Charts:

1. Business date quality issue count by district/month
2. Case age quality issue count by district/month
3. Stock quantity quality issue count by district/month
4. Extreme stocktake exception table
5. HF match quality summary if HF-facing views are added after aggregation

Suggested exception table columns:

- period start date
- district
- catchment
- CHV code
- submitted event count
- business date quality issue count
- case age quality issue count
- stock quantity quality issue count
- stock multiple reports flag
- stock stocktake extreme flag

## Filters

| filter | default | applies to |
| --- | --- | --- |
| Month range | latest 6 months | stock and support trend charts |
| Governorate | all | geography-aware charts |
| District | all | geography-aware charts |
| Catchment | all | catchment and CHV charts |
| CHV team/code | all | CHV-level worklists |
| Period type | month | stock metrics from period fact |
| Stock completeness work type | stock consumption | stock completeness charts |
| Visit type | all | supervision charts |
| Quality flags | all | data quality section |
| HF match status | matched resolved HF | HF-facing views only after CHV metrics are aggregated |

## Interaction Flow

1. User checks stock/support status for the selected month.
2. User checks stock reporting completeness before interpreting stock movement.
3. User reviews commodity movement and exception tables.
4. User opens service constraint review when cases, testing, or treatment look
   inconsistent.
5. User checks supervision/TFC support as separate context to understand whether
   follow-up is already happening.
6. User sends data quality exceptions to the data review workflow.

## Superset Build Order

1. Build stock metrics from `CHV Period Metrics` with `period_type = 'month'`.
2. Build stock completeness section from `CHV Completeness`.
3. Build stock movement charts and worklists.
4. Build service constraint review from `chv_period_fact`.
5. Add supervision visit charts.
6. Add TFC support charts as a separate support lane.
7. Add data quality exception section.
8. Add HF-facing grouping only after an aggregated CHV/catchment-period dataset
   is created for that purpose.

## Acceptance Criteria

- A logistics user can find weak stock reporting and unusual stock movement by
  district, catchment, and CHV.
- Stock completeness is visible before users interpret reported stock movement.
- Support activity is visible without changing the meaning of CHV-submitted
  work metrics.
- Data quality exceptions are specific enough to create a review queue.
- TFC values remain labeled support/reconciliation values and are not merged
  into CHV-submitted totals.
- HF grouping is used only after CHV metrics are aggregated to a safe grain.
