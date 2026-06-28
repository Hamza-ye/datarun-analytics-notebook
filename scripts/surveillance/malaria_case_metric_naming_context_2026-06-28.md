# Malaria Case Metric Naming Context

Date: 2026-06-28

Purpose: capture the meaning of old/raw malaria metric labels before building
readable analytical-layer facts. This is context, not a dashboard guide.

## Source Meaning Confirmed

The copied historical SQL confirms the data class mappings used in the pre-2023
pivot:

| raw prefix | data class | readable group |
| --- | --- | --- |
| `mls5` | `< 5y M`, `data_class_id = 3` | `male_under_5` |
| `mgt5` | `> 5y M`, `data_class_id = 6` | `male_over_5` |
| `fls5` | `< 5y F`, `data_class_id = 1` | `female_under_5` |
| `fgt5` | `> 5y F`, `data_class_id = 4` | `female_over_5` |
| `tf` | `Female`, `data_class_id = 7` | `female_total` |
| `pf` | `Pregnant`, `data_class_id = 8` | `pregnant` |

Important correction:

- `gt5` means `> 5y`, not `>= 5y`.

## Metric Suffix Meaning

| raw suffix | source column | readable metric |
| --- | --- | --- |
| `rpt_tt` | `rdt_examined` | `rdt_examined` |
| `rpt_pos` | `rdt_positive` | `rdt_positive` |
| `para_pf` | `rdt_pf` | `rdt_pf` |
| `para_pv` | `rdt_pv` | `rdt_pv` |
| `para_othr` | `rdt_other` | `rdt_other` |
| `mic_tt` | `mic_examined` | `microscopy_examined` |
| `mic_pos` | `mic_positive` | `microscopy_positive` |
| `pf` | `mic_pf` | `microscopy_pf` |
| `pv` | `mic_pv` | `microscopy_pv` |
| `po` | `mic_pother` | `microscopy_other` |
| `pm` | `mic_mix` | `microscopy_mixed` |
| `pc` | `probable_cases` | `probable_cases` |
| `ta` | `inpatienttotal` | `inpatient_admissions` |
| `da` | `deaths` | `inpatient_deaths` |

## Core Totals

Historical core totals use only class IDs:

```text
1, 3, 4, 6
```

That is:

- `female_under_5`
- `male_under_5`
- `female_over_5`
- `male_over_5`

The following data classes exist but are not included in the historical core
totals:

- `2 = < 5y`
- `5 = > 5y`
- `7 = Female`
- `8 = Pregnant`
- `9 = Total`

The analytical layer should keep this distinction visible: overall case totals
follow the historical core-total rule, while female/pregnant detail columns are
separate subgroup measures.

## Naming Strategy

Use readable names in analytical-layer facts and views:

```text
<population_group>_<diagnostic_or_case_metric>
```

Examples:

- `male_under_5_rdt_examined`
- `female_over_5_microscopy_positive`
- `female_total_rdt_positive`
- `pregnant_microscopy_examined`

Keep raw labels such as `mls5_rpt_tt` only in the source-normalized table:

- `surveillance_audit.malaria_period_source`

Do not expose those raw labels as the final analytical/dashboard contract.

