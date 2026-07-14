# Task 35: AMDD Reconciliation Accountability Candidate

Date: 2026-07-12

Status: complete. Build and check passed against `datarun_meta`.

## Purpose

Build the first AMDD reconciliation/accountability candidate from the accepted
Task33 handoff and Task34 selected stocktake surfaces.

The build/check scripts are:

```text
activities/supply/scripts/61_build_supply_amdd_reconciliation_accountability_candidate.sql
activities/supply/scripts/62_check_supply_amdd_reconciliation_accountability_candidate.sql
```

Persistent output:

```text
supply_work.supply_amdd_reconciliation_accountability_candidate
```

## Contract Boundary

The build consumes only:

```text
supply_work.supply_amdd_inventory_accountability_handoff
supply_work.supply_amdd_stocktake_snapshot_selection
```

The selected stocktake source companion remains source evidence behind Task34;
Task35 does not use non-selected snapshots as calculation snapshots.

The output is aggregate lane/holder/product grain:

```text
activity_uid
reconciliation_lane
accountability_holder_role
accountability_holder_uid
product_key
base_unit_key
```

It is not a detail-row copy of the handoff, final closeout truth, routine
adjustment, AMDD/routine interface, BI, completeness, product bridge work, or
parked middle-chain movement semantics.

## Target Visit Interpretation

Target-holder `wh_stocktake_901` is interpreted as on-arrival/current
consumable stock context for the campaign visit, not as closing stock after
`hf_receipt_902`.

The source evidence supports that interpretation: `6,635` of `7,110` selected
target-holder stocktake holder/product groups had a same holder/product/team
and same date receipt. `416` had no target receipt at the same holder/product,
`56` had the same holder/product/team with a different date, and `3` had only
same holder/product receipt evidence.

`hf_return_904` remains visible as damaged/expired side evidence, but is not
subtracted from current consumable visit stock in this lane. The current domain
interpretation is that those rows mostly describe corrupted or expired balances
from older campaign stock, outside the stocktake population.

## Output Standing

The build created `9,927` rows.

| lane | status | rows | holders | products |
| --- | --- | ---: | ---: | ---: |
| `distribution_team_accountability_comparison` | `comparison_ready` | 479 | 65 | 9 |
| `distribution_team_accountability_comparison` | `missing_movement_component` | 199 | 40 | 9 |
| `store_point_component_status` | `component_only` | 173 | 22 | 9 |
| `target_holder_visit_stock_context` | `context_ready` | 5,082 | 1,052 | 9 |
| `target_holder_visit_stock_context` | `context_ready_with_warning` | 1,612 | 1,001 | 9 |
| `target_holder_visit_stock_context` | `missing_movement_component` | 416 | 233 | 9 |
| `target_holder_visit_stock_context` | `missing_selected_snapshot` | 1,966 | 572 | 9 |

Quantity summaries from the check:

| lane | quantity summary |
| --- | ---: |
| target-holder visit available quantity sum | 1,316,831 |
| distribution-team accountability difference sum | -642,319 |
| store net team outflow quantity sum | 733,274 |

These are arithmetic/context candidate quantities only. They are not final
loss, patient consumption, closeout certification, or routine adjustment.

## Component Conservation

The check proved all accepted components are conserved:

| component | source rows | output rows | source quantity | output quantity |
| --- | ---: | ---: | ---: | ---: |
| `damaged_expired_removal` | 292 | 292 | 1,972 | 1,972 |
| `issued_from_store` | 536 | 536 | 750,456 | 750,456 |
| `issued_to_team` | 536 | 536 | 750,456 | 750,456 |
| `returned_from_team` | 197 | 197 | 17,182 | 17,182 |
| `returned_to_store` | 197 | 197 | 17,182 | 17,182 |
| `store_selected_snapshot` | 132 | 132 | 26,860 | 26,860 |
| `target_receipt_by_team` | 8,886 | 8,886 | 1,509,797 | 1,509,797 |
| `target_receipt_to_target` | 8,886 | 8,886 | 1,509,797 | 1,509,797 |
| `target_selected_snapshot` | 7,110 | 7,110 | 51,907 | 51,907 |

Some rows intentionally appear in more than one lane. For example, target
receipts are used both as target-holder visit stock context and as
responsible-team delivered quantities. That is accepted lane reuse, not a
duplicated output grain.

## Visible Review Classes

The check passed with no error findings.

Review-only findings remained visible:

| finding | rows | handling |
| --- | ---: | --- |
| `candidate_rows_with_warnings` | 4,366 | Warnings remain visible; calculation-ready rows are not dropped. |
| `product_issue_rows_outside_calculation` | 43 | Direct-HF product issue rows remain in the handoff and outside Task35 calculations. |
| `reference_issue_rows_outside_calculation` | 11 | Reference issue rows remain in the handoff and outside Task35 calculations. |
| `status_only_no_detail_rows_outside_calculation` | 89 | No-detail submissions remain status-only and outside Task35 calculations. |

## Check Result

The check proves:

- Task35 key and lane/holder/product grain are unique;
- rows match the distinct aggregate lane/holder/product/base-unit groups from
  accepted inputs;
- component row counts and quantities conserve accepted source components;
- accepted arithmetic matches the contract;
- source handoff keys point only to ready accepted calculation components;
- selected snapshot keys come from the Task34 selected snapshot surface;
- selected-with-warning snapshots and ready-with-warning component rows remain
  visible;
- store-point rows remain `component_only`;
- routine-interface columns do not leak into Task35.

## Next Pause

Task36 is the next possible work item: AMDD/routine campaign-boundary
interface.

Do not start Task36 until this Task35 candidate is accepted as the AMDD
side of the interface. The likely meeting grain remains routine
`target_hf_code` / `stock_org_unit_uid`, `product_key + base_unit_key`, and
routine `previous_business_month -> business_month`, joined to accepted AMDD
target-holder visit evidence.

Task36 must not overwrite routine inferred values, hide routine negative QA
flags, or imply every routine row is campaign-explained.
