# Surveillance Surface Guide

Date: 2026-06-29

This is the guide for the current canonical surveillance surface and the
remaining work before the final Superset dashboard.

For layer separation, diagrams, cardinality, qualified join keys, and exact
fallback/synthetic/allocation rules, use:

- [CANONICAL_LAYER_GUIDE.md](/home/hamza/datarun_analytics/scripts/surveillance/CANONICAL_LAYER_GUIDE.md)

## Short Answer

For new dashboard and analytical work, use the `surveillance` schema and the
files in `scripts/surveillance`.

## Canonical Grain Principle

Durable table grains are chosen from surveillance modeling practice and from
the actual source relationships:

- HF-period/catchment-aware facts are the durable low-grain analytical base.
- District-period and district-year facts are aggregate marts for reporting,
  performance, and EPI/status logic.
- District aggregates must not replace the HF-period/catchment-aware base.
- Raw source abbreviations belong in source-normalized or audit layers.
- Analytical and BI-facing layers should expose readable metric names.
- Canonical facts should prioritize additive numerators and denominators.

## Current Status

We have completed the first durable closure point:

- population CSV imported and qualified.
- HF catchment bridge promoted into `surveillance`.
- malaria pre/post source normalization promoted into `surveillance`.
- HF-period analytical fact created with readable metric names.
- district-period analytical fact aggregates from the HF-period fact.
- district-year analytical fact created with annual denominators and coverage
  fields.
- village/PPC-year population table built.
- PPC population allocated to HF/year and district/year.
- malaria HF-period fact built with population denominator flags.
- active canonical objects moved into `surveillance`.

We are not finished with the final dashboard model yet.

Current state:

- Step 1: population import and validation: complete.
- Step 2: canonical population denominator layers: complete.
- Step 3: HF-period malaria fact with denominator flags: complete.
- Step 4a: move source-normalized catchment bridge into `surveillance`:
  complete.
- Step 4b: move source-normalized malaria staging into `surveillance`:
  complete.
- Step 5a: district-period fact: complete.
- Step 5b: district-year fact: complete.
- Step 6: HF-period analytical fact readable naming: complete.
- Step 7: EPI status layers: complete.
- Step 8: final BI views/datasets: remaining.

## Active Canonical Tables

These are the objects we own now.

| object | role | use in dashboard now? | notes |
| --- | --- | --- | --- |
| `surveillance.population_villages_2026_raw` | raw landing table for customer population CSV | no | Keep for audit and rebuilds. Text columns preserve malformed source values. |
| `surveillance.population_village_year_patch` | manual patch table | no | Use only to override known bad PPC/year population values after approval. |
| `surveillance.hf_catchment_bridge` | canonical HF/PPC catchment bridge | maybe, for QA only | Replaces active dependency on `analytics.mv_hf_catchments_surface`. Useful for denominator and facility-resolution QA. |
| `surveillance.malaria_post_facility_bridge` | post-2023 facility resolver | no | Support table for normalized source build and unmatched facility QA. |
| `surveillance.malaria_period_source` | canonical normalized malaria case source | maybe, for QA only | Built from `external.malaria_data_pre_2023` and `external.malaria_data_post_2023`; feeds HF-period fact. |
| `surveillance.malaria_post_unmatched_rows` | post-2023 unmatched source rows | no | QA table for rows assigned synthetic facility keys. |
| `surveillance.malaria_post_unmatched_district_summary` | unmatched post rows by district | maybe, for QA only | Good for data-quality follow-up, not dashboard KPI layer. |
| `surveillance.malaria_post_synthetic_facility_surface` | synthetic post facility summary | maybe, for QA only | Explains synthetic facility keys and their case burden. |
| `surveillance.population_village_year_base` | unpatched canonical PPC/year population candidate | no | Rebuilt table. QA/source-trace layer, not dashboard-facing. |
| `surveillance.population_village_year` | effective PPC/year population after patches | maybe, for QA only | Use for population quality drilldowns, not primary dashboard KPIs. |
| `surveillance.population_ppc_hf_year` | allocated PPC population to HF/year | maybe, for QA only | Useful to inspect shared PPC allocations and missing denominator causes. |
| `surveillance.population_hf_year` | HF/year denominator | maybe, for QA only | Feeds HF-period malaria fact. Good for denominator audit panels. |
| `surveillance.population_district_year` | district/year denominator | yes, as denominator | Feeds district facts and final district-level dashboard metrics. |
| `surveillance.malaria_hf_period_fact` | HF-period malaria fact | yes, low-grain analytical base | Durable readable HF-period/catchment-aware base. Keeps additive numerators and denominators; does not expose source-abbreviation or hardcoded scaled rate columns. |
| `surveillance.malaria_district_period_fact` | district-period aggregate mart | yes | District-period totals, denominator fields, and quality rollups for maps/trends/drilldowns. |
| `surveillance.malaria_district_year_fact` | district-year aggregate mart | yes | Annual district totals, one annual denominator, and period coverage fields for summaries and EPI/status inputs. |
| `surveillance.malaria_epi_district_year` | annual district EPI status | yes | Annual status from district-year fact. Uses rolling prior 5-year district baselines and does not classify incomplete annual coverage as normal/alert/epidemic. |
| `surveillance.malaria_epi_district_period` | period district EPI status | yes | Operational period status from district-period fact. `period_number` is month number for `period_type = 'M'` and week number for `period_type = 'W'`. |

## BI Inputs

Use these current canonical facts as BI inputs:

- `surveillance.malaria_hf_period_fact` for HF-period exploration.
- `surveillance.malaria_district_period_fact` for district-period exploration.
- `surveillance.malaria_district_year_fact` for annual district summaries.
- `surveillance.malaria_epi_district_year` for annual district EPI status.
- `surveillance.malaria_epi_district_period` for weekly/monthly district EPI status.

For the final customer-facing dashboard:

- Keep `surveillance.malaria_hf_period_fact` as the durable low-grain base.
  District facts are aggregate marts for reporting, performance, and EPI/status
  logic.
- The final dashboard should use district facts and EPI status tables:
  - `surveillance.malaria_district_year_fact`
  - `surveillance.malaria_district_period_fact`
  - `surveillance.malaria_epi_district_year`
  - `surveillance.malaria_epi_district_period`

## Refresh Entry Points

Normal refresh:

```bash
scripts/surveillance/refresh_surveillance_canonical.sh
```

Validation:

```bash
psql -d datarun_meta -v ON_ERROR_STOP=1 -f scripts/surveillance/03_check_surveillance_canonical.sql
```

The refresh wrapper rebuilds the malaria period source from current
`external.malaria_data_pre_2023` and `external.malaria_data_post_2023`, validates
it, rebuilds canonical facts, and validates the final surface.

Do not rerun `01_adopt_population_raw.sql` as normal refresh. It was a one-time
migration from `gis` into `surveillance`. Do not rerun
`04_drop_legacy_canonical_duplicates.sql` unless we intentionally recreate
legacy duplicate objects and need to clean them again.

## Next Ordered Work

1. Build final BI views/datasets.
   - Thin views over canonical facts.
   - Hide staging/QA-only fields where they would confuse dashboard users.
   - Keep quality flags filterable.
   - Keep YTD/current-year monitoring out of the physical model for now; add it
     later only if it becomes a proven dashboard requirement.

## Current Best Closure Point

The safest next session should start with the BI-facing layer:

```text
Build thin BI views/datasets over the canonical facts and EPI status tables.
```

Before final dashboard lock, define the named BI metrics and their scale choices.
