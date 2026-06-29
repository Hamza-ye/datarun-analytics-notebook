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
| 2026-06-30 | draft | chart | 440 | `ICCM CHV Reporting Ops - Expected Submissions` | `iccm_chv_reporting_ops_current_mtd` | `02_reporting_completeness_chv_followup.md` | Big Number KPI for expected case-register submissions in the current MTD reporting surface. |
| 2026-06-30 | draft | chart | 441 | `ICCM CHV Reporting Ops - Actual Submissions` | `iccm_chv_reporting_ops_current_mtd` | `02_reporting_completeness_chv_followup.md` | Big Number KPI for actual submissions matched to expected daily periods. |
| 2026-06-30 | draft | chart | 442 | `ICCM CHV Reporting Ops - Completeness Rate` | `iccm_chv_reporting_ops_current_mtd` | `02_reporting_completeness_chv_followup.md` | Big Number KPI for actual over expected submissions. |
| 2026-06-30 | draft | chart | 443 | `ICCM CHV Reporting Ops - Missing Expected Rows` | `iccm_chv_reporting_ops_current_mtd` | `02_reporting_completeness_chv_followup.md` | Big Number KPI for expected rows without a matched submission. |
| 2026-06-30 | draft | chart | 444 | `ICCM CHV Reporting Ops - Multiple Submission Rows` | `iccm_chv_reporting_ops_current_mtd` | `02_reporting_completeness_chv_followup.md` | Big Number KPI for expected rows with more than one submission. |
| 2026-06-30 | draft | chart | 445 | `ICCM CHV Reporting Ops - Late Or Date Quality Rows` | `iccm_chv_reporting_ops_current_mtd` | `02_reporting_completeness_chv_followup.md` | Big Number KPI for rows with late submission or business-date quality issue. |
| 2026-06-30 | draft | chart | 446 | `ICCM CHV Reporting Ops - District Missing Rows` | `iccm_chv_reporting_ops_current_mtd` | `02_reporting_completeness_chv_followup.md` | Horizontal district bar draft for missing expected rows. |
| 2026-06-30 | draft | chart | 447 | `ICCM CHV Reporting Ops - District Detail Table` | `iccm_chv_reporting_ops_current_mtd` | `02_reporting_completeness_chv_followup.md` | District-level draft table with expected, actual, completeness, missing, multiple, and late/date issue fields. |
| 2026-06-30 | draft | dashboard | 180 / `72d14727-7e09-406f-8b95-cec6d2abe728` | `ICCM CHV Reporting Operations - Draft` | charts 440-447 | `02_reporting_completeness_chv_followup.md` | Unpublished first draft dashboard layout for current-MTD case-register reporting operations. |

## Status Values

| status | meaning |
| --- | --- |
| `draft` | Saved for construction and iteration. |
| `review` | Ready for review. |
| `approved` | Approved, but not necessarily published. |
| `published` | Intended for routine use. |
| `deprecated` | Retained only for traceability or rollback. |
