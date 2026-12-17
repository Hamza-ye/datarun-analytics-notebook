# Malaria BI metric surface build (2026-06-25)

Date: 2026-06-25

Source script:

- [`provenance/build_malaria_analytics_fact_surface.sql`](build_malaria_analytics_fact_surface.sql)

Execution command:

- `cat provenance/build_malaria_analytics_fact_surface.sql | ssh -o StrictHostKeyChecking=no nmcp@192.168.1.210 "sudo -u postgres psql -d datarun_meta -v ON_ERROR_STOP=1"`

Created materialized views in `analytics`:

- `analytics.mv_hf_facility_surface`
- `analytics.mv_malaria_case_facts_enriched`
- `analytics.mv_malaria_case_quantiles`

Validation snapshot:

- `analytics.mv_malaria_post_pre_2023_wide` rows: `468,789`
- `analytics.mv_malaria_case_facts_enriched` rows: `468,789` (1:1 with source wide)
- `analytics.mv_hf_facility_surface` rows: `13,081`
- `analytics.mv_malaria_case_facts_enriched` synthetic hf rows: `7,519` (`facility_is_synthetic`)
- `analytics.mv_malaria_case_facts_enriched` rows without catchment surface match: `165,283`
- `analytics.mv_malaria_case_facts_enriched` rows without 2022 population: `166,659`
- `analytics.mv_hf_facility_surface` district conflicts (facility mapped to >1 district): `16` rows
- `analytics.mv_malaria_case_quantiles` rows: `185,008` (includes both `facility_scope='all_rows'` and `facility_scope='matched_facilities_only'`).

Important data-quality notes:

- The metric surface is usable now for dashboards, but some outputs are intentionally tagged by quality fields:
- `facility_is_synthetic`
  - `facility_has_catchment_surface`
- `facility_pop2004`
- `facility_pop2022`
- `facility_pop_year` (computed per fact year)
  - `district_source_is_single`
  - `district_code_mismatch`
- For trusted rate metrics (per-capita/coverage), filter to:
  - `facility_has_catchment_surface = true`
- `facility_pop_year is not null`
  - and preferably `facility_is_synthetic = false` unless you explicitly want the unresolved synthetic facility stream for completeness.
- Additional merge integrity snapshot for this policy:
  - total fact rows: `468,789`
  - matched to hf catchment surface (facility-code-aligned): `303,506` (`64.74%`)
  - synthetic rows: `7,519` (all unmatched at catchment level)
  - facility mismatch check vs `hf_code`-only catchment lookup (district + `hf_code`):
    - only current surface catches: `3,383`
    - only hf_code-only catches: `4,700`
    - both: `300,123`
    - neither: `160,583`
