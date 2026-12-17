# ICCM Provenance Notes

This directory is for ICCM investigation notes, dated task notes, anomaly
profiles, and exploratory context that explains why a stable contract was
chosen.

Provenance documents may change when upstream data changes or when a better
assumption is confirmed. The stable root context should stay in:

- [`../README.md`](../README.md)
- active numbered SQL build/check scripts

Old BI surface guides, lineage manuals, and dashboard notes that depended on
pre-contract `iccm_work.chv_*` tables are archived under
[`../archive/2026-07-02_pre_upstream_contract_work/`](../archive/2026-07-02_pre_upstream_contract_work/).

Use provenance to support a decision, not as the primary contract surface for
new dashboard or ETL work.

Current contents include:

- broad source and strategy context: [`CHV_CONTEXT.md`](CHV_CONTEXT.md),
  [`WORK_STRATEGY_AND_PLAN.md`](WORK_STRATEGY_AND_PLAN.md).
- deferred design notes: [`INCIDENCE_CONTEXT_NOTE.md`](INCIDENCE_CONTEXT_NOTE.md),
  [`LEGACY_MONTHLY_CONTINUITY_NOTE.md`](LEGACY_MONTHLY_CONTINUITY_NOTE.md).
- dated task notes: `task*_2026-06-29.md`, `task*_2026-07-02.md`, and
  [`task17_observed_participation_split_2026-07-06.md`](task17_observed_participation_split_2026-07-06.md) /
  [`task18_observed_participation_context_2026-07-06.md`](task18_observed_participation_context_2026-07-06.md) /
  [`task19_service_metric_field_profile_2026-07-06.md`](task19_service_metric_field_profile_2026-07-06.md) /
  [`task20_service_metric_period_2026-07-06.md`](task20_service_metric_period_2026-07-06.md) /
  [`task21_tfc_monthly_support_metric_period_2026-07-06.md`](task21_tfc_monthly_support_metric_period_2026-07-06.md) /
  [`task22_chv_tfc_monthly_service_comparison_2026-07-06.md`](task22_chv_tfc_monthly_service_comparison_2026-07-06.md) /
  [`task23_scope_quality_summary_2026-07-06.md`](task23_scope_quality_summary_2026-07-06.md).
- replacement/investigation notes such as
  [`stock_pressure_replacement_waves_2026-06-30.md`](stock_pressure_replacement_waves_2026-06-30.md).
