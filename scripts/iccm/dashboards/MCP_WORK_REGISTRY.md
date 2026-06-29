# ICCM CHV Superset MCP Work Registry

Date started: 2026-06-29
Work package: `ICCM_CHV_2026`

This file tracks saved Superset assets created or changed through MCP for the
ICCM/CHV dashboard package. Preview-only charts do not need entries. Add an
entry when an asset is saved, updated, approved, published, or deprecated.

Source of truth for design and metric definitions:

- `scripts/iccm/SURFACE_GUIDE.md`
- `scripts/iccm/WORK_STRATEGY_AND_PLAN.md`
- `scripts/iccm/dashboards/*.md`

Legacy Superset dashboards and charts are not design inputs for this package
unless the user explicitly asks for migration.

## Registry

| date | status | asset type | Superset ID / UUID | title | source table / dataset | source proposal | notes |
| --- | --- | --- | --- | --- | --- | --- | --- |
| 2026-06-29 | draft | work package | pending | ICCM_CHV_2026 | `iccm_work` canonical tables | dashboard proposal docs | Registry created before saving assets. |

## Status Values

| status | meaning |
| --- | --- |
| `draft` | Saved for construction and internal iteration. |
| `review` | Ready for user/program review, not yet final. |
| `approved` | Content and metrics approved, but not necessarily published. |
| `published` | Intended for routine use. |
| `deprecated` | Retained only for traceability or rollback. |
