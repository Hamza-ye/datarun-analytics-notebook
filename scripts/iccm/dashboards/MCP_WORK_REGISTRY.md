# ICCM CHV Superset MCP Work Registry

This file tracks saved Superset assets created or changed through MCP for ICCM
dashboard work. Preview-only charts do not need entries.

This registry is traceability only. It is not design authority and does not
override the numbered planning briefs in this folder. Draft or deprecated assets
may have been created during exploration; review them against the current briefs
before reuse.

## Registry

| date | status | asset type | Superset ID / UUID | title | source table / dataset | context | notes |
| --- | --- | --- | --- | --- | --- | --- | --- |
| 2026-06-29 | draft | virtual dataset | 142 | `iccm_chv_completeness` | `iccm_work.chv_completeness_fact` | saved ICCM dataset | Completeness dataset over the `iccm_work` surface; review metrics against the current dashboard brief before reuse. |
| 2026-06-29 | draft | virtual dataset | 143 | `iccm_chv_submitted_work_drilldown` | `iccm_work.chv_submitted_work_fact` | saved ICCM dataset | Source/event drilldown dataset for CHV-submitted work. |
| 2026-06-29 | draft | virtual dataset | 144 | `iccm_chv_monthly_tfc_support` | `iccm_work.chv_monthly_tfc_support_fact` | saved ICCM dataset | TFC support/reconciliation surface; not CHV canonical truth. |
| 2026-06-29 | draft | virtual dataset | 145 | `iccm_chv_assignment_roster` | `iccm_work.chv_assignment_roster` | saved ICCM dataset | Roster, assignment, and app-readiness context dataset. |
| 2026-06-29 | deprecated | virtual dataset | 146 | `iccm_chv_reporting_ops_current_mtd` | `iccm_work.chv_completeness_fact` | superseded exploration | Current-MTD rollup retained only for traceability; rebuild or review against the current planning brief before use. |

## Status Values

| status | meaning |
| --- | --- |
| `draft` | Saved for construction and iteration. |
| `review` | Ready for review. |
| `approved` | Approved, but not necessarily published. |
| `published` | Intended for routine use. |
| `deprecated` | Retained only for traceability or rollback. |
