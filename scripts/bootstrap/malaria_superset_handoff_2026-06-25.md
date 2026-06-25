# Malaria analytics BI handoff playbook (2026-06-25)

Purpose: move the curated analytics surface into Superset fast with no re-scan and no silent completeness loss.

## 1) What to wire in Superset first

Create BI datasets from these stable objects first:

- `analytics.mv_hf_facility_surface`
- `analytics.mv_malaria_case_facts_enriched`
- `analytics.mv_malaria_case_quantiles`

Do not drop unmatched/synthetic facility rows in joins. Keep them in the primary fact layer and expose quality filters.

## 2) Create BI-safe views (recommended first step before Superset import)

```sql
CREATE OR REPLACE VIEW analytics.vw_malaria_case_facts_bi AS
SELECT
  year,
  period_type,
  week,
  period_start_date,
  CASE
    WHEN district_code_nmcp = 'UNRESOLVED_DH_UNRESOLVED' THEN NULL
    ELSE district_code_nmcp
  END AS district_code_nmcp,
  gov_name,
  district_name,
  hf_code,
  COALESCE(facility_name, hf_name) AS facility_name,
  COALESCE(facility_type, hf_type) AS facility_type,
  COALESCE(facility_owner, hf_owner) AS facility_owner,
  hf_code_eidews,
  hf_code_mapped,
  pos_rdt,
  pos_mic,
  probable_cases,
  total_addmision,
  total_death_of_addmision,
  total_caes,
  mls5_rpt_tt,
  mls5_rpt_pos,
  mls5_mic_tt,
  mls5_mic_pos,
  mgt5_rpt_tt,
  mgt5_rpt_pos,
  mgt5_mic_tt,
  mgt5_mic_pos,
  fls5_rpt_tt,
  fls5_rpt_pos,
  fls5_mic_tt,
  fls5_mic_pos,
  fgt5_rpt_tt,
  fgt5_rpt_pos,
  fgt5_mic_tt,
  fgt5_mic_pos,
  tf_rpt_tt,
  tf_rpt_pos,
  tf_mic_tt,
  tf_mic_pos,
  pf_rpt_tt,
  pf_rpt_pos,
  pf_mic_tt,
  pf_mic_pos,
  facility_pop2004,
  facility_pop2022,
  facility_pop_2004_to_2022_growth_ratio,
  facility_pop_year,
  facility_pop_year_method,
  catchment_count,
  catchment_match_count,
  catchment_unresolved_count,
  unresolved_rate,
  district_source_is_single,
  facility_has_catchment_surface,
  facility_is_synthetic,
  district_code_mismatch,
  rdt_positivity_ratio,
  mic_positivity_ratio,
  case_fatality_ratio,
  pos_rdt_per_capita,
  admissions_per_capita,
  deaths_per_capita,
  pos_rdt_per_100k_pop_year,
  admissions_per_100k_pop_year,
  deaths_per_100k_pop_year,
  pos_rdt_per_100k_pop_2022,
  admissions_per_100k_pop_2022,
  deaths_per_100k_pop_2022
FROM analytics.mv_malaria_case_facts_enriched;
```

```sql
CREATE OR REPLACE VIEW analytics.vw_malaria_facility_surface_bi AS
SELECT
  facility_code_resolved,
  facility_code_source,
  facility_code_source = 'hf_code_link' AS facility_code_link_is_primary,
  facility_name,
  facility_type,
  facility_owner,
  district_source_is_single,
  district_code_nmcp,
  district_name,
  gov_name,
  urban_rural_name,
  catchment_count,
  catchment_match_count,
  catchment_unresolved_count,
  facility_pop2004,
  facility_pop2022,
  facility_pop_2004_to_2022_growth_ratio,
  unresolved_rate
FROM analytics.mv_hf_facility_surface;
```

## 3) Superset dataset setup

1. Add/verify DB connection to `datarun_meta`.
2. Add dataset from `analytics.vw_malaria_case_facts_bi`.
3. Add `period_start_date` as temporal column when charting by timeline.
4. Add columns as filters:
   - `facility_is_synthetic`
   - `facility_has_catchment_surface`
   - `district_source_is_single`
   - `facility_pop_year_method`
5. Add a dashboard-level quality panel (cards):
   - total rows
   - `% synthetic = sum(facility_is_synthetic::int) / count(*)`
   - `% no catchment = sum((NOT facility_has_catchment_surface)::int) / count(*)`
   - `% no pop for per-capita = sum((facility_pop_year IS NULL)::int) / count(*)`

## 4) Recommended metric set for dashboards

Default KPI set:

- raw counts
  - `SUM(pos_rdt)`
  - `SUM(pos_mic)`
  - `SUM(probable_cases)`
  - `SUM(total_addmision)`
  - `SUM(total_death_of_addmision)`
- continuity-safe per-capita core (user-scalable)
  - `SUM(pos_rdt_per_capita) * 100000 AS pos_rdt_per_100k`
  - `SUM(pos_rdt_per_capita) * 10000 AS pos_rdt_per_10k`
  - `SUM(admissions_per_capita) * 100000 AS admissions_per_100k`
  - `SUM(admissions_per_capita) * 10000 AS admissions_per_10k`
  - `SUM(deaths_per_capita) * 100000 AS deaths_per_100k`
  - `SUM(deaths_per_capita) * 10000 AS deaths_per_10k`

Quality-aware KPI alternatives:

- strict trusted stream
  - filter `facility_is_synthetic = false` and `facility_has_catchment_surface = true`
- public stream
  - keep all rows, plus filter chips for synthetic/unresolved visibility

## 5) Per-MV creation summary for production use

This is the "must-know" catalog for future analytics sessions.

| MV | Summary | Purpose | Importance |
| --- | --- | --- | --- |
| `analytics.mv_hf_catchments_surface` | one row per catchment, resolves facility key with `hf_code_link`, synthetic fallback for unresolved | canonical facility-key bridge between source catchments and health facility surface | absolute: every facility linkage decision is built on this; if it drifts, all downstream totals drift |
| `analytics.mv_hf_facility_surface` | one row per resolved facility with catchment/population aggregates and match metadata | facility dimension for BI joins and trust flags | critical: avoids repeated catchment logic in facts and supports district/synth diagnostics |
| `analytics.mv_malaria_case_facts_enriched` | full analytic fact of merged malaria rows with district normalization, quality flags, and population-based rates | primary dashboard fact table | critical: official KPI layer for confirmed/suspected/admissions/deaths and all production charts |

Most important three for BI launch:

1. `analytics.mv_malaria_case_facts_enriched`
2. `analytics.mv_hf_facility_surface`
3. `analytics.mv_hf_catchments_surface`

## 6) Optional QA MV for dashboard helpers

- `analytics.mv_malaria_case_quantiles`
- Use only for percentile bands, outlier context, and benchmarking views.
- Not mandatory for core KPI rendering, but useful for governance/QA pages.

## 7) What this pass is *not* trying to do

- no heuristic remapping of unmatched facility codes
- no additional synthetic dimensions beyond existing deterministic bridges
- no long-lived yearly hard-coding in rate math

All population scaling is done through per-capita columns so dashboard preference can switch between 10k/100k/1M without model rewrites.
