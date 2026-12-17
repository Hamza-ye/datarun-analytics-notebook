# Surveillance Canonical Surface

Date: 2026-06-28

Current status: this note is historical build context. It does not establish
current dashboard readiness or source metric acceptance. Use the current
contracts and [`malaria_source_semantics_profile_2026-07-05.md`](malaria_source_semantics_profile_2026-07-05.md) for the current
standing: source metric extraction is accepted, rebuilt, and validated; EPI
status remains provisional and is not a decision-facing dashboard input.
Population row counts and denominator year-range evidence in this note are also
historical. The accepted denominator range was expanded to `2018-2026` on
2026-07-07; see
[`population_denominator_range_expansion_2026-07-07.md`](population_denominator_range_expansion_2026-07-07.md).

## Decision

Move the active malaria surveillance work into one repo folder and two schemas:

- BI-facing DB schema: `surveillance`
- audit/rebuild DB schema: `surveillance_audit`
- Repo folder: `scripts/surveillance`

The previous bootstrap files in `scripts/bootstrap` remain historical context and
parity documentation. New work should start from this folder.

## Design

Use refresh-built tables rather than chained materialized views.

Active refresh path:

1. `surveillance_audit.population_villages_2026_raw`
2. `surveillance_audit.hf_catchment_bridge`
3. `surveillance_audit.malaria_post_facility_bridge`
4. `surveillance_audit.malaria_period_source`
5. `surveillance_audit.population_village_year_base`
6. `surveillance_audit.population_village_year`
7. `surveillance_audit.population_ppc_hf_year`
8. `surveillance_audit.population_hf_year`
9. `surveillance_audit.population_district_year`
10. `surveillance.malaria_hf_period_fact`
11. `surveillance.malaria_district_period_fact`
12. `surveillance.malaria_district_year_fact`
13. `surveillance.malaria_epi_district_year`
14. `surveillance.malaria_epi_district_period`

Patch table:

- `surveillance_audit.population_village_year_patch`

## Current Upstream Dependencies

`analytics.mv_hf_catchments_surface` has been replaced in the active refresh by
`surveillance_audit.hf_catchment_bridge`. It remains only as a historical/parity
reference while old analytics dependents exist.

`analytics.mv_malaria_post_pre_2023_wide` has been replaced in the active
refresh by `surveillance_audit.malaria_period_source`. It remains only as a
historical/parity reference.

## Cleanup Boundary

After the new schema validates, remove only the duplicate canonical bootstrap
objects:

- `analytics.population_village_year_patch`
- `analytics.population_village_year_canonical`
- `analytics.mv_population_village_year_effective`
- `analytics.mv_ppc_hf_population_year`
- `analytics.mv_hf_population_year`
- `analytics.mv_district_population_year`
- `analytics.mv_malaria_hf_period_facts`
- `gis.population_villages_2026_raw`

Do not drop the current upstream staging MVs yet.

## Build Result

The migration was executed and validated on 2026-06-28.

Built across `surveillance` and `surveillance_audit`:

| object | type | rows |
| --- | --- | ---: |
| `surveillance_audit.population_villages_2026_raw` | table | 153,725 |
| `surveillance_audit.hf_catchment_bridge` | table | 120,982 |
| `surveillance_audit.malaria_post_facility_bridge` | table | 207,524 |
| `surveillance_audit.malaria_period_source` | table | 479,751 |
| `surveillance_audit.population_village_year_base` | table | 755,937 |
| `surveillance_audit.population_village_year` | table | 755,937 |
| `surveillance_audit.population_ppc_hf_year` | table | 759,052 |
| `surveillance_audit.population_hf_year` | table | 91,567 |
| `surveillance_audit.population_district_year` | table | 1,610 |
| `surveillance.malaria_hf_period_fact` | table | 479,751 |
| `surveillance.malaria_district_period_fact` | table | 87,977 |
| `surveillance.malaria_district_year_fact` | table | 3,684 |
| `surveillance.malaria_epi_district_year` | table | 3,684 |
| `surveillance.malaria_epi_district_period` | table | 87,977 |

Validation passed:

- raw row count adopted into `surveillance_audit`.
- `hf_catchment_bridge` row parity passed against
  `analytics.mv_hf_catchments_surface`.
- `malaria_period_source` matches current post rows/totals in
  `external.malaria_data_post_2023` for 2024-2026.
- no duplicate grain keys in village-year, PPC-HF-year, HF-year,
  district-year, catchment bridge, or malaria HF-period fact.
- malaria fact row count matches `surveillance_audit.malaria_period_source`.
- district-period fact additive metrics reconcile to
  `surveillance.malaria_hf_period_fact`.
- district-year fact additive metrics reconcile to
  `surveillance.malaria_district_period_fact`.
- EPI status tables have one row per source district-year and district-period
  fact row.
- yearly core metric parity passed for `pos_rdt`, `pos_mic`,
  `probable_cases`, admissions, and deaths.
- population allocation reconciles exactly from PPC-HF to HF to district for
  every year `2020..2026`.
- the same validation passed again after duplicate bootstrap object cleanup.

Duplicate bootstrap objects removed from `analytics/gis`:

- `analytics.population_village_year_patch`
- `analytics.population_village_year_canonical`
- `analytics.mv_population_village_year_effective`
- `analytics.mv_ppc_hf_population_year`
- `analytics.mv_hf_population_year`
- `analytics.mv_district_population_year`
- `analytics.mv_malaria_hf_period_facts`
- `gis.population_villages_2026_raw`

## Historical Next Work

The 2026-06-28 next step was to build final BI views and datasets. That is no
longer the current next step. Source metrics are now accepted and rebuilt, and
the BI presentation boundary is defined in
[`../contracts/MALARIA_BI_PRESENTATION_CONTRACT.md`](../contracts/MALARIA_BI_PRESENTATION_CONTRACT.md). EPI/status remains a
separate provisional slice.
