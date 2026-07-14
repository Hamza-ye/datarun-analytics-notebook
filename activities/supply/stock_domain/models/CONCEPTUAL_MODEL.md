# Shared Stock-Domain Conceptual Model

Date: 2026-07-14

Status: accepted Sequence 3 model through the explicit program-owner
`POS-003` decision on 2026-07-14. It aligns the accepted routine and AMDD
handoffs without choosing physical tables or promoting analytical projections
into observed facts.

## Purpose

Provide one stable conceptual language through which routine and AMDD facts
can meet while retaining their distinct authority, source grain, time meaning,
coverage, and trace.

This is an alignment of accepted work, not a new source reconstruction.

## What This Step Actually Changes

Sequence 3 makes one conceptual separation across the work that already
exists:

| existing routine/AMDD content | shared conceptual treatment |
| --- | --- |
| routine and AMDD stocktakes | stock-observation facts with their existing source-specific grains |
| routine receipt and four accepted AMDD movement lanes | stock-movement facts with their existing source-specific parties and times |
| routine selected snapshots and residuals | derived projections over routine facts |
| AMDD selected stocktakes, Task35 visit/accountability quantities, and Task36 boundary context | derived projections over AMDD facts |
| adjustment, correction, and replenishment decision records | unavailable until an actual accepted source/workflow exists |

This does not replace Task35/Task36, rederive dashboard metrics, or choose a
new physical table. It prevents a calculated Task35/Task36 quantity from being
stored or described later as if DataRun directly observed it.

## Conceptual Layers

```text
immutable source evidence
        |
accepted reference contexts
        |
observed domain facts
        |
rule-versioned analytical projections
        |
policy classifications / human decisions
        |
consumer-specific semantic views
```

No higher layer overwrites a lower layer. A consumer value must identify the
facts, reference contexts, and rule version from which it was produced.

## Shared Identity Context

Every domain fact or projection uses the relevant parts of this conceptual
identity:

| context | purpose |
| --- | --- |
| source scope | routine activity or AMDD campaign/activity and source lane |
| party context | typed holder/source/destination/custodian context, not a bare UID |
| product context | accepted product identity plus raw source category |
| unit context | submitted unit, comparison/base unit, multiplier, and readiness status |
| business time | observation, movement, period, or decision effective time with its exact role |
| source trace | submission UID, event/detail UID, assignment/Team/user lineage, and source status |
| rule context | selection/derivation/policy version, evidence watermark, and availability status |

Routine and AMDD may reference the same HF or product identity. Their source
scope and source trace never collapse.

## Observed Domain Fact Families

### Stock observation fact

Meaning: a submitted/measured claim about quantity on hand for a typed holder,
product/unit, and business-time context.

Minimum conceptual grain:

```text
source scope + typed holder context + product/unit
+ observation or reporting context + source candidate identity
```

Routine specialization uses target HF + selected business month + submission
UID. AMDD specialization uses campaign + typed holder + observation-effective
date + submission UID. A stock observation is not a movement or a ledger
position.

### Stock movement fact

Meaning: a recorded quantity crossing an accepted domain boundary between
typed source and destination contexts on a movement-effective date.

Minimum conceptual grain:

```text
source scope + movement lane + source record/detail identity
+ typed source context + typed destination context
+ product/unit + movement-effective date
```

Current specializations are routine MU-to-HF exceptional top-up and the four
accepted AMDD normal lanes. Missing movement evidence is not zero and movement
coverage is not assumed complete.

### Stock adjustment fact

Meaning: an explicit fact changing an accountable position without claiming a
physical transfer.

No current routine or AMDD source is accepted for this family. The concept is
reserved so a future accepted adjustment is not forced into movement or
observation. It creates no current rows or physical-table requirement.

### Stock correction fact

Meaning: an immutable, linked fact that corrects, supersedes, or explains a
prior fact under an accepted precedence and audit rule.

No current source supports authoritative correction history. Same-UID last-
modified state and a later unrelated submission are not correction facts.
`COR-002` owns the future source/linkage contract.

### Stock decision fact

Meaning: an explicit human or policy decision such as requested, approved, or
dispatched replenishment.

No current routine or AMDD observation, residual, or recommendation is a stock
decision. This family creates no current rows until a decision workflow and
authority exist.

## Reference And Population Families

These are not stock facts:

- party, holder, place, Team, and product identities;
- effective relationships and campaign topology;
- planned target and product applicability;
- routine HF/month reporting obligation; and
- policy versions and consumer-selected periods.

They define scope or interpretation. Observed participation cannot create
them. Current configuration reconstruction carries an explicit historical-
completeness limitation.

## Analytical Projection Families

### Selected observation projection

Chooses or qualifies source observation candidates under a named rule without
erasing competing evidence. Routine monthly selection and AMDD latest-reported
selection remain distinct specializations.

### Campaign visit boundary and routine opening projection

For an accepted AMDD target-HF visit:

```text
remaining consumable stock observation + campaign delivery
```

Damaged/expired removal remains separate. When the two components are usable
and aligned to the accepted visit date, this derived quantity is official
routine opening stock after the campaign delivery while retaining its AMDD
campaign context and component trace. It is not a new observed combined fact,
does not by itself reset/supersede another position, and does not claim that
the pre-visit ledger was complete.

### Routine consecutive-interval residual

For two accepted consecutive monthly routine observations:

```text
previous closing observation
+ eligible recorded routine top-ups
- current closing observation
```

The signed result is bounded apparent consumption/unexplained increase, not
actual consumption or a complete movement ledger.

### Accountability comparison

Compares accepted recorded components only when required inputs are usable.
Current specializations are the AMDD Team recorded-component difference and
store recorded net Team outflow. They are not final responsibility, loss, or
reconciliation.

### Stock position projection

Presents an observed or derived quantity for a declared holder/product/time
and method. Supported methods must be named, such as selected-period
observation, latest-reported observation, campaign visit basis, or a future
as-of projection.

There is no unqualified shared `current stock`. The active Sequence 4 slice
owns selected-month and latest-reported meanings with age and evidence
watermarks. True historical as-of reconstruction remains deferred and may be
unavailable where the source retained no revision history.

### Reporting and evidence state

Combines referenced expectation with observed participation and evidence
usability at a declared watermark. It remains separate from stock quantity.
Missing reporting never creates zero stock.

### Analytical issue

A deterministic, rule-versioned finding against facts or projections. It does
not become an operational case, correction, or reconciliation result.

## Value Classification

Every exposed value carries one primary class:

| class | meaning |
| --- | --- |
| observed | directly submitted/recorded source evidence with accepted field meaning |
| referenced | supplied by accepted identity, relationship, population, or topology authority |
| derived | calculated or selected from observed/referenced inputs under a named rule |
| policy-calculated | produced by a business policy such as stockout or replenishment threshold |
| user-decided | explicitly decided or approved by a human/authorized workflow |

A derived value is never relabeled observed. A policy result is never relabeled
a human decision.

## Availability And Claim Boundary

Every fact/projection can carry statuses for identity, unit, time,
competition, aggregation, applicability, topology basis, component coverage,
freshness, and trace completeness.

When required evidence is unavailable or review-required:

- retain the contributing evidence and status;
- leave the unsupported quantity or claim nonnumeric/unavailable;
- do not fill zero or infer a missing movement; and
- allow later accepted evidence/corrections to change projection availability
  without rewriting history.

## Relationship To Current Work

The shared model does not prescribe one new stock table. Existing routine and
AMDD source adapters, selections, component lanes, Task35 visit/accountability
shape, and Task36 side-by-side interface remain implementation candidates under
their accepted reuse/correction matrices.

Later logical contracts may use separate physical facts or bounded adapters.
They must conform to these conceptual families and preserve source-specific
provenance.

## Accepted POS-003 Boundary

The program owner accepted this shared conceptual boundary:

> DataRun stocktakes and accepted movement lanes remain the recorded facts.
> Existing selections, campaign boundaries, residuals, accountability
> comparisons, positions, reporting states, and issue classifications remain
> traceable derived projections. Routine and AMDD keep their own provenance.
> Adjustment, correction, and decision facts are introduced only when a real
> accepted source or workflow exists.

This acceptance closes Sequence 3. It accepts no new dashboard metric,
physical schema, stockout policy, or replenishment formula. The campaign
boundary's official routine opening-stock role is already accepted from the
program owner's operational decision; this conceptual model classifies the
quantity as a derived projection over separately recorded stocktake and
receipt facts, not as reset/supersession.

The first delivery through Sequences 4–7 is the bounded HF inventory slice in
the [HF inventory logical contract](../contracts/HF_INVENTORY_LOGICAL_CONTRACT.md).
Other conceptual families remain available for later work but are not
prerequisites for that slice. No new routine or AMDD assessment is permitted
before its thin slice unless implementation exposes a concrete unsupported
assumption in an active output.

## Ownership Of Remaining Work

This table assigns later work; it is not a prerequisite list for the active HF
inventory delivery.

| item | definition/decision sequence | contract/build sequence |
| --- | --- | --- |
| selected-month and latest-reported HF stock | Accepted Sequence 4 HF time model | Sequence 5 contract; Sequence 6 thin slice; Sequence 7 implementation |
| true historical as-of reconstruction | Deferred and nonblocking for the HF inventory slice | Requires retained revision/snapshot evidence before a later contract can support it |
| campaign-derived routine opening alignment to routine months and latest-reported time | Accepted Sequence 4 HF time model | Sequence 5 contract; Sequence 6 proof; Sequence 7 implementation |
| routine HF/product applicability denominator | Deferred and nonblocking for observed/product-specific HF inventory | Required only before HF/product completeness is claimed |
| correction linkage and precedence | Deferred and nonblocking; source/fact contract required only when the correction workflow starts | Later ingestion support where available; Sequence 8 correction/reconciliation overlay and lifecycle |
| stockout and near-stockout policy | Sequence 8 operational policy | Sequence 9 consumer semantic view; Sequence 10 BI |
| replenishment need and recommended delivery | Sequence 8 policy/decision semantics | Sequence 9 planning view; Sequence 10 BI |

If a required upstream fact does not exist, the owning sequence must state that
the historical claim is unavailable and specify the future source interface;
it may not postpone the item again under an unnamed later gate.
