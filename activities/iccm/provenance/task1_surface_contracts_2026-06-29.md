# Task 1 Surface Contracts

Date: 2026-06-29

This locks the first-pass surface contracts for the ICCM/CHV analytics work.
It is a design artifact only; no database objects were created.

## Build Input Status

Task 0 found the current CHV-submitted pivot facts stale relative to
`public.events`, especially `pivot.fact_iccm_stock_consumption`.

Contract work can proceed, but final fact builds should wait for pivot refresh
or an explicitly approved exception strategy.

## Global Conventions

Schema:

- `iccm_work`

Calendar:

- daily and monthly reporting use Gregorian dates/months.
- weekly reporting, when added, uses `dims.dim_calendar.iso_year` and
  `iso_week_no`.
- weeks start Monday.
- do not use `dims.dim_calendar.epi_year` / `epi_week_no` for ICCM weekly
  periods unless explicitly changed later.

Business date:

- `business_date` is the primary analytical date.
- Prefer the form-entered date field for the template when present and
  parseable.
- Keep operational timestamps separately:
  - `start_time`: when the form was opened.
  - `created_at`: event/pivot timestamp.
  - `submission_creation_time`: server submission creation timestamp.
- Every fact surface that uses dates should include:
  - `business_date`
  - `business_date_source`
  - `business_date_quality_flag`
  - operational timestamp fields needed for traceability and latency checks.

Roles:

- `chv_*`: the CHV actor for CHV-submitted work.
- `catchment_*`: the assigned catchment/org unit where CHV work is reported.
- `supervisor_*`: the actor team/user for supervision visits.
- `target_chv_*`: the CHV subject of supervision or district monthly support.
- `coordinator_*`: the district/monthly TFC reporting actor.

Lineage:

- Final facts must preserve enough source identity to reconcile to source rows.
- Required lineage fields where applicable:
  - `source_system`
  - `source_table`
  - `source_row_id`
  - `event_id`
  - `submission_uid`
  - `activity_uid`
  - `template_uid`
  - `assigned_assignment_uid`
  - `assigned_team_uid`
  - `assigned_org_unit_uid`

No row-level cross-topic joins:

- Do not join case rows to stock rows directly.
- Do not join awareness rows to case rows directly.
- Do not mix supervision rows into CHV-submitted work.
- Cross-topic analysis happens through period-level aggregates or explicit
  support slices.

## Surface Contracts

### `iccm_work.chv_assignment_roster`

Role:

- Minimum current-system CHV roster and assignment/catchment hierarchy surface.

Source:

- `public.activity`
- `public.team`
- `junction_relations.junction_team_user`
- `public.app_user`
- `public.assignment`
- `public.org_unit`

Scope:

- activity `ukOZze4TzAU` (`chvsreports`)

Grain:

- one row per CHV assignment scope:
  - one row per CHV activity assignment.
  - one explicit `team_without_assignment` scope row for configured CHV teams
    that have no assignment.
- natural grain candidate: `assignment_scope_key`.
- uniqueness check: `assignment_scope_key` must be unique in the output.
- `assignment_uid` must be unique where it is not null.

Required key fields:

- `activity_uid`
- `assignment_scope_key`
- `assignment_scope_type`
- `assignment_uid`
- `assignment_id`
- `chv_team_uid`
- `chv_team_id`
- `chv_team_code`
- `chv_code_current`
- `catchment_org_unit_uid`
- `catchment_org_unit_id`
- `catchment_org_unit_code`

Required descriptive/rollup fields:

- `chv_team_name`
- `chv_team_disabled`
- `assignment_status`
- `assignment_deleted`
- `assignment_created_date`
- `catchment_org_unit_name`
- `catchment_org_unit_level`
- `catchment_org_unit_path`
- `catchment_parent_org_unit_uid`
- `catchment_parent_org_unit_code`
- `catchment_parent_org_unit_name`
- `catchment_parent_org_unit_level`
- district/higher rollup fields if resolvable from `org_unit.path` or parent
  traversal.

User enrichment:

- include user count and user labels from `team_user` / `app_user`.
- user is not the grain.
- multiple users should be flagged, not deduplicated silently.

Quality fields:

- `assignment_active_flag`
- `team_has_user_flag`
- `team_user_count`
- `team_many_users_flag`
- `team_code_duplicate_flag`
- `catchment_missing_flag`

Allowed downstream use:

- enrich submitted-work facts by assignment/team/org unit.
- define expected reporting rows in completeness.
- provide org-unit rollups.

Not allowed:

- using roster rows as zero CHV work facts.
- joining submitted work to `team_without_assignment` rows.

### `iccm_work.chv_submitted_work_fact`

Role:

- Canonical atomic source of actual CHV-submitted work.

Source:

- authoritative event grain from `public.events`
- selected form values from `public.data_submission.form_data`
- selected metadata from `public.data_template`
- pivot facts remain reconciliation/reference sources until refreshed:
  - `pivot.fact_iccm_awarness_sessions`
  - `pivot.fact_iccm_cases_register`
  - `pivot.fact_iccm_stock_consumption`

Scope:

- activity `ukOZze4TzAU`

Grain:

- one source row/event from `public.events`.
- case register and awareness rows are root events.
- stock rows include both root events and repeat events.
- natural grain: `event_id`.
- source row ID: deterministic text key, `source_table || ':' || event_id`.

Actor and subject:

- actor CHV: `assigned_team_uid` / `assigned_team_code`.
- current CHV code: `assigned_team_code`.
- subject/catchment: `assigned_org_unit_uid`.

Required key and role fields:

- `source_system`
- `source_table`
- `source_row_id`
- `work_type`
- `event_id`
- `submission_uid`
- `activity_uid`
- `template_uid`
- `assigned_assignment_uid`
- `chv_team_uid`
- `chv_team_code`
- `chv_code_current`
- `catchment_org_unit_uid`
- `catchment_org_unit_code`
- `catchment_org_unit_name`

Date fields:

- `business_date`
- `business_date_source`
- `business_date_quality_flag`
- `business_month`
- `iso_year`
- `iso_week_no`
- `iso_week_start_date`
- `start_time`
- `created_at`
- `submission_creation_time`

Metric/attribute groups:

- case/surveillance fields from case register.
- awareness/activity fields from awareness sessions.
- stock/supply fields from stock consumption.
- reporting metadata and quality flags.

Stock behavior:

- keep root report rows and repeat/detail event rows.
- do not force one stock row per month at this layer.
- expose `stock_report_month` and date quality once mapped in Task 2.

Allowed downstream use:

- sole source for `iccm_work.chv_period_fact` activity/case/awareness/stock
  submitted metrics.
- actual submission source for `iccm_work.chv_completeness_fact`.

Not allowed:

- adding rows for missing submissions.
- direct row-level joins between case and stock records.

### `iccm_work.chv_period_fact`

Role:

- Reporting mart for routine analytics, trends, and dashboards.

Source:

- `iccm_work.chv_submitted_work_fact`
- calendar enrichment from `dims.dim_calendar`

Grain:

- CHV + assignment/catchment + period.
- natural grain:
  - `period_type`
  - `period_start_date`
  - `chv_team_uid`
  - `assigned_assignment_uid`
  - `catchment_org_unit_uid`

Period support:

- first delivery:
  - `period_type = 'day'`
  - `period_type = 'month'`
- later optional:
  - `period_type = 'week'` using ISO/Monday convention.

Required role fields:

- `chv_team_uid`
- `chv_team_code`
- `chv_code_current`
- `assigned_assignment_uid`
- `catchment_org_unit_uid`
- catchment rollup fields from roster.

Required date fields:

- `period_type`
- `period_start_date`
- `period_end_date`
- `greg_year`
- `greg_month`
- `iso_year`
- `iso_week_no`
- `iso_week_start_date`

Metric groups:

- reporting activity:
  - submitted row/event count
  - submission count
  - active reporting flag
- cases:
  - tested, positive, treatment, referral, severity/detection breakdowns where
    mapped.
- awareness:
  - session counts and attendee/beneficiary metrics where available.
- stock:
  - received, consumed, ending balance, discarded/lost/corrupt, stockout
    indicators/days where available.
  - `stock_report_count`
  - `stock_multiple_reports_flag`

Rules:

- aggregate only from `chv_submitted_work_fact`.
- missing submitted work does not produce rows here unless the period has other
  submitted work.
- completeness and zero/missing reporting belong to
  `iccm_work.chv_completeness_fact`.

### `iccm_work.chv_completeness_fact`

Role:

- Expected versus actual reporting.

Source:

- `iccm_work.chv_assignment_roster`
- `iccm_work.chv_submitted_work_fact`
- `dims.dim_calendar`

Grain:

- expected CHV/team + assignment/catchment + work type + expected period.

Natural grain:

- `expected_period_type`
- `expected_period_start_date`
- `work_type`
- `chv_team_uid`
- `assignment_scope_key`

`assignment_scope_key`:

- `assignment_uid` for assigned catchment rows.
- deterministic team-level key for CHV teams without active assignment.

Expected-period rules:

- case register: daily expected period.
- awareness: daily/activity-date expectation until program rule clarifies
  whether every no-session day requires explicit reporting.
- stock: monthly expected period.

Required fields:

- roster role fields.
- `work_type`
- `expected_period_type`
- `expected_period_start_date`
- `expected_period_end_date`
- `expected_submission_count`
- `actual_submission_count`
- `actual_event_count`
- `reported_flag`
- `complete_flag`
- `missing_flag`
- `late_or_out_of_period_flag`
- `completeness_quality_flag`

Rules:

- a missing row is not zero work.
- completeness can generate expected rows that have no submitted-work match.
- do not use completeness as the numerator source for activity/case/stock
  metrics.

### `iccm_work.chv_supervision_visit_fact`

Role:

- Support lane for supervision visit questions.

Source:

- `pivot.fact_iccm_supervision_502`
- `pivot.fact_iccm_supporting_supervision_501`

Scope:

- activity `RXcOzWO4HhD`

Grain:

- supervision source table + submission + target CHV org unit.

Natural grain:

- `source_table`
- `submission_uid`
- `target_chv_org_unit_uid`

Actor and subject:

- actor: supervisor team from `assigned_team_uid`.
- subject: target CHV org unit from `assigned_org_unit_uid`.

Required fields:

- `source_table`
- `visit_type`
- `submission_uid`
- `target_chv_org_unit_uid`
- `target_chv_org_unit_code`
- `target_chv_code_norm`
- `target_chv_name`
- `supervisor_team_uid`
- `supervisor_team_code`
- `business_date`
- `business_date_source`
- `detail_event_count`
- selected supervision metrics.

Rules:

- visit count is distinct `submission_uid` by target CHV.
- pivot detail rows are not visits.
- this fact must not be unioned into submitted CHV work.

### `iccm_work.chv_monthly_tfc_support_fact`

Role:

- Support/reconciliation lane for district/coordinator monthly TFC reporting.

Source:

- `pivot.fact_chv_monthly_data_tfc`

Scope:

- activity `XOfojOXGhhn`

Grain:

- source submission + target CHV org unit.

Natural grain:

- `submission_uid`
- `target_chv_org_unit_uid`

Actor and subject:

- actor: coordinator/district team from `assigned_team_uid`.
- subject: target CHV org unit from `assigned_org_unit_uid`.

Required fields:

- `submission_uid`
- `coordinator_team_uid`
- `coordinator_team_code`
- `target_chv_org_unit_uid`
- `target_chv_org_unit_code`
- `target_chv_code_norm`
- `business_date`
- `business_month`
- `business_date_source`
- selected monthly TFC metrics.

Rules:

- normalize target CHV code by stripping one leading `9` only for this support
  lane.
- this is not the source of current CHV daily work activity.

### `iccm_work.chv_hf_catchment_support_slice`

Role:

- delayed support slice for CHV/HF intersection questions.

Status:

- not part of first build.

Contract:

- no table should be created until the catchment-to-HF relationship is validated
  for this use.
- first likely relationship is shared catchment geography, not direct
  CHV-to-HF.
- any future output must prevent many-to-many duplication of CHV work metrics.

## Allowed Join Paths

Submitted-work enrichment:

```text
chv_submitted_work_fact.assigned_assignment_uid
  -> chv_assignment_roster.assignment_uid
     where chv_assignment_roster.assignment_scope_type = 'assignment'
```

Completeness actuals:

```text
chv_completeness_fact expected rows
  <- aggregate actuals from chv_submitted_work_fact by work_type + period + assignment/team scope
```

Period mart:

```text
chv_period_fact
  <- aggregate only from chv_submitted_work_fact
```

Support comparison:

```text
supervision/monthly TFC support facts
  -> compare to submitted-work or period facts only by explicit CHV code/date or
     org-unit/date analysis, never by implicit row-level joins
```

HF intersection:

```text
CHV catchment -> validated catchment/HF support bridge
```

## Task 1 Completion

Task 1 is complete when this contract is accepted as the build target for Tasks
2 through 10.

The next task is Task 2: narrow metric and form mapping.
