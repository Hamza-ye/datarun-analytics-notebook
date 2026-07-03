# Layer Surface Reconciliation

Date: 2026-07-03

Status: docs-only current-standing reconciliation. No SQL objects changed.

## Purpose

Settle the current layer shape before more supply, ICCM, inventory, ledger, or
BI work starts.

The problem is not that AMDD or ICCM need their own upstream extraction
patterns. The problem is that current validated candidates mix layer
responsibilities in a few places. Those candidates can stay as checked
transition surfaces, but they should not be treated as the durable pattern.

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
| `_observed_overlay` | observed participation overlay; may be transitional if it carries reference context | `iccm_work.iccm_observed_work_overlay` |
| `_mvp` | temporary downstream candidate only | `supply_work.supply_hf_reporting_completeness_month_mvp` |
| `_input` | generated reference candidate that should later collapse into reviewed reference relationships/bridges if promoted | `iccm_work.iccm_chv_scope_input` |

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
- Treat `*_input` names as generated candidate inputs, not final durable facts.

## Current Leaks To Reconcile

### Routine Observed Work

`supply_work.supply_routine_stock_event_fact_canonical` is validated as the
active routine observed-work candidate. Wave 2a removed the
`ref_core.relationship` assignment-scope join from this observed surface.

Current standing: keep the object as the checked routine observed input.
Assignment-scope context is read by
`supply_work.supply_routine_stock_movement_authority_projection`, not by the
observed event fact.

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

### ICCM Observed Work Overlay

`iccm_work.iccm_observed_work_overlay` is a checked ICCM observed-work
candidate. It reads active root-event/source lineage from `public.events`,
`public.tall_canonical`, and `public.data_submission`, but it also joins:

- `iccm_work.iccm_chv_scope_input`;
- `iccm_work.iccm_tfc_chv_authority_input`;
- `iccm_work.iccm_chv_admin_district_input`.

Those joins make the overlay useful for the second-slice MVP, but they also
mix observed participation with reference/context meaning. This is the same
class of leak as routine assignment-scope enrichment.

Current standing: keep the checked overlay as current evidence, but do not use
it as proof that observed extraction owns CHV scope, TFC responsibility, or
admin district context.

### ICCM Reference Candidates

`iccm_chv_scope_input`, `iccm_tfc_chv_authority_input`, and
`iccm_chv_admin_district_input` are reference candidates, not observed work and
not downstream facts. Their names carry the current generated-input status.

Current standing: if promoted, these should collapse into durable reference
relationships/bridges rather than proliferating one table family for each
activity.

## Waves

Wave 1, committed in supply docs:

- Record the layer rule, naming rules, and current leaks.
- Update active docs so inventory/ledger is no longer named as the next move.
- Keep all validated SQL outputs unchanged.

Wave 1b, this commit:

- Move this reconciliation note to upstream scope.
- Add ICCM observed overlay and reference candidates to the reconciliation map.
- Keep all validated SQL outputs unchanged.

Wave 2a, routine boundary cleanup:

- Move routine assignment-scope enrichment out of the observed extraction
  boundary and into the routine authority projection.
- Keep all routine SQL object names stable; no new routine table family.
- Re-run routine observed, authority, and product checks.

Wave 2b, remaining SQL/docs wave:

- Decide the minimal observed extraction surface shape that can serve remaining
  supply and ICCM needs without creating one table per activity.
- Refactor AMDD product quantity to consume observed rows instead of extracting
  them inside the product projection.
- Refactor or demote ICCM observed overlay reference columns so observed
  extraction does not own CHV scope, TFC responsibility, or admin district.
- Re-run AMDD and ICCM checks and prove row/quantity or row/participation
  equivalence.

Wave 3:

- Resume inventory/ledger or ICCM downstream handoffs only after Wave 2 has a
  settled observed extraction and projection contract.

## Out Of Scope

- `ref_core` promotion for campaign.
- ITN observed movement before synced submissions/events/tall rows exist.
- BI dashboards or marts.
- Archive cleanup.
- New per-activity observed tables.
