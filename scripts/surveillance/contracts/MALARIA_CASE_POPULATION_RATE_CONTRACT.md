# Malaria Case-Population Rate Contract

Status: under review. Current content is evidence until replaced by a
denominator-safe metric boundary.

Review driver: annual population denominators are repeated on period-grain facts.
Do not use this document alone to create BI rate datasets.

This contract defines when malaria case/population metrics are allowed at
district and HF level.

## Core Rule

Cases are observed at HF-period grain. Population denominators are annual
allocated denominators. Any case/population rate must count the denominator once
at the correct annual population grain.

Do not calculate annual or multi-period rates by summing repeated annual
population values across period rows.

## District Rollups

District rollups are not parked.

Accepted district surfaces:

- `surveillance.malaria_district_period_fact`
- `surveillance.malaria_district_year_fact`

Accepted district uses:

- district observed case counts.
- district maps and trends.
- district-year case/population rates when denominator quality is usable.
- district-period rates for a single period, or for an aggregation that counts
  each `district_code + year` denominator once.

Do not calculate multi-period district incidence from
`surveillance.malaria_district_period_fact` by directly summing
`district_population_year`; that repeats the annual denominator for every
period row.

## HF-Level Metrics

HF-level case/population metrics are not parked, but they are denominator
eligible only under these rules.

Accepted HF case/population rate inputs:

- `surveillance.malaria_hf_period_fact`
- only denominator years covered by the population denominator contract.
- `facility_is_synthetic = false`.
- `has_hf_population_denominator = true`.

HF denominator quality handling:

| `fact_population_quality_flag` | rate eligibility | handling |
| --- | --- | --- |
| `OK` | accepted | May be used for public HF allocated-population rates. |
| `HF_HAS_SHARED_PPC_ALLOCATION` | valid with warning | May be used when labeled/filtered as shared-PPC allocated population. |
| `HF_HAS_MISSING_PPC_POPULATION` | parked for public rates | Counts may be shown; rates are not public decision-facing because denominator is partial. |
| `NO_HF_POPULATION_DENOMINATOR` | not eligible | Counts only. |
| `NO_HF_POPULATION_SURFACE` | not eligible | Counts only. |
| `SYNTHETIC_FACILITY` | not eligible | Counts only, with synthetic facility QA handling. |

The public label should make the denominator semantics clear, for example:

```text
confirmed cases per 1,000 allocated HF population
```

Do not label this as proof of case-to-catchment assignment.

## Aggregation Grain

For one period:

```text
sum(confirmed_cases) / nullif(sum(hf_population_year), 0) * 1000
```

is valid only when the result is grouped to one period per HF-year denominator
set, such as a single week/month across selected HFs.

For annual or multi-period HF rates, first aggregate to:

```text
hf_code + year
```

and carry `hf_population_year` once per HF-year. Then calculate:

```text
sum(confirmed_cases) / nullif(sum(hf_population_year), 0) * 1000
```

For Superset or BI work, use a thin HF-year dataset/view or equivalent SQL that
counts each HF-year denominator once. Do not rely on a naive
`sum(hf_population_year)` over HF-period rows for annual or multi-period charts.

## Parked Rate Uses

Parked until the stated condition is met:

| parked use | why parked | unpark condition |
| --- | --- | --- |
| Public HF rates for `HF_HAS_MISSING_PPC_POPULATION` | partial denominator can inflate rates | PPC population gaps are repaired or explicitly accepted with a separate warning policy. |
| Public HF rates for `NO_HF_POPULATION_SURFACE` or `NO_HF_POPULATION_DENOMINATOR` | no usable denominator | HF-year denominator exists and passes validation. |
| Public HF rates for `SYNTHETIC_FACILITY` | unresolved facility is not a normal facility entity | facility is resolved to a normal HF and denominator eligibility is recalculated. |
| Pre-2020 HF or district rates | current denominator surface starts at 2020 | denominator contract is extended and validated for earlier years. |
| Annual/multi-period rates directly from period facts with repeated denominators | denominator is counted multiple times | use an HF-year or district-year dataset/view, or equivalent SQL that counts each annual denominator once. |

## Evidence

Current profiling evidence is documented in:

- [../provenance/case_population_rate_profile_2026-07-05.md](../provenance/case_population_rate_profile_2026-07-05.md)
