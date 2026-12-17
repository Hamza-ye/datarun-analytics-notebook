# Malaria analytics BI handoff playbook (2026-06-25)

Purpose: move the curated analytics surface into Superset fast with no re-scan and no silent completeness loss.

## 1) What to wire in Superset first

Create BI datasets from these stable objects first:

- `analytics.mv_hf_facility_surface`
- `analytics.mv_malaria_case_facts_enriched`
- `analytics.mv_malaria_case_quantiles`

Do not drop unmatched/synthetic facility rows in joins. Keep them in the primary fact layer and expose quality filters.

## 2) Create BI-safe views (recommended first step before Superset import)

Use the scripted build so it is reproducible:

- [provenance/create_superset_views.sql](create_superset_views.sql)
- run:
  - `cat provenance/create_superset_views.sql | ssh -o StrictHostKeyChecking=no nmcp@192.168.1.210 "sudo -u postgres psql -d datarun_meta -v ON_ERROR_STOP=1"`

The script creates:
- `analytics.vw_malaria_case_facts_bi` (468,789 rows at last run)
- `analytics.vw_malaria_facility_surface_bi` (13,081 rows at last run)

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

## 8) Refresh strategy and surface-minimal refactor path

Source periodicity:
- pre-2023: 2011-2016 monthly + 2017-2022 weekly
- post-2023: currently weekly

Automated refresh entrypoint:
- [`provenance/refresh_malaria_superset_surface.sh`](refresh_malaria_superset_surface.sh)
- optional environment overrides:
  - `SSH_HOST` (default `nmcp@192.168.1.210`)
  - `DB_NAME` (default `datarun_meta`)
  - `REMOTE_PSQL_USER` (default `postgres`)
  - `SSH_OPTS` (default `-o StrictHostKeyChecking=no`)
  - `LOG_DIR` (default `/tmp/datarun_analytics_refresh_logs`)
- run:
  - [`./provenance/refresh_malaria_superset_surface.sh`](refresh_malaria_superset_surface.sh)
- output:
  - step-by-step logs with start/complete checkpoints
  - per-step duration
  - post-step row-count checks for source + fact + BI views

Refresh chain (minimal and safe):
1) Re-run [`provenance/merge_malaria_post_pre_2023.sql`](merge_malaria_post_pre_2023.sql) when raw source tables change.
2) Re-run [`provenance/build_malaria_analytics_fact_surface.sql`](build_malaria_analytics_fact_surface.sql) to rebuild
   `mv_malaria_case_facts_enriched` and facility surface dependents.
3) Re-run [`provenance/create_superset_views.sql`](create_superset_views.sql) (cheap and repeatable) to refresh BI view schema.

Notes for minimizing model drift:
- Keep only these required production MVs:
  - `analytics.mv_malaria_case_facts_enriched`
  - `analytics.mv_hf_facility_surface`
  - `analytics.mv_hf_catchments_surface`
- Keep derived dashboards metrics in Superset (`pos_per_capita`, per-10k/per-100k/per-1M, rolling rates) unless a metric is used by multiple downstream marts.
- `analytics.mv_malaria_case_quantiles` remains optional QA/analytics helper until there is a hard requirement for persisted quantiles.

All population scaling can be switched at BI-level (10k/100k/1M) without model rewrites by changing only metric expressions.
