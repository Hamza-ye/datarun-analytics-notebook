# AMDD/Routine Boundary Dashboard Glossary

Date: 2026-07-12
Status: user guide, not a contract.

This guide explains the Superset dashboard
`AMDD/Routine Boundary Investigation`. The dashboard is an investigative BI
surface over the checked Task37 AMDD/routine boundary projection. It does not
mutate routine stock inference, AMDD campaign inventory/accountability, or
DataRun source submissions.

## How To Read The Dashboard

- Start with the four KPI cards to see open analytics issues, stockout
  candidates, near-stockout candidates, and routine negative gaps.
- Use `Issue Class Summary` to decide which investigation lane owns the work.
- Use `HF Product Investigation Queue` to drill to one holder/product/month.
- Use `Source Trace Coverage` to confirm which routine and AMDD source rows
  explain the reporting value.
- Treat issue rows as work to investigate, not as proof that source data is
  wrong.
- Treat context rows as visible evidence that helps explain the boundary, not
  as an action queue.

## Main Metrics

| dashboard name | meaning |
| --- | --- |
| Open Analytics Issues | Issue queue rows with `issue_workflow_status = open_analytics_issue`. |
| Stockout Candidates | Holder/product/month rows where current routine stocktake is zero or below under the boundary model. |
| Near-stockout Candidates | Holder/product/month rows where current stock is positive but less than or equal to the boundary-adjusted apparent consumption for the period. |
| Routine Negative Gaps | Routine negative inferred rows where the campaign boundary still leaves an unexplained gap. |
| Boundary Available Quantity | AMDD campaign boundary available quantity plus routine top-up receipts in the routine window. |
| Boundary Apparent Consumption | Reporting interpretation: boundary available quantity minus current routine stocktake quantity. |
| Current Above Boundary Quantity | Amount by which current routine stock exceeds the modeled boundary available quantity. |
| Product/UOM Review Rows | Rows carrying product or unit-of-measure review context. |
| Affected Holders | Distinct stock holder org units represented by selected issue rows. |
| Affected Products | Distinct products represented by selected issue rows. |
| Trace Rows | Source-trace rows available for drilldown from the projection. |

`Boundary Apparent Consumption` is not source-reported patient consumption. It
is a reporting interpretation for the period after a campaign boundary.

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
| `product_or_uom_review_needed` | Product or UOM mapping warning is carried forward and should be reviewed by the product/inventory lane. |
| `routine_topup_after_campaign` | Routine receipt was observed after the campaign boundary and is included as top-up context. |
| `damaged_expired_side_evidence_present` | Damaged/expired legacy-stock evidence exists and is carried as side context. |

## Severity And Workflow

| label shown | meaning |
| --- | --- |
| `critical` | Stockout candidate. Start here for operational follow-up. |
| `warning` | Near-stockout, remaining routine negative gap, or current stock above modeled boundary. |
| `review` | Reference, holder/product match, product, or UOM review. |
| `info` | Context retained for explanation. |
| `open_analytics_issue` | Actionable analytics row for monitoring, reference review, product review, or investigation. |
| `context_visible` | Non-action context retained so dashboard values remain explainable. |

## Investigation Lanes

| label shown | meaning |
| --- | --- |
| `contact_hf_or_mu_for_stock_risk` | Monitoring staff should contact or review the HF/MU stock situation. |
| `investigate_boundary_gap_or_unmodeled_inflow` | Review boundary quantities, routine top-up, unmodeled inflow, or source correction. |
| `review_holder_product_reference_match` | Review AMDD/routine holder and product matching. |
| `review_product_or_uom_mapping` | Review product bridge or UOM convention, especially RDT/PMQ-related rows. |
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
-> product/UOM mapping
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
