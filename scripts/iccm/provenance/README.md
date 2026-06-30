# ICCM Provenance Notes

This directory is for ICCM investigation notes, dated task notes, anomaly
profiles, and exploratory context that explains why a stable contract was
chosen.

Provenance documents may change when upstream data changes or when a better
assumption is confirmed. The stable root context should stay in:

- `../README.md`
- `../SURFACE_GUIDE.md`
- `../LINEAGE_AND_RELATIONAL_MODEL.md`
- active numbered SQL build/check scripts

Use provenance to support a decision, not as the primary contract surface for
new dashboard or ETL work.

Current contents include:

- broad source and strategy context: `CHV_CONTEXT.md`,
  `WORK_STRATEGY_AND_PLAN.md`.
- deferred design notes: `INCIDENCE_CONTEXT_NOTE.md`,
  `LEGACY_MONTHLY_CONTINUITY_NOTE.md`.
- dated task notes: `task*_2026-06-29.md`.
- replacement/investigation notes such as
  `stock_pressure_replacement_waves_2026-06-30.md`.
