# Population Denominator Profile

Date: 2026-07-05

Status: profiling evidence for
[`../contracts/POPULATION_DENOMINATOR_CONTRACT.md`](../contracts/POPULATION_DENOMINATOR_CONTRACT.md). This file records observed
counts and assumptions; the contract remains the current authority.

Superseded range note: this profile was produced when the denominator surface
covered `2020-2026`. On 2026-07-07 the accepted denominator range was expanded
to `2018-2026`; see
[`population_denominator_range_expansion_2026-07-07.md`](population_denominator_range_expansion_2026-07-07.md) for the current range
decision and validation record.

## Scope

Reviewed:

- `surveillance_audit.hf_catchment_bridge`
- `surveillance_audit.population_village_year_base`
- `surveillance_audit.population_village_year`
- `surveillance_audit.population_ppc_hf_year`
- `surveillance_audit.population_hf_year`
- `surveillance_audit.population_district_year`
- downstream denominator quality fields in malaria facts

## Bridge Profile

| check | result |
| --- | ---: |
| bridge rows | 120,982 |
| distinct `catchment_id` | 120,982 |
| old analytics MV rows | 120,982 |
| old-minus-new parity rows | 0 |
| new-minus-old parity rows | 0 |
| resolved facility rows | 110,898 |
| unresolved retained facility rows | 10,084 |
| rows with PPC code | 120,982 |
| rows with district code | 120,982 |

Unresolved rows were checked against `dims.dim_health_facilities` using the
source `hf_code` as `hf_code`, `hf_code_mapped`, and `hf_code_eidews`. Current
fallback-match count is `0` for all three checks. This supports the current
no-fallback bridge rule.

`ppc_code = '0'` appears in the bridge as source evidence for two catchment
rows attached to resolved facility `1606001`. The population-year base excludes
PPC code `0`, so those rows do not contribute denominator population.

## PPC Sharing Profile

| profile | count |
| --- | ---: |
| distinct bridge PPCs | 106,103 |
| single-HF PPCs | 105,665 |
| shared-HF PPCs | 438 |
| max HFs for one PPC | 54 |
| PPCs with unresolved catchment rows | 8,246 |
| unresolved catchment rows | 10,084 |
| shared PPCs with unresolved catchment rows | 308 |

The equal-split rule is therefore a real denominator modeling choice, not a
minor implementation detail.

## Population Year Range And Counts

At the time of this profile, the population denominator surface covered
`2020-2026`.

| layer | rows | distinct key |
| --- | ---: | ---: |
| `population_village_year_base` | 755,937 | 107,991 PPCs |
| `population_village_year` | 755,937 | 107,991 PPCs |
| `population_ppc_hf_year` | 759,052 | 106,102 PPCs |
| `population_hf_year` | 91,567 | 13,081 HFs |
| `population_district_year` | 1,610 | 230 districts |

There is one bridge PPC not present in `population_village_year`: `0`. There are
1,889 population PPCs not connected to the catchment bridge.

No active manual population patches are currently applied.

## Population Source Quality

Current annual PPC-year quality shape:

- `CSV_CLEAN_SINGLE_PPC`: 97,361 PPCs per year.
- `CSV_DUPLICATE_PPC_AGGREGATED`: 1,943 PPCs per year from 2021 onward;
  2,072 in 2020.
- usable fallback rows from 2004/2022 anchors:
  - `FALLBACK_NO_CSV_MATCH`: 4,686 PPCs per year.
  - `FALLBACK_CSV_NONNUMERIC`: 123 PPCs per year from 2021 onward.
  - `FALLBACK_CSV_SENTINEL_GROWTH`: 96 PPCs per year from 2021 onward; 99 in
    2020.
- unusable rows:
  - `FALLBACK_CSV_NONNUMERIC`: 1,819 PPCs per year from 2021 onward.
  - `FALLBACK_NO_CSV_MATCH`: 1,963 PPCs per year.
  - `FALLBACK_CSV_NONPOSITIVE_POPULATION`: 1,810 PPCs in 2020.

No row with nonpositive or missing population is marked `use_in_denominator`.

## Allocation Reconciliation

Population totals reconcile exactly across PPC-HF allocation, HF-year, and
district-year layers.

| year | reconciled denominator total |
| ---: | ---: |
| 2020 | 23,402,780.182410 |
| 2021 | 24,053,600.332672 |
| 2022 | 24,710,110.866122 |
| 2023 | 25,385,931.579359 |
| 2024 | 26,081,676.069372 |
| 2025 | 27,453,656.710284 |
| 2026 | 28,210,621.481198 |

## Downstream Impact

HF-period malaria fact denominator quality:

| quality flag | rows | HFs | confirmed cases |
| --- | ---: | ---: | ---: |
| `OK` | 128,475 | 928 | 233,507 |
| `HF_HAS_MISSING_PPC_POPULATION` | 71,550 | 466 | 207,562 |
| `HF_HAS_SHARED_PPC_ALLOCATION` | 9,725 | 94 | 5,417 |
| `NO_HF_POPULATION_DENOMINATOR` | 164 | 1 | 107 |
| `NO_HF_POPULATION_SURFACE` | 261,974 | 4,521 | 1,097,851 |
| `SYNTHETIC_FACILITY` | 7,863 | 178 | 8,908 |

At the time of this profile, rows before 2020 had no denominator. For 2020
onward, many rows still needed quality filters because denominator coverage was
not universal.

## Verdict

The denominator path is internally consistent:

- bridge parity and uniqueness pass.
- unresolved bridge rows are retained deterministically.
- no obvious `source_hf_code` fallback match is being ignored in current data.
- denominator totals reconcile across PPC-HF, HF, and district layers.
- nonpositive/missing PPC population is not used in denominators.

Important warnings:

- at the time of this profile, denominator coverage started at 2020.
- `ppc_code = '0'` is retained in the bridge but excluded from denominator
  construction.
- shared PPC equal-split allocation affects a small number of PPCs but can be
  large for specific PPCs.
- downstream rate charts must use denominator quality filters.
