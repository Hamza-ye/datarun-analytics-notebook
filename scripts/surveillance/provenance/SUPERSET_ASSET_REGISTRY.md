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

## Current Dashboard State

Ten first-pass surveillance charts have been saved from the accepted datasets.
The HF alert signal dataset is now registered and ready for alert/status
dashboard charts.

No surveillance dashboard shell has been saved yet. Do not create a dashboard
shell through MCP unless the required native filters and layout can be handled
cleanly, or the manual Superset UI finishing path is accepted.

A true district map has not been created because the accepted BI datasets do not
carry district geometry or coordinate fields, and the current MCP chart surface
does not expose a map chart type. Use the district bar/table charts until a
geography surface is accepted or the map is built manually from an accepted
geography dataset.
