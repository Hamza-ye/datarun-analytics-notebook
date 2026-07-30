# ICCM BI Dashboard Implementation Brief

Date: 2026-07-06
Status: implementation brief for current-path Superset datasets and first
dashboard build.

This is not a database-source contract. The database/source boundary is
[../ICCM_DASHBOARD_DATABASE_SURFACE_CONTRACT.md](../ICCM_DASHBOARD_DATABASE_SURFACE_CONTRACT.md).
This brief defines how accepted ICCM surfaces should be exposed to Superset and
how the first dashboard(s) should use them.

## Goal

Create a minimal, durable, attention-catching ICCM analytics surface for
management and monitoring using only accepted current-path surfaces:

- `iccm_work.iccm_service_metric_period`
- `iccm_work.iccm_tfc_monthly_support_metric_period`
- `iccm_work.iccm_chv_tfc_monthly_service_comparison`
- `iccm_work.iccm_scope_quality_summary`

Legacy `iccm_work.chv_*`, `pivot`, and old Superset datasets/dashboards are not
inputs.

## Dashboard Split

Use two dashboards if the first dashboard becomes overloaded:

1. **ICCM Reporting Visibility**
   - Primary audience: management, coordinators, TFC follow-up.
   - Main question: where are CHVs not visible in the current reporting stream,
     and where is TFC responsibility missing?
   - Primary dataset: `iccm_scope_quality_summary`.

2. **ICCM Service And TFC Reconciliation**
   - Primary audience: program monitoring, data review, QA.
   - Main question: what service volume is visible, what did TFCs report, and
     where do the two reporting streams diverge?
   - Primary datasets: `iccm_service_metric_period`,
     `iccm_tfc_monthly_support_metric_period`, and
     `iccm_chv_tfc_monthly_service_comparison`.

If Superset dashboard layout constraints make a single dashboard hard to scan,
use both dashboards. Do not create additional dashboards for this slice.

## Superset Datasets

Create four virtual datasets with the same names as the accepted source
surfaces. Each dataset should use `period_start_date` as the main datetime
column.

| Superset dataset | ID | source SQL | role | excluded use |
| --- | --- | --- | --- | --- |
| `iccm_service_metric_period` | 169 | `SELECT * FROM iccm_work.iccm_service_metric_period` | Direct CHV awareness and case-register service metrics. | TFC monthly values, stock ledger/custody, completeness/readiness, denominators. |
| `iccm_tfc_monthly_support_metric_period` | 170 | `SELECT * FROM iccm_work.iccm_tfc_monthly_support_metric_period` | TFC-reported monthly support/reconciliation values. | Direct CHV service truth, final completeness/readiness, stock ledger/custody. |
| `iccm_chv_tfc_monthly_service_comparison` | 168 | `SELECT * FROM iccm_work.iccm_chv_tfc_monthly_service_comparison` | CHV/month side-by-side source comparison and deltas. | Single source of truth, generated target-list completeness, stock ledger/custody. |
| `iccm_scope_quality_summary` | 167 | `SELECT * FROM iccm_work.iccm_scope_quality_summary` | CHV/month reporting visibility, no-source rows, missing TFC responsibility, and current app activity. | Final completeness/readiness, official reporting calendar, or service reporting truth from app activity. |

Dataset metadata is applied through
[`apply_iccm_superset_dataset_metadata.py`](apply_iccm_superset_dataset_metadata.py).
The 2026-07-06 metadata pass added descriptions to every exposed column and
created readable column labels, reusable metrics, and readable metric labels on
all four datasets.

SQL column names remain stable technical names. Superset `verbose_name` is the
user-facing label layer. Dashboard tables and charts should show labels such as
`District`, `TFC`, `CHV Code`, `No Source Months`, `Direct Positivity`, and
`Difference Rate`, not raw snake_case names.

## Dataset Metrics

### Direct CHV Service

Dataset: `iccm_service_metric_period`

| metric | expression | user meaning |
| --- | --- | --- |
| `direct_chvs` | `COUNT(DISTINCT COALESCE(observed_chv_team_uid, observed_chv_code_norm, observed_chv_team_code))` | CHVs with direct service rows in the selected data. |
| `direct_source_work_items` | `SUM(source_work_item_count)` | Direct CHV submitted service work items. |
| `direct_awareness_sessions` | `SUM(awareness_session_count)` | Direct CHV awareness sessions. |
| `direct_awareness_beneficiaries` | `SUM(awareness_beneficiaries_total)` | People reached through direct CHV awareness sessions. |
| `direct_case_rows` | `SUM(case_row_count)` | Direct CHV case-register rows. |
| `direct_tested_cases` | `SUM(case_tested_count)` | Direct CHV case rows with test performed. |
| `direct_positive_cases` | `SUM(case_positive_count)` | Direct CHV positive malaria cases. |
| `direct_test_positivity` | `SUM(case_positive_count)::numeric / NULLIF(SUM(case_tested_count), 0)` | Share of tested direct CHV cases that were positive. |
| `direct_treated_cases` | `SUM(case_managed_treatment_count)` | Direct CHV cases recorded as managed by treatment. |
| `direct_referred_cases` | `SUM(case_referral_count)` | Direct CHV cases referred. |
| `direct_warning_items` | `SUM(warning_work_item_count)` | Direct service items with warning status. |
| `direct_warning_item_rate` | `SUM(warning_work_item_count)::numeric / NULLIF(SUM(source_work_item_count), 0)` | Share of direct service work items carrying warning status. |

### TFC Monthly Support

Dataset: `iccm_tfc_monthly_support_metric_period`

| metric | expression | user meaning |
| --- | --- | --- |
| `tfc_reporting_chvs` | `COUNT(DISTINCT COALESCE(target_chv_team_uid, target_chv_code_norm, target_chv_org_unit_uid))` | Target CHVs appearing in TFC monthly support reports. |
| `tfc_report_rows` | `SUM(source_work_item_count)` | TFC monthly report source rows. |
| `tfc_probable_cases` | `SUM(tfc_reported_probable_cases)` | Cases reported by TFC monthly reports as probable. |
| `tfc_tested_cases` | `SUM(tfc_reported_mrdt_tested_cases)` | Cases reported by TFC monthly reports as tested by mRDT. |
| `tfc_confirmed_positive_cases` | `SUM(tfc_reported_confirmed_positive_cases)` | TFC-reported PF/PV/mixed positives. |
| `tfc_test_positivity` | `SUM(tfc_reported_confirmed_positive_cases)::numeric / NULLIF(SUM(tfc_reported_mrdt_tested_cases), 0)` | Share of TFC-reported tested cases that were positive. |
| `tfc_treated_cases` | `SUM(tfc_reported_treated_cases)` | TFC-reported treated cases. |
| `tfc_referred_cases` | `SUM(tfc_reported_referred_cases)` | TFC-reported referred cases. |
| `tfc_education_sessions` | sum of the three TFC education-session fields | TFC-reported education sessions across LSM, ITN usage, and malaria transmission. |
| `tfc_mrdt_received` | `SUM(tfc_reported_mrdt_received)` | TFC-reported mRDT quantities received by CHVs. |
| `tfc_act_received` | `SUM(tfc_reported_act_received)` | TFC-reported ACT quantities received by CHVs. |
| `tfc_mrdt_stockout_reports` | `SUM(tfc_reported_mrdt_stockout_reports)` | TFC reports where mRDT stockout was reported. |
| `tfc_act_stockout_reports` | `SUM(tfc_reported_act_stockout_reports)` | TFC reports where ACT stockout was reported. |
| `tfc_warning_item_rate` | `SUM(warning_work_item_count)::numeric / NULLIF(SUM(source_work_item_count), 0)` | Share of TFC monthly support rows carrying warning status. |

### CHV/TFC Comparison

Dataset: `iccm_chv_tfc_monthly_service_comparison`

| metric | expression | user meaning |
| --- | --- | --- |
| `comparison_chv_months` | `COUNT(*)` | CHV/month rows where at least one source exists. |
| `comparison_chvs` | `COUNT(DISTINCT comparison_chv_join_key)` | CHVs appearing in direct or TFC monthly source streams. |
| `both_source_rows` | count rows where `source_presence_status = 'both_sources'` | CHV/month rows with both direct and TFC source present. |
| `direct_only_rows` | count rows where `source_presence_status = 'direct_chv_only'` | CHV/month rows with direct CHV source only. |
| `tfc_only_rows` | count rows where `source_presence_status = 'tfc_monthly_only'` | CHV/month rows with TFC monthly source only. |
| `rows_with_value_difference` | count rows where `has_comparable_metric_difference` | CHV/month rows where comparable values differ. |
| `value_difference_rate` | count rows with value difference divided by all comparison rows | Share of comparison rows where comparable values differ. |
| `abs_case_row_delta` | `SUM(ABS(delta_case_rows_vs_tfc_probable_cases))` | Absolute gap between direct case rows and TFC probable cases. |
| `abs_positive_delta` | `SUM(ABS(delta_confirmed_positive_cases))` | Absolute gap between direct positives and TFC confirmed positives. |
| `abs_treated_delta` | `SUM(ABS(delta_treated_cases))` | Absolute gap between direct managed-treatment cases and TFC treated cases. |

### Scope Quality / Reporting Visibility

Dataset: `iccm_scope_quality_summary`

| metric | expression | user meaning |
| --- | --- | --- |
| `visibility_chvs` | `COUNT(DISTINCT visibility_chv_join_key)` | CHVs in the current visibility universe. |
| `visibility_chv_months` | `COUNT(*)` | CHV/month visibility rows. |
| `current_scope_chvs` | count distinct CHVs where `in_current_chv_scope` | CHVs in current CHV scope. |
| `missing_tfc_responsibility_chvs` | count distinct CHVs where `missing_tfc_responsibility` | Current-scope CHVs with no checked TFC responsibility. |
| `missing_tfc_responsibility_rate` | missing-responsibility CHVs divided by current-scope CHVs | Share of current-scope CHVs with no checked TFC responsibility. |
| `app_activity_attention_chvs` | count distinct current-scope CHVs where `app_activity_attention_needed` | CHVs whose current app activity needs management follow-up. |
| `app_activity_attention_rate` | app-activity attention CHVs divided by current-scope CHVs | Share of current-scope CHVs whose current app activity needs management follow-up. |
| `app_user_never_seen_chvs` | count distinct current-scope CHVs where `app_user_never_seen` | CHVs with assigned app users that have never appeared in `user_last_seen`. |
| `app_user_inactive_30d_chvs` | count distinct current-scope CHVs where `app_user_inactive_30d` | CHVs whose latest assigned-user app interaction is older than 30 days. |
| `app_user_seen_recently_30d_chvs` | count distinct current-scope CHVs where `app_user_seen_recently_30d` | CHVs with assigned users seen in the app in the last 30 days. |
| `no_app_user_assigned_chvs` | count distinct current-scope CHVs where `no_app_user_assigned` | CHVs with no app user assigned to the CHV team. |
| `no_source_chv_months` | count rows where `no_source_observed_for_month` | CHV/month rows with no direct or TFC source observed. |
| `no_source_chv_month_rate` | no-source rows divided by all visibility rows | Share of CHV/month visibility rows with no source observed. |
| `direct_source_chv_months` | count rows where `direct_source_present` | CHV/month rows with direct CHV source observed. |
| `tfc_source_chv_months` | count rows where `tfc_source_present` | CHV/month rows with TFC monthly source observed. |
| `both_source_chv_months` | count rows where both source flags are true | CHV/month rows where both sources are present. |
| `direct_only_chv_months` | count rows where direct source is present and TFC source is absent | CHV/month rows with direct CHV source only. |
| `tfc_only_chv_months` | count rows where TFC source is present and direct source is absent | CHV/month rows with TFC monthly source only. |
| `source_difference_chv_months` | count rows where `has_comparable_metric_difference` | CHV/month rows with direct-vs-TFC comparable value differences. |
| `source_difference_chv_month_rate` | source-difference rows divided by all visibility rows | Share of visibility rows with comparable value differences. |
| `direct_cases_visible` | `SUM(direct_case_row_count)` | Direct CHV case rows visible through this visibility surface. |
| `tfc_probable_cases_visible` | `SUM(tfc_reported_probable_cases)` | TFC probable cases visible through this visibility surface. |

## Dashboard 1: ICCM Reporting Visibility

Default filters:

- `period_start_date`: latest completed month by default. The current open
  month can be selected intentionally when management wants in-month review.
- `visibility_governorate_name`, `visibility_district_name`,
  `visibility_tfc_team_name`.
- `reporting_visibility_status`, `scope_visibility_status`,
  `management_attention_status`.
- `app_activity_visibility_status`.

Top section:

- KPI: current visibility CHVs.
- KPI: no-source CHV/month rows.
- KPI: missing TFC responsibility CHVs.
- KPI: app users never seen.

Primary attention section:

- ranked table by district/TFC with no-source rows, missing TFC responsibility,
  direct-source rows, and TFC-source rows.
- this table is the primary click/cross-filter surface.

Investigation section:

- trend by month for no-source, direct-only, TFC-only, and both-source rows.
- CHV table with CHV code/name, district, TFC, scope status, TFC responsibility
  status, latest source month, reporting visibility status, and management
  attention status.

Implemented chart lane:

| order | chart title | dataset | chart type | metrics / columns | purpose |
| --- | --- | --- | --- | --- | --- |
| 1 | Current Scope CHVs | `iccm_scope_quality_summary` | KPI / Big Number | `current_scope_chvs` | Immediate denominator for visibility follow-up. |
| 2 | No-source CHV Months | `iccm_scope_quality_summary` | KPI / Big Number | `no_source_chv_months` | Main management attention signal. |
| 3 | Missing TFC Responsibility | `iccm_scope_quality_summary` | KPI / Big Number | `missing_tfc_responsibility_chvs` | Shows where supervisor responsibility needs cleanup. |
| 4 | App Users Never Seen | `iccm_scope_quality_summary` | KPI / Big Number | `app_user_never_seen_chvs` | Immediate app-adoption attention signal. |
| 5 | District/TFC Attention Ranking | `iccm_scope_quality_summary` | native table | district, TFC, `current_scope_chvs`, `no_source_chv_months`, `missing_tfc_responsibility_chvs`, app-activity attention metrics, `source_difference_chv_months`, direct/TFC source rows | Primary click surface for management follow-up. |
| 6 | Reporting Visibility Trend | `iccm_scope_quality_summary` | time-series line | `no_source_chv_months`, `direct_only_chv_months`, `tfc_only_chv_months`, `both_source_chv_months` | Shows whether visibility is improving or degrading. |
| 7 | CHV Follow-up Queue | `iccm_scope_quality_summary` | native table | CHV, district, TFC, scope status, reporting status, app activity status, latest source months, latest app seen, attention status, no-source/source-difference/case metrics | Investigation queue after filtering. |

## Dashboard 2: ICCM Service And TFC Reconciliation

Default filters:

- `period_start_date`: latest completed month by default. The current open
  month can be selected intentionally when management wants in-month review.
- district, TFC, CHV code/name.
- source presence where applicable.

Top section:

- KPI: direct positive cases.
- KPI: TFC positive cases.
- KPI: rows with comparable direct-vs-TFC value differences.
- KPI: difference rate.

Source reconciliation section:

- monthly reconciliation difference trend.
- monthly source-presence distribution.

Service volume section:

- monthly direct case rows, tested cases, positive cases, and test positivity.
- monthly TFC probable, tested, confirmed positive, treated, and referred
  cases.
- monthly direct awareness sessions and beneficiaries.
- TFC mRDT/ACT received and stockout report counts.

Investigation section:

- ranked CHV/month table by absolute case/positive/treatment deltas.

Implemented chart lane:

| order | chart title | dataset | chart type | metrics / columns | purpose |
| --- | --- | --- | --- | --- | --- |
| 1 | Direct Positive Cases | `iccm_service_metric_period` | KPI / Big Number | `direct_positive_cases` | Immediate direct-service volume signal. |
| 2 | TFC Positive Cases | `iccm_tfc_monthly_support_metric_period` | KPI / Big Number | `tfc_confirmed_positive_cases` | Immediate TFC-reported volume signal. |
| 3 | Rows With Difference | `iccm_chv_tfc_monthly_service_comparison` | KPI / Big Number | `rows_with_value_difference` | Immediate reconciliation attention signal. |
| 4 | Difference Rate | `iccm_chv_tfc_monthly_service_comparison` | KPI / Big Number | `value_difference_rate` | Normalized reconciliation attention signal. |
| 5 | Reconciliation Difference Trend | `iccm_chv_tfc_monthly_service_comparison` | mixed time-series | `rows_with_value_difference`, `value_difference_rate`, `abs_case_row_delta`, `abs_positive_delta` | Finds divergence periods and scale. |
| 6 | Source Presence | `iccm_chv_tfc_monthly_service_comparison` | stacked time-series bar | `both_source_rows`, `direct_only_rows`, `tfc_only_rows` | Shows source split without choosing one as truth. |
| 7 | Direct Cases And Positivity | `iccm_service_metric_period` | mixed time-series | `direct_case_rows`, `direct_tested_cases`, `direct_positive_cases`, `direct_test_positivity` | Service-awareness of what CHVs directly recorded. |
| 8 | TFC Cases And Positivity | `iccm_tfc_monthly_support_metric_period` | mixed time-series | `tfc_probable_cases`, `tfc_tested_cases`, `tfc_confirmed_positive_cases`, `tfc_test_positivity` | Parallel TFC-reported service picture. |
| 9 | Direct Awareness Reach | `iccm_service_metric_period` | mixed time-series | `direct_awareness_sessions`, `direct_awareness_beneficiaries` | Shows community awareness activity and reach. |
| 10 | TFC Supplies And Stockouts | `iccm_tfc_monthly_support_metric_period` | mixed time-series | `tfc_mrdt_received`, `tfc_act_received`, `tfc_mrdt_stockout_reports`, `tfc_act_stockout_reports` | Shows support and stockout signals from TFC reports. |
| 11 | CHV-month Difference Queue | `iccm_chv_tfc_monthly_service_comparison` | native table | CHV, district, TFC, source presence, direct values, TFC values, delta values | Review queue for QA and program follow-up. |

## Created Superset Assets

Created on 2026-07-06:

- Dashboard `187`: `ICCM Reporting Visibility`, unpublished.
  - Charts: `507`, `508`, `509`, `510`, `511`, `512`, `524`.
- Dashboard `188`: `ICCM Service And TFC Reconciliation`, unpublished.
  - Charts: `513`, `514`, `515`, `516`, `517`, `518`, `519`, `520`,
    `521`, `522`, `523`.

All charts use the accepted current-path datasets listed above. No old ICCM
dashboard, old `iccm_work.chv_*` dataset, or `pivot` dataset is an input.

Dashboard layout, chart membership, native filters, cross-filter metadata, and
table chart display parameters are managed by
[`apply_iccm_superset_dashboard_layout.py`](apply_iccm_superset_dashboard_layout.py).
The script also clears stale chart query contexts and uses Superset's native
`table` visualization for queue tables.

Implemented dashboard-native filters:

- `period_start_date`
- governorate
- district
- TFC
- CHV code/name
- reporting visibility status
- scope visibility status
- management attention status
- app activity status
- source presence status

Default period behavior:

- both dashboards default to the latest completed month from
  `iccm_scope_quality_summary`.
- on 2026-07-06 the latest completed month was `2026-06-01`; `2026-07-01` was
  available but open and therefore not the default.

Recommended UI finish:

- Review the unpublished dashboards visually before publishing.
- Apply conditional formatting in tables for no-source rows, missing TFC
  responsibility, and nonzero direct-vs-TFC deltas if the native table editor
  supports the desired rules cleanly.
- Publish only after filters, table rendering, and chart sizing are reviewed in
  the Superset UI.

## Superset Capability Notes

Can be created through MCP or Superset app-context scripts:

- virtual datasets.
- reusable dataset metrics.
- column descriptions.
- chart previews and saved charts.
- dashboards from saved chart IDs.

Likely manual or UI-finished work:

- conditional formatting rules in tables.
- drill-to-detail behavior beyond regular filter interactions.
- chart types not exposed by the MCP schema or not accepted by `generate_chart`.

When MCP cannot produce a chart exactly, create the dataset and metric surface,
document the intended chart, and finish it manually in Superset.

## Table Visualization Standing

The current accepted ICCM dashboards use Superset's native `table`
visualization for the district/TFC, CHV follow-up, and CHV-month difference
queues.

The deployed Superset 6.1 static bundle contains the `ag-grid-table` plugin
package and registration code, but browser testing showed a runtime error when
saved charts used `ag-grid-table`:

```text
Error: Item with key "ag-grid-table" is not registered.
```

Because of that observed runtime behavior, `ag-grid-table` is evidence only for
this slice, not an accepted dashboard dependency. It can be reconsidered after
the current native-table dashboards are stable by creating a small disposable
test chart and validating that the plugin renders in the deployed frontend.

## Accepted Extension: User Activity Visibility

`public.user_last_seen` is now exposed through `iccm_scope_quality_summary` as
current app interaction/adoption context for CHVs who have assigned app users
but may not have interacted with the system.

Evidence:

- table shape: `user_id`, `last_seen`, and Airbyte metadata columns.
- row profile: 1,864 users, all with non-null `last_seen`.
- join path: `junction_relations.junction_team_user.user_id -> public.team.id ->
  public.team.uid`, with `public.user_last_seen.user_id` used as the
  interaction evidence.
- `iccm_scope_quality_summary.visibility_chv_team_uid` matched
  `public.team.uid` for all 2,048 profiled current-scope CHV teams.
- current-scope result:
  - 1,718 CHVs had assigned users that had never appeared in
    `public.user_last_seen`.
  - 255 CHVs had users seen before the last 30 days.
  - 74 CHVs had users seen in the last 30 days.
  - 1 CHV had no assigned user.

Standing:

- This is an accepted management/adoption signal inside the reporting
  visibility surface.
- It is not direct service reporting truth and must not be used to infer
  clinical service volume.
- Assigned app-user counts are setup context only, not proof that a CHV is
  operationally active or reporting.
- Dataset `167` now exposes app-activity columns, six app-activity metrics, and
  readable labels/descriptions.
- Dashboard `187` includes chart `524` (`App Users Never Seen`) and an
  `App Activity` native filter.

## Glossary

User-facing English and Arabic glossary files are maintained in this directory:

- [ICCM_DASHBOARD_GLOSSARY_EN.md](ICCM_DASHBOARD_GLOSSARY_EN.md)
- [ICCM_DASHBOARD_GLOSSARY_AR.md](ICCM_DASHBOARD_GLOSSARY_AR.md)
