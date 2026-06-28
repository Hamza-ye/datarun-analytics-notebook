# Population Villages 2026 Candidate Assessment

Date: 2026-06-28

Source raw table:

- `gis.population_villages_2026_raw`

Assessment script:

- [assess_population_villages_2026_candidates.sql](/home/hamza/datarun_analytics/scripts/bootstrap/assess_population_villages_2026_candidates.sql)

Purpose:

- aggregate raw CSV rows to PPC-level candidate denominators.
- compare raw 2022 population against existing `dims.m_villages_locations.location_pop2022`.
- estimate how much of the customer CSV can safely feed a canonical population-year layer.

## Summary

| metric | value | notes |
| --- | ---: | --- |
| Distinct nonzero raw PPCs | 121,095 | From `Population_village_2026.csv` raw import |
| PPCs matching `dims.m_villages_locations` | 101,341 | Existing village reference match |
| PPCs matching `dims.hfs_catchments` | 101,342 | Existing catchment reference match |
| PPCs unmatched to both references | 19,753 | Must not be silently used for catchment denominators |
| PPCs with duplicate source rows | 4,010 | Need explicit aggregation rule |
| PPCs with nonnumeric population | 3,696 | At least one year has nonnumeric source population |
| PPCs with zero population | 3,979 | At least one year has zero population |
| PPCs with sentinel growth | 306 | At least one `grwoth_rate=-1` |
| PPCs with numeric raw 2022 population | 117,668 | Candidate PPCs with usable raw 2022 sum |
| PPCs with numeric raw 2026 population | 117,668 | Candidate PPCs with usable raw 2026 sum |
| Total raw 2022 population sum | 30,080,498.01 | Sum by PPC from raw file |
| Total raw 2026 population sum | 34,617,672.42 | Sum by PPC from raw file |

## Primary Quality Classes

| class | PPC count | raw 2022 population | raw 2026 population | interpretation |
| --- | ---: | ---: | ---: | --- |
| `CLEAN_SINGLE_PPC` | 97,361 | 15,899,308.54 | 17,997,438.77 | Best candidates for direct canonical use after final policy approval |
| `DUPLICATE_PPC_AGGREGATE_NEEDED` | 1,943 | 6,305,738.33 | 7,394,742.27 | Likely valid sublocation rows, but aggregation rule must be explicit |
| `HAS_NONNUMERIC_POPULATION` | 1,942 | 228,938.96 | 280,291.21 | Needs row/year exclusion or repair |
| `HAS_ZERO_POPULATION` | 96 | 1,508,598.69 | 1,899,399.17 | Needs classification; zero may be real or source artifact |
| `UNMATCHED_TO_REFERENCE` | 19,753 | 6,137,913.51 | 7,045,801.01 | Cannot attach to current catchment/village denominator without mapping work |

## Raw 2022 Versus Existing Village 2022 Difference

Comparison target:

- `dims.m_villages_locations.location_pop2022`

| bucket | PPC count | average percent difference |
| --- | ---: | ---: |
| `LE_0_1_PCT` | 181 | 0.000448 |
| `LE_1_PCT` | 3,843 | 0.006317 |
| `LE_5_PCT` | 34,361 | 0.031065 |
| `LE_25_PCT` | 56,306 | 0.139235 |
| `GT_25_PCT` | 2,151 | 0.426475 |
| `NO_COMPARISON` | 24,253 | NULL |

Interpretation:

- The customer CSV is broadly useful, but it is not a trivial replacement for existing 2022 village population.
- Many matched PPCs differ materially from the existing 2022 reference.
- The difference could be legitimate if the CSV uses a more recent/customer-approved method, but it must be accepted as a policy decision.

## Top Unmatched PPCs By Raw 2026 Population

These PPCs are present in the customer CSV but not found in either current village or catchment references.

| PPC | source rows | raw 2022 population | raw 2026 population |
| --- | ---: | ---: | ---: |
| `2401210010101` | 70 | 37,382.92 | 44,904.54 |
| `2401210010206` | 69 | 29,262.84 | 35,150.66 |
| `1917210010100` | 72 | 22,650.10 | 26,165.53 |
| `1911210010702` | 104 | 22,304.74 | 25,709.43 |
| `1910210010100` | 56 | 18,117.06 | 20,871.26 |
| `21072101010` | 84 | 18,359.47 | 20,523.42 |
| `2401210010201` | 37 | 15,713.91 | 18,875.62 |
| `2402210010102` | 43 | 15,426.63 | 18,315.94 |
| `2406210010501` | 38 | 15,198.10 | 18,084.47 |
| `2402210010215` | 25 | 14,422.93 | 17,124.25 |
| `2507210010101` | 109 | 14,582.34 | 16,352.91 |
| `1914210010100` | 39 | 13,748.16 | 15,915.80 |
| `1910210010600` | 51 | 13,762.97 | 15,855.25 |
| `2402210010301` | 30 | 13,348.72 | 15,848.85 |
| `2408210010102` | 52 | 13,229.34 | 15,725.92 |
| `2404210010701` | 27 | 12,848.03 | 15,520.57 |
| `1910210010500` | 35 | 13,834.54 | 15,937.70 |
| `1910210010400` | 44 | 12,834.23 | 14,785.32 |
| `1917210030100` | 34 | 12,691.72 | 14,661.55 |
| `2402210010204` | 30 | 12,157.63 | 14,434.68 |

## Recommendation

Use the raw CSV as a candidate source for a canonical population-year table, but not as a blanket replacement.

Recommended canonical policy for the first build:

1. Use raw CSV population for PPCs that:
   - have nonzero PPC,
   - match current `dims.m_villages_locations` or `dims.hfs_catchments`,
   - have numeric population for the target year,
   - and are not in a blocked quality class.
2. For duplicate PPCs, aggregate source rows by PPC/year using `SUM(population_value)`, but mark `population_method='csv_2026_ppc_sum'` and `quality_flag='DUPLICATE_PPC_AGGREGATED'`.
3. For unmatched PPCs, keep them in a QA table/list, but do not attach them to HF/catchment denominators until mapping is resolved.
4. For nonnumeric or sentinel rows, exclude bad year-values from canonical population and surface them as quality issues.
5. Keep existing `dims` population as fallback where the CSV is missing, invalid, or unmatched.

Suggested next object:

```text
analytics.population_village_year_canonical
```

Suggested first fields:

```text
ppc_code
year
population_value
population_source
population_method
quality_flag
source_rows
source_file_sha256
created_at
```

Then add:

```text
analytics.population_village_year_patch
analytics.mv_population_village_year_effective
```

This gives a patchable, auditable denominator layer without forcing future malaria facts to depend directly on the raw CSV.
