# Sequence 7 HF Inventory Lower Layers

Date: 2026-07-14

Status: `applied_and_validated_on_postgresql_lab`. The durable repository build
is materialized and independently checked on both the isolated local mirror and
remote `datarun_meta` at the same retained-adapter standing.

## Implementation

Build:
[70_build_supply_hf_inventory_lower_layers.sql](../../scripts/70_build_supply_hf_inventory_lower_layers.sql)

Independent checks:
[71_check_supply_hf_inventory_lower_layers.sql](../../scripts/71_check_supply_hf_inventory_lower_layers.sql)

The build consumes the retained routine and AMDD observed/reference adapters
and materializes only the bounded HF inventory chain:

| surface | purpose | rows |
| --- | --- | ---: |
| `supply_hf_inventory_build_metadata` | source/reference/rule/build standing | 1 |
| `supply_hf_inventory_routine_observation` | routine candidates and accepted monthly closings | 28,364 |
| `supply_hf_inventory_routine_topup` | exceptional recorded MU-to-HF top-up candidates | 181 |
| `supply_hf_inventory_amdd_component` | separate target-HF stocktake, campaign receipt, and damage components | 16,119 |
| `supply_hf_inventory_campaign_opening` | visit-aligned official routine opening projection | 9,197 |
| `supply_hf_inventory_position` | explicit campaign-opening and routine-closing positions, including latest flags | 31,024 |
| `supply_hf_inventory_interval` | bounded opening/closing and consecutive-closing stock-change intervals | 25,407 |

The build uses stable rule-versioned keys, indexes each accepted grain and
lookup path, preserves submission/event arrays at the source fact/component
boundary in locale-independent deterministic order, links every derived value
through contributing keys, and records one source-standing key plus
source/reference/build watermarks.

No existing Task36/Task37 table, contract, dashboard table, source row, or
Superset object was changed or certified.

## Validation Standing

Environments:

```text
local:  datarun_meta_mirror_pg18 / datarun_meta / PostgreSQL 18.4
remote: postgresql.lab / datarun_meta / PostgreSQL 18.4
```

Source standing key:

```text
a391fee40a87ad574dadd71d953f7577
```

Consumed source watermarks:

| context | max submission created | max submission modified |
| --- | --- | --- |
| routine | `2026-07-03 19:07:40.210323` | `2026-07-03 19:07:40.210323` |
| AMDD | `2026-02-12 13:31:35.117932` | `2026-02-12 13:31:35.117932` |

All checker findings have zero issues. The checks cover:

- routine and AMDD source-row conservation;
- source-event trace cardinality;
- logical-key and accepted-grain uniqueness;
- routine RDT and primaquine receipt multipliers;
- AMDD source-labelled RDT multipliers;
- unresolved AMDD primaquine exclusion;
- opening and interval formulas;
- damage exclusion from opening arithmetic;
- unavailable evidence producing no numeric result;
- signed residual split into apparent consumption versus unexplained increase;
- latest-reported and latest-supported position cardinality;
- position/interval source-key integrity;
- absence of Airbyte/transformed-event timestamp columns; and
- synthetic multiple-top-up addition with collision exclusion.

## Deterministic Replay

The local and remote builds reproduced the same row counts and the same
business fingerprints after excluding only the build timestamp:

| surface | fingerprint |
| --- | --- |
| metadata | `758dce267c5c6f2b5b4ebf30f9fd8a80` |
| routine observation | `877f1a078b376252f33c29f3151244f9` |
| routine top-up | `e3722b061d9a3a2e82557613bb5502c3` |
| AMDD component | `3ac1a4e74e409b1b26253ffbf35ad1ec` |
| campaign opening | `be16d9ee61ad0b3a54e13e56a66dc473` |
| position | `7fa8ee7591d50e0e7cacfd9a04d3b5a6` |
| interval | `cf8437ff854852c692ba685e93fcf216` |

## Deployment Freshness Boundary

Remote `public.data_submission` continues to grow independently of the
retained observed/reference adapters consumed here. At validation time it had
40,919 rows and maximum server creation/modification time
`2026-07-13 22:12:37.392202`, while the routine adapter standing ends on
`2026-07-03 19:07:40.210323` and the AMDD adapter standing ends on
`2026-02-12 13:31:35.117932`.

The deployed outputs are therefore valid and reproducible at their displayed
adapter watermarks; they are not certified current to the latest synced
`public` submission. Refreshing retained upstream adapters must follow their
existing dependency order and is not silently performed by this build.

## Sequence 7 Exit

The active HF inventory lower-layer model is implemented and validated on the
local mirror and `postgresql.lab`. No domain question remains open for its
current outputs. Adapter-refresh operations, later consumer semantic views,
optional correction/case workflow, policy metrics, and BI remain separate
named responsibilities.
