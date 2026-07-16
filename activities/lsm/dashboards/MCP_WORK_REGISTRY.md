# LSM Superset MCP Work Registry

This registry records Superset assets created or updated for the July 2026 LSM
operational dashboard.

Preview-only charts are not listed. Every saved virtual dataset, chart,
dashboard, or saved SQL query must be added after Superset returns its ID or
UUID.

Current standing: the seven checked datasets, 24 specified charts, and the
published daily-operations dashboard are saved on the active `datarun_meta`
connection. The dashboard and every created dataset/chart are owned by
`admin`. Q02's one-time overwrite-save remains an external registry handoff
because the dashboard contains no manuals, notes, or placeholders. MCP could
not persist Q02's raw-table query context and no weaker chart replaced it. The
tracked dashboard validator keeps live dataset counts behind the explicit
`LSM_VALIDATE_LIVE_COUNTS=1` opt-in.

Runtime standing: the dashboard uses eight native deferred tabs; every chart is
present once, exactly five prominent native filters have checked cross-dataset
targets/cascades, and no markdown component exists. All six public metric names
remain exact materialized projections. A small materialized one-row-per-team
identity dimension is paid once per manual refresh, and thin management views
add readable current occupants without changing metric rows or grains. The
bounded seven-dataset live-count acceptance completes in about twenty seconds
including Superset application startup. No Superset/PostgreSQL resource or
runtime setting changed. Repeat browser acceptance remains.

Freshness standing: the timer is parked. During the campaign, operators run the
repository-owned manual refresh after a completed Airbyte source advance. It
refreshes the team-identity dimension once and the six metric projections
sequentially.

| date | action | asset type | Superset ID/UUID | title/name | source | status | note |
| --- | --- | --- | --- | --- | --- | --- | --- |
| 2026-07-15 | create | virtual dataset | 185 | `lsm_submission_status_workday` | `lsm_work.lsm_submission_status_workday` | active | owned by `admin`; complete checked metadata |
| 2026-07-15 | create | virtual dataset | 186 | `lsm_field_progress_workday` | `lsm_work.lsm_field_progress_workday` | active | owned by `admin`; complete checked metadata |
| 2026-07-15 | create | virtual dataset | 187 | `lsm_supervision_progress_workday` | `lsm_work.lsm_supervision_progress_workday` | active | owned by `admin`; complete checked metadata |
| 2026-07-15 | create | virtual dataset | 188 | `lsm_larvicide_reported_workday` | `lsm_work.lsm_larvicide_reported_workday` | active | owned by `admin`; complete checked metadata |
| 2026-07-15 | create | virtual dataset | 189 | `lsm_field_intervention_workday` | checked field-progress JSON derivation | active | owned by `admin`; valid empty state before intervention observations |
| 2026-07-15 | create | virtual dataset | 190 | `lsm_data_quality_issue` | `lsm_work.lsm_data_quality_issue` | active | owned by `admin`; complete checked metadata; exact materialized serving projection under the unchanged public name |
| 2026-07-15 | create | virtual dataset | 191 | `lsm_entomology_observation_summary` | `lsm_work.lsm_entomology_observation_summary` | active | owned by `admin`; registered through app-context fallback after MCP sampling stalled |
| 2026-07-15 | create | chart | 610 | Operational Freshness By Form And Team | dataset 185 / R01 | active | table |
| 2026-07-15 | create | chart | 611 | Configured And Observed Team-Workdays | dataset 185 / R02 | active | stacked bar; chart-data query passed |
| 2026-07-15 | create | chart | 612 | Production Submissions By Form And Workday | dataset 185 / R03 | active | grouped bar |
| 2026-07-15 | create | chart | 613 | Readiness And Reporting Matrix | dataset 185 / R04 | active | accepted table presentation |
| 2026-07-15 | create | chart | 614 | Snapshot And Live Cumulative Progress | dataset 186 / F01 | active | line; ratio-of-sums metrics |
| 2026-07-15 | create | chart | 615 | Daily Targets Worked | dataset 186 / F02 | active | bar |
| 2026-07-15 | create | chart | 616 | Field Team Progress Review | dataset 186 / F03 | active | table |
| 2026-07-15 | create | chart | 617 | Field Workload And Reported Outputs | dataset 186 / F04 | active | native mixed time series; live chart-data query passed |
| 2026-07-15 | create | chart | 618 | Intervention Mix | dataset 189 / F05 | active | stacked bar; live query confirmed the valid empty state |
| 2026-07-15 | create | chart | 619 | Form Entry Duration And Time Issues | dataset 186 / F06 | active | table |
| 2026-07-15 | create | chart | 620 | Supervisor Reporting Coverage | dataset 187 / S01 | active | grouped bar; live chart-data query passed |
| 2026-07-15 | create | chart | 621 | Supervisor And Direct Progress Comparison | dataset 187 / S02 | active | table |
| 2026-07-15 | create | chart | 622 | Supervisor Report Ratio Difference | dataset 187 / S03 | active | accepted table presentation; no threshold coloring |
| 2026-07-15 | create | chart | 623 | Team Progress For Management Feedback | dataset 187 / S04 | active | table |
| 2026-07-15 | create | chart | 624 | Reported Management Outputs | dataset 187 / S05 | active | table |
| 2026-07-15 | create | chart | 625 | Larvicide Reported Quantities | dataset 188 / L01 | active | unit-safe table; live query returned 84 kg / 84,000 g opening totals |
| 2026-07-15 | create | chart | 626 | Larvicide Movement Reporting Context | dataset 188 / L02 | active | table; not inventory balance |
| 2026-07-15 | create | chart | 627 | Larvicide Reporting Diagnostics | dataset 188 / L03 | active | accepted diagnostic table |
| 2026-07-15 | create | chart | 628 | Entomology Visits And Detail Activity | dataset 191 / E01 | active | grouped bar |
| 2026-07-15 | create | chart | 629 | Entomology Positivity Measures | dataset 191 / E02 | active | grouped bar; phase/form retained; live chart-data query passed |
| 2026-07-15 | create | chart | 630 | Entomology Observation Summary | dataset 191 / E03 | active | table |
| 2026-07-15 | create | chart | 631 | Collected Adults And Habitat Observations | dataset 191 / E04 | active | grouped bar |
| 2026-07-15 | create | chart | 632 | Open Data Quality Issues | dataset 190 / Q01 | active | grouped bar |
| 2026-07-15 | create | chart | 633 | Data Quality Drill-Through | dataset 190 / Q02 | manual save | exact raw table with stable lineage; 14 serving rows returned in 261 ms; open `/explore/?slice_id=633`, Save, Overwrite to persist `query_context` |
| 2026-07-15 | create/update | dashboard | 194 | LSM July 2026 - Daily Operations | charts 610–633 | deferred layout active | unpublished; eight native tabs; metadata/filter scopes validated; no manuals, notes, or placeholders; default-tab browser load pending |
| 2026-07-16 | update | virtual datasets | 185–191 | seven LSM datasets | checked `*_dashboard` management views | active | same IDs and metric grains; readable occupant first names added; logins and app-user UIDs retained as dataset-only fields |
| 2026-07-16 | update | charts | 610–633 | 24 LSM charts | datasets 185–191 | active | chart types and metrics unchanged; management tables use occupant first names; all charts carry global cross-filter metadata and emit-filter configuration |
| 2026-07-16 | update | dashboard | 194 | LSM July 2026 - Daily Operations | charts 610–633 | active | unpublished; owner `admin`; exactly Workday, Governorate, District, Operational Supervisor, and Team native filters; District and Team cascades validated |
| 2026-07-17 | update | virtual datasets | 185, 190 | submission status and data quality | checked dashboard compositions | active | dataset 185 adds field-work-only field-team identity; dataset 190 adds derived operational workday date; existing SQL, metrics, owners, and primary datetime columns retained |
| 2026-07-17 | targeted update | dashboard | 194 | LSM July 2026 - Daily Operations | live dashboard metadata | active | published; Workday targets 185–190, Operational Supervisor targets 185–191, and Team uses field-team semantics on 185–189; 24 charts and live layout preserved |
