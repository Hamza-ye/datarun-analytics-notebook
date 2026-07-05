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

## Current Dashboard State

No surveillance charts or dashboards have been saved from these datasets yet.

The next saved-asset step should preview charts first, then record any saved
chart or dashboard IDs in this registry.
