# ICCM / CHV Dashboard Work Sequence

Date: 2026-06-30
Status: Wave 6 current sequence

Use repository contracts under [`scripts/`](../scripts/) as the target design source. Legacy
Superset dashboards and charts are reference or migration inputs only when the
user explicitly asks for migration.

## Current Superset Datasets

| dataset | Superset ID | source |
| --- | ---: | --- |
| `iccm_chv_service_volume_month` | 148 | `iccm_work.chv_service_volume_month_fact` |
| `iccm_chv_stock_pressure_month` | 149 | `iccm_work.chv_stock_pressure_month_fact` |
| `iccm_chv_submitted_work_drilldown` | 143 | `iccm_work.chv_submitted_work_fact` |
| `iccm_chv_monthly_tfc_support` | 144 | `iccm_work.chv_monthly_tfc_support_fact` |
| `iccm_chv_assignment_roster` | 145 | `iccm_work.chv_assignment_roster` |

Datasets 148 and 149 use `period_start_date` as the main Superset time column.

Reporting mode is observed monthly. Current calendar-month charts are
month-to-date and must not be treated as complete-month denominators. Absence
of a CHV service or stock row is not zero activity.

## Current Sequence

1. Build Service Delivery Trends first from `iccm_chv_service_volume_month`.
2. Build Stock Pressure & CHV Follow-up from
   `iccm_chv_stock_pressure_month`.
3. Add source/event drilldown tables from `iccm_chv_submitted_work_drilldown`.
4. Build the Executive Overview by reusing accepted service and stock-pressure
   metrics.
5. Build Stock / Support / Data Quality as the explanatory operations view.
6. Add TFC support as a separate lane from `iccm_chv_monthly_tfc_support`.
7. Add roster and HF grouping only where a dashboard section explicitly needs
   context after metrics are already aggregated.
8. Record every saved dashboard, chart, virtual dataset, or saved query in
   [dashboards/MCP_WORK_REGISTRY.md](./dashboards/MCP_WORK_REGISTRY.md).

Preview charts before saving. Save a small draft chart set and dashboard first;
expand only after the section composition is accepted.

Do not add tracking-only Superset tags or metadata. The registry is enough.
