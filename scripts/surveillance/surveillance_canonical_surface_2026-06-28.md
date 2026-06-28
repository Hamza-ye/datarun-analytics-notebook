# Surveillance Canonical Surface

Date: 2026-06-28

## Decision

Move the active malaria surveillance work into one schema and one repo folder:

- DB schema: `surveillance`
- Repo folder: `scripts/surveillance`

The previous bootstrap files in `scripts/bootstrap` remain historical context and
parity documentation. New work should start from this folder.

## Design

Use refresh-built tables rather than chained materialized views.

Active refresh path:

1. `surveillance.population_villages_2026_raw`
2. `surveillance.hf_catchment_bridge`
3. `surveillance.population_village_year_base`
4. `surveillance.population_village_year`
5. `surveillance.population_ppc_hf_year`
6. `surveillance.population_hf_year`
7. `surveillance.population_district_year`
8. `surveillance.malaria_hf_period_fact`

Patch table:

- `surveillance.population_village_year_patch`

## Current Upstream Dependencies

One existing analytics MV remains an upstream staging dependency for now:

- `analytics.mv_malaria_post_pre_2023_wide`

`analytics.mv_hf_catchments_surface` has been replaced in the active refresh by
`surveillance.hf_catchment_bridge`. It remains only as a historical/parity
reference while old analytics dependents exist.

`analytics.mv_malaria_post_pre_2023_wide` is not copied into the canonical
schema yet because replacing its logic from base `external` sources is the next
source-normalization step.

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

Built in `surveillance`:

| object | type | rows |
| --- | --- | ---: |
| `population_villages_2026_raw` | table | 153,725 |
| `hf_catchment_bridge` | table | 120,982 |
| `population_village_year_base` | table | 755,937 |
| `population_village_year` | table | 755,937 |
| `population_ppc_hf_year` | table | 759,052 |
| `population_hf_year` | table | 91,567 |
| `population_district_year` | table | 1,610 |
| `malaria_hf_period_fact` | table | 468,789 |

Validation passed:

- raw row count adopted into `surveillance`.
- `hf_catchment_bridge` row parity passed against
  `analytics.mv_hf_catchments_surface`.
- no duplicate grain keys in village-year, PPC-HF-year, HF-year,
  district-year, catchment bridge, or malaria HF-period fact.
- malaria fact row count matches `analytics.mv_malaria_post_pre_2023_wide`.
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

## Next Work

1. Promote `analytics.mv_malaria_post_pre_2023_wide` logic into a
   `surveillance` source-normalized table built directly from `external`
   sources.
2. Build district-period and district-year malaria facts from
   `surveillance.malaria_hf_period_fact` and
   `surveillance.population_district_year`.
3. Build annual and weekly EPI status tables on top of the canonical facts.
