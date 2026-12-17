# Malaria Source Semantics Profile

Date: 2026-07-05

Status: evidence profile with review outcome recorded; not an active contract.

Purpose: profile the malaria source tables before accepting or encoding the
metric extraction rule for `surveillance_audit.malaria_period_source`.

This profile is intentionally kept in [`provenance/`](./). The active surveillance
guide is the source for the accepted rule; SQL implementation should conform to
that active rule, not to this profile directly.

Review outcome recorded on 2026-07-05:

- 2017 is accepted as a narrow transition exception. Its confirmed burden is
  carried from class `9` as `pf + pv + mic_mix`.
- 2017 does not define the normal source metric rule and does not infer RDT,
  microscopy, tested, age, sex, or diagnostic subgroup detail.
- Female-total and pregnant values remain subgroup measures and are not added to
  core totals.

Implementation outcome recorded on 2026-07-05:

- [`07_build_malaria_period_source.sql`](../scripts/07_build_malaria_period_source.sql) carries source-normalized
  `confirmed_cases`, `rdt_examined_total`, and `mic_examined_total`.
- [`02_refresh_surveillance_canonical.sql`](../scripts/02_refresh_surveillance_canonical.sql) projects those core fields directly
  into `surveillance.malaria_hf_period_fact`.
- The 2026-07-05 refresh validated pre source-shape parity, post external
  parity, source-to-HF fact parity, district aggregate parity, and schema split
  checks without FAIL or WARN rows.

## Scope

Source tables profiled:

- `external.malaria_data_pre_2023`
- `external.malaria_data_post_2023`
- `external.m_data_classes`

Build surface checked during the profile:

- `surveillance_audit.malaria_period_source`

SQL evidence:

- [`activities/surveillance/scripts/07_build_malaria_period_source.sql`](../scripts/07_build_malaria_period_source.sql)
- [`activities/surveillance/scripts/08_check_malaria_period_source.sql`](../scripts/08_check_malaria_period_source.sql)

The profile queries were read-only against `datarun_meta`; the implementation
outcome above was appended after the repair and refresh.

## Pre-Repair Extraction Behavior

At profile time, [`07_build_malaria_period_source.sql`](../scripts/07_build_malaria_period_source.sql) built pre-2023 core totals
from only class IDs `1, 3, 4, 6`.

Those classes are:

| class id | class category | class name |
| ---: | --- | --- |
| 1 | `< 5y F` | `FLT5Y` |
| 3 | `< 5y M` | `MLT5Y` |
| 4 | `> 5y F` | `FGTE5Y` |
| 6 | `> 5y M` | `MGTE5Y` |

The source also contains:

| class id | class category | class name |
| ---: | --- | --- |
| 2 | `< 5y` | `MFLT5Y` |
| 5 | `> 5y` | `MFGTE5Y` |
| 7 | `Female` | `Female` |
| 8 | `Pregnant` | `Pregnant` |
| 9 | `Total` | `MF` |

This profile shows that the pre-repair class rule did not apply across all
pre-2023 years.

## Source Availability

| source | years present |
| --- | --- |
| `external.malaria_data_pre_2023` | 2011-2022 |
| `external.malaria_data_post_2023` | 2024-2026 |

There is no 2023 row in either profiled source table.

Post-2023 week availability:

| year | min week | max week | present weeks | missing weeks through max |
| ---: | ---: | ---: | ---: | --- |
| 2024 | 1 | 52 | 52 | none |
| 2025 | 1 | 52 | 52 | none |
| 2026 | 1 | 24 | 19 | 2, 16, 17, 18, 19 |

Source availability gaps are import/source-state facts. They should not be
encoded as zero disease activity.

## Pre-2023 Join And Period Coverage

The pre-2023 source has clean mechanical coverage for the build joins.

| year | source rows | missing district map | missing HF map | missing class map | bad week | bad month |
| ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| 2011 | 48,523 | 0 | 0 | 0 | 0 | 0 |
| 2012 | 65,110 | 0 | 0 | 0 | 0 | 0 |
| 2013 | 69,810 | 0 | 0 | 0 | 0 | 0 |
| 2014 | 63,163 | 0 | 0 | 0 | 0 | 0 |
| 2015 | 41,592 | 0 | 0 | 0 | 0 | 0 |
| 2016 | 50,604 | 0 | 0 | 0 | 0 | 0 |
| 2017 | 21,910 | 0 | 0 | 0 | 0 | 0 |
| 2018 | 55,396 | 0 | 0 | 0 | 0 | 0 |
| 2019 | 74,227 | 0 | 0 | 0 | 0 | 0 |
| 2020 | 70,164 | 0 | 0 | 0 | 0 | 0 |
| 2021 | 99,862 | 0 | 0 | 0 | 0 | 0 |
| 2022 | 120,110 | 0 | 0 | 0 | 0 | 0 |

The observed issue is metric/class selection, not row loss from joins.

## Pre-2023 Class Family Profile

| year | shape | rows | periods | confirmed in classes 1/3/4/6 | confirmed in classes 2/5 | confirmed in class 9 | class 9 pf | class 9 pv | female total confirmed | pregnant confirmed | age-class RDT positive | age-class microscopy positive | sex-age RDT positive | sex-age microscopy positive |
| ---: | --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| 2011 | pre monthly | 48,523 | 12 | 0 | 78,213 | 0 | 0 | 0 | 28,997 | 1,821 | 25,413 | 52,800 | 0 | 0 |
| 2012 | pre monthly | 65,110 | 12 | 0 | 106,050 | 0 | 0 | 0 | 40,058 | 3,041 | 39,448 | 66,602 | 0 | 0 |
| 2013 | pre monthly | 69,810 | 12 | 0 | 102,686 | 0 | 0 | 0 | 37,697 | 2,688 | 39,400 | 63,286 | 0 | 0 |
| 2014 | pre monthly | 63,163 | 12 | 0 | 86,778 | 0 | 0 | 0 | 32,808 | 2,034 | 35,020 | 51,758 | 0 | 0 |
| 2015 | pre monthly | 41,592 | 12 | 0 | 61,893 | 0 | 0 | 0 | 23,474 | 1,676 | 27,944 | 33,949 | 0 | 0 |
| 2016 | pre monthly | 50,604 | 12 | 0 | 87,412 | 0 | 0 | 0 | 30,776 | 3,015 | 48,963 | 38,449 | 0 | 0 |
| 2017 | pre weekly transition | 21,910 | 52 | 0 | 0 | 0 | 109,847 | 1,833 | 0 | 0 | 0 | 0 | 0 | 0 |
| 2018 | pre weekly | 55,396 | 51 | 0 | 140,105 | 0 | 0 | 0 | 55,907 | 6,411 | 56,455 | 83,650 | 0 | 0 |
| 2019 | pre weekly | 74,227 | 52 | 0 | 158,151 | 0 | 0 | 0 | 62,313 | 5,806 | 54,000 | 104,151 | 0 | 0 |
| 2020 | pre weekly | 70,164 | 52 | 0 | 153,992 | 0 | 0 | 0 | 63,234 | 4,534 | 56,777 | 97,215 | 0 | 0 |
| 2021 | pre weekly | 99,862 | 52 | 0 | 130,663 | 0 | 0 | 0 | 59,644 | 2,665 | 74,727 | 55,936 | 0 | 0 |
| 2022 | pre weekly | 120,110 | 52 | 107,510 | 0 | 0 | 0 | 0 | 0 | 557 | 0 | 0 | 68,209 | 39,301 |

Interpretation from evidence:

- `2011-2016` carry confirmed totals in aggregate age classes `2` and `5`, not
  in split sex/age classes `1`, `3`, `4`, and `6`.
- `2017` has class `9 = Total`; `confirmed_total`, `rdt_positive`, and
  `mic_positive` are zero, while `pf`, `pv`, and `mic_mix` are nonzero.
- `2018-2021` carry confirmed totals in aggregate age classes `2` and `5`.
- `2022` carries confirmed totals in split sex/age classes `1`, `3`, `4`, and
  `6`; pregnant rows exist as a subgroup.

## 2017 Transitional Source Detail

The repository's inherited bootstrap and current surveillance builds leave 2017
confirmed cases as zero because they use `rdt_positive + mic_positive`, and both
fields are zero for 2017. That inherited handling is parity evidence only; it
does not prove that zero is the correct disease-burden interpretation.

The 2017 source rows have one class only:

| class id | class category | rows | HFs | districts | weeks |
| ---: | --- | ---: | ---: | ---: | ---: |
| 9 | `Total` | 21,910 | 1,049 | 254 | 52 |

All 2017 source rows have zero `tested_total`, `confirmed_total`,
`rdt_positive`, `mic_positive`, `probable_cases`, and `inpatienttotal`.

The populated 2017 burden fields are:

| field | sum |
| --- | ---: |
| `pf` | 109,847 |
| `pv` | 1,833 |
| `mic_mix` | 2,322 |
| `deaths` | 37 |

The accepted 2017 transition confirmed total is:

```text
pf + pv + mic_mix = 114,002
```

`pf + pv` alone is incomplete for this source year because `mic_mix` is
populated.

Cross-year comparison of the candidate core class family:

| year | candidate core family | confirmed total | diagnostic positives | legacy species fields | diagnostic species detail | 2017 species candidate |
| ---: | --- | ---: | ---: | ---: | ---: | ---: |
| 2011 | classes `2/5` | 78,213 | 78,213 | 52,764 | 0 | 52,764 |
| 2012 | classes `2/5` | 106,050 | 106,050 | 66,601 | 1 | 66,598 |
| 2013 | classes `2/5` | 102,686 | 102,686 | 63,286 | 1 | 63,287 |
| 2014 | classes `2/5` | 86,778 | 86,778 | 51,752 | 16 | 51,768 |
| 2015 | classes `2/5` | 61,893 | 61,893 | 33,922 | 27 | 33,949 |
| 2016 | classes `2/5` | 87,412 | 87,412 | 39,621 | 70 | 39,691 |
| 2017 | class `9` | 0 | 0 | 111,680 | 2,322 | 114,002 |
| 2018 | classes `2/5` | 140,105 | 140,105 | 119,041 | 119,657 | 119,041 |
| 2019 | classes `2/5` | 158,151 | 158,151 | 153,722 | 154,260 | 153,722 |
| 2020 | classes `2/5` | 153,992 | 153,992 | 149,320 | 149,618 | 149,320 |
| 2021 | classes `2/5` | 130,663 | 130,663 | 128,705 | 129,926 | 128,705 |
| 2022 | classes `1/3/4/6` | 107,510 | 107,510 | 107,043 | 107,510 | 107,058 |

This comparison supports two conclusions:

- The normal source metric rule should use confirmed/diagnostic-positive fields
  for the source-year shape where those fields are populated.
- Accepting 2017 requires an explicit transition-year exception because its
  populated burden fields are species fields, not the normal confirmed or
  diagnostic-positive fields.

## Candidate Rule Impact

Before repair, the built source had zero extracted confirmed cases for
2011-2021. The evidence-backed repair target covered 2011-2016 and 2018-2022
regardless of the 2017 decision. At profile time, the remaining choice was
whether 2017 stayed zero or used the transition-year species candidate.

| year | periods | HFs | districts | candidate excluding 2017 exception | candidate including 2017 exception | pre-repair built confirmed |
| ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| 2011 | 12 | 2,091 | 270 | 78,213 | 78,213 | 0 |
| 2012 | 12 | 2,648 | 314 | 106,050 | 106,050 | 0 |
| 2013 | 12 | 2,650 | 312 | 102,686 | 102,686 | 0 |
| 2014 | 12 | 2,333 | 286 | 86,778 | 86,778 | 0 |
| 2015 | 12 | 1,630 | 198 | 61,893 | 61,893 | 0 |
| 2016 | 12 | 1,644 | 190 | 87,412 | 87,412 | 0 |
| 2017 | 52 | 1,049 | 254 | 0 | 114,002 | 0 |
| 2018 | 51 | 1,176 | 275 | 140,105 | 140,105 | 0 |
| 2019 | 52 | 1,255 | 276 | 158,151 | 158,151 | 0 |
| 2020 | 52 | 1,110 | 249 | 153,992 | 153,992 | 0 |
| 2021 | 52 | 1,240 | 193 | 130,663 | 130,663 | 0 |
| 2022 | 52 | 1,195 | 187 | 107,510 | 107,510 | 107,510 |

With 2017 included through `pf + pv + mic_mix`, its burden is spread
across 229 of 254 districts. District-level profile:

| profile | value |
| --- | ---: |
| districts | 254 |
| districts with candidate burden | 229 |
| candidate confirmed | 114,002 |
| minimum district candidate | 0 |
| median district candidate | 47 |
| maximum district candidate | 8,009 |
| deaths | 37 |

Top 2017 districts by candidate burden:

| governorate | district | district code | rows | HFs | candidate confirmed | pf | pv | mic_mix | deaths |
| --- | --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| Al Hudaydah | Alluheyah | 1802 | 184 | 5 | 8,009 | 8,008 | 1 | 0 | 0 |
| Al Hudaydah | Hays | 1819 | 100 | 3 | 5,576 | 5,576 | 0 | 0 | 0 |
| Hajjah | Bani Qa'is | 1724 | 221 | 7 | 5,502 | 5,456 | 38 | 8 | 6 |
| Hajjah | Abs | 1704 | 217 | 8 | 5,231 | 5,230 | 1 | 0 | 0 |
| Al Hudaydah | Zabid | 1824 | 246 | 5 | 5,218 | 5,152 | 66 | 0 | 0 |
| Al Hudaydah | At Tuhayat | 1826 | 259 | 10 | 4,396 | 4,396 | 0 | 0 | 1 |
| Al Hudaydah | Al Qanawis | 1806 | 229 | 5 | 4,091 | 3,927 | 19 | 145 | 0 |
| Al Hudaydah | Al Hawak | 1821 | 474 | 13 | 3,978 | 3,936 | 42 | 0 | 1 |
| Al Hudaydah | Al Garrahi | 1825 | 192 | 6 | 3,392 | 2,271 | 259 | 862 | 0 |
| Al Hudaydah | Az Zuhrah | 1801 | 83 | 2 | 3,297 | 3,297 | 0 | 0 | 0 |

Because EPI status uses rolling prior-year baselines, the 2017 choice would
affect any future accepted EPI build that uses 2017 as a historical observation.
This profile does not accept EPI status use.

## Fact Projection Implications

The source repair needs to include the HF-period fact projection, not only
`surveillance_audit.malaria_period_source`.

Before repair, fact projection behavior in
[`02_refresh_surveillance_canonical.sql`](../scripts/02_refresh_surveillance_canonical.sql) derived:

```text
rdt_positive_total =
  male_under_5 + male_over_5 + female_under_5 + female_over_5
  + female_total + pregnant

microscopy_positive_total =
  male_under_5 + male_over_5 + female_under_5 + female_over_5
  + female_total + pregnant
```

That adds subgroup measures to core sex/age totals where both are present.
It also misses the aggregate age classes `2/5` in years where those classes are
the total-bearing classes.

Pre-repair live HF-period fact profile:

| year | RDT cases | microscopy cases | confirmed cases | pre-repair RDT positive total | pre-repair microscopy positive total | female total RDT | female total microscopy | pregnant RDT | pregnant microscopy |
| ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| 2011 | null | null | 0 | 9,236 | 21,582 | 8,746 | 20,251 | 490 | 1,331 |
| 2012 | null | null | 0 | 16,411 | 26,688 | 15,054 | 25,004 | 1,357 | 1,684 |
| 2013 | null | null | 0 | 15,761 | 24,624 | 14,644 | 23,053 | 1,117 | 1,571 |
| 2014 | null | null | 0 | 14,077 | 20,765 | 13,324 | 19,484 | 753 | 1,281 |
| 2015 | null | null | 0 | 11,468 | 13,682 | 10,697 | 12,777 | 771 | 905 |
| 2016 | null | null | 0 | 17,992 | 15,799 | 16,323 | 14,453 | 1,669 | 1,346 |
| 2017 | null | null | 0 | 0 | 0 | null | null | null | null |
| 2018 | null | null | 0 | 23,045 | 39,273 | 20,960 | 34,947 | 2,085 | 4,326 |
| 2019 | null | null | 0 | 20,137 | 47,982 | 18,565 | 43,748 | 1,572 | 4,234 |
| 2020 | null | null | 0 | 22,389 | 45,379 | 20,945 | 42,289 | 1,444 | 3,090 |
| 2021 | null | null | 0 | 33,793 | 28,516 | 32,394 | 27,250 | 1,399 | 1,266 |
| 2022 | 68,209 | 39,301 | 107,510 | 68,628 | 39,439 | null | null | 419 | 138 |
| 2024 | 77,909 | 29,024 | 106,933 | 111,895 | 43,231 | 32,764 | 13,827 | 1,222 | 380 |
| 2025 | 67,417 | 24,766 | 92,183 | 96,126 | 36,847 | 27,810 | 11,789 | 899 | 292 |
| 2026 | 20,728 | 6,053 | 26,781 | 29,650 | 9,055 | 8,646 | 2,952 | 276 | 50 |

For 2022 and post-2023 rows, pre-repair positive totals exceeded core case
positives by the subgroup amounts. For 2011-2016 and 2018-2021, pre-repair fact
totals contained only female-total and pregnant subgroup values while core case
fields remained zero.

Candidate pre-2023 diagnostic totals from the evidence-backed class family
compared to pre-repair fact totals:

| year | candidate RDT examined | candidate RDT positive | candidate microscopy examined | candidate microscopy positive | pre-repair fact RDT examined total | pre-repair fact RDT positive total | pre-repair fact microscopy examined total | pre-repair fact microscopy positive total |
| ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| 2011 | 80,883 | 25,413 | 498,081 | 52,800 | 27,490 | 9,236 | 225,504 | 21,582 |
| 2012 | 138,473 | 39,448 | 627,636 | 66,602 | 59,173 | 16,411 | 284,588 | 26,688 |
| 2013 | 157,315 | 39,400 | 723,011 | 63,286 | 62,149 | 15,761 | 360,286 | 24,624 |
| 2014 | 141,438 | 35,020 | 643,396 | 51,758 | 53,351 | 14,077 | 297,270 | 20,765 |
| 2015 | 97,801 | 27,944 | 449,822 | 33,949 | 39,913 | 11,468 | 221,789 | 13,682 |
| 2016 | 146,673 | 48,963 | 772,584 | 38,449 | 56,244 | 17,992 | 462,510 | 15,799 |
| 2017 | 0 | 0 | 0 | 0 | 0 | 0 | 0 | 0 |
| 2018 | 266,824 | 56,455 | 574,100 | 83,650 | 114,644 | 23,045 | 283,362 | 39,273 |
| 2019 | 360,355 | 54,000 | 837,918 | 104,151 | 156,973 | 20,137 | 398,116 | 47,982 |
| 2020 | 395,704 | 56,777 | 791,076 | 97,215 | 197,013 | 22,389 | 395,957 | 45,379 |
| 2021 | 554,707 | 74,727 | 601,222 | 55,936 | 307,728 | 33,793 | 334,499 | 28,516 |
| 2022 | 622,911 | 68,209 | 528,853 | 39,301 | 647,380 | 68,628 | 551,283 | 39,439 |

Post-2023 top tested fields are not consistently populated:

| year | top RDTs tested | top Mic tested | top Total tested | top Total positive | sex/age RDT examined | sex/age microscopy examined | female total RDT examined | pregnant RDT examined |
| ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| 2024 | 0 | 0 | 0 | 0 | 600,633 | 548,541 | 292,575 | 18,288 |
| 2025 | 0 | 0 | 0 | 0 | 506,725 | 553,141 | 241,681 | 14,066 |
| 2026 | 117,778 | 99,169 | 216,947 | 18,214 | 185,249 | 153,988 | 91,487 | 5,953 |

Implication for the repair:

- core case fields should come from the accepted source-shape rule;
- subgroup fields should remain visible as subgroup fields;
- total diagnostic numerator/denominator fields used for positivity ratios
  should not be built by adding female-total or pregnant subgroup values to
  core totals;
- post-2023 tested-denominator handling needs an explicit source-shape rule
  because top tested fields are zero in 2024-2025 and nonzero but divergent in
  2026.

## Selected Pre-2023 Per-Class Metrics

| year | class id | class category | rows | confirmed total | RDT positive | microscopy positive | probable cases | pf | pv | admissions | deaths |
| ---: | ---: | --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| 2011 | 2 | `< 5y` | 13,662 | 16,900 | 5,233 | 11,667 | 10,801 | 11,634 | 38 | 1,395 | 26 |
| 2011 | 5 | `> 5y` | 15,001 | 61,313 | 20,180 | 41,133 | 36,414 | 40,805 | 287 | 4,868 | 43 |
| 2011 | 7 | `Female` | 14,032 | 28,997 | 8,746 | 20,251 | 16,855 | 20,108 | 135 | 2,368 | 28 |
| 2011 | 8 | `Pregnant` | 5,828 | 1,821 | 490 | 1,331 | 971 | 1,321 | 8 | 97 | 0 |
| 2012 | 2 | `< 5y` | 17,842 | 23,937 | 8,309 | 15,628 | 11,330 | 15,583 | 40 | 485 | 36 |
| 2012 | 5 | `> 5y` | 19,495 | 82,113 | 31,139 | 50,974 | 41,934 | 50,720 | 254 | 1,484 | 43 |
| 2012 | 7 | `Female` | 18,612 | 40,058 | 15,054 | 25,004 | 18,593 | 25,000 | 96 | 631 | 24 |
| 2012 | 8 | `Pregnant` | 9,161 | 3,041 | 1,357 | 1,684 | 1,764 | 1,667 | 6 | 44 | 0 |
| 2013 | 2 | `< 5y` | 19,505 | 20,901 | 7,990 | 12,911 | 9,896 | 12,846 | 64 | 413 | 0 |
| 2013 | 5 | `> 5y` | 20,963 | 81,785 | 31,410 | 50,375 | 36,597 | 50,032 | 344 | 788 | 0 |
| 2013 | 7 | `Female` | 20,077 | 37,697 | 14,644 | 23,053 | 16,527 | 22,970 | 83 | 447 | 0 |
| 2013 | 8 | `Pregnant` | 9,265 | 2,688 | 1,117 | 1,571 | 1,369 | 1,565 | 6 | 14 | 0 |
| 2014 | 2 | `< 5y` | 17,960 | 19,068 | 7,369 | 11,699 | 7,069 | 11,660 | 36 | 208 | 0 |
| 2014 | 5 | `> 5y` | 19,003 | 67,710 | 27,651 | 40,059 | 29,006 | 39,829 | 227 | 486 | 0 |
| 2014 | 7 | `Female` | 18,205 | 32,808 | 13,324 | 19,484 | 11,433 | 19,389 | 88 | 233 | 0 |
| 2014 | 8 | `Pregnant` | 7,995 | 2,034 | 753 | 1,281 | 631 | 1,274 | 7 | 2 | 0 |
| 2015 | 2 | `< 5y` | 11,827 | 14,614 | 5,835 | 8,779 | 4,786 | 8,722 | 56 | 146 | 0 |
| 2015 | 5 | `> 5y` | 12,298 | 47,279 | 22,109 | 25,170 | 19,839 | 24,968 | 176 | 462 | 0 |
| 2015 | 7 | `Female` | 11,878 | 23,474 | 10,697 | 12,777 | 8,977 | 12,713 | 51 | 221 | 0 |
| 2015 | 8 | `Pregnant` | 5,589 | 1,676 | 771 | 905 | 476 | 890 | 15 | 19 | 0 |
| 2016 | 2 | `< 5y` | 14,294 | 20,236 | 10,537 | 9,699 | 7,498 | 10,042 | 68 | 385 | 38 |
| 2016 | 5 | `> 5y` | 15,053 | 67,176 | 38,426 | 28,750 | 23,752 | 29,271 | 240 | 1,212 | 23 |
| 2016 | 7 | `Female` | 14,703 | 30,776 | 16,323 | 14,453 | 10,283 | 14,619 | 100 | 494 | 19 |
| 2016 | 8 | `Pregnant` | 6,554 | 3,015 | 1,669 | 1,346 | 442 | 1,368 | 13 | 2 | 0 |
| 2017 | 9 | `Total` | 21,910 | 0 | 0 | 0 | 0 | 109,847 | 1,833 | 0 | 37 |
| 2018 | 2 | `< 5y` | 14,657 | 48,918 | 19,534 | 29,384 | 21,626 | 42,195 | 2,148 | 1,125 | 23 |
| 2018 | 5 | `> 5y` | 19,513 | 91,187 | 36,921 | 54,266 | 51,021 | 71,366 | 3,332 | 2,904 | 24 |
| 2018 | 7 | `Female` | 15,504 | 55,907 | 20,960 | 34,947 | 31,313 | 46,318 | 1,652 | 1,169 | 11 |
| 2018 | 8 | `Pregnant` | 5,722 | 6,411 | 2,085 | 4,326 | 5,198 | 5,723 | 246 | 81 | 1 |
| 2019 | 2 | `< 5y` | 19,208 | 54,848 | 17,920 | 36,928 | 17,928 | 52,744 | 918 | 1,268 | 2 |
| 2019 | 5 | `> 5y` | 26,481 | 103,303 | 36,080 | 67,223 | 33,180 | 96,300 | 3,760 | 2,959 | 3 |
| 2019 | 7 | `Female` | 21,782 | 62,313 | 18,565 | 43,748 | 20,164 | 59,696 | 1,048 | 1,410 | 50 |
| 2019 | 8 | `Pregnant` | 6,756 | 5,806 | 1,572 | 4,234 | 4,178 | 5,611 | 64 | 248 | 6 |
| 2020 | 2 | `< 5y` | 18,086 | 49,026 | 16,944 | 32,082 | 12,030 | 46,817 | 810 | 857 | 1 |
| 2020 | 5 | `> 5y` | 24,971 | 104,966 | 39,833 | 65,133 | 26,575 | 99,051 | 2,642 | 2,264 | 5 |
| 2020 | 7 | `Female` | 21,127 | 63,234 | 20,945 | 42,289 | 17,575 | 60,252 | 942 | 859 | 1 |
| 2020 | 8 | `Pregnant` | 5,980 | 4,534 | 1,444 | 3,090 | 1,589 | 4,521 | 24 | 105 | 555 |
| 2021 | 2 | `< 5y` | 26,143 | 40,325 | 22,397 | 17,928 | 14,005 | 38,774 | 787 | 1,383 | 19 |
| 2021 | 5 | `> 5y` | 34,702 | 90,338 | 52,330 | 38,008 | 29,633 | 86,344 | 2,800 | 2,369 | 6 |
| 2021 | 7 | `Female` | 31,801 | 59,644 | 32,394 | 27,250 | 20,948 | 67,497 | 1,398 | 1,387 | 8 |
| 2021 | 8 | `Pregnant` | 7,216 | 2,665 | 1,399 | 1,266 | 2,238 | 3,166 | 30 | 105 | 2 |
| 2022 | 1 | `< 5y F` | 23,680 | 14,249 | 8,779 | 5,470 | 4,907 | 13,942 | 259 | 755 | 20 |
| 2022 | 3 | `< 5y M` | 25,065 | 15,967 | 9,738 | 6,229 | 5,237 | 15,654 | 267 | 814 | 8 |
| 2022 | 4 | `> 5y F` | 31,160 | 33,676 | 20,549 | 13,127 | 9,843 | 32,815 | 708 | 817 | 9 |
| 2022 | 6 | `> 5y M` | 33,768 | 43,618 | 29,143 | 14,475 | 11,199 | 41,756 | 1,642 | 1,615 | 4 |
| 2022 | 8 | `Pregnant` | 6,437 | 557 | 419 | 138 | 484 | 1,866 | 19 | 10 | 0 |

## Pre-Repair Built Source Totals

Before repair, the built surface had zero extracted core metrics for 2011-2021.

| year | period type | rows | periods | extracted RDT positive | extracted microscopy positive | extracted confirmed from diagnostics | extracted probable cases | extracted admissions | extracted deaths |
| ---: | --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| 2011 | M | 15,040 | 1-12 | 0 | 0 | 0 | 0 | 0 | 0 |
| 2012 | M | 19,557 | 1-12 | 0 | 0 | 0 | 0 | 0 | 0 |
| 2013 | M | 21,019 | 1-12 | 0 | 0 | 0 | 0 | 0 | 0 |
| 2014 | M | 19,086 | 1-12 | 0 | 0 | 0 | 0 | 0 | 0 |
| 2015 | M | 12,321 | 1-12 | 0 | 0 | 0 | 0 | 0 | 0 |
| 2016 | M | 15,146 | 1-12 | 0 | 0 | 0 | 0 | 0 | 0 |
| 2017 | W | 21,910 | 1-52 | 0 | 0 | 0 | 0 | 0 | 0 |
| 2018 | W | 20,899 | 2-52 | 0 | 0 | 0 | 0 | 0 | 0 |
| 2019 | W | 27,727 | 1-52 | 0 | 0 | 0 | 0 | 0 | 0 |
| 2020 | W | 26,026 | 1-52 | 0 | 0 | 0 | 0 | 0 | 0 |
| 2021 | W | 35,804 | 1-52 | 0 | 0 | 0 | 0 | 0 | 0 |
| 2022 | W | 37,692 | 1-52 | 68,209 | 39,301 | 107,510 | 31,186 | 4,001 | 41 |
| 2024 | W | 73,162 | 1-52 | 77,909 | 29,024 | 106,933 | 25,371 | 1,933 | 16 |
| 2025 | W | 94,153 | 1-52 | 67,417 | 24,766 | 92,183 | 21,342 | 1,259 | 11 |
| 2026 | W | 40,209 | 1-24 | 20,728 | 6,053 | 26,781 | 6,165 | 519 | 1 |

This confirmed that the pre-repair built surface was mechanically populated but
did not extract the observed pre-2022 source metrics into the core columns.

## Post-2023 Source Shape

Post-2023 carries top-level fields and detailed class-prefixed fields. In the
profiled imports, top-level diagnostic positives match the sum of sex/age detail
diagnostic positives.

| year | rows | weeks | top RDT positive | top microscopy positive | top confirmed from diagnostics | top probable cases | top total_caes | sex/age RDT detail | sex/age microscopy detail | female total RDT detail | female total microscopy detail | pregnant RDT detail | pregnant microscopy detail |
| ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| 2024 | 73,162 | 52 | 77,909 | 29,024 | 106,933 | 25,371 | 1,174,545 | 77,909 | 29,024 | 32,764 | 13,827 | 1,222 | 380 |
| 2025 | 94,153 | 52 | 67,417 | 24,766 | 92,183 | 21,342 | 1,081,208 | 67,417 | 24,766 | 27,810 | 11,789 | 899 | 292 |
| 2026 | 40,209 | 19 | 20,728 | 6,053 | 26,781 | 6,165 | 345,402 | 20,728 | 6,053 | 8,646 | 2,952 | 276 | 50 |

`total_caes` is much larger than diagnostic positives. This profile does not
assign it the meaning of confirmed cases.

## Post-2023 Resolution Profile

The current post policy uses `post.hf_code -> dim_health_facilities.hf_code_eidews`
and keeps unresolved rows with synthetic facility keys.

| year | source rows | unresolved district rows | unresolved HF rows | unresolved but `hf_code` matches dimension `hf_code` | unresolved but `hf_code` matches dimension `hf_code_mapped` | unresolved confirmed cases | unresolved probable cases |
| ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| 2024 | 73,162 | 50 | 3,234 | 2,358 | 412 | 4,194 | 498 |
| 2025 | 94,153 | 60 | 3,387 | 2,351 | 349 | 4,233 | 523 |
| 2026 | 40,209 | 3 | 1,242 | 856 | 128 | 481 | 56 |

Keeping unresolved rows preserves observed reported burden and provides a QA
surface for mapping work. Using unresolved rows for denominator/rate/status
outputs would require a separate eligibility decision because their facility or
district context is not fully resolved.

## Findings Feeding The Accepted Source Rule

1. The pre-2023 period and join mechanics are clean for the profiled data.
2. The pre-repair pre-2023 core metric extraction rule was not valid for all
   pre-2023 years.
3. The source shape changes by year:
   - 2011-2016: monthly, aggregate age classes `2` and `5` carry confirmed
     totals.
   - 2017: weekly transitional `Total` class with nonzero `pf`, `pv`, and
     `mic_mix`, but zero `confirmed_total`, `rdt_positive`, and `mic_positive`.
   - 2018-2021: weekly, aggregate age classes `2` and `5` carry confirmed
     totals.
   - 2022: weekly, split sex/age classes `1`, `3`, `4`, and `6` carry confirmed
     totals.
   - 2024 onward: post-2023 shape with top-level diagnostic totals and expanded
     detail columns.
4. Female total and pregnant classes are subgroup measures in the profiled
   pre-2023 rows. Adding them to age or sex/age core totals would double count.
5. EPI/status surfaces should remain provisional until manager-reviewed EPI
   logic is accepted.

## Non-Decisions

This profile does not replace the active source rule in
[`activities/surveillance/contracts/MALARIA_SOURCE_METRIC_CONTRACT.md`](../contracts/MALARIA_SOURCE_METRIC_CONTRACT.md).

This profile does not change the unresolved post-facility policy.

This profile does not accept BI/dashboard use of EPI status.

## Answered Review Decisions

1. The accepted confirmed-case extraction rule follows the observed source shape
   by year family, not a single class family across all years.
2. The accepted 2017 confirmed burden is class `9` `pf + pv + mic_mix`.
3. EPI status remains provisional and not decision-facing. The source rule is
   rebuilt; the remaining acceptance boundary is EPI method and presentation
   authority.

## Answered Downstream Consumer Decision

1. Unresolved post facilities are included in observed case totals because they
   are reported disease observations.
2. Synthetic post facility keys are not normal facility entities and are not
   eligible for HF denominator or HF-rate metrics.
3. District aggregates may include synthetic rows when the source district is
   resolved, but dashboard consumers must expose or filter
   `synthetic_facility_rows`.
4. EPI/status use remains provisional and outside the first decision-facing
   dashboard boundary.
