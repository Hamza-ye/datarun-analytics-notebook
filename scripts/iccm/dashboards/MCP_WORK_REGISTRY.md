# ICCM CHV Superset MCP Work Registry

This file tracks saved Superset assets created or changed through MCP for ICCM
dashboard work. Preview-only charts do not need entries.

This registry is traceability only. It is not design authority and does not
override the numbered planning briefs in this folder. Draft assets may have
been created during exploration; review them against the current briefs before
reuse.

## Registry

| date | status | asset type | Superset ID / UUID | title | source table / dataset | context | notes |
| --- | --- | --- | --- | --- | --- | --- | --- |
| 2026-07-01 | draft | virtual dataset | 155 | `iccm_chv_reporting_readiness_month` | `iccm_work.chv_reporting_readiness_month_fact` | ICCM reporting/readiness dataset | Active-current CHV/month denominator, current user linkage, direct-submission rates, no-reporting-evidence CHVs, and TFC support evidence with dataset description, column descriptions, and metrics. |
| 2026-06-30 | draft | virtual dataset | 154 | `iccm_chv_service_volume_month` | `iccm_work.chv_service_volume_month_fact` | replacement ICCM dataset | Monthly CHV service-volume surface with dataset description, column descriptions, and service metrics. |
| 2026-06-30 | draft | virtual dataset | 150 | `iccm_chv_submitted_work_drilldown` | `iccm_work.chv_submitted_work_fact` | replacement ICCM dataset | Event-level CHV submitted work drilldown with dataset description, column descriptions, and analytics metrics. |
| 2026-06-30 | draft | virtual dataset | 151 | `iccm_chv_assignment_roster` | `iccm_work.chv_assignment_roster` | replacement ICCM dataset | CHV roster and assignment context with dataset description, column descriptions, and roster metrics. |
| 2026-06-30 | draft | virtual dataset | 152 | `iccm_chv_stock_pressure_month` | `iccm_work.chv_stock_pressure_month_fact` | replacement ICCM dataset | Monthly stock pressure surface with dataset description, column descriptions, and stock/case pressure metrics. |
| 2026-06-30 | draft | virtual dataset | 153 | `iccm_chv_monthly_tfc_support` | `iccm_work.chv_monthly_tfc_support_fact` | replacement ICCM dataset | Monthly TFC support surface with dataset description, column descriptions, and TFC support metrics. |
| 2026-06-30 | draft | virtual dataset | 148 | `iccm_chv_service_volume_month` | `iccm_work.chv_service_volume_month_fact` | Wave 6 saved ICCM dataset | Monthly observed CHV case and awareness service volume; main time column `period_start_date`. |
| 2026-06-30 | draft | virtual dataset | 149 | `iccm_chv_stock_pressure_month` | `iccm_work.chv_stock_pressure_month_fact` | Wave 6 saved ICCM dataset | Monthly stock pressure and latest known RDT/ACT position; main time column `period_start_date`. |
| 2026-06-29 | draft | virtual dataset | 143 | `iccm_chv_submitted_work_drilldown` | `iccm_work.chv_submitted_work_fact` | saved ICCM dataset | Source/event drilldown dataset for CHV-submitted work. |
| 2026-06-29 | draft | virtual dataset | 144 | `iccm_chv_monthly_tfc_support` | `iccm_work.chv_monthly_tfc_support_fact` | saved ICCM dataset | TFC support/reconciliation surface; not CHV canonical truth. |
| 2026-06-29 | draft | virtual dataset | 145 | `iccm_chv_assignment_roster` | `iccm_work.chv_assignment_roster` | saved ICCM dataset | Roster, assignment, and user-linkage context dataset. |

## Status Values

| status | meaning |
| --- | --- |
| `draft` | Saved for construction and iteration. |
| `review` | Ready for review. |
| `approved` | Approved, but not necessarily published. |
| `published` | Intended for routine use. |
