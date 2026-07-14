# Supply AMDD Boundary Dashboard Presentation Contract

Date: 2026-07-12

Status: accepted for build. User review not done; this layer may be patched
narrowly after dashboard review without changing Task37.

## Purpose

This contract defines the Task39 presentation layer for the Superset
`AMDD/Routine Boundary Investigation` dashboard.

Task37 is the traceable reporting projection and issue/action queue. Task39
must make that evidence readable from the first dashboard view:

```text
Task37 reporting projection
-> one stock-position row per holder/product/month
-> MU/product/month stock summary
-> dashboard cards, tables, and trends
```

Task39 is a BI presentation layer. It is not a mutation of routine inference,
not a mutation of AMDD campaign/accountability surfaces, not official stock
truth, not a corrective-action source, and not a replacement for Task37 source
trace.

## Problem Being Fixed

The first dashboard slice used issue-class rows as the headline metric. That
made `Open Analytics Issues` look like thousands of independent failures.

Issue-class rows are valid audit/workflow rows, but they are not the right
first-look grain for users. A single HF/product/month can carry more than one
issue class. The first dashboard view must answer operational questions first:

- Which HFs/products are currently out of stock?
- Which HFs/products are near stockout?
- Which MU route groups have stock risk?
- Since when has a stockout been visible in the accepted reporting window?
- How did stock change over time for the selected HF/product?
- Which rows need reference/product/boundary review before interpretation?

## Accepted Inputs

Task39 may consume only:

```text
supply_work.supply_amdd_routine_boundary_reporting_projection
supply_work.supply_amdd_routine_boundary_issue_queue
ref_core.relationship
```

Input roles:

| input | role |
| --- | --- |
| `supply_amdd_routine_boundary_reporting_projection` | Accepted Task37 holder/product/month quantities, statuses, and source keys. |
| `supply_amdd_routine_boundary_issue_queue` | Task37 issue classes, severity, and workflow status, aggregated back to the projection grain. |
| `ref_core.relationship` | Optional target-HF to MU route/group context with `source_authority = 'supply_routine_receipt_target_mu_route_group'`. |

Task39 must not consume raw `public`, pivot facts, observed detail rows,
parked middle-chain templates, old supply BI artifacts, or future
corrective-action templates.

## Outputs

Task39 must create:

```text
supply_work.supply_amdd_boundary_stock_position_dashboard
supply_work.supply_amdd_boundary_mu_stock_summary_dashboard
```

`supply_amdd_boundary_stock_position_dashboard` is the primary dashboard
dataset. Its grain is Task37 projection grain:

```text
activity_uid
stock_org_unit_uid
target_hf_code
product_key
base_unit_key
previous_business_month
business_month
```

`supply_amdd_boundary_mu_stock_summary_dashboard` is a grouped presentation
summary at:

```text
activity_uid
target_route_mu_org_unit_uid/status
product_key
base_unit_key
business_month
```

## Required Presentation Fields

The stock-position surface must carry:

- current stock quantity and current stocktake date;
- previous stock quantity and previous stocktake date;
- stock change since previous stocktake;
- boundary available quantity;
- boundary apparent consumption quantity;
- stockout/near-stockout/current-above-boundary classifications;
- stockout-since month/date for current stockout runs;
- counts of issue classes by workflow/severity;
- open issue class arrays for drilldown;
- source-component and stocktake-unit gate flags as drilldown context;
- optional target-route MU context and a visible MU context status;
- dashboard-first-look bucket, priority rank, first-look label, and drill lane.

## First-Look Buckets

Task39 must classify each stock-position row into exactly one dashboard-first
bucket:

| bucket | meaning |
| --- | --- |
| `needs_stock_follow_up` | Stockout or near-stockout candidate. |
| `needs_boundary_investigation` | Current stock exceeds modeled boundary or routine negative gap remains. |
| `needs_reference_product_review` | Missing AMDD holder/product match or real product/UOM review. Source-component warnings and stocktake-unit gate context do not define this first-look bucket by themselves. |
| `stock_position_visible` | Boundary-modeled stock position without first-look concern. |
| `not_assessed` | Boundary model cannot assess the row. |

These buckets are dashboard navigation aids, not source truth.

## MU Context Rule

Task39 may enrich rows with MU route/group context only from
`ref_core.relationship`:

```text
relationship_type = 'target_org_unit_mu_route_group_context'
source_authority = 'supply_routine_receipt_target_mu_route_group'
```

The enrichment is optional and status-bearing:

- `valid` when exactly one MU route/group context is available;
- `no_target_mu_route_group` when none is available;
- `ambiguous_target_mu_route_group` when more than one is available.

Missing or ambiguous MU context must not exclude stock-position rows.

## Checks

The Task39 check must prove:

1. stock-position row count equals Task37 projection row count;
2. stock-position key and grain are unique;
3. issue-class counts match the Task37 issue queue when aggregated back to
   projection grain;
4. stockout-since values are populated only for current stockout rows;
5. first-look bucket, label, and priority rank are populated;
6. MU summary grain is unique;
7. MU summary holder/product rows reconcile to the stock-position surface;
8. no source trace keys are dropped from Task37; Task39 keeps the Task37
   projection key for drilldown.

## Stop Points

Stop and ask for review before extending this layer if work would need to:

- change Task37 boundary formulas or issue-class definitions;
- treat Task39 quantities as official stock truth;
- hide Task37 traceability;
- infer MU context from names, pivots, or observed submissions;
- add corrective-action overlays without an accepted ingestion/mapping
  contract;
- add surveillance/case correlation without a separate accepted intersection
  contract.

## Implementation Surface

```text
activities/supply/scripts/68_build_supply_amdd_boundary_dashboard_presentation.sql
activities/supply/scripts/69_check_supply_amdd_boundary_dashboard_presentation.sql
```
