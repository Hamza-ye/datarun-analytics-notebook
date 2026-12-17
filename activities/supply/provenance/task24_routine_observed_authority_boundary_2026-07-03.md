# Task 24 Routine Observed Authority Boundary Cleanup

Date: 2026-07-03

Status: built and checked in `datarun_meta`.

## Purpose

Remove routine assignment-scope reference context from the observed extraction
surface without creating a new routine table family.

This subwave corrects only the routine leak identified in
[../../upstream/LAYER_SURFACE_RECONCILIATION_2026-07-03.md](../../../upstream/LAYER_SURFACE_RECONCILIATION_2026-07-03.md).
AMDD embedded observed extraction and ICCM observed-overlay reference joins
remain separate cleanup targets.

## SQL Changes

- [`22_build_supply_routine_stock_movement_observed_detail.sql`](../scripts/22_build_supply_routine_stock_movement_observed_detail.sql)
  - removed the `ref_core.relationship` assignment-scope join;
  - removed actor-team, stock org-unit authority context,
    district/governorate rollups, and roster-match columns from the observed
    event fact;
  - kept event/submission/tall lineage, source values, parsed quantities, and
    source-quality flags.
- [`24_build_supply_routine_stock_movement_authority_projection.sql`](../scripts/24_build_supply_routine_stock_movement_authority_projection.sql)
  - now reads routine assignment-scope context from `ref_core.relationship`;
  - preserves existing authority output columns used downstream.
- [`38_build_supply_routine_stock_product_quantity_projection.sql`](../scripts/38_build_supply_routine_stock_product_quantity_projection.sql)
  - now gets stock/team context through the authority projection.
- `00_profile_rdt_product_source_quantity_context_assumptions.sql`
  - now joins the authority projection when it needs stock org-unit context.

## Boundary

Observed extraction owns submitted event/value lineage and source quality.
Assignment-scope context is reference/authority context and belongs in the
routine authority projection.

No new observed table was added for this correction.

## Remaining Wave 2 Work

- AMDD product quantity still embeds observed detail extraction.
- ICCM observed overlay still carries CHV scope, TFC authority, and
  admin-district context.
- A later subwave should decide whether the remaining supply/ICCM observed
  shape can be generalized without creating one table per activity.

## Validation

Executed against `datarun_meta` on 2026-07-03:

- [`22_build_supply_routine_stock_movement_observed_detail.sql`](../scripts/22_build_supply_routine_stock_movement_observed_detail.sql)
- [`23_check_supply_routine_stock_movement_observed_detail.sql`](../scripts/23_check_supply_routine_stock_movement_observed_detail.sql)
- [`24_build_supply_routine_stock_movement_authority_projection.sql`](../scripts/24_build_supply_routine_stock_movement_authority_projection.sql)
- [`25_check_supply_routine_stock_movement_authority_projection.sql`](../scripts/25_check_supply_routine_stock_movement_authority_projection.sql)
- [`38_build_supply_routine_stock_product_quantity_projection.sql`](../scripts/38_build_supply_routine_stock_product_quantity_projection.sql)
- [`39_check_supply_routine_stock_product_quantity_projection.sql`](../scripts/39_check_supply_routine_stock_product_quantity_projection.sql)
- [`35_profile_supply_product_unit_conventions.sql`](../scripts/35_profile_supply_product_unit_conventions.sql)

Observed detail:

| check | result |
| --- | ---: |
| observed rows | 42,795 |
| receipt root/detail rows | 76 / 182 |
| stocktake root/detail rows | 6,039 / 36,498 |
| source event deltas | 0 |
| duplicate event/source-row keys | 0 |
| forbidden reference/context columns | 0 |

Routine authority projection:

| check | result |
| --- | ---: |
| projection rows | 36,680 |
| receipt rows | 182 |
| stocktake rows | 36,498 |
| rows missing assignment-scope context | 0 |
| unresolved authority rows | 0 |

Routine product quantity projection:

| check | result |
| --- | ---: |
| projection rows | 36,680 |
| missing authority projection joins | 0 |
| unresolved product quantity rows | 0 |
| check failures | 0 |

RDT profile after the context-source move:

| check | result |
| --- | ---: |
| RDT detail rows | 6,805 |
| unexpected source-context rows | 0 |
| source quantity context mismatches | 0 |
| non-OK quantity rows | 0 |
| non-OK commodity rows | 0 |
