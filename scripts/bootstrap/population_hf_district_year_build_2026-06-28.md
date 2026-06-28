# HF And District Population-Year Build

Date: 2026-06-28

Purpose:

- aggregate the effective PPC/year population layer into HF/year and district/year denominators.
- avoid double-counting PPCs that are linked to multiple HFs.
- preserve allocation quality flags for later dashboard confidence and denominator QA.

## Built DB Objects

PPC-to-HF allocation MV:

- `analytics.mv_ppc_hf_population_year`

HF/year population MV:

- `analytics.mv_hf_population_year`

District/year population MV:

- `analytics.mv_district_population_year`

Scripts:

- [build_population_hf_district_year.sql](/home/hamza/datarun_analytics/scripts/bootstrap/build_population_hf_district_year.sql)
- [check_population_hf_district_year.sql](/home/hamza/datarun_analytics/scripts/bootstrap/check_population_hf_district_year.sql)

## Allocation Policy

PPC population source:

- `analytics.mv_population_village_year_effective`

PPC-to-HF source:

- `analytics.mv_hf_catchments_surface`

Rules:

- if a PPC maps to one resolved HF, allocate 100% of PPC population to that HF.
- if a PPC maps to multiple resolved HFs, split equally across distinct HFs.
- mark shared PPC allocations with `allocation_method='equal_split_shared_ppc'`.
- carry missing denominator rows into quality counts but do not include them in population totals.

This prevents double-counting when one village/PPC appears under multiple HF catchment rows.

## Build Result

```text
analytics.mv_ppc_hf_population_year: 759,052 rows
analytics.mv_hf_population_year: 91,567 rows
analytics.mv_district_population_year: 1,610 rows
```

Grains:

```text
mv_ppc_hf_population_year: ppc_code + hf_code + year
mv_hf_population_year: hf_code + year
mv_district_population_year: district_code_nmcp + year
```

## Validation Summary

| check | status |
| --- | --- |
| unique `ppc_code + hf_code + year` | PASS |
| unique `hf_code + year` | PASS |
| unique `district_code_nmcp + year` | PASS |
| allocated PPC total reconciles to HF total by year | PASS |
| HF total reconciles to district total by year | PASS |

## Year Reconciliation

| year | PPCs in surface | usable PPCs | PPC-HF rows | shared PPCs | HF rows | HF total | district rows | district total |
| ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| 2020 | 106,102 | 104,217 | 108,436 | 438 | 13,081 | 23,402,780.18 | 230 | 23,402,780.18 |
| 2021 | 106,102 | 104,208 | 108,436 | 438 | 13,081 | 24,053,600.33 | 230 | 24,053,600.33 |
| 2022 | 106,102 | 104,208 | 108,436 | 438 | 13,081 | 24,710,110.87 | 230 | 24,710,110.87 |
| 2023 | 106,102 | 104,208 | 108,436 | 438 | 13,081 | 25,385,931.58 | 230 | 25,385,931.58 |
| 2024 | 106,102 | 104,208 | 108,436 | 438 | 13,081 | 26,081,676.07 | 230 | 26,081,676.07 |
| 2025 | 106,102 | 104,208 | 108,436 | 438 | 13,081 | 27,453,656.71 | 230 | 27,453,656.71 |
| 2026 | 106,102 | 104,208 | 108,436 | 438 | 13,081 | 28,210,621.48 | 230 | 28,210,621.48 |

## Quality Signals

Shared PPC allocation:

- `438` PPCs in the catchment surface map to multiple HFs.
- these produce `2,772` PPC-HF rows per year.
- `2,306` HF/year rows have at least one shared PPC allocation.
- `45` district/year rows have at least one shared PPC allocation.

Missing PPC population:

- `946` HF/year rows have at least one missing PPC denominator in 2020.
- `953` HF/year rows have at least one missing PPC denominator for 2021-2026.
- `194` district/year rows have at least one HF with missing PPC population.

## Closure State

This closes the minimal HF/year and district/year population denominator layer.

Known limitations:

- equal split is a pragmatic temporary allocation for shared PPCs.
- missing PPC denominator rows remain visible through quality flags.
- future improvement can replace equal split with approved catchment weights, settlement assignment, distance/service-area rules, or direct program mapping.

Next viable work:

1. rebuild canonical malaria HF-period fact to join `analytics.mv_hf_population_year`.
2. build district-period and district-year malaria facts from the canonical HF fact.
3. use `analytics.mv_district_population_year` for annual and weekly EPI status denominators.
