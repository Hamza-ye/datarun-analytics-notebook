# Population Village-Year Canonical Build

Date: 2026-06-28

Purpose:

- establish a minimal durable population denominator layer for malaria analytics.
- use qualified customer CSV population where safe.
- use existing `dims` population anchors as fallback where CSV is invalid or missing.
- preserve patchability before downstream malaria fact rebuilds.

## Built DB Objects

Canonical baseline table:

- `analytics.population_village_year_canonical`

Patch table:

- `analytics.population_village_year_patch`

Effective denominator MV:

- `analytics.mv_population_village_year_effective`

Scripts:

- [build_population_village_year_canonical.sql](/home/hamza/datarun_analytics/scripts/bootstrap/build_population_village_year_canonical.sql)
- [check_population_village_year_canonical.sql](/home/hamza/datarun_analytics/scripts/bootstrap/check_population_village_year_canonical.sql)

## Build Result

```text
analytics.population_village_year_canonical: 755,937 rows
analytics.mv_population_village_year_effective: 755,937 rows
```

Grain:

```text
ppc_code + year
```

Year range:

```text
2020..2026
```

Reference PPC count:

```text
107,991
```

## Validation Summary

| metric | value | status | notes |
| --- | ---: | --- | --- |
| canonical rows | 755,937 | PASS | One row per reference PPC for 2020-2026 |
| canonical PPCs | 107,991 | INFO | Distinct reference PPCs |
| duplicate keys | 0 | PASS | Unique by `ppc_code, year` |
| usable denominator rows | 729,472 | PASS | Positive denominator |
| unusable denominator rows | 26,465 | WARN | Explicit quality gap |
| effective rows | 755,937 | PASS | Effective MV matches canonical grain |
| active patched rows | 0 | INFO | Patch table exists, no patches yet |

## Population By Year

| year | rows | usable rows | total population | CSV clean rows | CSV duplicate rows | fallback rows |
| ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| 2020 | 107,991 | 104,218 | 23,403,964.30 | 97,361 | 2,072 | 8,558 |
| 2021 | 107,991 | 104,209 | 24,054,819.86 | 97,361 | 1,943 | 8,687 |
| 2022 | 107,991 | 104,209 | 24,711,366.87 | 97,361 | 1,943 | 8,687 |
| 2023 | 107,991 | 104,209 | 25,387,225.14 | 97,361 | 1,943 | 8,687 |
| 2024 | 107,991 | 104,209 | 26,083,008.31 | 97,361 | 1,943 | 8,687 |
| 2025 | 107,991 | 104,209 | 27,455,028.79 | 97,361 | 1,943 | 8,687 |
| 2026 | 107,991 | 104,209 | 28,212,034.60 | 97,361 | 1,943 | 8,687 |

## Quality Profile

| quality flag | rows | PPC count | population total | interpretation |
| --- | ---: | ---: | ---: | --- |
| `CSV_CLEAN_SINGLE_PPC` | 681,527 | 97,361 | 115,100,627.72 | Direct CSV denominator values |
| `CSV_DUPLICATE_PPC_AGGREGATED` | 13,730 | 2,072 | 46,222,926.67 | Raw rows summed by PPC/year |
| `FALLBACK_CSV_NONNUMERIC` | 11,652 | 1,942 | 1,469,800.79 | CSV invalid, used dims fallback where available |
| `FALLBACK_CSV_NONPOSITIVE_POPULATION` | 1,810 | 1,810 | NULL | No usable denominator yet |
| `FALLBACK_CSV_SENTINEL_GROWTH` | 675 | 99 | 10,131,125.94 | CSV sentinel growth, used dims fallback |
| `FALLBACK_NO_CSV_MATCH` | 46,543 | 6,649 | 6,382,966.74 | No CSV value for reference PPC, used dims fallback where available |

Source/method totals:

| source/method | rows | PPC count | population total |
| --- | ---: | ---: | ---: |
| `customer_csv_2026:csv_2020_2026_single_ppc` | 681,527 | 97,361 | 115,100,627.72 |
| `customer_csv_2026:csv_2020_2026_ppc_sum` | 13,730 | 2,072 | 46,222,926.67 |
| `dims_population_anchor:fallback_interpolated_2004_2022_cagr` | 14,595 | 4,905 | 7,186,325.76 |
| `dims_population_anchor:fallback_projected_2004_2022_cagr` | 19,620 | 4,905 | 10,797,567.72 |
| `missing:missing_no_valid_population` | 26,465 | 3,782 | NULL |

## Policy Implemented

CSV accepted when:

- PPC exists in current reference PPC universe.
- population value for the year is numeric.
- summed population is positive.
- growth rate is not the `-1` sentinel.

Duplicates:

- accepted by summing raw rows by `ppc_code + year`.
- marked as `CSV_DUPLICATE_PPC_AGGREGATED`.

Fallback:

- uses `dims.m_villages_locations` / `dims.hfs_catchments` 2004 and 2022 anchors.
- interpolates 2020-2022 with CAGR from 2004 to 2022.
- projects 2023-2026 with the same CAGR.
- marks rows as fallback quality flags.

Patches:

- `analytics.population_village_year_patch` exists and is preserved across canonical rebuilds.
- `analytics.mv_population_village_year_effective` applies active patches over the canonical baseline.

## Closure State

This closes the first minimal denominator layer for downstream malaria facts.

Remaining known gaps:

- `26,465` PPC-year rows do not yet have usable denominators.
- some fallback rows depend on 2004-2022 CAGR projection.
- duplicate PPC aggregation is accepted but flagged.
- unmatched raw CSV PPCs remain outside denominators until mapping is resolved.

Next viable work:

1. aggregate `mv_population_village_year_effective` to HF/year through the catchment surface.
2. aggregate HF/year to district/year.
3. join the population-year spine into the canonical malaria HF-period fact.
