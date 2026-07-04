# Surveillance Surface Guide

This guide describes the surveillance surfaces and their current BI readiness.
It intentionally does not track build history, dated validation counts, or open
investigation registers; those belong in `provenance/`.

For layer diagrams, qualified joins, cardinality, synthetic key rules, and
population allocation rules, use:

- [CANONICAL_LAYER_GUIDE.md](CANONICAL_LAYER_GUIDE.md)

## Modeling Principle

The durable low-grain case fact is HF-period:

```text
period_type + year + week + hf_code
```

Catchments and PPCs are used to construct HF-year and district-year population
denominators. They are not used to assign malaria cases directly to catchments.

District-period and district-year tables are aggregate marts. They support
reporting, performance, and EPI/status logic, but they do not replace the
HF-period fact as the low-grain analytical base.

Current readiness:

- The malaria source metric rule is encoded, rebuilt, and validated.
- Case and district facts have checked source metrics and additive fields.
- The BI consumer presentation boundary is defined in this guide.
- EPI status outputs are provisional and not decision-facing dashboard inputs.
- Missing source years and missing imported weeks are source-availability gaps,
  not zero disease activity.
- The first BI surface is for routine malaria control and burden monitoring,
  not an elimination-stage case/foci workflow. Subnational pre-elimination or
  elimination questions belong in a separately accepted EPI slice if they are
  later needed.

## BI-Facing Tables

These surfaces exist in the BI-facing schema. Their current use is constrained
by this presentation boundary and, for EPI, a separate EPI method contract.

| object | role | grain | current use |
| --- | --- | --- | --- |
| `surveillance.malaria_hf_period_fact` | low-grain malaria case fact | `period_type + year + week + hf_code` | accepted BI input under this presentation boundary |
| `surveillance.malaria_district_period_fact` | district-period aggregate mart | `period_type + year + week + district_code` | accepted BI input under this presentation boundary |
| `surveillance.malaria_district_year_fact` | district-year aggregate mart | `year + district_code` | accepted BI input under this presentation boundary |
| `surveillance.malaria_epi_district_year` | annual district EPI status mart | `year + district_code` | provisional; not decision-facing |
| `surveillance.malaria_epi_district_period` | period district EPI status mart | `period_type + year + period_number + district_code` | provisional; not decision-facing |

## BI Presentation Boundary

The first BI dashboard surface is for routine malaria control and burden
monitoring. It may expose observed counts, trends, maps, rate metrics, testing
metrics, and data-quality context from the accepted fact tables above. It must
not expose provisional EPI status as a decision-facing classification.

Use district facts for default maps, district trends, annual summaries, and
district-rate metrics:

- `surveillance.malaria_district_period_fact`
- `surveillance.malaria_district_year_fact`

Use the HF-period fact for drilldown, facility reporting, and denominator QA:

- `surveillance.malaria_hf_period_fact`

Default public metrics should be defined as ratio-of-sums from additive fields:

| metric | definition |
| --- | --- |
| confirmed cases | `sum(confirmed_cases)` |
| probable cases | `sum(probable_cases)` |
| RDT diagnostic positives | `sum(rdt_positive_total)` |
| microscopy diagnostic positives | `sum(microscopy_positive_total)` |
| RDT positivity | `sum(rdt_positive_total) / nullif(sum(rdt_examined_total), 0)` |
| microscopy positivity | `sum(microscopy_positive_total) / nullif(sum(microscopy_examined_total), 0)` |
| inpatient deaths | `sum(inpatient_deaths)` |
| inpatient case fatality | `sum(inpatient_deaths) / nullif(sum(inpatient_admissions), 0)` |
| district incidence per 1,000 | `sum(confirmed_cases) / nullif(sum(district_population_year), 0) * 1000` |

Do not sum or average row-level ratio columns for final KPIs. Existing ratio and
scaled-rate columns in the facts are compatibility and QA fields.

Required dashboard filters and annotations:

- expose `period_type`, `year`, and `week` clearly; for monthly rows, `week`
  stores the source month number.
- show imported/current coverage with period coverage fields rather than
  treating missing source years or missing imported weeks as zero.
- expose denominator quality filters from
  `district_fact_population_quality_flag`,
  `district_year_population_quality_flag`, and
  `fact_population_quality_flag`.
- expose synthetic/unresolved facility burden through `synthetic_facility_rows`
  at district grains and `facility_is_synthetic` at HF grain.

Synthetic facility consumer rule:

- Synthetic post facilities are retained in observed case totals because they
  are reported disease observations.
- Synthetic post facilities are not normal facility entities and are not
  eligible for HF denominator or HF-rate metrics.
- Main facility ranking and facility-rate views must exclude
  `facility_is_synthetic = true` and require `has_hf_population_denominator`.
- District maps and district summaries may include synthetic rows when the
  source district is resolved, but any row with `synthetic_facility_rows > 0`
  must be annotated or filterable as not fully facility-resolved.
- A strict resolved-only dashboard view must filter `synthetic_facility_rows = 0`
  at district grains.
- `surveillance_audit.malaria_post_unmatched_rows`,
  `surveillance_audit.malaria_post_unmatched_district_summary`, and
  `surveillance_audit.malaria_post_synthetic_facility_surface` are QA datasets,
  not default public datasets.

Excluded from the first decision-facing dashboard boundary:

- `surveillance.malaria_epi_district_year`
- `surveillance.malaria_epi_district_period`
- `surveillance_audit` rebuild and source-normalized tables as default datasets
- old `analytics` materialized views as active inputs

## What Belongs In `surveillance`

Use `surveillance` for analytical surfaces that a BI dataset can expose under
the accepted source metric rule and BI presentation boundary:

- readable metric names
- durable grains
- additive case/testing numerators
- denominator values needed to calculate public rates
- denominator and source quality flags needed for filters
- EPI status outputs derived from district facts, after EPI logic is accepted

The `surveillance` schema should stay small. Do not add staging tables,
source-normalized substrates, denominator construction tables, review registers,
or dated investigation artifacts to this schema.

## What Belongs In `surveillance_audit`

Use `surveillance_audit` for rebuild internals and QA support:

| object | role | normal dashboard use |
| --- | --- | --- |
| `surveillance_audit.population_villages_2026_raw` | raw customer population CSV landing table | no |
| `surveillance_audit.population_village_year_patch` | approved manual population corrections | no |
| `surveillance_audit.hf_catchment_bridge` | catchment/PPC/HF bridge used for denominator construction | QA or drilldown only |
| `surveillance_audit.malaria_post_facility_bridge` | post-2023 facility and district resolver | no |
| `surveillance_audit.malaria_period_source` | source-normalized pre/post case substrate | QA only |
| `surveillance_audit.population_village_year_base` | unpatched PPC-year population candidate | no |
| `surveillance_audit.population_village_year` | effective patched PPC-year population | QA only |
| `surveillance_audit.population_ppc_hf_year` | PPC-to-HF population allocation | QA only |
| `surveillance_audit.population_hf_year` | allocated HF-year denominator | QA or drilldown only |
| `surveillance_audit.population_district_year` | district-year denominator feeding district facts | denominator QA only |
| `surveillance_audit.malaria_post_unmatched_rows` | unresolved post rows retained with synthetic facility keys | QA only |
| `surveillance_audit.malaria_post_unmatched_district_summary` | unresolved post rows by district | QA only |
| `surveillance_audit.malaria_post_synthetic_facility_surface` | synthetic facility burden summary | QA only |

## Denominator Contract

`surveillance_audit.hf_catchment_bridge` is one row per `catchment_id`, sourced
from `dims.hfs_catchments`.

HF resolution uses:

```text
dims.hfs_catchments.hf_code_link -> dims.dim_health_facilities.hf_code
```

There is no fallback to `dims.hfs_catchments.hf_code`. Unresolved rows are
retained with synthetic HF keys so denominator QA can account for them.

PPC population can map to more than one HF. The current contract allocates PPC
population equally across distinct HFs for that PPC. As a result,
`surveillance_audit.population_hf_year` is an allocated denominator surface,
not a case-catchment event surface.

`surveillance.malaria_hf_period_fact` joins case rows to denominator rows by:

```text
hf_code + year
```

Case rows are preserved when the denominator is missing. Missing, partial,
shared-PPC, and synthetic-facility conditions are exposed through quality flags.

## Rate Policy

Analytical facts should prioritize additive numerators and denominators. Public
dashboard rates should be calculated as ratio-of-sums metrics in Superset or in
thin BI views.

Current district aggregate marts still include transitional calculated columns
such as:

- `confirmed_cases_per_capita`
- `confirmed_cases_per_1k_population`
- `confirmed_cases_per_100k_population`
- positivity and case-fatality ratios

Treat those columns as retained current-surface compatibility and QA fields.
Do not add new hardcoded scaled rate columns to analytical facts. For public
KPIs, define named BI metrics from additive fields.

## BI Input Readiness

Current QA/source-review inputs:

- `surveillance.malaria_district_period_fact` for district-period maps and
  trends.
- `surveillance.malaria_district_year_fact` for annual summaries.
- `surveillance.malaria_hf_period_fact` for low-grain drilldown and denominator
  QA.

Not decision-facing yet:

- `surveillance.malaria_epi_district_year`
- `surveillance.malaria_epi_district_period`

These EPI surfaces are not dashboard inputs until the EPI method and
presentation authority are accepted. The source metrics they consume are already
corrected and rebuilt.

Avoid exposing `surveillance_audit` tables as default dashboard datasets. They
are useful for auditing and troubleshooting, but they carry source/rebuild
details that can confuse normal dashboard users.

## Refresh Entry Points

Normal refresh:

```bash
scripts/surveillance/refresh_surveillance_canonical.sh
```

Validation:

```bash
psql -d datarun_meta -v ON_ERROR_STOP=1 -f scripts/surveillance/03_check_surveillance_canonical.sql
```

The refresh wrapper rebuilds the source-normalized case substrate, denominator
tables, BI-facing facts, EPI status marts, and schema split checks.

Do not rerun `01_adopt_population_raw.sql` as a normal refresh. Do not rerun
`04_drop_legacy_canonical_duplicates.sql` unless duplicate bootstrap objects are
intentionally recreated.
