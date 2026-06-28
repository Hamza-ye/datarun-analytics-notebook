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
- `surveillance.population_village_year_base`
- `surveillance.population_village_year`
- `surveillance.population_ppc_hf_year`
- `surveillance.population_hf_year`
- `surveillance.population_district_year`
- `surveillance.malaria_hf_period_fact`

## Still Temporary

Two upstream staging dependencies are still in `analytics`:

- `analytics.mv_hf_catchments_surface`
- `analytics.mv_malaria_post_pre_2023_wide`

They should be replaced later by `surveillance` source-normalized tables built
directly from `dims` and `external` sources.

## Ordered Tasks

1. Build `surveillance.hf_catchment_bridge` from base `dims` sources.
   - Goal: replace dependency on `analytics.mv_hf_catchments_surface`.
   - Preserve the resolved HF code, PPC code, district/governorate fields,
     match flags, and catchment cardinality checks.

2. Build `surveillance.malaria_period_source` from base pre/post malaria
   source tables.
   - Goal: replace dependency on `analytics.mv_malaria_post_pre_2023_wide`.
   - Preserve row-count and yearly metric parity against the existing staging
     MV before switching downstream facts.

3. Repoint `02_refresh_surveillance_canonical.sql` to the new
   `surveillance` source-normalized tables.
   - After this, the canonical refresh path is fully inside the
     `surveillance` schema.

4. Build `surveillance.malaria_district_period_fact`.
   - Source: `surveillance.malaria_hf_period_fact`.
   - Denominator: `surveillance.population_district_year`.
   - Keep additive counts and denominator totals materialized.
   - Leave ratio calculations available for Superset where filtering should
     remain dynamic.

5. Build `surveillance.malaria_district_year_fact`.
   - Source: district-period fact.
   - Purpose: stable annual dashboard layer and EPI status input.

6. Build EPI status tables.
   - Annual baseline status.
   - Weekly status.
   - YTD status if the program wants current-year monitoring.

