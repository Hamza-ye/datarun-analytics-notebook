# Surveillance Contracts

This folder is the durable working surface for malaria surveillance analytics.
It keeps executable refresh/check SQL in [`scripts/`](scripts/), focused durable contracts
in [`contracts/`](contracts/), and dated build notes or investigations in [`provenance/`](provenance/).

Historical files under
[provenance/repository-bootstrap/](../../provenance/repository-bootstrap/) are
parity context only. Do not use old bootstrap materialized views as active
inputs for new surveillance work.

## Start Here

- [contracts/README.md](contracts/README.md): contract index and ownership.
- [SURFACE_GUIDE.md](SURFACE_GUIDE.md): current BI-facing surface summary.
- [SURVEILLANCE_LAYER_GUIDE.md](SURVEILLANCE_LAYER_GUIDE.md): layer and grain map.
- [provenance/malaria_bi_dashboard_implementation_brief_2026-07-05.md](provenance/malaria_bi_dashboard_implementation_brief_2026-07-05.md):
  Superset-ready implementation handoff for the accepted BI boundary.

## Current Standing

- The malaria source metric rule is accepted, encoded, rebuilt, and validated.
- The first BI/dashboard boundary is accepted for routine malaria control and
  burden monitoring.
- The case/population metric boundary is accepted and SQL-aligned.
- Synthetic post facilities are retained in observed case totals but are not
  normal facility entities or HF-rate eligible.
- The HF alert signal boundary is accepted for program triage and dashboard
  review.
- EPI status tables are candidate evidence objects under review. They must be
  promoted, refactored, renamed, or retired before any parallel status surface
  is added.
- Missing source years and missing imported weeks are source-availability gaps,
  not zero disease activity.

## Contract Map

| concern | contract |
| --- | --- |
| Source metric extraction | [contracts/MALARIA_SOURCE_METRIC_CONTRACT.md](contracts/MALARIA_SOURCE_METRIC_CONTRACT.md) |
| Fact grains and joins | [contracts/MALARIA_FACT_GRAIN_CONTRACT.md](contracts/MALARIA_FACT_GRAIN_CONTRACT.md) |
| Population denominator allocation | [contracts/POPULATION_DENOMINATOR_CONTRACT.md](contracts/POPULATION_DENOMINATOR_CONTRACT.md) |
| Synthetic facilities | [contracts/MALARIA_SYNTHETIC_FACILITY_CONTRACT.md](contracts/MALARIA_SYNTHETIC_FACILITY_CONTRACT.md) |
| BI/dashboard presentation | [contracts/MALARIA_BI_PRESENTATION_CONTRACT.md](contracts/MALARIA_BI_PRESENTATION_CONTRACT.md) |
| Case/population metrics | [contracts/MALARIA_CASE_POPULATION_METRIC_BOUNDARY_CONTRACT.md](contracts/MALARIA_CASE_POPULATION_METRIC_BOUNDARY_CONTRACT.md) |
| HF alert signal | [contracts/MALARIA_HF_ALERT_SIGNAL_CONTRACT.md](contracts/MALARIA_HF_ALERT_SIGNAL_CONTRACT.md) |
| EPI status boundary | [contracts/MALARIA_EPI_STATUS_BOUNDARY_CONTRACT.md](contracts/MALARIA_EPI_STATUS_BOUNDARY_CONTRACT.md) |
| Naming convention | [contracts/SURVEILLANCE_NAMING_CONVENTION.md](contracts/SURVEILLANCE_NAMING_CONVENTION.md) |

## Schemas

BI-facing schema:

```text
surveillance
```

Audit, rebuild, denominator, source-normalized, and QA schema:

```text
surveillance_audit
```

Only analytical surfaces intended for BI-facing use belong in `surveillance`.
Provisional BI candidates in this schema must be explicitly marked as not
decision-facing until accepted. Tables that explain how the surface was rebuilt,
normalized, patched, allocated, or checked belong in `surveillance_audit`.

## Activity Files

Keep executable refresh/check entry-point scripts at this root:

- [`refresh_surveillance_surfaces.sh`](refresh_surveillance_surfaces.sh)
- [`refresh_surveillance_canonical.sh`](refresh_surveillance_canonical.sh) compatibility wrapper for older usage

Keep numbered SQL scripts in:

```text
activities/surveillance/scripts/
```

Keep durable contracts in:

```text
activities/surveillance/contracts/
```

Keep dated build notes, investigations, closure notes, and review registers in:

```text
activities/surveillance/provenance/
```

## Refresh Entry Points

Normal refresh:

```bash
activities/surveillance/refresh_surveillance_surfaces.sh
```

Validation:

```bash
psql -d datarun_meta -v ON_ERROR_STOP=1 -f activities/surveillance/scripts/03_check_surveillance_canonical.sql
```

The surface refresh wrapper is the normal entry point. The old
[`refresh_surveillance_canonical.sh`](refresh_surveillance_canonical.sh) name remains as a compatibility wrapper
only. The numbered SQL scripts remain in [`scripts/`](scripts/) as explicit rebuild/check
components.

Do not rerun [`01_adopt_population_raw.sql`](scripts/01_adopt_population_raw.sql) as a normal refresh. It is a
one-time migration from the old bootstrap location. Do not rerun
[`04_drop_legacy_canonical_duplicates.sql`](scripts/04_drop_legacy_canonical_duplicates.sql) unless duplicate bootstrap objects are
intentionally recreated and need to be removed again.
