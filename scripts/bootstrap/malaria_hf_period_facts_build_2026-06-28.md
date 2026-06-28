# Malaria HF-Period Fact Build

Date: 2026-06-28

Purpose:

- build a canonical HF-period malaria fact that keeps source case totals intact.
- join malaria rows to the new allocated HF/year population denominator.
- preserve population quality flags before building district facts and EPI status layers.

## Built DB Object

Materialized view:

- `analytics.mv_malaria_hf_period_facts`

Scripts:

- [build_malaria_hf_period_facts.sql](/home/hamza/datarun_analytics/scripts/bootstrap/build_malaria_hf_period_facts.sql)
- [check_malaria_hf_period_facts.sql](/home/hamza/datarun_analytics/scripts/bootstrap/check_malaria_hf_period_facts.sql)

Source-normalized input:

- `analytics.mv_malaria_post_pre_2023_wide`

Population input:

- `analytics.mv_hf_population_year`

Note:

- This is a new canonical fact and does not replace the existing Superset view/fact yet.
- The existing merged malaria MV is used as the current source-normalization layer for this phase.

## Build Result

```text
analytics.mv_malaria_hf_period_facts: 468,789 rows
```

Grain:

```text
period_type + year + week + hf_code
```

## Validation Summary

| check | status | notes |
| --- | --- | --- |
| row count parity vs `mv_malaria_post_pre_2023_wide` | PASS | `468,789 / 468,789` |
| duplicate grain keys | PASS | `0` duplicates |
| yearly `pos_rdt` parity | PASS | all yearly diffs `0` |
| yearly `pos_mic` parity | PASS | all yearly diffs `0` |
| yearly `probable_cases` parity | PASS | all yearly diffs `0` |
| yearly admissions parity | PASS | all yearly diffs `0` |
| yearly deaths parity | PASS | all yearly diffs `0` |

## Population Coverage By Year

| year | fact rows | with population surface | with denominator | population OK | shared PPC | missing PPC pop | no pop surface | synthetic facility | confirmed cases | confirmed with denominator |
| ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| 2011 | 15,040 | 0 | 0 | 0 | 0 | 0 | 15,040 | 0 | 0 | NULL |
| 2012 | 19,557 | 0 | 0 | 0 | 0 | 0 | 19,557 | 0 | 0 | NULL |
| 2013 | 21,019 | 0 | 0 | 0 | 0 | 0 | 21,019 | 0 | 0 | NULL |
| 2014 | 19,086 | 0 | 0 | 0 | 0 | 0 | 19,086 | 0 | 0 | NULL |
| 2015 | 12,321 | 0 | 0 | 0 | 0 | 0 | 12,321 | 0 | 0 | NULL |
| 2016 | 15,146 | 0 | 0 | 0 | 0 | 0 | 15,146 | 0 | 0 | NULL |
| 2017 | 21,910 | 0 | 0 | 0 | 0 | 0 | 21,910 | 0 | 0 | NULL |
| 2018 | 20,899 | 0 | 0 | 0 | 0 | 0 | 20,899 | 0 | 0 | NULL |
| 2019 | 27,727 | 0 | 0 | 0 | 0 | 0 | 27,727 | 0 | 0 | NULL |
| 2020 | 26,026 | 15,745 | 15,745 | 9,414 | 664 | 5,667 | 10,281 | 0 | 0 | 0 |
| 2021 | 35,804 | 27,857 | 27,852 | 16,675 | 755 | 10,422 | 7,947 | 0 | 0 | 0 |
| 2022 | 37,692 | 29,646 | 29,609 | 17,783 | 667 | 11,159 | 8,046 | 0 | 107,510 | 82,591 |
| 2024 | 73,162 | 49,358 | 49,306 | 29,940 | 2,637 | 16,729 | 20,570 | 3,234 | 106,933 | 84,030 |
| 2025 | 94,153 | 61,630 | 61,579 | 38,507 | 3,424 | 19,648 | 29,136 | 3,387 | 92,183 | 71,761 |
| 2026 | 29,247 | 18,699 | 18,685 | 11,768 | 1,143 | 5,774 | 9,650 | 898 | 20,747 | 15,753 |

## Fact Population Quality Profile

| quality flag | rows | HF count | confirmed cases |
| --- | ---: | ---: | ---: |
| `OK` | 124,087 | 928 | 126,809 |
| `HF_HAS_MISSING_PPC_POPULATION` | 69,399 | 466 | 124,260 |
| `HF_HAS_SHARED_PPC_ALLOCATION` | 9,290 | 94 | 3,066 |
| `NO_HF_POPULATION_DENOMINATOR` | 159 | 1 | 107 |
| `NO_HF_POPULATION_SURFACE` | 258,335 | 4,521 | 64,325 |
| `SYNTHETIC_FACILITY` | 7,519 | 174 | 8,806 |

## Interpretation

The fact is arithmetically safe:

- no case rows were dropped.
- core malaria counts reconcile exactly to the merged source.
- population denominators are joined only where available for 2020-2026.

Known limitations:

- the population spine currently covers 2020-2026 only, so 2011-2019 rows have no denominator.
- some 2020-2026 rows still lack population surface or denominator.
- synthetic post facilities remain preserved but have no population denominator.
- rows with shared PPC allocation are flagged and should be interpreted cautiously.

## Next Viable Work

1. Build `analytics.mv_malaria_district_period_facts` from this HF-period fact.
2. Join district denominators from `analytics.mv_district_population_year`.
3. Keep district facts additive and use ratio-of-sums metrics.
4. Then build annual/weekly EPI status layers.
