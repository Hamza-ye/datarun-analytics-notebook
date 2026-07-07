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
| 2026-07-06 | needs migration | virtual dataset | `164` | `surveillance_malaria_hf_period_dashboard_v2` | virtual join of `surveillance.malaria_hf_period_fact` and `surveillance.malaria_hf_period_alert_signal` | production-draft Surveillance Alerts Dashboard V2 | Superset-only presentation dataset. Live inspection on 2026-07-07 confirmed the old global `dashboard_default_included` flag and stale `valid_with_warning` status. Migrate to separate reported-burden and denominator-metric scope flags; final state removes `dashboard_default_included`. |
| 2026-07-05 | active | chart | `485` | `Malaria - HF metric eligibility status` | dataset `162` | denominator/status QA | Donut chart by HF-year `case_population_metric_status`. |
| 2026-07-05 | active | chart | `487` | `Malaria - HF drilldown and QA table` | dataset `160` | HF drilldown and QA | Aggregate table by governorate, district, HF, population quality flag, and synthetic flag with confirmed cases. |
| 2026-07-06 | needs migration | chart | `496` | `Malaria V2 - Weekly incidence per 1k` | dataset `164` | production-draft national KPI | Recheck after dataset `164` migration; denominator-qualified filtering is appropriate for incidence only. |
| 2026-07-06 | needs migration | chart | `497` | `Malaria V2 - Alert/action rows` | dataset `164` | production-draft national KPI | Recheck after dataset `164` migration. |
| 2026-07-06 | needs migration | chart | `498` | `Malaria V2 - RDT positivity` | dataset `164` | production-draft national KPI | Recheck filter scope; RDT positivity should use reported burden scope, not denominator eligibility. |
| 2026-07-06 | needs migration | chart | `499` | `Malaria V2 - HFs above alert/action` | dataset `164` | production-draft national KPI | Recheck after dataset `164` migration. |
| 2026-07-06 | needs split migration | chart | `500` | `Malaria V2 - Weekly incidence and cases trend` | dataset `164` | production-draft national trend | Accepted decision on 2026-07-07: split this into a reported case trend and an incidence/weighted-threshold trend. A single mixed chart is technically possible but harder to explain because the measures use different units and eligibility rules. |
| 2026-07-06 | detached, do not reattach | chart | `501` | `Malaria V2 - RDT positivity trend` | dataset `164` | detached national trend | Live inspection on 2026-07-07 found this chart is not attached to dashboard `186`. Accepted decision on 2026-07-07: do not reattach it. |
| 2026-07-06 | needs migration | chart | `502` | `Malaria V2 - Alert/action trend` | dataset `164` | production-draft national trend | Recheck after dataset `164` migration. |
| 2026-07-06 | needs migration | chart | `503` | `Malaria V2 - Governorate triage table` | dataset `164` | production-draft governorate drilldown | Latest-week table must separate reported confirmed cases from denominator-qualified incidence/signal metrics. Live inspection on 2026-07-07 found this chart is shared by dashboards `185` and `186`; duplicate before changing if dashboard `185` should remain stable. |
| 2026-07-06 | needs migration | chart | `504` | `Malaria V2 - District triage table` | dataset `164` | production-draft district drilldown | Latest-week table must separate reported confirmed cases from denominator-qualified incidence/signal metrics. |
| 2026-07-06 | needs migration | chart | `505` | `Malaria V2 - HF alert/action review queue` | dataset `164` | production-draft HF investigation | Recheck after dataset `164` migration. |
| 2026-07-06 | needs migration | chart | `506` | `Malaria V2 - Denominator and signal status QA` | dataset `164` | production-draft QA/status | Recheck after dataset `164` migration and status vocabulary update. |
| 2026-07-06 | active | chart metadata fix | `503`-`506` | V2 table charts | dataset `164` | browser-load repair | Removed invalid MCP-generated `order_by_cols` metadata that caused the dashboard browser error `Found invalid orderby options`. Sorting should be reapplied in the Superset UI during manual polish. |
| 2026-07-06 | needs migration | dashboard | `186` | `Surveillance Alerts Dashboard V2` | charts `496`-`500`, `502`-`506` | production-draft Surveillance Alerts Dashboard V2 | Published dashboard. Needs migration away from the global denominator-qualified `dashboard_default_included` filter before additive burden charts are trusted. See `surveillance_alerts_dashboard_v2_migration_assessment_2026-07-07.md`. |

## Current Dashboard State

On 2026-07-07, the user removed the Superset datasets
`surveillance_malaria_district_period_fact` and
`surveillance_malaria_district_year_fact`, plus charts and dashboards linked to
them. Those deleted assets are intentionally absent from this registry.

The production-draft `Surveillance Alerts Dashboard V2` dashboard is saved as
dashboard `186` and uses dataset `164` plus charts `496`-`500` and
`502`-`506`. Live inspection on 2026-07-07 confirmed that it still needs a
filter migration away from the old global denominator-qualified default flag.
Chart `501` exists but is not attached to dashboard `186`; accepted decision is
to leave it detached.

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
