# Stock Pressure & CHV Follow-up Dashboard

Date: 2026-06-30
Status: planning brief

## Dashboard Job

This dashboard is the operational follow-up surface for stock pressure and
stock-related risk. It does not treat missing daily or monthly submissions as a
hard reporting failure. CHVs can report stock once and use that stock across
later months, so the useful question is whether service volume is supported by a
recent enough known stock position.

Use this dashboard to find districts, catchments, and CHVs where cases,
testing, or treatment are happening with weak, stale, zero, or missing stock
signals.

## Primary Audience

| audience | reason they open this dashboard | likely action |
| --- | --- | --- |
| District coordinators | Find CHVs or catchments with stock pressure risk | Follow up on resupply or stock reporting |
| CHV supervisors | Review CHVs with cases but weak stock position | Contact CHVs or plan field support |
| Supply/logistics team | Review RDT/ACT pressure and stocktake signals | Plan resupply or investigate abnormal stock |
| M&E officers | Interpret service trends with stock context | Decide whether stock risk explains low testing or treatment |
| Data team | Investigate stock data exceptions | Review repeated reports, stale stock, and stocktake extremes |

## Decision Questions

| decision | question the dashboard must answer | primary metric family |
| --- | --- | --- |
| Is service volume under stock pressure? | Which CHV/months have tested or positive cases with missing, stale, or zero latest stock position? | Stock pressure |
| Where should follow-up start? | Which districts/catchments combine high cases and weak stock signals? | Priority ranking |
| Is there a direct stockout signal? | Where did case forms record treatment stockout? | Direct stockout |
| Is the stock signal usable? | Are stock observations recent enough and commodity coverage broad enough? | Stock position quality |
| Are records clean? | Are there repeated stock reports, date issues, or extreme stocktake values? | Data quality |

## Primary Superset Datasets

| dataset | source table | time column | dashboard use |
| --- | --- | --- | --- |
| CHV Period Metrics | `iccm_work.chv_period_fact` | `period_start_date` | Current observed case, awareness, and stock report volume |
| CHV Stock Pressure Month | `iccm_work.chv_stock_pressure_month_fact` | `period_start_date` | Planned stock pressure and latest-position surface |
| CHV Submitted Work Drilldown | `iccm_work.chv_submitted_work_fact` | `business_date` | Source/event detail after a user selects a CHV or period |

Until `chv_stock_pressure_month_fact` exists, use `chv_period_fact` for observed
monthly service and stock report volume only. Do not use
`chv_completeness_fact`.

## Metric Set

### Observed Service Volume

| metric | expression |
| --- | --- |
| Tested cases | `sum(case_tested_count)` |
| Positive cases | `sum(case_positive_count)` |
| Treated cases | `sum(case_managed_treatment_count)` |
| Direct treatment stockout cases | `sum(case_treatment_stockout_count)` |
| Positivity rate | `sum(case_positive_count)::numeric / nullif(sum(case_tested_count), 0)` |

### Observed Stock Activity

| metric | expression |
| --- | --- |
| Stock reports in month | `sum(stock_report_count)` |
| Stock reporting CHV-months | count rows where `stock_report_count > 0` |
| Commodity rows | `sum(stock_commodity_row_count)` |
| RDT stocktake quantity | `sum(stock_rdt_stocktake_quantity)` |
| ACT stocktake quantity | `sum(stock_act_stocktake_quantity_without_extreme)` |
| Multiple stock report rows | `sum(CASE WHEN stock_multiple_reports_flag THEN 1 ELSE 0 END)` |

### Planned Stock Pressure Metrics

These belong in `chv_stock_pressure_month_fact`:

| metric | meaning |
| --- | --- |
| Latest RDT stocktake | latest known RDT stock position as of month end |
| Latest ACT stocktake | latest known ACT stock position as of month end, excluding extreme ACT80 |
| RDT stock age days | age of latest RDT stock observation at month end |
| ACT stock age days | age of latest ACT stock observation at month end |
| Tested with no RDT position | tested cases present, no prior RDT stock observation |
| Positive with no ACT position | positive cases present, no prior ACT stock observation |
| Tested with zero latest RDT | tested cases present, latest RDT stocktake equals zero |
| Positive with zero latest ACT | positive cases present, latest ACT stocktake equals zero |
| Stale stock position flags | latest stock position older than selected threshold |

## Metric Rules

- Do not calculate an expected reporting denominator.
- Do not use `complete_flag`, `missing_flag`, or `expected_submission_count`.
- Direct stockout means `case_treatment_stockout_count` only.
- Stocktake-based pressure is risk/context, not confirmed stockout.
- Compare cases to latest known stock position as of month end, not only
  same-month stock reports.
- Aggregate to district/month for first-read charts; use CHV/month for
  follow-up drilldown.

## Layout Plan

### Section 1: Stock Pressure Status

Purpose: show whether service volume is occurring with weak stock signals.

Charts:

1. Tested cases
2. Positive cases
3. Direct treatment stockout cases
4. Stock reports in month
5. Latest RDT stock pressure risk
6. Latest ACT stock pressure risk
7. Stale stock position count
8. Multiple stock report count

### Section 2: District Priority View

Purpose: identify districts where cases and weak stock signals overlap.

Charts:

1. District table with tested, positives, treated, direct stockout, stock
   reports, latest RDT/ACT position flags, and stale stock flags
2. District bar chart for positive cases with missing/stale ACT position
3. District bar chart for tested cases with missing/stale RDT position

### Section 3: Stock Position Trend

Purpose: show stock report activity and latest known stock signals over time.

Charts:

1. Monthly stock report count
2. Monthly RDT stocktake quantity
3. Monthly ACT stocktake quantity without extreme
4. Latest-position age distribution
5. Commodity coverage distribution

### Section 4: CHV Follow-up Worklist

Purpose: provide a concrete list for supervisors.

Suggested columns:

- month
- district
- catchment
- CHV code
- tested cases
- positive cases
- treated cases
- direct treatment stockout cases
- latest RDT stocktake
- latest RDT stock age days
- latest ACT stocktake
- latest ACT stock age days
- no-prior-stock flags
- stale-stock flags
- zero-latest-stock flags
- stock reports in month
- multiple stock report flag

### Section 5: Data Quality Review

Purpose: separate operational stock pressure from data correction.

Charts:

1. Stock quantity quality issue table
2. Extreme stocktake table
3. Repeated stock reports table
4. Source/event drilldown table

## Filters

| filter | default | applies to |
| --- | --- | --- |
| Month range | latest 6 months | all sections |
| Governorate | all | geography-aware charts |
| District | all | geography-aware charts |
| Catchment | all | catchment and CHV charts |
| CHV team/code | all | CHV-level worklists |
| Stock age threshold | 31 or 62 days | planned pressure flags |
| Quality flags | all | data quality section |

## Superset Build Order

1. Use `CHV Period Metrics` for immediate observed service and stock report
   charts.
2. Build `chv_stock_pressure_month_fact` in `iccm_work`.
3. Create the `iccm_chv_stock_pressure_month` Superset dataset.
4. Build district/month pressure charts.
5. Build CHV follow-up worklist.
6. Add source drilldown from `CHV Submitted Work Drilldown`.

## Acceptance Criteria

- No chart uses `chv_completeness_fact`.
- No chart presents missing submissions as zero service or failed reporting.
- Stockout is confirmed only from case-register treatment stockout.
- Stocktake-derived indicators are labeled as stock pressure/risk.
- A supervisor can find CHVs with cases and weak stock position within two
  filters.
