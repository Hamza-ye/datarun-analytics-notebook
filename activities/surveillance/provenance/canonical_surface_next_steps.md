# Canonical Surface Next Steps

Date: 2026-06-29

Current status: this note is historical context. It does not define the current
next step. Source metric extraction is now accepted, rebuilt, and validated.
The BI consumer presentation boundary is now defined in
[`../contracts/MALARIA_BI_PRESENTATION_CONTRACT.md`](../contracts/MALARIA_BI_PRESENTATION_CONTRACT.md). EPI status is not a
decision-facing dashboard input.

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
  [`activities/surveillance/scripts/16_check_surveillance_schema_split.sql`](../scripts/16_check_surveillance_schema_split.sql).

## Historical Ordered Tasks

The 2026-06-29 ordered tasks are superseded by the current standing. Do not
start final BI views or EPI status views from this note. Resume from the current
contracts: source metrics are repaired, the BI presentation boundary is defined,
and EPI/status is handled as a separate provisional slice.
