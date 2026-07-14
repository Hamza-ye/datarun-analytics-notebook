# Supply AMDD Routine Boundary Reporting Projection Contract

Date: 2026-07-12

Status: accepted for build. User review not done; later review may patch this
narrow reporting layer and rerun downstream consumers.

## Purpose

This contract defines the Task37 AMDD/routine boundary reporting projection.

The goal is a BI-ready investigative surface that treats campaign stock as an
accepted boundary for the routine period that follows it, while preserving the
routine and AMDD source surfaces unchanged.

Task37 must produce:

```text
supply_work.supply_amdd_routine_boundary_reporting_projection
supply_work.supply_amdd_routine_boundary_source_trace
supply_work.supply_amdd_routine_boundary_issue_queue
```

This is a reporting projection and investigation queue. It is not a mutation of
routine inference, not a mutation of AMDD campaign/accountability surfaces, not
final stock truth, not official routine opening/reset truth, not BI-only
denormalization without traceability, and not a corrective-action source.

## Accepted Inputs

Task37 may consume only:

```text
supply_work.supply_amdd_routine_campaign_boundary_interface
supply_work.supply_routine_inventory_movement_handoff
supply_work.supply_amdd_inventory_accountability_handoff
```

Input roles:

| input | role |
| --- | --- |
| `supply_amdd_routine_campaign_boundary_interface` | Accepted Task36 boundary interface and all reporting projection grain/quantities. |
| `supply_routine_inventory_movement_handoff` | Routine source drilldown for previous/current stocktake and receipt-window keys. |
| `supply_amdd_inventory_accountability_handoff` | AMDD source drilldown for campaign receipt, selected stocktake, and damaged/expired side evidence keys. |

Task37 must not consume raw `public`, pivot facts, observed detail rows
directly, parked middle-chain templates, BI marts, completeness/readiness
candidates, surveillance/case tables, or future corrective-action templates
until those templates have their own accepted ingestion/mapping contract.

## Reporting Projection

The projection grain is Task36 grain:

```text
activity_uid
stock_org_unit_uid
target_hf_code
product_key
base_unit_key
previous_business_month
business_month
```

The projection must copy Task36 quantities/statuses needed by BI and add
calculated reporting columns:

| column | rule |
| --- | --- |
| `boundary_available_base_unit_quantity` | For `holder_product_match`: `amdd_campaign_boundary_available_quantity + routine_receipt_window_base_unit_quantity`. Otherwise `NULL`. |
| `boundary_adjusted_apparent_consumption_base_unit_quantity` | `boundary_available_base_unit_quantity - current_snapshot_base_unit_quantity`. |
| `unexplained_current_above_boundary_quantity` | Positive amount where current snapshot exceeds boundary available. |
| `routine_topup_after_campaign_flag` | Routine receipt window quantity is greater than zero. |
| `zero_stock_candidate_flag` | Current routine stocktake quantity is zero or below. |
| `near_stockout_one_period_candidate_flag` | Current stock is positive and less than or equal to positive boundary-adjusted apparent consumption for the period. |

`boundary_adjusted_apparent_consumption_base_unit_quantity` is a reporting
interpretation, not source-reported patient consumption.

## Reporting Classes

Task37 must classify rows deterministically. Exceptions become issue classes;
they do not block projection.

Required classes:

| class column | values |
| --- | --- |
| `boundary_model_status` | `boundary_model_not_applicable_no_holder_match`, `boundary_model_not_applicable_product_missing`, `boundary_model_current_exceeds_boundary_available`, `boundary_model_zero_stock_candidate`, `boundary_model_near_stockout_one_period_candidate`, `boundary_model_positive_apparent_consumption`, `boundary_model_zero_apparent_consumption`, `boundary_model_not_assessed` |
| `routine_negative_boundary_status` | `routine_not_negative`, `boundary_model_covers_routine_negative`, `boundary_model_gap_remains_for_routine_negative`, `routine_negative_no_amdd_product_match`, `routine_negative_no_amdd_holder_match` |
| `stock_risk_status` | `stockout_candidate`, `near_stockout_one_period_candidate`, `not_near_stockout_by_boundary_model`, `stock_risk_not_assessed` |

Task37 should carry `reporting_issue_classes` and
`recommended_investigation_lanes` as arrays. These are BI/workflow hints, not
source truth.

## Source Trace

Every projection value that has source lineage must be drillable through:

```text
supply_work.supply_amdd_routine_boundary_source_trace
```

Required trace roles:

- `routine_previous_stocktake`;
- `routine_current_stocktake`;
- `routine_receipt_window`;
- `amdd_target_receipt`;
- `amdd_on_arrival_stocktake`;
- `amdd_damaged_expired_side_evidence`.

Trace rows must carry:

```text
reporting_projection_key
source_role
source_handoff_surface
source_handoff_key
source_origin_surface
source_origin_key
source_submission_uid
source_event_id
source_business_date
source_quantity
source_status
source_template_code
```

## Issue Queue

Task37 must also produce:

```text
supply_work.supply_amdd_routine_boundary_issue_queue
```

This is an analytics/work queue seed for monitoring, investigation, and future
corrective-action workflows. It is not an operational DataRun template result.

Each issue row must carry:

```text
issue_scope_key
reporting_projection_key
issue_class
issue_severity
suggested_investigation_lane
issue_workflow_status
future_corrective_action_join_grain
```

The default workflow status is `open_analytics_issue` for actionable classes
and `context_visible` for informational context classes.

Required issue classes include:

- `stockout_candidate`;
- `near_stockout_one_period_candidate`;
- `routine_negative_boundary_gap_remaining`;
- `routine_negative_covered_by_boundary_model`;
- `current_snapshot_exceeds_boundary_available`;
- `no_amdd_target_holder_match`;
- `amdd_holder_match_product_missing`;
- `product_or_uom_review_needed`, limited to real holder/product/base-unit
  matching review, not every AMDD source warning;
- `amdd_source_component_review_needed`, for missing/repeated/competing AMDD
  source component evidence that is not itself a product/UOM decision;
- `stocktake_unit_gate_context`, for conservative stocktake unit gate context
  that remains visible but is not treated as an open product/UOM failure in
  this HF-boundary reporting layer;
- `routine_topup_after_campaign`;
- `damaged_expired_side_evidence_present`.

## Corrective-Action Door

If a future reconciliation/correction template is created in DataRun, it must
enter analytics as a normal observed template:

```text
DataRun corrective-action submission
-> observed corrective-action detail
-> product/UOM/convention mapping
-> corrective-action overlay
-> settled reporting view
```

It must not reference this projection as upstream domain authority. It may join
back by accepted conventions and grain:

```text
activity/campaign
holder org unit
product/base unit
period
issue type / reconciliation lane
```

The reporting projection should expose stable keys and natural grain fields so
future corrective-action overlays can join cleanly without hard-coding BI
artifacts into DataRun source semantics.

## Required Checks

The Task37 check must prove:

1. projection grain is unique;
2. projection row count equals Task36 row count;
3. copied Task36 quantities/statuses are not mutated;
4. boundary formulas match this contract;
5. non-matched rows do not receive boundary calculated quantities;
6. issue/status arrays are non-null;
7. source trace rows point to valid projection rows and valid handoff rows;
8. trace row counts match the source key arrays carried by Task36;
9. issue queue rows equal unnested projection issue classes;
10. issue queue rows point to valid projection rows;
11. damaged/expired side evidence stays visible as trace and issue context.

## Stop Points

Stop and ask for review before extending or consuming this layer if work would
need to:

- mutate routine inference or AMDD campaign-boundary surfaces;
- treat reporting projection quantities as official stock truth;
- treat reporting issue queue rows as DataRun corrective-action submissions;
- hide source trace or status/review columns from downstream consumers;
- join future corrective-action templates without an accepted ingestion/mapping
  contract;
- build surveillance/case correlation without a separate accepted intersection
  contract.

## Implementation Surface

The SQL implementation of this contract is:

```text
activities/supply/scripts/66_build_supply_amdd_routine_boundary_reporting_projection.sql
activities/supply/scripts/67_check_supply_amdd_routine_boundary_reporting_projection.sql
```
