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
| 2026-06-30 | draft | virtual dataset | 148 | `iccm_chv_service_volume_month` | `iccm_work.chv_service_volume_month_fact` | Wave 6 saved ICCM dataset | Monthly observed CHV case and awareness service volume; main time column `period_start_date`. |
| 2026-06-30 | draft | virtual dataset | 149 | `iccm_chv_stock_pressure_month` | `iccm_work.chv_stock_pressure_month_fact` | Wave 6 saved ICCM dataset | Monthly stock pressure and latest known RDT/ACT position; main time column `period_start_date`. |
| 2026-06-29 | draft | virtual dataset | 143 | `iccm_chv_submitted_work_drilldown` | `iccm_work.chv_submitted_work_fact` | saved ICCM dataset | Source/event drilldown dataset for CHV-submitted work. |
| 2026-06-29 | draft | virtual dataset | 144 | `iccm_chv_monthly_tfc_support` | `iccm_work.chv_monthly_tfc_support_fact` | saved ICCM dataset | TFC support/reconciliation surface; not CHV canonical truth. |
| 2026-06-29 | draft | virtual dataset | 145 | `iccm_chv_assignment_roster` | `iccm_work.chv_assignment_roster` | saved ICCM dataset | Roster, assignment, and app-readiness context dataset. |

## Status Values

| status | meaning |
| --- | --- |
| `draft` | Saved for construction and iteration. |
| `review` | Ready for review. |
| `approved` | Approved, but not necessarily published. |
| `published` | Intended for routine use. |
