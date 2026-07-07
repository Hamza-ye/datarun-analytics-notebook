# Surveillance Superset Asset Registry

This file tracks saved Superset assets created or changed for the surveillance
surface. Preview-only charts do not need registry entries.

Do not use this registry as metric authority. The owning contracts and
implementation briefs define the semantics; this file records where saved
Superset assets live.

## Assets

| date | status | asset type | Superset ID | title | source | context | notes |
| --- | --- | --- | --- | --- | --- | --- | --- |
| 2026-07-05 | needs migration | virtual dataset | `159` | `surveillance_malaria_district_period_fact` | `SELECT * FROM surveillance.malaria_district_period_fact` | urgent routine malaria BI boundary | Points to a paused/demoted hard district table that schema cleanup now drops. Migrate to HF-level accepted surfaces or a future reaccepted district aggregation. |
| 2026-07-05 | active | virtual dataset | `160` | `surveillance_malaria_hf_period_fact` | `SELECT * FROM surveillance.malaria_hf_period_fact` | urgent routine malaria BI boundary | Main time column `period_start_date`; 133 columns; 12 reusable metrics; 38 key column descriptions. HF drilldown and QA only, not annual rate authority. |
| 2026-07-05 | needs migration | virtual dataset | `161` | `surveillance_malaria_district_year_fact` | `SELECT * FROM surveillance.malaria_district_year_fact` | urgent routine malaria BI boundary | Points to a paused/demoted hard district-year table that schema cleanup now drops. Migrate or remove until district denominator aggregation is reaccepted. |
| 2026-07-05 | active | virtual dataset | `162` | `surveillance_malaria_hf_year_fact` | `SELECT * FROM surveillance.malaria_hf_year_fact` | urgent routine malaria BI boundary | Main time column `first_period_start_date`; 87 columns; 17 reusable metrics; 53 key column descriptions. HF annual allocated-population metric surface. |
| 2026-07-05 | active | virtual dataset | `163` | `surveillance_malaria_hf_period_alert_signal` | `SELECT * FROM surveillance.malaria_hf_period_alert_signal` | urgent routine malaria BI boundary | Promoted from user test dataset `srvllnc.hf_period_alert_signal`; main time column `period_start_date`; 40 columns; 29 reusable metrics; all columns described. HF-period alert signal, status counts, denominator status counts, period-grain incidence, baseline, alert threshold, and action threshold metrics. |
| 2026-07-06 | needs migration | virtual dataset | `164` | `surveillance_malaria_hf_period_dashboard_v2` | virtual join of `surveillance.malaria_hf_period_fact` and `surveillance.malaria_hf_period_alert_signal` | production-draft Surveillance Dashboard V2 | Superset-only presentation dataset. If it still exposes the old global `dashboard_default_included`, migrate to separate reported-burden and denominator-metric scope flags before using additive burden charts. |
| 2026-07-05 | needs migration | chart | `478` | `Malaria - Confirmed cases` | dataset `159` | burden overview | Source dataset points to a paused/demoted district-period table. Rebuild from HF-level accepted surfaces. |
| 2026-07-05 | needs migration | chart | `479` | `Malaria - Inpatient deaths` | dataset `159` | burden overview | Source dataset points to a paused/demoted district-period table. Rebuild from HF-level accepted surfaces. |
| 2026-07-05 | needs migration | chart | `480` | `Malaria - RDT positivity` | dataset `159` | burden overview | Source dataset points to a paused/demoted district-period table. Rebuild from HF-level accepted surfaces. |
| 2026-07-05 | needs migration | chart | `481` | `Malaria - Confirmed cases over time` | dataset `159` | time trend | Source dataset points to a paused/demoted district-period table. Rebuild from HF-level accepted surfaces. |
| 2026-07-05 | needs migration | chart | `482` | `Malaria - Top districts by confirmed cases` | dataset `159` | district burden | Source dataset points to a paused/demoted district-period table. Rebuild from HF-level accepted surfaces. |
| 2026-07-05 | needs migration | chart | `483` | `Malaria - District confirmed cases per 1k population` | dataset `161` | annual district case/population metrics | Source dataset points to a paused/demoted district-year table. Rebuild only after district denominator aggregation is reaccepted. |
| 2026-07-05 | needs migration | chart | `484` | `Malaria - District metric status reasons` | dataset `161` | denominator/status QA | Source dataset points to a paused/demoted district-year table. Rebuild only after district denominator aggregation is reaccepted. |
| 2026-07-05 | active | chart | `485` | `Malaria - HF metric eligibility status` | dataset `162` | denominator/status QA | Donut chart by HF-year `case_population_metric_status`. |
| 2026-07-05 | needs migration | chart | `486` | `Malaria - District metric eligibility status` | dataset `161` | denominator/status QA | Source dataset points to a paused/demoted district-year table. Rebuild only after district denominator aggregation is reaccepted. |
| 2026-07-05 | active | chart | `487` | `Malaria - HF drilldown and QA table` | dataset `160` | HF drilldown and QA | Aggregate table by governorate, district, HF, population quality flag, and synthetic flag with confirmed cases. |
| 2026-07-06 | needs migration | chart | `496` | `Malaria V2 - Weekly incidence per 1k` | dataset `164` | production-draft national KPI | Recheck after dataset `164` migration; denominator-qualified filtering is appropriate for incidence only. |
| 2026-07-06 | needs migration | chart | `497` | `Malaria V2 - Alert/action rows` | dataset `164` | production-draft national KPI | Recheck after dataset `164` migration. |
| 2026-07-06 | needs migration | chart | `498` | `Malaria V2 - RDT positivity` | dataset `164` | production-draft national KPI | Recheck filter scope; RDT positivity should use reported burden scope, not denominator eligibility. |
| 2026-07-06 | needs migration | chart | `499` | `Malaria V2 - HFs above alert/action` | dataset `164` | production-draft national KPI | Recheck after dataset `164` migration. |
| 2026-07-06 | needs migration | chart | `500` | `Malaria V2 - Weekly incidence and cases trend` | dataset `164` | production-draft national trend | Mixed incidence/case chart must avoid applying denominator-qualified row filters to reported confirmed cases. |
| 2026-07-06 | needs migration | chart | `501` | `Malaria V2 - RDT positivity trend` | dataset `164` | production-draft national trend | Recheck filter scope; RDT positivity should use reported burden scope, not denominator eligibility. |
| 2026-07-06 | needs migration | chart | `502` | `Malaria V2 - Alert/action trend` | dataset `164` | production-draft national trend | Recheck after dataset `164` migration. |
| 2026-07-06 | needs migration | chart | `503` | `Malaria V2 - Governorate triage table` | dataset `164` | production-draft governorate drilldown | Latest-week table must separate reported confirmed cases from denominator-qualified incidence/signal metrics. |
| 2026-07-06 | needs migration | chart | `504` | `Malaria V2 - District triage table` | dataset `164` | production-draft district drilldown | Latest-week table must separate reported confirmed cases from denominator-qualified incidence/signal metrics. |
| 2026-07-06 | needs migration | chart | `505` | `Malaria V2 - HF alert/action review queue` | dataset `164` | production-draft HF investigation | Recheck after dataset `164` migration. |
| 2026-07-06 | needs migration | chart | `506` | `Malaria V2 - Denominator and signal status QA` | dataset `164` | production-draft QA/status | Recheck after dataset `164` migration and status vocabulary update. |
| 2026-07-06 | active | chart metadata fix | `503`-`506` | V2 table charts | dataset `164` | browser-load repair | Removed invalid MCP-generated `order_by_cols` metadata that caused the dashboard browser error `Found invalid orderby options`. Sorting should be reapplied in the Superset UI during manual polish. |
| 2026-07-06 | needs migration | dashboard | `186` | `Surveillance Dashboard V2 - Production Draft` | charts `496`-`506` | production-draft Surveillance Dashboard V2 | Separate dashboard; dashboard `185` was left unchanged. Needs migration away from any global denominator-qualified default filter before additive burden charts are trusted. |

## Current Dashboard State

Ten first-pass surveillance charts were saved from the earlier dataset plan.
After the 2026-07-07 surface demotion, assets that point to district hard
tables need migration because those tables are no longer active surfaces. The
production-draft `Surveillance Dashboard V2 - Production Draft` dashboard is
saved as dashboard `186` and uses dataset `164` plus charts `496`-`506`, but
it needs a filter migration if the live Superset copy still uses the old
global denominator-qualified default flag. The earlier urgent dashboard `185`
remains unchanged.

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
