# Stock Domain Scope And Consumers

Date: 2026-07-12

Status: accepted as the Sequence 0 consumer-scope baseline on 2026-07-12.
Consumer needs are documented, not accepted as metric definitions or
implementation requirements.

## Purpose

Keep shared stock-domain facts separate from the questions, defaults, and
workflows of individual user groups. The intended result is one governed fact
foundation with several bounded semantic products, not one universal dashboard
or one denormalized table for every user.

## Consumer Contexts

| context | primary jobs and decisions | minimum information needed | must remain distinct or gated |
| --- | --- | --- | --- |
| Routine tracking and monitoring | Monitor expected reporting, identify missing/late reports, review stockout risk, investigate negative or implausible quantities, and contact an HF or MU. | Expected HF/product/period population; reporting status; selected-period and latest-reported observations; source age; receipt evidence; apparent consumption; issue trace; contact/routing context. | Missing report versus zero stock; route/group context versus custody; analytical issue versus operational case; apparent versus actual consumption. |
| Campaign operations room | Monitor campaign progress, movement through store points and teams, target-holder delivery, returns, remaining stock, and accountability. | Planned campaign scope; activity window; holder/store/team identities; movement sides; stock observations; component completeness; source trace; accountability comparison status. | Target-holder lane versus distribution-team/store-point lanes; progress versus inventory; component comparison versus final closeout. |
| Management planning future campaigns | Review historical stock change, stockouts, delivery quantities, unresolved discrepancies, and possible future requirements. | Comparable accepted historical positions; reporting coverage; campaign deliveries; policy version; trend and uncertainty; correction/reconciliation status. | Observed delivery versus recommended quantity; analytical boundary versus official opening; historical gaps versus zero need. |
| National management | Assess overall supply achievement and, later, its relationship to surveillance/case outcomes. | Certified aggregate semantics; denominators; coverage/age; campaign and routine context; drillable exceptions. | Supply achievement versus case correlation; shared identity/scope must be accepted before joining surveillance. |
| Investigator/auditor | Explain any reported value and reproduce how it was selected or calculated. | Stable semantic key; contributing routine/AMDD source records; selected and competing evidence; reference mappings; rule/contract version; statuses. | Presentation label must not replace calculation lineage; selected evidence must not erase non-selected evidence. |
| Reconciliation/corrective-action staff | Own investigations, record explanations, submit corrections/adjustments, reconcile quantities, and close cases without rewriting history. | Stable issue/position linkage; case lifecycle; assignee; source and effective time; correction quantity/reason; before/after interpretation; immutable history. | Analytics issue versus case; correction versus source overwrite; accepted explanation versus observed stock movement. |
| Supply policy and replenishment planning | Define target stock, coverage horizon, lead time, safety stock, pack rounding, need, approval, and delivery decision. | Accepted position and age; demand/consumption basis; policy/version; product/UOM; constraints; requested/approved/dispatched/received facts. | Calculated need versus approved decision; recommended versus delivered/received quantity. |

## Shared Domain Capabilities

These capabilities are candidates for shared stock-domain ownership because
three or more consumer contexts need them:

- stable party/place/product identities and reference relationships;
- expected population and applicability with effectivity;
- stock observations and movement facts with source trace;
- explicit time roles and source age;
- product/UOM interpretation and conversion status;
- selection, competing, warning, and missing evidence status;
- immutable derived-position keys and calculation provenance;
- discrepancy/issue facts linked to affected subjects;
- correction and reconciliation linkage without source mutation; and
- rule, policy, and contract version trace.

These capabilities should be modeled once in their owning layer. Each consumer
view can select, rename, aggregate, filter, and prioritize them under a bounded
semantic contract.

## Consumer-Specific Semantics

The following should not be forced into one universal interpretation:

- selected reporting month, latest reported, and as-of position;
- reporting completeness versus campaign progress;
- routine stockout monitoring versus campaign accountability exception;
- route/group navigation versus custody/accountability party;
- analytical issue priority versus operational case lifecycle;
- management aggregate versus investigator detail;
- apparent consumption versus replenishment demand basis; and
- candidate campaign boundary versus accepted opening/reset basis.

## Requirement Classification

When a consumer asks for a new value, classify it before designing a field:

| type | question | normal owning layer |
| --- | --- | --- |
| Presentation | Is the fact already available but needs a clearer label, filter, visual, or navigation path? | BI presentation |
| Consumer semantic | Does an existing fact need a bounded aggregation, default, or interpretation for one user context? | Consumer semantic view |
| Operational policy | Does the request define a threshold, lifecycle, priority, responsibility, or recommendation rule? | Operational semantics/policy |
| Derived state | Does it require a new reproducible calculation over accepted facts? | Derived stock state |
| Companion fact/population | Is an existing fact valid but missing expected population, quality, trace, lifecycle, or another lane? | New companion domain/semantic surface |
| Missing source fact | Does the requested meaning require something that DataRun or another accepted source does not record? | Source/process change, separately authorized |
| Reference gap | Is the missing information an identity, mapping, target list, relationship, or effectivity problem? | Reference layer under accepted authority |

## Initial Consumer Acceptance Questions

These are routed to decision gates rather than answered in Sequence 0:

1. Which current-stock time products are actually required by routine and
   management users?
2. What is the expected HF/product/period denominator and applicability rule?
3. What policy defines stockout and near stockout?
4. Does campaign evidence ever create an official routine opening/reset basis?
5. Which campaign accountability lanes must be certified for operations-room
   use?
6. What distinguishes an analytical issue, an operational case, a correction,
   and a completed reconciliation?
7. What policy calculation and human decision define replenishment need and
   delivery quantity?
8. Which aggregates can be certified nationally, with what coverage and age
   disclosures?

## Acceptance Standard For A Consumer Product

A consumer semantic product is ready for BI only when:

- its user/job and decisions are explicit;
- its population, grain, time meaning, and defaults are accepted;
- each metric is classified and linked to its owning facts/rules;
- safe and unsafe aggregations are documented;
- missing, stale, unmatched, warning, and corrected states remain visible;
- source trace works for representative normal and exceptional rows;
- user-facing terminology has been reviewed; and
- the consumer has reviewed the result separately from technical build checks.
