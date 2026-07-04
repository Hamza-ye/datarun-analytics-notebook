# Surveillance Contracts

This folder is the durable working surface for malaria surveillance analytics.
It keeps stable contracts at the root and keeps dated build notes, review
registers, and investigations under `provenance/`.

Historical files under `scripts/bootstrap/` are parity context only. Do not use
old bootstrap materialized views as active inputs for new surveillance work.

Start with:

- [SURFACE_GUIDE.md](SURFACE_GUIDE.md)
- [CANONICAL_LAYER_GUIDE.md](CANONICAL_LAYER_GUIDE.md)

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
Current dashboard readiness is stated below.

## Current Standing

The malaria source metric rule has been reviewed, encoded, rebuilt, and
validated. The accepted rule and evidence profile are:

- [provenance/malaria_source_semantics_profile_2026-07-05.md](provenance/malaria_source_semantics_profile_2026-07-05.md)

Current BI standing:

- case and district facts have checked source metrics and additive fields;
- the BI consumer presentation boundary is defined in `SURFACE_GUIDE.md`;
- do not use EPI status tables for decision-facing dashboards;
- do not treat missing source years or missing imported weeks as zero disease
  activity.

Current BI/EPI modeling boundary:

- The first decision-facing surveillance surface is a routine malaria control
  and burden-monitoring surface, not an elimination-stage case/foci workflow.
- This is a dashboard modeling boundary, not a permanent national policy
  declaration. If a subnational pre-elimination or elimination workflow is later
  accepted, model it as a separate EPI slice; do not let it reshape the current
  case facts or first BI presentation boundary.
- Existing EPI status tables are candidate threshold evidence only until an EPI
  method and presentation contract is accepted.

## BI-Facing Tables

| table | grain | role |
| --- | --- | --- |
| `surveillance.malaria_hf_period_fact` | `period_type + year + week + hf_code` | Low-grain analytical case fact. Denominator and quality context are HF-year and catchment/PPC-aware, but cases are not assigned to catchments. Source metric extraction is rebuilt and validated; use under the BI presentation boundary. |
| `surveillance.malaria_district_period_fact` | `period_type + year + week + district_code` | District-period aggregate mart for maps, trends, and period drilldown. Source metric extraction is rebuilt and validated; use under the BI presentation boundary. |
| `surveillance.malaria_district_year_fact` | `year + district_code` | Annual district aggregate mart for summaries. Source metric extraction is rebuilt and validated; use under the BI presentation boundary. |
| `surveillance.malaria_epi_district_year` | `year + district_code` | Provisional annual district EPI status mart derived from district-year facts. Not a decision-facing dashboard input yet. |
| `surveillance.malaria_epi_district_period` | `period_type + year + period_number + district_code` | Provisional period district EPI status mart derived from district-period facts. Not a decision-facing dashboard input yet. |

District facts are aggregate marts, not the low-grain case base. EPI tables are
status marts derived from district facts.

## Source Contracts

Case sources:

- `external.malaria_data_pre_2023`
- `external.malaria_data_post_2023`

Source-normalized case substrate:

- `surveillance_audit.malaria_period_source`

The normalized case substrate carries one row per case reporting period and HF:

```text
period_type + year + week + hf_code
```

Period semantics:

- `period_type = 'M'`: `week` stores the source month number.
- `period_type = 'W'`: `week` stores the source week number.

HF/catchment source:

- `dims.hfs_catchments`
- `surveillance_audit.hf_catchment_bridge`

`surveillance_audit.hf_catchment_bridge` is one row per `catchment_id`.
Facility resolution uses:

```text
dims.hfs_catchments.hf_code_link -> dims.dim_health_facilities.hf_code
```

It intentionally does not fallback to `dims.hfs_catchments.hf_code`. Unresolved
catchment rows are retained with deterministic synthetic HF keys.

## Population Anchors And Allocation

Population denominator construction is anchored by:

- raw customer population landing data in
  `surveillance_audit.population_villages_2026_raw`
- approved manual corrections in
  `surveillance_audit.population_village_year_patch`
- 2004/2022 population anchors from dimensions when CSV values are missing,
  invalid, or sentinel values

PPC/catchment population can map to more than one HF. The current denominator
contract allocates PPC population equally across distinct HFs for that PPC.

Therefore:

- `surveillance_audit.population_hf_year` is an allocated HF-year denominator
  surface.
- It is not evidence that each case belongs to a catchment.
- `surveillance.malaria_hf_period_fact` joins cases to HF-year denominator by
  `hf_code + year`.
- Case rows are preserved when denominator is missing and are flagged through
  denominator quality columns.

## Root Files

Keep stable contracts and executable refresh/check scripts at this root:

- `README.md`
- `SURFACE_GUIDE.md`
- `CANONICAL_LAYER_GUIDE.md`
- numbered SQL scripts
- `refresh_surveillance_canonical.sh`

Keep dated build notes, investigations, closure notes, and review registers in:

```text
scripts/surveillance/provenance/
```

## Refresh Entry Points

Normal refresh:

```bash
scripts/surveillance/refresh_surveillance_canonical.sh
```

Validation:

```bash
psql -d datarun_meta -v ON_ERROR_STOP=1 -f scripts/surveillance/03_check_surveillance_canonical.sql
```

The wrapper is the normal entry point. The numbered SQL scripts remain at the
root as explicit rebuild/check components.

Do not rerun `01_adopt_population_raw.sql` as a normal refresh. It is a
one-time migration from the old bootstrap location. Do not rerun
`04_drop_legacy_canonical_duplicates.sql` unless duplicate bootstrap objects are
intentionally recreated and need to be removed again.
