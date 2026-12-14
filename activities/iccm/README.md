# ICCM / CHV Analytics

This activity contains current ICCM/CHV source assessment, database surfaces,
and Superset work.

## Authority

Shared DataRun source and reference semantics are governed by
[upstream](../../upstream/README.md), especially the
[platform source contract](../../upstream/PLATFORM_CANONICAL_SOURCE_CONTRACT.md)
and [reference layering contract](../../upstream/REFERENCE_LIST_LAYERING_CONTRACT.md).
The [ICCM database surface contract](ICCM_DASHBOARD_DATABASE_SURFACE_CONTRACT.md)
defines the accepted current ICCM analytical boundary.

## Start Here

- [Database surface contract](ICCM_DASHBOARD_DATABASE_SURFACE_CONTRACT.md):
  accepted grains, meanings, source roles, exclusions, and BI boundary.
- [Scripts](scripts/): replayable current-path profiles, builds, checks, and
  cleanup.
- [Operations](operations/README.md): replayable refresh entry points and the
  optional scheduling playbook.
- [Dashboards](dashboards/README.md): dataset metadata, and the first
  dashboards' documents.
- [Provenance](provenance/README.md): dated evidence and investigation notes.
- [Archive](archive/): superseded pre-contract work and retired surfaces.

Work-schema disposition is tracked by the
[upstream audit](../../upstream/WORK_SCHEMA_DISPOSITION_AUDIT.md). Archived
materials are evidence, not current build or source-authority instructions.
