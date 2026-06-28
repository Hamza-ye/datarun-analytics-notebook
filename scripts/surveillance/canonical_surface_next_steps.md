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
- `surveillance.malaria_post_facility_bridge`
- `surveillance.malaria_period_source`
- `surveillance.malaria_post_unmatched_rows`
- `surveillance.malaria_post_unmatched_district_summary`
- `surveillance.malaria_post_synthetic_facility_surface`
- `surveillance.population_village_year_base`
- `surveillance.population_village_year`
- `surveillance.population_ppc_hf_year`
- `surveillance.population_hf_year`
- `surveillance.population_district_year`
- `surveillance.malaria_hf_period_fact`

## Still Historical

No old `analytics` MV is in the active canonical refresh path now.

The old `analytics.mv_hf_catchments_surface` and
`analytics.mv_malaria_post_pre_2023_wide` objects remain historical/parity
references because old analytics objects can still depend on them.

## Ordered Tasks

1. Build `surveillance.malaria_district_period_fact`.
   - Source: `surveillance.malaria_hf_period_fact`.
   - Denominator: `surveillance.population_district_year`.
   - Keep additive counts and denominator totals materialized.
   - Leave ratio calculations available for Superset where filtering should
     remain dynamic.

2. Build `surveillance.malaria_district_year_fact`.
   - Source: district-period fact.
   - Purpose: stable annual dashboard layer and EPI status input.

3. Build EPI status tables.
   - Annual baseline status.
   - Weekly status.
   - YTD status if the program wants current-year monitoring.
