# AMDD-009 Campaign Boundary And Middle-Chain Review

Date: 2026-07-14

Status: accepted bounded review. No new source reconstruction, replacement
model, persistent SQL, database change, or consumer change was required.

## Finding

The current Task35/Task36 target-HF boundary concept survives the independent
AMDD review.

The operational campaign visit is:

```text
damaged/expired stock recorded
-> remaining consumable stock counted in wh_stocktake_901
-> campaign delivery recorded in hf_receipt_902
```

The campaign-boundary quantity used as official routine opening stock is:

```text
remaining consumable target-HF stocktake
+ target-HF campaign receipt
```

Damage is already outside the remaining-consumable stocktake quantity. It is
retained as cleanup evidence and must not be subtracted again.

This is the same core equation already documented by Task35 and carried by
Task36. ADR-016 accepts its official routine opening-stock role while retaining
the AMDD context and separate component provenance; it does not by itself
establish reset/supersession. AMDD-009 strengthens the existing structure; it
does not replace it.

## Narrow Safety Corrections

The later contract/build must apply the accepted AMDD decisions to the current
structure:

| concern | retained structure | required correction or companion status |
| --- | --- | --- |
| target holder | Task35 target-HF lane and grain | use ADR-011 assignment/form/permission holder context |
| product and unit | product/base-unit columns | apply ADR-012 multipliers; keep AMDD primaquine and `DRDT25` nonnumeric until resolved |
| stocktake | selected on-arrival component and trace | apply ADR-013 candidate/competition rules; preserve all observations and visit-date mismatch warnings |
| receipt | target-HF receipt component and trace | apply ADR-014 party/effective-date meanings and ADR-015 aggregation predicates |
| damage | separate damaged/expired component | retain beside the boundary; never subtract from remaining consumable stock plus delivery |
| missing component | existing component statuses | never convert absence or review-required evidence to zero |
| routine interface | Task36 side-by-side structure | expose the campaign-derived official routine opening projection with both contexts and its component/date/status trace; do not treat it as reset/supersession |

These are bounded corrections and companion statuses, not reasons to rebuild
the boundary from scratch.

## Middle Chain

ADR-014 already preserves 156 invoice details and the matched eight-detail
inbound/transfer pair without certified direction, effect, or double counting.
AMDD-009 closes their boundary disposition:

- they do not block the directly observed target-HF visit boundary;
- they cannot complete a store opening or closeout equation;
- the later handoff/contract carries them as unresolved middle-chain evidence;
  and
- future authoritative links or corrective facts may resolve them, but the
  January store closeout remains unavailable if that evidence never exists.

No additional middle-chain investigation is required before Sequence 2 exits.

## Current-Object Disposition

| current work | disposition |
| --- | --- |
| Task35 target-holder visit lane, component columns, formula shape, status/trace shape | reuse with the narrow accepted corrections above |
| Task35 Team/store accountability lanes | reuse with ADR-015 conditional-calculation corrections |
| Task36 AMDD/routine side-by-side boundary interface | reuse as a structural candidate; correct its accepted inputs before certification |
| current numerical results | investigative until later contract/thin-slice replay applies the accepted rules |
| complete store closeout | unavailable from current facts; carry explicit missing-middle-chain status |

## Exit

AMDD-009 is closed. AMDD-010 now consolidates the accepted AMDD facts and this
reuse/correction matrix into one technology-neutral handoff, closes Sequence
2, and hands immediately to Sequence 3.
