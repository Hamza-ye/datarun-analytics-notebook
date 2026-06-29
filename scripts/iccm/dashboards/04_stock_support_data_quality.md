# Stock / Support / Data Quality Dashboard

Date: 2026-06-29
Status: planning brief

## Contract Dependency

This dashboard depends on the first operational contract in
[00_chv_reporting_operations_contract.md](/home/hamza/datarun_analytics/scripts/iccm/dashboards/00_chv_reporting_operations_contract.md).
It explains constraints and quality issues after the CHV reporting source,
period, and completeness rules are accepted.

Stock/support guardrails:

- CHV stock reports are CHV-submitted operational data when they come from the
  CHV app lane.
- Missing stock reports are reporting gaps, not zero stock movement or zero
  stockout risk.
- TFC stock and service values are supervisor-reported support data and must
  stay separate from CHV-submitted stock values.
- Supervision is support activity, not service delivery.
- HF-facing views use the catchment support slice only after aggregation to a
  safe CHV/catchment period grain.

## Dashboard Job

This dashboard explains operational constraints around the ICCM/CHV program:
stock reporting and movement, TFC supervisor monthly stock reports,
supervision/support activity, reconciliation signals, and data quality issues
that affect interpretation.

It is the dashboard users open when service delivery numbers need explanation:
for example, low testing, treatment gaps, high stockout signals, missing stock
reports, or unusual source data.

## Primary Audience

| audience | reason they open this dashboard | likely action |
| --- | --- | --- |
| Supply/logistics team | Review RDT/ACT movement and stock risk | Plan resupply or investigate abnormal balances |
| District support team | See where supervision/support is happening | Prioritize field visits or coordinator follow-up |
| TFC supervisors | Compare CHV app stock/service signals with their monthly reports | Follow up with CHVs or facilities |
| Data quality reviewers | Identify data issues before publication | Investigate dates, duplicates, stock quantity issues |
| M&E analysts | Explain unusual service-delivery trends | Link low activity to stock, support, or data context |

## Decision Questions

| decision | question the dashboard must answer | primary metric family |
| --- | --- | --- |
| Where is stock reporting weak? | Which CHVs/catchments missed monthly stock reports? | Stock completeness |
| Where is commodity movement unusual? | Which CHVs report high consumption, low balance, losses, or extreme stocktake values? | Stock movement |
| Could testing/treatment be constrained? | Are RDT/ACT stock signals weak in areas with cases? | RDT/ACT stock |
| Where is support happening? | Which CHVs/catchments received supervision or TFC support? | Support activity |
| Do CHV and TFC stock/service reports align? | Where do CHV app-submitted stock/service signals differ from TFC monthly reports? | Reconciliation |
| Which data needs review? | Which records have date, age, stock, multiple-report, or HF match issues? | Data quality |
| How should operations follow up? | Which district/CHV issues should be reviewed first? | Exception worklist |

## Primary Superset Datasets

| dataset | source table | time column | dashboard use |
| --- | --- | --- | --- |
| CHV Period Metrics | `iccm_work.chv_period_fact` | `period_start_date` | Stock metrics and quality flags at CHV period grain |
| CHV Completeness | `iccm_work.chv_completeness_fact` | `expected_period_start_date` | Stock reporting completeness |
| CHV Supervision Visits | `iccm_work.chv_supervision_visit_fact` | `business_date` | Supervision support lane |
| CHV Monthly TFC Support | `iccm_work.chv_monthly_tfc_support_fact` | `business_month` | Supervisor monthly mirror for cases, stock, and education |
| CHV HF Catchment Support | `iccm_work.chv_hf_catchment_support_slice` | none | HF-facing grouping after metrics are aggregated |

Default analytical view:

- stock period metrics use `period_type = 'month'`
- stock completeness uses `work_type = 'stock_consumption'`
- support and TFC sections remain separate from CHV-submitted stock metrics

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
| Stocktake quantity | `sum(stock_stocktake_quantity)` |
| Ending balance | `sum(stock_ending_balance)` |

Use RDT- and ACT-specific stock fields where the period fact exposes them. Those
commodity-specific metrics should receive priority over generic stock totals in
operational sections.

### Stock Reporting Completeness

| metric | expression |
| --- | --- |
| Expected stock reports | `sum(expected_submission_count)` |
| Actual stock reports | `sum(actual_submission_count)` |
| Stock completeness rate | `sum(actual_submission_count)::numeric / nullif(sum(expected_submission_count), 0)` |
| Missing stock reporting rows | `sum(CASE WHEN missing_flag THEN 1 ELSE 0 END)` |
| Multiple stock submissions | `sum(CASE WHEN multiple_submission_flag THEN 1 ELSE 0 END)` |

### Support and Quality

| metric | source |
| --- | --- |
| Supervision visits | `sum(visit_count)` from `chv_supervision_visit_fact` |
| TFC reported tested/positive/treated/referred cases | `chv_monthly_tfc_support_fact` |
| TFC reported RDT/ACT stock movement | `chv_monthly_tfc_support_fact` |
| TFC stockout flags | `mrdt_stockout_tfc`, `act_stockout_tfc` |
| Business date quality issues | `sum(business_date_quality_issue_count)` |
| Case age quality issues | `sum(case_age_quality_issue_count)` |
| Stock quantity quality issues | `sum(stock_quantity_quality_issue_count)` |
| Multiple stock reports | `sum(CASE WHEN stock_multiple_reports_flag THEN 1 ELSE 0 END)` |
| Extreme stocktake flags | `sum(CASE WHEN stock_stocktake_extreme_flag THEN 1 ELSE 0 END)` |

## Layout Plan

### Section 1: Stock and Support Status

Purpose: give operations teams a current-month picture.

Charts:

1. Stock reporting completeness rate
2. Stock reports
3. CHV app-submitted RDT/ACT stock values where available
4. TFC supervisor-reported RDT/ACT consumed and closing balance
5. TFC mRDT/ACT stockout flags
6. CHV app versus TFC stock/service reconciliation signal
7. Supervision visits
8. TFC support reports

If commodity-specific RDT/ACT fields require naming confirmation in Superset,
build the generic stock KPIs first and then replace them with commodity-specific
cards.

### Section 2: Stock Reporting Completeness

Purpose: distinguish missing stock reporting from reported low stock movement.

Charts:

1. Monthly stock completeness trend
2. District stock completeness ranking
3. Missing stock report CHV table
4. Multiple stock submission table

Suggested missing stock table columns:

- governorate
- district
- catchment
- CHV code
- expected month
- expected submission count
- actual submission count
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
- stocktake quantity
- ending balance
- stock quantity quality issue count
- stock stocktake extreme flag

### Section 4: Service Constraint Review

Purpose: help users explain low testing or treatment using CHV app stock
context and TFC supervisor monthly stock context.

Charts:

1. CHV app-submitted tested cases versus CHV app stock consumed by district/month
2. TFC tested cases versus TFC mRDT consumed/closing/stockout by district/month
3. Positive/treated cases versus TFC ACT consumed/closing/stockout by district/month
4. Treatment stockout during case count by district from CHV app submissions
5. CHV-month table combining CHV app service and stock metrics from
   `chv_period_fact`
6. TFC CHV-month table from `chv_monthly_tfc_support_fact`

Compare only after aggregating to a common CHV-month or district-month grain.

### Section 5: Supervision and TFC Monthly Reports

Purpose: show whether field support is reaching the areas that need it and what
TFC supervisors are reporting for their monthly CHV mirror data.

Charts:

1. Supervision visits by month
2. Supervision visits by target district/CHV
3. TFC support reports by month
4. TFC reported case, stock, and education summary by district
5. Support coverage table for CHV/month
6. Side-by-side CHV app versus TFC monthly comparison for the same target CHV
   or district where roster resolution allows it

### Section 6: Data Quality Exceptions

Purpose: create a review queue for analysts before figures are published.

Charts:

1. Business date quality issue count by district/month
2. Case age quality issue count by district/month
3. Stock quantity quality issue count by district/month
4. Extreme stocktake exception table
5. HF match quality summary if HF-facing views are added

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
| Reporting lane | CHV app, TFC monthly, or side-by-side | reconciliation and support sections |
| Quality flags | all | data quality section |
| HF match status | matched resolved HF | HF-facing views only |

## Interaction Flow

1. User checks stock/support status for the selected month.
2. User checks stock reporting completeness before interpreting stock movement.
3. User reviews commodity movement and exception tables.
4. User opens service constraint review when cases, testing, or treatment look
   inconsistent.
5. User checks supervision/TFC support to understand whether follow-up is
   already happening.
6. User sends data quality exceptions to the data review workflow.

## Superset Build Order

1. Confirm stock reporting completeness semantics from the first operational
   contract.
2. Build stock metrics from `CHV Period Metrics` with `period_type = 'month'`.
3. Build TFC monthly stock, stockout, case, and education metrics.
4. Build stock completeness section from `CHV Completeness`.
5. Build CHV app stock movement charts and worklists.
6. Build TFC monthly stock movement and stockout charts.
7. Build service constraint review and CHV app versus TFC monthly comparison at
   common CHV-month or district-month grain.
8. Add supervision visit charts.
9. Add data quality exception section.
10. Add HF-facing grouping only after an aggregated CHV/catchment-period dataset
   is created for that purpose.

## Acceptance Criteria

- A logistics user can find weak stock reporting and unusual stock movement by
  district, catchment, and CHV.
- Stock completeness is visible before users interpret reported stock movement.
- Support activity is visible without changing the meaning of CHV-submitted
  work metrics.
- TFC supervisor monthly stock and service reports are visible as their own
  lane and can be compared with CHV app-submitted values at a common grain.
- Data quality exceptions are specific enough to create a review queue.
- HF support grouping cannot duplicate CHV metrics because aggregation happens
  before the catchment-to-HF support slice is applied.
