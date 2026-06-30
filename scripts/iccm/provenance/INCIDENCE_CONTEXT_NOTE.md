# ICCM CHV/Catchment Incidence Context Note

Date: 2026-06-30

Purpose: preserve the current incidence-design context without adding incidence
to the active Superset dashboard scope yet.

## Short Answer

For ICCM, the cleanest population-rate concept is not incidence "per CHV as a
person". It is reported CHV cases per population served through the CHV's
assigned catchment responsibility.

The current model can support a useful CHV/catchment burden KPI, but the metric
name and denominator contract must be explicit. If the denominator is the raw
sum of a CHV's assigned catchment populations, the metric is useful for CHV
workload/burden context but is not additive across CHVs. If shared catchment
population is split across active CHVs, the result is more additive, but the
split is an allocation policy rather than a source fact.

## Current Data Shape

Profiled from the active `iccm_work` and `surveillance_audit` tables on
2026-06-30.

| area | current observation |
| --- | ---: |
| active CHV assignment/catchment rows | 2,666 |
| active CHV teams with catchments | 2,019 |
| active roster catchments | 2,403 |
| CHV teams with more than one catchment | 622 |
| maximum catchments per CHV | 8 |
| catchments assigned to more than one CHV | 226 |
| maximum CHVs per catchment | 5 |
| assignment rows on shared catchments | 489 |

Population coverage through
`chv_assignment_roster.catchment_org_unit_code =
surveillance_audit.population_village_year.ppc_code`:

| population year coverage | current observation |
| --- | ---: |
| active roster catchments | 2,403 |
| catchments with population rows for 2020-2026 | 2,402 |
| catchments with usable denominator per year | 2,390 |
| catchments with non-usable denominator per year | 12 |
| catchments with no population row | 1 |

Observed service-volume impact:

| year | service rows | positives | rows with usable population | positives with usable population | rows on shared catchments | positives on shared catchments |
| ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| 2025 | 14 | 10 | 14 | 10 | 4 | 3 |
| 2026 | 479 | 897 | 473 | 882 | 68 | 216 |

The 2026 service rows without a usable population denominator are all on
catchment code `31013310811`: 6 service rows, 50 tested cases, and 15 positive
cases.

## Denominator Options

### 1. Catchment Reported Incidence

Grain:

```text
catchment + year or catchment + month
```

Numerator:

```text
sum(CHV reported positive cases for the catchment)
```

Denominator:

```text
catchment population for the same year
```

This is the cleanest population-rate option inside the current ICCM scope
because it avoids splitting catchment population between CHVs. It can roll up to
district by summing cases and summing each catchment/year population once.

### 2. CHV Assigned-Catchment Burden Rate

Grain:

```text
CHV + assigned catchment + year/month, or CHV + year/month after summing assigned catchments
```

Numerator:

```text
CHV reported positive cases
```

Denominator:

```text
sum of populations for the catchments assigned to that CHV
```

This answers: "How much reported positive case burden is observed for this CHV
relative to the population in the catchments assigned to the CHV?"

It is useful as a CHV workload/burden KPI. It should not be summed across CHVs
because shared catchments duplicate population.

Current 2026 denominator effect:

| denominator view | population |
| --- | ---: |
| raw assigned catchment population summed across CHVs | 1,013,735.10 |
| unique active catchment population | 857,976.80 |
| duplicate population from shared catchments | 155,758.30 |

The raw assigned denominator overstates the unique catchment population by about
18.2% in 2026 when summed across CHVs.

### 3. CHV Allocated-Population Rate

Grain:

```text
CHV + assigned catchment + year/month
```

Numerator:

```text
CHV reported positive cases
```

Denominator:

```text
catchment population divided across active CHVs assigned to the same catchment
```

This can be additive across CHVs, but the allocation rule must be approved. An
equal split is simple and reconciles to the unique catchment population, but it
is not proven by the source system.

## Recommended Contract For Later Build

Do not add incidence to the current dashboard yet.

When incidence is picked up, build it as a separate thin surface instead of
placing denominator logic directly in Superset charts.

Suggested first surface:

```text
iccm_work.chv_catchment_population_year
```

Suggested grain:

```text
assignment_scope_key + chv_team_uid + catchment_org_unit_code + year
```

Suggested minimal columns:

| column | purpose |
| --- | --- |
| `assignment_scope_key` | links to CHV roster assignment/catchment |
| `chv_team_uid` | CHV team key |
| `catchment_org_unit_code` | population join key / PPC code |
| `year` | population year |
| `catchment_population_year` | raw catchment denominator |
| `active_chv_count_for_catchment` | denominator allocation context |
| `allocated_chv_population_year` | optional, only if equal-split allocation is approved |
| `population_quality_flag` | denominator source quality from population surface |
| `use_in_denominator` | whether the population value is usable |

Then build one of these BI-facing incidence surfaces:

| surface | best use |
| --- | --- |
| `chv_catchment_reported_incidence_month` | catchment-level reported incidence and district rollup without CHV allocation |
| `chv_reported_burden_month` | CHV burden/workload KPI using assigned catchment population |
| `chv_allocated_reported_incidence_month` | CHV-level allocated denominator rate, only after allocation policy approval |

## Superset Rule

Do not calculate population incidence by joining yearly population directly to
monthly service rows inside ad hoc Superset charts. The yearly denominator will
be repeated across months and can be summed incorrectly.

For monthly views, expose the yearly population on a pre-shaped dataset and use
metric names that state the contract, for example:

```text
reported_positive_cases_per_1k_assigned_population
reported_positive_cases_per_1k_allocated_population
reported_positive_cases_per_1k_catchment_population
```

For annual or YTD views, compute numerator totals first and attach the
population denominator once for the same geography/year.

## Out Of Current Scope

HF + CHV combined incidence is important, but it is a later contract. It needs:

- a single denominator geography, usually HF service area or district.
- a numerator policy for combining HF cases and CHV cases.
- a decision on whether CHV-referred cases may also appear in HF case counts.
- deduplication or explicit interpretation if the same patient can appear in
  both CHV and HF sources.

The current ICCM work should preserve CHV/catchment/HF relationship context, but
should not present combined HF + CHV incidence until that broader contract is
approved.
