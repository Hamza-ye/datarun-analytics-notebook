# Task 32: AMDD Inventory Accountability Input Profile

Date: 2026-07-09

Status: complete. This is a read-only profile note, not a contract and not a
database object.

## Purpose

Profile the accepted AMDD inventory/accountability inputs before building any
persistent inventory handoff table. The profile verifies that the current
53/54 AMDD observed/status surfaces can be consumed under the accepted AMDD
inventory/accountability contract without reopening source extraction,
reference authority, product bridge, stocktake selection, closeout,
reconciliation, BI, or routine-interface decisions.

The profile script is:

```text
activities/supply/scripts/55_profile_supply_amdd_inventory_accountability_inputs.sql
```

## Accepted Inputs Profiled

| input | profiled standing |
| --- | ---: |
| `supply_work.supply_amdd_campaign_observed_detail` | 17,542 detail rows, 2,751 submissions, 17,542 events |
| `supply_work.supply_amdd_campaign_observed_submission_status` | 2,840 submission-status rows |
| no-detail submission-status rows | 89 submissions |

The profile consumes only the current AMDD observed/status surfaces and the
product readiness already carried on observed detail rows.

## Row-Type Result

| row type | effect status | rows | submissions | base/snapshot quantity |
| --- | --- | ---: | ---: | ---: |
| `target_holder_receipt_movement` | `ready` | 8,886 | 1,390 | 1,509,797 movement |
| `target_holder_damaged_expired_removal` | `ready` | 292 | 48 | 1,972 movement |
| `target_holder_stocktake_snapshot` | `ready` | 4,700 | 1,131 | 45,243 snapshot |
| `target_holder_stocktake_snapshot` | `ready_with_warning` | 2,639 | 1,073 | 15,380 snapshot |
| `store_point_stocktake_snapshot` | `ready` | 148 | 35 | 92,928 snapshot |
| `store_point_stocktake_snapshot` | `ready_with_warning` | 90 | 35 | 21,908 snapshot |
| `store_team_issue_movement` | `ready` | 536 | 83 | 750,456 movement |
| `store_team_return_movement` | `ready` | 197 | 31 | 17,182 movement |
| `product_issue_detail` | carried, not effect-ready | 43 | 21 | 5,988 raw |
| `reference_issue_detail` | carried, not effect-ready | 11 | 2 | 139 raw |
| `submission_status_only` | carried, not effect-ready | 89 | 89 | not applicable |

`valid_with_warning` rows are eligible for the first handoff under the accepted
contract. The warning gate remains visible as
`amdd_stocktake_unit_confirmation`.

## Holder Coverage

All ready rows have the required holder side populated:

| row type | ready rows | missing required holder rows | distinct holder coverage |
| --- | ---: | ---: | --- |
| `target_holder_receipt_movement` | 8,886 | 0 | 1,305 target holders |
| `target_holder_damaged_expired_removal` | 292 | 0 | 46 target holders |
| `target_holder_stocktake_snapshot` | 7,339 | 0 | 1,119 snapshot holders |
| `store_point_stocktake_snapshot` | 238 | 0 | 17 store-point snapshot holders |
| `store_team_issue_movement` | 536 | 0 | 21 source store holders, 65 destination teams |
| `store_team_return_movement` | 197 | 0 | 21 source teams, 13 destination store holders |

For store-point stocktake rows, the profile uses the current observed/status
holder context and falls back through the status-level stocktake store
candidate and observed org unit. This keeps synthetic or missing-manager store
contexts visible without treating `team_managed_teams` as custody authority.

## Visible Review Classes

The profile produced no error findings. The carried review findings are:

| finding | count | handling |
| --- | ---: | --- |
| `no_detail_status_only_rows` | 89 | Carry at submission grain. Do not convert to zero. |
| `product_issue_detail_rows` | 43 | Carry visibly. Do not calculate stock effect until product alias/unit rule is accepted. |
| `reference_issue_detail_rows` | 11 | Carry visibly. Do not let issues define the algorithm. |
| `warning_ready_rows` | 1,627 | Eligible under the contract, with warning gate visible. |

Direct-HF product issue detail rows are the known movement aliases:

| template | source category | rows | submissions | raw quantity |
| --- | --- | ---: | ---: | ---: |
| `hf_receipt_902` | `DRDT` | 3 | 3 | 410 |
| `hf_receipt_902` | `MRDT` | 20 | 20 | 5,501 |
| `hf_receipt_902` | `PMQ` | 19 | 6 | 44 |
| `hf_return_904` | `DRDT25` | 1 | 1 | 33 |

Reference issue rows remain the known accepted-surface issue classes:

| template | issue class | rows | submissions | raw quantity |
| --- | --- | ---: | ---: | ---: |
| `hf_receipt_902` | `classification_issue` | 6 | 1 | 75 |
| `hf_receipt_902` | `deleted_assignment_observed_issue` | 5 | 1 | 64 |

No-detail status rows by template:

| template | rows |
| --- | ---: |
| `hf_receipt_902` | 21 |
| `hf_return_904` | 45 |
| `wh_stocktake_901` | 22 |
| `wh_team_receipt_902` | 1 |

## Decision Implications

Task33 is ready. The first AMDD inventory/accountability handoff must:

- build from 53/54 only;
- carry all ready, warning, issue, and status-only rows;
- calculate stock effects only for rows marked ready or ready-with-warning;
- keep product/reference issue rows visible but not stock-effect-ready;
- keep no-detail submissions as status-only rows;
- not consume parked 49-52 artifacts or middle-chain templates;
- not start AMDD/routine reconciliation.

No user decision is blocking Task33. The inventory-staff answer on AMDD
stocktake units remains a narrow product-bridge gate. If the answer changes
store-point or target-holder `MRDT25`/`DRDT10`/generic `PMQ` unit meaning,
patch that owning layer and rerun downstream AMDD handoff work.
