# Task 34: AMDD Stocktake Snapshot Selection Build

Date: 2026-07-12

Status: complete. Build and check passed against `datarun_meta`.

## Purpose

Build the accepted AMDD selected-stocktake surface after the Task34 policy
contract was accepted.

The build/check scripts are:

```text
activities/supply/scripts/59_build_supply_amdd_stocktake_snapshot_selection.sql
activities/supply/scripts/60_check_supply_amdd_stocktake_snapshot_selection.sql
```

Persistent outputs:

```text
supply_work.supply_amdd_stocktake_snapshot_selection
supply_work.supply_amdd_stocktake_snapshot_selection_source
```

## Contract Boundary

The build consumes only:

```text
supply_work.supply_amdd_inventory_accountability_handoff
ref_core.activity_semantic_role
```

It selects stock-on-hand snapshots only. It does not perform reconciliation,
closeout balance truth, routine monthly stocktake selection, inferred
consumption, completeness, BI, product bridge work, or parked middle-chain
movement semantics.

The selected grain is:

```text
stocktake_holder_role + stocktake_holder_uid + product_key + base_unit_key
```

Target-holder and store-point snapshots remain separate. Source business date
is the primary ordering signal; platform modified time, event time, and
submission UID are tie-breakers. Warnings and competing submissions remain
eligible and visible.

## Output Standing

The build selected `7,242` holder-role/holder/product/base-unit snapshots from
`7,519` eligible submission-level source snapshots.

| surface | rows |
| --- | ---: |
| `supply_amdd_stocktake_snapshot_selection` | 7,242 |
| `supply_amdd_stocktake_snapshot_selection_source` | 7,519 |

Selected snapshot summary:

| holder role | status | rows | holders | products | selected base-unit quantity |
| --- | --- | ---: | ---: | ---: | ---: |
| `store_point` | `selected` | 12 | 2 | 6 | 1,678 |
| `store_point` | `selected_with_warning` | 120 | 17 | 9 | 25,182 |
| `target_holder` | `selected` | 5,382 | 1,065 | 9 | 35,370 |
| `target_holder` | `selected_with_warning` | 1,728 | 1,028 | 9 | 16,537 |

Source evidence summary:

| holder role | source status | rows | base-unit quantity |
| --- | --- | ---: | ---: |
| `store_point` | selected source evidence | 132 | 26,860 |
| `store_point` | non-selected source evidence | 106 | 87,976 |
| `target_holder` | selected source evidence | 7,110 | 51,907 |
| `target_holder` | non-selected source evidence | 171 | 8,716 |

## Check Result

The check passed with no error findings.

Review-only findings remained visible:

| finding | rows | handling |
| --- | ---: | --- |
| `selected_with_warning_rows` | 1,848 | Selected rows remain usable and carry warning reasons. |
| `non_selected_source_evidence_rows` | 277 | Non-selected submission snapshots remain as source evidence. |
| `stocktake_no_detail_status_only_rows` | 22 | No-detail stocktake submissions remain status-only upstream. |

The check proves:

- selected snapshot key and holder/product/base-unit grain are unique;
- source evidence key and submission-level grain are unique;
- selected row count matches eligible holder-role/holder/product/base-unit
  groups;
- source evidence row count matches eligible submission-level stocktake groups;
- selected rows match recomputed source-date selection;
- warning-ready detail rows are conserved in source evidence;
- competing submissions are warning-visible and retain non-selected evidence;
- no-detail stocktake submissions are not selected or converted to zero;
- target-holder and store-point holder-role grains are not collapsed.

## Next Pause

Task35 is the next work item. Stop before building reconciliation/accountability
aggregate SQL until the AMDD reconciliation/accountability candidate semantics
are reviewed and accepted.

The Task35 input candidates are now:

```text
supply_work.supply_amdd_inventory_accountability_handoff
supply_work.supply_amdd_stocktake_snapshot_selection
supply_work.supply_amdd_stocktake_snapshot_selection_source
```

Still-open backlog items that must stay visible:

- Direct-HF movement aliases `MRDT`, `DRDT`, `PMQ`, and `DRDT25` remain product
  issue rows until accepted into stock-effect calculations.
- Remaining stocktake unit-warning rows (`MRDT25`, `DRDT10`, generic `PMQ`)
  are selected where eligible and carry warning reasons; patch the product
  bridge gate if inventory staff later contradicts the current multiplier-`1`
  assumption.
- Parked middle-chain templates (`disbursement_invoice_903`,
  `inbound_receipt_902`, `stock_transfer_905`) remain out of reconciliation
  until their source-authority question is opened.
- Heavy row-level audit remains a later surface. The current selected
  stocktake surface carries lean warning/status columns and source evidence.
