# Work Schema Disposition Audit

Date: 2026-07-06

Status: hard disposition audit under
[REFERENCE_LIST_LAYERING_CONTRACT.md](/home/hamza/datarun_analytics/scripts/upstream/REFERENCE_LIST_LAYERING_CONTRACT.md).

Read-only check:
[03_check_work_schema_disposition.sql](/home/hamza/datarun_analytics/scripts/upstream/03_check_work_schema_disposition.sql).

Latest checked standing: no unclassified live work-schema objects and no
database dependencies on removal-bound objects.

Disposition values:

- `candidate`: current live work-schema candidate in its assigned lane.
- `removal_bound`: not a candidate and not allowed as input to new work.

Candidate surface lanes:

- `reference_candidate`: identity, scope, bridge, relationship,
  source-authority, or exception input.
- `observed_work_candidate`: observed participation or submitted-fact input
  sourced from active platform submissions/events/tall projections. It does not
  define identity, planned scope, denominator, bridge, or relationship authority.
- `domain_projection_candidate`: joined domain projection for slice testing or
  current domain handoff; not a ledger, denominator, mart, or BI product.
- `service_metric_candidate`: service metric output from accepted observed and
  context inputs at a declared period/grain; not a completeness, denominator,
  stock ledger, reconciliation, or BI mart surface.
- `support_reconciliation_candidate`: support or reconciliation metric output
  from accepted observed/context inputs; not direct service truth,
  completeness, denominator, stock ledger, or BI mart surface.
- `inventory_ledger_candidate`: routine or campaign inventory-path handoff,
  selected stock snapshot, or inference candidate; not a completeness surface,
  mart, or BI product.
- `downstream_contract_candidate`: completeness, readiness, metric, mart, BI, or
  monitoring output candidate. It must consume reference/observed inputs instead
  of defining upstream authority.

There is no evidence-only or superseded class. If new work still needs a
`removal_bound` object, the candidate path has failed and must be fixed before
more surfaces are added.

Durable closure now has a stricter convention than disposition alone. A live
candidate is closed only when its object name, SQL build comments, DB comments,
check scripts, README entry, and disposition lane all match the layer it is
meant to own. If a live candidate still needs `_mvp`, `_trial`, `_input`, or
`_observed_overlay` semantics, it remains temporary or parked and must not be
treated as the durable pattern for future activities.

## Supply Work

| object | disposition | surface lane | reason | next action |
| --- | --- | --- | --- | --- |
| `supply_work.supply_routine_stock_movement_observed_detail` | `candidate` | `observed_work_candidate` | Observed stock event projection from `events` + `tall_canonical`; uses a temporary projection stage during build and no longer carries assignment-scope enrichment. | Keep as the checked routine observed-work input. |
| `supply_work.supply_routine_authority_exception` | `candidate` | `reference_candidate` | Small controlled exception artifact. | Keep only if converted into the curated exception layer. |
| `supply_work.supply_routine_authority_exception_active` | `candidate` | `reference_candidate` | Current active view over controlled exceptions. | Keep only as exception-layer view. |
| `supply_work.supply_product_unit_bridge` | `candidate` | `reference_candidate` | Reviewed supply source category and source quantity context bridge to product identity and base-unit multiplier. | Current supply product/unit bridge for profiled routine and AMDD categories; not a product master, inventory ledger, completeness surface, or BI. |
| `supply_work.supply_routine_stock_movement_authority_projection` | `candidate` | `domain_projection_candidate` | Authority-annotated routine stock movement projection from observed stock detail rows plus reference-layer context. | Keep as movement projection candidate; do not treat as an inventory ledger or custody ledger. |
| `supply_work.supply_routine_stock_product_quantity_projection` | `candidate` | `domain_projection_candidate` | Product-aware routine stock quantity projection from observed detail rows, routine authority context, and the product bridge. | Current product path output for routine rows; do not treat as a ledger, consumption method, completeness surface, or BI mart. |
| `supply_work.supply_routine_stocktake_snapshot_selection` | `candidate` | `inventory_ledger_candidate` | Selected routine stocktake snapshots at target HF + product + business-month grain, built from accepted routine product quantity rows plus observed submission timestamps. | Current routine inventory-path snapshot selector; not inferred consumption, completeness, or BI. |
| `supply_work.supply_routine_inventory_movement_handoff` | `candidate` | `inventory_ledger_candidate` | Routine-only inventory movement handoff combining accepted receipt movement rows and selected stocktake snapshots. | Current routine inventory-path movement handoff; not a balance table, inferred consumption, completeness, campaign/ICCM input, or BI. |
| `supply_work.supply_routine_inventory_period_inference` | `candidate` | `inventory_ledger_candidate` | Closed-consecutive routine inferred/apparent consumption periods from selected stocktakes and accepted receipt windows. | Current routine inventory-path period inference; not source-reported consumption, a balance ledger, completeness, campaign/ICCM input, or BI. |
| `supply_work.supply_campaign_team_movement_authority_projection` | `candidate` | `domain_projection_candidate` | AMDD-only campaign team movement authority projection from observed Team-reference movement rows plus planned assignment target, observed submission org unit, AMDD property corroboration, selected Team, and managed-team relation. | Keep as campaign movement projection candidate; do not treat as a ledger, balance, closeout, or final custody policy. |
| `supply_work.supply_campaign_team_movement_product_quantity_projection` | `candidate` | `domain_projection_candidate` | Product-aware AMDD campaign receipt/return quantity projection from observed detail rows, campaign movement authority context, and the product bridge. | Current product path output for AMDD campaign movement rows; reconcile embedded observed extraction before inventory/ledger. Do not treat as a ledger, stock balance, campaign closeout, custody policy, completeness surface, or BI mart. |
| `supply_work.supply_amdd_campaign_observed_detail` | `candidate` | `domain_projection_candidate` | AMDD campaign detail-grain projection for the five active supply lanes, consuming AMDD reference statuses and the product bridge readiness status. | Current AMDD observed/reference/product-readiness candidate. It carries issue statuses and warning gates forward as visible rows; do not treat as an inventory ledger, stock balance, custody policy, closeout, completeness surface, BI mart, generic campaign contract, or heavy audit surface. |
| `supply_work.supply_amdd_campaign_observed_submission_status` | `candidate` | `domain_projection_candidate` | AMDD campaign submission-grain companion surface for active submissions, including no-detail submissions and aggregated detail/product readiness statuses. | Current AMDD no-detail/status companion. Use it to keep no-detail submissions visible without faking detail rows; do not treat as completeness, inventory, closeout, BI, or detailed row-review audit. |
| `supply_work.supply_amdd_inventory_accountability_handoff` | `candidate` | `inventory_ledger_candidate` | AMDD-only inventory/accountability handoff carrying detail rows and no-detail status rows from current AMDD observed/status surfaces with holder sides, signs, readiness, warnings, and issue visibility. | Current AMDD inventory/accountability handoff; not final stock balance, selected stocktake policy, closeout reconciliation, routine adjustment, completeness, BI, or generic campaign work. |
| `supply_work.supply_amdd_stocktake_snapshot_selection` | `candidate` | `inventory_ledger_candidate` | Selected AMDD stocktake snapshots at stocktake holder role + holder + product + base-unit grain, built from the checked AMDD inventory/accountability handoff under the accepted AMDD stocktake selection contract. | Current AMDD selected-stocktake candidate for later reconciliation. It is not final stock balance, closeout reconciliation, routine monthly selection, inferred consumption, completeness, BI, or a generic campaign model. |
| `supply_work.supply_amdd_stocktake_snapshot_selection_source` | `candidate` | `inventory_ledger_candidate` | Submission-level AMDD stocktake source evidence for selected and non-selected submissions behind `supply_amdd_stocktake_snapshot_selection`. | Keep as the source-evidence companion for selected AMDD stocktake snapshots. It preserves competing/non-selected evidence and warnings; do not treat it as the selected snapshot surface, final balance, completeness, BI, or heavy row-level audit. |
| `supply_work.supply_amdd_reconciliation_accountability_candidate` | `candidate` | `inventory_ledger_candidate` | AMDD reconciliation/accountability candidate at activity + lane + holder role + holder + product + base-unit aggregate grain, built from the checked AMDD handoff and selected stocktake surfaces. | Current AMDD lane/holder/product aggregate candidate. It is not a detail-grain copy, final closeout, routine adjustment, AMDD/routine interface, BI, completeness, product bridge work, or parked middle-chain resolution. |
| `supply_work.supply_hf_reporting_observed_overlay` | `candidate` | `downstream_contract_candidate` | HF stocktake observed-participation support for the completeness candidate. | Useful downstream monitoring semantics; not an input to the current product/inventory lower-layer path. Extract or refactor findings only during the inventory/ledger handoff. |
| `supply_work.supply_hf_reporting_completeness_month_mvp` | `candidate` | `downstream_contract_candidate` | Current monitoring completeness output for 2026-01 onward. | Useful downstream monitoring semantics; not an input to the current product/inventory lower-layer path. Extract or refactor findings only during the inventory/ledger handoff. |
| `supply_work.supply_routine_stock_event_fact_canonical` | `removal_bound` | `removal_bound` | Old routine observed-work name overclaimed fact/canonical meaning. Replaced by `supply_routine_stock_movement_observed_detail`. | Drop if present; do not recreate. |
| `supply_work.routine_stock_canonical_value_projection_stage` | `removal_bound` | `removal_bound` | Old persistent support-stage name. The current observed-detail build uses an unshared temporary observed-value stage. | Drop if present; do not recreate. |
| `supply_work.supply_regular_assignment_roster` | `removal_bound` | `removal_bound` | Old regular-supply assignment enrichment table. Active observed stock work now reads assignment scope from `ref_core.relationship`. | Dropped from `datarun_meta`; do not recreate or use as validation/comparison input. |
| `supply_work.supply_regular_stock_canonical_value_projection` | `removal_bound` | `removal_bound` | Old persistent support table. The active routine observed-work build now uses a temporary projection stage. | Absent from `datarun_meta`; do not recreate. |
| `supply_work.supply_regular_stock_event_fact_canonical_trial` | `removal_bound` | `removal_bound` | Old regular-named trial. Replaced by `supply_routine_stock_movement_observed_detail`. | Absent from `datarun_meta`; do not recreate. |
| `supply_work.supply_regular_stock_event_fact` | `removal_bound` | `removal_bound` | Legacy JSON-backed observed stock fact. | Dropped from `datarun_meta`; do not recreate. |
| `supply_work.supply_routine_mu_authority_input` | `removal_bound` | `removal_bound` | Old combined routine authority input. Its target-HF, source-MU, and target-HF route/group responsibilities have moved to `ref_core.target_list` and `ref_core.relationship`. | Dropped from `datarun_meta`; do not recreate or use as validation/comparison input. |
| `supply_work.supply_routine_ledger_join_trial_canonical` | `removal_bound` | `removal_bound` | Old stock movement join-trial name. Replaced by `supply_routine_stock_movement_authority_projection`. | Absent from `datarun_meta`; do not recreate. |
| `supply_work.supply_routine_ledger_join_trial` | `removal_bound` | `removal_bound` | Legacy join over JSON-backed stock fact. | Dropped from `datarun_meta`; do not recreate. |
| `supply_work.supply_routine_hf_bridge_review` | `removal_bound` | `removal_bound` | Decision gate, not a runtime/reference surface. | Dropped from `datarun_meta`; use `ref_core.identifier_bridge`/exception paths for future bridge decisions. |
| `supply_work.supply_hf_reporting_scope_input` | `removal_bound` | `removal_bound` | Replaced by `ref_core.target_list` for the HF stocktake reporting target-list question. | Absent from `datarun_meta`; do not recreate. |
| `supply_work.supply_facility_commodity_period_fact` | `removal_bound` | `removal_bound` | Downstream mart, not an upstream/reference candidate. | Dropped from `datarun_meta`; rebuild later only from accepted durable surfaces. |
| `supply_work.supply_stocktake_completeness_fact` | `removal_bound` | `removal_bound` | Overlaps with a downstream contract candidate and is not a separate candidate. | Dropped from `datarun_meta`; rebuild later only from accepted durable surfaces. |

Supply stop conditions:

- If new work requires recreating `supply_routine_hf_bridge_review`, the
  identifier-bridge path is incomplete.
- If new work requires recreating `supply_routine_mu_authority_input`, the
  routine receipt authority split failed and must be fixed in `ref_core`.
- If new work requires recreating `supply_regular_assignment_roster`, the
  assignment-scope split failed and must be fixed in `ref_core.relationship`.
- If `supply_facility_commodity_period_fact` or
  `supply_stocktake_completeness_fact` is needed by new work before `ref_core`,
  the domain-output migration path is incomplete.
- If new work requires recreating `supply_routine_stock_event_fact_canonical`,
  `routine_stock_canonical_value_projection_stage`,
  `supply_regular_stock_canonical_value_projection`, or
  `supply_regular_stock_event_fact_canonical_trial`, the routine
  observed-work closure failed and must be fixed before building downstream
  surfaces.

Current supply reconciliation notes:

- Routine assignment-scope enrichment is no longer carried by
  `supply_routine_stock_movement_observed_detail`; it is read through
  `supply_routine_stock_movement_authority_projection`.
- `supply_campaign_team_movement_authority_projection` and
  `supply_campaign_team_movement_product_quantity_projection` currently read
  platform source rows directly while building projections. They remain checked
  domain candidates, but the current AMDD-wide observed/reference/product
  readiness path is `supply_amdd_campaign_observed_detail` plus
  `supply_amdd_campaign_observed_submission_status`.
- Reusable DataRun activity/template mechanics and declared semantic-role rows
  now live in `ref_core.activity_template_scope`,
  `ref_core.activity_semantic_role`, and
  `ref_core.activity_template_semantic_role`. Future AMDD downstream cleanup
  should consume those role/status rows where practical instead of re-declaring
  activity/template scope in each supply script.
- The routine-only inventory/ledger handoff contract is accepted.
  `supply_routine_stocktake_snapshot_selection` and
  `supply_routine_inventory_movement_handoff` are checked inventory-path
  candidates under it. `supply_routine_inventory_period_inference` is the
  checked closed-consecutive inferred/apparent consumption candidate under the
  same contract.
- The AMDD inventory/accountability handoff contract is accepted.
  `supply_amdd_inventory_accountability_handoff` is the checked AMDD inventory
  handoff under it. It carries warnings, product/reference issues, and
  no-detail submissions visibly and does not select stocktake snapshots or
  perform reconciliation.
- The AMDD stocktake snapshot selection contract is accepted.
  `supply_amdd_stocktake_snapshot_selection` is the checked selected snapshot
  candidate under it, with `supply_amdd_stocktake_snapshot_selection_source`
  retaining selected and non-selected submission-level evidence. These surfaces
  do not perform reconciliation/accountability aggregation or final closeout.
- The AMDD reconciliation/accountability candidate contract is accepted.
  `supply_amdd_reconciliation_accountability_candidate` is the checked
  lane/holder/product aggregate candidate under it. It aggregates accepted
  AMDD components and selected snapshots; it does not perform routine
  adjustment or the future AMDD/routine negative-inventory interface.

## ICCM Work

| object | disposition | surface lane | reason | next action |
| --- | --- | --- | --- | --- |
| `iccm_work.iccm_chv_scope_input` | `candidate` | `reference_candidate` | Current CHV identity and assigned org-unit/village scope candidate. | Collapse into team-position, assignment-scope, and CHV assigned-scope relationship views. |
| `iccm_work.iccm_tfc_chv_authority_input` | `candidate` | `reference_candidate` | Current TFC target responsibility candidate. | Collapse into TFC/CHV relationship view. |
| `iccm_work.iccm_chv_admin_district_input` | `candidate` | `reference_candidate` | Candidate CHV durable admin-district input from legacy/code-prefix rule. | Collapse into admin relationship/bridge view. |
| `iccm_work.iccm_observed_participation` | `candidate` | `observed_work_candidate` | Current ICCM observed-participation candidate from active platform submissions, events, and `tall_canonical`; source-faithful and without joined reference context. | Check as the base observed input before building context projection or service metrics. |
| `iccm_work.iccm_observed_participation_context` | `candidate` | `domain_projection_candidate` | Current ICCM context projection over observed participation plus checked CHV scope, TFC responsibility, and admin-district candidates. | Use as the checked context input for service metric profiling; do not treat as a service metric, completeness surface, denominator, or BI mart. |
| `iccm_work.iccm_service_metric_period` | `candidate` | `service_metric_candidate` | Current ICCM direct CHV service metric period candidate for awareness and case-register values only, built from observed participation context and `tall_canonical`; TFC responsibility is context only. | Use for direct CHV service-volume dashboard inputs; do not use for TFC monthly values, stock, completeness/readiness, denominators, or removed `chv_*` path revival. |
| `iccm_work.iccm_tfc_monthly_support_metric_period` | `candidate` | `support_reconciliation_candidate` | Current ICCM TFC-reported monthly support metric candidate, built from observed participation context and `tall_canonical`; target CHV and TFC context are filterable. | Use for TFC-reported support/reconciliation dashboard inputs; do not treat as direct CHV service truth, completeness/readiness, stock ledger/custody, denominator, or removed `chv_*` path revival. |
| `iccm_work.iccm_chv_tfc_monthly_service_comparison` | `candidate` | `support_reconciliation_candidate` | Current ICCM CHV/month source-comparison candidate between direct CHV service rollups and TFC-reported monthly support values. | Use for source comparison/QA and management reconciliation; do not treat as a single source of truth, completeness/readiness, generated target-list reporting surface, stock ledger/custody, denominator, or BI mart. |
| `iccm_work.iccm_scope_quality_summary` | `candidate` | `downstream_contract_candidate` | Current ICCM CHV/month reporting visibility candidate over current CHV scope, TFC target responsibility, admin context, and observed source presence. | Use for management visibility into no-source rows and missing TFC responsibility by TFC/district; do not treat as final completeness/readiness, official due calendar, stock ledger/custody, denominator, or BI mart. |
| `iccm_work.iccm_observed_work_overlay` | `candidate` | `observed_work_candidate` | Transitional observed-work overlay from active events and `tall_canonical` with joined CHV scope, TFC authority, and admin-district context. | Keep only as checked evidence while replacing it with observed participation plus context projection. |
| `iccm_work.chv_assignment_roster` | `removal_bound` | `removal_bound` | Pre-contract roster replaced by `iccm_chv_scope_input`. | Dropped from `datarun_meta`; do not recreate. |
| `iccm_work.chv_submitted_work_fact` | `removal_bound` | `removal_bound` | Pre-contract observed-work table built from old path. | Dropped from `datarun_meta`; rebuild later only from accepted observed-work overlay if needed. |
| `iccm_work.chv_service_volume_month_fact` | `removal_bound` | `removal_bound` | Downstream mart on old fact chain. | Dropped from `datarun_meta`; rebuild later only from accepted downstream contract. |
| `iccm_work.chv_stock_pressure_month_fact` | `removal_bound` | `removal_bound` | Downstream mart on old fact chain. | Dropped from `datarun_meta`; rebuild later only from accepted downstream contract. |
| `iccm_work.chv_reporting_readiness_month_fact` | `removal_bound` | `removal_bound` | Old readiness/completeness surface with mixed concerns. | Dropped from `datarun_meta`; rebuild later only after target-list and observed-participation semantics are accepted. |
| `iccm_work.chv_supervision_visit_fact` | `removal_bound` | `removal_bound` | Pre-contract support fact. | Dropped from `datarun_meta`; rebuild later only as a separate observed/target slice if needed. |
| `iccm_work.chv_monthly_tfc_support_fact` | `removal_bound` | `removal_bound` | Pre-contract TFC support fact. | Dropped from `datarun_meta`; rebuild later only from accepted TFC/CHV target relationship and observed-participation surfaces if needed. |
| `iccm_work.chv_hf_catchment_support_slice` | `removal_bound` | `removal_bound` | Pre-contract catchment/HF support slice. | Dropped from `datarun_meta`; rebuild later only after a village/catchment/HF relationship contract is accepted. |
| `iccm_work.chv_admin_context` | `removal_bound` | `removal_bound` | Pre-contract joined admin context. | Dropped from `datarun_meta`; rebuild later only as a profile view after relationships are accepted. |

ICCM stop conditions:

- If any new ICCM work needs a `chv_*` removal-bound table, the candidate
  path is incomplete.
- If the current dashboard still needs `chv_*` tables, that is a migration gap,
  not a reason to promote those tables.
- `scripts/iccm/26_profile_iccm_tfc_chv_reference_slice.sql` now checks that
  removal-bound `chv_*` objects are absent instead of querying them.

Current ICCM reconciliation notes:

- `iccm_observed_work_overlay` currently joins `iccm_chv_scope_input`,
  `iccm_tfc_chv_authority_input`, and `iccm_chv_admin_district_input`. Those
  joins are checked stress-test evidence, but they belong behind reference/projection
  boundaries for a durable observed-extraction contract.
- `iccm_observed_participation` is the current split target for base observed
  extraction. It must remain source-faithful and must not absorb CHV scope, TFC
  responsibility, admin district, completeness, denominator, or BI metric
  meaning.
- `iccm_observed_participation_context` is a context projection over the split
  observed surface. It preserves observed participation grain and statuses while
  adding checked reference context. It is not a service metric fact or BI mart.
- `iccm_service_metric_period` is the checked current-path service metric
  candidate for direct CHV awareness and case-register values. It excludes TFC
  monthly report values, stock, completeness/readiness, denominators, and the
  removed `chv_*` path.
- `iccm_tfc_monthly_support_metric_period` is the checked current-path
  support/reconciliation candidate for TFC-reported monthly values. It stays
  separate from direct CHV service metrics and is suitable for QA/comparison
  work only when labelled by source role.
- `iccm_chv_tfc_monthly_service_comparison` is the checked current-path
  CHV/month source-comparison candidate. It preserves direct CHV and
  TFC-reported values side by side, exposes source-presence states, and does
  not generate target-list rows for CHVs with neither source.
- `iccm_scope_quality_summary` is the checked current-path CHV/month reporting
  visibility candidate. It generates no-source rows from current CHV scope,
  TFC target responsibility, observed-source keys, and observed months from the
  comparison surface; it is not final reporting completeness/readiness.
- The direct CHV and TFC monthly activities should remain lanes carried by
  `activity_uid`, `template_uid`, `observed_lane`, and `work_type` columns, not
  reasons to create one observed table per activity.

## Current Direction

Latest DB check result:

- unclassified live work-schema objects: 0
- candidate objects: 26, total size approximately 285 MB
- candidate surface lanes: 6 reference, 3 observed work, 7 domain projection, 4
  inventory/ledger, 3 downstream contract, 1 service metric, 2
  support/reconciliation
- live removal-bound objects: 0
- database view dependencies on removal-bound objects: 0

All registered supply and ICCM removal-bound objects are absent from
`datarun_meta` after the non-cascading cleanup scripts. They remain listed as
`removal_bound` so they cannot re-enter as active surfaces.

Do not add more work-schema objects without an explicit slice boundary and
disposition update. The cross-domain reconciliation note is
[LAYER_SURFACE_RECONCILIATION_2026-07-03.md](/home/hamza/datarun_analytics/scripts/upstream/LAYER_SURFACE_RECONCILIATION_2026-07-03.md).
`ref_core.target_list` and `ref_core.relationship` now cover
the routine receipt target-HF, source-MU, and target-HF route/group authority
questions, plus routine assignment-scope evidence now carried by the routine
authority projection. The AMDD campaign team movement authority and product
quantity projections are narrow domain projection candidates used to
pressure-test the campaign boundary before any generic `ref_core` promotion.
Before inventory/ledger work, reconcile observed extraction, authority
projection, product quantity, and naming boundaries.
