# LSM 2026 Operational Dashboard Specification

Date: 2026-07-17

Status: first version as built on dashboard `194` on this date; that dashboard
has since been stopped in Superset. Ten target
datasets, 39 charts, the exact seven-tab composition, five role-safe native
filters, chart query contexts, ownership, and metadata-only acceptance passed.
All 30 changed or newly created charts passed sequential saved-query
acceptance. Browser visual review and user polish remain outside the replayable
migration boundary.

Dashboard title:

```text
LSM July 2026 - Daily Operations
```

## Purpose And Authority

The dashboard gives management and M&E Day-1 visibility into readiness,
reported operations, field-team progress, supervision, larvicide reporting,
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
- Keep the assignment's planned campaign day separate from the team-selected
  actual Workday. Derive its date from the activity start date and day order.
  Planned-versus-actual reporting is descriptive and does not create a
  behind/on-track grade.
- Keep the Campaign Start Target List and Current Target List side by side. The
  campaign-start list is the headline progress denominator; current-list
  change is context.
- Keep field-team evidence, source-reported supervision, derived supervision,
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
- Keep technical `go_live`, `snapshot`, `detail`, and `direct` names inside SQL,
  lineage, and implementation metadata. Visible titles, legends, columns, and
  descriptions use Campaign Start Target List, Current Target List, Campaign
  Locations Reached, field-team report/progress, breeding-source inspection,
  entomology observation, movement record, team report entry, or affected
  source record as applicable.
- Use `Intervention Type` only for the selected field option. Use
  `Intervention Recorded`, `Positive Source With Intervention`, and their
  coverage ratios for the broader evidence that includes a selected type or a
  positive field-applied product quantity. Do not label that evidence
  `response`.

## Superset Dataset Contract

The field-management rebase installs virtual datasets whose SQL is a minimal
`SELECT *` from the materialized `lsm_field_event_fact`,
`lsm_village_workday_status`, and `lsm_field_intervention_selection` owners.
Do not place a BI-facing regular view or another aggregate between those
materializations and Superset.
Exact inspection evidence and inspection-grain analytics belong to the
field-event dataset. Target zero state, progress, and the minimal additive
field-event rollup needed for a complete target export belong to the
target/workday dataset. Ratios remain dataset metrics rather than stored
columns. Selected intervention categories belong to the intervention-selection
dataset. The legacy field datasets below remain live only until their affected
saved charts pass exact migration acceptance.

The live dashboard retains its established virtual datasets on the active
`datarun_meta` connection. The field rebase adds the three virtual datasets
declared above; they do not replace a live chart until that chart passes exact
migration acceptance. Dataset names intentionally match their checked source
relations. The existing `lsm_field_intervention_workday` dataset remains
available only while the live dashboard migrates.

| dataset | SQL | declared grain | datetime columns |
| --- | --- | --- | --- |
| `lsm_submission_status_workday` | `SELECT * FROM lsm_work.lsm_submission_status_workday_dashboard` | configured or observed form + reporting team + selected workday | `workday_date`, `latest_source_date`, `latest_submission_created_date`, `latest_start_entry_time`, `latest_finished_entry_time` |
| `lsm_field_progress_workday` | `SELECT * FROM lsm_work.lsm_field_progress_workday_dashboard` | field team + target governorate + target district + selected workday | `workday_date`, `latest_source_date`, `latest_submission_created_date`, `latest_start_entry_time`, `latest_finished_entry_time` |
| `lsm_supervision_progress_workday` | `SELECT * FROM lsm_work.lsm_supervision_progress_workday_dashboard` | operational supervisor + selected field team + selected workday | `workday_date`, `latest_report_source_date`, `latest_report_submission_created_date`, `latest_report_finished_entry_time`, `latest_direct_source_date`, `latest_direct_submission_created_date` |
| `lsm_larvicide_reported_workday` | `SELECT * FROM lsm_work.lsm_larvicide_reported_workday_dashboard` | operational supervisor + applicable selected field team + selected workday + product + native unit + base unit + movement; team is not applicable for opening/closing | `workday_date`, `latest_source_date`, `latest_submission_created_date`, `latest_finished_entry_time` |
| `lsm_entomology_observation_summary` | `SELECT * FROM lsm_work.lsm_entomology_observation_summary_dashboard` | phase + form + surveillance type/mode/method + station + target + supervisor + submitting team | `first_source_date`, `latest_source_date`, `latest_submission_created_date`, `latest_finished_entry_time` |
| `lsm_data_quality_issue` | `SELECT * FROM lsm_work.lsm_data_quality_issue_dashboard` | issue code + affected lineage key | `source_date`, `submission_created_date`, `workday_date` |
| `lsm_campaign_pulse_workday` | `SELECT * FROM lsm_work.lsm_campaign_pulse_workday_dashboard` | existing field-progress row enriched with campaign-started-workday and supervisor-reporting flags | `workday_date`, `latest_field_source_date`, `latest_field_submission_created_date`, `latest_field_finished_entry_time`, `latest_supervision_source_date`, `latest_supervision_submission_created_date`, `latest_supervision_finished_entry_time`, `latest_progress_reporting_time` |
| `lsm_field_risk_response_workday` | `SELECT * FROM lsm_work.lsm_field_risk_response_workday_dashboard` | selected workday + supervisor + field team + target + geography + breeding-source type | `workday_date`, `latest_source_date`, `latest_submission_created_date`, `latest_start_entry_time`, `latest_finished_entry_time` |
| `lsm_field_intervention_category_workday` | `SELECT * FROM lsm_work.lsm_field_intervention_category_workday_dashboard` | field-risk/intervention row + resolved intervention type | `workday_date` |
| `lsm_breeding_source_size_detail` | `SELECT * FROM lsm_work.lsm_breeding_source_size_detail_dashboard` | one size-applicable production breeding-source inspection | `workday_date` |

Mark every listed timestamp as a datetime column. Use the first listed column as
`main_dttm_col` where Superset requires one. Do not apply a dashboard-wide time
range by default: zero-state rows have no observed timestamp and would
disappear. Source-date filters are scoped only to charts whose data exists at
an observed source-date grain.

The checked intervention companion is built in the same deployment; zero
production values are a valid empty result and do not block creation:

```sql
SELECT *
FROM lsm_work.lsm_field_intervention_category_workday_dashboard
```

Save it as `lsm_field_intervention_category_workday`. Its grain is one checked
field-risk row plus resolved intervention category, and `workday_date` is its
main datetime. It may be empty before field production values arrive. It does
not expose the direct habitat, positivity-denominator, or product-quantity
measures that category explosion could multiply.

## Dataset Metadata

Every physical column must receive a plain-language description that states
its role, grain, unit where applicable, and whether it is recorded, current,
snapshot, live, source-reported, derived, direct, or diagnostic. Metadata
application must finish with `missing_col_desc=0` for every dataset.

Technical descriptions must preserve these distinctions while visible labels
use the operational vocabulary above:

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

### Field-team progress

| metric | expression | constraint |
| --- | --- | --- |
| `campaign_locations_reached_ratio` | `SUM(cumulative_snapshot_target_count)::numeric / NULLIF(SUM(go_live_target_count), 0)` | chart must group by or filter to one workday |
| `campaign_start_locations` | `SUM(go_live_target_count)` | stable campaign-start list at one workday; do not sum across workdays |
| `campaign_locations_reached` | `SUM(cumulative_snapshot_target_count)` | cumulative distinct campaign-start locations at one workday |
| `campaign_locations_remaining` | `GREATEST(SUM(go_live_target_count) - SUM(cumulative_snapshot_target_count), 0)` | one workday only; not a daily quota or behind-target grade |
| `live_progress_ratio` | `SUM(cumulative_live_target_count)::numeric / NULLIF(SUM(live_target_count), 0)` | chart must group by or filter to one workday |
| `daily_locations_reached` | `SUM(daily_distinct_target_count)` | safe by workday; team/target allocation prevents cross-row duplication |
| `field_production_submissions` | `SUM(production_submission_count)` | direct field submissions only |
| `breeding_source_inspections` | `SUM(breeding_source_detail_count)` | inspection records, not the habitat total entered by the team |
| `reported_breeding_habitats` | `SUM(reported_breeding_habitat_count)` | source-reported count, kept separate from inspection records |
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
| `field_team_campaign_locations_reached_ratio` | `SUM(direct_cumulative_snapshot_target_count)::numeric / NULLIF(SUM(direct_go_live_target_count), 0)` | group/filter to one workday; never average team percentages |
| `field_team_campaign_start_locations` | `SUM(direct_go_live_target_count)` | one team/workday or supervisor/workday grouping |
| `field_team_campaign_locations_reached` | `SUM(direct_cumulative_snapshot_target_count)` | one team/workday or supervisor/workday grouping |
| `field_team_campaign_locations_remaining` | `GREATEST(SUM(direct_go_live_target_count) - SUM(direct_cumulative_snapshot_target_count), 0)` | no pace status without an accepted quota rule |

Supervisor-reported per-workday management metrics use sums of their owning
row fields for temporary management, permanent management, heavy-equipment
need, initiative action, local-authority action, tires collected, supporting
community teams, and community participants. A distinct-team metric may count
field teams with a positive community-team or participant value. These metrics
must be labelled supervisor-reported and must not be blended with field
inspection intervention types.

### Breeding-source inspections and interventions

| metric | expression | constraint |
| --- | --- | --- |
| `breeding_source_inspections` | `SUM(inspected_detail_count)` | one record per inspected breeding-source repeat event |
| `larval_result_inspections` | `SUM(larval_presence_answered_detail_count)` | positivity denominator |
| `larval_positive_inspections` | `SUM(larval_positive_detail_count)` | positivity numerator |
| `larval_positivity_ratio` | positive / answered | ratio of sums |
| `intervention_recorded_inspections` | `SUM(intervention_recorded_detail_count)` | selected intervention type or positive product quantity |
| `inspection_intervention_coverage_ratio` | intervention recorded / inspected | ratio of sums; operational coverage only |
| `positive_inspections_with_intervention` | `SUM(positive_with_intervention_detail_count)` | positive-source intervention numerator |
| `positive_source_intervention_coverage_ratio` | positive with intervention / larval positive | ratio of sums |
| `temphos_applied_inspections` | `SUM(temphos_applied_detail_count)` | comparable inspection count, not quantity |
| `growth_regulator_applied_inspections` | `SUM(growth_regulator_applied_detail_count)` | comparable inspection count, not quantity |

The source-reported ratio and derived ratio must be displayed side by side at
selected-team/workday grain. Do not aggregate their stored percentages across
teams. For a supervisor summary, sum covered and remaining first and derive
`covered / (covered + remaining)`.

### Larvicide reporting

| metric | expression | constraint |
| --- | --- | --- |
| `movement_records` | `SUM(movement_detail_count)` | group by product + native unit + base unit + movement |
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
| Workday | common derived `workday_date` on submission, field, supervision, larvicide, field-risk, intervention, breeding-source size, campaign-pulse, and quality; entomology remains outside campaign-workday scope |
| Governorate | readable `governorate_name` on field, field-risk, intervention, breeding-source size, campaign-pulse, and entomology; District cascades from it; quality `target_org_unit_uid` is not substituted for geography |
| District | readable `district_name` on field, field-risk, intervention, breeding-source size, campaign-pulse, and entomology |
| Operational supervisor | common `operational_supervisor_person_filter_label` on every dashboard composition, derived from the stable supervisor team UID |
| Team | one visible control with field-team semantics: field-work rows on submission status and the explicit field team on field/supervision/larvicide/field-risk/intervention/breeding-source-size/campaign-pulse; entomology, quality, and non-field reporting/submitting teams are excluded; it cascades from Operational Supervisor |

Template, phase, target/station, product/unit/movement, and quality dimensions
remain visible in their owning charts and datasets but are not separate native
filter-panel controls.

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

Q02 keeps its exact raw issue and stable-lineage columns. Its native raw-table
query context is persisted through the bounded app-context path because MCP
cannot reconstruct that context from `all_columns`; no aggregated substitute
or dashboard instruction panel is permitted.

## Accepted Management Story

The landing view is campaign-to-date. With no Workday selected, headline cards
and trajectories show observed campaign progress through the latest completed
serving refresh. Selecting Workday narrows compatible daily, reporting,
supervision, field-intervention, and supply visuals to that operational day.
Entomology retains its phase/source-date semantics and does not receive a false
campaign-workday filter.

The dashboard uses seven deferred tabs in this order:

1. `Campaign Overview`;
2. `Supervisor Progress`;
3. `Team Progress`;
4. `Breeding Sources And Field Interventions`;
5. `Entomology Signals`;
6. `Larvicide Supply And Movements`; and
7. `Data Quality And Lineage`.

Only the active tab loads its charts. The tab order puts operational progress,
reporting, freshness, and field intervention before inventory-style reporting and
diagnostics.

### Campaign Overview

The first tab answers, without opening a table:

- campaign-start location total, locations reached, locations remaining, and
  percentage reached;
- daily distinct targets worked;
- field teams reporting versus expected;
- managed field teams covered by supervisor reports versus expected;
- exact latest operational report time and elapsed hours; and
- daily output bars with a cumulative snapshot-progress line.

Reporting coverage by form and workday uses one compact chart. It must not
introduce a stale/fresh label or performance threshold.

Headline progress and coverage trendlines use
`lsm_campaign_pulse_workday`. Its campaign-observed-workday flag removes
configured future workdays only after retaining all current denominator rows.
Do not filter the base field-progress surface to reporting rows to make a KPI;
that would shrink the denominator and overstate progress.

### Supervisor Progress

Lead with supervisor-level expected, reporting, and missing managed teams,
followed by supervisor-report-versus-field-team progress evidence. Add compact
supervisor-reported source-management, community-support, and tires-collected
charts using the existing selected-team/workday grain. One principal
full-width table may drill the same measures by supervisor and workday. Its
supervisor label uses the conformed operational-supervisor selector, and a row
selection may cross-filter compatible charts by that selector.

### Team Progress

Lead with team-by-workday reporting coverage and target progress, followed by
field workload and reporting freshness. The principal table plainly displays
campaign-start locations, locations reached, locations remaining, and
percentage reached without requiring mental division. One full-width table may
drill by field team and workday and contains only actionable measures: current
supervisor, field team, snapshot target progress, daily output, reporting
status, latest direct report, latest supervision report, and reconciliation or
quality status. A row selection may cross-filter compatible charts by the
conformed field-team selector.

### Breeding Sources And Field Interventions

Present breeding-source inspection counts, positivity by breeding-source type,
risk/intervention distribution by operational dimensions, and intervention
type counts. Positivity and intervention coverage show the applicable numerator
and denominator beside each ratio. Multi-select intervention types use count/coverage bars
or a heatmap, not a part-to-whole chart whose shares imply exclusivity.

Present the applicable inspections by their submitted categorical length and
width bands in one native heatmap. These are ordered bands, not exact
measurements. Do not derive area, volume, estimated size, or a large-source
classification. Household water-storage containers and tires remain in the
other breeding-source visuals but are absent from this heatmap because their
form branch does not ask the size questions.

Field-applied Temphos is shown in millilitres and growth regulator in grams in
separate charts. Cross-product comparison uses treated-inspection counts or
coverage, never a ratio, sum, or shared quantity axis across mass and volume.
Reported field application is not substituted with warehouse movement.

### Entomology Signals

Present baseline/current surveillance activity, compatible positivity
measures, and adult/habitat observations with phase and collection context
visible. Retain at most one compact full-width drill table.

### Larvicide Supply And Movements

Present reported opening and closing positions and delivered, consumed,
remaining, and returned flows by product, unit, workday, supervisor, and field
team where that team attribution exists. The tab title and chart titles must
not claim a reconciled inventory balance.

### Data Quality And Lineage

Present issue family/code counts and the source-lineage drill last. Diagnostics
from other domains move here unless they are required to interpret a visible
management measure.

## Target Serving Additions

The existing submission-status, field-progress, supervision-progress,
larvicide-movement, entomology, and quality surfaces remain authoritative for
their declared measures. Supervisor and team drill tables consume those
existing grains; do not copy their columns into duplicate views merely for
layout convenience.

Add one materialized field-risk/intervention surface at:

```text
workday + operational supervisor + field team + target + geography
+ breeding-source type
```

It retains inspected-record count, reported habitat count, larval-answer count,
larval-positive count, intervention-recorded inspection count, positive-and-
intervened inspection count, Temphos-applied inspection count and millilitres,
and growth-regulator-applied inspection count and grams. Ratios remain ratio-
of-sums in Superset. Missing source type remains visible as an explicit
unresolved value; it does not remove otherwise valid inspection evidence.

Add one thin intervention-type companion over the materialized row at the same
operational dimensions plus intervention type. It counts distinct inspection
records. Exploding the multi-select type must not duplicate habitat counts,
positivity inputs, or product quantities.

Both additions carry the conformed Workday, Governorate, District, Operational
Supervisor, and Team columns and the existing current-occupant display context.
Only the wide field-risk/intervention projection is materialized and added to the
repository-owned sequential manual refresh; the intervention companion reads
its stored category counts without recomputing the layered detail path.

Add one narrow materialized size companion at one row per size-applicable
production breeding-source inspection. It carries the same five conformed
dashboard dimensions plus stable option identity and ordered readable labels
for the submitted length, width, and depth bands. Its only management measure
is an additive inspection count. It must not copy submission, positivity,
intervention, or product measures from the field-risk projection.

## Live Chart Inventory

Chart codes are stable specification identifiers, not Superset IDs.

| code | chart title | type | dataset | required measures and dimensions |
| --- | --- | --- | --- | --- |
| O01 | `Campaign Locations Reached (%)` | Big Number with trend | direct target/workday status | latest observed/selected workday ratio-of-sums campaign-start progress; `LAST_VALUE` over daily points |
| O02 | `Campaign Locations Reached` | Big Number with trend | direct target/workday status | latest observed/selected workday cumulative distinct campaign-start locations |
| O03 | `Latest Workday Locations Reached` | Big Number with trend | direct target/workday status | distinct locations worked in latest observed/selected workday |
| O04 | `Field Team Reporting Coverage` | Big Number with trend | direct target/workday status | reporting field teams / configured field teams by workday |
| O05 | `Teams Covered By Supervisor Reports` | Big Number with trend | campaign pulse | managed teams covered by supervision reports / configured teams by workday |
| O06 | `Hours Since Latest Progress Report` | Big Number with trend | campaign pulse | elapsed hours from latest direct-field or supervisor submission creation time |
| O07 | `Daily Locations Reached And Campaign Progress` | mixed time series | direct target/workday status | daily location bars + cumulative campaign-progress line on separate axes |
| O08 | `Campaign Start Locations` | Big Number with trend | direct target/workday status | stable campaign-start location count at latest observed/selected workday |
| O09 | `Campaign Locations Remaining` | Big Number with trend | direct target/workday status | campaign-start locations minus cumulative locations reached; no pace grade |
| O10 | `Latest Operational Report Time` | exact single-value time | campaign pulse | maximum field-team/supervisor submission creation time in scope |
| R02 | `Reporting Teams By Form And Workday` | grouped bar | submission status | workday + form; configured and observed reporting teams |
| F04 | `Field Workload And Reported Outputs` | mixed time series | direct field event fact | workday; inspection count, reported sources, larval positive/answered, indoor/sample counts |
| S01 | `Supervisor Reporting Coverage` | grouped bar | supervision | supervisor + workday; expected, reported, missing managed teams |
| S02 | `Supervisor Report And Field Team Progress` | full-width aggregate table | supervision | supervisor + workday; expected/reported/missing teams, source-reported covered ratio, field-team campaign progress and submissions, latest report times |
| S04 | `Team Progress For Management Feedback` | table | supervision | supervisor, team, workday, reporting/reconciliation status, campaign-start/reached/remaining/percentage, latest supervisor/field-team reports, quality |
| S06 | `Supervisor-Reported Breeding-Source Management` | grouped bar | supervision | supervisor; temporary, permanent, initiative, and local-authority per-workday outputs |
| S07 | `Community Support Reported By Supervisor` | grouped bar | supervision | supervisor; field teams reporting support, supporting community teams, and participants |
| S08 | `Tires Collected By Supervisor` | horizontal bar | supervision | supervisor; source-reported tires collected |
| T01 | `Locations Reached By Team And Workday` | native heatmap | direct target/workday status | field team + workday; distinct daily locations |
| TP02 | `Target Reporting Status By Workday` | stacked bar | direct target/workday status | workday + reporting status; complete campaign-start target count including zero-report rows |
| TP03 | `Planned And Actual Workdays` | native heatmap | direct target/workday status | assignment-planned workday + team-selected actual workday; reported locations; no pace grade |
| TP04 | `Target Reporting And Field Results` | full-width aggregate table | direct target/workday status | supervisor, team, target, planned/actual workday, reporting status, and minimal field results; target cross-filter and export |
| FR01 | `Breeding Sources Inspected` | horizontal bar | direct field event fact | breeding-source type; inspection records |
| FR02 | `Positivity By Breeding Source` | horizontal bar | direct field event fact | breeding-source type; ratio-of-sums larval positivity |
| FR03 | `Positive Sources With Intervention (%)` | horizontal bar | direct field event fact | breeding-source type; positive inspections with intervention / positive inspections |
| FR04 | `Positive Sources By Supervisor And Type` | native heatmap | direct field event fact | supervisor + breeding-source type; larval-positive inspections |
| FR05 | `Intervention Types By Workday` | non-stacked grouped bar | direct intervention selection | workday + resolved type; distinct inspection count; types are multi-select |
| FR06 | `Field-Applied Temphos (mL)` | bar | direct field event fact | workday; field-applied Temphos millilitres |
| FR07 | `Field-Applied Growth Regulator (g)` | bar | direct field event fact | workday; field-applied growth-regulator grams |
| FR08 | `Larval Positivity Counts By Breeding Source` | grouped bar | direct field event fact | breeding-source type; answered and larval-positive inspection counts |
| FR09 | `Intervention Counts By Breeding Source` | grouped bar | direct field event fact | breeding-source type; inspected, intervention-recorded, positive, and positive-with-intervention counts |
| FR10 | `Product-Applied Inspections By Workday` | grouped bar | direct field event fact | workday; Temphos-applied and growth-regulator-applied inspection counts |
| FR11 | `Breeding Sources By Length And Width` | native heatmap | direct field event fact | ordered width band + ordered length band; size-applicable production inspection count |
| L04 | `Reported Supply Movements - Grams` | grouped bar | larvicide | workday + product + movement; normalized quantity fixed to grams |
| L05 | `Reported Supply Movements - mL` | grouped bar | larvicide | workday + product + movement; normalized quantity fixed to millilitres; truthful empty state is valid |
| L02 | `Larvicide Movement Reporting Context` | table | larvicide | supervisor, applicable selected team or explicit not-applicable status, workday, product/unit/movement, raw components, normalized values, quality |
| E01 | `Entomology Visits And Observations` | grouped bar | entomology | phase + form + surveillance context; visits, habitat observations, adult observations |
| E02 | `Entomology Positivity Measures` | line/bar | entomology | phase + compatible surveillance/method context; ratio-of-sums habitat, larval, adult positivity |
| E03 | `Entomology Observation Summary` | table | entomology | phase, form, type/mode/method/station/target/team, counts, samples, densities, species, quality |
| E04 | `Collected Adults And Habitat Observations` | grouped bar | entomology | phase + compatible context; collected/fed/gravid adults, explored/positive/reported habitats |
| Q01 | `Open Data Quality Issues` | grouped bar | quality | issue family + code + severity; issue rows |
| Q02 | `Data Quality Drill-Through` | table | quality | issue description, role, form, workday/source date, supervisor/team/target, submission/source-record lineage, values |

## Dashboard Layout

Use the seven-tab order in `Accepted Management Story`. Existing charts may be
reused or reconfigured only when their saved metric semantics remain valid.
Repetitive raw tables are not carried into the target layout merely because
they already exist.

Each principal Supervisor Progress or Team Progress table occupies its own full
dashboard row. A table does not share a grid row with a chart unless it is a
small, deliberately compact drill whose columns remain readable at the saved
width. Visual charts lead each tab; tables follow the charts they drill.

The grid contains the tabs and charts only. Do not add markdown manuals,
instructions, or notes. If automation cannot persist a specified presentation,
retain its stable code/title as a named chart handoff and give the user the
exact UI action; do not substitute a weaker visualization. No such placeholder
is installed in the current accepted composition. Zero-state, snapshot/live,
larvicide, and performance semantics remain enforced through dataset/chart
definitions, titles, descriptions, and visible measures.

Use cross-filtering only where the same role and identifier are mapped. A click
on a submitting supervisor must not silently filter a selected field-team axis
as though they were the same role.

In the installed Superset editor, Big Number and native heatmap charts receive
compatible native filters but are normalized as receive-only dashboard
components. Supported bar, mixed, and table charts retain explicit global
cross-filter emission. This does not change the heatmap presentation or its
prepared dimensions and measures.

Table charts expose the same readable dimensional columns and emit cross-filter
selections where the native table visualization supports them. Cross-filter
scope may later be narrowed or disabled in Superset without changing database
grains. Geography-first is the initial filter-panel order; a later
responsibility-first preference is only a filter-list reorder and requires no
database change.

## Preview, Save, And Validation Sequence

When remote access returns:

1. Run the tracked remote database preflight and all build/check scripts before
   creating any dataset.
2. Check MCP health, list databases, and confirm the active `datarun_meta`
   database ID rather than relying on a historical ID.
3. Search datasets, charts, and dashboards for exact LSM names; reuse only an
   asset already registered as the same current-path contract.
4. Create or migrate to the ten target virtual datasets above.
5. Apply scoped Superset app-context metadata, requiring expected dataset ID +
   name, complete column descriptions, datetime flags, readable labels, and the
   metric expressions in this specification, using
   [`apply_lsm_superset_dataset_metadata.py`](apply_lsm_superset_dataset_metadata.py) with the complete confirmed
   database/dataset ID environment map.
6. For the accepted management completion, run the bounded chain in this exact
   order: [`apply_lsm_management_story_dataset_metadata.py`](apply_lsm_management_story_dataset_metadata.py),
   [`migrate_lsm_management_completion_once.py`](migrate_lsm_management_completion_once.py),
   [`patch_lsm_management_chart_labels_once.py`](patch_lsm_management_chart_labels_once.py), then
   [`repair_lsm_heatmap_metric_labels_once.py`](repair_lsm_heatmap_metric_labels_once.py). Each one-time mutation checks
   its exact predecessor and refuses replay after success.
7. Validate each dataset through `get_dataset_info` and a limited SQL aggregate
   reconciled to the repository SQL checks.
8. Obtain the chart-type schema, generate a preview, inspect its data, and only
   then save each chart.
9. Validate zero-state charts before production data arrives. Tables and axes
   must remain visible; intervention mix may be truthfully empty.
10. Save the dashboard, arrange the native deferred tabs, configure chart and
   tab scopes for every native filter, and verify cross-filter role mapping.
11. Reconcile saved chart data to checked SQL at the same filters and grains.
12. Run [`validate_lsm_superset_dashboard.py`](validate_lsm_superset_dashboard.py), then validate the 30 changed/new
   saved queries sequentially with
   [`validate_lsm_management_story_chart_data.py`](validate_lsm_management_story_chart_data.py).
13. Add every saved asset ID/UUID to the registry in the same change.

No separate metric-approval gate is required. A source ambiguity discovered in
preview pauses only the affected chart; unaffected assets continue.

## Acceptance

The Superset stage passes when:

- all required datasets have complete descriptions and checked reusable
  metrics;
- zero-state readiness, field, supervision, and larvicide charts render
  without fabricated observations;
- campaign-start and current-list progress are distinct and ratio-of-sums
  reconciles to SQL;
- campaign and team start-list total, reached, remaining, and percentage values
  are plainly visible without mental division;
- field-team, source-reported supervision, and derived supervision are not
  blended;
- field intervention types, intervention-recorded inspections, and supervisor-
  reported management outputs remain separate and source-labelled;
- the breeding-source size heatmap conserves applicable inspection rows and
  presents categorical bands without deriving area, volume, or a large-source
  label;
- positivity and intervention coverage show their numerator and denominator
  beside the ratio;
- community-support and source-management visuals reconcile to the existing
  supervision grain without a duplicate serving view;
- native and normalized larvicide quantities are unit-safe and no inventory
  claim appears;
- entomology phase and compatible collection context remain visible;
- team/supervisor review tables expose useful progress and issue evidence
  without threshold grades;
- data-quality issues drill to stable lineage keys;
- saved dashboard/chart totals match checked SQL at identical filters; and
- every saved asset is recorded in the registry.

The tracked validator requires the exact seven-tab order, every retained chart
exactly once under its owning tab, compatible native-filter chart/tab scope,
full-row principal tables, Q02's raw-column/query-context contract, and no
dashboard markdown.

[`validate_lsm_superset_dashboard.py`](validate_lsm_superset_dashboard.py) defaults to metadata, ownership, chart,
layout, and filter validation. Set `LSM_VALIDATE_LIVE_COUNTS=1` only for an
intentional live-count sweep; representative chart-data checks and the SQL
acceptance suites remain the safer routine freshness path.

Whole-dashboard runtime load originally failed. On 2026-07-15, concurrent
chart requests exhausted memory on the remote PostgreSQL host twice while the
Superset web pod remained ready. Native tabs stopped eager 24-chart fan-out,
but the first browser review showed individual layered serving views and
native-filter option queries still taking roughly 40–70 seconds. The six
original serving datasets, field-risk surface, and narrow size surface now
read exact materialized projections of their unchanged calculation views; the
thin intervention-category and campaign-pulse compositions reuse those
paid-once rows. The tracked refresh computes materializations sequentially and
retains the prior successful rows until each replacement completes. The bounded
sequential validator returns the 30 changed or newly created management-story
charts individually, ordinarily in well under one second per query at the
accepted campaign size. No dataset grain, metric meaning, unit, role or time
semantics, chart intent, or Superset/PostgreSQL resource, timeout, cache, or
async setting was weakened or changed for this result. Browser acceptance
still covers visual rendering, native-filter interactions, and Q02's raw-table
load; its exact saved 21-column raw query context remains metadata-checked.
