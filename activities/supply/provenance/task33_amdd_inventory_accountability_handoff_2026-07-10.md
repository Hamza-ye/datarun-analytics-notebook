# Task 33: AMDD Inventory Accountability Handoff

Date: 2026-07-10

Status: complete. Build and check passed against `datarun_meta`.

## Purpose

Build the first AMDD-only inventory/accountability handoff from the accepted
AMDD observed/status inputs and the accepted AMDD inventory/accountability
contract.

The build/check scripts are:

```text
activities/supply/scripts/56_build_supply_amdd_inventory_accountability_handoff.sql
activities/supply/scripts/57_check_supply_amdd_inventory_accountability_handoff.sql
```

The persistent output is:

```text
supply_work.supply_amdd_inventory_accountability_handoff
```

## Output Standing

The build created `17,631` rows:

| grain | rows |
| --- | ---: |
| detail rows carried from `supply_amdd_campaign_observed_detail` | 17,542 |
| no-detail submissions carried from `supply_amdd_campaign_observed_submission_status` | 89 |

The table carries all contract row types in one surface. No companion
submission-status table was created.

## Ready Rows

| row type | effect status | rows | submissions | quantity carried |
| --- | --- | ---: | ---: | ---: |
| `target_holder_receipt_movement` | `ready` | 8,886 | 1,390 | 1,509,797 movement |
| `target_holder_damaged_expired_removal` | `ready` | 292 | 48 | 1,972 movement |
| `target_holder_stocktake_snapshot` | `ready` | 4,700 | 1,131 | 45,243 snapshot |
| `target_holder_stocktake_snapshot` | `ready_with_warning` | 2,639 | 1,073 | 15,380 snapshot |
| `store_point_stocktake_snapshot` | `ready` | 148 | 35 | 92,928 snapshot |
| `store_point_stocktake_snapshot` | `ready_with_warning` | 90 | 35 | 21,908 snapshot |
| `store_team_issue_movement` | `ready` | 536 | 83 | 750,456 movement |
| `store_team_return_movement` | `ready` | 197 | 31 | 17,182 movement |

Ready holder coverage:

| row type | holder coverage |
| --- | --- |
| `target_holder_receipt_movement` | 1,305 target holders |
| `target_holder_damaged_expired_removal` | 46 target holders and the `damaged_expired_sink` destination |
| `target_holder_stocktake_snapshot` | 1,119 target-holder snapshot holders |
| `store_point_stocktake_snapshot` | 17 store-point snapshot holders |
| `store_team_issue_movement` | 21 source store holders, 65 destination selected teams |
| `store_team_return_movement` | 21 source selected teams, 13 destination store holders |

## Visible Review Classes

The check produced no error findings. The visible review classes are:

| finding | rows | handling |
| --- | ---: | --- |
| `no_detail_status_only_rows` | 89 | Carried as status-only; not converted to zero. |
| `product_issue_detail_rows` | 43 | Carried but not stock-effect-ready. |
| `reference_issue_detail_rows` | 11 | Carried but not stock-effect-ready. |
| `warning_ready_rows` | 1,627 | Carried as `ready_with_warning` under `amdd_stocktake_unit_confirmation`. |

Direct-HF product issue rows remain visible:

| template | source category | rows |
| --- | --- | ---: |
| `hf_receipt_902` | `DRDT` | 3 |
| `hf_receipt_902` | `MRDT` | 20 |
| `hf_receipt_902` | `PMQ` | 19 |
| `hf_return_904` | `DRDT25` | 1 |

No-detail status-only rows remain visible:

| template | rows |
| --- | ---: |
| `hf_receipt_902` | 21 |
| `hf_return_904` | 45 |
| `wh_stocktake_901` | 22 |
| `wh_team_receipt_902` | 1 |

## Contract Checks Passed

The check proves:

- handoff keys are unique;
- every current observed detail row is carried once;
- every current no-detail submission is carried once;
- effect-ready rows match accepted reference and product-readiness policy;
- target-holder receipts have positive target-holder movement signs;
- damaged/expired removals have negative target-holder movement signs and a
  `damaged_expired_sink`, not a warehouse-return label;
- stocktake rows carry snapshot quantities and no movement signs;
- store/team rows preserve source and destination sides;
- direct-HF alias product issue rows remain visible and not effect-ready;
- `amdd_stocktake_unit_confirmation` rows remain visible as warning-ready;
- reference issue rows remain visible and not effect-ready;
- no-detail submissions are not converted into fake detail or zero quantity;
- no parked middle-chain or routine stocktake template is consumed.

## Next Pause

Task34 is the next work item. It must decide the AMDD stocktake snapshot policy
before reconciliation/accountability context depends on selected snapshots.

Do not start AMDD/routine reconciliation from this handoff until AMDD
stocktake selection and AMDD reconciliation policy are declared.
