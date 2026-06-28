# Canonical Surface Next Steps

Date: 2026-06-29

## Start Here

BI-facing schema:

- `surveillance`

Audit/rebuild schema:

- `surveillance_audit`

Active repo folder:

- `scripts/surveillance`

Bootstrap context folder:

- `scripts/bootstrap`

## Current Closure Point

The BI-facing malaria surface now exists in `surveillance` as refresh-built
tables, not chained materialized views. Rebuild internals and audit tables live
in `surveillance_audit`.

Current BI-facing surface:

- `surveillance.malaria_hf_period_fact`
- `surveillance.malaria_district_period_fact`
- `surveillance.malaria_district_year_fact`
- `surveillance.malaria_epi_district_year`
- `surveillance.malaria_epi_district_period`

Current audit/rebuild support:

- 13 tables in `surveillance_audit`, validated by
  `scripts/surveillance/16_check_surveillance_schema_split.sql`.

## Ordered Tasks

1. Build final thin BI views/datasets.
   - Annual district view.
   - District-period drilldown view.
   - EPI status views.
   - Expose additive numerators, denominators, and quality flags.
   - Keep YTD/current-year monitoring out of the physical model for now; add it
     later only if it becomes a proven dashboard requirement.
