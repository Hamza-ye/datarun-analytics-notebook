# Malaria District-Period Fact Build

Date: 2026-06-28

## Purpose

Create the first district-facing analytical fact with readable metric names.

Source:

- `surveillance.malaria_hf_period_fact`
- `surveillance_audit.population_district_year`

Output:

- `surveillance.malaria_district_period_fact`

Grain:

```text
period_type + year + week + district_code
```

For `period_type = 'M'`, `week` is the source month number. For
`period_type = 'W'`, `week` is the epidemiological/source week number.

## Naming Policy

Raw source labels such as `mls5_rpt_tt`, `mgt5_mic_pos`, `tf_rpt_pos`, and
`pf_mic_tt` stay in `surveillance_audit.malaria_period_source` and
`surveillance.malaria_hf_period_fact`.

The HF-period fact and the district-period aggregate expose readable names, for
example:

- `male_under_5_rdt_examined`
- `male_over_5_microscopy_positive`
- `female_under_5_rdt_positive`
- `female_over_5_microscopy_examined`
- `female_total_rdt_positive`
- `pregnant_microscopy_positive`

Confirmed from historical SQL:

- `ls5` means `< 5y`.
- `gt5` means `> 5y`.
- `tf` means `Female`.
- `pf` means `Pregnant`.
- `rpt_tt` means `rdt_examined`.
- `rpt_pos` means `rdt_positive`.
- `mic_tt` means `microscopy_examined`.
- `mic_pos` means `microscopy_positive`.

## Validation

Validation script:

- [`activities/surveillance/scripts/10_check_malaria_district_period_fact.sql`](../scripts/10_check_malaria_district_period_fact.sql)

Expected checks:

- no duplicate district-period grain rows.
- yearly additive metric parity against `surveillance.malaria_hf_period_fact`.
- denominator quality profile visible by district-period row.
