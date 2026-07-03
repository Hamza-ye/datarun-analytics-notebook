# Task 24: Supply Layer Surface Reconciliation

Date: 2026-07-03

Status: docs-only current-standing reconciliation. No SQL objects changed.

## Purpose

Settle the current layer shape before inventory or ledger work starts.

The problem is not that AMDD needs its own upstream pattern. The problem is
that current validated candidates mix layer responsibilities in a few places.
Those candidates can stay as checked transition surfaces, but they should not
be treated as the durable pattern.

## Layer Rule

Use one platform observed extraction pattern:

```text
public.data_submission
+ public.events
+ public.tall_canonical
+ public.canonical_element / metadata
```

Then add meaning by layer:

| layer | owns | must not own |
| --- | --- | --- |
| observed extraction | active submission/event/value lineage, raw source values, field role, source quality | `ref_core` scope, product bridge, movement signs, balances |
| reference layer | durable identity, target lists, relationships, exact bridges | product units, observed detail extraction, inventory math |
| authority projection | observed rows joined to reviewed reference/context | product/base-unit meaning, ledger balances |
| product quantity projection | raw quantity plus product bridge and base-unit quantity | source extraction rules, reference promotion, consumption |
| inventory/ledger | signs, windows, stocktake selection, reconciliation | source identity rules or product bridge definitions |

## Naming Rules

Current table names are acceptable when their suffix matches their layer:

| suffix | use for | example |
| --- | --- | --- |
| `_bridge` | reviewed mapping between source values or identities | `product_work.supply_product_unit_bridge` |
| `_event_fact_canonical` | source-faithful observed event/detail rows | `supply_work.supply_routine_stock_event_fact_canonical` |
| `_authority_projection` | observed rows joined to reference/context authority | `supply_work.supply_routine_stock_movement_authority_projection` |
| `_product_quantity_projection` | product bridge plus raw/base-unit quantities | `supply_work.supply_routine_stock_product_quantity_projection` |
| `_observed_overlay` | observed participation overlay, not product detail | `supply_work.supply_hf_reporting_observed_overlay` |
| `_mvp` | temporary downstream candidate only | `supply_work.supply_hf_reporting_completeness_month_mvp` |

Naming rules for future work:

- Use layer nouns, not activity-specific names, unless the concept itself is
  activity-specific.
- Carry `activity_uid`, `template_uid`, `movement_type`, and source context as
  data columns instead of creating one table per activity/template.
- Do not use `campaign` to mean product, inventory, or reference. In current
  names it means campaign team movement context.
- Do not promote a work-schema projection into `ref_core` by naming alone.
- Do not add `_fact`, `_projection`, `_bridge`, or `_mvp` if the object does not
  follow that layer responsibility.

## Current Leaks To Reconcile

### Routine Observed Work

`supply_work.supply_routine_stock_event_fact_canonical` is validated as the
active routine observed-work candidate, but it currently joins
`ref_core.relationship` for assignment-scope enrichment. That enrichment is
reference/context meaning and should move behind the authority projection
boundary in a later SQL wave.

Current standing: keep the object as the checked routine input, but do not use
its assignment-scope columns as proof that observed extraction owns reference
context.

### AMDD Campaign Authority

`supply_work.supply_campaign_team_movement_authority_projection` is a checked
AMDD campaign authority candidate. It currently reads the Team value directly
from platform source rows while building authority context.

Current standing: keep it as a domain projection candidate. Do not treat this
as proof that every campaign/workflow needs a separate source extraction path.

### AMDD Campaign Product Quantity

`supply_work.supply_campaign_team_movement_product_quantity_projection` is a
checked AMDD product quantity candidate. It currently extracts observed
category/quantity detail rows and joins both campaign authority and the product
bridge in one build.

Current standing: keep the checked 733-row candidate, but treat the embedded
observed extraction as transitional. A later SQL wave should separate observed
source extraction from product quantity meaning or make the projection consume
an accepted observed movement surface.

## Waves

Wave 1, this commit:

- Record the layer rule, naming rules, and current leaks.
- Update active docs so inventory/ledger is no longer named as the next move.
- Keep all validated SQL outputs unchanged.

Wave 2, next SQL wave:

- Decide the minimal observed movement surface shape that can serve routine and
  AMDD without creating one table per activity.
- Move routine assignment-scope enrichment out of the observed extraction
  boundary, or explicitly demote those columns from the observed contract.
- Refactor AMDD product quantity to consume observed rows instead of extracting
  them inside the product projection.
- Re-run routine and AMDD checks and prove row/quantity equivalence.

Wave 3:

- Resume inventory/ledger handoff only after Wave 2 has a settled observed
  extraction and projection contract.

## Out Of Scope

- `ref_core` promotion for campaign.
- ITN observed movement before synced submissions/events/tall rows exist.
- BI dashboards or marts.
- Archive cleanup.
- New per-activity observed tables.
