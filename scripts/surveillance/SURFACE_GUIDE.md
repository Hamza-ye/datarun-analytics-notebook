# Surveillance Surface Guide

Date: 2026-06-28

This is the guide for what to use, what not to use, where we are, and what is
still remaining before the final Superset dashboard.

For layer separation, diagrams, cardinality, qualified join keys, and exact
fallback/synthetic/allocation rules, use:

- [CANONICAL_LAYER_GUIDE.md](/home/hamza/datarun_analytics/scripts/surveillance/CANONICAL_LAYER_GUIDE.md)

## Short Answer

For new work, use the `surveillance` schema and the files in
`scripts/surveillance`.

Do not build the final dashboard directly on old `analytics` bootstrap MVs.
Those are now historical/parity inputs only; they are not active dependencies
of the canonical refresh.

## Current Status

We have completed the first durable closure point:

- population CSV imported and qualified.
- HF catchment bridge promoted into `surveillance`.
- malaria pre/post source normalization promoted into `surveillance`.
- district-period analytical fact created with readable metric names.
- district-year analytical fact created with annual denominators and coverage
  fields.
- village/PPC-year population table built.
- PPC population allocated to HF/year and district/year.
- malaria HF-period fact built with population denominator flags.
- duplicate canonical bootstrap objects removed from `analytics/gis`.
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
- Step 6: EPI status layers: remaining.
- Step 7: final Superset BI views/datasets: remaining.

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
| `surveillance.malaria_hf_period_fact` | canonical HF-period malaria fact | limited | Safe for HF-level exploration and as the source for district facts. Not yet the final district dashboard dataset. |
| `surveillance.malaria_district_period_fact` | district-period analytical fact | yes, first district-facing fact | Uses readable case metric names and district-year denominators. |
| `surveillance.malaria_district_year_fact` | district-year analytical fact | yes, annual dashboard layer | Annual district totals, one annual denominator, recalculated annual ratios, and period coverage fields. |

## Historical References

These old `analytics` MVs still exist for historical/parity context or because
older analytics objects depend on them.

| object | current role | dashboard use | replacement task |
| --- | --- | --- | --- |
| `analytics.mv_hf_catchments_surface` | historical/parity reference; old analytics objects still depend on it | no final dashboard use | Replacement complete: `surveillance.hf_catchment_bridge`. |
| `analytics.mv_malaria_post_pre_2023_wide` | historical/parity reference | no final dashboard use | Replacement complete: `surveillance.malaria_period_source`. |

Keep these old objects until historical analytics dependents are retired. They
are not active dependencies of the canonical refresh.

## Historical / Do Not Use For New Dashboard Work

These were created during bootstrap/parity work and are either removed or
historical. Do not point new dashboard datasets at them.

Removed duplicate canonical objects:

- `gis.population_villages_2026_raw`
- `analytics.population_village_year_patch`
- `analytics.population_village_year_canonical`
- `analytics.mv_population_village_year_effective`
- `analytics.mv_ppc_hf_population_year`
- `analytics.mv_hf_population_year`
- `analytics.mv_district_population_year`
- `analytics.mv_malaria_hf_period_facts`

Older analytics/Superset surfaces still present should be treated as historical
unless explicitly used for parity while replacing them.

## What To Use In Superset Today

For temporary exploration:

- Use `surveillance.hf_catchment_bridge` for catchment/facility-resolution QA.
- Use `surveillance.malaria_period_source` for source normalization QA.
- Use `surveillance.malaria_hf_period_fact` for HF-period exploration.
- Use `surveillance.malaria_district_period_fact` for district-period exploration.
- Use `surveillance.malaria_district_year_fact` for annual district summaries.
- Use `surveillance.population_hf_year` for denominator QA.
- Use `surveillance.population_district_year` for district denominator QA.

For the final customer-facing dashboard:

- Do not settle yet on `surveillance.malaria_hf_period_fact` as the only
  dataset, because the customer Excel is district-level and the dashboard needs
  district/year and EPI status layers.
- The final dashboard should use future district facts and EPI status tables:
  - `surveillance.malaria_district_year_fact`
  - `surveillance.malaria_epi_*`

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

1. Build EPI status tables.
   - Annual status.
   - Weekly status.
   - YTD/current-year status.

2. Build final Superset views.
   - Thin views over canonical facts.
   - Hide staging/QA-only fields where they would confuse dashboard users.
   - Keep quality flags filterable.

## Current Best Closure Point

The safest next session should start with EPI status:

```text
Build annual, weekly, and YTD EPI status layers from the canonical district
facts.
```

The annual district layer now exists and can feed annual EPI status and annual
dashboard summaries.
