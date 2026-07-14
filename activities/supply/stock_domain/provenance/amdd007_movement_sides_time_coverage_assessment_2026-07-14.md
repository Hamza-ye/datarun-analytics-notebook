# AMDD-007 Movement Sides, Effective Time, And Source Coverage Assessment

Date: 2026-07-14

Status: accepted through ADR-014 after read-only profiling and program-owner
confirmation of movement-time semantics and the six bounded treatments. No
persistent database, contract, or consumer object was changed.

## Owned Question

For each AMDD movement lane, which party contexts are the source and
destination, which submitted value is movement-effective time, and what
observed or configured coverage can the source support?

This pass consumes the source roles accepted in ADR-010, the party contexts
accepted in ADR-011, and the product/unit readiness accepted in ADR-012. It
does not reconstruct the campaign boundary, certify a complete ledger, or
infer a movement from assignment or access alone.

## Evidence Method

The
[reproducible profile](../discovery/sql/20_profile_amdd_007_movement_sides_time_coverage.sql)
last replayed against the local mirror at `2026-07-13 22:53:23+00`
(`2026-07-14 01:53:23+03`) in a repeatable-read transaction. It reconstructs
the seven AMDD movement templates from active submissions, submitted values,
exact assignment/form/permission bundles, native selectable-Team edges, and
accepted AMDD-004 store contexts. It creates temporary tables only and ends
with `ROLLBACK`.

It does not use assignment or Team `properties_map`, `_airbyte_*` fields, or
transformed event/tall timestamps to establish a party, movement, business
date, order, or correction. Existing physical objects are comparison evidence
only. All eight technical stop checks returned zero.

## Source Coverage

The active source contains 1,675 movement submissions and 10,137 detail rows:

| template | current eligible assignments | active submissions | details | no-detail submissions |
| --- | ---: | ---: | ---: | ---: |
| `hf_receipt_902` | 1,327 | 1,414 | 8,939 | 21 |
| `hf_return_904` | 1,213 | 94 | 293 | 45 |
| `wh_team_receipt_902` | 30 | 84 | 536 | 1 |
| `wh_team_returns_904` | 30 | 31 | 197 | 0 |
| `disbursement_invoice_903` | 3 | 50 | 156 | 5 |
| `inbound_receipt_902` | 1 | 1 | 8 | 0 |
| `stock_transfer_905` | 1 | 1 | 8 | 0 |

All details have a resolved repeat-event identity, submitted product, and
parseable nonnegative raw quantity. Every submission has exactly one parseable
`DateOnly` value. A submission without details is status/participation evidence
and does not create a zero movement.

Current eligibility describes configured ability to submit. The observed
counts describe participation. Neither establishes an obligation,
completeness denominator, or a missing/zero movement when no submission is
present.

## Four Directly Supportable Movement Lanes

The independent source/party reconstruction supports four normal lanes:

| form | source context | destination context | directly recorded effect |
| --- | --- | --- | --- |
| `hf_receipt_902` | assigned/submitting target-work distribution Team | assigned target HF org unit | delivery received at the target HF |
| `hf_return_904` | assigned target HF org unit | damaged/expired disposition boundary | damaged/expired stock removed from the target HF |
| `wh_team_receipt_902` | accountable store context: campaign + store org unit + store Team | selected distribution Team | stock issued from the store context to the selected Team |
| `wh_team_returns_904` | selected distribution Team | accountable store context | stock returned by the selected Team to the store context |

For all 1,623 submissions in these four lanes, the submitted org unit equals
the assignment org unit and the submitting Team equals the assigned Team. The
Team counterparty in both `wh_team_*` forms is typed, resolves, and is natively
selectable by the accountable store Team for every observed submission. No
observed row selects the store Team itself; AMDD-004 already established that
absence of observed self-use does not invalidate a configured self-edge.

The target-work Team on `hf_receipt_902` is the operational issuing source to
its assigned target HF. The form does not record where that Team previously
obtained the stock. That missing upstream segment does not make the directly
recorded Team-to-HF delivery ambiguous.

The reverse store/Team interpretation also has chronological corroboration:
181 of 197 return details have a receipt for the same store assignment,
selected Team, and product on or before the return date. Sixteen returns lack
that matching observed receipt. The absence is a coverage status, not evidence
that the return or configured relationship is invalid.

## Movement-Effective Time

Every used form version labels `DateOnly` in Arabic as `تاريخ الحركة`. The
program owner confirmed it as the effective date on which the reported stock
movement occurred. It is not a monthly reporting period and not platform,
sync, transformation, or ingestion time.

| template | effective-date range | before Jan 9 | Jan 9–15 | after Jan 15 |
| --- | --- | ---: | ---: | ---: |
| `hf_receipt_902` | 2026-01-09 to 2026-01-19 | 0 | 1,374 | 40 |
| `hf_return_904` | 2026-01-07 to 2026-01-15 | 6 | 88 | 0 |
| `wh_team_receipt_902` | 2026-01-09 to 2026-01-24 | 0 | 83 | 1 |
| `wh_team_returns_904` | 2026-01-09 to 2026-01-26 | 0 | 25 | 6 |
| `disbursement_invoice_903` | 2026-01-03 to 2026-01-29 | 32 | 16 | 2 |
| `inbound_receipt_902` | 2026-01-14 | 0 | 1 | 0 |
| `stock_transfer_905` | 2026-01-14 | 0 | 1 | 0 |

Before/after-window rows remain observed movements with an explicit timing
status. Campaign-window membership does not by itself accept, reject, or
reassign them. Submission created/modified time measures platform timing only.
For the invoice, `wh_voucherdate / تاريخ المستند` was not operational at the
time and has no accepted meaning. Its raw value remains source trace only: it
is not a document date, effective date, ordering field, matching field, or
campaign-window input.

## Exact Detail And Repeated-Line Treatment

The source-preserving movement-detail grain is:

```text
campaign/activity UID
+ movement lane
+ submission UID
+ repeat-detail event UID
+ raw product, submitted unit, and raw quantity
+ movement-effective date
+ source and destination context evidence
+ exact source/platform trace
```

Every repeat detail is preserved. Batch/expiry-bearing invoice and HF-return
lines retain that submitted subgrain. Repeated product lines without an
additive subgrain are not silently deduplicated or summed into a certified
submission/product quantity. They remain detail evidence with an explicit
aggregation-review status for later contract work.

Submitted zero is an observed zero line. It is not absence and does not erase
other lines. Negative quantities are not present in the current source.

## Safely Parked Middle-Chain Evidence

The three middle-chain forms remain visible but receive no certified stock
effect in AMDD-007:

- `disbursement_invoice_903` has 50 submissions and 156 details. All 50 are
  historical or misaligned with current form eligibility. Thirty-seven details
  exactly match an HF receipt on target, effective date, product, and quantity;
  52 match on target, product, and quantity at any date. This partial overlap
  cannot determine whether an invoice is an upstream movement, a duplicate
  document, or a separately timed record.
- The one `inbound_receipt_902` and one `stock_transfer_905` submission match on
  all eight product, quantity, and effective-date lines. Their two accepted
  store contexts are complementary. This is strong evidence that the forms
  describe two records associated with one physical transfer, but the source
  provides neither a durable cross-submission link nor authoritative direction.

The operational hypothesis that these forms describe central-warehouse to
malaria-unit and then store-point movements before the campaign is plausible
but is not encoded strongly enough to become a movement fact. The evidence is
therefore preserved together, cannot be double-counted, and is passed to the
scheduled campaign-boundary/missing-middle-chain gate. Parking it does not
remove the evidence or defer it indefinitely.

## Current-Implementation Divergence

The current physical handoff contains 9,965 movement details from the four
normal lanes and omits all 172 middle-chain details. It remains investigative:

- it does not expose the assigned distribution Team as the explicit source
  party for HF delivery;
- it carries transformed event time on every current detail, although that
  value has no accepted business-time role;
- it predates the accepted AMDD-004 party contexts and ADR-012 unit decisions;
  and
- it does not preserve the parked middle-chain evidence and its pair/overlap
  statuses as a first-class source interface.

These are later contract/thin-slice inputs, not authorization for an in-place
patch.

## Classification

| finding | classification | disposition |
| --- | --- | --- |
| Four normal source/destination mappings | `F0` supported fact structure | Carry into the AMDD handoff. |
| `DateOnly` movement role | `F0` user-confirmed operational meaning | Use as movement-effective date. |
| Eligibility versus participation | `F0` source/reference distinction | Keep separate; create no completeness claim. |
| No-detail, zero, and repeated lines | `F3` explicit companion-status need | Preserve without invented movement or aggregation. |
| Invoice direction/overlap | `F5` unresolved middle-chain meaning | Preserve with no stock effect. |
| Exact inbound/transfer pair without source link | `F4` missing source relationship | Preserve once and prevent double counting; no certified direction. |
| Current handoff divergence | `F2`/`F3` later contract/build disposition | Decide reuse, narrow correction, companion surface, or replacement only through accepted contract and thin-slice work. |

## Accepted Bounded Treatments

1. Accept the exact source-detail grain and the four normal source/destination
   context mappings above. Party contexts, not bare Team or org-unit UIDs,
   determine the two sides.
2. Treat submitted `DateOnly / تاريخ الحركة` as movement-effective date for
   these AMDD movement forms. Preserve invoice voucher date as uninterpreted
   raw source trace with no business role; platform times remain platform
   evidence only.
3. Preserve every detail, explicit zero, and no-detail submission status. Do
   not sum or deduplicate repeated product lines without an additive subgrain
   into a certified quantity.
4. Keep current configured eligibility, observed participation, and movement
   evidence separate. Do not infer completeness, obligation, or zero movement
   from submission absence.
5. Park `disbursement_invoice_903`, `inbound_receipt_902`, and
   `stock_transfer_905` together as traceable middle-chain evidence with no
   stock effect, no inferred direction, and no double counting. Pass their
   exact-pair and overlap statuses to the planned campaign-boundary/
   missing-middle-chain gate.
6. Keep the current physical handoff investigative and carry only these
   technology-neutral semantics into the later AMDD handoff, contract, and
   thin-slice stages.

## Accepted Decision And Next Repository Step

On 2026-07-14, the program owner confirmed the movement-effective `DateOnly`
meaning, confirmed that invoice voucher date had no operational meaning, and
accepted all six bounded treatments. AMDD-007 is closed through
[ADR-014](../decisions/ADR-014-AMDD-MOVEMENT-SIDES-EFFECTIVE-TIME-AND-COVERAGE.md).

AMDD-008 now owns the supported accountability components and comparability of
the four normal lanes. The parked middle chain remains input to the later
campaign-boundary/missing-middle-chain pass and does not block AMDD-008.
