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
| 2026-06-30 | deprecated | chart | 440 | `ICCM CHV Reporting Ops - Expected Submissions` | `iccm_chv_reporting_ops_current_mtd` | superseded exploration | Retained only for traceability; review or rebuild before use. |
| 2026-06-30 | deprecated | chart | 441 | `ICCM CHV Reporting Ops - Actual Submissions` | `iccm_chv_reporting_ops_current_mtd` | superseded exploration | Retained only for traceability; review or rebuild before use. |
| 2026-06-30 | deprecated | chart | 442 | `ICCM CHV Reporting Ops - Completeness Rate` | `iccm_chv_reporting_ops_current_mtd` | superseded exploration | Retained only for traceability; review or rebuild before use. |
| 2026-06-30 | deprecated | chart | 443 | `ICCM CHV Reporting Ops - Missing Expected Rows` | `iccm_chv_reporting_ops_current_mtd` | superseded exploration | Retained only for traceability; review or rebuild before use. |
| 2026-06-30 | deprecated | chart | 444 | `ICCM CHV Reporting Ops - Multiple Submission Rows` | `iccm_chv_reporting_ops_current_mtd` | superseded exploration | Retained only for traceability; review or rebuild before use. |
| 2026-06-30 | deprecated | chart | 445 | `ICCM CHV Reporting Ops - Late Or Date Quality Rows` | `iccm_chv_reporting_ops_current_mtd` | superseded exploration | Retained only for traceability; review or rebuild before use. |
| 2026-06-30 | deprecated | chart | 446 | `ICCM CHV Reporting Ops - District Missing Rows` | `iccm_chv_reporting_ops_current_mtd` | superseded exploration | Retained only for traceability; review or rebuild before use. |
| 2026-06-30 | deprecated | chart | 447 | `ICCM CHV Reporting Ops - District Detail Table` | `iccm_chv_reporting_ops_current_mtd` | superseded exploration | Retained only for traceability; review or rebuild before use. |
| 2026-06-30 | deprecated | dashboard | 180 / `72d14727-7e09-406f-8b95-cec6d2abe728` | `ICCM CHV Reporting Operations - Draft` | charts 440-447 | superseded exploration | Unpublished draft dashboard retained only for traceability; not a target design. |

## Status Values

| status | meaning |
| --- | --- |
| `draft` | Saved for construction and iteration. |
| `review` | Ready for review. |
| `approved` | Approved, but not necessarily published. |
| `published` | Intended for routine use. |
| `deprecated` | Retained only for traceability or rollback. |
