# ICCM / CHV Dashboard Work Sequence

Date: 2026-06-29
Status: current planning note

Use repository contracts under `scripts/` as the target design source. Legacy
Superset dashboards and charts are reference or migration inputs only when the
user explicitly asks for migration.

## Current Sequence

1. Verify Superset MCP health through the local tunnel and confirm ICCM dataset
   IDs.
2. Start from the numbered dashboard briefs in
   [dashboards/README.md](/home/hamza/datarun_analytics/scripts/iccm/dashboards/README.md).
3. Run read-only SQL checks for observed service volume, stock pressure,
   roster scope, duplicate grains, latest dates, and CHV/TFC lane separation.
4. Preview first-slice charts for service volume, stock pressure,
   roster/app-readiness, weak districts/catchments, CHV follow-up worklists,
   and exception tables.
5. Prefer Superset for dashboard-specific views, filters, and chart logic. Raise
   a durable `iccm_work` table or column change only when it would prevent
   repeated, fragile, or unclear dashboard logic without breaking the contract.
6. Save reviewed Superset assets only after the chart purpose and source metric
   are accepted.
7. Record every saved dashboard, chart, virtual dataset, or saved query in
   [dashboards/MCP_WORK_REGISTRY.md](/home/hamza/datarun_analytics/scripts/iccm/dashboards/MCP_WORK_REGISTRY.md).
8. Assemble the first dashboard, validate drilldowns against KPI totals, then
   move to executive, service trend, and stock/support dashboards.

Do not add tracking-only Superset tags or metadata. The registry is enough.
