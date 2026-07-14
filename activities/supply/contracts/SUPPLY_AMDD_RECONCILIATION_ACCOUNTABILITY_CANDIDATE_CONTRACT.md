# Supply AMDD Reconciliation Accountability Candidate Contract

Date: 2026-07-12

Status: accepted on 2026-07-12 after anti-duplication review. Task35 build SQL
may be drafted from this contract.

## Purpose

This contract defines the first AMDD reconciliation/accountability candidate
after the accepted AMDD inventory/accountability handoff and selected
stocktake snapshot surfaces.

It answers this narrow question:

```text
How may accepted AMDD movement effects and selected AMDD stocktake snapshots be
compared without turning warnings, missing chain lanes, or routine inventory
context into hidden assumptions?
```

It does not define final stock balance truth, patient consumption, campaign
closeout certification, routine adjustment, routine negative-inventory fixes,
BI metrics, completeness, heavy row-level audit, product bridge changes, or
generic campaign rules.

## Accepted Inputs

Task35 may consume only:

```text
supply_work.supply_amdd_inventory_accountability_handoff
supply_work.supply_amdd_stocktake_snapshot_selection
supply_work.supply_amdd_stocktake_snapshot_selection_source
```

The inventory/accountability handoff is the accepted source for movement
effects, holder sides, product/base-unit readiness, no-detail status rows, and
issue visibility.

The selected stocktake surface is the accepted source for one accountable
stock-on-hand snapshot per:

```text
stocktake_holder_role + stocktake_holder_uid + product_key + base_unit_key
```

The selected stocktake source table is source evidence. It may be consumed for
warning/status columns and source lineage, not to override the selected
snapshot.

Task35 must not consume:

- raw `public.events`, `public.tall_canonical`, pivot facts, or submission JSON;
- routine inventory, routine stocktake, or routine inferred-consumption
  surfaces;
- parked AMDD 49-52/50/51 surfaces as active inputs;
- `supply_work.supply_campaign_team_movement_authority_projection` or
  `supply_work.supply_campaign_team_movement_product_quantity_projection`;
- parked `disbursement_invoice_903`, `inbound_receipt_902`, or
  `stock_transfer_905` rows as resolved stock effects;
- `wh_stocktake_hf_901`;
- archived, removal-bound, completeness, or BI surfaces.

## Active Surface Purpose Map

Task35 exists only if it produces a different grain and purpose from the
current active surfaces.

| surface | purpose | Task35 relationship |
| --- | --- | --- |
| `supply_amdd_campaign_observed_detail` | Source-faithful observed detail with reference and product readiness status. | Upstream input only through the handoff; do not duplicate it. |
| `supply_amdd_campaign_observed_submission_status` | Submission-level visibility for active submissions, including no-detail submissions. | Upstream status input only through the handoff; do not turn no-detail into zeros. |
| `supply_amdd_inventory_accountability_handoff` | Detail/status rows reclassified into inventory row types, holder sides, signs, and readiness. | Component source for Task35 aggregations. |
| `supply_amdd_stocktake_snapshot_selection` | One selected stocktake snapshot per holder role, holder, product, and base unit. | Snapshot source for Task35 calculations. |
| `supply_amdd_stocktake_snapshot_selection_source` | Selected and non-selected submission-level stocktake evidence. | Warning/source evidence only; not a second calculation snapshot. |

Task35 must not persist another detail-grain copy of the handoff with a few
extra columns. If the proposed build cannot aggregate to the required
lane/holder/product grain, stop and revise the contract instead of creating
another near-duplicate table.

## Output Standing

The first Task35 build must create:

```text
supply_work.supply_amdd_reconciliation_accountability_candidate
```

This table is a candidate comparison surface. It is not a ledger, not final
closeout, and not a routine adjustment table.

Required grain:

```text
activity_uid
reconciliation_lane
accountability_holder_role
accountability_holder_uid
product_key
base_unit_key
```

`reconciliation_lane` must be one of:

| lane | purpose |
| --- | --- |
| `target_holder_visit_stock_context` | Carry AMDD target-holder receipts, damaged/expired side evidence, and selected on-arrival target-holder stocktake context. |
| `distribution_team_accountability_comparison` | Compare stock issued to a selected distribution team, stock returned by that team, and target-holder receipt quantities submitted by that team. |
| `store_point_component_status` | Carry store-point issue, return, and selected store-point snapshot components without pretending final store closeout is solved. |

The output row count must be driven by distinct lane/holder/product/base-unit
groups, not by event/detail/submission rows. Detail lineage may be carried as
counts and key arrays only.

## Target-Holder Visit Stock Context

This lane is keyed by:

```text
activity_uid
target holder org-unit uid
product_key
base_unit_key
```

Accepted components:

| component | source |
| --- | --- |
| `target_receipt_quantity` | Sum ready `target_holder_receipt_movement` rows by `effect_holder_uid`. |
| `damaged_expired_removed_quantity` | Absolute value of ready `target_holder_damaged_expired_removal` rows by `effect_holder_uid`; side evidence, excluded from current consumable arithmetic. |
| `selected_target_on_arrival_snapshot_quantity` | Selected on-arrival/current consumable stock context where `stocktake_holder_role = 'target_holder'`. |

Accepted arithmetic:

```text
target_visit_available_quantity =
  selected_target_on_arrival_snapshot_quantity + target_receipt_quantity
```

`target_visit_available_quantity` is a visit-context arithmetic helper only.
It treats the selected target-holder stocktake as stock observed on arrival
during the campaign visit, then adds the current campaign receipt quantity.
It is not source-reported patient consumption, final loss, final closeout, or
proof that no opening/routine stock existed at the holder.

`hf_return_904` damaged/expired removals are carried beside this lane because
they are target-holder evidence, but they are not subtracted from current
consumable visit stock. The current domain interpretation is that these rows
usually describe corrupted/expired balances from older campaign stock that are
not part of the current consumable stocktake population.

If a component is absent, preserve the row when any accepted component exists
and set component-status flags. Missing movement or missing snapshot must not
be silently rewritten as proof of zero real-world stock movement.

## Distribution-Team Accountability Comparison

This lane is keyed by:

```text
activity_uid
selected distribution team uid
product_key
base_unit_key
```

Accepted components:

| component | source |
| --- | --- |
| `issued_to_team_quantity` | Sum ready `store_team_issue_movement` rows where the selected team is the destination holder. |
| `returned_from_team_quantity` | Sum ready `store_team_return_movement` rows where the selected team is the source holder. |
| `target_receipt_submitted_by_team_quantity` | Sum ready `target_holder_receipt_movement` rows by `submitting_team_uid`. |

Accepted arithmetic:

```text
team_accountability_difference_quantity =
  issued_to_team_quantity
  - returned_from_team_quantity
  - target_receipt_submitted_by_team_quantity
```

This is an accountability comparison, not a custody-source assertion for the
target-holder receipt row. The handoff contract says target-holder receipt
rows assert an effect on the target holder only; Task35 may use
`submitting_team_uid` as responsible-team evidence for comparison, but must not
rewrite the target-holder receipt as a team-to-HF ledger edge.

Damaged/expired removals from `hf_return_904` are target-holder removals to a
damaged/expired sink. They are not distribution-team returns and must not be
used to reduce `issued_to_team_quantity`.

## Store-Point Component Status

This lane is keyed by:

```text
activity_uid
store-point org-unit uid
product_key
base_unit_key
```

Accepted components:

| component | source |
| --- | --- |
| `issued_from_store_quantity` | Sum ready `store_team_issue_movement` rows where the store point is the source holder. |
| `returned_to_store_quantity` | Sum ready `store_team_return_movement` rows where the store point is the destination holder. |
| `selected_store_snapshot_quantity` | Selected snapshot where `stocktake_holder_role = 'store_point'`. |

Store-point final closeout is not accepted in Task35 because opening stock,
inbound, disbursement invoice, stock transfer, and other middle-chain inputs
are not accepted stock effects yet.

Task35 must calculate:

```text
store_net_team_outflow_quantity =
  issued_from_store_quantity - returned_to_store_quantity
```

Task35 must not calculate a final store-point balance gap unless a later
contract accepts opening/inbound/transfer components.

## Competing Snapshot Semantics

Competing submissions mean more than one eligible submission-level stocktake
exists for the same selected snapshot grain:

```text
stocktake_holder_role + stocktake_holder_uid + product_key + base_unit_key
```

They are competing only for which submission is the selected stock-on-hand
snapshot used by Task35. They are not hopeless rows, not zero rows, not
deletions, and not evidence that the holder/product cannot be reconciled.

Task35 must:

- use `supply_amdd_stocktake_snapshot_selection` for the calculation snapshot;
- carry `snapshot_selection_status`, `selection_warning_reasons`,
  `competing_submission_count`, and `non_selected_submission_count`;
- keep non-selected submissions auditable through
  `supply_amdd_stocktake_snapshot_selection_source`;
- treat `selected_with_warning` as calculation-eligible unless a later
  accepted contract makes a specific warning gate blocking.

Task35 must not choose a different stocktake submission because reconciliation
looks better or worse. If evidence later proves that repeated stocktake
submissions are separate campaign visits/episodes that need separate
reconciliation, revise the stocktake selection contract and rerun Task34 and
Task35. Do not patch that meaning inside Task35.

## Warning And Issue Policy

Issues surface; they do not define the algorithm.

Rows with `inventory_effect_status in ('ready', 'ready_with_warning')` are
calculation-eligible for the component allowed by their row type. The warning
must remain visible.

Rows with these statuses are not calculation-ready, but must remain visible in
summary/status columns or checks:

- `reference_issue`;
- `product_issue`;
- `status_only_no_detail`;
- future unknown statuses.

Direct-HF movement aliases `MRDT`, `DRDT`, `PMQ`, and `DRDT25` remain product
issue rows and must not enter stock-effect calculations until the product/unit
gate is accepted.

The former AMDD stocktake RDT/PMQ unit gate is closed in the product bridge.
Current selected stocktake RDT and PMQ balances are calculation-eligible at
multiplier `1`. If future evidence proves a different pack/kit stocktake source
context, patch the owning product bridge/source-context rule and rerun
downstream surfaces.

No-detail submissions are status-only. They must not become zero quantities,
missing-visit proof, or row exclusions.

## Routine Negative Interface Boundary

Routine negative inferred/apparent consumption remains planned, but it is not
Task35.

The later AMDD/routine interface may compare:

```text
supply_work.supply_routine_inventory_period_inference
```

negative rows against accepted AMDD HF-target evidence only after Task35 is
built and accepted.

The likely meeting grain is:

```text
routine target_hf_code / stock_org_unit_uid
product_key + base_unit_key
routine business_month or accepted campaign-overlap period
```

joined to AMDD target-holder rows by accepted HF/target holder identity,
product/base unit, and period overlap. That future interface may explain or
classify routine negative rows; it must not overwrite routine inferred values,
hide the negative QA flag, or imply every routine negative is campaign-related.

AMDD selected stocktakes may become explanatory evidence at that interface
only after the Task35 target-holder comparison is accepted. Do not use AMDD
stocktakes as routine beginning balances inside Task35.

## Component Status

The output must carry one `component_status` value per output row. Allowed
statuses:

| status | meaning |
| --- | --- |
| `context_ready` | Required context components for the lane are present and calculation-ready. |
| `context_ready_with_warning` | Required context components are present, but warnings or competing selected snapshots are visible. |
| `comparison_ready` | Required components for the lane are present and calculation-ready. |
| `comparison_ready_with_warning` | Required components are present, but warnings or competing selected snapshots are visible. |
| `component_only` | Components are useful, but the lane is not final closeout under this contract. |
| `missing_selected_snapshot` | Movement components exist but no selected snapshot exists for the holder/product. |
| `missing_movement_component` | Selected snapshot exists but one or more movement components are absent. |
| `issue_only` | Only issue/status rows exist for this holder/product. |

Statuses are routing and review labels. They must not delete source evidence or
silently block calculation-ready rows.

## Required Minimal Columns

The candidate output must carry at least:

- `amdd_reconciliation_accountability_key`
- `activity_uid`
- `reconciliation_lane`
- `accountability_holder_role`
- `accountability_holder_type`
- `accountability_holder_uid`
- `product_key`
- `product_family`
- `base_unit_key`
- component quantity columns for the lane
- lane comparison quantity when the lane has accepted arithmetic
- `component_status`
- `component_warning_reasons`
- selected snapshot key and selected submission UID when used
- selected snapshot status and warning reasons when used
- component row counts
- source handoff key arrays or source-count lineage
- build timestamp

The output must stay lean. Heavy row-level review belongs in a later QA/audit
surface if needed.

## Required Checks For The Future Build

The Task35 check must prove:

1. output keys are unique;
2. output grain is unique by activity, lane, holder role, holder UID, product,
   and base unit;
3. only accepted Task33 and Task34 surfaces are consumed;
4. calculation-ready movement rows from the handoff are conserved in exactly
   the lane components allowed by this contract;
5. selected stocktake snapshots are joined only by matching holder role,
   holder UID, product, and base unit;
6. non-selected stocktake submissions are not used as calculation snapshots;
7. selected-with-warning snapshots remain calculation-eligible and visibly
   flagged;
8. direct-HF product issue rows remain visible and outside calculation;
9. reference issue and no-detail status rows remain visible in checks/status;
10. parked invoice, inbound, and transfer templates are not treated as zero or
    resolved stock effects;
11. store-point rows are labeled `component_only` unless a later accepted
    contract adds opening/inbound/transfer components;
12. no AMDD/routine interface or routine adjustment is performed.
13. the output is aggregated to the required lane/holder/product grain and is not a
    detail-grain copy of `supply_amdd_inventory_accountability_handoff`.

Checks should assert contract invariants, not exact historical row counts.

## Stop Points

Stop and ask for review before build SQL if Task35 would need to:

- use non-selected stocktake submissions as calculation snapshots;
- treat repeated target-holder stocktakes as separate visits or episodes;
- classify `target_visit_available_quantity` as patient consumption, final
  loss, or closing balance;
- calculate final store-point closeout without opening/inbound/transfer
  components;
- include Direct-HF alias product issue rows in stock-effect calculations;
- consume parked middle-chain templates as accepted stock effects;
- use routine stocktake or routine inferred consumption as an AMDD input;
- treat no-detail submissions as zero quantities;
- hide issue rows instead of carrying them as status.

## Accepted Decisions Carried Forward

- `hf_receipt_902` is inbound stock to the campaign target holder when ready.
- `hf_return_904` is damaged/expired removal from the campaign target holder,
  not a warehouse return.
- `wh_stocktake_901` selected snapshots are accepted through Task34.
- `wh_team_receipt_902` is a store point to selected distribution-team
  accountability movement edge when ready.
- `wh_team_returns_904` is a selected distribution-team to store-point
  accountability movement edge when ready.
- Competing stocktake submissions stay visible as source evidence; the
  selected snapshot is the Task35 calculation snapshot.
- Store-point final closeout is parked until opening/inbound/transfer
  components are accepted.
