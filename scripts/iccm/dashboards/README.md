# ICCM CHV Dashboard Package

Date started: 2026-06-29
Work package: `ICCM_CHV_2026`

This folder is the working place for the minimal Superset dashboard package
around the canonical ICCM/CHV tables.

## Source Of Truth

Build dashboard definitions from the repository docs, not from existing
Superset dashboards or charts:

- [00_dashboard_package_strategy.md](/home/hamza/datarun_analytics/scripts/iccm/dashboards/00_dashboard_package_strategy.md)
- [../SURFACE_GUIDE.md](/home/hamza/datarun_analytics/scripts/iccm/SURFACE_GUIDE.md)
- [../WORK_STRATEGY_AND_PLAN.md](/home/hamza/datarun_analytics/scripts/iccm/WORK_STRATEGY_AND_PLAN.md)
- [01_iccm_executive_overview.md](/home/hamza/datarun_analytics/scripts/iccm/dashboards/01_iccm_executive_overview.md)
- [02_reporting_completeness_chv_followup.md](/home/hamza/datarun_analytics/scripts/iccm/dashboards/02_reporting_completeness_chv_followup.md)
- [03_service_delivery_trends.md](/home/hamza/datarun_analytics/scripts/iccm/dashboards/03_service_delivery_trends.md)
- [04_stock_support_data_quality.md](/home/hamza/datarun_analytics/scripts/iccm/dashboards/04_stock_support_data_quality.md)

Legacy Superset ICCM assets may be useful for migration only if the user asks
for that explicitly. They are not target design inputs for this package.

## Minimal Dashboard Set

Build in this order unless the user changes priority. The completeness dashboard
comes first because it controls confidence in the case, awareness, and stock
views.

1. `ICCM CHV | 02 Reporting Completeness & CHV Follow-up`
2. `ICCM CHV | 01 Executive Overview`
3. `ICCM CHV | 03 Service Delivery Trends`
4. `ICCM CHV | 04 Stock / Support / Data Quality`

## MCP Work Tracking

Use the durable Superset MCP asset stamp and naming convention in:

- [../../../superset-lab/USER_MCP_PLAYBOOK.md](/home/hamza/datarun_analytics/superset-lab/USER_MCP_PLAYBOOK.md)

Record saved Superset assets here:

- [MCP_WORK_REGISTRY.md](/home/hamza/datarun_analytics/scripts/iccm/dashboards/MCP_WORK_REGISTRY.md)

Preview-only chart links do not need registry entries. Once an asset is saved,
register its Superset ID or UUID, title, source dataset/table, source proposal,
status, and date.

## Current Durable Discovery

- 2026-06-29: Superset MCP is reachable through the local tunnel and can query
  `datarun_meta` with `execute_sql`.
- 2026-06-29: all seven canonical `iccm_work` tables exist and are queryable
  through the Superset MCP SQL path.
- 2026-06-29: existing Superset ICCM dashboards/charts are legacy/incomplete
  context and should not determine this package design.
- 2026-06-29: registered Superset datasets may not cover every canonical table
  or metric yet. Build or refresh datasets from the canonical `iccm_work`
  tables as needed.

Recheck live table availability through MCP when freshness matters; do not
copy dated row counts into dashboard definitions.
