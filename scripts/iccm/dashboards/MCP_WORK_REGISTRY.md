# ICCM Superset MCP Work Registry

This registry records Superset assets created or updated for the current-path
ICCM dashboard work.

Preview-only charts are not listed here. Saved datasets, charts, dashboards,
and saved SQL queries must be listed.

| date | action | asset type | Superset ID | title/name | source | status | note |
| --- | --- | --- | --- | --- | --- | --- | --- |
| 2026-07-06 | created | virtual dataset | 169 | `iccm_service_metric_period` | `iccm_work.iccm_service_metric_period` | active | Current-path direct CHV service dataset; metadata applied with 111 column descriptions, readable column labels, 12 metrics, and 12 metric labels. |
| 2026-07-06 | created | virtual dataset | 170 | `iccm_tfc_monthly_support_metric_period` | `iccm_work.iccm_tfc_monthly_support_metric_period` | active | Current-path TFC monthly support dataset; metadata applied with 90 column descriptions, readable column labels, 14 metrics, and 14 metric labels. |
| 2026-07-06 | created | virtual dataset | 168 | `iccm_chv_tfc_monthly_service_comparison` | `iccm_work.iccm_chv_tfc_monthly_service_comparison` | active | Current-path CHV/TFC source comparison dataset; metadata applied with 218 column descriptions, readable column labels, 10 metrics, and 10 metric labels. |
| 2026-07-06 | created | virtual dataset | 167 | `iccm_scope_quality_summary` | `iccm_work.iccm_scope_quality_summary` | active | Current-path scope-quality and reporting visibility dataset; metadata applied with 122 column descriptions, readable column labels, 16 metrics, and 16 metric labels. |
| 2026-07-06 | created | chart | 507 | `ICCM Visibility - Current Scope CHVs` | dataset 167 | active | KPI for current-scope CHVs. |
| 2026-07-06 | created | chart | 508 | `ICCM Visibility - CHVs Missing TFC Responsibility` | dataset 167 | active | KPI for missing TFC responsibility. |
| 2026-07-06 | created | chart | 509 | `ICCM Visibility - CHV Months With No Source` | dataset 167 | active | KPI with monthly trendline for no-source CHV/month rows. |
| 2026-07-06 | created | chart | 510 | `ICCM Visibility - Reporting Visibility Trend` | dataset 167 | active | Monthly line chart for no-source/direct-only/TFC-only/both-source rows. |
| 2026-07-06 | created | chart | 511 | `ICCM Visibility - District TFC Attention Ranking` | dataset 167 | active | AG Grid district/TFC management follow-up table. |
| 2026-07-06 | created | chart | 512 | `ICCM Visibility - CHV Follow-up Detail` | dataset 167 | active | AG Grid CHV/month investigation table. |
| 2026-07-06 | created | chart | 515 | `ICCM Service - Direct Cases And Positivity Trend` | dataset 169 | active | Mixed time-series for direct cases and test positivity. |
| 2026-07-06 | created | chart | 513 | `ICCM Service - Direct Awareness Reach` | dataset 169 | active | Mixed time-series for awareness sessions and beneficiaries. |
| 2026-07-06 | created | chart | 516 | `ICCM TFC - Monthly Cases And Positivity Trend` | dataset 170 | active | Mixed time-series for TFC cases and test positivity. |
| 2026-07-06 | created | chart | 514 | `ICCM TFC - Support Supplies And Stockouts` | dataset 170 | active | Mixed time-series for TFC mRDT/ACT received and stockout reports. |
| 2026-07-06 | created | chart | 518 | `ICCM Compare - Source Presence Trend` | dataset 168 | active | Stacked monthly bar chart for both/direct-only/TFC-only source presence. |
| 2026-07-06 | created | chart | 519 | `ICCM Compare - Reconciliation Difference Trend` | dataset 168 | active | Mixed time-series for comparable differences and difference rate. |
| 2026-07-06 | created | chart | 517 | `ICCM Compare - Largest CHV Month Differences` | dataset 168 | active | AG Grid CHV/month direct-vs-TFC difference review table. |
| 2026-07-06 | created | dashboard | 187 | `ICCM Reporting Visibility` | charts 507-512 | active-unpublished | New current-path management visibility dashboard. Native filters and polished layout still need UI finish. |
| 2026-07-06 | created | dashboard | 188 | `ICCM Service And TFC Reconciliation` | charts 513-519 | active-unpublished | New current-path service and reconciliation dashboard. Native filters and polished layout still need UI finish. |
