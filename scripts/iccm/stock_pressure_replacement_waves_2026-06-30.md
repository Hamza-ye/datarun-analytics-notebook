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
- leave historical task notes and `WORK_STRATEGY_AND_PLAN.md` untouched unless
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

- add `18_build_chv_stock_pressure_month_fact.sql`.
- add `19_check_chv_stock_pressure_month_fact.sql`.
- do not run the build in this wave.

### Wave 3: Build And Validate Replacement

Scope:

- run replacement build/check scripts.
- reconcile case and stock report counts back to `chv_submitted_work_fact`.
- verify latest stock dates do not exceed month end.
- profile risk flags before dashboard use.
- profile `chv_period_fact` separately before deciding whether it remains safe
  for dashboard use.

### Wave 4: Remove Database Leak

Scope:

- drop `iccm_work.chv_completeness_fact` after replacement passes.
- prevent accidental rebuild through the current refresh path.
- decide whether to archive or remove the old completeness build/check scripts.

### Wave 5: Dashboard Reset

Scope:

- rebuild dashboard briefs around observed service volume, stock pressure, and
  source drilldown.
- create Superset dataset for `iccm_chv_stock_pressure_month` if approved.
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
- left historical task notes and `WORK_STRATEGY_AND_PLAN.md` untouched.
- made no database changes.
- made no Superset API/MCP changes.

Findings:

- Current docs now mention `chv_completeness_fact` only as an explicit "do not
  use" warning.
- The current refresh order no longer rebuilds `09_build_chv_completeness_fact`
  or `10_check_chv_completeness_fact`.
- The replacement table is referenced as planned; it is not built yet.

Next wave inputs:

- add `18_build_chv_stock_pressure_month_fact.sql`.
- add `19_check_chv_stock_pressure_month_fact.sql`.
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

- run `18_build_chv_stock_pressure_month_fact.sql`.
- run `19_check_chv_stock_pressure_month_fact.sql`.
- review row counts, reconciliation deltas, latest-stock age bands, and
  cross-assignment carry-forward counts.
- separately assess whether `chv_period_fact` has any residual contract leak
  before using it in dashboards.
