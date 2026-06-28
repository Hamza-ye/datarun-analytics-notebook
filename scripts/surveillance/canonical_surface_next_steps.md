# Canonical Surface Next Steps

Date: 2026-06-28

## Start Here

Active schema:

- `surveillance`

Active repo folder:

- `scripts/surveillance`

Bootstrap context folder:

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
- `surveillance.malaria_district_period_fact`
- `surveillance.malaria_district_year_fact`

## Ordered Tasks

1. Build EPI status tables.
   - `surveillance.malaria_epi_district_year`
   - `surveillance.malaria_epi_district_period`
   - Keep YTD/current-year monitoring out of the physical model for now; add it
     later only if it becomes a proven dashboard requirement.

2. Build final thin BI views/datasets.
   - Annual district view.
   - District-period drilldown view.
   - EPI status views.
   - Expose additive numerators, denominators, and quality flags.
