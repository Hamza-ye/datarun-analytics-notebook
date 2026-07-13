# ADR-011: Accept AMDD Holder And Counterparty Identity Roles

Date: 2026-07-13

Status: accepted by the program owner after AMDD-004 independent
reconstruction and source-read-only local-mirror profiling. This ADR accepts
bounded identity, relationship, and holder-context treatments only. It does
not authorize implementation or accept product/UOM rules, movement direction
or effect, stocktake selection, observed custody, accountability arithmetic,
or a campaign-boundary equation.

## Context

AMDD-004 reconstructed assignment ceiling, target-holder, declared store,
assigned Team, selected Team, managed-Team reach, and mixed stocktake-holder
contexts without using submission presence to define planned identity.

The evidence distinguishes 1,326 explicit target contexts, 29 explicit
store/issuing contexts, and one property-less cross-lane work/access context.
It also shows that assignment ceiling is not universally physical store
identity, that Team capabilities are assignment/activity scoped, and that the
January assignment properties are an ad hoc campaign manifest rather than a
durable platform contract.

Ten explicit store Teams also hold 38 explicit HF-distribution assignments.
Team `2301 / ViYihOB78qE` has the platform's sole configured self-selectability
edge and no active `wh_team_*` submission. Absence of observed use does not
invalidate or weaken that configured relationship.

The program owner accepted all six AMDD-004 treatments on 2026-07-13.

## Decision

1. Keep assignment ceiling, target-holder org unit, declared store org unit,
   assigned Team, selected Team, user, and relationship identities separate at
   their natural grains. Submission facts remain observations only.
2. For the January campaign reconstruction, use the exact eligible-template
   bundle plus the assignment party manifest to identify explicit target and
   store/issuing contexts. Treat the manifest as campaign-specific provenance,
   not a permanent JSON contract or observed stock.
3. Keep Team capabilities assignment/activity scoped. Preserve same-Team-UID
   cross-lane configuration, separate-Team-UID user occupancy, and distinct
   source/destination assignment contexts when the same Team UID occupies both
   roles.
4. Model a store/issuing stock context as campaign + declared store UID + store
   Team UID, with assignment retained as provenance/access. An explicit
   `wh_management` Team is accountable for its assigned/planned campaign stock
   and intended issuing work, but that plan does not establish observed
   custody, quantity, or movement effect. Preserve the 29 evidenced one-Team
   contexts without creating a general cardinality rule, and preserve the
   property-less cross-lane assignment without duplicating the explicit
   `1705 / yEUPyEz7vf4` store plan.
5. Treat `team_managed_teams` as configured selectability/sync-access and
   topology evidence. Preserve the 36 manifest-only target/store links with
   explicit gap status and preserve Team `2301`'s self-edge regardless of
   submission presence. Relationship evidence alone establishes neither
   movement direction nor observed custody.
6. Classify `wh_stocktake_901` holder context from the exact assignment's
   companion-template bundle and explicit party/store context. Keep target,
   store, property-less cross-lane, historical, and unresolved states
   separate. The later contract/thin-slice rebuild must reclassify the four
   currently target-labeled store-context submissions with reconciliation.
   Publish this evidence only as `current_configuration_reconstruction` and
   carry the normalized, version-aware topology/plan interface into Sequences
   5 through 7.

## Consequences

- AMDD-004 closes.
- AMDD-005 is the next bounded read-only pass: product identity, raw quantity,
  UOM, and stock-effect readiness.
- Current AMDD physical objects remain investigative and are not certified or
  changed by this decision.
- Exact historical January topology remains unavailable; the reconstruction
  must retain `historical_configuration_complete=false`.
- Product applicability, UOM conversions, movement sides/signs/effective time,
  stocktake selection, accountability coverage, and campaign opening/reset
  semantics remain in their named owning gates.
- The January `assignment.properties_map` representation is not frozen as the
  future normalized topology/plan contract.

## Evidence

- [AMDD-004 assessment](../provenance/amdd004_holder_counterparty_identity_role_assessment_2026-07-13.md)
- [AMDD-004 identity profile](../discovery/sql/16_profile_amdd_004_holder_counterparty_identity_role.sql)
- [AMDD-004 context/cardinality/shared-template profile](../discovery/sql/17_profile_amdd_004_context_cardinality_shared_template_compatibility.sql)
- [Sequence 2 assessment brief](../discovery/AMDD_DOMAIN_ASSESSMENT_BRIEF.md)
- [Decision-gate register](STOCK_DOMAIN_DECISION_GATE_REGISTER.md)
