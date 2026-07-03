# Layer Surface Reconciliation

Date: 2026-07-03

Status: active closure map after routine Wave 2a. Earlier versions of this note
were docs-only; routine SQL has since changed, and the remaining waves must
bring live docs, SQL comments, DB comments, names, and dispositions into the
same layer convention.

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

The durable naming convention is now part of
[REFERENCE_LIST_LAYERING_CONTRACT.md](/home/hamza/datarun_analytics/scripts/upstream/REFERENCE_LIST_LAYERING_CONTRACT.md).

Names are not a documentation haircut. They are part of the contract because
they tell future work which layer owns a surface. They must not overstate
semantic authority. Words such as `canonical`, `authority`, `fact`, `registry`,
and `master` are reserved for narrow meanings in the reference-layer contract.
A surface is not closed until the table/view name, SQL comments, DB comments,
disposition lane, checks, and docs all tell the same layer story.

Current table names are acceptable only when their suffix matches their layer:

| suffix | use for | example |
| --- | --- | --- |
| `_bridge` | reviewed mapping between source values or identities | `product_work.supply_product_unit_bridge` |
| `_observed_event` / `_observed_detail` | preferred future names for source-faithful observed event/detail rows | future observed detail surfaces |
| `_event_fact_canonical` | existing accepted name only when `canonical` means platform canonical-projection lineage, not domain truth | `supply_work.supply_routine_stock_event_fact_canonical` |
| `_observed_participation` | preferred future name for root-event, submission, or entity/period observed numerator rows | future observed participation surfaces |
| `_authority_projection` | observed rows joined to reference/context authority | `supply_work.supply_routine_stock_movement_authority_projection` |
| `_product_quantity_projection` | product bridge plus raw/base-unit quantities | `supply_work.supply_routine_stock_product_quantity_projection` |
| `_observed_overlay` | transitional observed participation overlay; not durable if it carries reference context | `iccm_work.iccm_observed_work_overlay` |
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
- Do not copy `canonical` into future names unless the word means source
  canonical-projection lineage. It must not mean "settled business truth".

## Future Activity Onboarding Rule

Every upcoming activity or template must start with the same layer sequence:

```text
domain question
-> source authority declaration
-> platform observed extraction from metadata + active submissions/events/tall
-> reference bridge/relationship/target-list, when needed
-> authority projection, when observed rows need reviewed reference context
-> product quantity projection, when product/unit/base quantity is needed
-> inventory/ledger or downstream contract, only after the lower layers settle
```

Activity, template, movement type, observed lane, work type, source quantity
context, and quality status should normally be columns. They should become table
names only when the business concept has a different layer grain. This is the
guardrail against each future activity creating its own observed extraction
family.

Conforming an MVP means changing the actual surface contract where needed:

- SQL build comments and literal status values.
- table/view names or suffixes when the name hides the layer.
- DB object comments.
- check scripts and row-equivalence checks.
- README and disposition entries.

If a live surface cannot conform yet, it must be explicitly parked and must not
become an input to the next layer.

## Current Closure Map

| surface | current standing | closure target |
| --- | --- | --- |
| `ref_core.*` minimal spine | validated current shared reference spine, but live comments still say MVP | promote wording to current minimal spine; keep narrow scope and do not add campaign/product/ledger rules |
| `product_work.supply_product_unit_bridge` | valid current product/unit bridge for profiled routine and AMDD categories, but live comment still says MVP | promote wording to current bridge contract; do not call it a product master |
| `supply_work.supply_routine_stock_event_fact_canonical` | conforms structurally as observed event/detail rows; name has `canonical`, which must remain limited to platform canonical-projection lineage | keep or rename in Wave 2b after review; either way remove stale MVP wording and make the limited `canonical` meaning explicit in SQL/DB comments |
| `supply_work.supply_routine_stock_movement_authority_projection` | conforms structurally after Wave 2a; name has `authority`, which must remain projection context, not final authority or custody | keep name and object if SQL/DB comments make the projection meaning clear; remove stale MVP wording and review warning method labels |
| `supply_work.supply_routine_stock_product_quantity_projection` | conforms structurally as product quantity projection | keep as routine product quantity output, not ledger input until inventory handoff |
| `supply_work.supply_campaign_team_movement_authority_projection` | checked AMDD campaign domain projection; not inventory path; `authority_slice` still carries `_mvp` | park as stress-test projection or rename slice/comment values after reference checks |
| `supply_work.supply_campaign_team_movement_product_quantity_projection` | checked AMDD product quantity evidence; embedded observed extraction is transitional | park as stress-test projection or refactor to consume an accepted observed surface before inventory/ledger |
| `supply_work.supply_hf_reporting_observed_overlay` | downstream observed numerator support, not product/inventory input | keep parked in downstream completeness lane or rename during completeness promotion |
| `supply_work.supply_hf_reporting_completeness_month_mvp` | temporary downstream completeness candidate | keep `_mvp` only while parked; rename/promote only when downstream completeness is accepted |
| `iccm_work.iccm_chv_scope_input` | generated reference candidate | collapse promotable parts into reference relationships/bridges or keep parked |
| `iccm_work.iccm_tfc_chv_authority_input` | generated reference candidate | collapse promotable parts into TFC/CHV relationship pattern or keep parked |
| `iccm_work.iccm_chv_admin_district_input` | generated reference candidate | collapse promotable parts into admin bridge/relationship pattern or keep parked |
| `iccm_work.iccm_observed_work_overlay` | checked observed overlay with reference/context joins | split/demote reference columns or park; future durable observed participation should not own CHV scope, TFC responsibility, or admin district |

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

Wave 1, docs-only convention and closure map:

- Promote the future activity layer/naming convention into the reference
  contract.
- Record the current closure map for all live supply, ICCM, product, and
  `ref_core` MVP-derived surfaces.
- Keep SQL objects unchanged.

Wave 2a, routine boundary cleanup, completed:

- Move routine assignment-scope enrichment out of the observed extraction
  boundary and into the routine authority projection.
- Keep all routine SQL object names stable; no new routine table family.
- Re-run routine observed, authority, and product checks.

Wave 2b, current shared/routine conformance wave:

- Remove stale MVP wording from accepted `ref_core`, product bridge, and routine
  SQL/DB comments where the layer contract is already settled.
- Review over-strong words such as `canonical` and `authority` in current names.
  Keep them only where comments/checks make the limited layer meaning explicit;
  otherwise rename in the same conformance wave.
- Re-run ref_core, product, and routine checks.

Wave 3, AMDD campaign closure:

- Decide whether AMDD remains a parked stress-test projection or re-enters as a
  current path input.
- If parked, make SQL comments, DB comments, docs, and literal slice names say
  parked stress-test/domain projection.
- If re-entered, separate observed extraction from product quantity before any
  inventory/ledger handoff.

Wave 4, ICCM durable boundary:

- Decide the minimal observed extraction surface shape that can serve remaining
  supply and ICCM needs without creating one table per activity.
- Refactor or demote ICCM observed overlay reference columns so observed
  extraction does not own CHV scope, TFC responsibility, or admin district.
- Re-run AMDD and ICCM checks and prove row/quantity or row/participation
  equivalence.

Wave 5, downstream candidate closure:

- Keep HF completeness outside product/inventory unless a downstream handoff
  explicitly consumes it.
- Promote/rename the completeness candidate only when the downstream
  completeness contract is accepted; otherwise keep it explicitly parked.

Wave 6, final audit:

- Run disposition, dependency, stale-name, DB object comment, and row-count
  checks.
- Inventory/ledger or ICCM downstream handoffs resume only after the live
  surfaces no longer look like unfinished MVPs unless they are explicitly
  parked.

## Out Of Scope

- `ref_core` promotion for campaign.
- ITN observed movement before synced submissions/events/tall rows exist.
- BI dashboards or marts.
- Archive cleanup.
- New per-activity observed tables.
