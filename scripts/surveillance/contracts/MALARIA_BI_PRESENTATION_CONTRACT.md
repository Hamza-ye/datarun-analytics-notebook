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

## Dashboard V2 Boundary

`Surveillance Dashboard V2` should be organized as a hierarchical analytical
surface:

```text
national -> governorate -> district -> health facility
```

Metric definitions must not change by level. The dashboard may aggregate the
same HF-period rows upward for national, governorate, district, and HF views.
The preferred Superset implementation is a presentation dataset that joins
accepted HF-period facts to accepted HF-period alert signals at the same grain.
For production Dashboard V2, this join is materialized as
`surveillance.malaria_hf_period_dashboard_v2_cache` for performance. This cache
is a presentation convenience, not a new database authority.

Default production scope filters for reported burden, testing, deaths, and
other additive metrics:

- `period_type = 'W'`.
- `program_scope = 'current_nmcp_scope'`.
- `year >= 2018`.

Do not add denominator eligibility as a global default filter for additive
burden totals. Doing so turns reported burden into denominator-qualified burden
and silently removes valid reported cases from counts.

Do not use `source_era` as an operational scope filter. It is import/source-table
provenance. The weekly reporting-continuity scope begins in 2018; 2023 is the
first year where the accepted denominator history can usually provide a
three-year baseline for alert/action interpretation, not the start of the
current reporting system.

Default production filters for incidence, case/population rates, and signal
evaluation may additionally require denominator-qualified rows:

- `case_population_metric_status in ('eligible', 'eligible_with_warning')`, or
  the owning signal field such as `has_signal_denominator = true`.

Alert/action threshold charts that require an interpretable baseline should use
the owning signal fields, for example `baseline_n >= 3` or the Dashboard V2
presentation flag `dashboard_baseline_signal_scope_included = true`.

If a chart intentionally shows denominator-qualified burden, the title or
subtitle must say so. The current accepted status vocabulary does not contain
`valid` or `valid_with_warning`; older V2 drafts that used
`valid_with_warning` must migrate to `eligible_with_warning`.

The top-level national section should stay small: weekly incidence, testing
positivity, confirmed-case trend, and alert/action signal burden. QA belongs in
dedicated tables or secondary sections, except for compact status counts needed
to interpret visible metrics.

The primary interaction surface is a ranked governorate table. It should expose
only high-signal KPIs and act as a cross-filter control for district and HF
sections. District and HF sections should provide progressively deeper trend
charts and inspection tables using the same metric definitions.

Weekly incidence and threshold charts should use the HF alert signal boundary.
Testing and burden charts should use additive fields from the HF-period fact.
Annual or multi-period population rates remain governed by the case/population
metric boundary and must not use repeated annual denominators from period rows.

Outlier detection may use accepted HF alert/action thresholds and derived
z-score display fields from the accepted alert signal inputs. Week-over-week
change is production-safe only when it is clearly calculated against a real
consecutive source week; otherwise it must be labeled as previous observed
period change or left out of production KPIs.

## Accepted Inputs

District hard-table facts are paused/demoted until their aggregation role is
reaccepted against the corrected denominator eligibility model. Prefer virtual
datasets or reviewed queries that aggregate from the HF-level surfaces.

Use the HF-period fact for drilldown, facility reporting, and denominator QA:

- `surveillance.malaria_hf_period_fact`

Use year-grain metric facts for case/population rates:

- `surveillance.malaria_hf_year_fact`

Use the HF alert signal table for management triage and facility follow-up:

- `surveillance.malaria_hf_period_alert_signal`

Use the Dashboard V2 presentation cache only for the production Superset
dashboard that needs the HF-period fact and alert signal fields together:

- `surveillance.malaria_hf_period_dashboard_v2_cache`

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

- compatible dimension naming from
  [SURVEILLANCE_NAMING_CONVENTION.md](SURVEILLANCE_NAMING_CONVENTION.md):
  use `governorate_name` for the BI-facing governorate dimension in new
  datasets; legacy `gov_name` is compatibility-only.
- `period_type`, `year`, and `week`; for monthly rows, `week` stores the source
  month number.
- imported/current coverage fields rather than treating missing source years or
  missing imported weeks as zero.
- denominator quality filters:
  - `fact_population_quality_flag`
  - `ppc_population_coverage_fraction`
  - `denominator_coverage_status`
  - `denominator_coverage_meets_threshold`
- case/population metric status fields on year-grain metric facts:
  - `case_population_metric_status`
  - `case_population_metric_reason`
- synthetic/unresolved facility context:
  - `synthetic_facility_rows` at district grains
  - `facility_is_synthetic` at HF grain
- unresolved district/source-code context:
  - `district_mapping_status`
  - `hf_mapping_status`
  - `district_source_name_status`
- operating scope and source-era filters on HF alert signal outputs:
  - `program_scope`
  - `dimension_program_scope`
  - `scope_review_status`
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
- paused/demoted district hard-table rollups until reaccepted
- elimination-stage case/foci workflow metrics unless separately accepted
- public outbreak or epidemic classification until accepted by the EPI/status
  contract
- direct use of audit/rebuild tables as public datasets
- old bootstrap/analytics materialized views as active inputs
