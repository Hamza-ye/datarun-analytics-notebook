# Population Denominator Contract

Status: accepted.

This contract defines catchment/PPC population denominator construction for
malaria surveillance facts.

Current denominator year range:

```text
2018-2026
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
2. 2004/2022 population anchors from dimensions using CAGR.
3. Missing or unusable denominator if no approved source qualifies.

The 2020-2026 customer CSV remains imported as raw evidence in
`surveillance_audit.population_villages_2026_raw`, but it is not accepted as an
automatic denominator authority. Parsed CSV fields may be used for QA and
review; they become denominator authority only through an approved manual patch
or a future contract change.

Years before the CSV range, currently 2018-2019, are denominator-eligible only
through the accepted 2004/2022 population anchors and CAGR method, or through an
approved manual patch. They must not be treated as CSV-derived years.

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
| valid CSV single PPC/year | retain as raw evidence; do not use automatically as denominator |
| duplicate valid CSV PPC/year | retain as raw evidence; do not use automatically as denominator |
| missing, invalid, or sentinel CSV | retain as raw evidence; denominator still comes from anchors or patch |
| approved manual override | patch replaces baseline value |
| PPC belongs to multiple HFs | split equally and flag shared PPC allocation |
| missing denominator | preserve case rows and expose denominator quality flags |

HF-year and district-year denominator owners expose coverage fields:

- `ppc_population_coverage_fraction`
- `denominator_coverage_threshold`
- `denominator_coverage_status`
- `denominator_coverage_meets_threshold`

Current accepted threshold:

```text
>= 0.95 PPC population coverage
```

Rows at or above the threshold may be denominator-eligible with warning. Rows
below the threshold remain counts-only for population-based rates and signals.

## Staff QA Surfaces

The refresh also builds staff-facing QA surfaces:

- `surveillance_audit.reporting_hf_scope_status`
- `surveillance_audit.reporting_hf_catchment_status`

These tables preserve reporting continuity, effective scope evidence, missing
catchment status, and code-system evidence such as `hf_code` matches. A
`hf_code` match is QA evidence only; it is not a fallback denominator join.

## Evidence

Current profiling evidence is documented in:

- [../provenance/population_denominator_profile_2026-07-05.md](../provenance/population_denominator_profile_2026-07-05.md)
