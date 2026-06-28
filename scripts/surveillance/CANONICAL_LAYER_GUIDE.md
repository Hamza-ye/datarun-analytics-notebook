# Canonical Layer Guide

Date: 2026-06-29

Purpose: separate BI-facing analytical tables in `surveillance` from
source-normalized, denominator, audit, and QA tables in `surveillance_audit`.
This guide also shows qualified join keys, cardinality, and every place where
fallback, synthetic keys, or population allocation are used.

## Layer Classification

### BI-Facing Analytical Layer

These are the surface tables in `surveillance`.

| table | grain | primary keys for joins | role |
| --- | --- | --- | --- |
| `surveillance.malaria_hf_period_fact` | `period_type + year + week + hf_code` | `hf_code`, `year` | Durable readable HF-period analytical base. Source for district aggregate marts. |
| `surveillance.malaria_district_period_fact` | `period_type + year + week + district_code` | `district_code`, `year` | District-period aggregate mart with readable metric names. |
| `surveillance.malaria_district_year_fact` | `year + district_code` | `district_code`, `year` | Annual district aggregate mart for summaries and EPI/status input. |
| `surveillance.malaria_epi_district_year` | `year + district_code` | `district_code`, `year` | Annual district EPI status from district-year fact. |
| `surveillance.malaria_epi_district_period` | `period_type + year + period_number + district_code` | `district_code`, `year`, `period_type`, `period_number` | Period district EPI status from district-period fact. |

Remaining:

- final thin BI views/datasets

### Denominator Support Layer

These are rebuild support tables in `surveillance_audit`. They feed facts and
support denominator QA; they are not primary BI-facing surfaces.

| table | grain | purpose |
| --- | --- | --- |
| `surveillance_audit.population_village_year_base` | `ppc_code + year` | unpatched PPC/year population candidate. |
| `surveillance_audit.population_village_year` | `ppc_code + year` | effective PPC/year population after active patches. |
| `surveillance_audit.population_ppc_hf_year` | `ppc_code + hf_code + year` | allocated PPC population to HF/year. |
| `surveillance_audit.population_hf_year` | `hf_code + year` | HF denominator table used by HF-period fact. |
| `surveillance_audit.population_district_year` | `district_code_nmcp + year` | district denominator table used by district facts. |

### Source-Normalized Transformation Layer

These are canonical transformations from raw/source schemas. They are durable
inputs to facts, but they are not final dashboard tables.

| table | grain | purpose |
| --- | --- | --- |
| `surveillance_audit.hf_catchment_bridge` | `catchment_id` | HF/PPC catchment bridge from `dims.hfs_catchments`. |
| `surveillance_audit.malaria_period_source` | `period_type + year + week + hf_code` | normalized malaria case source from external pre/post tables. |
| `surveillance_audit.malaria_post_facility_bridge` | `disease_id` | post-2023 facility/district resolver. |

### Raw, Patch, Audit, And QA Layer

These should not be used as final dashboard facts.

| table | role |
| --- | --- |
| `surveillance_audit.population_villages_2026_raw` | raw customer CSV landing table; source values intentionally kept as text. |
| `surveillance_audit.population_village_year_patch` | approved manual PPC/year population overrides. |
| `surveillance_audit.malaria_post_unmatched_rows` | post rows assigned synthetic facility keys. |
| `surveillance_audit.malaria_post_unmatched_district_summary` | unmatched post rows by source district. |
| `surveillance_audit.malaria_post_synthetic_facility_surface` | synthetic post facility summary and case burden. |

## Current Shape

```mermaid
flowchart LR
  subgraph Source_Tables
    PRE[external.malaria_data_pre_2023]
    POST[external.malaria_data_post_2023]
    HF[dims.dim_health_facilities]
    DIST[dims.district_codes_mapping]
    CATCH[dims.hfs_catchments]
    VILL[dims.m_villages_locations]
    CSV[surveillance_audit.population_villages_2026_raw]
  end

  subgraph Canonical_Transforms
    POST_BRIDGE[surveillance_audit.malaria_post_facility_bridge]
    MAL_SRC[surveillance_audit.malaria_period_source]
    CATCH_BRIDGE[surveillance_audit.hf_catchment_bridge]
    POP_BASE[surveillance_audit.population_village_year_base]
    POP_YEAR[surveillance_audit.population_village_year]
    PPC_HF[surveillance_audit.population_ppc_hf_year]
  end

  subgraph Denominator_Support
    HF_POP[surveillance_audit.population_hf_year]
    DIST_POP[surveillance_audit.population_district_year]
  end

  subgraph BI_Facing_Analytical_Surface
    HF_FACT[surveillance.malaria_hf_period_fact]
    DIST_FACT[surveillance.malaria_district_period_fact]
    DIST_YEAR[surveillance.malaria_district_year_fact]
    EPI_YEAR[surveillance.malaria_epi_district_year]
    EPI_PERIOD[surveillance.malaria_epi_district_period]
  end

  POST --> POST_BRIDGE
  HF --> POST_BRIDGE
  DIST --> POST_BRIDGE
  PRE --> MAL_SRC
  POST --> MAL_SRC
  POST_BRIDGE --> MAL_SRC

  CATCH --> CATCH_BRIDGE
  HF --> CATCH_BRIDGE
  DIST --> CATCH_BRIDGE
  VILL --> CATCH_BRIDGE

  CSV --> POP_BASE
  VILL --> POP_BASE
  CATCH --> POP_BASE
  POP_BASE --> POP_YEAR
  POP_YEAR --> PPC_HF
  CATCH_BRIDGE --> PPC_HF
  PPC_HF --> HF_POP
  HF_POP --> DIST_POP

  MAL_SRC --> HF_FACT
  HF_POP --> HF_FACT
  HF_FACT --> DIST_FACT
  DIST_POP --> DIST_FACT
  DIST_FACT --> DIST_YEAR
  DIST_YEAR --> EPI_YEAR
  DIST_FACT --> EPI_PERIOD
```

## Qualified Joins And Cardinality

### Catchment Bridge

```mermaid
erDiagram
  HFS_CATCHMENTS ||--|| HF_CATCHMENT_BRIDGE : "catchment_id"
  HFS_CATCHMENTS }o--o| DIM_HEALTH_FACILITIES : "hf_code_link -> hf_code"
  HFS_CATCHMENTS }o--o| DISTRICT_CODES_MAPPING : "district_id_nmcp -> district_code_nmcp"
  HFS_CATCHMENTS }o--o| M_VILLAGES_LOCATIONS : "ppc_code -> location_ppc_code"
  HF_CATCHMENT_BRIDGE }o--o{ POPULATION_PPC_HF_YEAR : "ppc_code + facility_code_resolved"
```

Use these joins:

| from | to | join |
| --- | --- | --- |
| `dims.hfs_catchments` | `surveillance_audit.hf_catchment_bridge` | `catchment_id` |
| `dims.hfs_catchments` | `dims.dim_health_facilities` | `hf_code_link::text = hf_code::text` |
| `dims.hfs_catchments` | `dims.district_codes_mapping` | `district_id_nmcp::text = district_code_nmcp::text` |
| `dims.hfs_catchments` | `dims.m_villages_locations` | `ppc_code::text = location_ppc_code::text` |

Important policy:

- We use `hf_code_link -> dim_health_facilities.hf_code`.
- We do not fallback to `dims.hfs_catchments.hf_code`.
- If the facility does not resolve, the catchment row is retained with a
  synthetic key:
  - `facility_code_resolved = 'UNRESOLVED_HF_' || catchment_id`
  - `facility_code_source = 'unresolved'`
  - `facility_match_ok = false`

### Population Spine And Allocation

```mermaid
erDiagram
  POPULATION_RAW }o--o| POPULATION_VILLAGE_YEAR_BASE : "ppc_code"
  M_VILLAGES_LOCATIONS }o--o| POPULATION_VILLAGE_YEAR_BASE : "location_ppc_code -> ppc_code"
  HFS_CATCHMENTS }o--o| POPULATION_VILLAGE_YEAR_BASE : "ppc_code"
  POPULATION_VILLAGE_YEAR_BASE ||--o| POPULATION_VILLAGE_YEAR : "ppc_code + year"
  POPULATION_VILLAGE_YEAR_PATCH }o--o| POPULATION_VILLAGE_YEAR : "ppc_code + year"
  POPULATION_VILLAGE_YEAR ||--o{ POPULATION_PPC_HF_YEAR : "ppc_code + year"
  HF_CATCHMENT_BRIDGE ||--o{ POPULATION_PPC_HF_YEAR : "ppc_code + hf_code"
  POPULATION_PPC_HF_YEAR }o--|| POPULATION_HF_YEAR : "hf_code + year"
  POPULATION_HF_YEAR }o--|| POPULATION_DISTRICT_YEAR : "district_code_nmcp + year"
```

Population source priority:

1. Active manual patch in `surveillance_audit.population_village_year_patch`.
2. Valid customer CSV population for `ppc_code + year`.
3. Fallback to 2004/2022 anchor population from dimensions using CAGR.
4. Missing/unusable denominator if no source qualifies.

Where population fallback happens:

| situation | behavior | visible columns |
| --- | --- | --- |
| Valid CSV single PPC/year | use CSV population | `population_source`, `population_method`, `quality_flag` |
| Valid duplicate CSV PPC/year | sum duplicate rows | `quality_flag = CSV_DUPLICATE_PPC_AGGREGATED` |
| CSV missing/invalid/sentinel | fallback to 2004/2022 anchor CAGR | `population_method`, `quality_flag` |
| Approved manual override | patch replaces canonical value | `is_patched`, `PATCHED` |
| PPC belongs to multiple HFs | split equally across distinct HFs | `allocation_method = equal_split_shared_ppc` |

Anchor fallback preference:

1. `dims.m_villages_locations.location_pop2004/location_pop2022`
2. `dims.hfs_catchments.pop2004/pop2022`

### Malaria Period Source

```mermaid
erDiagram
  MALARIA_PRE }o--|| DISTRICT_CODES_MAPPING : "district_id_nmcp -> district_code_nmcp"
  MALARIA_PRE }o--|| DIM_HEALTH_FACILITIES : "hf_code_link -> hf_code"
  MALARIA_PRE }o--|| M_DATA_CLASSES : "class_name_short -> data_class_category"

  MALARIA_POST ||--|| MALARIA_POST_FACILITY_BRIDGE : "disease_id"
  MALARIA_POST }o--o| DIM_HEALTH_FACILITIES : "hf_code -> hf_code_eidews"
  MALARIA_POST }o--o| DISTRICT_CODES_MAPPING : "dis_code -> district_code_heram_who_"

  MALARIA_POST_FACILITY_BRIDGE ||--|| MALARIA_PERIOD_SOURCE : "disease_id"
```

Use these joins:

| source | target | join | behavior |
| --- | --- | --- | --- |
| `external.malaria_data_pre_2023` | `dims.district_codes_mapping` | `district_id_nmcp::text = district_code_nmcp::text` | inner join |
| `external.malaria_data_pre_2023` | `dims.dim_health_facilities` | `hf_code_link::text = hf_code::text` | inner join |
| `external.malaria_data_pre_2023` | `external.m_data_classes` | `class_name_short = data_class_category` | inner join |
| `external.malaria_data_post_2023` | `dims.dim_health_facilities` | `hf_code::text = hf_code_eidews::text` | left join |
| `external.malaria_data_post_2023` | `dims.district_codes_mapping` | `dis_code::text = district_code_heram_who_::text` | left join |
| `external.malaria_data_post_2023` | `surveillance_audit.malaria_post_facility_bridge` | `disease_id` | one row per source row |

Important policy:

- Pre-2023 rows use inner joins. Unmapped pre rows do not enter the normalized
  period source.
- Post-2023 rows are retained. If facility mapping fails, a deterministic
  synthetic HF key is generated.
- Post district mapping uses `dis_code -> district_code_heram_who_`; unresolved
  districts get deterministic synthetic district keys.
- No fallback from post `hf_code` to `hf_code_mapped` is used.

### HF-Period Fact

```mermaid
erDiagram
  MALARIA_PERIOD_SOURCE ||--|| MALARIA_HF_PERIOD_FACT : "period_type + year + week + hf_code"
  POPULATION_HF_YEAR ||--o{ MALARIA_HF_PERIOD_FACT : "hf_code + year"
```

Qualified joins:

| from | to | join |
| --- | --- | --- |
| `surveillance_audit.malaria_period_source` | `surveillance.malaria_hf_period_fact` | same grain carried forward |
| `surveillance_audit.population_hf_year` | `surveillance.malaria_hf_period_fact` | `hf_code + year` |

Policy:

- Case rows are preserved even when denominator is missing.
- Missing/partial denominator is exposed with quality flags instead of silently
  dropping rows.
- Uses readable metric names, not raw source abbreviations.
- Keeps additive numerators and denominators for dynamic BI metrics.
- Does not add hardcoded scaled incidence columns such as `per_1k`, `per_10k`,
  `per_100k`, or `per_capita`.
- Public-facing rates should be calculated with ratio-of-sums metrics in
  Superset or thin BI views.
- This is the durable low-grain analytical base for new marts.

### District-Period Fact

```mermaid
erDiagram
  MALARIA_HF_PERIOD_FACT }o--|| MALARIA_DISTRICT_PERIOD_FACT : "period_type + year + week + district_code"
  POPULATION_DISTRICT_YEAR ||--o{ MALARIA_DISTRICT_PERIOD_FACT : "district_code_nmcp + year"
```

Qualified joins:

| from | to | join |
| --- | --- | --- |
| `surveillance.malaria_hf_period_fact` | `surveillance.malaria_district_period_fact` | aggregate by `period_type + year + week + district_code` |
| `surveillance_audit.population_district_year` | `surveillance.malaria_district_period_fact` | `district_code_nmcp = district_code` and `year` |

Policy:

- Uses readable metric names, not raw source abbreviations.
- Carries additive numerators and denominators.
- Keeps denominator quality rollups visible at district-period grain.
- This is an aggregate mart, not the source of truth.

### District-Year Fact

```mermaid
erDiagram
  MALARIA_DISTRICT_PERIOD_FACT }o--|| MALARIA_DISTRICT_YEAR_FACT : "year + district_code"
```

Qualified joins:

| from | to | join |
| --- | --- | --- |
| `surveillance.malaria_district_period_fact` | `surveillance.malaria_district_year_fact` | aggregate by `year + district_code` |

Policy:

- Aggregates additive case/testing numerators across all periods in a
  district-year.
- Carries one annual district population denominator; it does not sum
  population across periods.
- Recalculates annual rates from annual totals.
- Keeps period coverage fields such as first/last week or month so incomplete
  years remain visible.
- This is an aggregate mart, not the source of truth.

### EPI Status Tables

```mermaid
erDiagram
  MALARIA_DISTRICT_YEAR_FACT ||--|| MALARIA_EPI_DISTRICT_YEAR : "year + district_code"
  MALARIA_DISTRICT_PERIOD_FACT ||--|| MALARIA_EPI_DISTRICT_PERIOD : "period_type + year + period_number + district_code"
```

Qualified joins:

| from | to | join |
| --- | --- | --- |
| `surveillance.malaria_district_year_fact` | `surveillance.malaria_epi_district_year` | `year + district_code` |
| `surveillance.malaria_district_period_fact` | `surveillance.malaria_epi_district_period` | `period_type + year + week = period_number + district_code` |

Period policy:

- In the malaria source, 2011-2016 records are monthly and post-2016 records
  are weekly.
- `surveillance.malaria_district_period_fact.week` is the inherited source
  period number. For `period_type = 'M'`, it is month number. For
  `period_type = 'W'`, it is week number.
- `surveillance.malaria_epi_district_period` exposes this as `period_number`
  to avoid implying that monthly rows are weekly rows.
- Annual EPI status uses `monthly_period_count` and `weekly_period_count` only
  as coverage fields. They do not change weekly rows into monthly rows.

Status policy:

- Annual and period status tables use rolling prior 5-year district baselines.
- A status needs at least 3 usable historical observations.
- Annual status does not classify incomplete annual coverage as normal, alert,
  or epidemic.
- YTD/current-year status is not a physical canonical table now.

## Quality And Classification Columns

### Facility / Mapping Quality

| column | table | meaning |
| --- | --- | --- |
| `facility_code_source` | `hf_catchment_bridge` | `hf_code_link` or `unresolved`. |
| `facility_match_ok` | `hf_catchment_bridge` | catchment HF resolved to facility dimension. |
| `is_synthetic` | `malaria_post_facility_bridge` | post row uses synthetic HF key. |
| `facility_is_synthetic` | `malaria_hf_period_fact` | fact row HF key is synthetic. |
| `case_population_district_mismatch` | `malaria_hf_period_fact` | case district and population district differ. |

### Population Quality

| column | table | meaning |
| --- | --- | --- |
| `population_source` | population tables | `customer_csv_2026`, `dims_population_anchor`, or `patch`. |
| `population_method` | population tables | exact method: CSV, CAGR fallback, or patch. |
| `quality_flag` | `population_village_year*` | source quality classification for PPC/year population. |
| `use_in_denominator` | population tables | whether the value can be used as a denominator. |
| `is_patched` | `population_village_year` | active manual patch applied. |
| `allocation_method` | `population_ppc_hf_year` | `single_hf_ppc` or `equal_split_shared_ppc`. |
| `has_shared_ppc_allocation` | population aggregates and fact | denominator includes split PPCs. |
| `has_missing_population` | population aggregates and fact | at least one member lacks usable population. |
| `population_quality_flag` | population aggregate tables | rolled-up denominator quality. |
| `fact_population_quality_flag` | `malaria_hf_period_fact` | dashboard-facing denominator quality class. |

## Where Fallbacks Are Used

| area | fallback/synthetic behavior |
| --- | --- |
| Catchment HF resolution | unresolved `hf_code_link` becomes `UNRESOLVED_HF_<catchment_id>`; no fallback to catchment `hf_code`. |
| Post malaria HF resolution | unresolved `post.hf_code -> hf_code_eidews` becomes deterministic `UNRESOLVED_<district>_<hf>_<name>`. |
| Post malaria district resolution | unresolved `post.dis_code` becomes `UNRESOLVED_DH_<dis_code>`. |
| Population CSV duplicates | valid duplicate PPC/year rows are summed and flagged. |
| Population missing/invalid CSV | fallback to 2004/2022 anchor population with CAGR. |
| Manual population correction | active patch overrides canonical value. |
| Shared PPC to multiple HFs | PPC population is split equally across distinct HFs. |
| Missing denominator | case row retained; denominator fields/quality flags explain issue. |

## What To Use For New Joins

| task | join keys |
| --- | --- |
| Case fact to HF population | `hf_code + year` |
| District fact to district population | `district_code + year` to `district_code_nmcp + year` |
| Annual district fact to period drilldown | `year + district_code` |
| PPC population to HF allocation | `ppc_code + year`, then `ppc_code + hf_code` |
| Post source row to facility bridge | `disease_id` |
| Catchment bridge to facility/cases | `facility_code_resolved = hf_code` |

Avoid in new canonical work:

- old `analytics` MVs as active inputs.
- post `hf_code -> hf_code_mapped` fallback.
- catchment `hf_code` as fallback when `hf_code_link` fails.
- summing or averaging row-level rates for final dashboard KPIs.
