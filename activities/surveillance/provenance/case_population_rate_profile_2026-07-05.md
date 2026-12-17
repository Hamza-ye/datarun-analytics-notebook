# Case-Population Rate Profile

Date: 2026-07-05

Status: pre-alignment profiling evidence for
[`../contracts/MALARIA_CASE_POPULATION_METRIC_BOUNDARY_CONTRACT.md`](../contracts/MALARIA_CASE_POPULATION_METRIC_BOUNDARY_CONTRACT.md).
Post-alignment evidence is in
[case_population_metric_sql_alignment_2026-07-05.md](case_population_metric_sql_alignment_2026-07-05.md).

## Reason For Profile

Management requested HF-level case/population metrics in addition to district
reporting. This profile checks whether the current district rollups are parked
and whether HF-level rates can be safely exposed without corrupting denominator
semantics.

## District Rollup Standing

District rollups are not parked.

Current accepted district surfaces:

- `surveillance.malaria_district_period_fact`
- `surveillance.malaria_district_year_fact`

They remain useful for district maps, trends, and annual summaries. District
case/population rates still need denominator quality filtering and correct
aggregation grain.

## Repeated Denominator Risk

Population denominator values are annual values attached to period rows. For
annual or multi-period rate charts, direct `sum(population)` over period facts
counts the same annual population more than once.

This affects both:

- `surveillance.malaria_hf_period_fact.hf_population_year`
- `surveillance.malaria_district_period_fact.district_population_year`

Use an annual grain dataset/view, or equivalent SQL, when the dashboard shows
annual or multi-period rates.

## HF-Year Quality Profile

HF-period quality flags are stable within `hf_code + year` in the current data:

| check | result |
| --- | ---: |
| HF-years with more than one population quality flag | 0 |

HF-year case and denominator profile:

| group | HF-years | confirmed cases | population |
| --- | ---: | ---: | ---: |
| `OK` | 3,981 | 233,507 | 34,620,125.23 |
| `HF_HAS_SHARED_PPC_ALLOCATION` | 413 | 5,417 | 12,897,196.20 |
| `HF_HAS_MISSING_PPC_POPULATION` | 2,158 | 207,562 | 21,935,643.17 |
| `NO_HF_POPULATION_DENOMINATOR` | 5 | 107 | 0 |
| `NO_HF_POPULATION_SURFACE` | 19,820 | 1,097,851 | 0 |
| `SYNTHETIC_FACILITY` | 336 | 8,908 | 0 |

Interpretation:

- `OK` is the clean public HF rate set.
- `HF_HAS_SHARED_PPC_ALLOCATION` can be shown as valid with warning because the
  denominator exists but is allocated across shared PPCs.
- `HF_HAS_MISSING_PPC_POPULATION` should not be public rate eligible because
  denominator is partial and can inflate rates.
- `NO_HF_POPULATION_SURFACE`, `NO_HF_POPULATION_DENOMINATOR`, and
  `SYNTHETIC_FACILITY` are not HF-rate eligible.

## District-Year Quality Profile

District-year rollups are retained, but many district-year rows are not clean
denominator rows.

Current denominator issues include:

- historical rows before 2020 have no denominator.
- many post-2020 district-year rows include HFs without population surface.
- some rows include missing PPC population or shared PPC allocation.

This does not park the district rollups. It constrains which district rows can
be used for public rate metrics.

## Verdict

- District rollups stay accepted and are not parked.
- HF case/population metrics are accepted with eligibility constraints.
- Public HF rates should use `OK` rows; `HF_HAS_SHARED_PPC_ALLOCATION` may be
  included only with explicit warning/labeling.
- HF rows with missing/absent/synthetic denominators remain counts-only for
  public dashboard use.
- Annual or multi-period HF rates need an HF-year dataset/view or equivalent SQL
  that counts `hf_population_year` once per `hf_code + year`.
