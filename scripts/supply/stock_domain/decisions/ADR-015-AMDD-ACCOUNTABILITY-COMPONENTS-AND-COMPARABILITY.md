# ADR-015: Accept AMDD Accountability Components And Comparability

Date: 2026-07-14

Status: accepted by the program owner after AMDD-008 evidence profiling and
clarification of conditional calculation availability. This ADR authorizes no
physical implementation.

## Context

AMDD-008 conserves all 17,542 normal-lane source detail events and reconstructs
target-holder, distribution-Team, and store-point components under ADR-011
through ADR-014.

The phrase `component usable` is a present row-level predicate, not a deferred
business question. A component is usable when it is observed, its party,
product, and unit meanings are accepted, and its aggregation is safe. Missing
or review-required source evidence cannot be reconstructed from current
repository context.

## Decision

1. Accept component cells at campaign + accepted party context + product +
   base-unit grain with complete source trace.
2. Carry target delivery, damaged/expired removal, and stock observation as
   separate components. AMDD-009 owns target boundary arithmetic.
3. Populate the distribution-Team recorded-component difference only when
   issue, delivery, and return components are all usable:

   ```text
   recorded issue to Team
   - recorded delivery by Team
   - recorded return from Team
   ```

   It is an analytical recorded-component difference, not final discrepancy
   or responsibility.
4. Populate store recorded net Team outflow only when issue and return are both
   usable:

   ```text
   recorded issue to Team - recorded return from Team
   ```

   It is not store closeout. Store observation remains a separate component.
5. Preserve unit-unresolved, repeated-line, competing-observation, no-detail,
   and component-subset statuses. Absence is not zero, a missing obligation, or
   a completeness failure.
6. Reuse Task35's lane/grain and trace structure as the starting implementation
   candidate. Later contract/thin-slice work owns its bounded corrections.

## Availability Contract

The later logical contract and implementation must include these calculations
and their availability/status fields. On the current evidence:

- 81 Team/product cells support the Team recorded-component difference; 20
  remain aggregation-review-required and 468 remain component subsets;
- 53 store/product cells support recorded net Team outflow; 21 remain
  aggregation-review-required and 76 remain component subsets.

Future accepted source facts or explicit corrections may make a cell usable on
replay. If no such evidence ever arrives, that historical cell permanently has
no numeric residual/net. This is a supported-claim boundary, not postponed
implementation.

## Consequences

- AMDD-008 closes.
- Current Task35 arithmetic remains investigative until later contract,
  thin-slice, and implementation work applies the accepted predicates.
- AMDD-009 becomes active immediately and owns campaign boundary meaning and
  the parked middle-chain evidence.

## Evidence

- [AMDD-008 assessment](../provenance/amdd008_accountability_components_comparability_assessment_2026-07-14.md)
- [AMDD-008 profile](../discovery/sql/21_profile_amdd_008_accountability_components_comparability.sql)
- Program-owner conditional acceptance and clarification received 2026-07-14
