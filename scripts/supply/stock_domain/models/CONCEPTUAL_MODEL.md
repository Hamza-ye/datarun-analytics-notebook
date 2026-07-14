# Shared Stock-Domain Conceptual Model

Date: 2026-07-14

Status: proposed Sequence 3 model for `POS-003` acceptance. It aligns the
accepted routine and AMDD handoffs without choosing physical tables or
promoting analytical projections into observed facts.

## Purpose

Provide one stable conceptual language through which routine and AMDD facts
can meet while retaining their distinct authority, source grain, time meaning,
coverage, and trace.

This is an alignment of accepted work, not a new source reconstruction.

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

### Campaign visit beginning-basis projection

For an accepted AMDD target-HF visit:

```text
remaining consumable stock observation + campaign delivery
```

Damaged/expired removal remains separate. This is an analytical campaign
boundary and not automatically an official routine opening/reset fact.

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

There is no unqualified shared `current stock`. Sequence 4 owns population and
time semantics for selected-period, latest-reported, and as-of positions.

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

## Proposed POS-003 Decisions

1. Accept stock observation and stock movement as shared conceptual observed-
   fact families with source-specific specializations and grains.
2. Accept adjustment, correction, and stock decision as distinct conceptual
   fact families, while creating no current facts or physical requirement for
   them until accepted sources exist.
3. Accept selected observations, campaign visit basis, routine residuals,
   accountability comparisons, stock positions, reporting states, and issues
   as derived projections—not observed facts.
4. Require typed party context, product/unit context, exact business-time role,
   source scope/trace, rule version, watermark, and availability status as
   conceptual dimensions where applicable.
5. Preserve routine and AMDD provenance and specialization even when they map
   to the same shared fact family.
6. Keep incomplete-ledger, official opening/reset, current/latest/as-of,
   applicability, correction, stockout, replenishment, and operational-case
   questions at their already scheduled later gates.

Acceptance closes Sequence 3 and starts Sequence 4 population/time modeling.
