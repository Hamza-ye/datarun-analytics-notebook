# Population Denominator Contract

Status: accepted.

This contract defines catchment/PPC population denominator construction for
malaria surveillance facts.

Current denominator year range:

```text
2020-2026
```

Case rows outside this denominator range are preserved, but they are not
denominator-qualified for rates.

## Catchment Bridge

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

Rules:

- `surveillance_audit.hf_catchment_bridge` is one row per `catchment_id`.
- HF resolution uses `hf_code_link -> dims.dim_health_facilities.hf_code`.
- There is no fallback to `dims.hfs_catchments.hf_code`.
- Catchment bridge rows with `ppc_code = '0'` are retained in the bridge as
  source evidence but are excluded from the population-year base as invalid PPC
  placeholders.
- Unresolved catchment HFs are retained as:
  - `facility_code_resolved = 'UNRESOLVED_HF_' || catchment_id`
  - `facility_code_source = 'unresolved'`
  - `facility_match_ok = false`

## Population Source Priority

1. Active manual patch in `surveillance_audit.population_village_year_patch`.
2. Valid customer CSV population for `ppc_code + year`.
3. 2004/2022 population anchors from dimensions using CAGR.
4. Missing or unusable denominator if no source qualifies.

Anchor fallback preference:

1. `dims.m_villages_locations.location_pop2004/location_pop2022`
2. `dims.hfs_catchments.pop2004/pop2022`

## Allocation Policy

- PPC/catchment population can map to more than one HF.
- PPC population is allocated equally across distinct HFs for that PPC.
- The allocation is materialized in
  `surveillance_audit.population_ppc_hf_year`.
- `surveillance_audit.population_hf_year` is an allocated HF-year denominator
  surface.
- `population_hf_year` is not evidence that each case belongs to a catchment.

## Fact Attachment

`surveillance.malaria_hf_period_fact` joins case rows to denominator rows by:

```text
hf_code + year
```

Case rows are preserved when denominator is missing. Missing, partial,
shared-PPC, and synthetic-facility conditions are exposed through quality flags.

Population quality flags surface these conditions:

| condition | expected handling |
| --- | --- |
| valid CSV single PPC/year | use CSV population |
| duplicate valid CSV PPC/year | sum duplicate rows and flag `CSV_DUPLICATE_PPC_AGGREGATED` |
| missing, invalid, or sentinel CSV | fallback to 2004/2022 anchor CAGR when anchors qualify |
| approved manual override | patch replaces canonical value |
| PPC belongs to multiple HFs | split equally and flag shared PPC allocation |
| missing denominator | preserve case rows and expose denominator quality flags |

## Evidence

Current profiling evidence is documented in:

- [../provenance/population_denominator_profile_2026-07-05.md](../provenance/population_denominator_profile_2026-07-05.md)
