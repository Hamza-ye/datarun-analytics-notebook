# Stock Domain Modeling Charter

Date: 2026-07-12

Status: accepted as the program control charter on 2026-07-12. This charter
authorizes investigation and documentation only. It does not authorize
implementation or accept candidate stock meanings.

## Problem Statement

Determine whether accepted routine supply and AMDD campaign-boundary work can
support a durable BI-facing supply/stock operations layer that behaves like a
small stock-management system while preserving source provenance and avoiding
lower-layer changes for ordinary management presentation requests.

The program must determine:

- which recorded values are usable stock-domain facts;
- which current values are analytical comparisons rather than official stock
  balances;
- which required concepts are missing facts, missing companion surfaces,
  policy decisions, or presentation problems;
- how routine and campaign facts remain separate in provenance while meeting
  in shared stock-domain semantics;
- how every management value traces to contributing source records; and
- how later corrective actions can explain or settle issues without rewriting
  historical source facts.

## Intended Outcomes

The program should produce:

1. an accepted stock-domain vocabulary;
2. independently reviewed routine and AMDD fact handoffs;
3. an explicit population and time model;
4. logical stock observation, movement, adjustment, decision, and derived-state
   contracts where evidence supports them;
5. traceable and correction-resilient domain facts;
6. consumer-specific semantic products over shared facts; and
7. BI surfaces that contain presentation behavior, not hidden core stock logic.

The desired maintainability test is:

> A normal change in management questions changes a semantic or presentation
> surface. It changes a source, reference, or domain-fact contract only when
> the request reveals a real missing fact, incorrect authority, or incorrect
> domain rule.

## Scope

In scope for discovery and modeling:

- current routine monthly HF receipt and stocktake paths;
- current AMDD target-holder, distribution-team, and store-point paths;
- product and unit semantics used by those paths;
- holder, custodian, place, team, and source identities;
- stock observations and recorded movements;
- campaign boundaries and routine period relationships;
- population, reporting completeness, and missing-report status;
- derived stock positions and apparent consumption;
- discrepancies, issues, corrections, reconciliation, and accountability;
- replenishment concepts and their classification as fact, calculation, policy,
  or user decision;
- traceability from semantic values to source records; and
- routine monitoring, campaign operations, management planning,
  reconciliation, investigation, and separately contracted downstream
  malaria service/stock alignment consumer contexts.

In scope does not mean currently supported. Missing support must remain visible
as a gap.

## Out Of Scope Until Separately Gated

- treating the current campaign boundary as an official opening/reset balance;
- claiming a complete stock ledger when movement coverage is incomplete;
- silently extending inference across nonconsecutive reporting gaps;
- using observations to create planned target scope, identity, custody, or
  expected reporting populations;
- creating campaign progress or campaign planning truth from the current HF
  boundary dashboard;
- completing store-point closeout while required middle-chain components remain
  parked;
- replenishment recommendations before policy and decision semantics are
  accepted;
- treating analytics issue labels as an operational case lifecycle;
- changing DataRun source records to settle an analytical discrepancy; and
- moving domain-specific product, unit, custody, or stock rules into
  `ref_core` without a separate reuse decision.

## Governing Layers

| layer | responsibility | must not do |
| --- | --- | --- |
| Source evidence | Preserve what DataRun recorded, including platform submission state and lineage. | Define planned scope, conformed identity, custody, or corrected truth from observation alone. |
| Reference and identity | Resolve stable activities, parties, places, products, identifiers, relationships, target lists, and effectivity from accepted authority. | Calculate stock, consumption, reconciliation, or BI metrics. |
| Domain facts | Represent accepted stock observations, movements, adjustments, corrections, and decisions with provenance. | Present a derived quantity as recorded evidence. |
| Derived stock state | Project positions, comparisons, apparent consumption, discrepancies, and reporting state from accepted facts and rules. | Claim ledger completeness beyond fact coverage. |
| Operational semantics | Define stockout, investigation, reconciliation, accountability, and replenishment behavior. | Rewrite contributing source or domain facts. |
| Consumer views | Serve bounded user contexts with safe grain and aggregation behavior. | Become an unreviewed source of shared domain meaning. |
| BI presentation | Provide navigation, defaults, labels, visual aggregation, and drilldown. | Hide core calculations or override semantic contracts. |

## Non-Negotiable Modeling Principles

1. Source facts are immutable analytical evidence. Later corrections are new
   facts or overlays.
2. Planned scope, identity, and relationships come from accepted reference
   authority, not observed participation.
3. Routine and campaign provenance remain distinguishable even when they share
   domain vocabulary or a consumer view.
4. Observed, referenced, derived, policy-calculated, and user-decided values
   are explicitly distinguishable.
5. A measured stock snapshot is not a movement. A comparison of snapshots and
   recorded movements is not automatically a ledger.
6. Missing evidence is not zero. In particular, no recorded receipt does not
   prove that no receipt occurred, and a missing stocktake does not create zero
   stock.
7. Grain, time meaning, population, unit, selection policy, and lineage are
   part of every fact contract.
8. Warning, unmatched, excluded, competing, and superseded evidence remains
   visible through status or companion evidence surfaces.
9. Business-policy decisions require explicit review; technical convenience
   cannot close them.
10. Existing checked work is reused unless evidence shows that it requires a
    narrow correction, companion surface, or deliberate replacement.

## Assessment Independence

During a scheduled reassessment, current implementation contracts and checks
are evidence under review, not the target specification. `Accepted` records
the contract's historical bounded standing; it does not mean the contract is
correct, complete, cleanly layered, or suitable for the new stock-domain goal.

The assessor must first reconstruct the domain picture from source/reference
authority, observed evidence, and stated user goals without adopting current
object names, layer cuts, formulas, or consumer exclusions. The assessor then
compares that independent picture with the current work and classifies every
material difference.

Durable safety rules still apply during reassessment: do not mutate source
facts, infer identity/scope from observation, guess units or movement sides,
or hide exceptional evidence. Historical task-boundary rules may be challenged
and recommended for change; they remain operationally unchanged until a later
decision authorizes implementation.

The routine assessment follows the dedicated
[routine assessment brief](../discovery/ROUTINE_DOMAIN_ASSESSMENT_BRIEF.md).

## Evidence And Acceptance States

These dimensions must not be collapsed:

- **Assertion class**: `observed`, `referenced`, `derived`,
  `policy_calculated`, or `user_decided`.
- **Decision state**: `documented_current`, `proposed`, `accepted_bounded`,
  `accepted`, `rejected`, `superseded`, or `unresolved`.
- **Technical state**: `not_built`, `built_unchecked`, `checked`, or
  `replay_stale_or_unknown`.
- **Consumer-review state**: `not_reviewed`, `reviewed_with_conditions`, or
  `reviewed_accepted`.

For example, a quantity can be `derived`, technically `checked`, and still
have an `unresolved` business interpretation and `not_reviewed` consumer state.

## Finding Classification

Every assessment finding must be assigned exactly one primary disposition:

| code | disposition | meaning |
| --- | --- | --- |
| `F0` | No change required | Existing meaning and contract are sufficient for the reviewed purpose. |
| `F1` | Documentation or naming correction | Facts and implementation are usable; wording or status documentation is misleading or stale. |
| `F2` | Narrow defect correction | An implementation or contract detail is wrong within an otherwise valid boundary. |
| `F3` | Missing companion surface | Existing facts remain valid, but another population, QA, trace, lifecycle, or semantic surface is required. |
| `F4` | Missing source fact | The requested meaning cannot be supported from currently accepted recorded evidence. |
| `F5` | Unresolved business-policy decision | Available evidence permits more than one business meaning and an authorized decision is required. |

Secondary impacts may be recorded, but the primary classification controls the
next action.

## Decision Rights

The agent may independently:

- inspect repository and database evidence when authorized;
- profile and reconcile existing inputs;
- document factual findings, limitations, and alternatives;
- identify conflicts and classify findings;
- implement a narrowly bounded contract after that contract is accepted; and
- test and document already accepted behavior.

The agent must pause and record a decision gate before it would:

- establish a new business meaning;
- promote an analytical quantity into official stock truth;
- change source authority, identity, target population, custody, or precedence;
- discard, overwrite, or conceal evidence;
- introduce a new unit conversion or movement sign;
- define stockout, replenishment, accountability, or correction policy;
- infer through missing periods or missing movements;
- change an accepted contract beyond a proven narrow correction; or
- create or materially revise a management-facing BI surface.

The user/business owner accepts business meaning. Technical checks establish
conformance to a contract; they do not substitute for that acceptance.

## Traceability Requirement

Every consumer-facing stock quantity must be traceable through stable keys to:

1. the semantic calculation or classification;
2. the contributing domain facts;
3. the reference identities and relationships used;
4. the contributing routine and/or campaign source records; and
5. the rule or decision version that produced the value.

If full traceability is impossible, the value must be labeled with that
limitation and cannot be certified as durable management truth.

## Sequence Gates

Each sequence requires:

- documented evidence and limitations;
- finding classifications;
- open decisions registered;
- explicit accepted inputs and exclusions;
- reproducible validation appropriate to the stage; and
- a review checkpoint before work crosses into the next responsibility layer.

Sequence 0 review accepts this control framework only. It does not accept
candidate definitions in the glossary or resolve the decision gates.

## Sequence 0 Exit Criteria

Sequence 0 is ready for review when:

- the current state is baselined without redesign;
- governing terms and their current status are visible;
- material assertions cite evidence and limitations;
- unresolved decisions have gates and safe defaults;
- the agent protocol defines authority, stop points, task records, and change
  discipline; and
- no SQL, database, Superset, or existing-contract change has been made.
