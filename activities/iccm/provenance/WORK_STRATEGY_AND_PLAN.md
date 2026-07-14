# ICCM / CHV Work Strategy And Plan

Date: 2026-06-29

This is the durable work strategy for the ICCM/CHV reporting and analytics
surface. Future sessions should use this plan to continue the work in order and
avoid drifting into a different model.

## Strategy Stamp

Do not build one large mixed CHV analytics table.

The grains are different:

- CHV-submitted work is event/source-row grain.
- Reporting completeness is expected-period roster grain.
- Stock is mostly monthly inventory/commodity reporting, but not enforced.
- Supervision is a visit where the CHV is the target, not the actor.
- District monthly TFC reporting is support/reconciliation work.
- HF intersection is a later support slice through shared catchment geography
  unless a stronger relationship is validated.

The reporting surface should therefore have a small canonical core and a small
set of derived/reporting surfaces. Missing CHV submissions are completeness
facts, not zero case/activity/stock facts.

## Target Schema

Final database outputs should be written to:

```sql
iccm_work
```

Use the unquoted schema name:

```sql
CREATE SCHEMA IF NOT EXISTS iccm_work;
SELECT * FROM iccm_work.chv_submitted_work_fact;
```

The earlier quoted `"iccm-work"` option is rejected. Do not use a hyphenated
schema name unless the owner explicitly reverses this decision.

## Design Reasoning

The user-facing reporting questions fall into four groups:

1. What work did CHVs actually submit?
2. Who was expected to report, and who did or did not report?
3. How do cases, treatment, referrals, awareness, stock, and stockouts trend by
   CHV, catchment, district, and parent org-unit levels?
4. How do support workflows such as supervision, district reports, and later
   HF/catchment intersections relate to the CHV work without corrupting the
   CHV work grain?

This leads to this architecture:

```mermaid
flowchart TB
  SRC_PUBLIC[public system tables] --> DIM_ROSTER[chv_assignment_roster]
  SRC_PIVOT[pivot CHV work facts] --> ATOMIC[chv_submitted_work_fact]
  DIM_ROSTER --> ATOMIC
  ATOMIC --> PERIOD[chv_period_fact]
  DIM_ROSTER --> COMPLETE[chv_completeness_fact]
  ATOMIC --> COMPLETE

  SRC_SUP[pivot supervision facts] --> SUP[chv_supervision_visit_fact]
  SRC_TFC[pivot monthly TFC fact] --> TFC[chv_monthly_tfc_support_fact]

  DIM_ROSTER -. later .-> HFSLICE[chv_hf_catchment_support_slice]
  ATOMIC -. later .-> HFSLICE
```

The core dependency order is:

1. source profile and contracts
2. roster/assignment surface
3. submitted-work fact
4. period reporting mart
5. completeness fact
6. support lanes
7. optional HF/catchment slice

## Expected Reporting Behavior

Current-system CHV expectations:

- Case register: daily/per-patient or on the date the patient work happens.
- Awareness activities: daily/on the date the activity happens.
- Stock: mostly monthly inventory/remaining-stock reporting, but the system does
  not enforce this.

Modeling implication:

- Submitted work remains source-event/source-row grain.
- Business dates should prefer the form-entered date field for each template
  when the field is present and parseable.
- `start_time`, `created_at`, and `submission_creation_time` are operational
  timestamps for lineage, latency, and QA, not the primary business date.
- Completeness has different expected-period logic by work type:
  - case register: daily expectation, with missing daily submission as a
    reporting-completeness gap.
  - awareness: daily/activity-date expectation, with missing daily submission as
    a reporting-completeness gap.
  - stock: monthly expectation, with non-monthly or repeated reports retained and
    flagged rather than silently forced into one row.
- Missing reporting does not imply zero cases, zero awareness work, or zero
  stock movement unless an explicit zero-reporting mechanism is validated later.

## Form Metadata Rule

Form fields, questions, labels, and metadata may be read from:

```sql
public.canonical_element
public.canonical_element_config
```

or from the template version JSONB field:

```text
formData
```

Use this metadata narrowly:

- Read it only for the selected ICCM templates and selected fields needed for
  metric definitions, option labels, or quality checks.
- Do not explode all form structures into general-purpose intermediate tables.
- Do not create persistent metadata side tables unless the final surface cannot
  be built or explained without them.
- Prefer pivot fact columns for first-pass metric mapping because the source
  pivot already exposes the business columns.

## Final Surface Set

The expected final outputs are below. Build only the required ones first, in the
listed order.

| object | grain | role |
| --- | --- | --- |
| `iccm_work.chv_assignment_roster` | active/current CHV team + assignment + catchment/org-unit | Minimum current-system roster and hierarchy surface for dimensions and completeness. |
| `iccm_work.chv_submitted_work_fact` | one CHV-submitted source row/event | Canonical atomic source of actual CHV work. |
| `iccm_work.chv_period_fact` | CHV + catchment/org-unit + period + period_type | Reporting mart for cases, awareness, stock, and trends. |
| `iccm_work.chv_completeness_fact` | expected CHV + catchment/org-unit + work_type + expected period | Reporting completeness and non-submission surface. |
| `iccm_work.chv_supervision_visit_fact` | supervision submission + target CHV org unit | Support lane for supervision/admin questions. |
| `iccm_work.chv_monthly_tfc_support_fact` | district monthly TFC submission + target CHV org unit | Support/reconciliation lane. |
| `iccm_work.chv_hf_catchment_support_slice` | CHV roster assignment/catchment + resolved HF facility | Support slice for catchment-HF relationship questions through shared catchment geography. |

If implementation pressure requires fewer objects, the first three are the
minimum analytical core:

1. `chv_assignment_roster`
2. `chv_submitted_work_fact`
3. `chv_period_fact`

Completeness is the next required reporting surface because non-submitting CHVs
are already known to be a real reporting issue.

## Task Sequence

### Task 0. Confirm Source Readiness [done 2026-06-29]

Purpose: make sure the current pivot facts are suitable for a build.

Inputs:

- [01_profile_iccm_context.sql](/home/hamza/datarun_analytics/activities/iccm/scripts/01_profile_iccm_context.sql)
- `public.events`
- selected `pivot` facts

Work:

- Run the profiling script.
- Compare `public.events` to pivot facts by `event_id`.
- Decide whether to wait for pivot refresh, build from current pivot, or build
  a temporary public-events freshness exception report.

Done when:

- Freshness gaps are documented for the run date.
- The build input decision is explicit.
- No final surface is built from stale pivot rows without a written decision.

### Task 1. Lock Surface Contracts [done 2026-06-29]

Purpose: define names, grains, keys, and metric families before SQL build.

Work:

- Write a compact contract file for each planned final surface.
- Define primary grain columns, date columns, role columns, and source lineage
  columns.
- Define period support:
  - monthly required first.
  - daily required for completeness and submitted-work analysis.
  - weekly optional for surveillance-style trend reporting after monthly works.
- Define source lineage fields that must survive every surface.

Done when:

- Every planned final object has a grain and a role.
- There is no ambiguous join path between submitted work, completeness,
  supervision, and support lanes.

### Task 2. Narrow Metric And Form Mapping [done 2026-06-29]

Purpose: map the business columns needed for reporting without exploding the
full form structure.

Inputs:

- `pivot.fact_iccm_awarness_sessions`
- `pivot.fact_iccm_cases_register`
- `pivot.fact_iccm_stock_consumption`
- selected template metadata from `public.canonical_element`,
  `public.canonical_element_config`, or `formData` only where needed

Work:

- Group metrics into:
  - case/surveillance
  - awareness/activity
  - stock/supply
  - reporting/submission metadata
  - quality flags
- Identify numeric additive metrics versus categorical attributes.
- Identify option-coded fields needing label mapping.
- Avoid building a general form metadata mart.

Done when:

- Each output metric has a source column and aggregation rule.
- Categorical fields that need labels have a narrow mapping approach.
- Unknown or low-confidence fields are excluded or flagged for owner review.

### Task 3. Build CHV Assignment Roster [done 2026-06-29]

Purpose: create the minimum roster/hierarchy surface needed by facts and
completeness.

Target:

- `iccm_work.chv_assignment_roster`

Grain:

- current-system CHV assignment scope:
  - assignment rows: CHV team + assignment + catchment org-unit.
  - `team_without_assignment` rows: configured CHV team without an assignment.

Core fields:

- `activity_uid`
- `team_uid`
- `team_code`
- `chv_code_current`
- `team_name`
- user enrichment from `team_user` / `app_user`
- `assignment_scope_key`
- `assignment_scope_type`
- `assignment_uid`
- `assignment_status`
- `assignment_deleted`
- `catchment_org_unit_uid`
- `catchment_org_unit_code`
- `catchment_org_unit_name`
- parent org-unit fields needed for district and higher-level rollups

Work:

- Use activity `ukOZze4TzAU`.
- Keep active and inactive/deleted assignment indicators visible.
- Preserve one-to-many CHV-to-catchment assignments.
- Do not collapse multiple catchments into one CHV row.
- Keep configured CHV teams without assignments visible for completeness.
- Do not join submitted work to `team_without_assignment` rows.

Done when:

- Roster row count reconciles to active assignment counts.
- Duplicate current CHV team code checks are clean or documented.
- Parent org-unit rollups needed for district reporting are available.

### Task 4. Build Canonical Submitted-Work Fact [done 2026-06-29]

Purpose: create the atomic source of actual CHV-submitted work.

Target:

- `iccm_work.chv_submitted_work_fact`

Grain:

- one source row/event from CHV-submitted work

Source templates:

- awareness sessions
- case register
- stock consumption

Build source:

- Use `public.events` as the authoritative event grain.
- Extract only the selected fields from `public.data_submission.form_data`.
- Use pivot facts only as reconciliation/reference while the pivot sync lags
  `public.events`.

Core fields:

- `source_table`
- `work_type`
- `event_id`
- `submission_uid`
- `business_date`
- `business_date_source`
- `source_event_time`
- `event_date`
- `event_month`
- optional `event_week` only if reliable and needed
- `activity_uid`
- `template_uid`
- `assigned_team_uid`
- `assigned_team_code`
- `chv_code_current`
- `assigned_assignment_uid`
- `assigned_org_unit_uid`
- catchment fields
- source metrics and attributes
- quality flags

Work:

- Keep stock detail rows at their source grain.
- Do not join stock rows to case rows at row level.
- Prefer form-entered business dates when parseable; keep operational timestamps
  for lineage and QA.
- Attach roster/catchment context by assignment/team/org-unit keys.
- Keep enough lineage to trace back to pivot/public rows.

Done when:

- Row counts reconcile by source table.
- Every row resolves to current team, assignment, org unit, activity, and
  template or has a documented exception.
- Stock line/detail multiplicity is preserved.

### Task 5. Build CHV Period Reporting Mart [done 2026-06-29]

Purpose: support routine analytics and dashboards without forcing users to
aggregate source rows every time.

Target:

- `iccm_work.chv_period_fact`

Grain:

- CHV + catchment/org-unit + period + period_type

Recommended first periods:

- `period_type = 'day'` for daily activity/trend checks.
- `period_type = 'month'` for administration and stock continuity.

Metric families:

- reporting activity:
  - submitted rows/events
  - submission counts
  - active days/months
- case/surveillance:
  - tested cases
  - positive cases where supported
  - treated cases
  - referrals
  - severity/detection/treatment breakdowns where mapped
- awareness:
  - session counts
  - attendee/beneficiary counts where available
- stock/supply:
  - stock received
  - stock consumed
  - ending balance
  - stockout indicators/days where available
  - discarded/lost/corrupt quantities

Work:

- Aggregate only from `chv_submitted_work_fact`.
- Keep additive metrics as sums.
- Use ratio-of-sums for rates in BI or thin views.
- For stock, expose both reported values and derived period indicators; do not
  hide multiple stock reports in a period.

Done when:

- Period mart reconciles to the atomic fact for additive metrics.
- Monthly metrics answer routine district/admin questions.
- Daily metrics support activity and trend questions without changing the
  atomic fact.

### Task 6. Build Completeness Fact [done 2026-06-29]

Purpose: answer who should have reported and who did report.

Target:

- `iccm_work.chv_completeness_fact`

Grain:

- expected CHV + assignment/catchment + work_type + expected period

Expected period rules:

- case register: daily.
- awareness: daily or activity-date expectation, pending final program rule.
- stock: monthly.

Core fields:

- roster fields from `chv_assignment_roster`
- `work_type`
- `expected_period_type`
- `expected_period_start`
- `expected_period_end`
- `expected_submission_count`
- `actual_submission_count`
- `actual_event_count`
- `reported_flag`
- `complete_flag`
- `late_or_out_of_period_flag` if a submission date and expected period differ
- reason/quality flags for no assignment, inactive assignment, or source gap

Work:

- Build from roster/calendar expectations plus actual submitted work.
- Do not write missing rows into `chv_submitted_work_fact`.
- Keep daily and monthly expectations separate by `work_type`.
- Use the current-system period covered by reliable public/pivot data.

Done when:

- Known non-submitting assigned CHVs appear as completeness gaps.
- Completeness can roll up by CHV, catchment, district, and higher org-unit.
- Completeness calculations do not change submitted-work metrics.

### Task 7. Build Supervision Visit Support Fact [done 2026-06-29]

Purpose: support questions about supervision and frequent visits without mixing
supervision into CHV-submitted work.

Target:

- `iccm_work.chv_supervision_visit_fact`

Grain:

- supervision submission + target CHV org unit

Work:

- Use `submission_uid` as visit identity.
- Resolve target CHV from `assigned_org_unit_code` like `chv_######`.
- Keep supervisor team separate from target CHV.
- Aggregate detailed supervision rows only after preserving traceability.

Done when:

- Visit counts reconcile to source submissions.
- Frequent-visit questions can be answered by target CHV and period.
- Supervision metrics do not appear as submitted CHV work.

### Task 8. Build District Monthly TFC Support Fact [done 2026-06-29]

Purpose: support reconciliation and district/coordinator reporting questions.

Target:

- `iccm_work.chv_monthly_tfc_support_fact`

Grain:

- monthly TFC submission + target CHV org unit

Work:

- Keep coordinator team as actor.
- Keep target CHV org unit as subject.
- Normalize target CHV code by stripping one leading `9` only for this lane.
- Do not use this table as the source of current CHV work activity.

Done when:

- Rows reconcile to project-scoped monthly TFC pivot rows.
- District/coordinator support metrics are queryable separately.

### Task 9. Build HF/Catchment Intersection Slice [done 2026-06-29]

Purpose: support HF/catchment questions without mixing HF relationships into
the CHV activity facts.

Target:

- `iccm_work.chv_hf_catchment_support_slice`

Rule:

- Do not attach CHV work directly to administering HF unless the relationship is
  validated.
- The bridge is shared catchment geography, not direct CHV-to-HF.

Work:

- Use `surveillance_audit.hf_catchment_bridge` as the current bridge source.
- Join CHV catchments through `catchment_org_unit_code = ppc_code`.
- Deduplicate raw bridge rows to `ppc_code + facility_code_resolved` before
  joining.
- Retain unmatched CHV catchments as flagged rows.

Done when:

- HF-related metrics are clearly marked as support/intersection analytics.
- No CHV activity metric is duplicated by many-to-many HF joins.

### Task 10. Build QA And Handoff [done 2026-06-29]

Purpose: make the surface maintainable across refreshes and usable by BI.

Work:

- Create validation SQL for each final object.
- Check row counts, duplicate grains, null critical keys, and additive metric
  reconciliation.
- Document refresh order.
- Document BI-safe metrics and denominator rules.
- Record known limitations and pending owner decisions.

Done when:

- All final outputs have validation queries.
- Refresh order is documented.
- Dashboard users know which object to use for each question family.

## Build Decisions And Remaining Assumptions

Resolved decisions:

- Final schema: use unquoted `iccm_work`.
- Calendar convention: follow the existing surveillance weekly convention:
  `dims.dim_calendar.iso_year` / `iso_week_no`, with weeks starting on Monday.
  Use Gregorian dates/months for daily and monthly reporting. Do not use
  `dims.dim_calendar.epi_year` / `epi_week_no` for ICCM weekly periods unless a
  later owner decision explicitly changes this.
- Weekly surveillance metrics are not part of the first delivery. Add them after
  daily/monthly submitted-work, period, and completeness surfaces are stable.
- Stock metrics should prioritize RDTs and medicines because they relate
  directly to testing and treatment continuity. Exact stock columns/commodities
  are mapped in Task 2.
- For all CHV-related pivot tables, the business date should come from the
  form-entered date field where available and parseable. `start_time` is when
  the form was opened, `created_at` is the event/pivot timestamp, and
  `submission_creation_time` is server submission creation time.

Working assumptions to validate during Tasks 1 and 2:

- Case register: a missing day is a reporting-completeness gap, not confirmed
  zero case activity. Patterns can be estimated from recurring submissions, but
  certainty requires an explicit zero-reporting mechanism or program rule.
- Awareness: work should be tied to the entered session/activity date when
  sessions happen. Because entered dates can be wrong, preserve operational
  timestamps and add date-quality flags.
- Expected-period window: use active assignment dates bounded by the reliable
  current-system data window unless a program-approved start/end window is
  provided.

## Progress Tracking

Keep progress tracking low-churn:

- Do not maintain a large backlog in this file.
- When a task is completed, append `[done YYYY-MM-DD]` to that task heading.
- Use a short note only when it changes the next task, a modeling decision, or a
  known limitation.

Short notes:

- 2026-06-29: Task 10 closed the ICCM surface with the user-facing analytics
  guide [SURFACE_GUIDE.md](/home/hamza/datarun_analytics/scripts/iccm/SURFACE_GUIDE.md),
  including table selection rules, safe join patterns, Superset dataset
  guidance, refresh order, and caveats.
- 2026-06-29: Task 9 built `iccm_work.chv_hf_catchment_support_slice`
  through the validated `catchment_org_unit_code = ppc_code` path after
  deduplicating raw HF bridge rows. Build notes are in
  [task9_chv_hf_catchment_support_slice_2026-06-29.md](/home/hamza/datarun_analytics/activities/iccm/provenance/task9_chv_hf_catchment_support_slice_2026-06-29.md).
- 2026-06-29: Task 8 built `iccm_work.chv_monthly_tfc_support_fact`
  using [13_build_chv_monthly_tfc_support_fact.sql](/home/hamza/datarun_analytics/scripts/iccm/13_build_chv_monthly_tfc_support_fact.sql)
  and checked it with [14_check_chv_monthly_tfc_support_fact.sql](/home/hamza/datarun_analytics/scripts/iccm/14_check_chv_monthly_tfc_support_fact.sql).
  Build notes are in
  [task8_chv_monthly_tfc_support_fact_2026-06-29.md](/home/hamza/datarun_analytics/activities/iccm/provenance/task8_chv_monthly_tfc_support_fact_2026-06-29.md).
- 2026-06-29: Task 9 HF/catchment path was first assessed with
  [15_assess_chv_hf_catchment_path.sql](/home/hamza/datarun_analytics/scripts/iccm/15_assess_chv_hf_catchment_path.sql).
  One CHV catchment was found unmatched before the build. Assessment notes are in
  [task9_hf_catchment_path_assessment_2026-06-29.md](/home/hamza/datarun_analytics/activities/iccm/provenance/task9_hf_catchment_path_assessment_2026-06-29.md).
- 2026-06-29: Task 7 built `iccm_work.chv_supervision_visit_fact`
  using [11_build_chv_supervision_visit_fact.sql](/home/hamza/datarun_analytics/scripts/iccm/11_build_chv_supervision_visit_fact.sql)
  and checked it with [12_check_chv_supervision_visit_fact.sql](/home/hamza/datarun_analytics/scripts/iccm/12_check_chv_supervision_visit_fact.sql).
  Build notes are in
  [task7_chv_supervision_visit_fact_2026-06-29.md](/home/hamza/datarun_analytics/activities/iccm/provenance/task7_chv_supervision_visit_fact_2026-06-29.md).
- 2026-06-29: Task 6 built `iccm_work.chv_completeness_fact`
  using [09_build_chv_completeness_fact.sql](/home/hamza/datarun_analytics/scripts/iccm/09_build_chv_completeness_fact.sql)
  and checked it with [10_check_chv_completeness_fact.sql](/home/hamza/datarun_analytics/scripts/iccm/10_check_chv_completeness_fact.sql).
  Build notes are in
  [task6_chv_completeness_fact_2026-06-29.md](/home/hamza/datarun_analytics/scripts/iccm/provenance/task6_chv_completeness_fact_2026-06-29.md).
- 2026-06-29: Task 5 built `iccm_work.chv_period_fact`
  using [07_build_chv_period_fact.sql](/home/hamza/datarun_analytics/scripts/iccm/07_build_chv_period_fact.sql)
  and checked it with [08_check_chv_period_fact.sql](/home/hamza/datarun_analytics/scripts/iccm/08_check_chv_period_fact.sql).
  Build notes are in
  [task5_chv_period_fact_2026-06-29.md](/home/hamza/datarun_analytics/scripts/iccm/provenance/task5_chv_period_fact_2026-06-29.md).
- 2026-06-29: Task 4 built `iccm_work.chv_submitted_work_fact`
  using [05_build_chv_submitted_work_fact.sql](/home/hamza/datarun_analytics/scripts/iccm/05_build_chv_submitted_work_fact.sql)
  and checked it with [06_check_chv_submitted_work_fact.sql](/home/hamza/datarun_analytics/scripts/iccm/06_check_chv_submitted_work_fact.sql).
  Build notes are in
  [task4_chv_submitted_work_fact_2026-06-29.md](/home/hamza/datarun_analytics/activities/iccm/provenance/task4_chv_submitted_work_fact_2026-06-29.md).
- 2026-06-29: Task 3 built `iccm_work.chv_assignment_roster`
  using [03_build_chv_assignment_roster.sql](/home/hamza/datarun_analytics/scripts/iccm/03_build_chv_assignment_roster.sql)
  and checked it with [04_check_chv_assignment_roster.sql](/home/hamza/datarun_analytics/scripts/iccm/04_check_chv_assignment_roster.sql).
  Build notes are in
  [task3_chv_assignment_roster_2026-06-29.md](/home/hamza/datarun_analytics/activities/iccm/provenance/task3_chv_assignment_roster_2026-06-29.md).
- 2026-06-29: Task 2 metric/date/option mapping written in
  [task2_metric_form_mapping_2026-06-29.md](/home/hamza/datarun_analytics/activities/iccm/provenance/task2_metric_form_mapping_2026-06-29.md).
- 2026-06-29: Task 1 contracts written in
  [task1_surface_contracts_2026-06-29.md](/home/hamza/datarun_analytics/activities/iccm/provenance/task1_surface_contracts_2026-06-29.md).
- 2026-06-29: Task 0 completed as a readiness assessment. Final submitted-work
  facts should wait for pivot refresh or an explicitly approved exception
  strategy because `public.events` is fresher than CHV-submitted pivot facts.
- 2026-06-29: First build blocker is source freshness, especially pivot stock
  lag versus `public.events`.
- 2026-06-29: Task 1 locked the contract-level date rule. Task 2 must map the
  exact business-date source and parse/quality rule for each template before
  completeness logic is implemented.
- 2026-06-29: Calendar check found `external.malaria_data_post_2023.year/week`
  compatible with the existing surveillance ISO-week treatment. The
  surveillance build uses `to_date(year-week, 'IYYY-IW')` for weekly pre data;
  `dims.dim_calendar.iso_year/iso_week_no` is unique and Monday-start, while
  `epi_year/epi_week_no` has duplicate year/week windows around boundaries.

## Work Completion Definition

The ICCM/CHV analytics surface is complete when:

- The canonical submitted-work fact exists and reconciles to source CHV work.
- The period mart answers routine activity, case, awareness, stock, and trend
  questions by CHV, catchment, district, and parent org-unit levels.
- The completeness fact shows expected versus actual reporting and surfaces
  non-submitting CHVs/catchments.
- Support lanes are separate and do not alter submitted-work metrics.
- Validation SQL and handoff documentation are present in this folder.
