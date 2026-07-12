# Routine Domain Assessment Brief

Date: 2026-07-12

Status: accepted on 2026-07-12 as the Sequence 1 assessment instructions. This
brief authorizes no implementation.

## Assessment Objective

Determine what routine supply evidence can support as a durable input to the
intended stock domain. The objective is not to defend, complete, rename, or
extend the current routine pipeline. It is also not to make the current
AMDD/routine dashboard work better.

The assessor must answer:

> If the current routine contracts, SQL structure, and downstream outputs did
> not already exist, what routine stock facts, identities, time meanings,
> populations, selection policies, limitations, and consumer semantics would
> the source/reference evidence and stated user goals justify?

Only after answering that question should the assessor compare the independent
result with the current implementation.

## Why Assessment Independence Is Required

The current routine work was produced through several separately bounded tasks.
Individual contracts can be technically coherent within their original task
while the combined structure is incomplete, awkward, incorrectly interpreted,
or unsuitable for the new stock-domain goal.

Existing documents can therefore contain:

- correct reusable rules;
- temporary task boundaries that should not shape the target model;
- warnings written to prevent an older scope expansion;
- names that imply more or less authority than the data supports;
- locally valid arithmetic attached to the wrong consumer meaning;
- missing relationships between work completed in separate tasks;
- duplicated or misplaced responsibilities; or
- genuinely incorrect assumptions or implementation.

Reading `Status: accepted` must not anchor the assessment. It records that a
bounded contract was accepted for its historical build. It does not certify the
contract as the correct routine stock model or make it immune from an `F1`,
`F2`, `F3`, `F4`, or `F5` finding.

## Evidence Roles During Sequence 1

| evidence family | assessment role | authority caution |
| --- | --- | --- |
| Stated stock-domain goals and consumer jobs | Define the problem the routine evidence must eventually serve. | Goals do not prove facts exist. |
| Platform canonical source contract | Defines how to read authoritative platform metadata and observed submissions. | Does not supply routine business meaning by itself. |
| Reference-layer contract and accepted identity authority | Defines the discipline for planned scope, identities, bridges, relationships, and observed participation. | Current reference coverage can still reveal a missing companion surface. |
| Raw/current `public` source evidence | Shows what was configured and recorded. | Observations cannot create planned scope, identity, custody, or missing values. |
| Business/user explanation | Supplies real operational meaning and policy when source mechanics cannot. | Must be recorded as a decision, not backfilled into source truth. |
| Current routine contracts | Historical claims, choices, boundaries, and expected invariants to test. | They are subjects of review, not the target model specification. |
| Current routine SQL/objects/checks | Evidence of implemented behavior, coverage, lineage, and technical quality. | Passing checks prove conformance to current rules, not that those rules are right. |
| Current AMDD/boundary/dashboard outputs | Evidence of downstream pressure and integration assumptions. | Must not dictate routine facts or pull Sequence 1 into dashboard repair. |
| Archived/removal-bound routine work | Historical failure/learning evidence only when a specific question requires it. | Must not become active input or default design inspiration. |

## Two-Pass Method

### Pass A: Independent domain reconstruction

Start from platform/reference evidence and user goals. Do not begin with the
routine handoff contract's output columns or existing SQL joins.

Document independently:

1. configured routine work and its authority;
2. candidate stock holders and source/destination sides;
3. product applicability and UOM evidence;
4. each observed fact type and its natural/source grain;
5. all relevant time roles;
6. duplicates, competing submissions, edits, and correction evidence;
7. expected population and missing-participation semantics;
8. what movements are recorded and what movement coverage is unknowable;
9. which derived comparisons are mathematically possible;
10. what each intended routine consumer needs; and
11. what the evidence cannot support.

The Pass A result must be understandable without current routine object names.

### Pass B: Divergence review

Compare Pass A with every current routine layer:

```text
observed detail
authority projection
product/base-unit projection
monthly stocktake selection
movement handoff
period inference
completeness candidate
AMDD/routine boundary consumption
```

For each layer/rule, record:

- its actual implemented responsibility;
- the original contract claim;
- whether Pass A independently supports that claim;
- misplaced, duplicated, missing, or over-coupled responsibility;
- downstream dependencies and risk;
- finding classification `F0` through `F5`; and
- recommended disposition without implementing it.

This comparison may conclude that the current work is correct, needs a narrow
fix, needs a companion surface, or should eventually be replaced. None of
those conclusions is preferred in advance.

## Interpreting Existing “Do Not” Clauses

Existing prohibitions fall into two categories.

### Durable safety/authority rules

Continue to obey these while assessing:

- do not mutate or erase source facts;
- do not use observed participation to invent planned scope or identity;
- do not guess product/UOM conversions, movement sides, or custody;
- do not silently drop unmatched, warning, or competing evidence;
- do not describe missing evidence as zero; and
- do not change database or consumer assets during a read-only assessment.

### Historical task-boundary rules under review

Treat these as evidence of original intent, not conclusions the assessment must
preserve. Examples include:

- current accepted input-table lists;
- current holder interpretation;
- current monthly snapshot selection policy;
- current receipt-window allocation;
- consecutive-month-only inference;
- separation from the completeness candidate;
- current object names and layer cuts; and
- current consumer exclusions.

The assessor may recommend changing any of these after independently proving
why. Until a later decision authorizes change, current production behavior
remains untouched.

## Drift Controls

Sequence 1 must not drift into:

- making Dashboard 190 look correct;
- designing the shared routine/AMDD physical model;
- solving AMDD store-point or distribution-team accountability;
- accepting an opening/reset balance;
- defining stockout, replenishment, or corrective-case policy;
- implementing SQL or patching current contracts;
- reviving archived object structures; or
- treating every historical warning as a current requirement.

When an adjacent problem is found, classify and register it, then return to the
routine assessment question.

## Required Assessment Outputs

Sequence 1 should produce:

1. a source-authority and configured-scope assessment;
2. a routine domain evidence map independent of current object names;
3. a holder/source/destination and relationship assessment;
4. a product/UOM and applicability assessment;
5. an observation/movement natural-grain assessment;
6. a snapshot, duplicate, edit, and correction assessment;
7. a time and period assessment;
8. a receipt coverage/allocation assessment;
9. an expected-population/completeness assessment;
10. a routine consumer-needs and supported-claims assessment;
11. a Pass A versus current implementation divergence matrix;
12. classified findings with impact and evidence; and
13. decision gates and a recommended next bounded task.

No target SQL or target table family is required for Sequence 1.

## Sequence 1 Exit Standard

The routine reassessment is complete when a reviewer can see:

- what the routine source and reference evidence actually supports;
- what is missing or uncertain;
- which current choices survive independent review and why;
- which current choices should change or remain gated and why;
- which user needs can be served without inventing facts; and
- how the result can enter later shared-domain modeling without inheriting
  accidental structure from the old task sequence.
