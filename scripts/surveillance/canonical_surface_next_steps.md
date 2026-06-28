# Canonical Surface Next Steps

Date: 2026-06-28

## Start Here

Active schema:

- `surveillance`

Active repo folder:

- `scripts/surveillance`

Historical/bootstrap folder:

- `scripts/bootstrap`

## Current Closure Point

The canonical population and HF-period malaria layers now exist in
`surveillance` as refresh-built tables, not chained materialized views.

Current active table set:

- `surveillance.population_villages_2026_raw`
- `surveillance.population_village_year_patch`
- `surveillance.hf_catchment_bridge`
- `surveillance.population_village_year_base`
- `surveillance.population_village_year`
- `surveillance.population_ppc_hf_year`
- `surveillance.population_hf_year`
- `surveillance.population_district_year`
- `surveillance.malaria_hf_period_fact`

## Still Temporary

One upstream staging dependency is still in `analytics`:

- `analytics.mv_malaria_post_pre_2023_wide`

It should be replaced by a `surveillance` source-normalized table built directly
from `external` sources.

`analytics.mv_hf_catchments_surface` is no longer used by active refresh. It
remains only as a historical/parity reference because old analytics objects
still depend on it.

## Ordered Tasks

1. Build `surveillance.malaria_period_source` from base pre/post malaria
   source tables.
   - Goal: replace dependency on `analytics.mv_malaria_post_pre_2023_wide`.
   - Preserve row-count and yearly metric parity against the existing staging
     MV before switching downstream facts.

2. Repoint `02_refresh_surveillance_canonical.sql` to the new
   `surveillance.malaria_period_source`.
   - After this, the canonical refresh path is fully inside the
     `surveillance` schema.

3. Build `surveillance.malaria_district_period_fact`.
   - Source: `surveillance.malaria_hf_period_fact`.
   - Denominator: `surveillance.population_district_year`.
   - Keep additive counts and denominator totals materialized.
   - Leave ratio calculations available for Superset where filtering should
     remain dynamic.

4. Build `surveillance.malaria_district_year_fact`.
   - Source: district-period fact.
   - Purpose: stable annual dashboard layer and EPI status input.

5. Build EPI status tables.
   - Annual baseline status.
   - Weekly status.
   - YTD status if the program wants current-year monitoring.
