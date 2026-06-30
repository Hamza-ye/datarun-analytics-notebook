# ICCM / CHV Work Area

Date started: 2026-06-29

This folder is the working place for ICCM/CHV source understanding, ETL context,
and future canonical-surface work.

It is intentionally not copied from the surveillance model. The CHV model starts
from the ICCM workflow:

- CHV-submitted work is the canonical grain source.
- Supervision visits are supporting work where the CHV is the target.
- District/monthly TFC reports are supporting summary/reconciliation work.
- Legacy `iccm` tables are pre-2026 history and enrichment context, not the
  current source of operational identity.

## Start Here

- [SURFACE_GUIDE.md](/home/hamza/datarun_analytics/scripts/iccm/SURFACE_GUIDE.md)
  is the user-facing analytics guide for Superset and other BI tools.
- [CHV_CONTEXT.md](/home/hamza/datarun_analytics/scripts/iccm/CHV_CONTEXT.md)
  contains the reusable background, relationship charts, current findings, and
  ETL modeling rules.
- [WORK_STRATEGY_AND_PLAN.md](/home/hamza/datarun_analytics/scripts/iccm/WORK_STRATEGY_AND_PLAN.md)
  stamps the agreed modeling strategy and breaks the remaining work into
  ordered tasks.
- [dashboards/README.md](/home/hamza/datarun_analytics/scripts/iccm/dashboards/README.md)
  defines the dashboard decision contracts and the first operational Superset
  build order.
- [dashboard_work_sequence_2026-06-29.md](/home/hamza/datarun_analytics/scripts/iccm/dashboard_work_sequence_2026-06-29.md)
  is the short current sequence note for Superset dashboard work.
- [01_profile_iccm_context.sql](/home/hamza/datarun_analytics/scripts/iccm/01_profile_iccm_context.sql)
  is a read-only profiling script to refresh the key counts and consistency
  checks before implementation work.

## Current Source Stance

Use the current system entities from `public` and the pivoted facts from
`pivot` together:

- `public` is the system-table sync and is fresher.
- `pivot` is the pivoted form used for business columns, but it can lag because
  the source pivot still needs manual runs/sync.
- Before final ETL builds that depend on pivots, compare `public.events` to the
  relevant pivot fact by `event_id`.

## Current Objects

Built ICCM objects in `iccm_work`:

- `chv_assignment_roster`
- `chv_submitted_work_fact`
- `chv_service_volume_month_fact`
- `chv_stock_pressure_month_fact`
- `chv_supervision_visit_fact`
- `chv_monthly_tfc_support_fact`
- `chv_hf_catchment_support_slice`

Marked for removal:

- `chv_period_fact`
- `chv_completeness_fact`

Do not use `chv_completeness_fact` for current dashboard work. It is being
replaced because its expected-reporting contract does not match the observed
submission pattern.

Do not use `chv_period_fact` as a current dashboard contract. Treat it as an old
design artifact marked for removal; use `chv_service_volume_month_fact` and
`chv_stock_pressure_month_fact` instead.
