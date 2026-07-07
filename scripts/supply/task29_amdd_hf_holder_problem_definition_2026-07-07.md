# Task 29: AMDD HF Holder Problem Definition

Date: 2026-07-07

Status: problem definition only. This is not an implementation plan, inventory
contract, custody policy, reporting contract, or generic campaign reference-layer
promotion.

## Purpose

State the AMDD supply problem space clearly enough that later work can start
from this note without re-reading the temporary read-only database replica used
while the lab database was unavailable.

This note records source facts and open problem boundaries. It intentionally does
not bake incomplete assumptions into guardrails. In particular, it does not
decide final holder roles, movement signs, custody ownership, closeout policy,
routine reconciliation rules, or consumer/patient downstream semantics.

Connection details for the temporary read-only replica are intentionally not
recorded here. Only source-shape and profiling facts needed for later modeling
are recorded.

## Problem In Hand

AMDD has supply submissions that appear to touch stock at or near the
health-facility holder boundary, but the current checked AMDD surfaces only model
team/store receipt and return evidence. The next problem is to identify the AMDD
path segment that directly changes, observes, or reconciles stock for an AMDD
holder that may be a health facility, a temporary distribution/store point, or
the same platform org unit playing more than one AMDD role.

The problem is not simply "HF versus store". For AMDD, a platform health
facility org unit may also act as a temporary distribution/store point and may be
a target at the same time. Therefore later modeling needs to keep these
questions separate:

```text
org-unit identity:
  what platform org unit did the submission/assignment point to?

AMDD chain-point role:
  what role did that org unit appear to play in this AMDD movement or snapshot?

stock interface effect:
  did the row appear to receive, return, transfer, observe, or reconcile stock?
```

The shared routine interface is a possible later meeting point, not the starting
definition. AMDD may later meet routine at an accepted stock interface such as
holder/HF + product + period, but AMDD user, management, reporting,
responsibility, target-list, and campaign-reference concerns must first remain
visible as source context/status, not silently merged into routine requirement
classes.

## Work Goals

The current work has four goals:

1. Define the AMDD-only stock-touching problem segment without waiting for ITN
   or a generic campaign reference model.
2. Preserve earlier profiled findings as evidence that must be validated or
   rejected, not as hidden role decisions.
3. Keep AMDD holder, campaign management, user/team responsibility, reporting,
   target-list, product, and routine inventory concerns in separate lanes until
   a later slice explicitly joins them.
4. Give the next agent a clean handoff that can continue design work without
   reconnecting to the temporary read-only replica, while clearly marking what
   still needs database validation.

## Current Documented Standing

The active supply docs already establish these facts:

- Routine observed extraction, authority projection, product quantity,
  stocktake snapshot selection, inventory movement handoff, and closed
  consecutive inferred/apparent consumption are checked routine-only surfaces.
- AMDD currently has checked candidates for `wh_team_receipt_902` and
  `wh_team_returns_904` authority context and product quantity.
- The current AMDD candidates are not ledger, stock balance, campaign closeout,
  final custody, completeness, reporting, or BI outputs.
- ITN Phase 3 is a separate planned-scope metadata pressure test. It is relevant
  to later generic campaign reference-layer promotion, but it is not a
  prerequisite for AMDD-only candidate work.
- AMDD-specific inventory or closeout is an open next layer and needs its own
  accepted inputs, observed extraction boundary, movement signs, custody or
  closeout semantics, and status policy.
- Product meaning is shared enough that routine and AMDD can use a supply
  product/unit bridge, but observed category values are not durable product
  identity by themselves.

## Current Picture

```text
routine branch, already modeled
  routine observed stock detail
  -> routine authority projection
  -> routine product quantity
  -> routine stocktake snapshot + receipt handoff
  -> routine inferred/apparent consumption

AMDD branch, currently modeled
  wh_team_receipt_902 / wh_team_returns_904
  -> AMDD team/store movement authority context
  -> AMDD product quantity evidence
  -> parked before inventory, ledger, closeout, or BI

AMDD branch, source evidence observed but not yet modeled as an inventory slice
  hf_receipt_902
  hf_return_904
  wh_stocktake_901
  disbursement_invoice_903
  inbound_receipt_902
  stock_transfer_905

ITN branch
  planned assignment/form/managed-team metadata
  -> useful for generic campaign comparison later
  -> not a blocker for AMDD-only work
```

## Source Layout Facts From Temporary Read-Only Profiling

The temporary read-only replica had the core `public`, `analytics`, and `pivot`
schemas needed for source inspection. Repo-created work schemas such as
`ref_core` and `supply_work` were not present.

For that source:

- canonical element metadata lives in `public.canonical_element`;
- canonical element config lives in `analytics.canonical_element_config`;
- observed values live in `analytics.tall_canonical`;
- root event/submission lineage lives through `analytics.events` and
  `public.data_submission`;
- the join from canonical metadata to config is
  `public.canonical_element.id =
  analytics.canonical_element_config.canonical_element_id`.

This differs from the lab working assumption only in where canonical element
config is located on that replica. Later profiling against the lab database
should re-check schema names, but the source-shape facts below should still be
usable as a starting point.

## AMDD Activity And Template Footprint

AMDD activity profiled:

```text
activity_uid: JD0PHjVL1r5
activity code/label in docs: amdd202601
```

Active AMDD template footprint observed from source rows:

| template UID | template label | active submissions | active events | tall rows |
| --- | --- | ---: | ---: | ---: |
| `z0xxGWenaov` | `hf_receipt_902` | 1,414 | 10,353 | 29,668 |
| `QBVcGxiko2q` | `wh_stocktake_901` | 1,217 | 8,794 | 24,192 |
| `m47cGQCkrKC` | `hf_return_904` | 94 | 387 | 1,405 |
| `KyX2QVNHAy5` | `wh_team_receipt_902` | 84 | 620 | 1,777 |
| `TL8aYAW2SkP` | `disbursement_invoice_903` | 50 | 206 | 1,223 |
| `PBPpagrcHRm` | `wh_team_returns_904` | 31 | 228 | 684 |
| `c8cIacTgINs` | `inbound_receipt_902` | 1 | 9 | 26 |
| `liQui5RJ2Lh` | `stock_transfer_905` | 1 | 9 | 25 |

Immediate implication: the current checked AMDD `wh_team_*` surfaces cover an
important team/store movement slice, but they do not cover the larger observed
AMDD HF receipt, return, or stocktake footprint.

## Field Shape Facts

All profiled AMDD movement/snapshot-like templates share repeat detail rows under
`invoiceDetails` with category and quantity fields:

```text
invoiceDetails.wh_category
invoiceDetails.wh_quantity
```

The root `Team` field is present on the current team movement templates:

- `wh_team_receipt_902`;
- `wh_team_returns_904`.

The root `Team` field was not present on these profiled AMDD templates:

- `hf_receipt_902`;
- `hf_return_904`;
- `wh_stocktake_901`;
- `disbursement_invoice_903`;
- `inbound_receipt_902`;
- `stock_transfer_905`.

For `wh_stocktake_901`, metadata declares:

```text
wh_entry_type -> entry_type
```

but the temporary read-only profile found zero observed `tall_canonical` rows for
that canonical element. Therefore `wh_stocktake_901` should be treated as a
stock-position/snapshot candidate whose exact semantics still need profiling,
not as a settled HF snapshot contract.

## Assignment And Observed Org-Unit Facts

For the profiled AMDD templates, source rows showed assignment target and
observed submission org unit aligned at the submission level:

| template | active submissions | assignments | submitting teams | target OUs | observed OUs | target = observed rows | target levels |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | --- |
| `hf_receipt_902` | 1,414 | 1,308 | 86 | 1,308 | 1,308 | 1,414 | 4 |
| `wh_stocktake_901` | 1,217 | 1,151 | 97 | 1,148 | 1,148 | 1,217 | 2, 4 |
| `hf_return_904` | 94 | 88 | 17 | 88 | 88 | 94 | 4 |
| `wh_team_receipt_902` | 84 | 21 | 21 | 21 | 21 | 84 | 2, 4 |
| `disbursement_invoice_903` | 50 | 38 | 30 | 38 | 38 | 50 | 4 |
| `wh_team_returns_904` | 31 | 13 | 13 | 13 | 13 | 31 | 2, 4 |
| `stock_transfer_905` | 1 | 1 | 1 | 1 | 1 | 1 | 4 |
| `inbound_receipt_902` | 1 | 1 | 1 | 1 | 1 | 1 | 4 |

Immediate implication: assignment target / observed org unit is strong source
context for AMDD holder or store/work-point investigation. It does not by itself
settle the chain-point role or inventory effect.

## Org-Unit Group Facts

The temporary profile showed that generic `health_facilities` membership is not
enough to define the AMDD holder universe. The AMDD-specific target group is a
stronger source signal for this activity.

Observed target org-unit group signals included:

- `amd_01_jan2026_hfs_target`;
- `health_facilities`;
- `amd_01_jan2026_chvs_target`;
- `chvs`;
- `malaria_units`;
- multiple `oug_mu_*` route or grouping memberships;
- governorate/region/admin-like groups for some store-side templates.

Important counts from the profile:

| template | target OUs in `amd_01_jan2026_hfs_target` | target OUs in `health_facilities` | target OUs in AMDD CHV target/groups |
| --- | ---: | ---: | ---: |
| `hf_receipt_902` | 1,202 | 244 | 105 |
| `hf_return_904` | 88 | 25 | 0 reported in profile |
| `wh_stocktake_901` | 1,039 | 235 | 94 |
| `wh_team_receipt_902` | 4 | 2 | 0 reported in profile |
| `wh_team_returns_904` | 2 | 1 | 0 reported in profile |

Immediate implication: AMDD cannot start from a simple facility master filter.
The source contains AMDD target-group evidence that may include platform HFs,
CHV targets, and other org-unit roles. A platform HF may also be acting as a
temporary store point. Later work should profile role/status evidence before
collapsing these into one holder class.

## Quantity And Product-Value Facts

Observed AMDD category/quantity detail footprint:

| template | active submissions with values | category detail rows | quantity detail rows | raw quantity sum | Team rows |
| --- | ---: | ---: | ---: | ---: | ---: |
| `hf_receipt_902` | 1,414 | 8,939 | 8,939 | 218,109 | 0 |
| `wh_stocktake_901` | 1,217 | 7,577 | 7,577 | 175,459 | 0 |
| `wh_team_receipt_902` | 84 | 536 | 536 | 167,715 | 84 |
| `hf_return_904` | 94 | 293 | 293 | 757 | 0 |
| `wh_team_returns_904` | 31 | 197 | 197 | 4,726 | 31 |
| `disbursement_invoice_903` | 50 | 156 | 156 | 4,922 | 0 |
| `stock_transfer_905` | 1 | 8 | 8 | 355 | 0 |
| `inbound_receipt_902` | 1 | 8 | 8 | 355 | 0 |

The observed AMDD category values include values already seen by the current
supply product bridge, and also additional values needing review before a
complete AMDD HF-holder slice consumes product/base-unit meaning:

```text
ACT20
ACT40
ACT60
ACT80
MRDT25
MRDT
DRDT10
DRDT
DRDT25
PMQ15MGTape10Tablets
PMQTape10Tablets
PMQ
ARTINJ
ARTSUPP
```

Immediate implication: product bridge coverage should be profiled for the
AMDD HF-facing and stock-position lanes before those lanes are accepted as
product quantity or inventory inputs.

## Problem Boundaries To Preserve

These are problem boundaries, not final design rules:

- `hf_receipt_902` appears to be the strongest AMDD candidate for stock received
  at a holder near the HF boundary, but its movement sign and holder role still
  need an accepted contract.
- `hf_return_904` appears to be the strongest AMDD candidate for stock returned
  from a holder near the HF boundary, but return reason, sign, and closeout
  meaning are not settled.
- `wh_stocktake_901` appears to be a stock-position/snapshot candidate with a
  large AMDD HFS target footprint, but its exact role is not settled because the
  declared `entry_type` field was not populated in observed tall rows on the
  temporary replica.
- `wh_team_receipt_902` and `wh_team_returns_904` remain team/store movement
  evidence, not proof of settled custody, HF inventory, or closeout.
- `disbursement_invoice_903`, `inbound_receipt_902`, and `stock_transfer_905`
  are AMDD chain-point evidence, but the current problem definition does not
  decide whether they are needed for the first HF-holder slice.
- User, team, managed-team, assignment, form eligibility, campaign target-list,
  and reporting/management concerns are source context and status evidence for
  this problem. They should not be silently converted into routine inventory
  requirement classes.
- Routine and AMDD may later meet through a shared inventory or downstream
  interface, but the first AMDD definition must not assume they share one stock
  pool, one holder role, or one reporting denominator.

## Prior Active-Doc Evidence And Context

Earlier AMDD/campaign/routine docs provide real profiled evidence and modeling
constraints that should be carried into the next slice. These findings should be
validated before they are promoted into accepted AMDD roles, signs, or holder
rules. They should not be discarded just because earlier guardrails are not
allowed to block AMDD-specific work.

| prior evidence/context | how to use it in the AMDD problem |
| --- | --- |
| Platform and layer contracts require metadata + active submissions/events/tall as the observed source path, with UIDs as selectors and labels as diagnostics. | Start any AMDD profiling or build from the standard platform observed path. Do not restart from pivots or raw JSON unless a documented exception is needed. |
| `supply_campaign_team_movement_authority_projection` keeps observed movement, planned store/work context, observed store/work context, AMDD property corroboration, selected Team, and managed-team relation separate. | Reuse the separation of concerns. Do not flatten those columns into one custody owner or holder role. |
| AMDD team movement store/work context included MU-like, admin-like, and health-facility-like platform org units. | A facility-like org unit can be a store point. Classify platform org-unit identity separately from AMDD chain-point role. |
| AMDD `wh_org_unit_uid` properties fully corroborated the `wh_team_*` profiled slice. | Treat as strong corroboration when present, not as a required source for every AMDD template. |
| `team_managed_teams` resolved selected Team rows in the AMDD team movement slice. | Treat as selectable-team/access/reachability evidence for templates with Team fields, not as universal custody or ownership. |
| Routine custody docs explicitly separate campaign, temporary custody, returns, warehouse, and routine dispatch. | Do not inherit routine MU/HF receipt semantics into AMDD just because a template label is similar. |
| Routine inventory handoff has accepted routine-only semantics for `target_hf_code`, receipt sign, selected stocktake snapshots, and inferred/apparent consumption. | Use as a later interface pattern only. Do not copy routine signs, holder denominator, or inference rules into AMDD before AMDD declares them. |
| Prior notes distinguish corrupted/expired HF returns from campaign team returns of stock not handed over to HFs. | Keep `hf_return_904` and `wh_team_returns_904` as separate return contexts until closeout policy decides their signs and meaning. |
| AMDD product quantity projection is checked, but it embeds observed source extraction inside the projection build. | Use it as transition evidence for expected category/quantity behavior. Do not consume it as the durable observed layer for AMDD inventory. |
| Product bridge uses source category plus source quantity context, and separates `movement_quantity` from `stocktake_balance`. | AMDD HF-holder product work must re-check category coverage and quantity context before accepting product/base-unit rows. |
| ITN planned-scope profiling supports a broad campaign comparison family, but lacks observed movement rows in this database. | ITN is evidence for later generic campaign promotion only. It does not block AMDD-only profiling or modeling. |
| Active README and layer reconciliation mark archived legacy/pivot paths as removal-bound or provenance-only. | Use archived traces only to understand history and questions; do not make them validation inputs or runtime dependencies. |

The common modeling lesson is:

```text
source evidence/context
-> candidate role/status
-> accepted role only after the slice declares source authority and checks it
```

This means earlier guardrails should be carried as review context and failure
policies, not as pre-baked AMDD roles.

Final pass finding: there is no active AMDD HF-holder inventory build already
waiting in the repository. The active material is a checked AMDD team/store
authority projection, a checked AMDD team/store product quantity projection,
read-only campaign/HF-holder profiling scaffolding, a shared product bridge,
and routine-only inventory contracts that define a possible future meeting
shape without defining AMDD.

## What Can Continue Without Database Connection

The following work does not need the database connection to return:

1. Keep this problem definition as the AMDD-only handoff.
2. Draft the next read-only profiling questions and expected output columns.
3. Decide the first candidate source set to profile, without accepting roles:
   `hf_receipt_902`, `hf_return_904`, `wh_stocktake_901`, and the already
   checked `wh_team_*` context as comparison evidence.
4. Decide the layer sequence and candidate surface responsibilities before
   writing build SQL.
5. Prepare agent handoffs that say ITN is only a generic campaign-promotion
   comparison gate, not an AMDD blocker.

This work is enough to continue problem modeling and design discussion. It is
not enough to accept counts, statuses, product coverage, holder roles, or
movement signs.

## What Must Wait For Database Validation

These decisions must wait for a connected profiling/check pass:

1. Final row counts and active/deleted reconciliation for each AMDD template.
2. Whether `hf_receipt_902` and `hf_return_904` are sufficient for the first
   AMDD HF-holder movement slice.
3. Whether any `wh_stocktake_901` rows qualify as holder stock snapshots, and
   at what holder grain.
4. Whether AMDD target groups, generic health-facility groups, CHV groups, and
   platform org-unit levels support one holder denominator or require
   status-bearing alternatives.
5. Whether additional category values or explicit UOM rows require product
   bridge extension before AMDD HF-holder quantity rows can be accepted.
6. Whether existing AMDD team/store projections should be consumed as context,
   rebuilt from a new observed AMDD layer, or left only as comparison evidence.
7. Movement signs, return meaning, closeout semantics, and any routine meeting
   grain.

## User Questions To Keep Visible

The AMDD slice should help answer these questions without mixing layers:

1. Which AMDD submissions directly change, observe, or reconcile stock at the
   holder boundary?
2. Which platform org unit is referenced, and is it acting as a holder, target,
   temporary store/distribution point, team work point, or another AMDD
   chain point for that row?
3. Is the same platform health facility also a temporary store or target in the
   same campaign context?
4. Which stock movement or stock-position effect is represented: receive,
   return, transfer, disburse, observe balance, reconcile, or unknown?
5. Which campaign/user/team/target-list fields are only lineage or status, and
   which, if any, classify the chain-point role?
6. At what grain can AMDD later meet routine without importing AMDD management
   stories into routine requirements: platform org unit, bridged HF, AMDD
   holder, product, month/period, or another accepted holder-period grain?
7. What downstream chain begins after this boundary: consumer/patient service,
   campaign closeout, stock reconciliation, readiness, or reporting?

## Candidate Modeling Path, Not Yet Accepted

If the next profiling pass supports it, the clean minimal path is likely:

```text
read-only AMDD holder-lane profile
-> AMDD observed stock movement/detail candidate
-> AMDD holder or chain-point context projection
-> AMDD product quantity projection through the shared product bridge
-> AMDD inventory/closeout handoff only after signs and status policy settle
-> later routine meeting surface, if a shared holder/product/period grain is
   explicitly accepted
```

The path should prefer activity/template/source context as columns instead of
creating one table per AMDD template. Candidate object names and exact grains
should be chosen only after the read-only profile proves the row shape.

Do not begin with a ledger. Do not begin with BI. Do not begin by promoting
campaign relationships into `ref_core`. Do not make ITN a prerequisite for the
AMDD-only lane unless the work changes into a generic campaign model.

## Read-Only Profiling Handoff For Connection Return

The next connected pass should profile, without creating durable objects:

1. Source dictionary: activity UID, template UIDs, template versions,
   canonical elements, repeat parents, output names, field roles, and disabled
   config collisions.
2. Active source footprint: submissions, root events, detail events, tall rows,
   active/deleted exclusions, and pivot lag only as diagnostic evidence.
3. Field lanes: `Team`, category, quantity, UOM, date/voucher/context fields,
   and `wh_entry_type` or equivalent stocktake context fields.
4. Row conservation: root/detail event counts, category/quantity pair
   completeness, duplicate source values, missing quantities, and parse
   quality.
5. Assignment and observed org unit: assignment target resolved through
   `public.org_unit.id`, observed submission org unit, alignment/mismatch, and
   missing assignment cases.
6. Org-unit classification evidence: AMDD HFS target groups, generic
   `health_facilities`, AMDD CHV target/groups, malaria-unit groups, admin
   level, and any temporary/store-like signals.
7. Team and responsibility evidence: submitting team, selected `Team` field
   where present, active same-activity assignment, `team_managed_teams`, and
   user/team evidence as lineage or status only.
8. AMDD properties evidence: `assignment.properties_map.wh_org_unit_uid` and
   `team.properties_map.wh_org_unit_uid` when present, as corroboration rather
   than a required source for all templates.
9. Product bridge pressure: all category values by template and quantity
   context, explicit UOM rows, bridge hits/misses, and unsupported quantity
   contexts.
10. Return and stocktake split: keep `hf_return_904`, `wh_team_returns_904`,
    `wh_stocktake_901`, and `wh_team_*` movement rows separate until the
    profile shows which roles and signs can be accepted.

The expected output of that pass is a short decision note: first accepted AMDD
candidate scope, required unresolved/status columns, whether stocktake enters
the first slice, and whether product bridge work is required before any build.

## Open Questions For The Next Slice

1. Which AMDD source rows define the first minimal HF-holder stock interface:
   only `hf_receipt_902` and `hf_return_904`, or also selected
   `wh_stocktake_901` rows?
2. What is the accepted AMDD holder denominator for this slice:
   `amd_01_jan2026_hfs_target`, generic `health_facilities`, a reviewed bridge,
   or a status-bearing combination?
3. How should the same platform org unit be represented when it is both an AMDD
   target and a temporary distribution/store point?
4. What movement signs apply to AMDD HF receipt, return, transfer, disbursement,
   and team movement rows?
5. Is `wh_stocktake_901` a holder balance snapshot, a warehouse/store snapshot,
   a mixed template, or something requiring row-level role classification?
6. Which category values require product bridge extension before AMDD HF-holder
   quantity rows can become accepted inventory inputs?
7. Which user/team/campaign management fields are required only for lineage and
   status, and which, if any, are required to classify a holder role?
8. At what grain may AMDD meet routine: platform org unit, bridged HF, AMDD
   target holder, product, month/period, or another accepted holder-period grain?
9. Which downstream chain begins after this holder boundary: consumer/patient
   service, campaign closeout, stock reconciliation, readiness, or reporting?

## First Investigation Anchor

A later profiling slice can start from this neutral source set without deciding
final roles in advance:

```text
AMDD activity JD0PHjVL1r5
templates:
  hf_receipt_902
  hf_return_904
  wh_stocktake_901
  wh_team_receipt_902
  wh_team_returns_904
  disbursement_invoice_903
  inbound_receipt_902
  stock_transfer_905

source dimensions to carry:
  submission/event/tall lineage
  template and field role
  assignment target org unit
  observed submission org unit
  org-unit group memberships, especially AMDD HFS target groups
  submitting team
  selected Team, when the template has a Team field
  managed-team relationship, when relevant
  AMDD properties-map store keys, when present
  voucher/date/supplier/receiver fields
  category and quantity detail rows
  unresolved product/category values
```

The output of that future investigation should be profiling evidence and
candidate statuses first. It should not skip directly to a ledger or merge AMDD
into routine until the holder role, product bridge, movement signs, and accepted
meeting grain are explicit.
