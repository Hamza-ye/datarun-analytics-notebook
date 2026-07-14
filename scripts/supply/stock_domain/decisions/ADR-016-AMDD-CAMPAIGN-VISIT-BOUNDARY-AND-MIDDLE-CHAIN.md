# ADR-016: Accept AMDD Campaign Visit Boundary And Middle-Chain Disposition

Date: 2026-07-14

Status: accepted from the existing Task35/Task36 review, ADR-011 through
ADR-015, and the program owner's confirmed campaign-visit sequence. This ADR
authorizes no physical implementation.

## Decision

1. Retain the existing target-HF visit boundary concept:

   ```text
   remaining consumable stocktake + campaign receipt
   ```

   This derived quantity is the accepted official routine opening stock after
   the campaign visit. It becomes effective after the campaign delivery on the
   recorded visit date while retaining its AMDD campaign context and component
   trace. It is not a newly observed combined fact or a reconstruction of the
   preceding ledger, and this decision does not by itself establish a
   reset/correction that supersedes another position.
2. Carry damaged/expired quantity as separate cleanup evidence. The damage is
   recorded before the remaining-consumable stocktake and must not be
   subtracted again.
3. Reuse the Task35 target lane and Task36 side-by-side boundary structure as
   implementation candidates. Later contracts/builds must apply ADR-011
   holder context, ADR-012 unit readiness, ADR-013 observation competition,
   ADR-014 party/time semantics, and ADR-015 aggregation/availability rules.
4. Publish the official routine opening-stock projection only at
   HF/product/base-unit grain when the remaining-consumable stocktake and
   campaign receipt are both usable and belong to the same accepted campaign
   visit date. Preserve absent, competing, unit-unresolved, aggregation-review,
   and visit-date mismatch states without replacing them with zero or an
   authoritative opening quantity.
5. Preserve the 172 parked middle-chain details without certified direction,
   stock effect, or double counting. They do not block the target-HF boundary,
   but complete store opening/closeout remains unavailable until authoritative
   linking or corrective evidence exists.
6. Keep Task35/Task36 numerical outputs investigative until later contract,
   thin-slice, and implementation stages replay the accepted corrections. Do
   not introduce another Sequence 2 assessment gate.

## Consequences

- AMDD-009 closes without a replacement boundary model.
- Task36's existing “context only” restriction is a narrow semantic
  divergence: later contracts must expose the accepted official routine
  opening-stock projection while preserving its AMDD context, components,
  date, coverage, and trace qualifications.
- AMDD-010 becomes active and is the final Sequence 2 responsibility.
- AMDD-010 must consolidate reuse, narrow correction, companion status, and
  unavailable-claim dispositions once, then Sequence 3 starts immediately.

## Evidence

- [AMDD-009 review](../provenance/amdd009_campaign_boundary_middle_chain_review_2026-07-14.md)
- [Task35 candidate contract](../../contracts/SUPPLY_AMDD_RECONCILIATION_ACCOUNTABILITY_CANDIDATE_CONTRACT.md)
- [Task35 provenance](../../provenance/task35_amdd_reconciliation_accountability_candidate_2026-07-12.md)
- [Task36 boundary contract](../../contracts/SUPPLY_AMDD_ROUTINE_CAMPAIGN_BOUNDARY_INTERFACE_CONTRACT.md)
- [ADR-014 middle-chain decision](ADR-014-AMDD-MOVEMENT-SIDES-EFFECTIVE-TIME-AND-COVERAGE.md)
- [ADR-015 accountability decision](ADR-015-AMDD-ACCOUNTABILITY-COMPONENTS-AND-COMPARABILITY.md)
- Program-owner campaign-visit sequence confirmation received 2026-07-14
