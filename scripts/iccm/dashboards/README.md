# ICCM / CHV Dashboard Notes

Date: 2026-06-29

This folder contains planning briefs and durable working notes for ICCM/CHV
Superset dashboard work. The numbered files are the dashboard starting point.

## Planning Briefs

| order | file | role |
| ---: | --- | --- |
| 1 | [01_iccm_executive_overview.md](/home/hamza/datarun_analytics/scripts/iccm/dashboards/01_iccm_executive_overview.md) | Leadership overview. |
| 2 | [02_stock_pressure_chv_followup.md](/home/hamza/datarun_analytics/scripts/iccm/dashboards/02_stock_pressure_chv_followup.md) | Stock pressure, risk, and CHV follow-up. |
| 3 | [03_service_delivery_trends.md](/home/hamza/datarun_analytics/scripts/iccm/dashboards/03_service_delivery_trends.md) | Service delivery trend review. |
| 4 | [04_stock_support_data_quality.md](/home/hamza/datarun_analytics/scripts/iccm/dashboards/04_stock_support_data_quality.md) | Stock, support, and data quality explanation. |

## Durable Rules

- Repository documentation under `scripts/` and its upstream work products are
  the design authority for ICCM/CHV dashboard targets.
- Legacy Superset dashboards and charts may be inventoried for context, naming,
  usage clues, and migration planning, but they must not determine the target
  design unless the user explicitly asks for migration.
- Superset datasets created for this package should start with `iccm_...` and
  point to canonical `iccm_work` surfaces unless a numbered dashboard brief
  requires an upstream or derived SQL dataset.
- CHV-submitted work is the canonical operational source for CHV service,
  awareness, case, and CHV stock metrics.
- Use `iccm_work.chv_service_volume_month_fact` for current monthly service
  dashboards and `iccm_work.chv_stock_pressure_month_fact` for stock pressure.
- Do not use `iccm_work.chv_period_fact` for current dashboard work. It is
  marked for removal because its generic period contract mixes service, stock,
  day, and month concerns.
- Do not use `iccm_work.chv_completeness_fact` for current dashboard work. It
  encodes a hard expected-reporting contract that does not match the observed
  CHV submission pattern.
- Stock analysis should use observed reports and latest known stock position.
  Stock pressure is risk/context unless it comes from the direct case-register
  stockout field.
- The CHV roster is the current assignment and adoption context. User and
  activation fields are app-readiness proxies, not proof of service delivery.
- TFC monthly reports are support and reconciliation data. Show them as their
  own lane or fallback label; do not merge them into CHV-submitted totals.
- Supervision visits are support activity. They are not CHV service delivery.
- HF grouping is a support slice through catchments until a stronger explicit
  CHV-to-HF relation is introduced.
- Every aggregate dashboard number must have a path to the underlying rows or
  the exact query/dataset that produced it.
- Do not add a new decision layer on top of the numbered briefs
  unless the user explicitly asks for that reset.

## Superset Asset Traceability

Saved Superset assets created or changed through MCP must be logged in
[MCP_WORK_REGISTRY.md](/home/hamza/datarun_analytics/scripts/iccm/dashboards/MCP_WORK_REGISTRY.md).
Preview-only charts do not need registry entries.

Durable MCP/Superset workflow findings are kept in
[SUPERSET_MCP_PATTERNS.md](/home/hamza/datarun_analytics/scripts/iccm/dashboards/SUPERSET_MCP_PATTERNS.md).
