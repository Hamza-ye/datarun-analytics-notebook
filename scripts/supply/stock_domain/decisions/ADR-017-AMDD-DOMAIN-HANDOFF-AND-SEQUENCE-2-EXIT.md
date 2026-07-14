# ADR-017: Accept AMDD Domain Handoff And Close Sequence 2

Date: 2026-07-14

Status: accepted consolidation of ADR-010 through ADR-016. It introduces no
new business meaning and authorizes no physical SQL, migration, deletion, or
Superset change.

## Decision

1. Accept [AMDD_DOMAIN_FACT_HANDOFF.md](../models/AMDD_DOMAIN_FACT_HANDOFF.md)
   as the technology-neutral AMDD input to shared stock-domain modeling.
2. Accept its current-work disposition matrix: retain existing work as the
   starting point, reuse surviving structures, apply narrow accepted
   corrections, add required companion statuses/evidence, and keep unsupported
   claims unavailable.
3. Close AMDD-010 and Sequence 2. No additional AMDD assessment gate may be
   inserted before shared modeling.
4. Start Sequence 3 shared conceptual modeling using the accepted routine and
   AMDD handoffs.

## Consequences

- Routine and AMDD may meet by shared fact family, not by collapsing their
  source identities or copying one physical schema.
- Current Task35/Task36 and lower AMDD surfaces are not discarded, but their
  numerical rows remain investigative until accepted contracts and a thin
  slice apply the documented corrections.
- Missing historical topology, correction history, middle-chain direction,
  complete store closeout, applicability, and policy meanings remain explicit
  limitations routed to their planned later owners.
- The next work is the Sequence 3 conceptual model, not another routine/AMDD
  assessment.

## Evidence

- [AMDD handoff](../models/AMDD_DOMAIN_FACT_HANDOFF.md)
- [Sequence 2 assessment brief](../discovery/AMDD_DOMAIN_ASSESSMENT_BRIEF.md)
- [AMDD-009 retained boundary review](../provenance/amdd009_campaign_boundary_middle_chain_review_2026-07-14.md)
- [Decision register](STOCK_DOMAIN_DECISION_GATE_REGISTER.md)
