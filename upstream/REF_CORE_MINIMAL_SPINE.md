# Ref Core Minimal Spine

Date: 2026-07-02

Status: candidate implementation checkpoint under
[REFERENCE_LIST_LAYERING_CONTRACT.md](/home/hamza/datarun_analytics/upstream/REFERENCE_LIST_LAYERING_CONTRACT.md).

Build/check scripts:

- [04_build_ref_core_minimal_spine.sql](/home/hamza/datarun_analytics/upstream/04_build_ref_core_minimal_spine.sql)
- [05_check_ref_core_minimal_spine.sql](/home/hamza/datarun_analytics/upstream/05_check_ref_core_minimal_spine.sql)

## Goal

Create the smallest shared `ref_core` candidate that can replace repeated
source-reading logic in supply and ICCM work without promoting old domain
surfaces by accident.

This checkpoint creates views for:

- source-authority declarations.
- platform registries: activity, app user, team position, org unit.
- shared/domain registries: health facility and admin area.
- exact identifier bridges: HF code and admin org-unit mappings.
- generic relationships: assignment scope, team-user occupancy, and declared
  source-context rows.

It creates one materialized view and one persisted snapshot-membership table:

- `ref_core.target_list`, for named current and snapshot target-list membership.
- `ref_core.target_list_snapshot_membership`, for insert-once membership when a
  stable denominator must survive current relationship changes.

`target_list` started as a view, but repeated validation and the first
downstream consumer migration showed the raw view was too slow. It is
materialized and indexed under the contract rule that views are preferred until
performance or reproducibility requires materialization.

It does not create a stock ledger, CHV registry, MU custody rule, reporting
completeness table, or campaign/custody policy.

## What This Validates

The check is whether current candidate slices can read their common source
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

## Check Results

Initial validation evidence from 2026-07-02 against `datarun_meta`
(superseded by the 2026-07-03 narrow spine validation below):

- `ref_core` contains 10 views, 1 materialized view, and no tables.
- Source-authority declarations: 6.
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

- `ref_core` contains 10 views, 1 materialized view, and no tables.
- `ref_core.target_list` contains 3,988 supply HF target rows.
- Historical supply routine receipt target-list parity matched the now-retired
  `supply_work.supply_routine_mu_authority_input` exactly:
  2,476 rows, 1,105 target org units, 2,392 exact HF bridge rows, 84 warning
  bridge rows, 0 unresolved rows.
- Supply HF stocktake reporting target list matched
  `supply_work.supply_hf_reporting_scope_input` exactly:
  1,512 rows, 1,512 target org units, 1,461 exact HF bridge rows, 51 warning
  bridge rows, 0 unresolved rows.

This proved the target-list part of both supply candidate scope inputs could
move to `ref_core.target_list`. Downstream consumer migrations have since
closed the work-schema scope input path.

Consumer migration check:

- `supply_work.supply_hf_reporting_completeness_month_mvp` now builds from
  `ref_core.target_list`, not `supply_work.supply_hf_reporting_scope_input`.
- `supply_work.supply_hf_reporting_scope_input` is dropped by the build and is
  removal-bound.
- Current completeness result at the monitored grain:
  10,584 rows for 2026-01 through 2026-07, 9,072 complete-month denominator
  rows, 4,587 reported complete-month rows, 4,485 missing complete-month rows,
  1,503 current-month pending rows, and 1 observed root inside the monitoring
  window outside current scope.
- The HF completeness invariant check has 0 issues, including
  `dropped_scope_input_table_exists = 0`.

Routine receipt pressure test:

- `supply_work.supply_routine_stock_movement_authority_projection` now reads receipt
  target-HF identity from `ref_core.target_list` with
  `source_authority_key = 'supply_routine_receipt_scope'`.
- `ref_core.relationship` now carries receipt source-MU context with
  `relationship_type = 'team_position_source_mu_context'` and
  `source_authority = 'supply_routine_receipt_source_mu_context'`.
- `ref_core.relationship` now carries receipt target-HF to MU route/group
  context with
  `relationship_type = 'target_org_unit_mu_route_group_context'` and
  `source_authority = 'supply_routine_receipt_target_mu_route_group'`.
- Historical source-MU relationship parity versus the old authority input
  passed for 22 candidate team-position rows, with 0 missing relationships and
  0 MU uid/code/name/status mismatches.
- Source-MU relationship summary: 19 valid `user_group_code_norm` rows, 2
  valid `user_group_name_norm` rows, plus 1 visible `no_mu_user_group`
  unresolved context.
- Target-HF route/group relationship summary: 29,474 valid group-membership
  rows across 29,474 target org units and 11 MU org units.
- Routine receipt target-list route/group coverage: 2,462 assignment rows with
  one route group, 14 rows across 7 target org units with no route group, and
  0 rows with multiple route groups.
- Receipt movement projection rows: 182.
- Receipt rows with target-list key: 182.
- Receipt rows with source-MU relationship key: 182.
- Receipt rows with route/group relationship key: 175, with the 7 missing rows
  explained by `no_target_mu_route_group`.
- One-time closure parity against the retired combined authority input passed:
  0 target-HF, source-MU, target-route-MU, route-status, or authority-status
  mismatches after mapping old `*_catchment` labels to the new
  `*_route_group` labels.

Narrow spine validation on 2026-07-03:

- Rebuild passed against `datarun_meta`; `ref_core.target_list` rebuilt with
  3,988 rows.
- `ref_core` contains 10 views, 1 materialized view, and no tables.
- Source-authority declarations: 7.
- Assignment-scope parity passed for:
  - supply routine receipt scope: 2,476 rows.
  - supply HF stocktake reporting scope: 1,512 rows.
  - ICCM TFC -> CHV target scope: 1,699 rows.
  - ICCM CHV catchment scope: 2,666 rows.
- Exact HF bridge coverage through `ref_core.identifier_bridge`:
  - supply HF stocktake reporting: 1,461 exact, 51 warning bridge rows.
  - supply routine receipt: 2,392 exact, 84 warning bridge rows across 36
    target org units.
- Routine receipt source-MU context covers all 22 target-list teams: 21 valid
  source-MU relationships and 1 visible `no_mu_user_group` unresolved row.
- Routine receipt target-HF route/group context remains unchanged: 2,462 rows
  with one route group, 14 rows across 7 target org units with no route group,
  and 0 rows with multiple route groups.
- Work-schema disposition check returned 0 unclassified live objects, 0 live
  removal-bound objects, and 0 dependencies on removal-bound objects.

Generic activity/template semantic extension on 2026-07-12:

- Rebuild/check passed against `datarun_meta` on `192.168.1.210`.
- `ref_core.source_authority_registry` now has 10 declarations, adding:
  - `activity_template_operational_scope`;
  - `activity_semantic_role_scope`;
  - `activity_template_semantic_role_scope`.
- `ref_core.activity_template_scope` materialized view is generic DataRun
  activity/template scope from `assignment.forms`, `team.form_permissions`,
  and template metadata. Observed submissions are not reference authority and
  are not included in this surface.
- `ref_core.activity_semantic_role` has 4 AMDD medicine distribution project
  activities as rows in a generic work-family surface:
  - 1 accepted activity scope: `activity_uid=JD0PHjVL1r5`,
    `activity_code=amdd202601`, planned window `2026-01-09..2026-01-15`,
    3,961 active assignment rows, 8 active assignment templates.
  - 3 inactive/disabled older AMDD project activities with assignments and no
    accepted current-slice declaration. They remain visible and are not
    included in the current AMDD inventory slice.
- `ref_core.activity_template_semantic_role` has 8 AMDD template role rows for
  the accepted activity scope:
  - 5 accepted active template roles: `hf_receipt_902`, `hf_return_904`,
    `wh_stocktake_901`, `wh_team_receipt_902`, `wh_team_returns_904`.
  - 3 parked middle-chain roles: `disbursement_invoice_903`,
    `inbound_receipt_902`, `stock_transfer_905`.
- Check findings: 0 errors, 0 review rows.
- The accepted AMDD campaign activity is disabled in DataRun, but the explicit
  activity semantic-role declaration keeps it accepted for historical inventory
  work. Disabled state is carried as `valid_with_warning`; it is not an
  exclusion rule for declared activity scopes.

LSM target-list snapshot extension locally validated on 2026-07-15:

- `ref_core.source_authority_registry` has named July 2026 LSM current-live and
  go-live-snapshot field-scope declarations.
- `ref_core.target_list_snapshot_membership` captured 8,971 unique field
  assignment/target memberships for `lsm_2026_field_go_live` with the activity
  start as effective timestamp.
- `ref_core.target_list` exposes 8,971 go-live snapshot rows and 8,971 current
  live rows. All rows resolve directly to platform org-unit identity with no
  warning/unresolved rows.
- Initial scope comparison has 8,971 `in_snapshot_and_live` rows, with no
  additions or removals at capture.
- Snapshot persistence/key/metadata invariants pass. Remote replay and capture
  remain part of the LSM target deployment checkpoint.

## Current Boundary

`ref_core.relationship` intentionally exposes raw platform `assignment_scope`.
Domain meaning still comes from a source-authority declaration and slice-level
filters such as activity, template, `assignment.forms`, and
`team.form_permissions`. Observed submissions validate or consume this context
in downstream observed/projection surfaces; they do not create the reference
scope.

`ref_core.identifier_bridge` intentionally contains exact mappings only. The
unresolved HF bridge cases remain decision-triggered work. They should not be
silently patched or guessed.

The current narrow spine is limited to source-authority declarations,
registries, exact identifier bridges, assignment/occupancy/source-context
relationships, named current target-list membership, and insert-once named
membership snapshots when a stable denominator is contracted. Observed overlays,
product/unit bridges, stock ledgers, correlation metrics, BI products, campaign
custody policy, and case-stock overlap analysis remain outside this spine until
their own slice is profiled and accepted.

The activity/template semantic extension promotes generic DataRun mechanics
only: planned activity/template scope from `assignment.forms`,
`team.form_permissions`, and template metadata, plus declared semantic-role
rows. It does not promote AMDD-specific holder classification, store-point
semantics, stocktake selection, movement signs, product/unit decisions,
accountability, closeout, or routine reconciliation.

These surfaces are intentionally not another target-list shape. Target lists
answer denominator membership questions such as "which health facilities or
CHVs are targeted?" and should be generated from relationship rows after the
target entity and bridge are declared. `activity_template_scope` answers the
platform eligibility question "which templates are available for an activity
through assignments and permissions?" `activity_semantic_role` and
`activity_template_semantic_role` answer declaration questions: which work
family an activity belongs to, and which role a template plays inside that
work family. Downstream target lists and supply projections may consume those
answers, but they should not be collapsed into target-list membership.

The future HF/CHV case-stock overlap readiness slice may consume this spine for
identity, bridge, and scope membership. It must not add consumption,
reconciliation, period-alignment, or correlation rules to `ref_core`.

## Questions for Hamza

None for this pass.
