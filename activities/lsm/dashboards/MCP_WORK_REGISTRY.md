# LSM Superset MCP Work Registry

This registry records Superset assets created or updated for the July 2026 LSM
operational dashboard.

Preview-only charts are not listed. Every saved virtual dataset, chart,
dashboard, or saved SQL query must be added after Superset returns its ID or
UUID.

Current standing: the seven checked datasets, 24 specified charts, and the
unpublished daily-operations dashboard are saved on the active `datarun_meta`
connection. The dashboard and every created dataset/chart are owned by
`admin`. Source-date filtering remains a named manual dashboard placeholder so
different operational timestamp columns are not silently treated as one axis.
Q02 remains the exact raw-lineage table and has a named one-save placeholder;
MCP could not persist its raw-table query context and no weaker chart replaced
it. The tracked dashboard validator now keeps live dataset counts behind the
explicit `LSM_VALIDATE_LIVE_COUNTS=1` opt-in.

Runtime standing: metadata validation passes, but whole-dashboard load remains
paused pending deferred section loading. PostgreSQL suffered global host OOM
at `15:33:48` and `16:11:56` UTC under concurrent chart queries; Superset
remained ready. Q02 alone later timed out at 55 seconds and peaked at 1.24 GB.
Its unchanged public dataset now reads the exact materialized quality serving
projection: all 14 raw-lineage rows returned in 261 ms with no measurable
service-memory rise. No Superset/PostgreSQL setting or resource, dataset
semantic, column, grain, or chart presentation changed.

Freshness standing: the repository-owned quality refresh timer is enabled on
`postgresql.lab`. It checks the relevant canonical source signature every 15
minutes, waits ten minutes for changing extraction state to settle, refreshes
only after advancement, and skips unchanged data. The first controlled run
succeeded and the immediate second run proved the unchanged skip path.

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
| 2026-07-15 | create | dashboard | 194 | LSM July 2026 - Daily Operations | charts 610–633 | runtime pause | unpublished; metadata validated; whole-dashboard load pending controlled datasource profiling |
