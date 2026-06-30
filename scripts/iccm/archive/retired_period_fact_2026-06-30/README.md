# Archived Retired Period Fact Surface

Date archived: 2026-06-30

These files are retained only to preserve the history of the retired
`iccm_work.chv_period_fact` design:

- `07_build_chv_period_fact.sql`
- `08_check_chv_period_fact.sql`
- `task5_chv_period_fact_2026-06-29.md`

They are not part of the current ICCM refresh path. Current dashboard work uses
`iccm_work.chv_service_volume_month_fact` for monthly service volume and
`iccm_work.chv_stock_pressure_month_fact` for stock pressure.

The database table may still exist until an explicit drop wave is run. Do not
rebuild it from this archive for current analytics work.
