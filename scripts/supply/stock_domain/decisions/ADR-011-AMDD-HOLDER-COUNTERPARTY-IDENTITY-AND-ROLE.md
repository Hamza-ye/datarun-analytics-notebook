# ADR-011: Accept AMDD Holder And Counterparty Identity Roles

Date: 2026-07-13

Status: accepted by the program owner after AMDD-004 independent
reconstruction and source-read-only local-mirror profiling. This ADR accepts
bounded identity, relationship, and holder-context treatments.

## Context

AMDD-004 reconstructed assignment ceiling, target-holder, store,
assigned Team, selected Team, managed-Team reach, and mixed stocktake-holder
contexts without using submission presence to define planned identity.

The exact current form/permission bundles distinguish 1,326 target-only
contexts, 29 store-only/issuing contexts, and one cross-lane work/access
context.
It also shows that assignment ceiling is not universally physical store
identity, that Team capabilities are assignment/activity scoped, and that the
January assignment properties are an ad hoc campaign manifest rather than a
durable platform contract.

Ten store-only Teams also hold 38 target-only assignments.
Team `2301 / ViYihOB78qE` has the platform's sole configured self-selectability
edge and no active `wh_team_*` submission. Absence of observed use does not
invalidate or weaken that configured relationship.

The program owner accepted all six AMDD-004 treatments on 2026-07-13.

## Decision

1. Keep assignment ceiling, target-holder org unit, store org unit,
   assigned Team, selected Team, user, and relationship identities separate at
   their natural grains. Submission facts remain observations only.
2. For the current campaign reconstruction, classify target-only,
   store-only/issuing, cross-lane, and middle-chain assignment contexts from the
   exact eligible-template bundle. The January manifest party labels corroborate
   this classification but have no role-selection effect.
3. Keep Team capabilities assignment/activity scoped. Preserve same-Team-UID
   cross-lane configuration, separate-Team-UID user occupancy, and distinct
   source/destination assignment contexts when the same Team UID occupies both
   roles.
4. Model a store/issuing stock context as campaign + store-only assignment
   target UID + store Team UID, with assignment retained as provenance/access.
   The store Team carries the planned accountability and issuing-work role for
   its campaign context. Preserve the 29 evidenced one-Team contexts without
   creating a general cardinality rule, and preserve the cross-lane
   assignment without duplicating the explicit `1705 / yEUPyEz7vf4` store
   context.
5. Treat `team_managed_teams` as configured selectability/sync-access and
   topology evidence. Native relations reconstruct 1,290 target-to-store
   contexts; preserve the 36 additional January campaign-plan store references
   with explicit source/gap status. Preserve Team `2301`'s self-edge regardless
   of submission presence.
6. Classify `wh_stocktake_901` holder context from the exact assignment's
   companion-template bundle. Keep target-only, store-only, cross-lane,
   historical, and unresolved states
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
- The January `assignment.properties_map` representation is not frozen as the
  future normalized topology/plan contract.

## Evidence

- [AMDD-004 assessment](../provenance/amdd004_holder_counterparty_identity_role_assessment_2026-07-13.md)
- [AMDD-004 identity profile](../discovery/sql/16_profile_amdd_004_holder_counterparty_identity_role.sql)
- [AMDD-004 context/cardinality/shared-template profile](../discovery/sql/17_profile_amdd_004_context_cardinality_shared_template_compatibility.sql)
- [Sequence 2 assessment brief](../discovery/AMDD_DOMAIN_ASSESSMENT_BRIEF.md)
- [Decision-gate register](STOCK_DOMAIN_DECISION_GATE_REGISTER.md)
