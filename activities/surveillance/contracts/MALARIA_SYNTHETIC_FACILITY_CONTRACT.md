# Malaria Synthetic Facility Contract

Status: accepted.

This contract defines how unresolved post-2023 facilities are retained,
identified, and exposed to consumers.

## Source Handling

Post-2023 facility matching uses:

```text
external.malaria_data_post_2023.hf_code
  -> dims.dim_health_facilities.hf_code_eidews
```

There is no fallback to `hf_code_mapped`.

Unresolved post facilities receive deterministic synthetic HF keys through:

- `surveillance_audit.malaria_post_facility_bridge`

The unresolved rows are retained in:

- `surveillance_audit.malaria_period_source`
- `surveillance.malaria_hf_period_fact`
- district aggregate facts when the source district is resolved

Unresolved district/source-code handling is separate. It is owned by
[MALARIA_SOURCE_METRIC_CONTRACT.md](MALARIA_SOURCE_METRIC_CONTRACT.md) and uses
district mapping statuses plus dedicated district QA tables.

## Consumer Rule

- Synthetic post facilities are retained in observed case totals because they
  are reported disease observations.
- Synthetic post facilities are not normal facility entities.
- Synthetic post facilities are not eligible for HF denominator or HF-rate
  metrics.
- Main facility ranking and facility-rate views must exclude
  `facility_is_synthetic = true` and require `has_hf_population_denominator`.
- District maps and district summaries may include synthetic rows when the
  source district is resolved, but any row with `synthetic_facility_rows > 0`
  must be annotated or filterable as not fully facility-resolved.
- If the source district code is unresolved, rows remain in additive national
  counts but must not be treated as denominator-qualified district entities.
- A strict resolved-only dashboard view must filter `synthetic_facility_rows = 0`
  at district grains.

## Consumer Fields

HF grain:

- `facility_is_synthetic`
- `hf_mapping_status`
- `district_mapping_status`
- `fact_population_quality_flag`
- `has_hf_population_denominator`
- `case_population_metric_status` on `surveillance.malaria_hf_year_fact`
- `case_population_metric_reason` on `surveillance.malaria_hf_year_fact`

District grains:

- `synthetic_facility_rows`
- `synthetic_facility_quality_rows`
- `hf_unresolved_hf_period_rows`
- `district_unresolved_hf_period_rows`
- `district_fact_population_quality_flag`
- `district_year_population_quality_flag`

QA-only tables:

- `surveillance_audit.malaria_post_unmatched_rows`
- `surveillance_audit.malaria_post_unmatched_district_summary`
- `surveillance_audit.malaria_post_synthetic_facility_surface`

Related district/source-code QA-only tables:

- `surveillance_audit.malaria_post_unresolved_district_rows`
- `surveillance_audit.malaria_post_unresolved_district_summary`
- `surveillance_audit.malaria_post_source_name_variant_summary`

These QA-only tables are not default public dashboard datasets.
