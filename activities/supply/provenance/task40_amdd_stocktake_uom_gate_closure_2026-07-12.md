# Task 40: AMDD Stocktake UOM Gate Closure

Date: 2026-07-12

Status: built and replayed through Task39. User review not done.

## Decision

The former AMDD stocktake `amdd_stocktake_unit_confirmation` gate is closed for
the current HF-boundary analytics path.

Accepted rule:

- AMDD `wh_stocktake_901` RDT stocktake balances are cassettes with multiplier
  `1`, including `MRDT`, `MRDT25`, `DRDT`, and `DRDT10` under
  `stocktake_balance`.
- AMDD `wh_stocktake_901` PMQ and ACT-family stocktake balances use the current
  convention unit with multiplier `1`.
- Receipt/movement quantity rows keep their own pack rules:
  `MRDT25` movement quantity is 25 cassettes, and `DRDT10` movement quantity is
  10 cassettes.

Future evidence of store-point pack/kit stocktake counts must add a new scoped
source quantity context or product bridge rule. It must not reopen this
accepted HF-boundary stocktake rule implicitly.

## Why

The previous warning gate was creating product/UOM review noise without an
evidenced data error. Checks showed the active stocktake RDT/PMQ rows are
better handled as accepted base-unit rows, while true product bridge gaps remain
limited to direct-HF movement aliases and one damaged/expired category row.

## Changed Ownership Layer

Owning layer:

```text
activities/supply/contracts/SUPPLY_PRODUCT_UNIT_BRIDGE_CONTRACT.md
activities/supply/scripts/36_build_supply_product_unit_bridge.sql
activities/supply/scripts/37_check_supply_product_unit_bridge.sql
```

Rows changed from warning-gated to valid:

| category | source quantity context | product | base unit | multiplier |
| --- | --- | --- | --- | ---: |
| `MRDT25` | `stocktake_balance` | `mrdt` | `cassette` | 1 |
| `DRDT10` | `stocktake_balance` | `drdt` | `cassette` | 1 |
| `PMQ` | `stocktake_balance` | `primaquine_7_5mg` | `current_convention_unit` | 1 |

The product bridge check now reports 30 valid rows and zero warning-gated
observed rows.

## Downstream Replay Result

Replayed successfully on `datarun_meta` at `192.168.1.210`:

```text
36/37 product bridge
53/54 AMDD observed detail
56/57 AMDD inventory/accountability handoff
59/60 AMDD selected stocktake
61/62 AMDD reconciliation/accountability candidate
64/65 AMDD/routine campaign-boundary interface
66/67 AMDD/routine boundary reporting projection
68/69 AMDD boundary dashboard presentation
```

Current key counts:

| surface | result |
| --- | ---: |
| AMDD observed detail rows | 17,542 |
| AMDD inventory handoff rows | 17,631 |
| selected stocktake source evidence rows | 7,519 |
| AMDD/routine boundary rows | 19,308 |
| Task37 issue/action queue rows | 20,462 |
| Task39 stock-position dashboard rows | 19,308 |
| Task39 MU summary rows | 457 |

Current remaining product bridge issues in AMDD observed detail:

| issue | rows |
| --- | ---: |
| direct-HF `MRDT` / `DRDT` / `PMQ` movement aliases | 42 |
| `hf_return_904` `DRDT25` unmapped source category | 1 |

No active `product_or_uom_review_needed` rows are emitted by Task37 after this
replay.

## Dashboard Meaning

The dashboard should no longer present RDT/PMQ stocktake rows as product/UOM
review work. Product/UOM review means a real bridge gap. AMDD source-component
review remains separate and visible for missing/repeated/competing source
evidence.
