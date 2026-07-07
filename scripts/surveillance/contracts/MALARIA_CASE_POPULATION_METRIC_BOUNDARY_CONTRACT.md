# Malaria Case-Population Metric Boundary Contract

Status: accepted. SQL aligned on 2026-07-05.

This contract defines how malaria observed cases, annual population
denominators, rate metrics, and denominator QA relate. It replaces the narrower
case/population rate contract because the issue is not only formula syntax; it
is the boundary between period facts, year facts, denominator ownership, and BI
datasets.

## Scope

This contract covers:

- district and HF case/population metric surfaces.
- annual population denominator ownership.
- rate-safe grains for BI and operational dashboards.
- denominator quality and unresolved-source status handling.

This contract does not cover:

- EPI alert/outbreak threshold methods.
- elimination-stage case/foci workflows.
- source metric extraction from pre/post malaria upstream tables.

EPI remains governed by
[MALARIA_EPI_STATUS_BOUNDARY_CONTRACT.md](MALARIA_EPI_STATUS_BOUNDARY_CONTRACT.md).

## Core Boundary

Cases are observed at HF-period grain. Population denominators are annual
allocated denominators.

Period facts may carry annual population fields as context and eligibility
evidence. Period facts are not annual or multi-period rate-authoritative
surfaces.

Any annual or multi-period case/population rate must count each annual
denominator once at the correct entity-year grain.

Do not calculate annual or multi-period rates by summing repeated annual
population values across period rows.

## Surface Roles

| surface | grain | role | rate authority |
| --- | --- | --- | --- |
| `surveillance.malaria_hf_period_fact` | `period_type + year + week + hf_code` | low-grain observed case fact, trends, coverage, facility QA | no |
| `surveillance.malaria_hf_year_fact` | `year + hf_code` | HF annual case/population metric surface | yes, when eligibility status allows |
| `surveillance_audit.population_hf_year` | `year + hf_code` | HF denominator owner | denominator only |
| `surveillance_audit.population_district_year` | `year + district_code_nmcp` | district denominator owner | denominator only |
| `surveillance_audit.malaria_post_*` QA tables | source QA grains | unresolved facility, district-code, and source-name cleanup evidence | no |

Paused district hard-table builders:

| parked surface | grain | role | rate authority |
| --- | --- | --- | --- |
| `surveillance.malaria_district_period_fact` | `period_type + year + week + district_code` | paused district maps/trends/drilldown mart | no |
| `surveillance.malaria_district_year_fact` | `year + district_code` | paused district annual case/population metric surface | no until reaccepted |

`surveillance.malaria_hf_year_fact` is the accepted HF year-grain metric
surface.

## Additivity Rules

Additive across period rows:

- case counts.
- diagnostic examined and positive counts.
- inpatient admissions and deaths.
- row counts and coverage counts.

Not additive across period rows:

- `hf_population_year`.
- `district_population_year`.
- any case/population rate or incidence field.

Ratio and rate metrics must be calculated as ratio-of-sums at the metric-safe
grain. Do not sum or average row-level rates for final KPIs.

## Metric Status

Year-grain case/population metric surfaces must expose a status field that
separates three states:

| status class | meaning | dashboard handling |
| --- | --- | --- |
| `eligible` | denominator is present and defensible for the metric grain | may be used in public/default rate metrics |
| `eligible_with_warning` | denominator is present and meets the accepted threshold, but carries a known allocation, source, or partial-coverage warning | may be shown when the warning is visible in filters/labels |
| `counts_only` | denominator is missing, partial enough to bias rates, outside range, or source entity is unresolved | observed cases remain visible; rate is not decision-facing |

Exact SQL values may be more specific, but they must map clearly to these three
classes.

## HF Metrics

HF annual case/population metrics are accepted only at `year + hf_code` grain.

The HF-year surface is built from:

- `surveillance.malaria_hf_period_fact`
- `surveillance_audit.population_hf_year`

It should carry each `hf_population_year` once per HF-year and aggregate cases
from the HF-period fact.

HF status mapping:

| source condition | metric status | handling |
| --- | --- | --- |
| `fact_population_quality_flag = 'OK'` | `eligible` | public/default HF allocated-population rates allowed |
| shared PPC allocation only | `eligible_with_warning` | rates allowed only with shared-PPC allocation warning visible |
| missing PPC population with `ppc_population_coverage_fraction >= 0.95` | `eligible_with_warning` | rates allowed with partial-coverage warning visible |
| missing PPC population with `ppc_population_coverage_fraction < 0.95` | `counts_only` | cases visible; rate withheld because partial denominator can inflate rates |
| `fact_population_quality_flag = 'NO_HF_POPULATION_DENOMINATOR'` | `counts_only` | cases visible; no defensible HF denominator |
| `fact_population_quality_flag = 'NO_HF_POPULATION_SURFACE'` | `counts_only` | cases visible; no HF denominator surface |
| `fact_population_quality_flag = 'SYNTHETIC_FACILITY'` | `counts_only` | unresolved facility cases visible through QA/synthetic handling |
| year outside denominator range | `counts_only` | cases visible; denominator contract does not cover the year |

The dashboard label should state the denominator semantics, for example:

```text
confirmed cases per 1,000 allocated HF population
```

Do not label HF allocated-population rates as proof of case-to-catchment
assignment.

## District Metrics

When district annual case/population metrics are reintroduced, they are
accepted only at `year + district_code` grain.

Current district hard-table rollups are paused/demoted while denominator
eligibility and district scoped aggregation are being corrected. Prefer
aggregating from HF-level surfaces in BI virtual datasets or explicit reviewed
queries unless a hard district table has a documented operational reason.

A future accepted district-year surface should carry `district_population_year`
once per district-year and aggregate cases from a reviewed district aggregation
path.

Future district status mapping:

| source condition | metric status | handling |
| --- | --- | --- |
| district annual denominator exists and district denominator quality is `OK` | `eligible` | public/default district rates allowed |
| district annual denominator exists and only shared-PPC allocation warning is present | `eligible_with_warning` | rates allowed with allocation warning visible |
| district annual denominator exists and missing PPC population remains within accepted coverage threshold | `eligible_with_warning` | rates allowed with coverage warning visible |
| district annual denominator exists but case rows include HFs without HF population surface | `eligible_with_warning` only when the scoped aggregation contract allows it | otherwise counts-only |
| district annual denominator is missing | `counts_only` | cases visible; no district rate |
| district denominator has missing PPC/HF population below the accepted coverage threshold | `counts_only` | cases visible; rate withheld because partial denominator can inflate rates |
| `district_mapping_status <> 'mapped'` | `counts_only` | cases visible nationally; no defensible mapped district denominator |
| year outside denominator range | `counts_only` | cases visible; denominator contract does not cover the year |

District population rates are district-population metrics. They are not proof
that every case can be assigned to an HF catchment denominator.

## Period Metrics

Period facts support:

- period case counts.
- period testing and positivity metrics.
- period mortality/severity metrics.
- period coverage and QA annotations.

Period facts do not support public annual or multi-period case/population rates
unless the query first collapses to the correct entity-year denominator grain.

`surveillance.malaria_district_period_fact` does not expose scaled
case/population rate columns in the aligned SQL surface.

## QA Is Separate From Metric Calculation

Source and denominator issues must remain visible for staff cleanup and
management context. They must not silently change the metric grain or formula.

QA/status concerns include:

- unresolved post facilities and synthetic facility keys.
- HFs without denominator surfaces.
- missing PPC population.
- shared PPC allocation.
- source years or weeks that are not imported.
- denominator years outside the accepted denominator contract range.

These conditions should feed QA views, filters, status fields, and annotations.
They do not justify using period-grain repeated denominators for annual rates.

## BI Consumer Rules

Use period facts for:

- weekly/monthly trends.
- observed counts.
- testing and positivity.
- facility/district drilldown.
- data quality annotations.

Use active year-grain metric surfaces for:

- annual HF case/population rates.
- multi-year rate charts.
- cross-entity ranking by rate.

Annual district case/population rates require a reaccepted district aggregation
surface or reviewed BI/query aggregation that counts each district denominator
once.

District EPI/status tables are governed by their own acceptance boundary. Do
not use this metric contract to bypass that review or create replacement status
surfaces.

## SQL Alignment

Aligned SQL state:

- `surveillance.malaria_hf_year_fact` exists.
- HF-year surfaces expose `case_population_metric_status` and
  `case_population_metric_reason`.
- HF-year status values are `eligible`, `eligible_with_warning`, and
  `counts_only`.
- District hard-table rollups are paused/demoted until district aggregation is
  rebuilt from the corrected denominator eligibility model.
- checks prove annual denominators are counted once in year-grain metric
  surfaces.

## Evidence

Current evidence is documented in:

- [../provenance/case_population_metric_boundary_map_2026-07-05.md](../provenance/case_population_metric_boundary_map_2026-07-05.md)
- [../provenance/case_population_rate_profile_2026-07-05.md](../provenance/case_population_rate_profile_2026-07-05.md)
- [../provenance/case_population_metric_sql_alignment_2026-07-05.md](../provenance/case_population_metric_sql_alignment_2026-07-05.md)
