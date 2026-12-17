# Surveillance Surface Guide

This guide summarizes the current surveillance surfaces and BI readiness. It is
not the owner of detailed contract rules. Use [contracts/README.md](contracts/README.md)
for the authoritative contract map.

For layer diagrams, grains, joins, and schema boundaries, use
[SURVEILLANCE_LAYER_GUIDE.md](SURVEILLANCE_LAYER_GUIDE.md).

## Current Readiness

- Source metrics are accepted, rebuilt, and validated.
- HF-level case facts are accepted BI inputs under the presentation contract.
- Case/population metric datasets are accepted only through the metric boundary;
  period-grain facts are not rate-authoritative annual or multi-period
  surfaces.
- HF alert signal outputs are accepted for program triage and dashboard review.
- `surveillance.malaria_hf_period_dashboard_v2_cache` is an accepted
  presentation cache for the production Superset dashboard; it is not a new
  source of truth.
- Synthetic post facilities have an accepted consumer rule.
- District-period, district-year, and district EPI hard tables are paused /
  demoted until district aggregation is reaccepted against the corrected
  denominator eligibility model.
- EPI status SQL remains parked evidence under review. It must be promoted,
  refactored, renamed, or retired before any parallel district status surface is
  added.

## BI-Facing Tables

| object | role | grain | current use |
| --- | --- | --- | --- |
| `surveillance.malaria_hf_period_fact` | low-grain malaria case fact | `period_type + year + week + hf_code` | accepted BI input under [MALARIA_BI_PRESENTATION_CONTRACT.md](contracts/MALARIA_BI_PRESENTATION_CONTRACT.md) |
| `surveillance.malaria_hf_year_fact` | HF annual case/population metric surface | `year + hf_code` | accepted year-grain metric input under [MALARIA_CASE_POPULATION_METRIC_BOUNDARY_CONTRACT.md](contracts/MALARIA_CASE_POPULATION_METRIC_BOUNDARY_CONTRACT.md) |
| `surveillance.malaria_hf_period_alert_signal` | HF period alert signal | `period_type + year + period_number + hf_code` | accepted program triage input under [MALARIA_HF_ALERT_SIGNAL_CONTRACT.md](contracts/MALARIA_HF_ALERT_SIGNAL_CONTRACT.md) |
| `surveillance.malaria_hf_period_dashboard_v2_cache` | Dashboard V2 presentation cache | `period_type + year + period_number + hf_code` | performance surface for Superset dataset `164`; rebuilds from the accepted HF-period fact and alert signal |

Paused/demoted SQL builders remain in the repository for review, but the
refresh entrypoint drops their outputs from `surveillance`:

| parked object | grain | current use |
| --- | --- | --- |
| `surveillance.malaria_district_period_fact` | `period_type + year + week + district_code` | paused; rebuild only after district aggregation rules are reaccepted |
| `surveillance.malaria_district_year_fact` | `year + district_code` | paused; rebuild only after district denominator eligibility is reaccepted |
| `surveillance.malaria_epi_district_year` | `year + district_code` | parked candidate evidence; not a public classification surface |
| `surveillance.malaria_epi_district_period` | `period_type + year + period_number + district_code` | parked candidate evidence; not a public classification surface |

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

- `surveillance.malaria_hf_year_fact`
- `surveillance.malaria_hf_period_fact`
- `surveillance.malaria_hf_period_alert_signal`
- `surveillance.malaria_hf_period_dashboard_v2_cache`, only for the production
  Dashboard V2 presentation dataset

District and governorate counts should aggregate from HF-level accepted
surfaces in reviewed BI virtual datasets or explicit reviewed SQL until a hard
district table has an accepted reason to exist.

Avoid exposing `surveillance_audit` tables as default public datasets. They are
for QA, rebuild evidence, and troubleshooting.

Do not create public rate datasets from period-grain facts. Use the year-grain
metric surfaces named in the case/population metric boundary.

## Refresh Entry Points

Normal refresh:

```bash
activities/surveillance/refresh_surveillance_surfaces.sh
```

Validation:

```bash
psql -d datarun_meta -v ON_ERROR_STOP=1 -f activities/surveillance/scripts/03_check_surveillance_canonical.sql
```

The refresh wrapper rebuilds the source-normalized case substrate, denominator
tables, HF-level BI-facing facts, HF alert signal surface, Dashboard V2
presentation cache, and schema split checks. It skips and drops paused
district/EPI hard tables.

[`refresh_surveillance_canonical.sh`](refresh_surveillance_canonical.sh) remains only as a compatibility wrapper for
older operational habits.
