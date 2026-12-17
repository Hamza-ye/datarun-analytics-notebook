# Malaria District-Year Fact Build

Date: 2026-06-28

Current status: this note is historical build context. The district-year fact is
retained structurally. Source metric extraction is now accepted, rebuilt, and
validated; EPI status remains provisional and is not a decision-facing dashboard
input.

## Purpose

`surveillance.malaria_district_year_fact` is the annual district analytical
fact for annual summaries. Current dashboard use is governed by the BI
presentation boundary in
[`../contracts/MALARIA_BI_PRESENTATION_CONTRACT.md`](../contracts/MALARIA_BI_PRESENTATION_CONTRACT.md).

It is built from:

- `surveillance.malaria_district_period_fact`

It intentionally does not read from old `analytics` materialized views.

## Grain

One row per:

```text
year + district_code
```

## Population Rule

Population is a district-year denominator. It is carried once from the
district-period surface and must not be summed across weeks or months.

The current table includes annual rates recalculated from annual totals:

- `confirmed_cases_per_capita`
- `confirmed_cases_per_1k_population`
- `confirmed_cases_per_100k_population`
- `rdt_positivity_ratio`
- `microscopy_positivity_ratio`
- `inpatient_case_fatality_ratio`

These hardcoded rate columns are retained for now because they were already in
the aggregate mart and are useful for QA/parity. Before final dashboard lock,
review whether they should move to Superset metrics or thin BI views.
Analytical facts should keep additive numerators and denominators as the
stable contract.

## Coverage Fields

The table includes period coverage columns so incomplete source years remain
visible:

- `district_period_rows`
- `monthly_period_count`
- `weekly_period_count`
- `first_month`
- `last_month`
- `first_week`
- `last_week`
- `has_monthly_periods`
- `has_weekly_periods`

This is especially important for 2026, because post-2023 cases are still being
imported into `external` weekly.

## Quality Fields

The table carries denominator and source quality rollups:

- `has_district_population_denominator`
- `district_population_quality_flag`
- `district_has_shared_ppc_allocation`
- `district_has_missing_population`
- `district_year_population_quality_flag`
- `rows_with_hf_population_denominator`
- `rows_without_hf_population_denominator`
- `synthetic_facility_rows`

Use `district_year_population_quality_flag` as the primary annual denominator
quality filter in Superset. Use `synthetic_facility_rows` to annotate or filter
annual rows that include unresolved post facility burden.

## Validation

Validation script:

- [`activities/surveillance/scripts/12_check_malaria_district_year_fact.sql`](../scripts/12_check_malaria_district_year_fact.sql)

Checks performed:

- row count is non-zero.
- no duplicate `year + district_code` grain.
- annual row count matches distinct `year + district_code` from
  `surveillance.malaria_district_period_fact`.
- denominator values match `surveillance_audit.population_district_year` where a
  denominator row exists.
- additive yearly metric parity against
  `surveillance.malaria_district_period_fact`.

Validation result on 2026-06-28:

- row count: `3,684`
- duplicate grain: `0`
- denominator mismatch: `0`
- additive parity: pass for all loaded years
