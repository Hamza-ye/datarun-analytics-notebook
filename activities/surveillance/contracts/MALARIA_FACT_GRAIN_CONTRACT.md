# Malaria Fact Grain Contract

Status: accepted.

This contract defines the analytical grains, schema boundaries, and joins for
malaria surveillance facts.

## Core Boundary

The durable low-grain case fact is HF-period:

```text
period_type + year + week + hf_code
```

Catchments and PPCs build population denominators. They do not create a direct
case-to-catchment event grain.

## Active BI-Facing Analytical Surfaces

Active tables in `surveillance` are HF-level BI-facing analytical surfaces.
District aggregation should be done through reviewed BI virtual datasets or
explicit reviewed SQL until hard district rollups are reaccepted.

| table | grain | role |
| --- | --- | --- |
| `surveillance.malaria_hf_period_fact` | `period_type + year + week + hf_code` | Low-grain malaria case fact. |
| `surveillance.malaria_hf_year_fact` | `year + hf_code` | HF annual case/population metric surface. |
| `surveillance.malaria_hf_period_alert_signal` | `period_type + year + period_number + hf_code` | HF-period alert signal for program triage and dashboard review. |
| `surveillance.malaria_hf_period_dashboard_v2_cache` | `period_type + year + period_number + hf_code` | Dashboard V2 presentation cache built from the HF-period fact and alert signal. |

## Parked District And EPI Builders

The following SQL builders remain in the repository for traceability and
review, but the default refresh does not build them and schema cleanup drops
stale copies from `surveillance`.

| parked table | grain | status |
| --- | --- | --- |
| `surveillance.malaria_district_period_fact` | `period_type + year + week + district_code` | paused until district aggregation rules are reaccepted |
| `surveillance.malaria_district_year_fact` | `year + district_code` | paused until district denominator eligibility is reaccepted |
| `surveillance.malaria_epi_district_year` | `year + district_code` | parked candidate evidence; not a public classification surface |
| `surveillance.malaria_epi_district_period` | `period_type + year + period_number + district_code` | parked candidate evidence; not a public classification surface |

## Audit And Rebuild Surfaces

Tables in `surveillance_audit` are rebuild inputs, denominator supports, source
substrates, and QA surfaces. They are not default dashboard datasets.

| table | grain | purpose |
| --- | --- | --- |
| `surveillance_audit.hf_catchment_bridge` | `catchment_id` | catchment/PPC/HF bridge for denominator construction. |
| `surveillance_audit.reporting_hf_scope_status` | `hf_code` | reporting-continuity and effective program-scope review surface. |
| `surveillance_audit.reporting_hf_catchment_status` | `hf_code` | reporting HF catchment QA surface for missing `hf_code_link` catchments and code-system evidence. |
| `surveillance_audit.malaria_post_facility_bridge` | `disease_id` | post-2023 facility and district resolver. |
| `surveillance_audit.malaria_period_source` | `period_type + year + week + hf_code` | source-normalized pre/post case substrate. |
| `surveillance_audit.population_villages_2026_raw` | raw CSV row | raw customer population landing table. |
| `surveillance_audit.population_village_year_patch` | `ppc_code + year` | approved population overrides. |
| `surveillance_audit.population_village_year_base` | `ppc_code + year` | unpatched PPC-year population candidate. |
| `surveillance_audit.population_village_year` | `ppc_code + year` | effective patched PPC-year population. |
| `surveillance_audit.population_ppc_hf_year` | `ppc_code + hf_code + year` | PPC-to-HF allocated population. |
| `surveillance_audit.population_hf_year` | `hf_code + year` | allocated HF-year denominator. |
| `surveillance_audit.population_district_year` | `district_code_nmcp + year` | district-year denominator. |
| `surveillance_audit.malaria_post_unmatched_rows` | source row | unresolved post facility rows retained with synthetic facility keys. |
| `surveillance_audit.malaria_post_unmatched_district_summary` | source district over synthetic HF rows | compatibility surface summarizing synthetic/unmatched HF rows by source district. |
| `surveillance_audit.malaria_post_synthetic_facility_surface` | synthetic facility | synthetic facility burden summary. |
| `surveillance_audit.malaria_post_unresolved_district_rows` | source row | post rows whose source district code does not map to NMCP. |
| `surveillance_audit.malaria_post_unresolved_district_summary` | source district code/name | unresolved district/source-code summary independent of HF mapping status. |
| `surveillance_audit.malaria_post_source_name_variant_summary` | mapped source district/governorate name variant | mapped post source name spellings that differ from NMCP mapped labels. |

## Fact Policies

HF-period fact:

- built from `surveillance_audit.malaria_period_source` and
  `surveillance_audit.population_hf_year`.
- preserves case rows when denominator is missing.
- exposes missing, partial, shared-PPC, and synthetic-facility denominator
  conditions through quality flags.
- exposes denominator coverage fields so small missing PPC gaps can be
  distinguished from materially incomplete denominators.
- exposes effective program scope, the dimension-derived scope evidence, and
  scope review status.
- exposes `district_mapping_status`, `hf_mapping_status`, and
  `district_source_name_status` so unresolved source-code issues do not rely on
  display labels.
- keeps additive numerators and annual denominator context for QA and
  eligibility. Annual denominator values on period rows are not additive across
  periods.
- does not add scaled incidence columns such as `per_1k`, `per_10k`,
  `per_100k`, or `per_capita`.

HF-year fact:

- is built from `surveillance.malaria_hf_period_fact`.
- aggregates additive case/testing numerators to `year + hf_code`.
- carries `hf_population_year` once per HF-year.
- exposes `case_population_metric_status` and
  `case_population_metric_reason`.
- populates case/population rate fields only for `eligible` and
  `eligible_with_warning` rows.

Paused district hard-table builders:

- are aggregate marts, not the low-grain case base.
- must reconcile back to the HF-period fact if reaccepted.
- must carry annual district population once per district-year if reaccepted.
- must use neutral unresolved district/governorate labels for unmapped post
  district codes and expose raw source names only in QA/audit tables if
  reaccepted.
- must apply the corrected denominator coverage and eligibility model before
  exposing district rates.
- are paused/demoted until their role is reaccepted against the corrected
  denominator eligibility model.

HF alert signal:

- is built from `surveillance.malaria_hf_period_fact` and
  `surveillance.malaria_hf_year_fact`.
- preserves all observed HF-period rows.
- evaluates only current-scope rows with denominator-qualified allocated HF
  incidence.
- exposes missing and unusable baseline years explicitly.
- owns the accepted HF threshold signal. Any later public classification
  workflow must consume or extend it rather than duplicate HF threshold logic.

Dashboard V2 presentation cache:

- is built from `surveillance.malaria_hf_period_fact` and
  `surveillance.malaria_hf_period_alert_signal`.
- preserves one row per accepted HF-period fact row.
- materializes Dashboard V2 scope flags, latest-week flag, and signal fields for
  Superset performance.
- is not a source of new analytical authority; source semantics remain owned by
  the accepted facts and alert signal.

## Joins To Use

| task | join keys |
| --- | --- |
| Case fact to HF population | `hf_code + year` |
| District fact to district population | `district_code + year` to `district_code_nmcp + year` |
| Annual district fact to period drilldown | `year + district_code` |
| PPC population to HF allocation | `ppc_code + year`, then `ppc_code + hf_code` |
| Post source row to facility bridge | `disease_id` |
| Catchment bridge to denominator allocation | `ppc_code + facility_code_resolved` |

Avoid in new surveillance work:

- old `analytics` materialized views as active inputs.
- post `hf_code -> hf_code_mapped` fallback.
- catchment `hf_code` fallback when `hf_code_link` fails.
- treating `population_hf_year` as proof of case-to-catchment assignment.
- summing or averaging row-level rates for final dashboard KPIs.
