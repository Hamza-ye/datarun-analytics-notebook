# AMDD Domain Fact Handoff

Date: 2026-07-14

Status: accepted as the Sequence 2 exit handoff by ADR-017. This is a
technology-neutral modeling input. It does not authorize physical SQL,
supersede source evidence, or certify current materializations.

## Purpose

Define what the January 2026 AMDD campaign can contribute to the shared stock
domain while retaining the useful structure of current work and excluding its
unsafe assumptions.

Routine and AMDD provenance remain distinct when they later share fact types.

## Authority

This handoff consolidates:

1. ADR-010 source authority and lane map;
2. ADR-011 holder, Team, store, and counterparty contexts;
3. ADR-012 product and unit readiness;
4. ADR-013 stock-observation selection and correction limits;
5. ADR-014 movement parties, effective time, and middle-chain containment;
6. ADR-015 accountability components and conditional comparability; and
7. ADR-016 campaign visit boundary and middle-chain disposition.

## Source And Reference Boundary

The current AMDD campaign/activity UID is part of every fact identity.
Assignment form/permission bundles establish current eligible work contexts;
submission presence establishes observed evidence only.

| source lane | accepted role |
| --- | --- |
| `wh_stocktake_901` in target context | target-HF stock observation |
| `wh_stocktake_901` in store context | store-context stock observation |
| `hf_receipt_902` | distribution Team delivery to target HF |
| `hf_return_904` | target-HF damaged/expired removal |
| `wh_team_receipt_902` | accountable store issue to selected distribution Team |
| `wh_team_returns_904` | selected distribution Team return to accountable store |
| invoice/inbound/transfer forms | unresolved middle-chain evidence with no certified stock effect |

Current configuration can reconstruct present holder contexts. It cannot
certify campaign-start historical topology because immutable assignment/form/
permission revisions do not exist. January `assignment.properties_map` is
campaign-plan evidence, not the durable role contract.

## Identity And Party Contexts

Use typed contexts, not bare UIDs:

- target holder: campaign + target-HF org unit;
- distribution Team: campaign + Team;
- store point: campaign + store org unit + accountable store Team;
- damaged/expired disposition boundary; and
- unresolved middle-chain party context.

One Team may participate in store and distribution contexts. Equal Team UIDs
do not collapse source and destination contexts. Assignment ceiling, selected
Team, submitting Team, target org unit, and store org unit remain separate
lineage/relationship fields.

## Product And Unit Boundary

Ready comparison units are:

| source category | comparison rule |
| --- | --- |
| `MRDT` / `DRDT` | cassette/test ×1 |
| `MRDT25` / `DRDT10` | pack ×25 / ×10 to cassette/test |
| ACT20/40/60/80 | treatment course ×1 |
| artesunate injection | ampoule ×1 |
| artesunate suppository | separate suppository product ×1 |

AMDD primaquine and `DRDT25` remain unit-unresolved. Raw categories, submitted
UOM values, version-shape status, and incompatible pairs always remain
traceable. Product applicability is not inferred from observations.

## Logical Fact And Projection Families

### 1. AMDD stock-observation candidate

Natural grain:

```text
campaign + typed holder context + product + comparison unit
+ observation-effective date + submission UID
```

Preserve every detail event. Identical repeats can support one warned logical
value; differing repeats support no authoritative quantity. Different dates
are distinct observations. Same-date different quantities remain unresolved.

`DateOnly / تاريخ الحركة` is the effective date on which stock was counted.
Transformed, sync, created, and modified times do not order business evidence.

### 2. Latest-reported observation projection

Natural grain:

```text
campaign + typed holder context + product + comparison unit
+ selection-rule version
```

Select the greatest eligible observation-effective date while retaining all
candidates. This is latest reported only; it is not correction authority,
campaign finality, or historical as-of state.

### 3. AMDD stock movement

Natural source grain:

```text
campaign + lane + submission UID + repeat-detail event UID
```

Required fields include typed source and destination contexts, product/raw
unit/base unit, raw and accepted quantity/status, movement-effective date,
assignment/Team/org-unit lineage, and exact source trace.

The four accepted party-context directions are the four normal lanes listed
above. Repeated lines without an additive subgrain remain review-required.
Absence proves neither zero movement nor completeness.

### 4. Target-HF campaign boundary and routine opening projection

Natural grain:

```text
campaign + target-HF context + product + comparison unit
```

Operational sequence:

```text
damaged/expired stock recorded
-> remaining consumable stocktake
-> campaign delivery
```

Derived campaign-boundary quantity:

```text
remaining consumable stocktake + accepted campaign receipt
```

Damage remains a separate cleanup movement and is not subtracted again. When
the stocktake and receipt are usable and belong to the same accepted campaign
visit date, the derived quantity is official routine opening stock after
delivery while retaining its AMDD campaign context. Component, competition,
unit, aggregation, date-alignment, and trace statuses accompany it. The
projection neither combines its components into a new observed fact nor by
itself establishes a reset/correction that supersedes another position, and it
does not prove the preceding movement ledger complete.

### 5. Accountability component cells

Component grain:

```text
campaign + typed accountability context + product + comparison unit
```

Supported conditional projections:

```text
Team recorded-component difference
= store issue to Team - Team delivery to targets - Team return to store

store recorded net Team outflow
= store issue to Team - Team return to store
```

Populate the Team calculation only when issue, delivery, and return are all
usable. Populate store net outflow only when issue and return are both usable.
These definitely belong in later contracts/implementation. They are recorded-
component comparisons, not final responsibility or store closeout.

### 6. Middle-chain evidence

Preserve invoice, inbound, and transfer details with pair/overlap status and
source trace, but no certified direction, effect, or double counting. This
does not block target-HF visit facts. It prevents complete store opening and
closeout unless authoritative linking/corrective evidence later exists.

### 7. Evidence-quality and missing-component states

Retain explicit states for:

- no detail;
- unit/product/party unresolved;
- identical or differing repeats;
- same-date observation agreement/conflict;
- multiple observation dates;
- movement aggregation review;
- component subset;
- visit-date mismatch;
- historical/current configuration misalignment;
- unresolved middle chain; and
- source/build watermark.

None is silently rewritten as zero, correction, supersession, completeness,
or responsibility.

## Supported Claims

With the relevant status and trace, AMDD can support claims that:

1. a named source submission/detail was recorded;
2. a typed holder reported a product quantity on an effective observation
   date;
3. a normal-lane movement was recorded between typed party contexts on an
   effective movement date;
4. a latest-reported observation projection exists under a named rule;
5. a target-HF visit beginning basis can be derived from remaining consumable
   stock and campaign delivery;
6. named Team/store accountability components are observed and conditionally
   comparable; and
7. middle-chain or component evidence is missing, unresolved, or review-
   required.

## Unsupported Claims

This handoff does not claim:

- immutable historical campaign topology;
- complete movement coverage or a full ledger;
- complete store opening/closeout;
- correction/supersession history that the platform did not retain;
- final responsibility, loss, or fraud;
- AMDD submission completeness or product applicability;
- resetting/superseding another stock position or claiming a complete
  pre-opening ledger;
- stockout, replenishment, due/late/finality, or operational-case policy; or
- one generic “current stock” value.

## Current-Work Disposition

Current checked work is retained as the implementation starting point:

| current surface | disposition |
| --- | --- |
| observed submission/detail adapters | reuse source-preservation and trace; correct semantic columns through accepted contracts |
| movement authority projection | reuse configuration/source separation; apply ADR-011 typed contexts |
| product/unit bridge and quantity projection | reuse raw mapping/trace; narrowly correct pack multipliers, unit names, stale-shape handling, and exclusions |
| HF-holder observed detail | reuse extraction/lineage; do not infer role from observed participation |
| inventory/accountability handoff | reuse four-lane/component structure; add explicit distribution-Team source and unresolved middle-chain companion evidence |
| stocktake selection and source companion | reuse candidate/source split; correct holder grain, repeat/competition handling, and remove transformed-time ordering |
| Task35 reconciliation/accountability candidate | reuse three-lane grain, component/trace shape, and visit formula; apply ADR-015 availability predicates and ADR-016 boundary qualifications |
| Task36 AMDD/routine boundary interface | reuse side-by-side structural intent; rebuild from accepted routine/AMDD inputs before any certification |
| boundary reporting, issue queue, source trace, and dashboard tables | retain as investigative consumer evidence; revise only in Sequences 8–10 after accepted lower contracts |

No blank-slate replacement is selected. No current numerical output is
certified merely because its structure is reused.

## Inputs To Sequence 3

The shared conceptual model may now align routine and AMDD under common fact
families—observation, movement, adjustment/correction, stock decision, and
derived position—while keeping source-specific grains, provenance, time,
coverage, and supported-claim limits explicit.
