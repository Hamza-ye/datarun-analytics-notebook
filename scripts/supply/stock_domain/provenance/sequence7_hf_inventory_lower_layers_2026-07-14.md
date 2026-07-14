# Sequence 7 HF Inventory Lower Layers

Date: 2026-07-14

Status: `validated_on_local_mirror`. The durable repository build and checker
are committed and the full build is materialized on the isolated local mirror.
Remote `datarun_meta` replay is a separate pending deployment checkpoint; no
remote object was changed in this pass.

## Implementation

Build:
[70_build_supply_hf_inventory_lower_layers.sql](../../70_build_supply_hf_inventory_lower_layers.sql)

Independent checks:
[71_check_supply_hf_inventory_lower_layers.sql](../../71_check_supply_hf_inventory_lower_layers.sql)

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
boundary, links every derived value through contributing keys, and records one
source-standing key plus source/reference/build watermarks.

No existing Task36/Task37 table, contract, dashboard table, source row, or
Superset object was changed or certified.

## Local Validation Standing

Environment:

```text
container: datarun_meta_mirror_pg18
database: datarun_meta
PostgreSQL: 18.4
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

## Idempotent Replay

The build was run twice at unchanged input standing. The second run reproduced
the same row counts and the same business fingerprints after excluding only the
build timestamp:

| surface | fingerprint |
| --- | --- |
| metadata | `758dce267c5c6f2b5b4ebf30f9fd8a80` |
| routine observation | `8c40834add4ada6b6d98645c981f5850` |
| routine top-up | `e3722b061d9a3a2e82557613bb5502c3` |
| AMDD component | `84517a4238d577716d046694023185e7` |
| campaign opening | `be16d9ee61ad0b3a54e13e56a66dc473` |
| position | `7fa8ee7591d50e0e7cacfd9a04d3b5a6` |
| interval | `cf8437ff854852c692ba685e93fcf216` |

## Remote Deployment Standing

The required controlled checkpoint was attempted read-only. The configured
`postgresql.lab` host name did not resolve, and the known `192.168.1.210` SSH
endpoint timed out. No remote SQL ran.

When connectivity is available, the deployment remains bounded:

1. confirm remote database identity and the four required adapter tables;
2. record their source and adapter standing;
3. apply script 70;
4. run script 71 and require zero issues;
5. compare source-standing keys, counts, and fingerprints while allowing
   explicitly measured source growth; and
6. update this coherent standing from `validated_on_local_mirror` to
   `applied_remote`.

Refreshing the retained upstream adapters, if needed, must follow their
existing dependency order and be recorded separately. It is not silently
performed by the HF inventory build.

## Sequence 7 Exit

The active HF inventory model is implemented and validated at the local mirror
checkpoint. No domain question remains open for its current outputs. Remote
deployment/freshness, later consumer semantic views, optional correction/case
workflow, policy metrics, and BI remain separate named responsibilities.
