# Surveillance Layer Guide

This guide maps the current surveillance layers and grains. It is an overview,
not the owner of detailed contract rules. Use [contracts/README.md](contracts/README.md)
for the authoritative contract map.

Core boundary: malaria cases are HF-period records. Catchments and PPCs build
population denominators; they do not create a direct case-to-catchment event
grain.

## Layer Map

### Active BI-Facing Analytical Layer

Active tables in `surveillance` are HF-level BI-facing analytical surfaces.
District aggregation should be done through reviewed BI virtual datasets or
explicit reviewed SQL until hard district rollups are reaccepted.

| table | grain | role | contract |
| --- | --- | --- | --- |
| `surveillance.malaria_hf_period_fact` | `period_type + year + week + hf_code` | Low-grain analytical case fact. | [MALARIA_FACT_GRAIN_CONTRACT.md](contracts/MALARIA_FACT_GRAIN_CONTRACT.md) |
| `surveillance.malaria_hf_year_fact` | `year + hf_code` | HF annual case/population metric surface. | [MALARIA_CASE_POPULATION_METRIC_BOUNDARY_CONTRACT.md](contracts/MALARIA_CASE_POPULATION_METRIC_BOUNDARY_CONTRACT.md) |
| `surveillance.malaria_hf_period_alert_signal` | `period_type + year + period_number + hf_code` | HF-period alert signal for program triage and dashboard review. | [MALARIA_HF_ALERT_SIGNAL_CONTRACT.md](contracts/MALARIA_HF_ALERT_SIGNAL_CONTRACT.md) |
| `surveillance.malaria_hf_period_dashboard_v2_cache` | `period_type + year + period_number + hf_code` | Dashboard V2 presentation cache built from the HF-period fact and alert signal. | [MALARIA_BI_PRESENTATION_CONTRACT.md](contracts/MALARIA_BI_PRESENTATION_CONTRACT.md) |

### Parked District And EPI Builders

The SQL builders for the following objects remain as review evidence, but the
default refresh does not build them and the schema cleanup drops stale copies
from `surveillance`.

| parked table | grain | status |
| --- | --- | --- |
| `surveillance.malaria_district_period_fact` | `period_type + year + week + district_code` | paused until district aggregation is reaccepted against the corrected denominator model |
| `surveillance.malaria_district_year_fact` | `year + district_code` | paused until district denominator eligibility is reaccepted |
| `surveillance.malaria_epi_district_year` | `year + district_code` | parked candidate evidence; not a public classification surface |
| `surveillance.malaria_epi_district_period` | `period_type + year + period_number + district_code` | parked candidate evidence; not a public classification surface |

### Audit, Source, And Denominator Layer

Tables in `surveillance_audit` are rebuild inputs, denominator supports,
source-normalized substrates, and QA surfaces. They are not default dashboard
datasets.

| table | grain | contract |
| --- | --- | --- |
| `surveillance_audit.malaria_period_source` | `period_type + year + week + hf_code` | [MALARIA_SOURCE_METRIC_CONTRACT.md](contracts/MALARIA_SOURCE_METRIC_CONTRACT.md) |
| `surveillance_audit.malaria_post_facility_bridge` | `disease_id` | [MALARIA_SYNTHETIC_FACILITY_CONTRACT.md](contracts/MALARIA_SYNTHETIC_FACILITY_CONTRACT.md) |
| `surveillance_audit.malaria_post_unmatched_rows` | source row | [MALARIA_SYNTHETIC_FACILITY_CONTRACT.md](contracts/MALARIA_SYNTHETIC_FACILITY_CONTRACT.md) |
| `surveillance_audit.malaria_post_unmatched_district_summary` | source district over synthetic HF rows | [MALARIA_SYNTHETIC_FACILITY_CONTRACT.md](contracts/MALARIA_SYNTHETIC_FACILITY_CONTRACT.md) |
| `surveillance_audit.malaria_post_synthetic_facility_surface` | synthetic facility | [MALARIA_SYNTHETIC_FACILITY_CONTRACT.md](contracts/MALARIA_SYNTHETIC_FACILITY_CONTRACT.md) |
| `surveillance_audit.malaria_post_unresolved_district_rows` | source row | [MALARIA_SOURCE_METRIC_CONTRACT.md](contracts/MALARIA_SOURCE_METRIC_CONTRACT.md) |
| `surveillance_audit.malaria_post_unresolved_district_summary` | source district code/name | [MALARIA_SOURCE_METRIC_CONTRACT.md](contracts/MALARIA_SOURCE_METRIC_CONTRACT.md) |
| `surveillance_audit.malaria_post_source_name_variant_summary` | mapped source district/governorate name variant | [MALARIA_SOURCE_METRIC_CONTRACT.md](contracts/MALARIA_SOURCE_METRIC_CONTRACT.md) |
| `surveillance_audit.hf_catchment_bridge` | `catchment_id` | [POPULATION_DENOMINATOR_CONTRACT.md](contracts/POPULATION_DENOMINATOR_CONTRACT.md) |
| `surveillance_audit.population_villages_2026_raw` | raw CSV row | [POPULATION_DENOMINATOR_CONTRACT.md](contracts/POPULATION_DENOMINATOR_CONTRACT.md) |
| `surveillance_audit.population_village_year_patch` | `ppc_code + year` | [POPULATION_DENOMINATOR_CONTRACT.md](contracts/POPULATION_DENOMINATOR_CONTRACT.md) |
| `surveillance_audit.population_village_year_base` | `ppc_code + year` | [POPULATION_DENOMINATOR_CONTRACT.md](contracts/POPULATION_DENOMINATOR_CONTRACT.md) |
| `surveillance_audit.population_village_year` | `ppc_code + year` | [POPULATION_DENOMINATOR_CONTRACT.md](contracts/POPULATION_DENOMINATOR_CONTRACT.md) |
| `surveillance_audit.population_ppc_hf_year` | `ppc_code + hf_code + year` | [POPULATION_DENOMINATOR_CONTRACT.md](contracts/POPULATION_DENOMINATOR_CONTRACT.md) |
| `surveillance_audit.population_hf_year` | `hf_code + year` | [POPULATION_DENOMINATOR_CONTRACT.md](contracts/POPULATION_DENOMINATOR_CONTRACT.md) |
| `surveillance_audit.population_district_year` | `district_code_nmcp + year` | [POPULATION_DENOMINATOR_CONTRACT.md](contracts/POPULATION_DENOMINATOR_CONTRACT.md) |

## Contract Ownership

| concern | contract |
| --- | --- |
| Source joins, period semantics, and core metric extraction | [contracts/MALARIA_SOURCE_METRIC_CONTRACT.md](contracts/MALARIA_SOURCE_METRIC_CONTRACT.md) |
| Fact grains, joins, and analytical surface boundaries | [contracts/MALARIA_FACT_GRAIN_CONTRACT.md](contracts/MALARIA_FACT_GRAIN_CONTRACT.md) |
| Catchment/PPC denominator construction and allocation | [contracts/POPULATION_DENOMINATOR_CONTRACT.md](contracts/POPULATION_DENOMINATOR_CONTRACT.md) |
| Unresolved post facility retention and consumer exposure | [contracts/MALARIA_SYNTHETIC_FACILITY_CONTRACT.md](contracts/MALARIA_SYNTHETIC_FACILITY_CONTRACT.md) |
| First BI/dashboard presentation boundary | [contracts/MALARIA_BI_PRESENTATION_CONTRACT.md](contracts/MALARIA_BI_PRESENTATION_CONTRACT.md) |
| District and HF case/population metrics | [contracts/MALARIA_CASE_POPULATION_METRIC_BOUNDARY_CONTRACT.md](contracts/MALARIA_CASE_POPULATION_METRIC_BOUNDARY_CONTRACT.md) |
| HF alert signal and operating scope | [contracts/MALARIA_HF_ALERT_SIGNAL_CONTRACT.md](contracts/MALARIA_HF_ALERT_SIGNAL_CONTRACT.md) |
| EPI/status candidate acceptance boundary | [contracts/MALARIA_EPI_STATUS_BOUNDARY_CONTRACT.md](contracts/MALARIA_EPI_STATUS_BOUNDARY_CONTRACT.md) |
| Naming and compatible dimension columns | [contracts/SURVEILLANCE_NAMING_CONVENTION.md](contracts/SURVEILLANCE_NAMING_CONVENTION.md) |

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
