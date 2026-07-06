# Surveillance Surface Guide

This guide summarizes the current surveillance surfaces and BI readiness. It is
not the owner of detailed contract rules. Use [contracts/README.md](contracts/README.md)
for the authoritative contract map.

For layer diagrams, grains, joins, and schema boundaries, use
[SURVEILLANCE_LAYER_GUIDE.md](SURVEILLANCE_LAYER_GUIDE.md).

## Current Readiness

- Source metrics are accepted, rebuilt, and validated.
- Case and district facts are accepted BI inputs under the presentation
  contract.
- Case/population metric datasets are accepted only through the metric boundary;
  period-grain facts are not rate-authoritative annual or multi-period
  surfaces.
- HF alert signal outputs are accepted for program triage and dashboard review.
- Synthetic post facilities have an accepted consumer rule.
- EPI status outputs are candidate evidence objects under review. They are the
  surfaces to promote, refactor, rename, or retire before any parallel district
  status surface is added.

## BI-Facing Tables

| object | role | grain | current use |
| --- | --- | --- | --- |
| `surveillance.malaria_hf_period_fact` | low-grain malaria case fact | `period_type + year + week + hf_code` | accepted BI input under [MALARIA_BI_PRESENTATION_CONTRACT.md](contracts/MALARIA_BI_PRESENTATION_CONTRACT.md) |
| `surveillance.malaria_hf_year_fact` | HF annual case/population metric surface | `year + hf_code` | accepted year-grain metric input under [MALARIA_CASE_POPULATION_METRIC_BOUNDARY_CONTRACT.md](contracts/MALARIA_CASE_POPULATION_METRIC_BOUNDARY_CONTRACT.md) |
| `surveillance.malaria_district_period_fact` | district-period aggregate mart | `period_type + year + week + district_code` | accepted BI input under [MALARIA_BI_PRESENTATION_CONTRACT.md](contracts/MALARIA_BI_PRESENTATION_CONTRACT.md) |
| `surveillance.malaria_district_year_fact` | district-year aggregate mart | `year + district_code` | accepted BI input under [MALARIA_BI_PRESENTATION_CONTRACT.md](contracts/MALARIA_BI_PRESENTATION_CONTRACT.md) |
| `surveillance.malaria_hf_period_alert_signal` | HF period alert signal | `period_type + year + period_number + hf_code` | accepted program triage input under [MALARIA_HF_ALERT_SIGNAL_CONTRACT.md](contracts/MALARIA_HF_ALERT_SIGNAL_CONTRACT.md) |
| `surveillance.malaria_epi_district_year` | annual district EPI/status evidence | `year + district_code` | candidate under review; promote, refactor, rename, or retire before dashboard classification |
| `surveillance.malaria_epi_district_period` | period district EPI/status evidence | `period_type + year + period_number + district_code` | candidate under review; promote, refactor, rename, or retire before dashboard classification |

## Presentation Contracts

Use these focused contracts for dashboard work:

- [contracts/MALARIA_BI_PRESENTATION_CONTRACT.md](contracts/MALARIA_BI_PRESENTATION_CONTRACT.md)
- [contracts/MALARIA_CASE_POPULATION_METRIC_BOUNDARY_CONTRACT.md](contracts/MALARIA_CASE_POPULATION_METRIC_BOUNDARY_CONTRACT.md)
- [contracts/MALARIA_HF_ALERT_SIGNAL_CONTRACT.md](contracts/MALARIA_HF_ALERT_SIGNAL_CONTRACT.md)
- [contracts/MALARIA_SYNTHETIC_FACILITY_CONTRACT.md](contracts/MALARIA_SYNTHETIC_FACILITY_CONTRACT.md)
- [contracts/MALARIA_EPI_STATUS_BOUNDARY_CONTRACT.md](contracts/MALARIA_EPI_STATUS_BOUNDARY_CONTRACT.md)

The first dashboard surface is routine malaria control and burden monitoring,
not an elimination-stage case/foci workflow. District EPI/status labels remain
under review until the current EPI tables are promoted, refactored, renamed, or
retired by their contract.

## Dataset Exposure

Default public BI datasets should come from:

- `surveillance.malaria_district_period_fact`
- `surveillance.malaria_district_year_fact`
- `surveillance.malaria_hf_year_fact`
- `surveillance.malaria_hf_period_fact`
- `surveillance.malaria_hf_period_alert_signal`

Avoid exposing `surveillance_audit` tables as default public datasets. They are
for QA, rebuild evidence, and troubleshooting.

Do not create public rate datasets from period-grain facts. Use the year-grain
metric surfaces named in the case/population metric boundary.

## Refresh Entry Points

Normal refresh:

```bash
scripts/surveillance/refresh_surveillance_surfaces.sh
```

Validation:

```bash
psql -d datarun_meta -v ON_ERROR_STOP=1 -f scripts/surveillance/03_check_surveillance_canonical.sql
```

The refresh wrapper rebuilds the source-normalized case substrate, denominator
tables, BI-facing facts, HF alert signal surface, EPI status evidence tables,
and schema split checks.

`refresh_surveillance_canonical.sh` remains only as a compatibility wrapper for
older operational habits.
