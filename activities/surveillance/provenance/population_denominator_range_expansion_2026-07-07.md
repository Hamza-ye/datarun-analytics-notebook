# Population Denominator Range Expansion

Date: 2026-07-07

Status: implementation and validation record for expanding accepted malaria
denominator years from `2020-2026` to `2018-2026`.

## Decision

The accepted denominator range is expanded to `2018-2026`.

This is not a change to the population source authority. The denominator source
priority remains:

1. active manual patch in `surveillance_audit.population_village_year_patch`;
2. 2004/2022 population anchors from dimensions using CAGR;
3. missing/unusable denominator if no approved source qualifies.

The `Population_village_2026.csv` import remains raw QA evidence only. Its
available annual columns cover `2020-2026`; therefore 2018 and 2019 denominator
values must be understood as anchor/CAGR-derived years, not CSV-derived years.

## Rationale

The previous `2020-2026` range came from the available raw CSV year columns and
was then promoted into the denominator contract. That was too narrow for the
weekly NMCP reporting-continuity scope, which starts in 2018.

Because the accepted denominator authority is the 2004/2022 anchor CAGR method,
building 2018 and 2019 from the same anchors is consistent with the current
population model and avoids creating an artificial alert-signal baseline gap.

## Expected Signal Effect

The HF alert signal requires same-HF, same-period, prior-year observations with
eligible denominator status.

With accepted 2018 and 2019 denominator years:

- 2021 rows can potentially use 2018, 2019, and 2020 as a 3-year baseline.
- 2022 rows can potentially use 2018, 2019, 2020, and 2021.
- 2023 and later remain eligible under the same rule, with more prior evidence
  where the same HF/week exists.

Rows still remain `insufficient_baseline` when the same HF/week does not have
enough prior denominator-qualified observations. Rows still remain
`insufficient_denominator` when their own HF-year denominator is not eligible.

## Guardrails

- No fallback from `dims.hfs_catchments.hf_code` to `hf_code_link` is accepted.
- CSV values are not automatic denominator authority.
- Additive case counts remain visible regardless of denominator eligibility.
- Rate and signal eligibility still require `eligible` or
  `eligible_with_warning` denominator status.
- Dashboard alert/action threshold charts must continue to use
  `dashboard_baseline_signal_scope_included`, not just reported-burden scope.

## Validation To Run

After rebuilding the surveillance surfaces:

- [`03_check_surveillance_canonical.sql`](../scripts/03_check_surveillance_canonical.sql)
- [`18_check_malaria_hf_period_alert_signal.sql`](../scripts/18_check_malaria_hf_period_alert_signal.sql)
- [`20_check_malaria_hf_period_dashboard_v2_cache.sql`](../scripts/20_check_malaria_hf_period_dashboard_v2_cache.sql)
- baseline profile by year, especially 2021 and 2022
- Dashboard V2 chart filter inspection for source/year hard filters

## Validation Results

The normal refresh path completed successfully on 2026-07-07:

```text
activities/surveillance/refresh_surveillance_surfaces.sh
```

The refresh rebuilt source-normalized malaria rows, expanded denominator
surfaces, HF facts, HF alert signals, the Dashboard V2 cache, and the schema
split cleanup/check path.

Key validation checks passed:

- [`03_check_surveillance_canonical.sql`](../scripts/03_check_surveillance_canonical.sql)
- [`18_check_malaria_hf_period_alert_signal.sql`](../scripts/18_check_malaria_hf_period_alert_signal.sql)
- [`20_check_malaria_hf_period_dashboard_v2_cache.sql`](../scripts/20_check_malaria_hf_period_dashboard_v2_cache.sql)
- [`16_check_surveillance_schema_split.sql`](../scripts/16_check_surveillance_schema_split.sql)

Rebuilt denominator layer counts:

| layer | rows | distinct key | min year | max year |
| --- | ---: | ---: | ---: | ---: |
| `population_village_year_base` | `971,919` | `107,991` PPCs | `2018` | `2026` |
| `population_village_year` | `971,919` | `107,991` PPCs | `2018` | `2026` |
| `population_ppc_hf_year` | `975,924` | `106,102` PPCs | `2018` | `2026` |
| `population_hf_year` | `117,729` | `13,081` HFs | `2018` | `2026` |
| `population_district_year` | `2,070` | `230` districts | `2018` | `2026` |

Raw evidence labels for the added years:

| year | raw evidence label | rows | denominator rows |
| ---: | --- | ---: | ---: |
| `2018` | `NO_CSV_YEAR_AVAILABLE` | `107,991` | `101,529` |
| `2019` | `NO_CSV_YEAR_AVAILABLE` | `107,991` | `101,529` |

This confirms that 2018 and 2019 are not being treated as CSV-derived years.

Alert-signal impact after the rebuild:

| year | denominator rows | baseline-ready rows | max `baseline_n` |
| ---: | ---: | ---: | ---: |
| `2018` | `9,838` | `0` | `0` |
| `2019` | `14,007` | `0` | `1` |
| `2020` | `14,193` | `0` | `2` |
| `2021` | `25,237` | `4,773` | `3` |
| `2022` | `26,886` | `9,349` | `4` |
| `2023` | `57,438` | `13,465` | `5` |
| `2024` | `44,633` | `21,633` | `5` |
| `2025` | `55,668` | `27,198` | `5` |
| `2026` | `30,822` | `20,250` | `5` |

Dashboard V2 scope counts after the rebuild:

| scope | rows | confirmed cases |
| --- | ---: | ---: |
| reported burden | `437,341` | `953,614` |
| denominator metric | `278,722` | `626,157` |
| baseline signal | `96,668` | `235,238` |

Latest-week Dashboard V2 values did not change materially from the range
expansion because the latest week already had denominator history:

| latest period | reported cases | denominator cases | baseline-signal cases | action rows | alert rows |
| --- | ---: | ---: | ---: | ---: | ---: |
| `2026-06-15` | `1,142` | `797` | `732` | `56` | `45` |
