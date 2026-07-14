# AMDD/Routine Boundary Dashboard Glossary

Date: 2026-07-12
Status: user guide, not a contract.

This guide explains the Superset dashboard
`AMDD/Routine Boundary Investigation`. The dashboard is an investigative BI
surface over the checked Task37 AMDD/routine boundary projection. It does not
mutate routine stock inference, AMDD campaign inventory/accountability, or
DataRun source submissions.

## How To Read The Dashboard

- Start with the four KPI cards: stock positions modeled, current stock
  quantity, HFs with stockout, and HFs near stockout.
- Use `First Look Summary` to understand the main stock-position buckets
  before drilling into issue classes.
- Use `MU Stock Risk Summary` to see where stockout and near-stockout rows
  concentrate by MU route group.
- Use `HF Product Stock Queue` to drill to one HF/product/month stock position.
- Use `Stock Change Drilldown` after filtering to an HF, MU, product, or month
  to see current stock and boundary quantities over time.
- Use `Issue Class Drilldown` and `Source Trace Coverage` to explain a row and
  trace values back to accepted Task37 handoff sources.
- Treat issue-class rows as drilldown context, not as the primary count of
  operational problems.

## Main Metrics

| dashboard name | meaning |
| --- | --- |
| Stock Positions Modeled | Count of HF/product/month stock-position rows available in the dashboard presentation layer. |
| Current Stock Quantity | Sum of current selected routine stocktake quantity in the selected view. |
| HFs With Stockout | Distinct HFs with at least one product currently at zero or below in the selected view. |
| HFs Near Stockout | Distinct HFs with at least one product low relative to boundary apparent consumption. |
| Boundary Investigation Rows | HF/product/month stock-position rows where current stock exceeds modeled boundary or another boundary gap needs review. |
| Reference/Product Review Rows | HF/product/month rows needing holder/product reference review or true product/UOM bridge review before interpretation. |
| Stock Position Rows | One row per HF/product/month in the Task39 dashboard presentation layer. |
| Open Issue Class Rows | Issue-class rows attached to stock-position rows. One stock-position row can carry more than one issue class. |
| Boundary Available Quantity | AMDD campaign boundary available quantity plus routine top-up receipts in the routine window. |
| Boundary Apparent Consumption | Reporting interpretation: boundary available quantity minus current routine stocktake quantity. |
| Current Above Boundary Quantity | Amount by which current routine stock exceeds the modeled boundary available quantity. |
| True Product/UOM Review Rows | Rows carrying a real product or unit-of-measure bridge review need. Current AMDD stocktake RDT/PMQ unit rules are accepted and should not appear here. |
| AMDD Source Component Review Rows | Rows carrying AMDD source-component review context, such as missing movement component or repeated/competing source evidence. |
| Affected Holders | Distinct stock holder org units represented by selected issue rows. |
| Affected Products | Distinct products represented by selected issue rows. |
| Trace Rows | Source-trace rows available for drilldown from the projection. |

`Boundary Apparent Consumption` is not source-reported patient consumption. It
is a reporting interpretation for the period after a campaign boundary.

## First-Look Buckets

| label shown | meaning |
| --- | --- |
| `needs_stock_follow_up` | Stockout or near-stockout rows. These drive operational follow-up. |
| `needs_boundary_investigation` | Current stock above modeled boundary or routine negative gap remains. |
| `needs_reference_product_review` | Missing holder/product match or true product/UOM bridge review. |
| `stock_position_visible` | Boundary-modeled stock position without first-look concern. |
| `not_assessed` | Boundary model cannot assess the row. |

## Stock Position Terms

| dashboard name | meaning |
| --- | --- |
| Current Stocktake | Current selected routine stocktake quantity. |
| Previous Stocktake | Previous selected routine stocktake quantity. |
| Stock Change | Current stocktake minus previous stocktake. |
| Stockout Since Month | First business month in the current consecutive stockout run. |
| Stockout Since Date | First selected routine stocktake date in the current consecutive stockout run. |
| Stockout Months | Count of consecutive monthly stock-position rows in the current stockout run. |
| MU | MU route/group context from `ref_core.relationship`; `Unmapped MU route group` means no accepted route/group context was available. |

## Issue Classes

| label shown | meaning |
| --- | --- |
| `stockout_candidate` | Current routine stocktake is zero or below for the holder/product/month. This is first-priority monitoring work. |
| `near_stockout_one_period_candidate` | Current stock is low relative to the boundary-adjusted apparent consumption for the period. |
| `routine_negative_boundary_gap_remaining` | Routine inferred consumption remains negative even after campaign boundary context is considered. |
| `routine_negative_covered_by_boundary_model` | A routine negative row is explained by the boundary model and remains visible as context. |
| `current_snapshot_exceeds_boundary_available` | Current routine stocktake is above modeled boundary available stock. Investigate unmodeled inflow, unit mapping, or source correction. |
| `no_amdd_target_holder_match` | Routine holder/product row has no matching AMDD target-holder boundary evidence. |
| `amdd_holder_match_product_missing` | Holder matched AMDD boundary evidence, but product/base-unit did not match. |
| `product_or_uom_review_needed` | A real product or UOM bridge review is needed. This should not include accepted AMDD stocktake RDT/PMQ smallest-unit rules. |
| `amdd_source_component_review_needed` | AMDD source-component evidence needs review, but this is separate from product/UOM mapping. |
| `stocktake_unit_gate_context` | Visible context if a future accepted source context has an unsettled stocktake unit gate. It should be absent for the current accepted AMDD HF-boundary stocktake rows. |
| `routine_topup_after_campaign` | Routine receipt was observed after the campaign boundary and is included as top-up context. |
| `damaged_expired_side_evidence_present` | Damaged/expired legacy-stock evidence exists and is carried as side context. |

## Severity And Workflow

| label shown | meaning |
| --- | --- |
| `critical` | Stockout candidate. Start here for operational follow-up. |
| `warning` | Near-stockout, remaining routine negative gap, or current stock above modeled boundary. |
| `review` | Reference, holder/product match, true product/UOM review, or AMDD source-component review. |
| `info` | Context retained for explanation. |
| `open_analytics_issue` | Actionable analytics row for monitoring, reference review, product review, or investigation. |
| `context_visible` | Non-action context retained so dashboard values remain explainable. |

## Investigation Lanes

| label shown | meaning |
| --- | --- |
| `contact_hf_or_mu_for_stock_risk` | Monitoring staff should contact or review the HF/MU stock situation. |
| `investigate_boundary_gap_or_unmodeled_inflow` | Review boundary quantities, routine top-up, unmodeled inflow, or source correction. |
| `review_holder_product_reference_match` | Review AMDD/routine holder and product matching. |
| `review_product_or_uom_mapping` | Review product bridge or UOM convention when a true bridge gap remains. |
| `review_amdd_source_components` | Review AMDD source components such as missing movement component or repeated/competing source evidence. |
| `stocktake_unit_gate_context` | Non-action context for a future stocktake-unit gate, if one is deliberately introduced. |
| `routine_topup_context` | Routine top-up receipt context. |
| `legacy_stock_cleanup_context` | Damaged/expired side evidence, usually legacy-stock cleanup context. |
| `analytics_review` | Fallback analytics review lane. |

## Source Trace Roles

| source role | meaning |
| --- | --- |
| `routine_previous_stocktake` | Previous routine stocktake used in the routine period inference window. |
| `routine_current_stocktake` | Current routine stocktake used as the current stock value. |
| `routine_receipt_window` | Routine receipt/top-up observed inside the routine period window. |
| `amdd_target_receipt` | AMDD campaign receipt to the target holder. |
| `amdd_on_arrival_stocktake` | AMDD selected stocktake/snapshot used as campaign boundary context. |
| `amdd_damaged_expired_side_evidence` | Damaged/expired stock evidence carried as side context. |

## Corrective-Action Door

If staff later create a reconciliation or correction template, it should enter
analytics as any other DataRun template:

```text
observed corrective-action detail
-> product/UOM mapping, where needed
-> corrective-action overlay
-> settled reporting view
```

It may join back to this dashboard by the exposed grain:

```text
activity/campaign
stock holder org unit
product/base unit
business month
issue class / reconciliation lane
```

The dashboard issue queue is not itself a corrective-action source.
