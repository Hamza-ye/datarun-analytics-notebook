# Surveillance Superset Asset Registry

This file tracks saved Superset assets created or changed for the surveillance
surface. Preview-only charts do not need registry entries.

Do not use this registry as metric authority. The owning contracts and
implementation briefs define the semantics; this file records where saved
Superset assets live.

## Assets

| date | status | asset type | Superset ID | title | source | context | notes |
| --- | --- | --- | --- | --- | --- | --- | --- |
| 2026-07-05 | active | virtual dataset | `160` | `surveillance_malaria_hf_period_fact` | `SELECT * FROM surveillance.malaria_hf_period_fact` | urgent routine malaria BI boundary | Main time column `period_start_date`; 133 columns; 12 reusable metrics; 38 key column descriptions. HF drilldown and QA only, not annual rate authority. |
| 2026-07-05 | active | virtual dataset | `162` | `surveillance_malaria_hf_year_fact` | `SELECT * FROM surveillance.malaria_hf_year_fact` | urgent routine malaria BI boundary | Main time column `first_period_start_date`; 87 columns; 17 reusable metrics; 53 key column descriptions. HF annual allocated-population metric surface. |
| 2026-07-05 | active | virtual dataset | `163` | `surveillance_malaria_hf_period_alert_signal` | `SELECT * FROM surveillance.malaria_hf_period_alert_signal` | urgent routine malaria BI boundary | Promoted from user test dataset `srvllnc.hf_period_alert_signal`; main time column `period_start_date`; 40 columns; 29 reusable metrics; all columns described. HF-period alert signal, status counts, denominator status counts, period-grain incidence, baseline, alert threshold, and action threshold metrics. |
| 2026-07-06 | active, migrated | virtual dataset | `164` | `surveillance_malaria_hf_period_dashboard_v2` | `SELECT * FROM surveillance.malaria_hf_period_dashboard_v2_cache` | production Surveillance Alerts Dashboard V2 | Presentation dataset backed by the physical Dashboard V2 cache. Live migration on 2026-07-07 removed `dashboard_default_included`, added reported-burden, denominator-metric, and baseline-signal scope flags, added weighted threshold metrics, and switched from the slow virtual join to the refreshed cache. Later on 2026-07-07, the accepted denominator range was expanded to `2018-2026` and the cache was rebuilt without schema changes. |
| 2026-07-05 | active | chart | `485` | `Malaria - HF metric eligibility status` | dataset `162` | denominator/status QA | Donut chart by HF-year `case_population_metric_status`. |
| 2026-07-05 | active | chart | `487` | `Malaria - HF drilldown and QA table` | dataset `160` | HF drilldown and QA | Aggregate table by governorate, district, HF, population quality flag, and synthetic flag with confirmed cases. |
| 2026-07-06 | active, migrated | chart | `496` | `Malaria V2 - Weekly incidence per 1k` | dataset `164` | production national KPI | Uses denominator-metric scope. |
| 2026-07-06 | active, migrated | chart | `497` | `Malaria V2 - Above action rows` | dataset `164` | production national KPI | Uses baseline-signal scope and the strict above-action signal. |
| 2026-07-06 | active, migrated | chart | `498` | `Malaria V2 - RDT positivity` | dataset `164` | production national KPI | Uses reported-burden scope, not denominator eligibility. |
| 2026-07-06 | active, migrated | chart | `499` | `Malaria V2 - HFs above action` | dataset `164` | production national KPI | Uses baseline-signal scope and counts distinct HFs with strict above-action signals. |
| 2026-07-06 | active, migrated | chart | `500` | `Malaria V2 - Weekly incidence and weighted thresholds` | dataset `164` | production national trend | Split migration applied on 2026-07-07. This chart now shows incidence plus population-weighted HF baseline/alert/action thresholds and uses baseline-signal scope. Follow-up fix converted it to `echarts_timeseries_line` after the mixed-timeseries secondary series was removed. |
| 2026-07-06 | detached, do not reattach | chart | `501` | `Malaria V2 - RDT positivity trend` | dataset `164` | detached national trend | Not attached to dashboard `186`; accepted decision on 2026-07-07: do not reattach it. Filter was still migrated to reported-burden scope so it no longer depends on removed dataset fields. |
| 2026-07-06 | active, migrated | chart | `502` | `Malaria V2 - Alert/action trend` | dataset `164` | production national trend | Uses baseline-signal scope. |
| 2026-07-06 | active, migrated | chart | `503` | `Malaria V2 - Governorate triage table` | dataset `164` | production governorate drilldown | Uses reported-burden scope so confirmed cases/testing are not denominator-filtered. Shared by dashboards `185` and `186`; updated in place because the old dataset field was removed. |
| 2026-07-06 | active, migrated | chart | `504` | `Malaria V2 - District triage table` | dataset `164` | production district drilldown | Uses reported-burden scope so confirmed cases/testing are not denominator-filtered. |
| 2026-07-06 | active, migrated | chart | `505` | `Malaria V2 - HF alert/action review queue` | dataset `164` | production HF investigation | Uses baseline-signal scope and alert/action signal filter. |
| 2026-07-06 | active | chart | `506` | `Malaria V2 - Denominator and signal status QA` | dataset `164` | production QA/status | Uses reported-burden scope; source-era is not an operational scope filter. |
| 2026-07-06 | active | chart metadata fix | `503`-`506` | V2 table charts | dataset `164` | browser-load repair | Removed invalid MCP-generated `order_by_cols` metadata that caused the dashboard browser error `Found invalid orderby options`. Sorting should be reapplied in the Superset UI during manual polish. |
| 2026-07-07 | active | chart | `525` | `Malaria V2 - Reported confirmed cases trend` | dataset `164` | production national trend | Created during split migration for chart `500`; uses reported-burden scope and is attached to dashboard `186`. |
| 2026-07-06 | active, migrated | dashboard | `186` | `Surveillance Alerts Dashboard V2` | charts `496`-`500`, `502`-`506`, `525` | production Surveillance Alerts Dashboard V2 | Published dashboard. Live migration on 2026-07-07 removed the global denominator-qualified default filter and split reported burden, denominator-qualified incidence, and baseline-ready signal scopes. See [`surveillance_alerts_dashboard_v2_live_migration_2026-07-07.md`](surveillance_alerts_dashboard_v2_live_migration_2026-07-07.md). |

## Current Dashboard State

On 2026-07-07, the user removed the Superset datasets
`surveillance_malaria_district_period_fact` and
`surveillance_malaria_district_year_fact`, plus charts and dashboards linked to
them. Those deleted assets are intentionally absent from this registry.

The production `Surveillance Alerts Dashboard V2` dashboard is saved as
dashboard `186` and uses dataset `164` plus charts `496`-`500`, `502`-`506`,
and `525`. Dataset `164` now reads from
`surveillance.malaria_hf_period_dashboard_v2_cache`, which is rebuilt by the
normal surveillance refresh after the HF-period fact and HF alert signal.
Live migration on 2026-07-07 removed the old global denominator-qualified
default flag. Chart `501` exists but is not attached to dashboard `186`;
accepted decision is to leave it detached.

On 2026-07-06, the saved table charts `503`-`506` were corrected after the
browser reported `Found invalid orderby options` when opening dashboard `186`.
The issue was invalid MCP-generated `order_by_cols` chart metadata, not a
database or metric-contract change. The invalid metadata was removed; table
sorts should be set manually in the Superset UI during the final polish pass.

A true district map has not been created because the accepted BI datasets do not
carry district geometry or coordinate fields, and the current MCP chart surface
does not expose a map chart type. Use the district bar/table charts until a
geography surface is accepted or the map is built manually from an accepted
geography dataset.
