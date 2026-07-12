# Layer Surface Reconciliation

Date: 2026-07-03

Status: final standing record after the durable-layer closure pass.

The durable rules now live in
[REFERENCE_LIST_LAYERING_CONTRACT.md](/home/hamza/datarun_analytics/scripts/upstream/REFERENCE_LIST_LAYERING_CONTRACT.md).
Use this dated note only to understand how the current supply, product, ICCM,
AMDD, and HF surfaces were conformed, parked, or excluded from inventory input
at the 2026-07-03 standing point.

## Purpose

Record the current layer shape before more supply, ICCM, inventory, ledger, or
BI work starts.

The conclusion is not that AMDD or ICCM need their own upstream extraction
patterns. The conclusion is that some checked candidates are useful transition
surfaces but must not be treated as the durable pattern until they conform to
the layer contract.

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
| `_bridge` | reviewed mapping between source values or identities | `supply_work.supply_product_unit_bridge` |
| `_observed_event` / `_observed_detail` | preferred future names for source-faithful observed event/detail rows | future observed detail surfaces |
| `_event_fact_canonical` | nonconforming for durable work-schema observed surfaces; use only in removal-bound legacy references | `supply_work.supply_routine_stock_event_fact_canonical` |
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

The authoritative checklist and definition of done are in
`REFERENCE_LIST_LAYERING_CONTRACT.md`. Every upcoming activity or template must
still start with the same layer sequence:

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

Conforming a stress-test surface means changing the actual surface contract
where needed:

- SQL build comments and literal status values.
- table/view names or suffixes when the name hides the layer.
- DB object comments.
- check scripts and row-equivalence checks.
- README and disposition entries.

If a live surface cannot conform yet, it must be explicitly parked and must not
become an input to the next layer.

## Surface Standing Map

| surface | current standing | standing rule |
| --- | --- | --- |
| `ref_core.*` minimal spine | validated current shared reference spine | keep narrow scope and do not add campaign/product/ledger rules |
| `ref_core.activity_template_scope` / `ref_core.activity_semantic_role` / `ref_core.activity_template_semantic_role` | generic DataRun activity/template mechanics and declared semantic-role rows landed with AMDD medicine distribution as the first supply work family | use for activity/template eligibility and declared template-role status; do not use as target-list membership and do not add AMDD holder classification, stocktake selection, movement signs, product/unit decisions, or accountability semantics |
| `supply_work.supply_product_unit_bridge` | valid current supply product/unit bridge for profiled routine and AMDD categories | keep as supply bridge contract; do not call it a product master |
| `supply_work.supply_routine_stock_movement_observed_detail` | conforms as observed event/detail rows | keep as source-faithful observed input; do not add reference, authority, product, ledger, completeness, or BI meaning |
| `supply_work.supply_routine_stock_movement_authority_projection` | conforms structurally; name has `authority`, which means projection context, not final authority or custody | keep name and object while SQL/DB comments make the projection meaning clear |
| `supply_work.supply_routine_stock_product_quantity_projection` | conforms structurally as product quantity projection | keep as routine product quantity output, not ledger input until inventory handoff |
| `supply_work.supply_campaign_team_movement_authority_projection` | checked AMDD campaign domain projection; not current inventory input | keep as AMDD domain projection; do not promote AMDD behavior into generic `ref_core` campaign rules by naming or reuse alone |
| `supply_work.supply_campaign_team_movement_product_quantity_projection` | checked AMDD product quantity evidence; embedded observed extraction is transitional | keep as AMDD product quantity projection; before AMDD inventory/ledger, separate observed extraction from authority/product meaning or consume an accepted AMDD observed movement surface |
| `supply_work.supply_hf_reporting_observed_overlay` | downstream observed numerator support, not product/inventory input | keep parked in downstream completeness lane or rename during completeness promotion |
| `supply_work.supply_hf_reporting_completeness_month_mvp` | temporary downstream completeness candidate | keep `_mvp` only while parked; rename/promote only when downstream completeness is accepted |
| `iccm_work.iccm_chv_scope_input` | generated reference candidate | collapse promotable parts into reference relationships/bridges or keep parked |
| `iccm_work.iccm_tfc_chv_authority_input` | generated reference candidate | collapse promotable parts into TFC/CHV relationship pattern or keep parked |
| `iccm_work.iccm_chv_admin_district_input` | generated reference candidate | collapse promotable parts into admin bridge/relationship pattern or keep parked |
| `iccm_work.iccm_observed_work_overlay` | checked observed overlay with reference/context joins | split/demote reference columns or park; future durable observed participation should not own CHV scope, TFC responsibility, or admin district |

## Surface Standing Notes

### Routine Observed Work

`supply_work.supply_routine_stock_movement_observed_detail` is validated as the
active routine observed-work candidate. Assignment-scope context is not carried
on this observed surface.

Standing rule: keep the object as the checked routine observed input.
Assignment-scope context is read by
`supply_work.supply_routine_stock_movement_authority_projection`, not by the
observed detail surface.

### AMDD Campaign Authority

`supply_work.supply_campaign_team_movement_authority_projection` is a checked
AMDD campaign authority candidate. It currently reads the Team value directly
from platform source rows while building authority context.

Standing rule: keep it as a domain projection candidate. Do not treat this
as proof that every campaign/workflow needs a separate source extraction path.

### AMDD Campaign Product Quantity

`supply_work.supply_campaign_team_movement_product_quantity_projection` is a
checked AMDD product quantity candidate. It currently extracts observed
category/quantity detail rows and joins both campaign authority and the product
bridge in one build.

Standing rule: keep the checked 733-row candidate, but treat the embedded
observed extraction as transitional. Open front: before campaign inventory,
ledger, closeout, or BI work, separate observed source extraction from product
quantity meaning or make the projection consume an accepted observed movement
surface.

### ICCM Observed Work Overlay

`iccm_work.iccm_observed_work_overlay` is a checked ICCM observed-work
candidate. It reads active root-event/source lineage from `public.events`,
`public.tall_canonical`, and `public.data_submission`, but it also joins:

- `iccm_work.iccm_chv_scope_input`;
- `iccm_work.iccm_tfc_chv_authority_input`;
- `iccm_work.iccm_chv_admin_district_input`.

Those joins make the overlay useful for the second-slice stress test, but they also
mix observed participation with reference/context meaning. This is the same
class of leak as routine assignment-scope enrichment.

Standing rule: keep the checked overlay as current evidence, but do not use
it as proof that observed extraction owns CHV scope, TFC responsibility, or
admin district context.

### ICCM Reference Candidates

`iccm_chv_scope_input`, `iccm_tfc_chv_authority_input`, and
`iccm_chv_admin_district_input` are reference candidates, not observed work and
not downstream facts. Their names carry the current generated-input status.

Standing rule: if promoted, these should collapse into durable reference
relationships/bridges rather than proliferating one table family for each
activity.

## Closure Outcomes

- The reusable activity onboarding rule and definition of done now live in the
  reference-layer contract.
- Routine observed extraction, authority projection, product bridge, product
  quantity projection, stocktake snapshot selection, and inventory movement
  handoff are conformed. Routine closed-consecutive inferred/apparent period
  inference is checked under the accepted routine inventory/ledger handoff
  contract.
- AMDD campaign authority and product quantity projections are checked. The
  reusable campaign project/activity and template-role mechanics are now
  promoted into `ref_core`; AMDD-specific holder classification, stocktake
  selection, movement signs, product/unit gates, accountability, and closeout
  remain downstream AMDD supply concerns.
- ICCM generated reference candidates and observed overlay are checked and
  parked. They are not durable observed-extraction or downstream contracts.
- HF completeness is parked as a downstream completeness candidate. It is not a
  product, inventory, ledger, or reference-layer input.
- Removal-bound objects remain dependency-clean and must not be used for new
  validation, comparison, or downstream work.

## Open Fronts Before Next Layer

These fronts are open by design. They are not permission to reuse parked
surfaces as inputs.

| front | current status | next safe action |
| --- | --- | --- |
| routine inventory/ledger | accepted handoff contract; snapshot selector, movement handoff, and closed-consecutive period inference built and checked | For routine continuation, pause before completeness/readiness, BI, ICCM stock work, generalized inventory naming, or any decision to infer across nonconsecutive stocktake gaps. |
| AMDD inventory/accountability | current AMDD handoff, selected stocktake, and reconciliation/accountability candidates are built and checked | Next layer is the AMDD/routine campaign-boundary interface. Do not mutate routine inference or treat AMDD quantities as routine truth without a contract. |
| generic activity/template semantic reference mechanics | landed for activity/template scope and declared semantic-role rows | Consume `ref_core.activity_template_scope`, `ref_core.activity_semantic_role`, and `ref_core.activity_template_semantic_role`; do not treat AMDD-specific custody, holder, inventory, or closeout choices as generic activity/template rules. |
| generic campaign custody/inventory model | gated | Promote only after a second campaign or explicit source-authority pass proves reusable custody/accountability semantics. This gate does not block AMDD inventory work. |
| ICCM downstream analytics or product/stock work | parked | Split observed participation from CHV scope, TFC responsibility, and admin-district reference context before accepting any durable downstream surface. |
| HF completeness/readiness | parked downstream candidate | Promote/rename only after a downstream completeness contract is accepted; do not feed product, inventory, or reference work from it. |
| removal-bound historical objects | closed to new work | Use only archive/provenance for human context; do not use them as validation, comparison, or runtime inputs. |

## Out Of Scope

- generic `ref_core` promotion for campaign.
- ITN observed movement before synced submissions/events/tall rows exist.
- BI dashboards or marts.
- Archive cleanup.
- New per-activity observed tables.
