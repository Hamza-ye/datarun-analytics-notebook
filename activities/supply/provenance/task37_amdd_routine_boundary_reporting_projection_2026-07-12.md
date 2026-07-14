# Task 37: AMDD/Routine Boundary Reporting Projection

Date: 2026-07-12

Status: built and checked on `datarun_meta` at `192.168.1.210`. User review
not done.

## Goal

Task37 creates the BI/reporting boundary above Task36:

```text
accepted routine inference
+ accepted AMDD campaign boundary
-> reporting projection
-> source trace drilldown
-> issue/action queue
```

The goal is an investigative surface for monitoring, tracking, management
review, and future corrective-action workflows. It is not a mutation of routine
or AMDD source surfaces.

## Contract

Accepted-for-build contract:

[../contracts/SUPPLY_AMDD_ROUTINE_BOUNDARY_REPORTING_PROJECTION_CONTRACT.md](/home/hamza/datarun_analytics/activities/supply/contracts/SUPPLY_AMDD_ROUTINE_BOUNDARY_REPORTING_PROJECTION_CONTRACT.md)

## Planned Outputs

```text
supply_work.supply_amdd_routine_boundary_reporting_projection
supply_work.supply_amdd_routine_boundary_source_trace
supply_work.supply_amdd_routine_boundary_issue_queue
```

Implementation scripts:

```text
activities/supply/scripts/66_build_supply_amdd_routine_boundary_reporting_projection.sql
activities/supply/scripts/67_check_supply_amdd_routine_boundary_reporting_projection.sql
```

## Execution Result

Executed against `datarun_meta` on `192.168.1.210`.

Build result:

| output | rows |
| --- | ---: |
| `supply_amdd_routine_boundary_reporting_projection` | 19,308 |
| `supply_amdd_routine_boundary_source_trace` | 65,549 |
| `supply_amdd_routine_boundary_issue_queue` | 20,462 |

Check result: no errors.

Review findings retained by the check:

| review class | rows |
| --- | ---: |
| projection rows with actionable issue entries | 13,455 |
| projection rows with context-only entries | 1,093 |
| source trace rows available for drilldown | 65,549 |

Issue queue headline:

| issue class | rows |
| --- | ---: |
| `stockout_candidate` | 2,797 |
| `near_stockout_one_period_candidate` | 2,236 |
| `routine_negative_boundary_gap_remaining` | 371 |
| `routine_negative_covered_by_boundary_model` | 883 |
| `current_snapshot_exceeds_boundary_available` | 5,435 |
| `no_amdd_target_holder_match` | 4,113 |
| `amdd_holder_match_product_missing` | 432 |
| `amdd_source_component_review_needed` | 3,970 |
| `routine_topup_after_campaign` | 50 |
| `damaged_expired_side_evidence_present` | 175 |

The former AMDD stocktake RDT/PMQ unit gate is closed in the product bridge.
No active `product_or_uom_review_needed` or `stocktake_unit_gate_context` rows
remain in the checked Task37 issue queue after this replay.

Source trace headline:

| source role | trace rows |
| --- | ---: |
| `routine_previous_stocktake` | 19,308 |
| `routine_current_stocktake` | 19,308 |
| `routine_receipt_window` | 54 |
| `amdd_target_receipt` | 14,796 |
| `amdd_on_arrival_stocktake` | 11,606 |
| `amdd_damaged_expired_side_evidence` | 477 |

## Corrective-Action Door

Future reconciliation templates should enter as normal DataRun observed
templates, then join back to this analytical surface by accepted grain and
conventions. This surface exposes stable analytical keys and natural grain
fields for that future overlay, but it is not itself upstream source authority.
