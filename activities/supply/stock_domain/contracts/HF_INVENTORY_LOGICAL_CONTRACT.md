# HF Inventory Logical Contract

Date: 2026-07-14

Status: accepted bounded Sequence 5 contract for thin-slice proof and lower-layer
implementation. It is a synthesis of the accepted routine handoff, AMDD
handoff, conceptual model, and HF time model; it introduces no new business
meaning.

## Purpose

Define the smallest durable logical interface needed to analyse HF inventory
from the January 2026 AMDD opening through routine monthly reporting. The
contract preserves observed facts separately from derived positions and makes
every unavailable quantity and contributing source record visible.

This is not a complete stock ledger, store-point closeout, reporting-compliance
model, correction workflow, replenishment policy, or BI dataset.

## Accepted Inputs

Only these accepted fact families may contribute stock quantities:

| input | accepted meaning | accepted source context |
| --- | --- | --- |
| HF stock observation | A submitted stock-on-hand claim for an HF, product, and effective date or routine business month. | Routine `wh_stocktake_hf_901`; AMDD target-HF `wh_stocktake_901`. |
| HF receipt movement | A recorded inbound movement to the HF. | Exceptional routine `malariaunits_hfs / hf_receipt_902`; AMDD campaign target-HF receipt lane. |
| HF damage movement | A recorded AMDD visit cleanup removal. | AMDD target-HF damage/expired lane only. |

Routine and AMDD rows retain distinct `source_context`, activity/template,
assignment, Team, submission, and detail-event trace. A shared product and HF
identity does not collapse their provenance.

Product arithmetic consumes only quantities whose product, submitted unit,
comparison unit, and multiplier are accepted under ADR-003 and ADR-012.
Unit-unresolved evidence remains traceable but cannot contribute to a
projection.

## Logical Interfaces

Physical tables may split these interfaces further, but they may not merge
facts and projections into an unqualified stock value.

### HF stock observation

Candidate grain:

```text
source context + HF + product + effective period/date + submission UID
```

Accepted routine closing grain:

```text
HF + product + business month + selection-rule version
```

Required fields:

- stable candidate and accepted-observation keys;
- source context and exact activity/template identifiers;
- HF and product identities;
- business month, submitted date, and derived month-end effective date for
  routine, or observation-effective visit date for AMDD;
- raw quantity/unit and accepted comparison quantity/unit/multiplier;
- quantity availability, evidence status, and reason codes;
- candidate, repeat, distinct-quantity, and competing-submission counts; and
- complete source trace and watermarks.

Routine selection follows ADR-004 and ADR-005. Identical repeats may support
one warned value; differing repeats or competing different quantities support
no accepted value. Submission, sync, Airbyte, and transformed timestamps never
select or order business evidence.

### HF stock movement

Source grain:

```text
source context + movement lane + submission UID + product detail event UID
```

Required fields:

- stable movement key and typed movement lane;
- typed source and destination party contexts;
- HF, product, effective date, raw/accepted unit, multiplier, and quantity;
- direction from the HF perspective;
- effect availability, evidence status, and reason codes; and
- complete source trace and watermarks.

Routine top-ups follow ADR-006: they are exceptional recorded movements with
no completeness denominator. Repeated or collision-like lines remain preserved
but are excluded from finalized effect until resolvable. AMDD campaign receipt
and damage remain separate movements; damage is never folded into receipt or
stocktake.

### HF stock position

Position grain:

```text
position method + source context + HF + product + comparison unit
+ effective date + rule version
```

Supported methods are:

- `routine_month_closing`: an accepted routine stock observation;
- `campaign_opening`: a derived official routine opening after an AMDD visit;
  and
- `latest_supported`: a selector over the preceding supported methods, not a
  separately observed quantity.

For visit-aligned, usable AMDD components:

```text
campaign_opening
= remaining-consumable AMDD stocktake
+ accepted AMDD campaign receipt
```

The opening retains both component keys and AMDD campaign context. Damage is
linked as separate visit evidence and is not subtracted again. If either
required component is missing, competing, unit-unresolved, review-required, or
date-mismatched, the opening row remains status-bearing with no quantity.

Selected-month, latest-reported routine closing, and latest-supported selection
follow the accepted HF time model. Same-date positions whose order is unknown
remain competing and do not produce one numeric latest value.

### HF inventory interval

Grain:

```text
HF + product + comparison unit + basis position key
+ closing position key + interval-rule version
```

When the greatest usable prior basis is a campaign opening:

```text
signed residual
= campaign opening
+ eligible routine top-ups in (opening effective date, closing month-end]
- accepted routine closing
```

When it is the immediately preceding routine month closing:

```text
signed residual
= prior routine closing
+ eligible routine top-ups in (prior month-end, closing month-end]
- accepted routine closing
```

A top-up on the campaign opening date is excluded with
`opening_date_topup_order_unresolved`. A nonconsecutive routine basis with no
later campaign opening produces a gap row and no residual.

The interface exposes separately:

- signed residual;
- nonnegative apparent-consumption quantity;
- unexplained-increase magnitude;
- basis, closing, and included/excluded top-up keys; and
- availability/status/reason codes.

It must be labelled as a bounded stock-change or apparent-consumption
projection, never actual consumption or a complete ledger.

## Common Status And Trace Contract

Every quantity-bearing logical row carries:

- `quantity_available_flag`;
- one of `usable`, `usable_with_warning`, `review_required`, or `excluded`;
- machine-readable reason codes;
- `rule_version`;
- source submission UIDs and detail-event IDs;
- contributing logical keys;
- maximum source submission created and modified timestamps for each consumed
  source context;
- reference version/watermark where available; and
- build timestamp.

`NULL` plus a reason means unavailable. Missing, excluded, competing, or
review-required evidence never becomes numeric zero. Created/modified times are
lineage and watermark fields only.

## Row Population And Supported Claims

Rows arise from preserved evidence and supported projections over that
evidence. The contract does not generate an HF/product cross-product and does
not interpret absent product evidence as zero, missing reporting, or
inapplicability.

Supported claims are limited to:

- what stock an HF reported for a selected routine month;
- the latest accepted reported routine closing in the consumed source standing;
- the traceable campaign-derived official routine opening when its components
  are usable;
- the latest supported HF position method at the build watermark; and
- a traceable residual over one supported interval.

## Existing-Work Reuse And Correction

No blank-slate rebuild is selected. Existing work is used as follows:

| existing work | Sequence 6/7 disposition |
| --- | --- |
| routine and AMDD observed-detail adapters | Reuse source preservation, activity/template scoping, identities, and trace. |
| routine/AMDD authority and product projections | Reuse reference joins and raw evidence; apply accepted holder contexts, units, multipliers, stale-shape exclusions, and quantity availability before arithmetic. |
| current routine stocktake selector | Reuse candidate extraction; replace last-modified/transformed-time selection and unsafe repeat/competition behavior with ADR-004/005 rules. |
| current routine movement handoff | Reuse typed HF/product/trace shape; add ADR-006 repetition/collision effect statuses and exact effective-date treatment. |
| current routine period inference | Reuse interval grain and arithmetic shape; require accepted observations, exact top-up windows, signed negative handling, and accepted gap rules. |
| current AMDD stocktake selection | Reuse candidate/source split; apply accepted target-HF grain, unit readiness, competition rules, and observation-effective date. |
| Task35 target-HF visit lane | Reuse component shape and stocktake-plus-receipt formula; enforce visit-date alignment and component availability, while retaining damage separately. |
| Task36 AMDD/routine interface | Reuse its side-by-side join intent only; replace its campaign-month and negative-coverage framing with accepted opening/position/interval semantics. |
| Task37 reporting, queues, trace, and dashboards | Not an input to the lower-layer build; remains investigative until Sequences 8–10. |

Current physical outputs are therefore neither discarded nor certified. The
new bounded surfaces must reconcile to retained source adapters and document
every intentional exclusion or changed derivation.

## Required Invariants

The build must prove:

- accepted observations and movements conserve their contributing source rows
  and quantities;
- routine and AMDD provenance never collapse;
- unit-dependent arithmetic consumes only unit-ready evidence;
- official routine opening stock equals its traceable, visit-aligned AMDD
  stocktake and receipt components;
- damage remains a separate fact and is not subtracted twice;
- missing, competing, excluded, or review-required evidence never becomes zero
  or hidden accepted truth;
- selection and projection are deterministic under named rule versions;
- every published quantity drills to its contributing source records;
- rebuilds are idempotent and expose source, reference, and build watermarks;
- uniqueness at every accepted grain and rule version;
- no observation is assigned a movement sign;
- no source event disappears when candidates are grouped or selected;
- campaign receipt is included once in opening and never again as a routine
  interval top-up;
- quantity aggregation never crosses product/comparison-unit grain; and
- rerunning at unchanged source/reference standing produces identical business
  keys, quantities, availability, and reason codes.

## Sequence 5 Exit And Sequence 6 Slice

This contract closes Sequence 5 for the active HF inventory delivery. Sequence
6 must now prove, from source through traceable output, representative cases
covering:

- a normal campaign opening followed by routine closing;
- a consecutive routine closing interval with zero or multiple top-ups;
- a negative residual retained as unexplained increase;
- a missing or nonconsecutive basis;
- competing routine stocktakes;
- a review-required receipt; and
- an excluded unit-unresolved AMDD component.

Synthetic evidence may be used only for a multiple-top-up, collision, or
correction shape not present in the mirror; it must be labelled synthetic and
kept out of source counts. No other domain assessment gate precedes this
slice.
