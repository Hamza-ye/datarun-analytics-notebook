# Analytics Repository Session Context (Bootstrapping Notes)

Last updated: 2026-06-25  
Source: `provenance/repository-bootstrap/initial-info.md`

## Goal

Prepare a reusable project memory for future analytics work so each new session can quickly
understand:

- Which schemas and tables are in scope.
- Which tables are likely linked for safe joins.
- What bootstrap checks must run before building marts (tables, MVs, views).
- How to verify DB connectivity.

## Environment

- DB name: `datarun_meta`
- SSH bastion/host for access attempts: `nmcp@postgresql.lab`
- DB host/IP: `192.168.1.210`
- DB user: `dbverify`
- DB role: `dbverify`
- Read-access schemas: `analytics`, `public`, `gis`, `pivot`, `dims`, `external`
- Write-access schema: `agent_work`
- Access status from this environment:
  - `ssh nmcp@postgresql.lab` failed: hostname could not be resolved.
  - `ssh nmcp@192.168.1.210` failed: socket operation/network restriction.
  - Re-run connectivity checks when running from a network-open environment.

## Working Tables (from initial-info)

### dims

- `dims.dim_calendar`
- `dims.dim_chv_list`
- `dims.dim_health_facilities`
- `dims.district_codes_mapping`
- `dims.hfs_catchments`
- `dims.m_villages_locations`

### external

- `external.m_data_classes`
- `external.malaria_data_post_2023`
- `external.malaria_data_pre_2023`

### pivot

- `pivot.fact_chv_monthly_data_tfc`
- `pivot.fact_iccm_awarness_sessions`
- `pivot.fact_iccm_cases_register`
- `pivot.fact_iccm_stock_consumption`
- `pivot.fact_iccm_supervision_502`
- `pivot.fact_iccm_supporting_supervision_501`

### public

- `public.activity`
- `public."assignment"`
- `public.data_template`
- `public.org_unit`
- `public.team`
- `public.team_managed_teams`
- `junction_relations.junction_team_user`

### iccm

- `iccm.chv_malaria_data`
- `iccm.dim_chv_list`

## Planned analytics modeling pattern

1. Start each goal with reusable base tables/views in `agent_work` (staging and reusable dimensions).
2. Build subject-area views from those staging models.
3. Promote curated marts as tables or materialized views for Superset.
4. Keep a clear separation:
   - Raw intake: `external`, `pivot`, `public`, `iccm`
   - Curated dimensions/facts: analytics schema objects
   - Delivery objects for BI: `agent_work` initially, then `analytics`.

## Safe-join strategy (to execute in first session with DB access)

Safe joins should be validated in this order:

1. Primary/foreign key constraints (authoritative).
2. Column-level uniqueness checks:
   - confirm dimension candidate key is unique or expected cardinality.
3. Type/format checks (e.g., both keys same type and nullability).
4. Controlled deduplication in join source before aggregation.

The first source tables do not yet have verified PK/FK metadata in this repo.
Use `provenance/introspect_db_metadata.sql` as the first run step and then
document all accepted join keys in a follow-up context note.

## Verified access (runtime check from this runner, 2026-06-24 / 2026-06-25)

- SSH access path that worked:
  - `ssh -o StrictHostKeyChecking=no nmcp@192.168.1.210`
- DB checked as `postgres` via SSH + sudo:
  - `psql -d datarun_meta -U postgres`
- Role `dbverify` facts:
  - Exists: yes
  - `rolsuper`: false
  - `rolcreatedb`: false
  - `rolinherit`: false
- Observed schema privileges for `dbverify` (`USAGE|CREATE`):
  - `agent_work`: `t|t`
  - `analytics`: `t|f`
  - `dims`: `t|f`
  - `external`: `t|f`
  - `gis`: `t|f`
  - `iccm`: `f|f`
  - `pivot`: `t|f`
  - `public`: `t|t`
- Listed working tables status (all exist; all show `dbverify_select=true` except all `iccm.*` rows currently `dbverify_select=false`):
  - `dims`: all table SELECTs true
  - `external`: all table SELECTs true
  - `pivot`: all table SELECTs true
  - `public`: all table SELECTs true
  - `iccm`: `chv_malaria_data`, `dim_chv_list` both SELECT false / INSERT false
  - all listed tables have `dbverify_insert=false`
- FK graph among listed tables:
  - No FK constraints were confirmed between only the tables in `provenance/repository-bootstrap/initial-info.md` in this verification run.
- Approximate row counts captured for listed tables were collected in the session.

### Next action before analytics modeling

- Confirm direct `dbverify` network/database authentication from your local terminal (same VM is reachable for you) so we can run as that user and avoid assumptions.
- Build any fact/dim/metric objects only for keys that are validated by FK-first checks plus uniqueness/nonnull checks on candidate keys.

## First-run checklist (every new session)

- Verify network + SSH/DB access.
- Run metadata scripts:
  - `provenance/introspect_db_metadata.sql`
- Capture outputs and paste to session notes.
- Add discovered PK/FK + tested join-key matrix to this file before production work.
- Only then start analytics table/view/MV design for Superset.

## ICCM / CHV Current Work Context

- Active folder for ICCM/CHV work:
  - [activities/iccm/README.md](/home/hamza/datarun_analytics/activities/iccm/README.md)
  - [scripts/iccm/CHV_CONTEXT.md](/home/hamza/datarun_analytics/scripts/iccm/CHV_CONTEXT.md)
  - [scripts/iccm/WORK_STRATEGY_AND_PLAN.md](/home/hamza/datarun_analytics/scripts/iccm/WORK_STRATEGY_AND_PLAN.md)
  - [activities/iccm/scripts/01_profile_iccm_context.sql](/home/hamza/datarun_analytics/activities/iccm/scripts/01_profile_iccm_context.sql)
- Current modeling stance:
  - CHV-submitted work is the canonical grain source.
  - Canonical submitted-work lane includes awareness sessions, case register,
    and stock consumption.
  - Supervision visits and district/monthly TFC reports are supporting lanes.
  - Configured CHV teams/catchments without submissions are a completeness
    issue, not zero fact rows unless a later completeness report explicitly
    requires a roster/date spine.
  - Use current system entities from `public` plus pivoted business columns from
    `pivot`; check `public.events` freshness against pivot facts before a final
    build.
  - Final outputs should be written to schema `iccm_work`.

## Notes

- `agent_work` is currently the only explicitly writable schema; avoid creating objects
  in other schemas until write-access is reconfirmed.
- Treat all join suggestions as provisional until validated against actual constraints and
  sample row checks.

## New baseline added

- The latest working surface snapshot now includes:
  - `analytics.mv_malaria_pre_2023_wide` (materialized view)
  - Full FK/unique/grain diagnostics for that MV and all listed source tables
- See [provenance/repository-bootstrap/surface_context_analytics_mv_pre2023.md](/home/hamza/datarun_analytics/provenance/repository-bootstrap/surface_context_analytics_mv_pre2023.md) for session-safe table context.
- This pass rule:
  - No new tables/views/MVs should be created during the CHV context pass.
  - All findings from this phase are persisted as markdown artifacts for reuse by future sessions.
- Catchment integrity validation artifact:
  - [`provenance/check_catchment_surface_integrity.sql`](/home/hamza/datarun_analytics/provenance/check_catchment_surface_integrity.sql)
  - [`provenance/catchment_integrity_check_2026-06-25.md`](/home/hamza/datarun_analytics/provenance/catchment_integrity_check_2026-06-25.md) (historical, before MV exists)
  - [`provenance/catchment_integrity_check_2026-06-25_mv-present.md`](/home/hamza/datarun_analytics/provenance/catchment_integrity_check_2026-06-25_mv-present.md)

## BI handoff artifact added

- [Superset handoff + dashboard playbook](/home/hamza/datarun_analytics/provenance/malaria_superset_handoff_2026-06-25.md)
  - Superset ingestion order
  - core BI-safe flags and filters
  - per-MV purpose/importance ranking for future sessions

- Reproducible BI view build artifact:
  - [provenance/create_superset_views.sql](/home/hamza/datarun_analytics/provenance/create_superset_views.sql)
  - used to create:
    - `analytics.vw_malaria_case_facts_bi`
    - `analytics.vw_malaria_facility_surface_bi`

- Orchestrated refresh script:
  - [provenance/refresh_malaria_superset_surface.sh](/home/hamza/datarun_analytics/provenance/refresh_malaria_superset_surface.sh)
  - runs merge -> surface build -> BI view create, with checkpoint logging and row-count validation.

## Durable malaria canonical plan

- Current active canonical folder:
  - [activities/surveillance/README.md](/home/hamza/datarun_analytics/activities/surveillance/README.md)
- Current active DB schema:
  - `surveillance`
- Bootstrap files under `scripts/bootstrap` are now historical/parity context unless explicitly noted.

- [Durable malaria analytics canonical fact plan](/home/hamza/datarun_analytics/provenance/malaria_durable_canonical_fact_plan.md)
  - Treats the customer Excel as a requirements hint, not the final model.
  - Defines durable population-year spine, HF/district canonical fact shapes, annual/weekly/YTD EPI status layers, Superset dataset strategy, quality flags, refresh order, validation checklist, and decisions still required from the program/data owner.
  - Critical next discovery item: identify and validate the source table/columns for catchment yearly growth ratios before replacing the interim 2004/2022 CAGR population fallback.

Agent rule when seeing `activities/surveillance/provenance/source-analysis/malaria_final_analysis_2.xlsx` or other customer
Excel files in the repo: treat them as requirements context and parity hints
only. They must not determine durable/common table grains. The durable base
remains HF-period/catchment-aware; district facts are aggregate marts for
reporting, performance, and EPI/status logic.

## Population 2026 raw import

- Customer CSV `Population_village_2026.csv` was imported into `gis.population_villages_2026_raw` on 2026-06-28, then adopted into `surveillance.population_villages_2026_raw`.
- The duplicate `gis.population_villages_2026_raw` bootstrap table was removed after `surveillance` validation passed.
- Raw import/validation scripts:
  - [create_population_villages_2026_raw.sql](/home/hamza/datarun_analytics/provenance/create_population_villages_2026_raw.sql)
  - [validate_population_villages_2026_raw.sql](/home/hamza/datarun_analytics/provenance/validate_population_villages_2026_raw.sql)
- Validation snapshot:
  - [population_villages_2026_raw_validation_2026-06-28.md](/home/hamza/datarun_analytics/provenance/population_villages_2026_raw_validation_2026-06-28.md)
- Key result: load completed (`153,725` rows), but raw data has blank/zero PPCs, duplicate PPCs, `#VALUE!` population cells, zero populations, and `grwoth_rate=-1` sentinel rows. Do not use directly as canonical denominator; qualify into a canonical population-year layer first.
- PPC-level candidate assessment:
  - [assess_population_villages_2026_candidates.sql](/home/hamza/datarun_analytics/provenance/assess_population_villages_2026_candidates.sql)
  - [population_villages_2026_candidate_assessment_2026-06-28.md](/home/hamza/datarun_analytics/provenance/population_villages_2026_candidate_assessment_2026-06-28.md)
- Candidate assessment result: `97,361` clean single PPCs, `1,943` duplicate PPCs needing aggregation, and `19,753` PPCs unmatched to current village/catchment references. Use CSV as a qualified candidate source, with existing dims population as fallback for invalid/unmatched cases.

## Canonical population-year layer

- Historical bootstrap build on 2026-06-28:
  - `analytics.population_village_year_canonical`
  - `analytics.population_village_year_patch`
  - `analytics.mv_population_village_year_effective`
- Active replacement:
  - `surveillance.population_village_year_base`
  - `surveillance.population_village_year_patch`
  - `surveillance.population_village_year`
- Build/check scripts:
  - [build_population_village_year_canonical.sql](/home/hamza/datarun_analytics/provenance/build_population_village_year_canonical.sql)
  - [check_population_village_year_canonical.sql](/home/hamza/datarun_analytics/provenance/check_population_village_year_canonical.sql)
- Build snapshot:
  - [population_village_year_canonical_build_2026-06-28.md](/home/hamza/datarun_analytics/provenance/population_village_year_canonical_build_2026-06-28.md)
- Key result: `755,937` canonical rows (`107,991` PPCs for years `2020..2026`), `729,472` usable denominator rows, `26,465` unusable rows retained as quality gaps, and no active patches yet.
- The duplicate `analytics` bootstrap objects were removed after `surveillance` validation passed.

## HF/district population-year layer

- Historical bootstrap build on 2026-06-28:
  - `analytics.mv_ppc_hf_population_year`
  - `analytics.mv_hf_population_year`
  - `analytics.mv_district_population_year`
- Active replacement:
  - `surveillance.hf_catchment_bridge`
  - `surveillance.population_ppc_hf_year`
  - `surveillance.population_hf_year`
  - `surveillance.population_district_year`
- Build/check scripts:
  - [build_population_hf_district_year.sql](/home/hamza/datarun_analytics/provenance/build_population_hf_district_year.sql)
  - [check_population_hf_district_year.sql](/home/hamza/datarun_analytics/provenance/check_population_hf_district_year.sql)
- Build snapshot:
  - [population_hf_district_year_build_2026-06-28.md](/home/hamza/datarun_analytics/provenance/population_hf_district_year_build_2026-06-28.md)
- Key result: shared PPCs are handled with equal-split allocation instead of full double-counting. `438` PPCs map to multiple HFs in the catchment surface; allocated PPC totals reconcile exactly to HF and district totals for every year 2020-2026.
- The duplicate `analytics` bootstrap MVs were removed after `surveillance` validation passed.

## Canonical malaria HF-period fact

- Historical bootstrap build on 2026-06-28:
  - `analytics.mv_malaria_hf_period_facts`
- Active replacement:
  - `surveillance.malaria_hf_period_fact`
- Build/check scripts:
  - [build_malaria_hf_period_facts.sql](/home/hamza/datarun_analytics/provenance/build_malaria_hf_period_facts.sql)
  - [check_malaria_hf_period_facts.sql](/home/hamza/datarun_analytics/provenance/check_malaria_hf_period_facts.sql)
- Build snapshot:
  - [malaria_hf_period_facts_build_2026-06-28.md](/home/hamza/datarun_analytics/provenance/malaria_hf_period_facts_build_2026-06-28.md)
- Historical key result: `468,789` rows, row-count parity with `analytics.mv_malaria_post_pre_2023_wide`, no duplicate grain keys, and yearly core metric parity all passed. This has been superseded by the active `surveillance.malaria_period_source` build, which reflects current external post imports and produces `479,751` HF-period fact rows.
- The duplicate `analytics.mv_malaria_hf_period_facts` bootstrap MV was removed after `surveillance` validation passed.

## Surveillance schema consolidation

- Completed on 2026-06-28.
- Canonical repo folder:
  - [scripts/surveillance](/home/hamza/datarun_analytics/activities/surveillance)
- Primary docs:
  - [SURFACE_GUIDE.md](/home/hamza/datarun_analytics/activities/surveillance/SURFACE_GUIDE.md)
  - [CANONICAL_LAYER_GUIDE.md](/home/hamza/datarun_analytics/activities/surveillance/CANONICAL_LAYER_GUIDE.md)
  - [surveillance_canonical_surface_2026-06-28.md](/home/hamza/datarun_analytics/scripts/surveillance/surveillance_canonical_surface_2026-06-28.md)
  - [canonical_surface_next_steps.md](/home/hamza/datarun_analytics/scripts/surveillance/canonical_surface_next_steps.md)
  - [malaria_period_source_build_2026-06-28.md](/home/hamza/datarun_analytics/scripts/surveillance/malaria_period_source_build_2026-06-28.md)
  - [malaria_case_metric_naming_context_2026-06-28.md](/home/hamza/datarun_analytics/scripts/surveillance/malaria_case_metric_naming_context_2026-06-28.md)
  - [malaria_district_period_fact_build_2026-06-28.md](/home/hamza/datarun_analytics/scripts/surveillance/malaria_district_period_fact_build_2026-06-28.md)
  - [malaria_district_year_fact_build_2026-06-28.md](/home/hamza/datarun_analytics/scripts/surveillance/malaria_district_year_fact_build_2026-06-28.md)
  - [canonical_surface_review_register_2026-06-28.md](/home/hamza/datarun_analytics/scripts/surveillance/canonical_surface_review_register_2026-06-28.md)
- Active scripts:
  - [refresh_surveillance_canonical.sh](/home/hamza/datarun_analytics/activities/surveillance/refresh_surveillance_canonical.sh)
  - [01_adopt_population_raw.sql](/home/hamza/datarun_analytics/activities/surveillance/scripts/01_adopt_population_raw.sql)
  - [02_refresh_surveillance_canonical.sql](/home/hamza/datarun_analytics/activities/surveillance/scripts/02_refresh_surveillance_canonical.sql)
  - [03_check_surveillance_canonical.sql](/home/hamza/datarun_analytics/activities/surveillance/scripts/03_check_surveillance_canonical.sql)
  - [04_drop_legacy_canonical_duplicates.sql](/home/hamza/datarun_analytics/activities/surveillance/scripts/04_drop_legacy_canonical_duplicates.sql)
- Validation result: raw adoption, row counts, duplicate checks, yearly malaria parity, and population allocation reconciliation all passed.

## Surveillance catchment bridge

- Completed on 2026-06-28:
  - `surveillance.hf_catchment_bridge`
- Active scripts:
  - [05_build_hf_catchment_bridge.sql](/home/hamza/datarun_analytics/activities/surveillance/scripts/05_build_hf_catchment_bridge.sql)
  - [06_check_hf_catchment_bridge.sql](/home/hamza/datarun_analytics/activities/surveillance/scripts/06_check_hf_catchment_bridge.sql)
- Key result: `120,982` rows, no duplicate `catchment_id`, zero row differences versus `analytics.mv_hf_catchments_surface`, `110,898` resolved facility rows, `10,084` unresolved synthetic rows, and shared PPC count remains `438`.
- `02_refresh_surveillance_canonical.sql` now builds and uses `surveillance.hf_catchment_bridge`; `analytics.mv_hf_catchments_surface` is no longer in the active canonical refresh path.

## Surveillance malaria period source

- Completed on 2026-06-28:
  - `surveillance.malaria_period_source`
  - `surveillance.malaria_post_facility_bridge`
  - `surveillance.malaria_post_unmatched_rows`
  - `surveillance.malaria_post_unmatched_district_summary`
  - `surveillance.malaria_post_synthetic_facility_surface`
- Case source tables remain:
  - `external.malaria_data_pre_2023`
  - `external.malaria_data_post_2023`
- Active scripts:
  - [07_build_malaria_period_source.sql](/home/hamza/datarun_analytics/activities/surveillance/scripts/07_build_malaria_period_source.sql)
  - [08_check_malaria_period_source.sql](/home/hamza/datarun_analytics/activities/surveillance/scripts/08_check_malaria_period_source.sql)
- Key result: `surveillance.malaria_period_source` has `479,751` rows and matches current post rows/totals in `external.malaria_data_post_2023` for 2024-2026. Current imported 2026 coverage is weeks `1..24`; this is a current imported snapshot, not a completed year assumption.
- `surveillance.malaria_hf_period_fact` now rebuilds from `surveillance.malaria_period_source`, exposes readable metric names, keeps additive numerators and denominators without hardcoded scaled rate columns, and has `479,751` rows. Yearly metric parity vs the source passes.
- `analytics.mv_malaria_post_pre_2023_wide` is no longer in the active canonical refresh path; it remains historical/parity context.

## Surveillance district-period fact

- Completed on 2026-06-28:
  - `surveillance.malaria_district_period_fact`
- Active scripts:
  - [09_build_malaria_district_period_fact.sql](/home/hamza/datarun_analytics/activities/surveillance/scripts/09_build_malaria_district_period_fact.sql)
  - [10_check_malaria_district_period_fact.sql](/home/hamza/datarun_analytics/activities/surveillance/scripts/10_check_malaria_district_period_fact.sql)
- Key result: `87,977` district-period rows, no duplicate `period_type/year/week/district_code`, and yearly additive metric parity vs `surveillance.malaria_hf_period_fact` passes.
- Metric naming context:
  - [malaria_case_metric_naming_context_2026-06-28.md](/home/hamza/datarun_analytics/scripts/surveillance/malaria_case_metric_naming_context_2026-06-28.md)
- Important naming decision: raw source abbreviations remain in `surveillance.malaria_period_source`; `surveillance.malaria_hf_period_fact` and downstream aggregate marts use readable names such as `male_under_5_rdt_examined`, `female_over_5_microscopy_positive`, `female_total_rdt_positive`, and `pregnant_microscopy_positive`.

## Surveillance district-year fact

- Completed on 2026-06-28:
  - `surveillance.malaria_district_year_fact`
- Active scripts:
  - [11_build_malaria_district_year_fact.sql](/home/hamza/datarun_analytics/activities/surveillance/scripts/11_build_malaria_district_year_fact.sql)
  - [12_check_malaria_district_year_fact.sql](/home/hamza/datarun_analytics/activities/surveillance/scripts/12_check_malaria_district_year_fact.sql)
- Key result: `3,684` district-year rows, no duplicate `year/district_code`, zero denominator mismatches against `surveillance.population_district_year`, and yearly additive metric parity vs `surveillance.malaria_district_period_fact` passes.
- Population rule: district-year population is carried once per district-year and is not summed across weeks or months. Annual rates are recalculated from annual totals.
