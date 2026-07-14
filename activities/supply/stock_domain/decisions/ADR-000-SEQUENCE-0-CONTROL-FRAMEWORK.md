# ADR-000: Accept Sequence 0 Control Framework

Date: 2026-07-12

Status: accepted by the program owner on 2026-07-12.

## Context

The stock-domain program needed a controlled starting point before reopening
routine supply and later reassessing the routine/AMDD meeting point. The main
risk was allowing current contracts, separately built task structures, or
Dashboard 190 to dictate the target model merely because they already exist
and are technically checked.

The Sequence 0 package defines:

- the modeling charter and layer boundaries;
- consumer contexts and shared-versus-specific semantics;
- the current-state evidence baseline;
- controlled vocabulary and assertion status dimensions;
- decision gates and safe defaults;
- an agent working protocol; and
- a two-pass, anti-anchoring routine assessment method.

## Decision

Accept the Sequence 0 control framework as the governing process for the
stock-domain program.

Acceptance means:

1. Sequence 1 may begin as a read-only routine-domain assessment.
2. The assessor must reconstruct routine authority and meaning independently
   from source/reference evidence and user goals before comparing the current
   routine implementation.
3. Existing `accepted` contracts are historical bounded evidence under review,
   not protected target specifications.
4. Durable authority and safety rules continue to apply: do not mutate source
   facts, infer planned scope/identity from observation, guess units or movement
   sides, or hide exceptional evidence.
5. Material business questions not answered by evidence or existing program
   documents must be raised to the program owner.
6. Work should use standard bounded stage-and-commit checkpoints: one coherent
   reviewed decision, assessment result, contract change, or implementation
   slice per commit; no mixed unrelated changes and no ceremonial micro-commits.

Acceptance does not approve candidate glossary definitions, resolve open
stock-policy gates, accept a target logical/physical model, or authorize SQL,
database, or Superset changes beyond later explicitly accepted tasks.

## Consequences

- `SDM-000-sequence-0-control-framework` is closed.
- Sequence 1 starts with `RTN-001-activity-template-authority`.
- The first RTN-001 pass uses source/reference evidence without taking current
  routine object structure as the starting model.
- Current production/database behavior remains unchanged during assessment.
- Open questions are raised only when the repository, source evidence, and
  accepted decisions do not already answer them.

## Accepted Documents

- [Program README](../README.md)
- [Modeling charter](../charter/STOCK_DOMAIN_MODELING_CHARTER.md)
- [Scope and consumers](../charter/STOCK_DOMAIN_SCOPE_AND_CONSUMERS.md)
- [Current-state baseline](../discovery/STOCK_DOMAIN_BASELINE_2026_07.md)
- [Routine assessment brief](../discovery/ROUTINE_DOMAIN_ASSESSMENT_BRIEF.md)
- [Domain glossary](../glossary/STOCK_DOMAIN_GLOSSARY.md)
- [Assertion register](../glossary/STOCK_ASSERTION_REGISTER.md)
- [Decision-gate register](STOCK_DOMAIN_DECISION_GATE_REGISTER.md)
- [Agent working protocol](../runbooks/AGENT_WORKING_PROTOCOL.md)
- [Sequence 0 provenance](../provenance/sequence0_stock_domain_control_framework_2026-07-12.md)
