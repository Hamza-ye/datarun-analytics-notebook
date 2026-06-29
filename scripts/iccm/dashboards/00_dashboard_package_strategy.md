# ICCM CHV Dashboard Package Strategy

Date: 2026-06-29
Status: draft strategy
Work package: `ICCM_CHV_2026`

This document is the package-level strategy for the minimal Superset dashboard
set around the canonical ICCM/CHV tables. It should be used to refine the
individual dashboard briefs before any saved Superset dashboard build.

## Strategy Stamp

Build a small dashboard package from the canonical `iccm_work` surfaces. Do not
use legacy Superset ICCM dashboards or charts as design inputs unless the user
explicitly asks for migration.

The package should answer four recurring needs:

1. Can leadership trust the reporting base?
2. Where should district and program teams follow up?
3. What is changing in testing, positives, treatment, referral, and awareness?
4. What stock, support, or data quality issues explain service delivery?

Do not build one dashboard that tries to answer every question. The user groups
make different decisions, and the source tables have different grains.

## Minimal Dashboard Set

| order | dashboard | primary audience | job |
| ---: | --- | --- | --- |
| 1 | `ICCM CHV | 02 Reporting Completeness & CHV Follow-up` | District coordinators, supervisors, M&E | Produce follow-up lists and reporting-confidence context. |
| 2 | `ICCM CHV | 01 Executive Overview` | Program leadership, governorate/district leadership, partners | Show a compact program-health view and priority districts. |
| 3 | `ICCM CHV | 03 Service Delivery Trends` | Program managers, analysts, surveillance/technical leads | Explain trends in testing, positives, treatment, referral, age mix, and awareness. |
| 4 | `ICCM CHV | 04 Stock / Support / Data Quality` | Supply/logistics, support teams, data quality reviewers | Explain stock reporting, commodity movement, support activity, and data quality exceptions. |

This is still minimal because each dashboard has a distinct decision owner. Do
not add separate first-pass dashboards for roster, submitted-work drilldown,
supervision, TFC support, or HF grouping. Use those as sections, filters,
drilldowns, or later enhancements.

## Build Priority

Build reporting completeness first. It is the confidence layer for every other
dashboard and gives field teams an immediate action list.

Recommended sequence:

1. Dataset readiness and shared metrics.
2. Reporting Completeness & CHV Follow-up MVP.
3. Executive Overview MVP.
4. Service Delivery Trends MVP.
5. Stock / Support / Data Quality MVP.
6. Cross-dashboard polish, links, filter alignment, and final status updates.

## Canonical Dataset Plan

Create or refresh Superset datasets from the canonical tables below. If a
physical dataset is missing or lacks usable metrics, fix the dataset rather than
using old dashboard assets.

| Superset dataset | source table | time column | role |
| --- | --- | --- | --- |
| `ICCM CHV | CHV Period Metrics` | `iccm_work.chv_period_fact` | `period_start_date` | Main service delivery, awareness, stock, and quality metrics. |
| `ICCM CHV | CHV Completeness` | `iccm_work.chv_completeness_fact` | `expected_period_start_date` | Expected-vs-actual reporting and missing CHV follow-up. |
| `ICCM CHV | Submitted Work Drilldown` | `iccm_work.chv_submitted_work_fact` | `business_date` | Source/event drilldown only. |
| `ICCM CHV | CHV Roster` | `iccm_work.chv_assignment_roster` | none | Roster/context lookup and roster QA. |
| `ICCM CHV | Supervision Visits` | `iccm_work.chv_supervision_visit_fact` | `business_date` | Support visit signals. |
| `ICCM CHV | Monthly TFC Support` | `iccm_work.chv_monthly_tfc_support_fact` | `business_month` | District/coordinator support and reconciliation signals. |
| `ICCM CHV | HF Catchment Support` | `iccm_work.chv_hf_catchment_support_slice` | none | Optional HF-facing grouping after aggregation. |

Prefer physical datasets for the canonical tables. Use virtual datasets only
when the dashboard needs a stable pre-aggregated worklist or safe HF grouping
that Superset cannot express cleanly from the physical table.

## Likely Virtual Datasets

Create virtual datasets only when they simplify a dashboard safely. Do not use
them to hide unclear metric definitions.

| virtual dataset | source | purpose | priority |
| --- | --- | --- | --- |
| `ICCM CHV | Missing Reporting Worklist` | `chv_completeness_fact` | Filtered missing/late/multiple expected rows for CHV follow-up. | MVP for completeness |
| `ICCM CHV | Executive District Month Summary` | aggregated `chv_period_fact` plus aggregated `chv_completeness_fact` | District priority table with completeness and service metrics at common district-month grain. | MVP for executive |
| `ICCM CHV | Repeated Missing CHVs` | `chv_completeness_fact` | "Missed N periods in selected window" style follow-up. | review |
| `ICCM CHV | Stock Monthly Worklist` | `chv_completeness_fact` and/or `chv_period_fact` | Missing stock reports and monthly stock exceptions. | MVP for stock |
| `ICCM CHV | HF Period Summary` | aggregated CHV/catchment-period metrics joined to `chv_hf_catchment_support_slice` | HF-facing grouping after safe aggregation. | later |

The first two virtual datasets are the most likely to pay for themselves. The
others should be created only when the MVP dashboard needs them.

## Shared Metric Rules

Use ratio-of-sums for all rates:

```sql
sum(numerator)::numeric / nullif(sum(denominator), 0)
```

Do not average row-level rates. Do not treat missing reports as zero work.

Core shared metrics:

| family | metrics |
| --- | --- |
| Reporting | expected submissions, actual submissions, completeness rate, missing expected rows, late/out-of-period rows, multiple submission rows |
| Case/service | tested cases, not-tested cases, positive cases, positivity rate, treated cases, referral cases, severe cases |
| Awareness | awareness sessions, total beneficiaries, topic-specific beneficiaries |
| Stock | stock reports, RDT received/consumed/ending balance, ACT received/consumed/ending balance, stock quantity quality issues |
| Support | supervision visits, TFC support reports |
| Data quality | business date issues, case age issues, stock quantity issues, extreme stocktake flags, roster unmatched counts |

## Shared Filters

Use the same visible filter vocabulary across dashboards where the source table
supports it:

| filter | default | note |
| --- | --- | --- |
| Date/month range | latest complete period or latest 6 months | Use the table's primary BI date. |
| Governorate | all | From canonical org-unit columns. |
| District | all | Primary operational geography. |
| Catchment | all | Use in detailed views and worklists. |
| CHV team/code | all | Use in operational and drilldown sections. |
| Work type | explicit selection | Required for completeness. |
| Expected period type | explicit selection | Do not mix daily and monthly completeness silently. |
| Period type | `month` for administration | Switch intentionally to `day` for daily detail. |
| Quality flags | all | Add quick filters in exception sections. |

## MVP Shape By Dashboard

### 1. Reporting Completeness & CHV Follow-up

Minimum sections:

- KPI band: completeness rate, expected, actual, missing, multiple, late/out-of-period.
- Trend: actual versus expected over time by work type.
- Geography: district/catchment ranking by completeness and missing rows.
- Worklist: CHVs missing expected reports for the selected period.
- Exceptions: multiple submissions, late/out-of-period, completeness quality flags.

Acceptance gate: a supervisor can filter to a district and produce a CHV
follow-up list without source-row work.

### 2. Executive Overview

Minimum sections:

- KPI band: completeness, active reporting CHVs, tested, positive, positivity,
  treated, referred, awareness beneficiaries.
- Monthly trend: tested, positive, positivity, treated/referral, awareness.
- District priority table: completeness plus service metrics by district.
- Compact confidence and operational signal: missing reports, stock reports,
  supervision or TFC counts.

Acceptance gate: leadership can identify priority districts and see whether
headline metrics are credible.

### 3. Service Delivery Trends

Minimum sections:

- KPI band: tested, positive, positivity, treated, referrals, severe cases,
  awareness sessions, awareness beneficiaries.
- Case trend: tested versus positive and positivity over time.
- Management/referral: positives, treated, referrals, severe cases.
- Geography/outliers: district and catchment ranking.
- Awareness: sessions and beneficiaries compared with case burden.
- Drilldown: CHV-period table; source-event table only at the bottom.

Acceptance gate: an analyst can explain whether changes are testing volume,
positivity, geography, treatment/referral pattern, or reporting coverage.

### 4. Stock / Support / Data Quality

Minimum sections:

- KPI band: stock completeness, stock reports, RDT/ACT consumed and ending
  balance, supervision visits, TFC support reports.
- Stock completeness: trend, district ranking, missing stock report worklist.
- Commodity movement: RDT/ACT received, consumed, ending balance, loss/corrupt,
  extreme stocktake exceptions.
- Service constraint review: cases/testing/treatment beside stock metrics from
  `chv_period_fact`.
- Support: supervision and TFC support trends and district tables.
- Data quality: date, age, stock quantity, and extreme stocktake worklists.

Acceptance gate: operations can distinguish missing stock reporting from
reported low stock and identify review queues.

## First-Pass Exclusions

Keep these out of the first saved dashboard package unless the user explicitly
raises them:

- Pixel-perfect dashboard layout work.
- Direct joins from source/event rows to stock, supervision, TFC, or HF support.
- Formal performance scores that combine mixed grains or unapproved weights.
- HF-facing rollups unless built through a pre-aggregated CHV/catchment-period
  virtual dataset and `chv_hf_catchment_support_slice`.
- New physical database tables from Superset. Use repo SQL builds for physical
  surfaces.

## Review Gates Before Saving Dashboards

Before saving any dashboard:

1. Dataset names and source tables match this strategy.
2. Rates use summed numerators and denominators.
3. Completeness views do not mix work types or daily/monthly expectations by
   accident.
4. Drilldown charts are below summary sections.
5. Saved assets use the MCP work stamp and are registered in
   `MCP_WORK_REGISTRY.md`.

## Next Refinement Pass

Tighten each dashboard brief against this strategy:

1. Remove duplicated explanation that belongs here.
2. Mark each chart as `MVP`, `review`, or `later`.
3. Confirm each chart's source dataset and metric expression.
4. Identify virtual datasets needed before Superset build.
