# ICCM / CHV Dashboard Notes

Date: 2026-06-30
Status: Wave 6 reset

This folder contains the current ICCM/CHV Superset dashboard briefs and durable
MCP notes. The target design comes from `scripts/iccm` and the active
`iccm_work` surfaces, not from legacy Superset assets.

## Active Surfaces

| Superset dataset | Superset ID | source table | role |
| --- | ---: | --- | --- |
| `iccm_chv_service_volume_month` | 154 | `iccm_work.chv_service_volume_month_fact` | Monthly observed case and awareness service volume. |
| `iccm_chv_reporting_readiness_month` | 155 | `iccm_work.chv_reporting_readiness_month_fact` | Active-current CHV/month reporting denominator, current user linkage, no-reporting-evidence CHVs, and TFC support evidence. |
| `iccm_chv_stock_pressure_month` | 152 | `iccm_work.chv_stock_pressure_month_fact` | Monthly stock pressure and latest known RDT/ACT position. |
| `iccm_chv_submitted_work_drilldown` | 150 | `iccm_work.chv_submitted_work_fact` | Source-row drilldown and reconciliation. |
| `iccm_chv_monthly_tfc_support` | 153 | `iccm_work.chv_monthly_tfc_support_fact` | Separate TFC support/reconciliation lane. |
| `iccm_chv_assignment_roster` | 151 | `iccm_work.chv_assignment_roster` | Roster, assignment, and user-linkage context. |

The monthly service, readiness, and stock-pressure datasets use
`period_start_date` as the Superset time column.

## Reporting Mode

All current ICCM/CHV dashboards use observed monthly reporting mode:

- Rows are created from submitted CHV work or observed stock/support reports.
- Reporting-rate and no-reporting-evidence views use
  `iccm_chv_reporting_readiness_month`; do not use observed service rows as
  the active-current-CHV denominator.
- The current calendar month is month-to-date, not a complete-month
  denominator.
- Absence of a service or stock row is not zero activity and is not a reporting
  failure by itself.
- Cross-topic comparisons happen at monthly CHV/catchment grain or higher.
- TFC and supervision are support lanes and do not replace CHV-submitted
  service totals.

## Build Sequence

Do not build one dashboard that tries to answer every ICCM question. Build
separate dashboards by audience and decision job:

| build order | dashboard | primary audience | dashboard goal |
| ---: | --- | --- | --- |
| 1 | [Service Delivery Trends](./03_service_delivery_trends.md) | M&E officers, program managers, technical leads | Explain observed service trends and geography. |
| 2 | [Stock Pressure & CHV Follow-up](./02_stock_pressure_chv_followup.md) | District coordinators, CHV supervisors, supply/logistics | Produce a follow-up queue for weak stock position around active CHV service. |
| 3 | [ICCM Executive Overview](./01_iccm_executive_overview.md) | National and governorate leadership, senior M&E | Summarize national/monthly status and priority districts after detailed metrics are accepted. |
| 4 | [Stock / Support / Data Quality](./04_stock_support_data_quality.md) | Supply/logistics, support teams, data quality reviewers | Explain operational constraints and source data issues behind service and stock signals. |

This sequence lets the metric definitions settle in the detailed views before
leadership KPIs are saved.

## Durable Rules

- CHV-submitted work is the canonical source for CHV service, awareness, case,
  and CHV stock metrics.
- Use `iccm_chv_service_volume_month` for first-read monthly service metrics.
- Use `iccm_chv_reporting_readiness_month` for active-current CHVs, current
  user linkage, direct-submission rate, no-reporting-evidence CHVs, and TFC
  evidence without direct submission.
- Use `iccm_chv_stock_pressure_month` for stock pressure, stock-position age,
  and stock-versus-case risk.
- Use `iccm_chv_submitted_work_drilldown` only for source-row tables,
  reconciliation, and investigation.
- Do not convert absent service or stock rows into zero activity.
- Stockout is confirmed only from the direct case-register treatment stockout
  field. Stocktake-derived signals are pressure/risk context.
- TFC and supervision are support lanes. Keep them separate from CHV-submitted
  totals.
- HF grouping is a support view through catchments and should happen after CHV
  metrics are already aggregated.
- Every saved KPI, chart, and dashboard must have a clear source dataset and
  grain.

## Superset Asset Traceability

Saved Superset assets created or changed through MCP must be logged in
[MCP_WORK_REGISTRY.md](./MCP_WORK_REGISTRY.md). Preview-only charts do not need
registry entries.

Durable MCP/Superset workflow findings are kept in
[SUPERSET_MCP_PATTERNS.md](./SUPERSET_MCP_PATTERNS.md).
