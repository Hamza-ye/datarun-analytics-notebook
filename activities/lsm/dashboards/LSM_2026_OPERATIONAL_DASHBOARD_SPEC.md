# LSM 2026 Operational Dashboard Specification

Date: 2026-07-15

Status: implemented as unpublished Superset dashboard `194`; metadata,
ownership, exact eight-tab deferred layout, filter tab scope, and
representative single-chart validation passed. One browser-load acceptance and
the external Q02 UI save remain before user polish.

Dashboard title:

```text
LSM July 2026 - Daily Operations
```

## Purpose And Authority

The dashboard gives management and M&E Day-1 visibility into readiness,
reported operations, direct field progress, supervision, larvicide reporting,
entomology observations, and data-quality issues by responsible supervisor and
field team. Users can use the evidence in their normal team and supervisor
communication; the dashboard does not create a contact workflow, approval
queue, performance grade, or threshold gate.

Business meaning is governed by the
[operational analytics contract](../contracts/LSM_2026_OPERATIONAL_ANALYTICS_CONTRACT.md).
Database grains and current local standing are recorded in the
[operational metric checkpoint](../provenance/lsm003_operational_metric_build_2026-07-15.md).
This file owns BI composition, aggregation rules, dataset metadata intent, and
chart acceptance. Saved asset IDs belong only in
[MCP_WORK_REGISTRY.md](MCP_WORK_REGISTRY.md).

## Hard Presentation Rules

- Show configured zero-state rows. Zero means no observed production row for
  the displayed team/form/workday; it does not mean late or poor performance.
- Use team-selected workday/source date, submission creation, and form
  start/finish as operational time. Never expose or calculate with Airbyte or
  event/tall transformation timestamps.
- Keep go-live snapshot and current live scope side by side. Snapshot is the
  headline progress denominator; live scope change is context.
- Keep direct field evidence, source-reported supervision, derived supervision,
  and their differences as separate measures.
- Never average row-level percentages. Sum numerators and denominators first.
- Never sum cumulative progress across workdays. Group by or filter to one
  workday before aggregating a cumulative measure.
- Never combine larvicide products or incompatible base units in a quantity.
  Native and normalized values remain visibly labelled.
- Treat larvicide opening/closing as supervisor-level product snapshots with no
  selected team. Require and display selected team for journal/returned flows.
- Keep entomology phase, form, surveillance type/mode, method, and target or
  station in any later comparison. Do not label observed differences as causal
  effect.
- Keep warnings and unresolved issues visible. Do not turn them into a blended
  quality or performance score.
- Do not create stale/fresh, good/bad, red/amber/green, or team ranking labels
  from an unselected threshold.

## Virtual Dataset Contract

Create the following six virtual datasets on the active `datarun_meta`
database connection. Dataset names intentionally match their checked source
views.

| dataset | SQL | declared grain | datetime columns |
| --- | --- | --- | --- |
| `lsm_submission_status_workday` | `SELECT * FROM lsm_work.lsm_submission_status_workday` | configured or observed form + reporting team + selected workday | `workday_date`, `latest_source_date`, `latest_submission_created_date`, `latest_start_entry_time`, `latest_finished_entry_time` |
| `lsm_field_progress_workday` | `SELECT * FROM lsm_work.lsm_field_progress_workday` | field team + target governorate + target district + selected workday | `workday_date`, `latest_source_date`, `latest_submission_created_date`, `latest_start_entry_time`, `latest_finished_entry_time` |
| `lsm_supervision_progress_workday` | `SELECT * FROM lsm_work.lsm_supervision_progress_workday` | operational supervisor + selected field team + selected workday | `workday_date`, `latest_report_source_date`, `latest_report_submission_created_date`, `latest_report_finished_entry_time`, `latest_direct_source_date`, `latest_direct_submission_created_date` |
| `lsm_larvicide_reported_workday` | `SELECT * FROM lsm_work.lsm_larvicide_reported_workday` | operational supervisor + applicable selected field team + selected workday + product + native unit + base unit + movement; team is not applicable for opening/closing | `workday_date`, `latest_source_date`, `latest_submission_created_date`, `latest_finished_entry_time` |
| `lsm_entomology_observation_summary` | `SELECT * FROM lsm_work.lsm_entomology_observation_summary` | phase + form + surveillance type/mode/method + station + target + supervisor + submitting team | `first_source_date`, `latest_source_date`, `latest_submission_created_date`, `latest_finished_entry_time` |
| `lsm_data_quality_issue` | `SELECT * FROM lsm_work.lsm_data_quality_issue` | issue code + affected lineage key | `source_date`, `submission_created_date` |

Mark every listed timestamp as a datetime column. Use the first listed column as
`main_dttm_col` where Superset requires one. Do not apply a dashboard-wide time
range by default: zero-state rows have no observed timestamp and would
disappear. Source-date filters are scoped only to charts whose data exists at
an observed source-date grain.

Create this checked-surface derivation in the same deployment for intervention
mix charts; zero production values are a valid empty result and do not block
creation:

```sql
SELECT
    field_progress_workday_key,
    field_team_uid,
    field_team_code,
    field_team_name,
    operational_supervisor_team_uid,
    operational_supervisor_team_code,
    operational_supervisor_team_name,
    governorate_uid,
    governorate_code,
    governorate_name,
    district_uid,
    district_code,
    district_name,
    workday_option_uid,
    workday_code,
    workday_name,
    workday_sort_order,
    workday_date,
    category.key AS intervention_code,
    category.value::bigint AS intervention_detail_count,
    metric_quality_status
FROM lsm_work.lsm_field_progress_workday progress
CROSS JOIN LATERAL jsonb_each_text(
    progress.intervention_category_counts_json
) category
```

Save it as `lsm_field_intervention_workday`. Its grain is field metric row +
intervention code, and `workday_date` is its main datetime. It may be empty
before field production values arrive.

## Dataset Metadata

Every physical column must receive a plain-language description that states
its role, grain, unit where applicable, and whether it is recorded, current,
snapshot, live, source-reported, derived, direct, or diagnostic. Metadata
application must finish with `missing_col_desc=0` for every dataset.

Descriptions must preserve these distinctions:

- `go_live_*`: insert-once stable campaign snapshot context;
- `live_*`: current assignment/target membership at rebuild time;
- `daily_*`: observations for the selected workday only;
- `cumulative_*`: distinct observations up to the selected workday;
- `source_reported_*`: value reported by a supervisor form;
- `derived_reported_*`: calculation from supervisor-reported components;
- `direct_*`: calculation from direct field submissions;
- `reported_*_native_quantity`: source quantity in submitted product/unit;
- `reported_*_normalized_quantity`: accepted product-specific base-unit value;
- `*_warning_count` and quality statuses: visible diagnostics, not exclusions or
  scores.

Readable verbose labels are required for chart-facing columns. Ratios use D3
format `.2%`; percentages already multiplied by 100 use `.1f`; counts have a
blank D3 format; quantities use `.2f` unless observed precision supports a
narrower display.

## Reusable Metric Definitions

### Submission status

| metric | expression | constraint |
| --- | --- | --- |
| `configured_reporting_teams` | `COUNT(DISTINCT CASE WHEN configured_current_team_flag THEN reporting_team_uid END)` | group/filter by workday when presenting workday state |
| `observed_reporting_teams` | `COUNT(DISTINCT CASE WHEN reporting_status = 'observed' THEN reporting_team_uid END)` | observed segment; stack with not-yet-observed so the total reconciles to configured teams |
| `production_submissions` | `SUM(production_submission_count)` | safe at displayed form/team/workday groups |
| `reported_targets` | `SUM(distinct_reported_target_count)` | do not sum across workdays as a cumulative target metric |
| `not_yet_observed_team_workdays` | `COUNT(*) FILTER (WHERE reporting_status = 'not_yet_observed')` | a visibility count, not lateness |
| `submission_warning_rows` | `COUNT(*) FILTER (WHERE metric_quality_status <> 'valid')` | diagnostic only |

### Direct field progress

| metric | expression | constraint |
| --- | --- | --- |
| `snapshot_progress_ratio` | `SUM(cumulative_snapshot_target_count)::numeric / NULLIF(SUM(go_live_target_count), 0)` | chart must group by or filter to one workday |
| `live_progress_ratio` | `SUM(cumulative_live_target_count)::numeric / NULLIF(SUM(live_target_count), 0)` | chart must group by or filter to one workday |
| `daily_targets_worked` | `SUM(daily_distinct_target_count)` | safe by workday; team/target allocation prevents cross-row duplication |
| `field_production_submissions` | `SUM(production_submission_count)` | direct field submissions only |
| `breeding_source_details` | `SUM(breeding_source_detail_count)` | detail events, not reported habitat total |
| `reported_breeding_habitats` | `SUM(reported_breeding_habitat_count)` | source-reported count, kept separate from details |
| `larval_positivity_ratio` | `SUM(larval_positive_detail_count)::numeric / NULLIF(SUM(larval_presence_answered_detail_count), 0)` | never average stored ratios |
| `reported_temphos_ml` | `SUM(reported_temphos_ml)` | field-form quantity already in millilitres |
| `reported_growth_regulator_grams` | `SUM(reported_growth_regulator_grams)` | field-form quantity already in grams |

### Supervision and reconciliation

Use row fields for the selected team/workday table. For supervisor-level
coverage charts grouped by supervisor and workday:

| metric | expression | constraint |
| --- | --- | --- |
| `expected_managed_teams` | `COUNT(DISTINCT CASE WHEN current_managed_team_flag THEN field_team_uid END)` | group by operational supervisor + workday |
| `reported_managed_teams` | `COUNT(DISTINCT CASE WHEN current_managed_team_flag AND observation_status = 'observed' THEN field_team_uid END)` | latest report per team/workday is already selected |
| `missing_managed_teams` | expected distinct teams minus reported distinct teams | calculate from the two metrics, floored at zero |
| `direct_snapshot_progress_ratio` | `SUM(direct_cumulative_snapshot_target_count)::numeric / NULLIF(SUM(direct_go_live_target_count), 0)` | group/filter to one workday; never average team percentages |

The source-reported ratio and derived ratio must be displayed side by side at
selected-team/workday grain. Do not aggregate their stored percentages across
teams. For a supervisor summary, sum covered and remaining first and derive
`covered / (covered + remaining)`.

### Larvicide reporting

| metric | expression | constraint |
| --- | --- | --- |
| `movement_details` | `SUM(movement_detail_count)` | group by product + native unit + base unit + movement |
| `native_reported_quantity` | `SUM(reported_single_field_native_quantity)` | never combine different native units |
| `normalized_reported_quantity` | `SUM(reported_single_field_normalized_quantity)` | never combine grams and millilitres |
| `larvicide_diagnostic_rows` | sum of applicable/nonapplicable/negative/journal diagnostic row counts | diagnostic only, not inventory variance |

Opening, delivered, consumed, remaining, returned, and closing stay as separate
series. No net movement or closing-balance metric is defined.

### Entomology

| metric | expression | constraint |
| --- | --- | --- |
| `entomology_visits` | `SUM(visit_count)` | group/filter by phase and compatible collection context |
| `habitat_positivity_ratio` | `SUM(habitats_positive_count) / NULLIF(SUM(habitats_explored_count), 0)` | compatible indoor groups only |
| `larval_positivity_ratio` | `SUM(larval_positive_detail_count)::numeric / NULLIF(SUM(larval_presence_answered_detail_count), 0)` | compatible outdoor groups only |
| `adult_positivity_ratio` | `SUM(adult_positive_visit_count)::numeric / NULLIF(SUM(adult_presence_answered_visit_count), 0)` | compatible indoor groups only |
| `adult_mosquitoes_collected` | `SUM(adult_mosquitoes_collected)` | retain method/mode filters |

### Data quality

| metric | expression | constraint |
| --- | --- | --- |
| `open_issue_rows` | `COUNT(*)` | one issue code + lineage key per row |
| `affected_submissions` | `COUNT(DISTINCT submission_uid)` | null submission UID remains visible at other lineage grains |
| `affected_details` | `COUNT(DISTINCT detail_event_id)` | detail-grain issues only |

## Dashboard Filters

Native filters are mapped to each compatible dataset; a missing axis on one
dataset must not suppress unrelated charts.

| filter | dataset columns / scope |
| --- | --- |
| Workday | `workday_code` on submission, field, supervision, larvicide, and quality; primary operational navigation |
| Source date | observed timestamp column on field, supervision, larvicide, entomology, and quality charts only; no dashboard default |
| Governorate | `governorate_uid` on field and entomology; quality `target_org_unit_uid` is not substituted for geography |
| District | `district_uid` on field and entomology |
| Operational supervisor | `operational_supervisor_team_uid` on metric datasets; `supervisor_team_uid` on quality |
| Field/reporting/submitting team | map `reporting_team_uid`, `field_team_uid`, `submitting_team_uid` only where their roles match; never equate selected and submitting team silently; larvicide opening/closing remain visible with no selected team |
| Template/form | `template_uid` on submission, entomology, and quality |
| Entomology phase | `entomology_phase` on entomology and quality |
| Target/station | `target_org_unit_uid` and `fixed_station_name` on entomology; target lineage on quality |
| Product | `larvicide_option_uid` on larvicide |
| Native unit | `submitted_unit_option_uid` on larvicide |
| Movement | `movement_option_uid` on larvicide |
| Metric/issue quality | `metric_quality_status` on metric datasets; `issue_severity`, `issue_family`, and `issue_code` on quality |

Operational metric datasets contain production rows by construction, so a
production-classification filter is not fabricated there. It is available on
the quality dataset and future observed-lineage drill-through datasets where
both production and training/test rows are intentionally present.

Superset cannot safely map one native time-range filter to the different
source-date columns while the same datasets use `workday_date` as their main
datetime. Do not replace that distinction with a dashboard-wide main-time
filter. Any later manual source-date filter work is handed off through the
registry and must not add an instruction, note, or placeholder to the saved
dashboard.

Superset MCP cannot persist or reconstruct the `query_context` for Q02's
raw-record table from `all_columns`. The one-time UI action remains a registry
handoff outside the dashboard. It preserves the required raw issue and
stable-lineage columns; do not substitute an aggregated table merely to
satisfy MCP retrieval or add an instruction panel to the dashboard.

## Chart Inventory And Acceptance

Chart codes are stable specification identifiers, not Superset IDs.

| code | chart title | type | dataset | required measures and dimensions |
| --- | --- | --- | --- | --- |
| R01 | `Operational Freshness By Form And Team` | table | submission status | form, team, supervisor, workday, reporting status, latest source/submission/start/finish times, quality |
| R02 | `Configured And Observed Team-Workdays` | stacked bar | submission status | workday; configured teams, observed teams, not-yet-observed rows |
| R03 | `Production Submissions By Form And Workday` | grouped bar | submission status | form + workday; production submissions |
| R04 | `Readiness And Reporting Matrix` | table/heatmap | submission status | form, supervisor, team, workday, configured/live/snapshot targets, reporting status; zero rows retained |
| F01 | `Snapshot And Live Cumulative Progress` | line | field progress | workday; ratio-of-sums snapshot and live progress |
| F02 | `Daily Targets Worked` | bar | field progress | workday; daily distinct targets, snapshot targets, live targets |
| F03 | `Field Team Progress Review` | table | field progress | supervisor, team, governorate, district, workday, snapshot/live counts, ratio, submissions, details, entry duration, quality |
| F04 | `Field Workload And Reported Outputs` | mixed time series | field progress | workday; detail count, reported habitats, larval positive/answered, indoor/sample counts |
| F05 | `Intervention Mix` | stacked bar | field intervention | workday + intervention code; intervention detail count |
| F06 | `Form Entry Duration And Time Issues` | table | field progress | team/workday median/min/max duration, time issue count, operational timestamps |
| S01 | `Supervisor Reporting Coverage` | grouped bar | supervision | supervisor + workday; expected, reported, missing managed teams |
| S02 | `Supervisor And Direct Progress Comparison` | table | supervision | supervisor, field team, workday, covered/remaining, source ratio, derived ratio, direct counts/ratio, differences, status |
| S03 | `Supervisor Report Ratio Difference` | diverging bar/table | supervision | supervisor + team + workday; source-minus-derived ratio; no threshold coloring |
| S04 | `Team Progress For Management Feedback` | table | supervision | supervisor, team, workday, observation/reconciliation status, direct progress and outputs, latest report/direct times, quality |
| S05 | `Reported Management Outputs` | table | supervision | raw habitat/tire/community fields by supervisor + team + workday; label interpretation as pending Day-1 calibration |
| L01 | `Larvicide Reported Quantities` | grouped bar/table | larvicide | product + native unit + base unit + movement + workday; native and normalized quantities visibly separated |
| L02 | `Larvicide Movement Reporting Context` | table | larvicide | supervisor, applicable selected team or explicit not-applicable status, workday, product/unit/movement, raw components, normalized values, quality |
| L03 | `Larvicide Reporting Diagnostics` | bar/table | larvicide | product/unit/movement; applicable, nonapplicable, negative, journal-candidate, authority warnings |
| E01 | `Entomology Visits And Detail Activity` | grouped bar | entomology | phase + form + surveillance context; visits, habitat details, adult details |
| E02 | `Entomology Positivity Measures` | line/bar | entomology | phase + compatible surveillance/method context; ratio-of-sums habitat, larval, adult positivity |
| E03 | `Entomology Observation Summary` | table | entomology | phase, form, type/mode/method/station/target/team, counts, samples, densities, species, quality |
| E04 | `Collected Adults And Habitat Observations` | grouped bar | entomology | phase + compatible context; collected/fed/gravid adults, explored/positive/reported habitats |
| Q01 | `Open Data Quality Issues` | grouped bar | quality | issue family + code + severity; issue rows |
| Q02 | `Data Quality Drill-Through` | table | quality | issue detail, role, form, workday/source date, supervisor/team/target, submission/detail lineage, values |

## Dashboard Layout

Use one native `TABS` component with eight tabs in this order. Only the active
tab loads its charts:

1. `Freshness And Readiness`: R01-R04.
2. `Daily Observed Operations`: R03, F02, and a compact workday/status slice of
   L02 and E01.
3. `Field Progress And Pace`: F01-F06.
4. `Supervision And Direct-Field Reconciliation`: S01-S03 and S05.
5. `Larvicide Reporting`: L01-L03, explicitly labelled “reported quantities —
   not inventory balance”.
6. `Entomology`: E01-E04 with phase always visible.
7. `Team And Supervisor Progress For Feedback`: F03 and S04; default sort is
   missing observation/status first, then supervisor/team name, not a hidden
   performance score.
8. `Data Quality And Lineage`: Q01-Q02.

The grid contains the tabs and charts only. Do not add markdown manuals,
instructions, notes, or placeholders. Zero-state, snapshot/live, larvicide,
and performance semantics remain enforced through dataset/chart definitions,
titles, descriptions, and visible measures.

Use cross-filtering only where the same role and identifier are mapped. A click
on a submitting supervisor must not silently filter a selected field-team axis
as though they were the same role.

## Preview, Save, And Validation Sequence

When remote access returns:

1. Run the tracked remote database preflight and all build/check scripts before
   creating any dataset.
2. Check MCP health, list databases, and confirm the active `datarun_meta`
   database ID rather than relying on a historical ID.
3. Search datasets, charts, and dashboards for exact LSM names; reuse only an
   asset already registered as the same current-path contract.
4. Create the seven virtual datasets above.
5. Apply scoped Superset app-context metadata, requiring expected dataset ID +
   name, complete column descriptions, datetime flags, readable labels, and the
   metric expressions in this specification, using
   `apply_lsm_superset_dataset_metadata.py` with the complete confirmed
   database/dataset ID environment map.
6. Validate each dataset through `get_dataset_info` and a limited SQL aggregate
   reconciled to scripts `06` and `08`.
7. Obtain the chart-type schema, generate a preview, inspect its data, and only
   then save each chart.
8. Validate zero-state charts before production data arrives. Tables and axes
   must remain visible; intervention mix may be truthfully empty.
9. Save the dashboard, arrange the native deferred tabs, configure chart and
   tab scopes for every native filter, and verify cross-filter role mapping.
10. Reconcile saved chart data to checked SQL at the same filters and grains.
11. Add every saved asset ID/UUID to the registry in the same change.

No separate metric-approval gate is required. A source ambiguity discovered in
preview pauses only the affected chart; unaffected assets continue.

## Acceptance

The Superset stage passes when:

- all required datasets have complete descriptions and checked reusable
  metrics;
- zero-state readiness, field, supervision, and larvicide charts render
  without fabricated observations;
- snapshot and live progress are distinct and ratio-of-sums reconciles to SQL;
- direct field, source-reported supervision, and derived supervision are not
  blended;
- native and normalized larvicide quantities are unit-safe and no inventory
  claim appears;
- entomology phase and compatible collection context remain visible;
- team/supervisor review tables expose useful progress and issue evidence
  without threshold grades;
- data-quality issues drill to stable lineage keys;
- saved dashboard/chart totals match checked SQL at identical filters; and
- every saved asset is recorded in the registry.

The tracked validator requires the exact eight-tab order, every chart exactly
once under its owning tab, compatible native-filter chart/tab scope, and no
dashboard markdown. Q02's underlying dataset and raw-column configuration are
accepted before the UI overwrite-save; MCP chart-data retrieval for Q02 is
accepted only after that presentation-persistence step.

`validate_lsm_superset_dashboard.py` defaults to metadata, ownership, chart,
layout, and filter validation. Set `LSM_VALIDATE_LIVE_COUNTS=1` only for an
intentional live-count sweep; representative chart-data checks and the SQL
acceptance suites remain the safer routine freshness path.

Whole-dashboard runtime load originally failed. On 2026-07-15, concurrent
chart requests exhausted memory on the remote PostgreSQL host twice while the
Superset web pod remained ready. Controlled profiling then showed Q02 alone
reached a 55-second statement timeout and 1.24 GB service peak. Its public
dataset name now reads an exact materialized projection of the unchanged issue
calculation; the same 14 raw-lineage rows returned in 261 ms with no measurable
service-memory rise. Refresh is repository-controlled and retains the prior
successful result until replacement completes. No dataset columns, grain,
semantics, chart type, Superset/PostgreSQL resource, timeout, cache, or async
setting changed. The deployed dashboard now uses eight native tabs so inactive
sections do not eagerly query their charts. Metadata acceptance passes; one
browser load of the default tab remains the final runtime check.
