# Malaria Population 2026 CSV Import Assessment

Purpose: qualify the customer-provided `Population_village_2026.csv` as a candidate source for the durable malaria population spine.

## 1) Local CSV Snapshot

File:

- `Population_village_2026.csv`

Observed local facts:

- Size: about 44 MB
- Rows including header: 153,726
- Data rows: 153,725
- Encoding: UTF-8 CSV

Header fields:

```text
objectid, shape, gov_c, gov_da, district_c, district_da, subdistrict_c,
subdistrict_da, village_c, subvillage_c, city_da, hai_da, hara_da,
urb_rur_c, urb_rur_da, no_male, no_fem, no_houses, no_fam,
village_da, subvilage_da, t_m_f, ppc_code, city_c, hai_c, hara_c,
settlement_type, ppd, id_code, pop_2020, grwoth_rate, pop_2021,
pop_2022, pop_2023, pop_2024, pop_2025, pop_2026
```

Notes:

- `grwoth_rate` is misspelled in the source file and should be preserved in raw import, then normalized to `growth_rate` in curated outputs.
- `ppc_code` and `id_code` appear to be the key candidates.
- The file provides `pop_2020` through `pop_2026`, not only 2026.

## 2) Local Quality Scan

Key quality:

```text
ppc_code blank rows: 6,899
ppc_code distinct nonblank: 121,096
ppc_code duplicate keys: 4,011
ppc_code duplicate extra rows: 25,730

id_code blank rows: 0
id_code distinct: 119,409
id_code duplicate keys: 3,020
id_code duplicate extra rows: 34,316
```

Population/value quality:

```text
pop_2020 blank rows: 1,835
pop_2020 zero rows: 3,954

grwoth_rate blank rows: 3,980
grwoth_rate -1 rows: 1,809

pop_2021..pop_2026 nonnumeric #VALUE!-style rows: 3,980 each
pop_2021..pop_2026 zero rows: 1,809 each
```

Interpretation:

- The CSV should not be imported directly into a production canonical population table.
- It should be imported as raw evidence, then cleaned and qualified into canonical population-year tables.
- Duplicate `ppc_code` is not automatically bad; it may represent multiple settlements or sublocations under one PPC. The canonical aggregation rule must be explicit.

## 3) Existing DB State

Existing aborted import table:

- `gis.population_villages`

Current row count:

- `0`

Observed schema issue:

- Later population columns are `varchar` in `gis.population_villages`, likely because the aborted import encountered `#VALUE!` values.
- This table can be reused as a raw text landing table only if we intentionally control its schema. Otherwise, create a new raw table with an explicit name and schema.

Implemented raw landing table:

- `gis.population_villages_2026_raw`
- loaded rows: `153,725`
- validation snapshot:
  - [population_villages_2026_raw_validation_2026-06-28.md](/home/hamza/datarun_analytics/scripts/bootstrap/population_villages_2026_raw_validation_2026-06-28.md)
- PPC candidate assessment:
  - [population_villages_2026_candidate_assessment_2026-06-28.md](/home/hamza/datarun_analytics/scripts/bootstrap/population_villages_2026_candidate_assessment_2026-06-28.md)
- Canonical population-year build:
  - [population_village_year_canonical_build_2026-06-28.md](/home/hamza/datarun_analytics/scripts/bootstrap/population_village_year_canonical_build_2026-06-28.md)

Recommended raw landing table:

```text
gis.population_villages_2026_raw
```

Recommended curated/canonical table or MV:

```text
analytics.population_village_year_canonical
```

or, if materialized:

```text
analytics.mv_population_village_year_canonical
```

## 4) Recommended Import Pattern

Use a two-step pattern.

### Step A: Raw Import

Create a raw table that preserves the CSV exactly enough for traceability.

Recommended characteristics:

- columns mostly `text`, especially fields that may contain `#VALUE!`.
- keep original column names, including `grwoth_rate`.
- add import metadata:
  - `source_file`
  - `imported_at`
  - `source_row_number`
  - optional `source_file_sha256`

This avoids losing malformed rows during import.

### Step B: Curated Canonical Population-Year Output

Create a canonical table/MV that normalizes and validates:

```text
ppc_code
id_code
year
population
growth_rate
source_population_column
source_file
population_method
quality_flag
quality_notes
```

Recommended quality flags:

```text
OK
MISSING_PPC_CODE
DUPLICATE_PPC_CODE_AGGREGATED
NON_NUMERIC_POPULATION
ZERO_POPULATION
NEGATIVE_OR_SENTINEL_GROWTH
MISSING_GROWTH_RATE
UNMATCHED_TO_CATCHMENTS
UNMATCHED_TO_VILLAGES
```

## 5) How To Load The CSV Fast

The file is about 44 MB, so it is not large for PostgreSQL. DBeaver was the slow path.

Recommended options, in order:

### Option 1: Transfer Then Server-Side COPY

Best for reliability and speed.

Flow:

```text
scp Population_village_2026.csv nmcp@192.168.1.210:/tmp/Population_village_2026.csv
ssh nmcp@192.168.1.210
sudo -u postgres psql -d datarun_meta
\copy or COPY into gis.population_villages_2026_raw
```

If using server-side `COPY`, PostgreSQL must be able to read the file path. A practical approach is:

```sql
COPY gis.population_villages_2026_raw (...)
FROM '/tmp/Population_village_2026.csv'
WITH (FORMAT csv, HEADER true, ENCODING 'UTF8');
```

### Option 2: Stream Through SSH With psql \copy

Good when direct file placement on the DB host is inconvenient.

Flow:

```text
cat Population_village_2026.csv |
ssh nmcp@192.168.1.210 "sudo -u postgres psql -d datarun_meta -c \"\\copy gis.population_villages_2026_raw (...) FROM STDIN WITH (FORMAT csv, HEADER true)\""
```

This avoids DBeaver and should be fast enough for a 44 MB CSV.

### Option 3: Local psql Direct To DB

Only if direct DB connectivity is available from the local machine.

Flow:

```text
psql -h 192.168.1.210 -U postgres -d datarun_meta -c "\copy ..."
```

Use this only if networking and authentication are already clean.

## 6) Recommended Way Forward To Close Tasks 1 And 2

Task 1 can be closed by producing a current surface snapshot:

- current live MV dependency graph.
- current row counts.
- current quality counts.
- current population-denominator coverage.

Task 2 can be closed by producing a population-source assessment:

- import the CSV into a raw table.
- compare join coverage against:
  - `dims.hfs_catchments.ppc_code`
  - `dims.m_villages_locations.location_ppc_code`
  - `gis.villages_locations.ppc_code`
- quantify:
  - rows loaded,
  - blank `ppc_code`,
  - duplicate `ppc_code`,
  - nonnumeric population values,
  - zero population values,
  - `-1` or missing growth rates,
  - match rate to catchment/village lookup tables.

Only after that should we select the authoritative source for the canonical population-year spine.

## 7) Recommendation

Use the customer CSV as a raw source, not directly as canonical.

Then build a patchable canonical table from qualified rows:

```text
analytics.population_village_year_canonical
```

Why table, not only MV:

- population denominators are reference data, not transactional facts.
- they may need program-approved patches.
- a table can store provenance, override reason, approval notes, and validity windows.
- canonical population can later be rebuilt from raw imports and patch tables if needed.

Suggested structure:

```text
analytics.population_village_year_canonical
analytics.population_village_year_patch
analytics.mv_population_village_year_effective
```

Pattern:

- raw import keeps original data.
- canonical table stores the accepted baseline.
- patch table stores explicit corrections.
- effective MV applies patches over canonical baseline for downstream facts.

This keeps the denominator layer durable, auditable, and repairable without rewriting all malaria facts.
