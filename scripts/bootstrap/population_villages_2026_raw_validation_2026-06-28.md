# Population Villages 2026 Raw Import Validation

Date: 2026-06-28

Source file:

- `Population_village_2026.csv`
- SHA-256: `8445cdcafaed07477866e5b11093b9c7d353b2f66f67e24497a41e80ee1340fe`

Raw DB table:

- `gis.population_villages_2026_raw`

Scripts:

- [create_population_villages_2026_raw.sql](/home/hamza/datarun_analytics/scripts/bootstrap/create_population_villages_2026_raw.sql)
- [validate_population_villages_2026_raw.sql](/home/hamza/datarun_analytics/scripts/bootstrap/validate_population_villages_2026_raw.sql)

## Import Result

The CSV was loaded through SSH using PostgreSQL `\copy` into the raw landing table.

Result:

```text
COPY 153725
```

The aborted DBeaver table `gis.population_villages` was not used or modified. It remains separate from the new raw landing table.

Post-load maintenance:

- created normalized `ppc_code` expression index.
- created normalized `id_code` expression index.
- ran `ANALYZE gis.population_villages_2026_raw`.

## Validation Summary

| check | metric | actual | status | notes |
| --- | --- | ---: | --- | --- |
| P01 | rows_loaded | 153725 | PASS | Matches local CSV data row count |
| P02 | source_hash_count | 1 | PASS | One source file hash |
| P03 | raw_row_id_range | 1..153725 | PASS | Import sequence continuity |
| K01 | ppc_blank_rows | 6899 | WARN | Cannot join to catchments |
| K02 | ppc_zero_rows | 704 | WARN | Treat `ppc_code=0` as invalid for joins |
| K03 | ppc_distinct_nonzero | 121095 | INFO | Distinct nonzero PPC values |
| K04 | duplicate_ppc_keys | 4010 | INFO | Duplicates need explicit aggregation rule |
| K05 | duplicate_ppc_extra_rows | 25027 | INFO | Extra rows beyond one row per PPC |
| K06 | id_blank_rows | 0 | PASS | No blank `id_code` |
| K07 | id_zero_rows | 7609 | WARN | `id_code=0` is not a usable unique key |
| K08 | duplicate_id_keys | 3019 | INFO | Duplicate `id_code` values exist |
| J01 | rows_with_ppc_nonzero | 146122 | INFO | Rows eligible for PPC joins |
| J02 | rows_matching_hfs_catchments | 115422 | INFO | Raw rows whose PPC exists in `dims.hfs_catchments` |
| J03 | rows_matching_m_villages_locations | 115417 | INFO | Raw rows whose PPC exists in `dims.m_villages_locations` |
| J04 | distinct_ppc_matching_hfs_catchments | 101342 | INFO | Distinct PPC matches to catchments |
| J05 | distinct_ppc_matching_m_villages_locations | 101341 | INFO | Distinct PPC matches to village locations |

## Numeric Quality

| column | blank rows | nonnumeric rows | zero rows | -1 rows | min | max | status |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | --- |
| `grwoth_rate` | 3980 | 0 | 0 | 1809 | -1 | 0.0514519744901649 | WARN |
| `pop_2020` | 1835 | 0 | 3954 | 0 | 0 | 7158.63468304436 | WARN |
| `pop_2021` | 0 | 3980 | 1809 | 0 | 0 | 7325.71041233665 | WARN |
| `pop_2022` | 0 | 3980 | 1809 | 0 | 0 | 7496.68553034682 | WARN |
| `pop_2023` | 0 | 3980 | 1809 | 0 | 0 | 7671.65104510123 | WARN |
| `pop_2024` | 0 | 3980 | 1809 | 0 | 0 | 7850.70008866706 | WARN |
| `pop_2025` | 0 | 3980 | 1809 | 0 | 0 | 8221.43220930137 | WARN |
| `pop_2026` | 0 | 3980 | 1809 | 0 | 0 | 8413.31262267818 | WARN |

## Interpretation

The raw import is complete and usable for assessment, but it is not clean enough to use directly as a canonical population denominator.

Main issues:

- `ppc_code` is missing or zero in `7,603` rows.
- nonzero `ppc_code` joins to current catchment/village lookup tables for about `115k` of `146k` eligible raw rows.
- `ppc_code` duplicates are common and need a clear aggregation rule.
- population year columns contain `#VALUE!`-style nonnumeric values.
- `grwoth_rate=-1` appears to be a sentinel and should not be treated as a true growth rate.
- zero population rows exist in all year columns and must be classified before use.

## Recommended Next Step

Build a population-source assessment query that groups this raw table by normalized PPC and compares candidate denominator strategies:

1. sum raw rows by `ppc_code` for each `pop_2020` through `pop_2026`;
2. compare against `dims.m_villages_locations.location_pop2022`;
3. compare against `dims.hfs_catchments.pop2022` / catchment PPC coverage;
4. classify PPCs into:
   - clean matched,
   - duplicate aggregated,
   - unmatched to catchments,
   - missing/zero population,
   - nonnumeric source population,
   - sentinel growth rate.

Only after that should we promote qualified values into:

```text
analytics.population_village_year_canonical
analytics.population_village_year_patch
analytics.mv_population_village_year_effective
```
