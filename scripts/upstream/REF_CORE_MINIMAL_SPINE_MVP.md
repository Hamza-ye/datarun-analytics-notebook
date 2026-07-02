# Ref Core Minimal Spine MVP

Date: 2026-07-02

Status: candidate implementation checkpoint under
[REFERENCE_LIST_LAYERING_CONTRACT.md](/home/hamza/datarun_analytics/scripts/upstream/REFERENCE_LIST_LAYERING_CONTRACT.md).

Build/check scripts:

- [04_build_ref_core_minimal_spine.sql](/home/hamza/datarun_analytics/scripts/upstream/04_build_ref_core_minimal_spine.sql)
- [05_check_ref_core_minimal_spine.sql](/home/hamza/datarun_analytics/scripts/upstream/05_check_ref_core_minimal_spine.sql)

## Goal

Create the smallest shared `ref_core` candidate that can replace repeated
source-reading logic in supply and ICCM work without promoting old domain
surfaces by accident.

This checkpoint only creates views for:

- source-authority declarations.
- platform registries: activity, app user, team position, org unit.
- shared/domain registries: health facility and admin area.
- exact identifier bridges: HF code and admin org-unit mappings.
- generic relationships: assignment scope and team-user occupancy.
- named supply HF target-list membership.

It does not create a stock ledger, CHV registry, MU custody rule, reporting
completeness table, or campaign/custody policy.

## What This Is Testing

The test is whether current candidate MVP slices can read their common source
shape from generic views:

```text
source authority declaration
-> registry rows
-> exact bridge rows
-> assignment-scope / occupancy relationships
-> domain candidate projection
```

If a supply or ICCM candidate still needs a `removal_bound` work-schema table,
the candidate path has failed and must be fixed before more surfaces are added.

## Latest Check Result

Checked on 2026-07-02 against `datarun_meta`.

- `ref_core` contains 10 views and no tables.
- Source-authority declarations: 5.
- Assignment-scope parity passed for:
  - supply routine receipt scope: 2,476 rows.
  - supply HF stocktake reporting scope: 1,512 rows.
  - ICCM TFC -> CHV target scope: 1,699 rows.
  - ICCM CHV catchment scope: 2,666 rows.
- Exact HF bridge coverage through `ref_core.identifier_bridge`:
  - supply HF stocktake reporting: 1,461 exact, 51 missing exact bridge rows.
  - supply routine receipt: 2,392 exact, 84 missing exact bridge rows across
    36 target org units.
- Generic relationship warnings are outside the active checked slices:
  deleted assignments, disabled teams, and inactive users.

Second check after adding `ref_core.target_list`:

- `ref_core` contains 11 views and no tables.
- `ref_core.target_list` contains 3,988 supply HF target rows.
- Supply routine receipt target list matched
  `supply_work.supply_routine_mu_authority_input` exactly:
  2,476 rows, 1,105 target org units, 2,392 exact HF bridge rows, 84 warning
  bridge rows, 0 unresolved rows.
- Supply HF stocktake reporting target list matched
  `supply_work.supply_hf_reporting_scope_input` exactly:
  1,512 rows, 1,512 target org units, 1,461 exact HF bridge rows, 51 warning
  bridge rows, 0 unresolved rows.

This proves the target-list part of both supply candidate scope inputs can move
to `ref_core.target_list`. The next proof is to migrate a downstream consumer
off the work-schema scope input before changing that object's disposition.

## Current Boundary

`ref_core.relationship` intentionally exposes raw platform `assignment_scope`.
Domain meaning still comes from a source-authority declaration and slice-level
filters such as activity, template, `assignment.forms`, and
`team.form_permissions`.

`ref_core.identifier_bridge` intentionally contains exact mappings only. The
unresolved HF bridge cases remain decision-triggered work. They should not be
silently patched or guessed.

## Questions for Hamza

None for this pass.
