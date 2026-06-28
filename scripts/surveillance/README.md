# Surveillance Canonical Surfaces

This folder is the canonical working place for the durable malaria surveillance
analytics surface.

Older files under `scripts/bootstrap/` are historical/bootstrap context. Use
them for audit trail and parity references only.

For object-by-object usage guidance, dashboard readiness, and remaining work,
start here:

- [SURFACE_GUIDE.md](/home/hamza/datarun_analytics/scripts/surveillance/SURFACE_GUIDE.md)
- [CANONICAL_LAYER_GUIDE.md](/home/hamza/datarun_analytics/scripts/surveillance/CANONICAL_LAYER_GUIDE.md)

## Schema

Canonical DB schema:

```text
surveillance
```

The schema name is intentionally spelled `surveillance`.

## Active Objects

Raw and patch tables:

- `surveillance.population_villages_2026_raw`
- `surveillance.population_village_year_patch`

Refresh-built tables:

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
- `surveillance.malaria_epi_district_year`
- `surveillance.malaria_epi_district_period`

These are tables, not materialized views. Refresh order is explicit in one
script, avoiding chains of MV dependencies.

## Run Order

One-time adoption from the old bootstrap location:

```bash
psql -d datarun_meta -v ON_ERROR_STOP=1 -f scripts/surveillance/01_adopt_population_raw.sql
```

This was already executed on 2026-06-28. Do not use it as the normal refresh
entry point after legacy cleanup, because the old `gis.population_villages_2026_raw`
table was intentionally removed.

Refresh canonical surfaces with one command:

```bash
scripts/surveillance/refresh_surveillance_canonical.sh
```

Manual SQL refresh order:

```bash
psql -d datarun_meta -v ON_ERROR_STOP=1 -f scripts/surveillance/07_build_malaria_period_source.sql
psql -d datarun_meta -v ON_ERROR_STOP=1 -f scripts/surveillance/08_check_malaria_period_source.sql
psql -d datarun_meta -v ON_ERROR_STOP=1 -f scripts/surveillance/02_refresh_surveillance_canonical.sql
psql -d datarun_meta -v ON_ERROR_STOP=1 -f scripts/surveillance/03_check_surveillance_canonical.sql
psql -d datarun_meta -v ON_ERROR_STOP=1 -f scripts/surveillance/09_build_malaria_district_period_fact.sql
psql -d datarun_meta -v ON_ERROR_STOP=1 -f scripts/surveillance/10_check_malaria_district_period_fact.sql
psql -d datarun_meta -v ON_ERROR_STOP=1 -f scripts/surveillance/11_build_malaria_district_year_fact.sql
psql -d datarun_meta -v ON_ERROR_STOP=1 -f scripts/surveillance/12_check_malaria_district_year_fact.sql
psql -d datarun_meta -v ON_ERROR_STOP=1 -f scripts/surveillance/13_build_malaria_epi_status.sql
psql -d datarun_meta -v ON_ERROR_STOP=1 -f scripts/surveillance/14_check_malaria_epi_status.sql
```

Denominator/fact refresh only, when `surveillance.malaria_period_source` is
already current:

```bash
psql -d datarun_meta -v ON_ERROR_STOP=1 -f scripts/surveillance/02_refresh_surveillance_canonical.sql
```

Validate:

```bash
psql -d datarun_meta -v ON_ERROR_STOP=1 -f scripts/surveillance/03_check_surveillance_canonical.sql
```

After validation succeeds, remove only the duplicate canonical objects that were
created earlier in `analytics`/`gis`:

```bash
psql -d datarun_meta -v ON_ERROR_STOP=1 -f scripts/surveillance/04_drop_legacy_canonical_duplicates.sql
```

`analytics.mv_hf_catchments_surface` is no longer in the active refresh path;
it remains only as a historical/parity reference because old analytics objects
still depend on it.

`analytics.mv_malaria_post_pre_2023_wide` is no longer in the active refresh
path; it remains only as a historical/parity reference. The case sources of
truth remain:

- `external.malaria_data_pre_2023`
- `external.malaria_data_post_2023`
