# Sequence 9 HF Inventory Semantic Products

Date: 2026-07-14

Status: `implemented_and_validated_remote`. All three bounded semantic
products are materialized and independently checked on the isolated local
mirror and `postgresql.lab` at the same lower-layer source standing.

## Contract And Implementation

Contract:
[HF_INVENTORY_SEMANTIC_CONTRACT.md](../contracts/HF_INVENTORY_SEMANTIC_CONTRACT.md)

Build:
[72_build_supply_hf_inventory_semantic_products.sql](../../scripts/72_build_supply_hf_inventory_semantic_products.sql)

Checks:
[73_check_supply_hf_inventory_semantic_products.sql](../../scripts/73_check_supply_hf_inventory_semantic_products.sql)

The implementation provides three consumer-specific products:

| surface | grain | rows |
| --- | --- | ---: |
| `supply_hf_inventory_latest_position_semantic` | evidenced HF + product + comparison unit | 9,892 |
| `supply_hf_inventory_monthly_change_semantic` | routine closing interval | 25,407 |
| `supply_hf_reporting_coverage_semantic` | expected HF + completed month + accepted reporting item | 63,504 |

The latest-position product keeps latest evidence, latest supported position,
and latest accepted routine report separate. The monthly-change product copies
the accepted interval arithmetic under explicit bounded names. Both products
carry current governorate/district reference keys and labels for management
filtering. Plain-language source/age/comparison labels and zero/top-up flags
are direct derivations of already accepted fields. They do not alter identity,
quantity, selection, time, or historical topology. Neither product adds a
stockout, correction, replenishment, or actual-consumption claim.

The coverage companion expands the accepted 1,512-HF roster across six
completed months and seven accepted reporting items: HF-month, mRDT,
ACT20/40/60/80, and primaquine family. It generates no dRDT,
artesunate-injection, or primaquine-strength denominator and makes no
due/late/finality claim. Its detailed evidence reasons remain intact, while a
direct three-state management label groups them as usable, received-needs-
review, or no submission as of refresh.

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
- 5,283 explicit basis-unavailable/gap rows with no calculated residual; and
- 63,504 exact reporting-coverage rows (`1,512 x 6 x 7`).

All 22 checks report zero issues in both environments. They prove declared-grain uniqueness,
population equality, exact latest selectors, exact lower-value/status copying,
non-null flags, comparison and presentation labeling, current-reference
geography status, unavailable-value null behavior, exact declared-roster
expansion, accepted reporting-item scope, coverage state/flag consistency, and
source standing equality.

Business fingerprints exclude only lower and semantic build timestamps and
match across the local mirror and `postgresql.lab`:

| semantic product | fingerprint |
| --- | --- |
| latest position | `15807ebb0ee6b6133c27ef7b1a3884cb` |
| monthly change | `a89270b360cac022a86fa9aaf07342c9` |
| reporting coverage | `4af5e72f7e4ecf77141b168c3159f65c` |

## Freshness And Sequence Boundary

The products inherit the Sequence 7 adapter watermark boundary. They do not
claim freshness beyond the displayed lower-layer source standing. Refresh
orchestration remains with `OPS-001` and does not change their business model.

Sequence 8 operational correction/case workflow is not an input to these
read-only semantic products and remains deferred without blocking them.
Sequence 9 is closed for the bounded HF inventory delivery. Superset objects
were not changed in this pass; BI presentation remains Sequence 10.
