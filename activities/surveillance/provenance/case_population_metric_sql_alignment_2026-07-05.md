# Case-Population Metric SQL Alignment

Date: 2026-07-05

Status: superseded SQL alignment evidence for
[`../contracts/MALARIA_CASE_POPULATION_METRIC_BOUNDARY_CONTRACT.md`](../contracts/MALARIA_CASE_POPULATION_METRIC_BOUNDARY_CONTRACT.md).

Superseded by the 2026-07-07 denominator coverage and surface-demotion passes.
The accepted warning status is now `eligible_with_warning`, not
`valid_with_warning`, and district hard-table rollups are paused/demoted. Keep
the counts below as historical evidence only.

## Refresh

The full surveillance refresh completed successfully using:

```text
SSH_HOST=nmcp@postgresql.lab SSH_OPTS='-o BatchMode=yes' activities/surveillance/refresh_surveillance_canonical.sh
```

The default wrapper target `nmcp@192.168.1.210` was not reachable from the
sandboxed environment; the same SQL sequence succeeded through
`nmcp@postgresql.lab`.

## Row Counts

| object | rows |
| --- | ---: |
| `surveillance.malaria_hf_period_fact` | 479,751 |
| `surveillance.malaria_hf_year_fact` | 26,713 |
| `surveillance.malaria_district_period_fact` | 87,977 |
| `surveillance.malaria_district_year_fact` | 3,684 |

## HF-Year Metric Status

| status | reason | HF-years | HFs | confirmed cases |
| --- | --- | ---: | ---: | ---: |
| `eligible` | `OK` | 3,981 | 928 | 233,507 |
| `valid_with_warning` | `HF_HAS_SHARED_PPC_ALLOCATION` | 413 | 94 | 5,417 |
| `counts_only` | `HF_HAS_MISSING_PPC_POPULATION` | 2,158 | 466 | 207,562 |
| `counts_only` | `NO_HF_POPULATION_DENOMINATOR` | 5 | 1 | 107 |
| `counts_only` | `NO_HF_POPULATION_SURFACE` | 3,344 | 1,096 | 162,561 |
| `counts_only` | `OUTSIDE_DENOMINATOR_RANGE` | 16,476 | 4,073 | 935,290 |
| `counts_only` | `SYNTHETIC_FACILITY` | 336 | 178 | 8,908 |

## District-Year Metric Status

| status | reason | district-years | districts | confirmed cases |
| --- | --- | ---: | ---: | ---: |
| `eligible` | `OK` | 7 | 4 | 135 |
| `valid_with_warning` | `HAS_HF_WITHOUT_POPULATION_SURFACE` | 170 | 35 | 42,476 |
| `valid_with_warning` | `HAS_SHARED_PPC_ALLOCATION` | 2 | 1 | 4 |
| `counts_only` | `DISTRICT_DENOMINATOR_HAS_MISSING_POPULATION` | 1,022 | 190 | 567,945 |
| `counts_only` | `NO_DISTRICT_POPULATION_DENOMINATOR` | 108 | 69 | 7,502 |
| `counts_only` | `OUTSIDE_DENOMINATOR_RANGE` | 2,375 | 328 | 935,290 |

## Surface Shape

Case/population rate columns now exist only on year-grain metric surfaces:

- `surveillance.malaria_hf_year_fact`
- `surveillance.malaria_district_year_fact`

They do not exist on:

- `surveillance.malaria_district_period_fact`
- `surveillance.malaria_hf_period_fact`

## Checks

The refresh ran and passed:

- canonical surveillance checks.
- district-period checks, including absence of scaled case/population rate
  columns.
- district-year checks, including metric status and counts-only rate null
  checks.
- EPI status checks.
- schema split checks with `surveillance.malaria_hf_year_fact` as an expected
  BI-facing surface.
