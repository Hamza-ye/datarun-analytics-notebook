# Supply AMDD Inventory Accountability Handoff Contract

Date: 2026-07-09

Status: accepted. This document defines the AMDD-only handoff boundary before
any AMDD inventory/accountability build SQL is accepted.

## Purpose

This contract defines how the current AMDD observed/status candidate surfaces
may be consumed by later AMDD inventory, stock-accountability, snapshot, and
reconciliation work.

It does not create a database object. It does not define AMDD source
extraction, planned target lists, product bridge rows, final custody policy,
closeout reconciliation, BI outputs, routine adjustment, ICCM work, or generic
campaign rules.

The handoff answers this narrow question:

```text
Which current AMDD observed rows may be carried into an inventory/accountability
candidate, with what holder/accountability side, stock-effect status, warning
status, and source lineage?
```

## Accepted Inputs

The AMDD inventory/accountability handoff may consume only these current
surfaces:

- `supply_work.supply_amdd_campaign_observed_detail`
- `supply_work.supply_amdd_campaign_observed_submission_status`
- `supply_work.supply_product_unit_bridge`

The observed detail surface is the preferred source for detail-grain
stock-effect and stock-snapshot rows. The submission-status surface is required
for active submissions without detail rows and for submission-grain status
visibility.

The product bridge may be consumed only for product/base-unit status and
quantity already declared by the product/unit contract. This contract does not
add product rows or unit multipliers.

The handoff must not consume:

- routine inventory, routine stocktake, or routine inferred-consumption
  surfaces;
- `supply_work.supply_hf_reporting_completeness_month_mvp`;
- `supply_work.supply_campaign_team_movement_authority_projection` or
  `supply_work.supply_campaign_team_movement_product_quantity_projection`,
  unless a later revision explicitly reconciles those candidates with 53/54;
- parked HF-holder-only AMDD build/check outputs from 50/51;
- routine `wh_stocktake_hf_901` / `pivot.fact_wh_stocktake_hf_901` rows;
- parked `disbursement_invoice_903`, `inbound_receipt_902`, or
  `stock_transfer_905` rows as accepted chain effects;
- archived JSON-path facts, legacy marts, or removal-bound objects.

## Current Evidence Snapshot

These counts describe the current `datarun_meta` evidence used while accepting
this contract. They are evidence, not permanent thresholds.

| evidence | count |
| --- | ---: |
| AMDD active supply-lane submissions in 53/54 | 2,840 |
| AMDD observed detail rows in 53/54 | 17,542 |
| target-holder reference issue detail rows | 11 |
| active submissions without detail rows | 89 |
| accepted direct-HF product issue detail rows | 43 |
| active AMDD stocktake warning-gate rows | 0 |

Accepted detail payload by current source lane:

| source lane | detail rows | inventory/accountability standing |
| --- | ---: | --- |
| `hf_receipt_902` / `accepted_candidate` | 8,928 | inbound movement to target holder when product-ready. |
| `hf_return_904` / `accepted_candidate` | 293 | damaged/expired removal from target holder when product-ready. |
| `wh_stocktake_901` / `target_holder_snapshot` | 7,339 | target-holder stock-on-hand snapshot when product-ready. |
| `wh_stocktake_901` / `store_point_snapshot` | 238 | store-point stock-on-hand snapshot when product-ready. |
| `wh_team_receipt_902` / `store_point_template_assignment` | 536 | store point to selected distribution-team accountability movement candidate. |
| `wh_team_returns_904` / `store_point_template_assignment` | 197 | selected distribution-team to store-point accountability movement candidate. |

## Holder And Accountability Sides

AMDD inventory/accountability rows must not force every row into a single
routine-style target-HF holder column.

Use holder side columns that preserve the source lane meaning:

| side | meaning |
| --- | --- |
| `effect_holder_*` | single holder affected by a one-sided target-holder movement. |
| `snapshot_holder_*` | holder whose stock-on-hand balance is reported by stocktake. |
| `source_holder_*` | source side of a store/team accountability movement edge. |
| `destination_holder_*` | destination side of a store/team accountability movement edge. |

Supported holder types:

| holder type | meaning |
| --- | --- |
| `campaign_target_holder_org_unit` | AMDD HF or CHV target-holder org unit accepted by current reference status. |
| `store_point_org_unit` | AMDD store-point org unit accepted by current store/template context. |
| `selected_distribution_team` | selected Team value accepted by current selectable-team status. |
| `damaged_expired_sink` | non-warehouse sink for damaged/expired stock removed from a target holder. |
| `unknown_or_status_only` | row is carried for visibility but not eligible for stock-effect calculation. |

Target-holder receipt rows assert an effect on the target holder only. They do
not assert the upstream source holder for the stock delivered to that target
holder.

`team_managed_teams` remains selectable-access evidence. It is not stock
ownership or final custody by itself. In this contract, store/team movement
direction comes from the AMDD template role plus accepted store-template
assignment and selected Team evidence.

## Row Types

The handoff must classify each carried row into one of these row types:

| row type | source | stock/accountability meaning |
| --- | --- | --- |
| `target_holder_receipt_movement` | `hf_receipt_902` accepted detail | inbound stock effect for the target holder. |
| `target_holder_damaged_expired_removal` | `hf_return_904` accepted detail | negative stock effect from the target holder to damaged/expired sink; not a warehouse return. |
| `target_holder_stocktake_snapshot` | `wh_stocktake_901` / `target_holder_snapshot` detail | stock-on-hand snapshot for the target holder; not a movement. |
| `store_point_stocktake_snapshot` | `wh_stocktake_901` / `store_point_snapshot` detail | stock-on-hand snapshot for the store point; not a movement. |
| `store_team_issue_movement` | `wh_team_receipt_902` accepted detail | accountability movement edge from store point to selected distribution team. |
| `store_team_return_movement` | `wh_team_returns_904` accepted detail | accountability movement edge from selected distribution team to store point. |
| `reference_issue_detail` | detail row with non-accepted reference status | source-visible issue row; no stock effect. |
| `product_issue_detail` | accepted reference detail with product issue status | source-visible product issue row; no stock effect until product rule is accepted. |
| `submission_status_only` | active submission with no detail rows | submission-visible status row; no stock effect and no fake zero quantity. |

## Stock-Effect Semantics

Use these signs only for rows that are reference accepted and product-ready
under this contract.

| row type | effect holder | movement sign | quantity column |
| --- | --- | ---: | --- |
| `target_holder_receipt_movement` | campaign target holder | `1` | `base_unit_quantity` |
| `target_holder_damaged_expired_removal` | campaign target holder | `-1` | `base_unit_quantity` |
| `target_holder_stocktake_snapshot` | campaign target holder | null | `snapshot_base_unit_quantity` |
| `store_point_stocktake_snapshot` | store point | null | `snapshot_base_unit_quantity` |

Store/team movement rows are accountability edges. They should carry source and
destination holder sides rather than being collapsed into a single holder:

| row type | source side | destination side |
| --- | --- | --- |
| `store_team_issue_movement` | store point, sign `-1` | selected distribution team, sign `1` |
| `store_team_return_movement` | selected distribution team, sign `-1` | store point, sign `1` |

A later ledger-style surface may expand one edge row into separate signed
holder rows. This handoff should preserve the edge identity first.

Stocktake rows are stock-on-hand snapshots. They must not carry a positive or
negative movement sign.

`consumed_quantity_raw` is source-reported evidence only. No AMDD inventory,
accountability, or reconciliation calculation may depend on it until a later
contract declares its meaning.

## Product And Warning Eligibility

Rows are stock-effect or snapshot eligible when:

```text
reference_accepted_flag = true
and product_readiness_status in ('valid', 'valid_with_warning')
and base_unit_quantity is not null
```

`valid_with_warning` rows are eligible for the candidate handoff under this
contract if an upstream product/unit bridge deliberately emits them. The
warning must remain visible and must not be rewritten in this layer.

A later contract revision may make a specific warning gate blocking only with
explicit evidence and justification. If that happens, update the owning layer
and rerun downstream surfaces instead of adding defensive assumptions in
inventory code.

Current eligible-with-warning gate:

| gate | current handling |
| --- | --- |
| none active | AMDD stocktake `MRDT25`, `DRDT10`, and generic `PMQ` under `stocktake_balance` are accepted in the product bridge as multiplier `1`, not warning-gated. |

Current non-ready product issue:

| issue | handling |
| --- | --- |
| Direct-HF movement aliases `MRDT`, `DRDT`, `PMQ`, and `DRDT25` under `movement_quantity` | Carry as `product_issue_detail`; not stock-effect-ready until a lane-safe alias/unit rule is accepted or deliberately carried. |

Future product issues must stay visible as issue/status rows. They must not be
silently dropped from the AMDD inventory/accountability surface.

## Reference And No-Detail Policy

Rows with non-accepted reference status are not eligible for stock-effect or
snapshot calculation. They must remain visible as `reference_issue_detail` when
they have detail rows.

Active submissions without detail rows must remain visible at submission grain
as `submission_status_only`. A no-detail submission does not mean zero stock,
zero receipt, zero return, or no stocktake unless a later source contract
explicitly declares that meaning.

Current accepted reference statuses for calculation:

```text
accepted_candidate
target_holder_snapshot
store_point_snapshot
store_point_template_assignment
```

Current issue statuses stay visible but are not calculation-ready.

## Time And Window Policy

The first AMDD inventory/accountability handoff is campaign-accountability
evidence, not routine monthly inference.

The handoff should carry source and platform timing columns from 53/54, such
as:

- `source_business_date_text`;
- `submission_created_date`;
- `submission_last_modified_date`;
- `event_created_at`.

The first build must keep the raw source date value. It may add a parsed
`business_date` only as a helper column if the profile proves a safe parsing
rule. The parsed date must not drive routine monthly stocktake selection,
routine receipt windows, closed-consecutive period inference, or routine
consumption formulas.

Any selected stocktake snapshot policy for AMDD must be declared after this
handoff, before reconciliation/accountability context depends on selected
snapshots.

## Required Output Shape

The first build must create:

```text
supply_work.supply_amdd_inventory_accountability_handoff
```

This handoff table must include both detail-grain rows and
submission-status-only rows. The output key and `source_row_grain` must make
the distinction explicit. Do not split no-detail submissions into a companion
table for this first handoff unless this contract is deliberately revised.

Required minimal columns:

- `inventory_accountability_handoff_key`
- `source_row_grain`
- `inventory_row_type`
- `activity_uid`
- `template_uid`
- `template_code`
- `submission_uid`
- `event_id`
- `amdd_observed_detail_key`
- `amdd_observed_submission_key`
- `reference_consumption_status`
- `reference_accepted_flag`
- `product_readiness_status`
- `product_decision_gate_id`
- `inventory_effect_ready_flag`
- `inventory_effect_status`
- `effect_holder_type`
- `effect_holder_uid`
- `snapshot_holder_type`
- `snapshot_holder_uid`
- `source_holder_type`
- `source_holder_uid`
- `destination_holder_type`
- `destination_holder_uid`
- `movement_sign`
- `source_side_sign`
- `destination_side_sign`
- `movement_base_unit_quantity`
- `snapshot_base_unit_quantity`
- `source_category_value`
- `quantity_raw`
- `base_unit_quantity`
- `product_key`
- `product_family`
- `base_unit_key`
- `source_business_date_text`
- `submission_created_date`
- `submission_last_modified_date`
- `event_created_at`
- `source_surface`
- `source_status`

The handoff must stay lean. Detailed row-review fields belong in a separate
QA/audit surface if they grow beyond the minimal status needed to route rows.

## Check Requirements

The check script for the first build must prove:

1. output keys are unique;
2. every observed detail row is either carried as a handoff detail row or
   reported explicitly by the check;
3. every active no-detail submission is carried as status-only or reported
   explicitly by the check;
4. stock-effect-ready rows are exactly the rows allowed by reference and
   product readiness policy;
5. `hf_receipt_902` ready rows have positive target-holder movement sign;
6. `hf_return_904` ready rows have negative target-holder removal sign and are
   not labeled as warehouse returns;
7. stocktake rows carry snapshot quantity and no movement sign;
8. store/team movement rows preserve source and destination sides;
9. direct-HF alias product issue rows remain visible and not effect-ready;
10. active product/unit warning-gate rows remain visible if the product bridge
    emits any;
11. reference issue rows remain visible and not effect-ready;
12. no-detail submissions are not converted into zero detail quantities;
13. the build has no dependency on routine, parked AMDD 50/51, parked middle
    templates, archived, or removal-bound objects.

Checks should assert contract invariants, not exact historical row counts.

## Explicit Exclusions

This contract does not accept:

- final AMDD stock balance truth;
- selected AMDD stocktake snapshot policy;
- campaign closeout reconciliation;
- inferred or apparent consumption;
- routine negative-inventory adjustment;
- reporting completeness or denominator readiness;
- BI-facing metrics;
- parked invoice, inbound receipt, or transfer templates as stock effects;
- routine `wh_stocktake_hf_901` stocktake rows;
- product/unit changes for direct-HF aliases or stocktake pack/kit questions.

## Build Stop Points

Stop before accepting build SQL if any of these appear:

- the build needs a source extraction rule not already present in 53/54;
- observed submissions are being used to create planned scope;
- product bridge rows or unit multipliers need to be invented in inventory;
- no-detail submissions are being treated as zero quantities;
- issue rows disappear without a status output;
- routine monthly selection, routine inference, or routine adjustment leaks
  into AMDD;
- parked middle-chain templates are treated as resolved stock effects.

## Accepted Decisions

- `hf_receipt_902` is inbound stock to the campaign target holder when
  reference and product status are ready.
- `hf_return_904` is damaged/expired removal from the campaign target holder,
  not a warehouse return.
- `wh_stocktake_901` is a stock-on-hand snapshot, with holder side determined
  by `target_holder_snapshot` or `store_point_snapshot`.
- `wh_team_receipt_902` is a store point to selected distribution-team
  accountability movement edge when reference and product status are ready.
- `wh_team_returns_904` is a selected distribution-team to store-point
  accountability movement edge when reference and product status are ready.
- No-detail submissions are status-only unless a later source contract says
  otherwise.
- AMDD stocktake RDT/PMQ rows are currently product-ready with multiplier `1`
  in the product bridge. Future warning-gated rows, if deliberately introduced
  by the bridge, remain eligible with warning visibility.
- Direct-HF movement aliases are carried visibly but not stock-effect-ready
  until the alias/unit gate is accepted.
