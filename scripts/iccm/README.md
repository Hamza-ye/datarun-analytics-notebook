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
- `chv_admin_context`

Current dashboard work starts from `chv_service_volume_month_fact` for monthly
case/awareness service volume and `chv_stock_pressure_month_fact` for stock
pressure and latest known RDT/ACT position. Use `chv_submitted_work_fact` for
source drilldown and new surface design. Use `chv_admin_context` when a view
needs one-row-per-CHV administration filters for inferred administering HF or
TFC/coordinator context.

Use `chv_hf_catchment_support_slice` only for catchment-HF relationship
attribution after CHV metrics are already at CHV/catchment grain. It can expand
one CHV/catchment row to multiple HF rows if the bridge has multiple serving
HFs.

CHV name display text is available as `chv_app_user_first_names` on submitted
work, monthly service, monthly stock-pressure, and admin-context surfaces. TFC
name display text is available as `tfc_app_user_first_names` on
`chv_admin_context`.
