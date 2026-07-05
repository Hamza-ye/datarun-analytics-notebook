# Malaria BI Presentation Contract

Status: accepted for the first decision-facing surveillance dashboard surface.

This contract defines the first BI/dashboard boundary for routine malaria
control and burden monitoring.

## Scope

The first decision-facing BI surface may expose observed counts, trends, maps,
testing metrics, HF alert signals, and data-quality context from accepted case
facts. District EPI/status tables remain candidate objects under review; BI work
must not create replacement status datasets to bypass that review.

Case/population metric datasets must use the accepted metric boundary because
annual population denominators are repeated on period-grain facts.

This is a routine control and burden-monitoring dashboard boundary, not an
elimination-stage case/foci workflow.

## Accepted Inputs

Use district facts for default maps, district trends, and annual summaries:

- `surveillance.malaria_district_period_fact`
- `surveillance.malaria_district_year_fact`

Use the HF-period fact for drilldown, facility reporting, and denominator QA:

- `surveillance.malaria_hf_period_fact`

Use year-grain metric facts for case/population rates:

- `surveillance.malaria_hf_year_fact`
- `surveillance.malaria_district_year_fact`

Use the HF alert signal table for management triage and facility follow-up:

- `surveillance.malaria_hf_period_alert_signal`

Do not use these as default public datasets:

- `surveillance_audit` rebuild and source-normalized tables
- old `analytics` materialized views
- district EPI/status candidate tables until they are promoted by their contract

## Metric Families

Accepted metric families for this dashboard boundary:

- burden counts: confirmed cases and probable cases.
- diagnostic testing: RDT examined/positive and microscopy examined/positive.
- mortality/severity: inpatient admissions, inpatient deaths, inpatient case
  fatality.
- population rates: governed by the accepted case/population metric boundary.
- data quality/context: denominator quality, period coverage, synthetic facility
  flags, and source-availability gaps.
- HF alert signals: governed by the accepted HF alert signal contract.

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
| case/population metrics | governed by [MALARIA_CASE_POPULATION_METRIC_BOUNDARY_CONTRACT.md](MALARIA_CASE_POPULATION_METRIC_BOUNDARY_CONTRACT.md) |

Do not sum or average row-level ratio columns for final KPIs. Ratio fields are
QA/convenience fields unless the owning metric contract says otherwise.
Case/population rate fields belong on year-grain metric facts.

Case/population rates are denominator-qualified. The current denominator surface
covers `2020-2026`; periods outside that range, rows without usable denominator
quality, or aggregations that count annual denominators more than once must not
be presented as valid incidence/rate metrics.

## Required Filters And Annotations

Dashboard datasets and charts must expose or respect:

- `period_type`, `year`, and `week`; for monthly rows, `week` stores the source
  month number.
- imported/current coverage fields rather than treating missing source years or
  missing imported weeks as zero.
- denominator quality filters:
  - `district_fact_population_quality_flag`
  - `district_year_population_quality_flag`
  - `fact_population_quality_flag`
- case/population metric status fields on year-grain metric facts:
  - `case_population_metric_status`
  - `case_population_metric_reason`
- synthetic/unresolved facility context:
  - `synthetic_facility_rows` at district grains
  - `facility_is_synthetic` at HF grain
- operating scope and source-era filters on HF alert signal outputs:
  - `program_scope`
  - `source_era`

Synthetic facility consumer handling is owned by:

- [MALARIA_SYNTHETIC_FACILITY_CONTRACT.md](MALARIA_SYNTHETIC_FACILITY_CONTRACT.md)

Case/population metric handling is owned by:

- [MALARIA_CASE_POPULATION_METRIC_BOUNDARY_CONTRACT.md](MALARIA_CASE_POPULATION_METRIC_BOUNDARY_CONTRACT.md)

HF alert signal handling is owned by:

- [MALARIA_HF_ALERT_SIGNAL_CONTRACT.md](MALARIA_HF_ALERT_SIGNAL_CONTRACT.md)

Current Superset implementation handoff:

- [../provenance/malaria_bi_dashboard_implementation_brief_2026-07-05.md](../provenance/malaria_bi_dashboard_implementation_brief_2026-07-05.md)

## Exclusions

Excluded from the first decision-facing dashboard boundary:

- `surveillance.malaria_epi_district_year`
- `surveillance.malaria_epi_district_period`
- elimination-stage case/foci workflow metrics unless separately accepted
- public outbreak or epidemic classification until accepted by the EPI/status
  contract
- direct use of audit/rebuild tables as public datasets
- old bootstrap/analytics materialized views as active inputs
