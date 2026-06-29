# ICCM / CHV Dashboard Contracts

Date: 2026-06-29

This folder defines the ICCM/CHV Superset dashboard package. Treat these files
as decision and metric contracts before treating them as visual build plans.

The first dashboard must prove the operational reporting model before executive
or analytical dashboards depend on it. That means the first accepted slice fixes:

- audience and decision
- canonical source and supporting source lanes
- reporting grain
- reporting period and cutoff semantics
- required filters and drilldowns
- reconciliation labels
- data freshness and acceptance checks

## Build Order

| order | file | role |
| ---: | --- | --- |
| 0 | [00_chv_reporting_operations_contract.md](/home/hamza/datarun_analytics/scripts/iccm/dashboards/00_chv_reporting_operations_contract.md) | First-slice decision and metric contract. |
| 1 | [02_reporting_completeness_chv_followup.md](/home/hamza/datarun_analytics/scripts/iccm/dashboards/02_reporting_completeness_chv_followup.md) | First operational Superset dashboard. |
| 2 | [01_iccm_executive_overview.md](/home/hamza/datarun_analytics/scripts/iccm/dashboards/01_iccm_executive_overview.md) | Leadership overview after the first slice is accepted. |
| 3 | [03_service_delivery_trends.md](/home/hamza/datarun_analytics/scripts/iccm/dashboards/03_service_delivery_trends.md) | Analytical trend review using accepted completeness context. |
| 4 | [04_stock_support_data_quality.md](/home/hamza/datarun_analytics/scripts/iccm/dashboards/04_stock_support_data_quality.md) | Stock, support, reconciliation, and data quality explanation. |

## Package Rules

- Repository documentation under `scripts/` and its upstream work products are
  the design authority for ICCM/CHV dashboard targets.
- Legacy Superset dashboards and charts may be inventoried for context, naming,
  usage clues, and migration planning, but they must not determine the target
  design unless the user explicitly asks for migration.
- Superset datasets created for this package should start with `iccm_...` and
  point to canonical `iccm_work` surfaces unless a documented dashboard contract
  requires an upstream or derived SQL dataset.
- CHV-submitted work is the canonical operational source for CHV service,
  awareness, case, and CHV stock metrics.
- Reporting completeness is a canonical control surface. Missing reporting is a
  reporting/adoption gap, not zero service delivery.
- The CHV roster is the current assignment and adoption context. User and
  activation fields are app-readiness proxies, not proof of service delivery.
- TFC monthly reports are support and reconciliation data. Show them as their
  own lane or fallback label; do not merge them into CHV-submitted totals.
- Supervision visits are support activity. They are not CHV service delivery.
- HF grouping is a support slice through catchments until a stronger explicit
  CHV-to-HF relation is introduced.
- Every aggregate dashboard number must have a path to the underlying rows or
  the exact query/dataset that produced it.

## Superset Asset Traceability

Saved Superset assets created or changed through MCP must be logged in
[MCP_WORK_REGISTRY.md](/home/hamza/datarun_analytics/scripts/iccm/dashboards/MCP_WORK_REGISTRY.md).
Preview-only charts do not need registry entries.

Durable MCP/Superset workflow findings are kept in
[SUPERSET_MCP_PATTERNS.md](/home/hamza/datarun_analytics/scripts/iccm/dashboards/SUPERSET_MCP_PATTERNS.md).
