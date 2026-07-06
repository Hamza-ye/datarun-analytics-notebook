# Malaria Source Metric Contract

Status: accepted.

This contract defines source joins, period semantics, and the accepted source
metric extraction rule for malaria case facts.

## Sources

Case sources:

- `external.malaria_data_pre_2023`
- `external.malaria_data_post_2023`

Source-normalized substrate:

- `surveillance_audit.malaria_period_source`

The normalized substrate carries one row per:

```text
period_type + year + week + hf_code
```

## Source Joins

Pre-2023 joins:

| source | target | join | behavior |
| --- | --- | --- | --- |
| `external.malaria_data_pre_2023` | `dims.district_codes_mapping` | `district_id_nmcp::text = district_code_nmcp::text` | inner join |
| `external.malaria_data_pre_2023` | `dims.dim_health_facilities` | `hf_code_link::text = hf_code::text` | inner join |
| `external.malaria_data_pre_2023` | `external.m_data_classes` | `class_name_short = data_class_category` | inner join |

Post-2023 joins:

| source | target | join | behavior |
| --- | --- | --- | --- |
| `external.malaria_data_post_2023` | `dims.dim_health_facilities` | `hf_code::text = hf_code_eidews::text` | left join |
| `external.malaria_data_post_2023` | `dims.district_codes_mapping` | `dis_code::text = district_code_heram_who_::text` | left join |
| `external.malaria_data_post_2023` | `surveillance_audit.malaria_post_facility_bridge` | `disease_id` | one row per source row |

Rules:

- Pre-2023 rows use inner joins. Unmapped pre rows do not enter the normalized
  source.
- Post-2023 rows are retained. Unresolved facilities receive deterministic
  synthetic HF keys under the synthetic facility contract.
- Post district mapping uses `dis_code -> district_code_heram_who_`.
- Mapped post district/governorate labels use NMCP mapped labels from
  `dims.district_codes_mapping`, not raw post source spellings.
- Unmapped post district codes are retained with `UNRESOLVED_DH_*` district
  codes, neutral BI-facing labels, and `district_mapping_status` values.
- Raw post `dis_code`, `gov_code`, `dis_name`, and `gov_name` are exposed in
  QA/audit surfaces, not default BI filters.
- No fallback from post `hf_code` to `hf_code_mapped` is used.
- Raw metric abbreviations stay in `surveillance_audit.malaria_period_source`.
  BI-facing facts expose readable metric names.

## Post Source QA Surfaces

Unresolved post facility QA:

- `surveillance_audit.malaria_post_unmatched_rows`
- `surveillance_audit.malaria_post_unmatched_district_summary`
- `surveillance_audit.malaria_post_synthetic_facility_surface`

Unresolved post district/source-code QA:

- `surveillance_audit.malaria_post_unresolved_district_rows`
- `surveillance_audit.malaria_post_unresolved_district_summary`
- `surveillance_audit.malaria_post_source_name_variant_summary`

`malaria_post_unmatched_district_summary` is a compatibility surface grouped by
source district over synthetic/unmatched HF rows. It is not the full unresolved
district-code QA surface.

Accepted status fields:

- `district_mapping_status`: `mapped`, `unresolved_district_code`,
  `blank_source_district_code`
- `hf_mapping_status`: `mapped`, `unresolved_hf_code`,
  `blank_source_hf_code`
- `district_source_name_status`: `source_name_matches_mapping`,
  `source_name_variant`, or `NULL`

## Period Semantics

- `2011-2016` pre rows are monthly and use `period_type = 'M'`.
- `2017` onward pre rows are weekly and use `period_type = 'W'`.
- Post rows are weekly and use `period_type = 'W'`.
- In inherited period fields, `week` stores month number for monthly rows and
  week number for weekly rows.

## Accepted Core Metric Rule

The accepted core metric extraction rule follows the observed source shape:

- `2011-2016`: monthly pre rows, aggregate age classes `2` and `5`.
- `2017`: weekly transition exception, class `9` only. Carry confirmed burden
  from `pf + pv + mic_mix`; do not infer RDT, microscopy, tested, age, sex, or
  diagnostic subgroup fields for this year.
- `2018-2021`: weekly pre rows, aggregate age classes `2` and `5`.
- `2022`: weekly pre rows, split sex/age classes `1`, `3`, `4`, and `6`.
- Imported years in `external.malaria_data_post_2023`: post rows, top-level
  diagnostic-positive fields for core positives and sex/age detail fields for
  examined totals unless a later accepted source rule supersedes this.

Female-total and pregnant measures are subgroup measures. They remain visible as
subgroup fields and are not added to core totals.

Missing source years and missing imported weeks are source-availability gaps,
not zero disease activity. Post-source validation must derive the expected year
set from `external.malaria_data_post_2023`, not from a hard-coded calendar
boundary.

## Evidence

The accepted evidence profile is:

- [../provenance/malaria_source_semantics_profile_2026-07-05.md](../provenance/malaria_source_semantics_profile_2026-07-05.md)
