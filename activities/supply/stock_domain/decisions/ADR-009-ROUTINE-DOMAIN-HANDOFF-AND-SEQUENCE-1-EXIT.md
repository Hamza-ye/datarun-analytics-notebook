# ADR-009: Accept Routine Domain Handoff And Close Sequence 1

Date: 2026-07-13

Status: accepted by the program owner after RTN-009 consolidation. This ADR
accepts a technology-neutral modeling input and divergence dispositions; it
does not authorize physical SQL, database, contract, migration, deletion, or
Superset changes.

## Context

RTN-001 through RTN-008 independently reassessed routine source authority,
holder/source meaning, products and units, monthly observation selection,
time, exceptional receipts, HF/month population, and negative/gap treatment.
RTN-009 then consolidated those accepted decisions into a bounded routine fact
handoff and compared them with the current implementation.

That comparison found useful surviving principles as well as material
divergences. Current stored objects are stale relative to growing source data
and contain selection, placeholder-unit/multiplier, completeness, and legacy
inference choices that the accepted routine decisions do not support. They
remain valuable as dated investigative evidence, but are not the target model.

The program owner accepted both RTN-009 recommendations on 2026-07-13.

## Decision

1. Accept
   [ROUTINE_DOMAIN_FACT_HANDOFF.md](../models/ROUTINE_DOMAIN_FACT_HANDOFF.md)
   as the technology-neutral, bounded routine-domain input to later
   stock-domain modeling, retaining every named exclusion and open gate.
2. Accept the RTN-009 divergence dispositions:
   - reuse surviving source-boundary, provenance, layer-separation, formula,
     gap-exclusion, and trace principles;
   - keep current physical objects investigative rather than authoritative;
   and
   - defer correction, replacement, migration, and deprecation to accepted
     contract and thin-slice stages.
3. Close RTN-009 and Sequence 1.
4. Start Sequence 2 as an independent, read-only AMDD-domain reassessment.
   Existing AMDD contracts, materializations, dashboards, and prior work are
   evidence under review, not inherited target specifications.

## Consequences

- Routine facts may enter later conceptual and logical modeling only through
  the accepted handoff and its explicit qualifications.
- Routine primaquine enters that handoff in tablet base unit with receipt
  strip ×10 and stocktake ×1; this does not establish AMDD units.
- No current routine or mixed AMDD/routine object is certified by this ADR.
- Parked product-applicability, due/finality, opening/reset, as-of,
  correction, stockout, replenishment, and operational-case gates remain
  open at their documented later triggers.
- No routine SQL, database object, existing contract, or Superset surface is
  changed at Sequence 1 exit.
- Sequence 2 must establish AMDD authority, lanes, identities, grains, time,
  accountability coverage, and boundary meaning independently before any
  shared stock-domain model is proposed.

## Evidence

- [Accepted routine handoff](../models/ROUTINE_DOMAIN_FACT_HANDOFF.md)
- [RTN-009 handoff and divergence assessment](../provenance/rtn009_routine_handoff_divergence_assessment_2026-07-13.md)
- [RTN-009 reproducible profile](../discovery/sql/14_profile_rtn_009_current_implementation_divergence.sql)
- [Decision gate register](STOCK_DOMAIN_DECISION_GATE_REGISTER.md)
