# ICCM Dashboard Terminology Guide

Date: 2026-07-06
Status: user-facing guide for the current-path ICCM Superset dashboards.

This guide explains the labels used in:

- `ICCM Reporting Visibility`
- `ICCM Service And TFC Reconciliation`

The dashboards use accepted current-path ICCM datasets only. The database
surface boundary is documented in
[../ICCM_DASHBOARD_DATABASE_SURFACE_CONTRACT.md](../ICCM_DASHBOARD_DATABASE_SURFACE_CONTRACT.md).

## General Terms

| term | meaning |
| --- | --- |
| CHV | Community health volunteer or CHV team represented in the ICCM source data. |
| TFC | TFC team or supervisor context linked to CHV reporting and support. |
| Period | Reporting month used by the dashboard row or chart point. |
| Governorate | Governorate context carried from the accepted ICCM reference/context surface. |
| District | District context carried from the accepted ICCM reference/context surface. |
| In Scope | CHV belongs to the current ICCM visibility universe. |
| Warning | Data is usable for visibility/monitoring, but carries a known quality warning that should remain visible. |
| Unresolved | Source/context issue that could not be resolved by the accepted reference/context surfaces. |

## Reporting Visibility

| label | meaning |
| --- | --- |
| Current Scope CHVs | Number of CHVs in the current ICCM visibility scope. |
| Visible CHVs | CHVs represented in the visibility dataset after scope/source seeding. |
| Visibility CHV Months | CHV/month rows in the visibility dataset. |
| No Source Months | CHV/month rows where neither direct CHV source nor TFC monthly source was observed. |
| No Source Rate | Share of visibility rows with no source observed. |
| Missing TFC CHVs | Current-scope CHVs without checked TFC responsibility. |
| Missing TFC Rate | Share of current-scope CHVs missing checked TFC responsibility. |
| App Activity Status | Current assigned-user app interaction category for the CHV team. |
| App Activity Attention | Current-scope CHVs whose app activity status needs management follow-up. |
| App Users Never Seen | Current-scope CHVs with assigned app users that have never appeared in `user_last_seen`. |
| App User Inactive 30d | Current-scope CHVs whose latest assigned-user interaction is older than 30 days. |
| App User Seen 30d | Current-scope CHVs with assigned users seen in the app in the last 30 days. |
| No App User Assigned | Current-scope CHVs with no app user assigned to the CHV team. |
| Assigned App Users | Number of app users assigned to the CHV team. |
| Seen App Users | Number of assigned app users that appear in `user_last_seen`. |
| Never-seen App Users | Number of assigned app users that have never appeared in `user_last_seen`. |
| Latest App Seen | Most recent app interaction timestamp from assigned CHV users. |
| Days Since App Seen | Days since the most recent assigned-user app interaction. |
| Direct Source Months | CHV/month rows where direct CHV source is present. |
| TFC Source Months | CHV/month rows where TFC monthly source is present. |
| Both Source Months | CHV/month rows where both direct CHV and TFC monthly sources are present. |
| Direct Only Months | CHV/month rows where direct CHV source is present and TFC monthly source is absent. |
| TFC Only Months | CHV/month rows where TFC monthly source is present and direct CHV source is absent. |
| Scope Status | Visibility/scope status assigned by the accepted scope-quality surface. |
| Reporting Status | Reporting visibility category for the selected CHV/month. |
| Attention | Management follow-up category, such as missing source or missing TFC responsibility. |
| Latest Source Month | Most recent month where any accepted source was observed for the CHV. |
| Latest Direct Month | Most recent month where direct CHV source was observed. |
| Latest TFC Month | Most recent month where TFC monthly source was observed. |

## Direct CHV Service

| label | meaning |
| --- | --- |
| Direct CHVs | CHVs with direct service rows in the selected data. |
| Direct Work Items | Direct CHV submitted service work items. |
| Awareness Sessions | Direct CHV awareness sessions. |
| Awareness Reach | People reached through direct CHV awareness sessions. |
| Direct Cases | Direct CHV case-register rows. |
| Direct Tested | Direct CHV case rows with a test performed. |
| Direct Positive | Direct CHV positive malaria cases. |
| Direct Positivity | Direct positive cases divided by direct tested cases. |
| Direct Treated | Direct CHV cases recorded as managed by treatment. |
| Direct Referred | Direct CHV cases referred. |
| Direct Warnings | Direct service items with warning status. |
| Direct Warning Rate | Warning direct-service items divided by direct work items. |

## TFC Monthly Support

| label | meaning |
| --- | --- |
| TFC Reporting CHVs | Target CHVs appearing in TFC monthly support reports. |
| TFC Report Rows | TFC monthly report source rows. |
| TFC Probable | Cases reported by TFC monthly reports as probable. |
| TFC Tested | Cases reported by TFC monthly reports as tested by mRDT. |
| TFC Positive | TFC-reported PF/PV/mixed positive cases. |
| TFC Positivity | TFC positive cases divided by TFC tested cases. |
| TFC Treated | TFC-reported treated cases. |
| TFC Referred | TFC-reported referred cases. |
| TFC Education Sessions | TFC-reported education sessions across LSM, ITN usage, and malaria transmission topics. |
| mRDT Received | TFC-reported mRDT quantities received by CHVs. |
| ACT Received | TFC-reported ACT quantities received by CHVs. |
| mRDT Stockouts | TFC reports where mRDT stockout was reported. |
| ACT Stockouts | TFC reports where ACT stockout was reported. |
| TFC Warning Rate | Warning TFC monthly rows divided by TFC report rows. |

## CHV/TFC Comparison

| label | meaning |
| --- | --- |
| Source Presence | Whether direct CHV source, TFC monthly source, or both are present for the CHV/month. |
| Compared CHV Months | CHV/month rows where at least one source exists. |
| Compared CHVs | CHVs appearing in direct or TFC monthly source streams. |
| Both Sources | CHV/month rows with both direct and TFC source present. |
| Direct Only | CHV/month rows with direct CHV source only. |
| TFC Only | CHV/month rows with TFC monthly source only. |
| Rows With Difference | CHV/month rows where comparable direct and TFC values differ. |
| Difference Rate | Rows with comparable differences divided by all comparison rows. |
| Case Delta | Difference between direct case rows and TFC probable cases. |
| Positive Delta | Difference between direct positive cases and TFC positive cases. |
| Treated Delta | Difference between direct treated cases and TFC treated cases. |
| Absolute Case Delta | Total absolute case difference across selected rows. |
| Absolute Positive Delta | Total absolute positive-case difference across selected rows. |
| Absolute Treated Delta | Total absolute treated-case difference across selected rows. |

## Use Notes

- Direct CHV and TFC monthly values are separate source views. The comparison
  dashboard shows alignment or divergence; it does not declare one source as
  the final truth.
- `ICCM Reporting Visibility` is for management follow-up on reporting
  visibility, no-source rows, missing TFC responsibility, and app-adoption
  follow-up.
- `ICCM Service And TFC Reconciliation` is for service monitoring and
  source-comparison review.
- App activity is interaction/adoption context. It is not direct clinical
  service reporting truth.
- These dashboards do not settle final completeness/readiness, stock
  ledger/custody, or denominator/population questions.
