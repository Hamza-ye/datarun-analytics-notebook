# Surveillance Surface Guide

Date: 2026-06-28

This is the guide for what to use, what not to use, where we are, and what is
still remaining before the final Superset dashboard.

## Short Answer

For new work, use the `surveillance` schema and the files in
`scripts/surveillance`.

Do not build the final dashboard directly on old `analytics` bootstrap MVs.
Those are now historical/parity inputs, except for two temporary upstream
dependencies that are still feeding the canonical refresh.

## Current Status

We have completed the first durable closure point:

- population CSV imported and qualified.
- HF catchment bridge promoted into `surveillance`.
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
  remaining.
- Step 5: district-period and district-year facts: remaining.
- Step 6: EPI status layers: remaining.
- Step 7: final Superset BI views/datasets: remaining.

## Active Canonical Tables

These are the objects we own now.

| object | role | use in dashboard now? | notes |
| --- | --- | --- | --- |
| `surveillance.population_villages_2026_raw` | raw landing table for customer population CSV | no | Keep for audit and rebuilds. Text columns preserve malformed source values. |
| `surveillance.population_village_year_patch` | manual patch table | no | Use only to override known bad PPC/year population values after approval. |
| `surveillance.hf_catchment_bridge` | canonical HF/PPC catchment bridge | maybe, for QA only | Replaces active dependency on `analytics.mv_hf_catchments_surface`. Useful for denominator and facility-resolution QA. |
| `surveillance.population_village_year_base` | unpatched canonical PPC/year population candidate | no | Rebuilt table. QA/source-trace layer, not dashboard-facing. |
| `surveillance.population_village_year` | effective PPC/year population after patches | maybe, for QA only | Use for population quality drilldowns, not primary dashboard KPIs. |
| `surveillance.population_ppc_hf_year` | allocated PPC population to HF/year | maybe, for QA only | Useful to inspect shared PPC allocations and missing denominator causes. |
| `surveillance.population_hf_year` | HF/year denominator | maybe, for QA only | Feeds HF-period malaria fact. Good for denominator audit panels. |
| `surveillance.population_district_year` | district/year denominator | soon | Will feed district facts and final district-level dashboard metrics. |
| `surveillance.malaria_hf_period_fact` | canonical HF-period malaria fact | limited | Safe for HF-level exploration and as the source for district facts. Not yet the final district dashboard dataset. |

## Temporary Upstream Dependencies

These old `analytics` MVs still exist for parity or temporary source-normalized
staging.

| object | current role | dashboard use | replacement task |
| --- | --- | --- | --- |
| `analytics.mv_hf_catchments_surface` | historical/parity reference; old analytics objects still depend on it | no final dashboard use | Replacement complete: `surveillance.hf_catchment_bridge`. |
| `analytics.mv_malaria_post_pre_2023_wide` | source-normalized malaria input | no final dashboard use | Build `surveillance.malaria_period_source` from base `external` malaria tables. |

Keep `analytics.mv_hf_catchments_surface` until historical analytics dependents
are retired. Keep `analytics.mv_malaria_post_pre_2023_wide` until its
`surveillance` replacement passes parity checks.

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
- Use `surveillance.malaria_hf_period_fact` for HF-period exploration.
- Use `surveillance.population_hf_year` for denominator QA.
- Use `surveillance.population_district_year` for district denominator QA.

For the final customer-facing dashboard:

- Do not settle yet on `surveillance.malaria_hf_period_fact` as the only
  dataset, because the customer Excel is district-level and the dashboard needs
  district/year and EPI status layers.
- The final dashboard should use future district facts and EPI status tables:
  - `surveillance.malaria_district_period_fact`
  - `surveillance.malaria_district_year_fact`
  - `surveillance.malaria_epi_*`

## Refresh Entry Points

Normal refresh:

```bash
psql -d datarun_meta -v ON_ERROR_STOP=1 -f scripts/surveillance/02_refresh_surveillance_canonical.sql
```

Validation:

```bash
psql -d datarun_meta -v ON_ERROR_STOP=1 -f scripts/surveillance/03_check_surveillance_canonical.sql
```

Do not rerun `01_adopt_population_raw.sql` as normal refresh. It was a one-time
migration from `gis` into `surveillance`.

Do not rerun `04_drop_legacy_canonical_duplicates.sql` unless we intentionally
recreate legacy duplicate objects and need to clean them again.

## Next Ordered Work

1. Build `surveillance.malaria_period_source`.
   - Replace dependency on `analytics.mv_malaria_post_pre_2023_wide`.
   - Validate row count and yearly metric parity before switching downstream
     facts.

2. Repoint `02_refresh_surveillance_canonical.sql` to read malaria rows from
   `surveillance.malaria_period_source`.

3. Build `surveillance.malaria_district_period_fact`.
   - Aggregate from HF fact.
   - Join `surveillance.population_district_year`.
   - Materialize additive counts and denominator totals.
   - Keep dynamic ratios available for Superset as ratio-of-sums metrics.

4. Build `surveillance.malaria_district_year_fact`.
   - Annual district layer matching the customer workbook grain.
   - Keep quality flags and denominator coverage fields.

5. Build EPI status tables.
   - Annual status.
   - Weekly status.
   - YTD/current-year status.

6. Build final Superset views.
   - Thin views over canonical facts.
   - Hide staging/QA-only fields where they would confuse dashboard users.
   - Keep quality flags filterable.

## Current Best Closure Point

The safest next session should start with task 1:

```text
Build surveillance.malaria_period_source from base external malaria sources and
validate it against analytics.mv_malaria_post_pre_2023_wide.
```

That removes the last old MV dependency from the active refresh path and makes
the canonical refresh fully owned by `surveillance` plus base source schemas.
