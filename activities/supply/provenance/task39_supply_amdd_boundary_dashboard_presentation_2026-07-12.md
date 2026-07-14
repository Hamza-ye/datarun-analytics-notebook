# Task 39: Supply AMDD Boundary Dashboard Presentation

Date: 2026-07-12

Status: built, checked, and live in Superset. User review not done.

## Why This Task Exists

The first Superset pass used Task37 issue-class rows as a headline KPI:
`Open Analytics Issues`. That was technically true but operationally
misleading.

Task37 issue-class rows are drilldown/audit rows. They are not the right first
question for dashboard users because one HF/product/month stock-position row
can carry more than one issue class.

Task39 fixes the dashboard grain:

```text
Task37 projection and issue queue
-> Task39 stock-position presentation
-> Task39 MU summary
-> Superset first-look stock dashboard
```

## Contract

Accepted-for-build contract:

[../contracts/SUPPLY_AMDD_BOUNDARY_DASHBOARD_PRESENTATION_CONTRACT.md](/home/hamza/datarun_analytics/activities/supply/contracts/SUPPLY_AMDD_BOUNDARY_DASHBOARD_PRESENTATION_CONTRACT.md)

## Build Outputs

Implementation scripts:

```text
activities/supply/scripts/68_build_supply_amdd_boundary_dashboard_presentation.sql
activities/supply/scripts/69_check_supply_amdd_boundary_dashboard_presentation.sql
```

Built on `datarun_meta` at `192.168.1.210`.

| output | rows |
| --- | ---: |
| `supply_work.supply_amdd_boundary_stock_position_dashboard` | 19,308 |
| `supply_work.supply_amdd_boundary_mu_stock_summary_dashboard` | 457 |

Check result: no errors.

## First-Look Stock Summary

Task39 first-look row summary from the check:

| first-look bucket | stock position | rows | holders | products |
| --- | --- | ---: | ---: | ---: |
| `needs_stock_follow_up` | `stockout` | 2,797 | 543 | 9 |
| `needs_stock_follow_up` | `near_stockout` | 2,236 | 458 | 9 |
| `needs_boundary_investigation` | `current_above_boundary` | 5,435 | 739 | 9 |
| `needs_reference_product_review` | `no_amdd_holder_match` | 2,527 | 196 | 8 |
| `needs_reference_product_review` | `reference_or_product_review` | 273 | 100 | 6 |
| `stock_position_visible` | `stock_available_boundary_modeled` | 6,040 | 679 | 8 |

This is the dashboard’s primary interpretation surface. Issue-class rows remain
available below it for drilldown.

## Issue Row Clarification

The checked issue counts are:

| meaning | rows |
| --- | ---: |
| stock-position rows | 19,308 |
| stock-position rows with open issue context | 13,455 |
| open issue-class rows | 19,354 |
| critical issue-class rows | 2,797 |
| warning issue-class rows | 8,042 |
| review issue-class rows | 8,515 |

The former AMDD stocktake RDT/PMQ unit gate is closed in the product bridge.
The dashboard no longer treats accepted stocktake RDT/PMQ rows as product/UOM
review rows. Source-component review remains visible as its own drilldown
class.

The dashboard must not use open issue-class rows as the primary headline
without explaining the row grain.

## Live Superset Assets

Dashboard:

| item | value |
| --- | --- |
| title | `AMDD/Routine Boundary Investigation` |
| ID | `190` |
| slug | `amdd-routine-boundary-investigation` |
| URL | `https://analytics.nmcpye.org/superset/dashboard/190/` |

New Task39 datasets:

| role | Superset ID | table | rows |
| --- | ---: | --- | ---: |
| stock position | `174` | `supply_amdd_boundary_stock_position_dashboard` | 19,308 |
| MU summary | `175` | `supply_amdd_boundary_mu_stock_summary_dashboard` | 457 |

Existing drilldown datasets retained:

| role | Superset ID | table | rows |
| --- | ---: | --- | ---: |
| Task37 projection | `171` | `supply_amdd_routine_boundary_reporting_projection` | 19,308 |
| Task37 issue queue | `172` | `supply_amdd_routine_boundary_issue_queue` | 20,462 |
| Task37 source trace | `173` | `supply_amdd_routine_boundary_source_trace` | 65,549 |

Live attached charts after Task39:

| Superset ID | chart |
| ---: | --- |
| `549` | `AMDD Boundary - Stock Positions Modeled` |
| `550` | `AMDD Boundary - Current Stock Quantity` |
| `539` | `AMDD Boundary - HFs With Stockout` |
| `540` | `AMDD Boundary - HFs Near Stockout` |
| `543` | `AMDD Boundary - First Look Summary` |
| `544` | `AMDD Boundary - MU Stock Risk Summary` |
| `545` | `AMDD Boundary - Issue Class Drilldown` |
| `546` | `AMDD Boundary - Monthly Stock Risk Trend` |
| `547` | `AMDD Boundary - HF Product Stock Queue` |
| `548` | `AMDD Boundary - Stock Change Drilldown` |
| `538` | `AMDD Boundary - Source Trace Coverage` |

Validation script result:

```text
validation_status=ok
```

The validator confirmed:

- dashboard `190` has 11 attached charts;
- datasets `171`-`175` exist and row counts match source tables;
- missing column descriptions: `0`;
- missing column labels: `0`;
- expected charts are attached to dashboard `190`.

## Dashboard Reading Order

1. KPI cards: stock positions modeled, current stock quantity, HFs with
   stockout, HFs near stockout.
2. First Look Summary: one operational row grouping per dashboard bucket.
3. MU Stock Risk Summary: where stockout/near-stockout rows concentrate by MU
   route group.
4. Monthly Stock Risk Trend: how stock risk changes by month.
5. HF Product Stock Queue: one stock-position row per HF/product/month with
   current stock, boundary quantity, stockout-since context, and drill lane.
6. Stock Change Drilldown: current stock, boundary available, apparent
   consumption, and current-above-boundary trend after filtering to an HF,
   product, MU, or month.
7. Issue Class Drilldown and Source Trace Coverage: explain the row and trace
   it back to accepted Task37 handoff sources.

## Open Surface Gaps

The dashboard now has MU route/group context from `ref_core.relationship`
where available. Missing route/group context remains visible as
`Unmapped MU route group`.

Future improvements should be separate accepted work:

- corrective-action/reconciliation template overlay;
- surveillance/case correlation surface;
- settled management mart if management needs a simplified snapshot beyond
  the investigative dashboard.
