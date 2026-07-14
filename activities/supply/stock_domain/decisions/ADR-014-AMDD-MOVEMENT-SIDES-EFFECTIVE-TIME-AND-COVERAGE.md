# ADR-014: Accept AMDD Movement Sides, Effective Time, And Coverage

Date: 2026-07-14

Status: accepted by the program owner after AMDD-007 independent local-mirror
profiling and direct confirmation of movement-time semantics. This ADR
authorizes no physical implementation.

## Context

AMDD-007 independently reconstructed seven movement-form lanes from active
submissions, submitted values, exact assignment/form/permission bundles,
native selectable-Team edges, and accepted AMDD holder contexts. The source
contains 1,675 active submissions and 10,137 details. All eight technical stop
checks passed.

The normal movement evidence supports distribution-Team delivery to a target
HF, damaged/expired removal from a target HF, store issue to a selected
distribution Team, and the reverse Team return to store. Current configured
eligibility and observed participation remain separate and establish no
movement-completeness denominator.

The program owner confirmed that submitted `DateOnly / تاريخ الحركة` is the
effective date on which the reported stock movement occurred. The invoice
field `wh_voucherdate / تاريخ المستند` was not operational at the time and has
no accepted business meaning.

The invoice, inbound-receipt, and stock-transfer forms contain potentially
related middle-chain evidence. The one inbound and one transfer submission
match on all eight product/date/quantity lines with complementary store
contexts, but the source provides neither a durable cross-submission link nor
authoritative direction.

## Decision

1. Preserve each movement at campaign/activity + lane + submission UID +
   repeat-detail event UID + raw product/unit/quantity + movement-effective
   date + accepted party-context and source trace grain, and accept four normal
   party-context movements:

   - assigned/submitting distribution Team to assigned target HF for
     `hf_receipt_902`;
   - target HF to damaged/expired disposition boundary for `hf_return_904`;
   - accountable store context to selected distribution Team for
     `wh_team_receipt_902`; and
   - selected distribution Team to accountable store context for
     `wh_team_returns_904`.
2. Use `DateOnly / تاريخ الحركة` as movement-effective date. Preserve invoice
   `wh_voucherdate / تاريخ المستند` only as uninterpreted raw source trace with
   no grouping, ordering, matching, selection, campaign-window, or other
   business role. Submission created/modified times are platform timing only;
   transformed event/tall timestamps have no movement-time role.
3. Preserve every detail, explicit zero, and no-detail submission status. Do
   not create a certified submission/product quantity by summing or
   deduplicating repeated product lines that lack an additive subgrain.
4. Keep configured eligibility, observed participation, and observed movement
   evidence separate. Absence does not establish obligation, completeness, or
   zero movement.
5. Preserve `disbursement_invoice_903`, `inbound_receipt_902`, and
   `stock_transfer_905` together as middle-chain evidence with no certified
   stock effect, inferred direction, or double counting. Pass their exact-pair
   and overlap statuses to the planned campaign-boundary/missing-middle-chain
   gate.
6. Keep the current physical handoff investigative. Carry the accepted
   technology-neutral meanings into later handoff, contract, thin-slice, and
   implementation stages. Do not predetermine a blank-slate rebuild: the later
   physical contract must classify each current object as reusable, needing a
   narrow correction, needing a companion surface, or requiring deliberate
   replacement.

## Consequences

- AMDD-007 closes.
- AMDD-008 becomes the next bounded pass: determine which store-point,
  distribution-Team, and target-HF accountability components are observed,
  comparable, missing, or analytically unsupported.
- The four normal lanes can enter AMDD-008 without resolving the parked middle
  chain or claiming a complete ledger.
- Voucher-date values remain traceable without acquiring a false semantic
  role from their field label.
- Existing checked AMDD work remains implementation evidence. ADR-014 neither
  discards it nor chooses a replacement architecture.
- No SQL object, source row, existing contract, accountability calculation, or
  consumer surface is changed by this decision.

## Evidence

- [AMDD-007 assessment](../provenance/amdd007_movement_sides_time_coverage_assessment_2026-07-14.md)
- [AMDD-007 reproducible profile](../discovery/sql/20_profile_amdd_007_movement_sides_time_coverage.sql)
- [AMDD source-authority decision](ADR-010-AMDD-SOURCE-AUTHORITY-AND-LANE-MAP.md)
- [AMDD party-context decision](ADR-011-AMDD-HOLDER-COUNTERPARTY-IDENTITY-AND-ROLE.md)
- [AMDD product/unit decision](ADR-012-AMDD-PRODUCT-QUANTITY-AND-UOM-READINESS.md)
- [AMDD observation decision](ADR-013-AMDD-STOCK-OBSERVATION-SELECTION-AND-CORRECTION.md)
- Program-owner movement-time and voucher-field confirmation received
  2026-07-14
