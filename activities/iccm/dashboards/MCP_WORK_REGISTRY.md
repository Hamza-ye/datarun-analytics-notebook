# ICCM Superset MCP Work Registry

This registry records Superset assets created or updated for the current-path
ICCM dashboard work.

Preview-only charts are not listed here. Saved datasets, charts, dashboards,
and saved SQL queries must be listed. Each status is that of the entry's date.

| date | action | asset type | Superset ID | title/name | source | status | note |
| --- | --- | --- | --- | --- | --- | --- | --- |
| 2026-07-06 | created | virtual dataset | 169 | `iccm_service_metric_period` | `iccm_work.iccm_service_metric_period` | active | Current-path direct CHV service dataset; metadata applied with 111 column descriptions, readable column labels, 12 metrics, and 12 metric labels. |
| 2026-07-06 | created | virtual dataset | 170 | `iccm_tfc_monthly_support_metric_period` | `iccm_work.iccm_tfc_monthly_support_metric_period` | active | Current-path TFC monthly support dataset; metadata applied with 90 column descriptions, readable column labels, 14 metrics, and 14 metric labels. |
| 2026-07-06 | created | virtual dataset | 168 | `iccm_chv_tfc_monthly_service_comparison` | `iccm_work.iccm_chv_tfc_monthly_service_comparison` | active | Current-path CHV/TFC source comparison dataset; metadata applied with 218 column descriptions, readable column labels, 10 metrics, and 10 metric labels. |
| 2026-07-06 | created + extended | virtual dataset | 167 | `iccm_scope_quality_summary` | `iccm_work.iccm_scope_quality_summary` | active | Current-path scope-quality and reporting visibility dataset; metadata applied with 134 column descriptions, readable column labels, 22 metrics, and 22 metric labels, including app-activity visibility metrics from `public.user_last_seen`. |
| 2026-07-06 | created + polished | chart | 507 | `Current Scope CHVs` | dataset 167 | active | KPI for current-scope CHVs. Title polished by layout script. |
| 2026-07-06 | created + polished | chart | 508 | `Missing TFC Responsibility` | dataset 167 | active | KPI for missing TFC responsibility. Title polished by layout script. |
| 2026-07-06 | created + polished | chart | 509 | `No-source CHV Months` | dataset 167 | active | KPI with monthly trendline for no-source CHV/month rows. Title polished by layout script. |
| 2026-07-06 | created + polished | chart | 524 | `App Users Never Seen` | dataset 167 | active | KPI with trendline for current-scope CHVs whose assigned app users have never appeared in `public.user_last_seen`. Title polished by layout script. |
| 2026-07-06 | created + polished | chart | 510 | `Reporting Visibility Trend` | dataset 167 | active | Monthly line chart for no-source/direct-only/TFC-only/both-source rows. Title polished by layout script. |
| 2026-07-06 | created + polished | chart | 511 | `District/TFC Attention Ranking` | dataset 167 | active | Table-based district/TFC management follow-up queue sorted by no-source CHV/months. |
| 2026-07-06 | created + polished | chart | 512 | `CHV Follow-up Queue` | dataset 167 | active | Table-based CHV/month investigation queue with no-source, source-difference, and visible-case metrics. |
| 2026-07-06 | created + polished | chart | 515 | `Direct Cases And Positivity` | dataset 169 | active | Mixed time-series for direct cases and test positivity. Title polished by layout script. |
| 2026-07-06 | created + polished | chart | 513 | `Direct Awareness Reach` | dataset 169 | active | Mixed time-series for awareness sessions and beneficiaries. Title polished by layout script. |
| 2026-07-06 | created + polished | chart | 516 | `TFC Cases And Positivity` | dataset 170 | active | Mixed time-series for TFC cases and test positivity. Title polished by layout script. |
| 2026-07-06 | created + polished | chart | 514 | `TFC Supplies And Stockouts` | dataset 170 | active | Mixed time-series for TFC mRDT/ACT received and stockout reports. Title polished by layout script. |
| 2026-07-06 | created + polished | chart | 518 | `Source Presence` | dataset 168 | active | Stacked monthly bar chart for both/direct-only/TFC-only source presence. Title polished by layout script. |
| 2026-07-06 | created + polished | chart | 519 | `Reconciliation Difference Trend` | dataset 168 | active | Mixed time-series for comparable differences and difference rate. Title polished by layout script. |
| 2026-07-06 | created + polished | chart | 517 | `CHV-month Difference Queue` | dataset 168 | active | Table-based CHV/month direct-vs-TFC difference review queue sorted by absolute positive-case difference. |
| 2026-07-06 | created | chart | 520 | `Rows With Difference` | dataset 168 | active | Compact KPI for CHV/month rows with comparable direct-vs-TFC value differences. |
| 2026-07-06 | created | chart | 521 | `Direct Positive Cases` | dataset 169 | active | Compact KPI for direct CHV positive cases. |
| 2026-07-06 | created | chart | 522 | `Difference Rate` | dataset 168 | active | Compact KPI for share of comparison rows with comparable value differences. |
| 2026-07-06 | created | chart | 523 | `TFC Positive Cases` | dataset 170 | active | Compact KPI for TFC-reported confirmed positive cases. |
| 2026-07-06 | created + polished | dashboard | 187 | `ICCM Reporting Visibility` | charts 507-512, 524 | created unpublished | Current-path management visibility dashboard. Uses compact KPI strip with app-activity signal, district/TFC priority queue, reporting-flow trend, CHV follow-up queue, 7 native filters including App Activity, latest-completed-month default, and cross-filtering. |
| 2026-07-06 | created + polished | dashboard | 188 | `ICCM Service And TFC Reconciliation` | charts 513-523 | created unpublished | Current-path service/reconciliation dashboard. Uses compact KPI strip, source-reconciliation section, service-volume section, CHV/month difference queue, 6 native filters, latest-completed-month default, and cross-filtering. |
