# ICCM Stock Pressure Replacement Waves

Date: 2026-06-30
Status: active working log

## Locked Direction

The current `iccm_work.chv_completeness_fact` leaks a hard expected-reporting
contract that does not match the observed CHV submission pattern. Case register
and awareness are work-as-you-go service volume streams. Stock can be reported
once and used across multiple months, so same-month stock reporting is not a
safe completeness boundary.

The replacement direction is an observed stock pressure surface, not a
completeness surface.

## Wave Plan

### Wave 1: Quarantine Current Guidance

Scope:

- remove `chv_completeness_fact` from current dashboard and BI guidance.
- remove the saved Superset completeness dataset from the local registry.
- leave historical task notes and [`WORK_STRATEGY_AND_PLAN.md`](WORK_STRATEGY_AND_PLAN.md) untouched unless
  explicitly approved later.
- make no database changes.
- make no Superset API/MCP changes.

Exit criteria:

- current dashboard docs no longer recommend completeness KPIs.
- current guide points users to observed period facts and the planned stock
  pressure replacement.
- the registry no longer presents `iccm_chv_completeness` as a reusable current
  asset.

### Wave 2: Add Replacement Build And Check Scripts

Target table:

- `iccm_work.chv_stock_pressure_month_fact`

Grain:

- one CHV assignment/catchment/month with observed case or stock activity.

Rules:

- no expected denominator.
- no `complete_*`, `missing_*`, or `expected_*` columns.
- carry forward latest known stock position by commodity as of month end.
- include stock observation age and stock pressure/risk flags.
- retain direct stockout only from `case_treatment_stockout_count`.

Implementation target:

- add [`18_build_chv_stock_pressure_month_fact.sql`](../archive/2026-07-02_pre_upstream_contract_work/18_build_chv_stock_pressure_month_fact.sql).
- add [`19_check_chv_stock_pressure_month_fact.sql`](../archive/2026-07-02_pre_upstream_contract_work/19_check_chv_stock_pressure_month_fact.sql).
- do not run the build in this wave.

### Wave 3: Build And Validate Replacement

Scope:

- run replacement build/check scripts.
- reconcile case and stock report counts back to `chv_submitted_work_fact`.
- verify latest stock dates do not exceed month end.
- profile risk flags before dashboard use.
- profile `chv_period_fact` separately before deciding whether it remains safe
  for dashboard use.

### Wave 4: Build Service Volume Surface And Mark Period Fact

Scope:

- build `iccm_work.chv_service_volume_month_fact` from
  `iccm_work.chv_submitted_work_fact`.
- mark `iccm_work.chv_period_fact` as removal-bound at the current contract
  level.
- remove reusable current guidance for the stale `iccm_chv_period_metrics`
  Superset dataset.
- keep historical task notes and [`WORK_STRATEGY_AND_PLAN.md`](WORK_STRATEGY_AND_PLAN.md) untouched.

### Wave 5: Remove Database Leak

Scope:

- drop `iccm_work.chv_completeness_fact` after replacement passes.
- prevent accidental rebuild through the current refresh path.
- archive the old completeness build/check scripts and task writeup outside the
  active numbered script path.
- decide when to drop `iccm_work.chv_period_fact` after service-volume and
  stock-pressure dashboard paths are accepted.

### Wave 6: Dashboard Reset

Scope:

- rebuild dashboard briefs around observed monthly service volume, stock
  pressure, and source drilldown.
- create Superset datasets for the current monthly service and stock-pressure
  surfaces.
- keep TFC and supervision as separate support lanes.

## Findings To Carry Forward

- `iccm_work.chv_submitted_work_fact` is the correct lower-grain atomic source.
- `iccm_work.chv_period_fact` still needs a focused Wave 3 profile before it is
  treated as safe for dashboard use.
- Stock quantity fields are mostly stocktake snapshots; received, consumed, and
  ending balance are sparsely populated.
- Direct stockout is currently supported only by `case_treatment_stockout_count`.
- Stock pressure should compare cases to latest known stock position as of the
  period, not only same-month stock reports.

## Wave Log

### Wave 1

Status: completed

Actions:

- created this wave log.
- removed the current dashboard brief for reporting completeness.
- added the current dashboard brief for stock pressure and CHV follow-up.
- removed `iccm_chv_completeness` from the MCP work registry.
- removed `chv_completeness_fact` from current ICCM object lists and BI
  dataset suggestions.
- updated current dashboard briefs to use observed service volume and planned
  stock pressure, not expected-period completeness.
- updated the period fact comment so it no longer points to completeness as the
  companion surface.
- left historical task notes and [`WORK_STRATEGY_AND_PLAN.md`](WORK_STRATEGY_AND_PLAN.md) untouched.
- made no database changes.
- made no Superset API/MCP changes.

Findings:

- Current docs now mention `chv_completeness_fact` only as an explicit "do not
  use" warning.
- The current refresh order no longer rebuilds `09_build_chv_completeness_fact`
  or `10_check_chv_completeness_fact`.
- The replacement table is referenced as planned; it is not built yet.

Next wave inputs:

- add [`18_build_chv_stock_pressure_month_fact.sql`](../archive/2026-07-02_pre_upstream_contract_work/18_build_chv_stock_pressure_month_fact.sql).
- add [`19_check_chv_stock_pressure_month_fact.sql`](../archive/2026-07-02_pre_upstream_contract_work/19_check_chv_stock_pressure_month_fact.sql).
- decide in Wave 4 whether old completeness build/check scripts are archived,
  deleted, or replaced with hard-fail stubs.

### Wave 2

Status: completed

Actions:

- added a build script for `iccm_work.chv_stock_pressure_month_fact`.
- added a check script for the replacement surface.
- did not run the build or check scripts.

Contract notes:

- the replacement surface starts from `iccm_work.chv_submitted_work_fact`; it
  does not create roster-month or expected reporting rows.
- the check script reconciles back to `iccm_work.chv_submitted_work_fact`, not
  `iccm_work.chv_period_fact`.
- latest stock position is carried forward by `chv_team_uid` as of month end.
- assignment/catchment context from the latest stock observation is retained so
  cross-assignment carry-forward is visible instead of hidden.
- direct stockout remains only `case_treatment_stockout_count`; stocktake-based
  indicators are named as pressure or weak position.

Validation notes:

- no local SQL parser or `psql` client is available in the workspace.
- Wave 3 should run the build/check through the remote database connection,
  profile `chv_period_fact` separately, and review the check output before any
  Superset dataset is created.

Next wave inputs:

- run [`18_build_chv_stock_pressure_month_fact.sql`](../archive/2026-07-02_pre_upstream_contract_work/18_build_chv_stock_pressure_month_fact.sql).
- run [`19_check_chv_stock_pressure_month_fact.sql`](../archive/2026-07-02_pre_upstream_contract_work/19_check_chv_stock_pressure_month_fact.sql).
- review row counts, reconciliation deltas, latest-stock age bands, and
  cross-assignment carry-forward counts.
- separately assess whether `chv_period_fact` has any residual contract leak
  before using it in dashboards.

### Wave 3

Status: build/check completed; service-volume surface decision pending

Actions:

- ran [`18_build_chv_stock_pressure_month_fact.sql`](../archive/2026-07-02_pre_upstream_contract_work/18_build_chv_stock_pressure_month_fact.sql) against `datarun_meta`.
- ran [`19_check_chv_stock_pressure_month_fact.sql`](../archive/2026-07-02_pre_upstream_contract_work/19_check_chv_stock_pressure_month_fact.sql).
- profiled service-volume grain needs directly from
  `iccm_work.chv_submitted_work_fact`.
- compared the existing `iccm_work.chv_period_fact` to direct submitted-work
  aggregation only as a read-only assessment.

Stock pressure validation results:

- built rows: 485 CHV assignment/catchment/month rows.
- CHV teams: 232.
- assignments: 245.
- catchments: 241.
- period range: 2025-02-01 to 2026-06-01.
- case rows: 4,125.
- tested cases: 4,098.
- positive cases: 899.
- treated cases: 845.
- direct treatment stockout cases: 3.
- stock reports: 439.
- stock commodity rows: 1,487.

Check results:

- duplicate month grain: 0.
- duplicate stock pressure key: 0.
- latest RDT date after month end: 0.
- latest ACT date after month end: 0.
- rows without calendar: 0.
- rows without case or stock activity: 0.
- reconciliation to `chv_submitted_work_fact`: zero delta for rows, cases,
  tested cases, positive cases, treated cases, direct stockout cases, stock
  reports, commodity rows, and stocktake extreme count.

Service-volume profile from submitted work:

- `case_register`: 4,125 rows/submissions, 225 CHV teams, 196 observed days,
  9 observed months.
- `awareness`: 1,227 rows/submissions, 156 CHV teams, 173 observed days,
  8 observed months.
- `stock_consumption`: 1,929 event rows, 439 submissions, 133 CHV teams,
  97 observed days, 8 observed months.
- observed case monthly grain has 465 CHV assignment/catchment/month rows.
- observed awareness monthly grain has 362 CHV assignment/catchment/month rows.
- observed stock monthly grain has 222 CHV assignment/catchment/month rows.

Existing `chv_period_fact` assessment:

- direct submitted-work totals match `chv_period_fact` with zero deltas at both
  day and month grain for submitted events, case rows, tested cases, positive
  cases, treated cases, awareness sessions, awareness beneficiaries, stock
  reports, and stock commodity rows.
- the existing table has no `expected` or `complete` columns.
- the only `missing` term is `stock_missing_movement_payload_count`, a payload
  QA field, not a reporting-completeness field.
- the table is mechanically observed, but its contract remains too broad for
  the cleaned dashboard surface: it mixes service volume, stock movement, day
  grain, month grain, and support context under a generic period name.

Recommendation at this breaking point:

- do not promote `chv_period_fact` as the next canonical dashboard source.
- keep `chv_submitted_work_fact` as the atomic source and
  `chv_stock_pressure_month_fact` as the stock-pressure source.
- if dashboards need a service aggregate, build a new explicit service-volume
  surface from `chv_submitted_work_fact`, preferably
  `iccm_work.chv_service_volume_month_fact` first.
- include case and awareness service metrics in that service-volume surface.
- keep stock pressure out of that service-volume surface; join or filter beside
  it only after aggregating to the same month/geography grain.
- add a day-grain service surface only if a dashboard needs operational daily
  trend detail; do not put daily expected-reporting semantics into it.

### Wave 4

Status: completed

Actions:

- added [`20_build_chv_service_volume_month_fact.sql`](../archive/2026-07-02_pre_upstream_contract_work/20_build_chv_service_volume_month_fact.sql).
- added [`21_check_chv_service_volume_month_fact.sql`](../archive/2026-07-02_pre_upstream_contract_work/21_check_chv_service_volume_month_fact.sql).
- ran the build and check scripts against `datarun_meta`.
- updated current-facing contract docs and dashboard briefs to use
  `chv_service_volume_month_fact` and `chv_stock_pressure_month_fact`.
- removed `iccm_chv_period_metrics` from the reusable MCP work registry.
- renamed stock-pressure ACT position fields from `incomplete_*` to
  `partial_*` and renamed the stock payload QA count away from `missing_*`
  vocabulary.
- marked [`07_build_chv_period_fact.sql`](../archive/retired_period_fact_2026-06-30/07_build_chv_period_fact.sql) and [`08_check_chv_period_fact.sql`](../archive/retired_period_fact_2026-06-30/08_check_chv_period_fact.sql) as
  removal-bound old-design scripts.
- updated database comments on `iccm_work.chv_period_fact` and
  `iccm_work.chv_completeness_fact` to `MARKED FOR REMOVAL`.
- left historical task notes and [`WORK_STRATEGY_AND_PLAN.md`](WORK_STRATEGY_AND_PLAN.md) untouched.

Service-volume validation results:

- built rows: 488 CHV assignment/catchment/month rows.
- CHV teams: 232.
- assignments: 246.
- catchments: 242.
- period range: 2025-02-01 to 2026-06-01.
- submitted service events: 5,352.
- case rows: 4,125.
- tested cases: 4,098.
- positive cases: 899.
- managed treatment cases: 847.
- referral cases: 52.
- direct treatment stockout cases: 3.
- awareness sessions: 1,227.
- awareness beneficiaries: 17,309.

Check results:

- duplicate month grain: 0.
- duplicate service-volume key: 0.
- stock columns present: 0.
- expected/missing/complete columns present: 0.
- rows without calendar: 0.
- rows without service activity: 0.
- reconciliation to `chv_submitted_work_fact`: zero delta for rows, submitted
  events, case rows, tested cases, positive cases, managed treatment cases,
  referral cases, direct treatment stockout cases, awareness sessions, and
  awareness beneficiaries.
- current service-volume and stock-pressure surfaces have zero column names
  matching `expected`, `missing`, or `complete`.

Current contract after this wave:

- `chv_submitted_work_fact` is the atomic source.
- `chv_service_volume_month_fact` is the monthly case/awareness service source.
- `chv_stock_pressure_month_fact` is the monthly stock pressure source.
- `chv_period_fact` is not a canonical dashboard source and is marked for
  removal.
- `chv_completeness_fact` is not a canonical dashboard source and is marked for
  removal.

### Wave 5

Status: completed

Actions:

- archived [`09_build_chv_completeness_fact.sql`](../archive/removed_completeness_2026-06-30/09_build_chv_completeness_fact.sql),
  [`10_check_chv_completeness_fact.sql`](../archive/removed_completeness_2026-06-30/10_check_chv_completeness_fact.sql), and
  [`task6_chv_completeness_fact_2026-06-29.md`](../archive/removed_completeness_2026-06-30/task6_chv_completeness_fact_2026-06-29.md) under
  `scripts/iccm/archive/removed_completeness_2026-06-30/`.
- dropped `iccm_work.chv_completeness_fact` from `datarun_meta`.
- rewrote [`SURFACE_GUIDE.md`](../archive/2026-07-02_pre_upstream_contract_work/SURFACE_GUIDE.md) as a current analytics guide centered on
  `chv_service_volume_month_fact`, `chv_stock_pressure_month_fact`, and
  `chv_submitted_work_fact`.
- removed active README and dashboard-brief language that carried the removed
  surface name forward.
- left historical strategy/task documents untouched except for the archived
  task writeup.

Validation:

- `to_regclass('iccm_work.chv_completeness_fact')` returned null after the drop.
- active root-level ICCM scripts no longer include the old completeness build or
  check scripts.
- current refresh guidance lists only the active build/check sequence.

Current contract after this wave:

- `chv_submitted_work_fact` is the atomic source.
- `chv_service_volume_month_fact` is the monthly case/awareness service source.
- `chv_stock_pressure_month_fact` is the monthly stock pressure source.
- current analytics guidance does not expose the removed completeness surface as
  a dashboard option.

### Pre-Wave 6 Cleanup

Status: completed

Actions:

- archived [`07_build_chv_period_fact.sql`](../archive/retired_period_fact_2026-06-30/07_build_chv_period_fact.sql), [`08_check_chv_period_fact.sql`](../archive/retired_period_fact_2026-06-30/08_check_chv_period_fact.sql), and
  [`task5_chv_period_fact_2026-06-29.md`](../archive/retired_period_fact_2026-06-30/task5_chv_period_fact_2026-06-29.md) under
  `scripts/iccm/archive/retired_period_fact_2026-06-30/`.
- left the database table in place until an explicit drop wave is approved.
- kept historical strategy documents untouched.

Validation:

- active root-level ICCM scripts no longer include the old period fact build or
  check scripts.
- current analytics guidance does not expose the retired period surface as a
  dashboard option.

Wave 6 starting point:

- build from `chv_service_volume_month_fact` for monthly service metrics.
- build from `chv_stock_pressure_month_fact` for stock pressure and latest known
  RDT/ACT position.
- use `chv_submitted_work_fact` only for drilldown, reconciliation, and new
  durable surface design.

### Wave 6

Status: completed

Actions:

- created Superset virtual dataset `iccm_chv_service_volume_month` on
  `iccm_work.chv_service_volume_month_fact`.
- created Superset virtual dataset `iccm_chv_stock_pressure_month` on
  `iccm_work.chv_stock_pressure_month_fact`.
- verified both datasets use `period_start_date` as their main Superset time
  column.
- registered both datasets in
  [`activities/iccm/dashboards/MCP_WORK_REGISTRY.md`](../dashboards/MCP_WORK_REGISTRY.md).
- rewrote the dashboard folder README and numbered dashboard briefs around the
  active monthly surfaces and source drilldown.
- restored and sharpened dashboard goal, primary audience, and
  audience-specific decision-question sections in each numbered brief so the
  dashboards remain separated by user job instead of becoming one broad mixed
  dashboard.
- added the observed monthly reporting-mode rule to the dashboard package and
  each numbered brief: current calendar-month views are month-to-date, absence
  of a row is not zero activity, and TFC/support lanes do not replace
  CHV-submitted service totals.
- reset the practical build order to:
  1. Service Delivery Trends.
  2. Stock Pressure & CHV Follow-up.
  3. ICCM Executive Overview.
  4. Stock / Support / Data Quality.
- updated [`dashboard_work_sequence_2026-06-29.md`](dashboard_work_sequence_2026-06-29.md) with the current dataset IDs
  and build order.

Current Superset datasets:

| dataset | Superset ID | source |
| --- | ---: | --- |
| `iccm_chv_service_volume_month` | 148 | `iccm_work.chv_service_volume_month_fact` |
| `iccm_chv_stock_pressure_month` | 149 | `iccm_work.chv_stock_pressure_month_fact` |
| `iccm_chv_submitted_work_drilldown` | 143 | `iccm_work.chv_submitted_work_fact` |
| `iccm_chv_monthly_tfc_support` | 144 | `iccm_work.chv_monthly_tfc_support_fact` |
| `iccm_chv_assignment_roster` | 145 | `iccm_work.chv_assignment_roster` |

Validation:

- active dashboard guidance scans clean for the archived period/completeness
  surface names and stale denominator language.
- referenced service, stock-pressure, and TFC metric columns were checked
  against `iccm_work` and all were present.
- every numbered brief now has explicit `Dashboard Goal`, `Primary Audience`,
  `Reporting Mode`, and `Audience-Specific Decision Questions` sections.
- no charts or dashboards were saved in this wave; next work should preview a
  small Service Delivery Trends chart set before saving charts.
