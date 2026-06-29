# ICCM CHV Superset MCP Work Registry

This file tracks saved Superset assets created or changed through MCP for ICCM
dashboard work. Preview-only charts do not need entries.

## Registry

| date | status | asset type | Superset ID / UUID | title | source table / dataset | source proposal | notes |
| --- | --- | --- | --- | --- | --- | --- | --- |
| 2026-06-29 | draft | virtual dataset | 142 | `iccm_chv_completeness` | `iccm_work.chv_completeness_fact` | `00_chv_reporting_operations_contract.md` / first operational slice | Minimal canonical completeness dataset for CHV expected/submitted/missing reporting. |
| 2026-06-29 | draft | virtual dataset | 143 | `iccm_chv_submitted_work_drilldown` | `iccm_work.chv_submitted_work_fact` | `00_chv_reporting_operations_contract.md` / first operational slice | Source/event drilldown dataset for CHV-submitted work. |
| 2026-06-29 | draft | virtual dataset | 144 | `iccm_chv_monthly_tfc_support` | `iccm_work.chv_monthly_tfc_support_fact` | `00_chv_reporting_operations_contract.md` / first operational slice | Support/reconciliation lane only; not CHV canonical truth. |
| 2026-06-29 | draft | virtual dataset | 145 | `iccm_chv_assignment_roster` | `iccm_work.chv_assignment_roster` | `00_chv_reporting_operations_contract.md` / first operational slice | Roster, assignment, and app-readiness context dataset. |
| 2026-06-29 | draft | virtual dataset | 146 | `iccm_chv_reporting_ops_current_mtd` | `iccm_work.chv_completeness_fact` | `00_chv_reporting_operations_contract.md` / first operational slice | Superset-only current-MTD case-register rollup by reporting grain; anchored on `expected_period_start_date`, with precomputed completeness and exception rates. |

## Status Values

| status | meaning |
| --- | --- |
| `draft` | Saved for construction and iteration. |
| `review` | Ready for review. |
| `approved` | Approved, but not necessarily published. |
| `published` | Intended for routine use. |
| `deprecated` | Retained only for traceability or rollback. |
