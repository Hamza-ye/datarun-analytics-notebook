# Sequence 9 HF Inventory Semantic Products

Date: 2026-07-14

Status: `implemented_and_validated_remote`. The bounded HF inventory consumer
products are materialized and independently checked on the isolated local
mirror and `postgresql.lab` at the same lower-layer source standing.

## Contract And Implementation

Contract:
[HF_INVENTORY_SEMANTIC_CONTRACT.md](../contracts/HF_INVENTORY_SEMANTIC_CONTRACT.md)

Build:
[72_build_supply_hf_inventory_semantic_products.sql](../../72_build_supply_hf_inventory_semantic_products.sql)

Checks:
[73_check_supply_hf_inventory_semantic_products.sql](../../73_check_supply_hf_inventory_semantic_products.sql)

The implementation adds only two consumer-specific products:

| surface | grain | rows |
| --- | --- | ---: |
| `supply_hf_inventory_latest_position_semantic` | evidenced HF + product + comparison unit | 9,892 |
| `supply_hf_inventory_monthly_change_semantic` | routine closing interval | 25,407 |

The latest-position product keeps latest evidence, latest supported position,
and latest accepted routine report separate. The monthly-change product copies
the accepted interval arithmetic under explicit bounded names. Neither product
adds a stockout, completeness, correction, replenishment, or actual-consumption
claim.

## Validated Standing

Both environments consumed lower-layer source standing:

```text
a391fee40a87ad574dadd71d953f7577
```

Observed output standing:

- 9,892 latest-position rows;
- 8,135 groups with an accepted routine report;
- 1,757 groups whose latest supported method remains campaign opening;
- 25,407 monthly-change rows;
- 20,124 quantity-available intervals; and
- 5,283 explicit basis-unavailable/gap rows with no calculated residual.

All 12 checks report zero issues. They prove declared-grain uniqueness,
population equality, exact latest selectors, exact lower-value/status copying,
non-null flags, interval labeling, unavailable-value null behavior, and source
standing equality.

Business fingerprints exclude only lower and semantic build timestamps and
match across the local mirror and `postgresql.lab`:

| semantic product | fingerprint |
| --- | --- |
| latest position | `ef465510c510844134906d4f4a66d82b` |
| monthly change | `fc2a95b3a75204b952056d91cd1d6bcd` |

## Freshness And Sequence Boundary

The products inherit the Sequence 7 adapter watermark boundary. They do not
claim freshness beyond the displayed lower-layer source standing. Refresh
orchestration remains with `OPS-001` and does not change their business model.

Sequence 8 operational correction/case workflow is not an input to these
read-only semantic products and remains deferred without blocking them.
Sequence 9 is closed for the bounded HF inventory delivery. Superset objects
were not changed in this pass; BI presentation remains Sequence 10.
