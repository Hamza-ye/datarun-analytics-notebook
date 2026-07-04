# Canonical Layer Guide

Purpose: document surveillance layers, grains, joins, synthetic key rules,
denominator allocation, and current BI readiness.

Core boundary: malaria cases are HF-period records. Catchments and PPCs build
population denominators; they do not create a direct case-to-catchment event
grain.

## Layer Classification

### BI-Facing Analytical Layer

Tables in `surveillance` are analytical surfaces. Case and district facts have
checked source metrics and a BI presentation boundary in `SURFACE_GUIDE.md`.
EPI status surfaces remain provisional threshold candidates.

| table | grain | primary join keys | role |
| --- | --- | --- | --- |
| `surveillance.malaria_hf_period_fact` | `period_type + year + week + hf_code` | `hf_code`, `year` | Low-grain analytical case fact. Source metric extraction is rebuilt and validated; use under the BI presentation boundary. |
| `surveillance.malaria_district_period_fact` | `period_type + year + week + district_code` | `district_code`, `year` | District-period aggregate mart. Source metric extraction is rebuilt and validated; use under the BI presentation boundary. |
| `surveillance.malaria_district_year_fact` | `year + district_code` | `district_code`, `year` | Annual district aggregate mart. Source metric extraction is rebuilt and validated; use under the BI presentation boundary. |
| `surveillance.malaria_epi_district_year` | `year + district_code` | `district_code`, `year` | Provisional annual district EPI status mart. Not decision-facing yet. |
| `surveillance.malaria_epi_district_period` | `period_type + year + period_number + district_code` | `district_code`, `year`, `period_type`, `period_number` | Provisional period district EPI status mart. Not decision-facing yet. |

### Audit, Source, And Denominator Layer

Tables in `surveillance_audit` are rebuild inputs, denominator supports, and QA
surfaces. They are not default dashboard datasets.

| table | grain | purpose |
| --- | --- | --- |
| `surveillance_audit.hf_catchment_bridge` | `catchment_id` | catchment/PPC/HF bridge for denominator construction. |
| `surveillance_audit.malaria_post_facility_bridge` | `disease_id` | post-2023 facility and district resolver. |
| `surveillance_audit.malaria_period_source` | `period_type + year + week + hf_code` | source-normalized pre/post case substrate. |
| `surveillance_audit.population_villages_2026_raw` | raw CSV row | raw customer population landing table. |
| `surveillance_audit.population_village_year_patch` | `ppc_code + year` | approved population overrides. |
| `surveillance_audit.population_village_year_base` | `ppc_code + year` | unpatched PPC-year population candidate. |
| `surveillance_audit.population_village_year` | `ppc_code + year` | effective patched PPC-year population. |
| `surveillance_audit.population_ppc_hf_year` | `ppc_code + hf_code + year` | PPC-to-HF allocated population. |
| `surveillance_audit.population_hf_year` | `hf_code + year` | allocated HF-year denominator. |
| `surveillance_audit.population_district_year` | `district_code_nmcp + year` | district-year denominator. |
| `surveillance_audit.malaria_post_unmatched_rows` | source row | unresolved post rows retained with synthetic facility keys. |
| `surveillance_audit.malaria_post_unmatched_district_summary` | source district | unresolved post row summary. |
| `surveillance_audit.malaria_post_synthetic_facility_surface` | synthetic facility | synthetic facility burden summary. |

## Source Contracts

### Malaria Cases

Case sources:

- `external.malaria_data_pre_2023`
- `external.malaria_data_post_2023`

Normalized case substrate:

- `surveillance_audit.malaria_period_source`

Pre-2023 joins:

| source | target | join | behavior |
| --- | --- | --- | --- |
| `external.malaria_data_pre_2023` | `dims.district_codes_mapping` | `district_id_nmcp::text = district_code_nmcp::text` | inner join |
| `external.malaria_data_pre_2023` | `dims.dim_health_facilities` | `hf_code_link::text = hf_code::text` | inner join |
| `external.malaria_data_pre_2023` | `external.m_data_classes` | `class_name_short = data_class_category` | inner join |

Post-2023 joins:

| source | target | join | behavior |
| --- | --- | --- | --- |
| `external.malaria_data_post_2023` | `dims.dim_health_facilities` | `hf_code::text = hf_code_eidews::text` | left join |
| `external.malaria_data_post_2023` | `dims.district_codes_mapping` | `dis_code::text = district_code_heram_who_::text` | left join |
| `external.malaria_data_post_2023` | `surveillance_audit.malaria_post_facility_bridge` | `disease_id` | one row per source row |

Policy:

- Pre-2023 rows use inner joins. Unmapped pre rows do not enter the normalized
  source.
- Post-2023 rows are retained. Unresolved facilities receive deterministic
  synthetic HF keys.
- Post district mapping uses `dis_code -> district_code_heram_who_`; unresolved
  districts receive deterministic synthetic district keys.
- No fallback from post `hf_code` to `hf_code_mapped` is used.
- Raw abbreviations stay in `surveillance_audit.malaria_period_source`.
  BI-facing facts expose readable metric names.
- The accepted core metric extraction rule follows the source shape:
  - `2011-2016`: monthly pre rows, aggregate age classes `2` and `5`.
  - `2017`: weekly transition exception, class `9` only. Carry confirmed
    burden from `pf + pv + mic_mix`; do not infer RDT, microscopy, tested,
    age, sex, or diagnostic subgroup fields for this year.
  - `2018-2021`: weekly pre rows, aggregate age classes `2` and `5`.
  - `2022`: weekly pre rows, split sex/age classes `1`, `3`, `4`, and `6`.
  - `2024` onward: post rows, top-level diagnostic-positive fields for core
    positives and sex/age detail fields for examined totals unless a later
    accepted source rule supersedes this.
- Female-total and pregnant measures are subgroup measures. They remain visible
  as subgroup fields and are not added to core totals.
- Current evidence is in
  `provenance/malaria_source_semantics_profile_2026-07-05.md`.
- The accepted source metric rule is encoded, rebuilt, and validated in the
  source, HF fact, and district aggregate marts.
- Use the BI presentation boundary in `SURFACE_GUIDE.md` for dashboard exposure.
- Missing source years and missing imported weeks are source-availability gaps,
  not zero disease activity.

Period semantics:

- 2011-2016 pre rows are monthly and use `period_type = 'M'`.
- 2017 onward pre rows are weekly and use `period_type = 'W'`.
- Post rows are weekly and use `period_type = 'W'`.
- In inherited period fields, `week` stores month number for monthly rows and
  week number for weekly rows.

### HF Catchments

Catchment source:

- `dims.hfs_catchments`

Normalized bridge:

- `surveillance_audit.hf_catchment_bridge`

Bridge joins:

| source | target | join |
| --- | --- | --- |
| `dims.hfs_catchments` | `surveillance_audit.hf_catchment_bridge` | `catchment_id` |
| `dims.hfs_catchments` | `dims.dim_health_facilities` | `hf_code_link::text = hf_code::text` |
| `dims.hfs_catchments` | `dims.district_codes_mapping` | `district_id_nmcp::text = district_code_nmcp::text` |
| `dims.hfs_catchments` | `dims.m_villages_locations` | `ppc_code::text = location_ppc_code::text` |

Policy:

- `surveillance_audit.hf_catchment_bridge` is one row per `catchment_id`.
- HF resolution uses `hf_code_link -> dims.dim_health_facilities.hf_code`.
- There is no fallback to `dims.hfs_catchments.hf_code`.
- Unresolved catchment HFs are retained as:
  - `facility_code_resolved = 'UNRESOLVED_HF_' || catchment_id`
  - `facility_code_source = 'unresolved'`
  - `facility_match_ok = false`

## Denominator Contract

Population source priority:

1. Active manual patch in `surveillance_audit.population_village_year_patch`.
2. Valid customer CSV population for `ppc_code + year`.
3. 2004/2022 population anchors from dimensions using CAGR.
4. Missing or unusable denominator if no source qualifies.

Anchor fallback preference:

1. `dims.m_villages_locations.location_pop2004/location_pop2022`
2. `dims.hfs_catchments.pop2004/pop2022`

Allocation policy:

- PPC/catchment population can map to more than one HF.
- PPC population is allocated equally across distinct HFs for that PPC.
- The allocation is materialized in
  `surveillance_audit.population_ppc_hf_year`.
- `surveillance_audit.population_hf_year` is an allocated HF-year denominator
  surface.
- `population_hf_year` is not evidence that each case belongs to a catchment.

Population quality flags surface these conditions:

| condition | expected handling |
| --- | --- |
| valid CSV single PPC/year | use CSV population |
| duplicate valid CSV PPC/year | sum duplicate rows and flag `CSV_DUPLICATE_PPC_AGGREGATED` |
| missing, invalid, or sentinel CSV | fallback to 2004/2022 anchor CAGR when anchors qualify |
| approved manual override | patch replaces canonical value |
| PPC belongs to multiple HFs | split equally and flag shared PPC allocation |
| missing denominator | preserve case rows and expose denominator quality flags |

## Fact Contracts

### HF-Period Fact

`surveillance.malaria_hf_period_fact` is built from:

- `surveillance_audit.malaria_period_source`
- `surveillance_audit.population_hf_year`

Joins:

| from | to | join |
| --- | --- | --- |
| `surveillance_audit.malaria_period_source` | `surveillance.malaria_hf_period_fact` | source grain carried forward |
| `surveillance_audit.population_hf_year` | `surveillance.malaria_hf_period_fact` | `hf_code + year` |

Policy:

- Grain is `period_type + year + week + hf_code`.
- Case rows are preserved even when denominator is missing.
- Missing, partial, shared-PPC, and synthetic-facility denominator conditions
  are exposed through quality flags.
- The fact keeps additive numerators and denominators for BI metrics.
- It does not add scaled incidence columns such as `per_1k`, `per_10k`,
  `per_100k`, or `per_capita`.
- Synthetic post facilities carry observed case counts, but they are not normal
  facility entities and are not eligible for HF denominator or HF-rate metrics.

### District Aggregate Marts

`surveillance.malaria_district_period_fact` is built from:

- `surveillance.malaria_hf_period_fact`
- `surveillance_audit.population_district_year`

Its grain is:

```text
period_type + year + week + district_code
```

`surveillance.malaria_district_year_fact` is built from:

- `surveillance.malaria_district_period_fact`

Its grain is:

```text
year + district_code
```

Policy:

- District facts are aggregate marts, not the low-grain case base.
- Annual district population is carried once per district-year; it is not
  summed across periods.
- District facts keep period coverage and denominator quality fields.
- District facts keep `synthetic_facility_rows` so dashboards can annotate or
  filter rows that contain unresolved post facility burden.
- Current SQL includes transitional calculated rate and ratio columns for
  compatibility and QA. Public dashboard KPIs should prefer named
  ratio-of-sums metrics from additive fields.

### EPI Status Marts

EPI tables are derived status marts. They are current evidence objects, not an
accepted EPI presentation contract:

| table | source | grain |
| --- | --- | --- |
| `surveillance.malaria_epi_district_year` | `surveillance.malaria_district_year_fact` | `year + district_code` |
| `surveillance.malaria_epi_district_period` | `surveillance.malaria_district_period_fact` | `period_type + year + period_number + district_code` |

Policy:

- `period_number` is month number for `period_type = 'M'` and week number for
  `period_type = 'W'`.
- Annual and period status tables use rolling prior 5-year district baselines.
- A status needs at least 3 usable historical observations.
- Annual status does not classify incomplete annual coverage as normal, alert,
  or epidemic.
- YTD/current-year status is not a physical canonical table now.
- Source metrics feeding these tables are repaired, rebuilt, and validated.
- EPI status is provisional and disabled for decision-facing dashboard use until
  the EPI method and presentation authority are accepted.
- The current BI/EPI modeling boundary treats the first dashboard as routine
  malaria control and burden monitoring, not an elimination-stage case/foci
  workflow. This boundary is supported by the current repo burden profile and
  public WHO malaria-free certification evidence, but it is not a permanent
  national policy declaration.
- If subnational pre-elimination or elimination workflows are later accepted,
  model them as a separate EPI slice. Do not use that future slice to reshape
  the current HF-period case fact, district aggregate marts, or first BI
  presentation boundary.
- Current status labels such as `ALERT` and `EPIDEMIC` are implementation
  outputs of the candidate rolling-baseline method. They are not official public
  dashboard labels until the EPI contract accepts them.

## Joins To Use

| task | join keys |
| --- | --- |
| Case fact to HF population | `hf_code + year` |
| District fact to district population | `district_code + year` to `district_code_nmcp + year` |
| Annual district fact to period drilldown | `year + district_code` |
| PPC population to HF allocation | `ppc_code + year`, then `ppc_code + hf_code` |
| Post source row to facility bridge | `disease_id` |
| Catchment bridge to denominator allocation | `ppc_code + facility_code_resolved` |

Avoid in new canonical work:

- old `analytics` materialized views as active inputs.
- post `hf_code -> hf_code_mapped` fallback.
- catchment `hf_code` fallback when `hf_code_link` fails.
- treating `population_hf_year` as proof of case-to-catchment assignment.
- summing or averaging row-level rates for final dashboard KPIs.
