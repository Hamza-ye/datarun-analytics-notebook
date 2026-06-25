# BI-safe Dashboard Rule Sheet (malaria case surface)

Date: 2026-06-25
Scope: `analytics.mv_malaria_case_facts_enriched` + `analytics.mv_hf_catchments_surface` + `analytics.mv_hf_facility_surface`

## 1) Recommended default query surface (trusted production)

- Use this for official KPI tiles/charts.

Rules:

- Filter `facility_is_synthetic = false`
- Filter `facility_has_catchment_surface = true`
- For per-capita/rate metrics, require `facility_pop2022 IS NOT NULL`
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
- `% pop missing for per-capita = 100 * count(*) FILTER (facility_pop2022 IS NULL) / count(*)`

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
