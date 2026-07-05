# Surveillance Superset Asset Registry

This file tracks saved Superset assets created or changed for the surveillance
surface. Preview-only charts do not need registry entries.

Do not use this registry as metric authority. The owning contracts and
implementation briefs define the semantics; this file records where saved
Superset assets live.

## Assets

| date | status | asset type | Superset ID | title | source | context | notes |
| --- | --- | --- | --- | --- | --- | --- | --- |
| 2026-07-05 | active | virtual dataset | `159` | `surveillance_malaria_district_period_fact` | `SELECT * FROM surveillance.malaria_district_period_fact` | urgent routine malaria BI boundary | Main time column `period_start_date`; 66 columns; 12 reusable metrics; 34 key column descriptions. Period-grain counts/trends/QA only, not annual rate authority. |
| 2026-07-05 | active | virtual dataset | `160` | `surveillance_malaria_hf_period_fact` | `SELECT * FROM surveillance.malaria_hf_period_fact` | urgent routine malaria BI boundary | Main time column `period_start_date`; 133 columns; 12 reusable metrics; 38 key column descriptions. HF drilldown and QA only, not annual rate authority. |
| 2026-07-05 | active | virtual dataset | `161` | `surveillance_malaria_district_year_fact` | `SELECT * FROM surveillance.malaria_district_year_fact` | urgent routine malaria BI boundary | Main time column `first_period_start_date`; 80 columns; 17 reusable metrics; 46 key column descriptions. District annual case/population metric surface. |
| 2026-07-05 | active | virtual dataset | `162` | `surveillance_malaria_hf_year_fact` | `SELECT * FROM surveillance.malaria_hf_year_fact` | urgent routine malaria BI boundary | Main time column `first_period_start_date`; 87 columns; 17 reusable metrics; 53 key column descriptions. HF annual allocated-population metric surface. |
| 2026-07-05 | active | virtual dataset | `163` | `surveillance_malaria_hf_period_alert_signal` | `SELECT * FROM surveillance.malaria_hf_period_alert_signal` | urgent routine malaria BI boundary | Promoted from user test dataset `srvllnc.hf_period_alert_signal`; main time column `period_start_date`; 40 columns; 29 reusable metrics; all columns described. HF-period alert signal, status counts, denominator status counts, period-grain incidence, baseline, alert threshold, and action threshold metrics. |
| 2026-07-06 | active | virtual dataset | `164` | `surveillance_malaria_hf_period_dashboard_v2` | virtual join of `surveillance.malaria_hf_period_fact` and `surveillance.malaria_hf_period_alert_signal` | production-draft Surveillance Dashboard V2 | Superset-only presentation dataset; main time column `period_start_date`; 46 columns; 18 reusable metrics; all columns described. Joins accepted HF-period facts to accepted HF alert signals at the same grain for national, governorate, district, and HF dashboard metrics. |
| 2026-07-05 | active | chart | `478` | `Malaria - Confirmed cases` | dataset `159` | burden overview | Big number with monthly trendline using saved metric `confirmed_cases`. |
| 2026-07-05 | active | chart | `479` | `Malaria - Inpatient deaths` | dataset `159` | burden overview | Big number with monthly trendline using saved metric `inpatient_deaths`. |
| 2026-07-05 | active | chart | `480` | `Malaria - RDT positivity` | dataset `159` | burden overview | Big number with monthly trendline using saved metric `rdt_positivity`. |
| 2026-07-05 | active | chart | `481` | `Malaria - Confirmed cases over time` | dataset `159` | time trend | Monthly line chart using saved metric `confirmed_cases`. |
| 2026-07-05 | active | chart | `482` | `Malaria - Top districts by confirmed cases` | dataset `159` | district burden | Horizontal bar chart using saved metric `confirmed_cases`; replaces map only until a district geography surface is accepted. |
| 2026-07-05 | active | chart | `483` | `Malaria - District confirmed cases per 1k population` | dataset `161` | annual district case/population metrics | Horizontal bar chart using saved metric `confirmed_cases_per_1k_district_population`; filtered to `eligible` and `valid_with_warning`. |
| 2026-07-05 | active | chart | `484` | `Malaria - District metric status reasons` | dataset `161` | denominator/status QA | Table by `case_population_metric_status` and `case_population_metric_reason`, with district count, confirmed cases, and district population. |
| 2026-07-05 | active | chart | `485` | `Malaria - HF metric eligibility status` | dataset `162` | denominator/status QA | Donut chart by HF-year `case_population_metric_status`. |
| 2026-07-05 | active | chart | `486` | `Malaria - District metric eligibility status` | dataset `161` | denominator/status QA | Donut chart by district-year `case_population_metric_status`. |
| 2026-07-05 | active | chart | `487` | `Malaria - HF drilldown and QA table` | dataset `160` | HF drilldown and QA | Aggregate table by governorate, district, HF, population quality flag, and synthetic flag with confirmed cases. |
| 2026-07-06 | active | chart | `496` | `Malaria V2 - Weekly incidence per 1k` | dataset `164` | production-draft national KPI | Big number with weekly trendline. Filters to latest imported current weekly, current NMCP scope, denominator-qualified rows. |
| 2026-07-06 | active | chart | `497` | `Malaria V2 - Alert/action rows` | dataset `164` | production-draft national KPI | Big number with weekly trendline for HF-period rows above alert or action threshold. |
| 2026-07-06 | active | chart | `498` | `Malaria V2 - RDT positivity` | dataset `164` | production-draft national KPI | Big number with weekly trendline; RDT positives divided by RDT examinations. |
| 2026-07-06 | active | chart | `499` | `Malaria V2 - HFs above alert/action` | dataset `164` | production-draft national KPI | Big number with weekly trendline for distinct HFs with alert/action rows. |
| 2026-07-06 | active | chart | `500` | `Malaria V2 - Weekly incidence and cases trend` | dataset `164` | production-draft national trend | Mixed time series: weekly cases per 1,000 allocated HF population and confirmed cases. |
| 2026-07-06 | active | chart | `501` | `Malaria V2 - RDT positivity trend` | dataset `164` | production-draft national trend | Weekly line chart for RDT positivity. |
| 2026-07-06 | active | chart | `502` | `Malaria V2 - Alert/action trend` | dataset `164` | production-draft national trend | Weekly bar chart for alert and action rows. |
| 2026-07-06 | active | chart | `503` | `Malaria V2 - Governorate triage table` | dataset `164` | production-draft governorate drilldown | Latest-week governorate table; intended primary cross-filter surface. |
| 2026-07-06 | active | chart | `504` | `Malaria V2 - District triage table` | dataset `164` | production-draft district drilldown | Latest-week district table using the same metric definitions as governorate. |
| 2026-07-06 | active | chart | `505` | `Malaria V2 - HF alert/action review queue` | dataset `164` | production-draft HF investigation | Latest-week HF table filtered to alert/action signal rows. |
| 2026-07-06 | active | chart | `506` | `Malaria V2 - Denominator and signal status QA` | dataset `164` | production-draft QA/status | Current weekly QA/status table by denominator status, reason, and signal code. |
| 2026-07-06 | active | chart metadata fix | `503`-`506` | V2 table charts | dataset `164` | browser-load repair | Removed invalid MCP-generated `order_by_cols` metadata that caused the dashboard browser error `Found invalid orderby options`. Sorting should be reapplied in the Superset UI during manual polish. |
| 2026-07-06 | draft | dashboard | `186` | `Surveillance Dashboard V2 - Production Draft` | charts `496`-`506` | production-draft Surveillance Dashboard V2 | Separate dashboard; dashboard `185` was left unchanged. Structured layout, seven native filters, and cross-filtering enabled. Unpublished pending manual UI review/polish. |

## Current Dashboard State

Ten first-pass surveillance charts have been saved from the accepted datasets.
The production-draft `Surveillance Dashboard V2 - Production Draft` dashboard
is saved as dashboard `186` and uses dataset `164` plus charts `496`-`506`.
The earlier urgent dashboard `185` remains unchanged.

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
