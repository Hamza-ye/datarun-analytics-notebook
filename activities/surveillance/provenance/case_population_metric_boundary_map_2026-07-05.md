# Case-Population Metric Boundary Map

Date: 2026-07-05

Status: pre-alignment boundary map. This is evidence, not an accepted contract.
Post-alignment evidence is in
[case_population_metric_sql_alignment_2026-07-05.md](case_population_metric_sql_alignment_2026-07-05.md).

## Evidence Sources

- SQL:
  - [`activities/surveillance/scripts/02_refresh_surveillance_canonical.sql`](../scripts/02_refresh_surveillance_canonical.sql)
  - [`activities/surveillance/scripts/09_build_malaria_district_period_fact.sql`](../scripts/09_build_malaria_district_period_fact.sql)
  - [`activities/surveillance/scripts/11_build_malaria_district_year_fact.sql`](../scripts/11_build_malaria_district_year_fact.sql)
  - [`activities/surveillance/scripts/13_build_malaria_epi_status.sql`](../scripts/13_build_malaria_epi_status.sql)
- Contracts and guides:
  - [`activities/surveillance/contracts/README.md`](../contracts/README.md)
  - [`activities/surveillance/contracts/MALARIA_FACT_GRAIN_CONTRACT.md`](../contracts/MALARIA_FACT_GRAIN_CONTRACT.md)
  - [`activities/surveillance/contracts/MALARIA_BI_PRESENTATION_CONTRACT.md`](../contracts/MALARIA_BI_PRESENTATION_CONTRACT.md)
  - [`activities/surveillance/contracts/MALARIA_CASE_POPULATION_METRIC_BOUNDARY_CONTRACT.md`](../contracts/MALARIA_CASE_POPULATION_METRIC_BOUNDARY_CONTRACT.md)
  - [`activities/surveillance/contracts/POPULATION_DENOMINATOR_CONTRACT.md`](../contracts/POPULATION_DENOMINATOR_CONTRACT.md)
  - [`activities/surveillance/contracts/MALARIA_EPI_STATUS_BOUNDARY_CONTRACT.md`](../contracts/MALARIA_EPI_STATUS_BOUNDARY_CONTRACT.md)
  - [`activities/surveillance/SURFACE_GUIDE.md`](../SURFACE_GUIDE.md)
  - [`activities/surveillance/CANONICAL_LAYER_GUIDE.md`](../CANONICAL_LAYER_GUIDE.md)
- Live database metadata and counts from `datarun_meta`.

## Current Object Map

| object | grain | denominator exposure | rate exposure | current clean use | boundary issue |
| --- | --- | --- | --- | --- | --- |
| `surveillance_audit.malaria_period_source` | `period_type + year + week + hf_code` | none | none | source-normalized observed case substrate | none in this boundary |
| `surveillance_audit.population_ppc_hf_year` | `ppc_code + hf_code + year` | allocated PPC-HF denominator | none | denominator allocation evidence | QA/eligibility must carry missing/shared allocation status |
| `surveillance_audit.population_hf_year` | `hf_code + year` | `hf_population_year` once per HF-year | none | HF denominator owner | no accepted HF-year case/rate surface consumes it yet |
| `surveillance_audit.population_district_year` | `district_code_nmcp + year` | `district_population_year` once per district-year | none | district denominator owner | district rates must use this at year grain or equivalent |
| `surveillance.malaria_hf_period_fact` | `period_type + year + week + hf_code` | annual `hf_population_year` repeated on period rows | no case/population rate columns | cases, trends, source coverage, facility QA | unsafe as an annual or multi-period rate dataset unless denominator is counted once per HF-year |
| `surveillance.malaria_district_period_fact` | `period_type + year + week + district_code` | annual `district_population_year` repeated on period rows | `confirmed_cases_per_capita`, `confirmed_cases_per_1k_population`, `confirmed_cases_per_100k_population` | district case maps/trends, period drilldown, denominator QA | period-grain rate columns can be mistaken for rate authority and annual denominator is repeated across periods |
| `surveillance.malaria_district_year_fact` | `year + district_code` | `district_population_year` once per district-year | annual confirmed-case rate columns | annual district cases/rates when denominator is eligible | likely valid rate grain, but eligibility/status semantics need contract alignment |
| `surveillance.malaria_epi_district_year` | `year + district_code` | district annual denominator | annual EPI incidence/threshold fields | provisional EPI evidence only | not a BI authority until EPI method is accepted |
| `surveillance.malaria_epi_district_period` | `period_type + year + period_number + district_code` | annual district denominator repeated on period rows | period incidence/threshold fields | provisional EPI evidence only | not a BI authority; same repeated-denominator concern applies if used outside EPI review |
| `surveillance_audit.malaria_post_*` QA tables | source row, source district, synthetic facility | none | none | unresolved/synthetic facility cleanup evidence | should feed QA views/status, not rate formulas |

## Live Object Counts

| object | rows |
| --- | ---: |
| `surveillance_audit.malaria_period_source` | 479,751 |
| `surveillance.malaria_hf_period_fact` | 479,751 |
| `surveillance.malaria_district_period_fact` | 87,977 |
| `surveillance.malaria_district_year_fact` | 3,684 |
| `surveillance.malaria_epi_district_period` | 87,977 |
| `surveillance.malaria_epi_district_year` | 3,684 |
| `surveillance_audit.population_hf_year` | 91,567 |
| `surveillance_audit.population_district_year` | 1,610 |

There is no deployed `surveillance` or `surveillance_audit` object matching
`malaria_hf%year%`.

## Deployed Rate/Incidence Columns

Case/population rate or incidence columns exist on:

- `surveillance.malaria_district_period_fact`
- `surveillance.malaria_district_year_fact`
- `surveillance.malaria_epi_district_period`
- `surveillance.malaria_epi_district_year`

They do not exist on:

- `surveillance.malaria_hf_period_fact`
- `surveillance_audit.population_hf_year`
- `surveillance_audit.population_district_year`

Ratio columns exist on district facts for testing and inpatient metrics:

- `rdt_positivity_ratio`
- `microscopy_positivity_ratio`
- `inpatient_case_fatality_ratio`

These are numerator/denominator ratios from additive fields in the same fact and
are separate from annual population-denominator rates.

## Repeated Denominator Evidence

District-period annual denominator repetition:

| year | district-period rows with denominator | sum over period rows | annual district-year sum | repetition factor |
| ---: | ---: | ---: | ---: | ---: |
| 2020 | 6,808 | 806,816,072.62 | 20,876,789.61 | 38.65 |
| 2021 | 7,111 | 861,747,527.31 | 20,633,966.54 | 41.76 |
| 2022 | 7,195 | 878,416,065.24 | 20,731,081.89 | 42.37 |
| 2024 | 9,426 | 1,108,415,858.31 | 24,098,993.34 | 45.99 |
| 2025 | 10,031 | 1,223,712,779.62 | 25,500,297.74 | 47.99 |
| 2026 | 3,934 | 488,836,840.28 | 26,308,643.18 | 18.58 |

HF-period annual denominator repetition:

| year | HF-period rows with denominator | HFs | sum over period rows | HF-year sum for reporting HFs | repetition factor |
| ---: | ---: | ---: | ---: | ---: | ---: |
| 2020 | 15,745 | 568 | 192,906,401.99 | 6,906,627.54 | 27.93 |
| 2021 | 27,852 | 902 | 283,438,653.96 | 8,883,514.03 | 31.91 |
| 2022 | 29,609 | 893 | 301,984,180.05 | 9,291,181.35 | 32.50 |
| 2024 | 49,306 | 1,337 | 519,962,953.16 | 13,797,622.30 | 37.68 |
| 2025 | 61,579 | 1,428 | 653,574,901.57 | 15,092,567.75 | 43.30 |
| 2026 | 25,659 | 1,424 | 279,534,254.82 | 15,481,451.63 | 18.06 |

Conclusion: period facts may carry annual population as context and eligibility
evidence, but they are not safe annual or multi-period rate datasets.

## Denominator Quality Evidence

HF-period quality:

| quality flag | rows | HFs | confirmed cases |
| --- | ---: | ---: | ---: |
| `OK` | 128,475 | 928 | 233,507 |
| `HF_HAS_SHARED_PPC_ALLOCATION` | 9,725 | 94 | 5,417 |
| `HF_HAS_MISSING_PPC_POPULATION` | 71,550 | 466 | 207,562 |
| `NO_HF_POPULATION_DENOMINATOR` | 164 | 1 | 107 |
| `NO_HF_POPULATION_SURFACE` | 261,974 | 4,521 | 1,097,851 |
| `SYNTHETIC_FACILITY` | 7,863 | 178 | 8,908 |

Implication: denominator issues are substantial operational QA evidence. They
should not erase observed case counts, but they must control rate eligibility.

## Active Issues To Resolve

1. The previous `MALARIA_CASE_POPULATION_RATE_CONTRACT.md` named period facts
   as rate inputs. It has been replaced by a broader proposed metric boundary
   contract that still requires review before SQL shape changes.
2. [`MALARIA_BI_PRESENTATION_CONTRACT.md`](../contracts/MALARIA_BI_PRESENTATION_CONTRACT.md) now pauses rate datasets, but its final
   metric section still needs alignment after the replacement metric boundary
   is accepted.
3. [`MALARIA_FACT_GRAIN_CONTRACT.md`](../contracts/MALARIA_FACT_GRAIN_CONTRACT.md) now guards against treating annual
   denominators as additive across period rows, but it needs final alignment
   once the year-grain metric surfaces are settled.
4. `surveillance.malaria_district_period_fact` materializes scaled
   case/population rate columns at period grain. Those columns should not be
   public rate authority.
5. `surveillance.malaria_epi_district_period` materializes period incidence and
   threshold fields from annual denominators. It remains provisional EPI
   evidence and must not feed the urgent BI boundary.
6. Older bootstrap files still contain pre-contract rate ideas under
   `scripts/bootstrap/`. Current surveillance docs already say bootstrap is
   parity context only; do not use those files as active design authority.

## Durable Target Shape

- Keep `surveillance.malaria_hf_period_fact` as the low-grain case/trend/QA
  fact, not a public rate surface.
- Keep `surveillance.malaria_district_period_fact` for district maps, trends,
  drilldown, and denominator QA. Demote or remove period-grain public rate
  authority.
- Use `surveillance.malaria_district_year_fact` as the district annual
  case/population metric surface after eligibility wording is aligned.
- Add or settle an HF annual case/population metric surface, likely matching
  the existing naming pattern as `surveillance.malaria_hf_year_fact`.
- Keep population ownership in `surveillance_audit.population_*_year`.
- Keep unresolved/synthetic/missing denominator conditions visible through QA
  and eligibility fields rather than hidden in BI formulas.

## Next Contract Questions

- Should shared-PPC allocation be rate-eligible by default with warning, or
  only included when explicitly filtered in?
- Should district-period scaled rate columns be removed from the active surface,
  renamed/demoted as compatibility fields, or left only until BI is migrated to
  year-grain rate datasets?
- Does the urgent dashboard need only annual HF rates first, or also
  current-year-to-date HF metrics with explicit labels?
