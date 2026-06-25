# BI-safe Dashboard Rule Sheet (malaria case surface)

Date: 2026-06-25
Scope: `analytics.mv_malaria_case_facts_enriched` + `analytics.mv_hf_catchments_surface` + `analytics.mv_hf_facility_surface`

## 1) Recommended default query surface (trusted production)

- Use this for official KPI tiles/charts.

Rules:

- Filter `facility_is_synthetic = false`
- Filter `facility_has_catchment_surface = true`
- For per-capita/rate metrics, require `facility_pop_year IS NOT NULL`
- Optional strict geography filter: `district_source_is_single = true`

Join logic:

- Fact is joined on the same `hf_code` key used in the BI surface (`facility_code_resolved` from `analytics.mv_hf_catchments_surface`).
- Current policy enforces `hf_code_link` as canonical facility resolution with unresolved synthetic fallback.

Why:

- Keeps identity stability and avoids silently injecting renamed/colliding codes.

## 2) Completeness profile (no row loss)

- Keep all rows, but expose quality fields in views/filters.
- Always include these for interpretation:
  - `facility_is_synthetic`
  - `facility_has_catchment_surface`
  - `facility_code_source`
  - `district_code_mismatch`

Useful QA ratios:

- `% synthetic = 100 * count(*) FILTER (facility_is_synthetic) / count(*)`
- `% facility not matched = 100 * count(*) FILTER (NOT facility_has_catchment_surface) / count(*)`
- `% pop missing for per-capita = 100 * count(*) FILTER (facility_pop_year IS NULL) / count(*)`

Population methodology for continuity:

- `facility_pop_year` is computed per fact year from `facility_pop2004` and `facility_pop2022` using `facility_pop_2004_to_2022_growth_ratio`.
- `facility_pop_year_method` exposes provenance:
  - `cagr_2004_2022`: interpolated in-range by year,
  - `clamped_to_2004` / `clamped_to_2022`: year outside anchor range,
  - `anchor_2022` / `anchor_2004`: only one anchor available.

## 3) Integrity guardrails (expose as dashboard quality banners)

- If `facility_has_catchment_surface < 65%` for a selected district/time window, show a quality warning.
- If `district_code_mismatch` spikes above baseline, flag a geography integrity warning.
- Always compare trend outputs with/without synthetic rows for user trust.

## 4) Current baseline snapshot (this run)

- `analytics.mv_malaria_case_facts_enriched` rows: `468,789`
- Surface-matched rows: `303,506` (`64.74%`)
- Unmatched rows: `165,283`
- Synthetic rows: `7,519` (all synthetic rows currently unmatched)
- Unmatched non-synthetic rows: `157,764`
- `analytics.mv_hf_facility_surface` rows: `13,081`
- `analytics.mv_hf_facility_surface` multi-district conflicts: `16`

## 5) Notes for future joins

- Persist district normalization as `district_code_nmcp` for cross-source analytics.
- Keep post-2023 and pre-2023 source differences resolved before any downstream model rebuild.
- Do not switch primary BI key from `hf_code_link` without explicit reconciliation pass.

## 6) Superset handoff reference

Use [`scripts/bootstrap/malaria_superset_handoff_2026-06-25.md`](/home/hamza/datarun_analytics/scripts/bootstrap/malaria_superset_handoff_2026-06-25.md) as the execution playbook for moving this surface into Superset.

- Build order:
  - create BI-safe views
  - register `analytics.vw_malaria_case_facts_bi`
  - register `analytics.vw_malaria_facility_surface_bi`
  - wire filters for quality fields before hiding synthetic/unresolved rows
- Dashboard baseline checks:
  - total fact rows
  - `% synthetic`
  - `% unmatched to catchment surface`
  - `% facility_pop_year is null`

## 7) Per-MV summary for model trust (top 3 for launch)

| MV | Summary | Production importance |
| --- | --- | --- |
| `analytics.mv_hf_catchments_surface` | catchment-source facility resolution with deterministic `hf_code_link` path | absolutely required for trusted joins |
| `analytics.mv_hf_facility_surface` | facility-level envelope with catchment match flags and population context | required for facility and district QA in BI |
| `analytics.mv_malaria_case_facts_enriched` | full fact grain with normalized districts, quality flags, and rates | required for KPI charting |
