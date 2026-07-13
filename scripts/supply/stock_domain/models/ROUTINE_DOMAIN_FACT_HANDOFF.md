# Routine Domain Fact Handoff

Date: 2026-07-13

Status: proposed Sequence 1 exit handoff assembled from accepted ADR-001 through
ADR-008. It is technology-neutral and awaits RTN-009 program-owner review. It
does not authorize physical SQL, supersede source evidence, or certify current
materializations.

## Purpose

Define exactly what routine supply evidence can enter later shared stock-domain
modeling without inheriting current table names, implementation layer cuts, or
unsupported business claims.

The handoff separates:

- preserved source evidence;
- referenced identity and population;
- accepted routine observations and movements;
- derived reporting and interval states; and
- missing facts or later policy decisions.

Routine and AMDD provenance remain separate. This document does not establish
an official campaign opening/reset equation.

## Authority

This handoff is governed by:

1. [ADR-001 routine semantic roles](../decisions/ADR-001-ROUTINE-ACTIVITY-TEMPLATE-SEMANTIC-ROLES.md)
2. [ADR-002 holders, source, and period](../decisions/ADR-002-ROUTINE-HOLDER-SOURCE-AND-STOCKTAKE-PERIOD.md)
3. [ADR-003 product/UOM boundary](../decisions/ADR-003-ROUTINE-PRODUCT-UNITS-AND-PRIMAQUINE-EXCLUSION.md)
4. [ADR-004 stocktake selection/correction policy](../decisions/ADR-004-ROUTINE-STOCKTAKE-SELECTION-AND-CORRECTION-POLICY.md)
5. [ADR-005 time/eligibility semantics](../decisions/ADR-005-ROUTINE-TIME-PERIOD-AND-ELIGIBILITY-SEMANTICS.md)
6. [ADR-006 routine receipt semantics](../decisions/ADR-006-ROUTINE-RECEIPT-COVERAGE-ALLOCATION-AND-STATUS.md)
7. [ADR-007 HF/month population and reporting states](../decisions/ADR-007-ROUTINE-HF-MONTH-POPULATION-AND-REPORTING-STATES.md)
8. [ADR-008 negative residual and gap treatment](../decisions/ADR-008-ROUTINE-NEGATIVE-RESIDUAL-AND-GAP-TREATMENT.md)

Older routine contracts and materializations are implementation evidence under
RTN-009 review. Where they conflict, the accepted ADR meanings govern the
proposed target handoff.

## Exact Source Boundary

### Current stock-domain candidates

| activity | template | source role | accepted handoff role |
| --- | --- | --- | --- |
| `malariaunits_hfs` | `hf_receipt_902` | MU-entered dispatch/delivery against assigned HF | routine recorded exceptional top-up movement candidate |
| `hf_msr` | `wh_stocktake_hf_901` | HF selected-month stock-on-hand submission | routine monthly stock-observation candidate |

Activity and template identity are part of fact identity. Reuse of a template
in AMDD does not transfer routine meaning.

### Preserved but no current routine stock effect

| source | treatment |
| --- | --- |
| `malariaunits_hfs / disbursement_invoice_903` | Preserve as questionable/historical main-warehouse-associated movement evidence. Direction, parties, UOM, and current operational validity remain unsupported; give it no routine stock effect. |
| `malariaunits_hfs / health_facility_supply_301` | Preserve as retrospective monthly supervision/aggregation evidence. It is not a receipt, stocktake, or movement. |
| retired routine templates | Preserve historical source evidence; do not include in current expected scope or current stock effects. |
| primaquine receipt and stocktake rows | Preserve raw values and product identity; exclude cross-context unit-dependent stock effects until the receipt unit is confirmed. |

## Parties, Holders, And Lineage

| role | accepted meaning | authority and boundary |
| --- | --- | --- |
| target HF | Stock holder for routine stocktake and destination holder for routine receipt. | Accepted target/reference identity; use a stable HF key as the logical identity and retain code/name as attributes. |
| source MU warehouse | Accountable issuing holder for routine receipt. | Submitting MU team plus accepted source-MU relationship; route/group cannot replace it. |
| HF team | Routine stocktake reporting persona/access route. | Submission lineage, not a separate stock holder or reporting obligation. |
| assignment | Target/access route and source lineage. | Not the durable stock or obligation grain. |
| submitting user | Source actor lineage. | Does not establish custody, correction authority, or separate obligation. |

An unresolved source MU or target HF remains preserved evidence but cannot
receive an authoritative holder effect until identity is resolved.

## Product And Unit Boundary

| product family | accepted comparison unit rule |
| --- | --- |
| mRDT | receipt pack ×25 to cassette/test; stocktake ×1 |
| dRDT | receipt pack ×10 to cassette/test; stocktake ×1 |
| artesunate 60 mg injection | ampoule/vial ×1 in both contexts |
| ACT20/40/60/80 | strip/blister/full-treatment-course ×1 in both contexts |
| primaquine 15 mg and 7.5 mg | identity/raw quantity only; no accepted receipt-to-stocktake comparison unit |

Product applicability is not inferred from observed rows. `REF-001` owns the
later effective-dated HF/product authority.

## Logical Fact And State Families

### 1. Routine stock observation candidate

Meaning: one submitted claim about stock on hand for a target HF, product, and
selected closing month.

Natural grain:

```text
target HF + product + business month + submission UID
```

Source subgrain is the detail event/row. Preserve every event ID even when
identical repeats collapse to one defensible submission quantity.

Required semantics:

- selected business month and raw submitted date;
- closing-balance meaning;
- quantity and accepted unit status;
- server submission created/modified timestamps;
- submission, assignment, team, user, and detail-event trace;
- repeated-row counts and distinct quantities;
- timing, identity, unit, and evidence-quality status; and
- provisional-monitoring versus finalized-eligibility purpose.

It is not a movement and has no supported physical observation timestamp.

### 2. Accepted monthly stock observation

Meaning: the stable quantity that survives ADR-003 through ADR-005 selection
and eligibility rules.

Natural grain:

```text
target HF + product + business month + selection-rule version
```

Rules:

- one product row: eligible subject to time/unit rules;
- identical repeats in one UID: use once with warning;
- differing repeats in one UID: no accepted quantity;
- multiple UIDs with the same quantity: stable quantity may be eligible with
  competition warning;
- multiple UIDs with different quantities: no finalized observation;
- future/in-progress and pre-final-day submissions: excluded from finalized
  observation under ADR-005; and
- deterministic latest-created ordering is monitoring presentation only, not
  correction authority.

All candidate UIDs/event IDs remain traceable from the accepted observation.

### 3. Routine recorded top-up movement candidate

Meaning: issuer-entered evidence of an exceptional MU-warehouse-to-target-HF
top-up.

Natural source grain:

```text
receipt submission UID + product detail event ID
```

Logical movement-candidate grouping may use submission UID plus product while
retaining every event ID. A repeated product line remains review-required; its
line total is evidence, not automatically finalized effect.

Required semantics:

- source MU holder and target HF holder;
- product, submitted/base unit, and quantity status;
- movement-effective date and submission latency;
- submission and detail-event trace;
- collision/repetition status; and
- effect eligibility.

Absence means `no_recorded_routine_topup`, not zero inbound supply, missing
reporting, or proof that no delivery occurred.

### 4. Routine HF/month reporting obligation

Meaning: the declared expectation that one eligible target HF submits one
routine stocktake for each business month.

Natural grain:

```text
target HF + business month + roster/declaration version
```

Today's 1,512-HF active roster is the program-declared expected baseline from
January 2026. This is declared policy, not reconstructed historical membership.
Assignment/team/user remain access and lineage.

### 5. Routine reporting evidence state

Meaning: as-of participation and observation usability for one HF/month.

Natural grain:

```text
target HF + business month + evidence as-of/build watermark
```

Keep separate:

- expected-scope membership;
- `submission_received_as_of`;
- `time_eligible_observation_as_of`;
- timing/quality issue evidence;
- multiple/competing evidence;
- `no_submission_as_of`;
- due/late state; and
- finality.

Due/late and finality are currently undefined under `POL-003`. Reporting
completeness stops at HF/month; no HF/product denominator exists yet.

### 6. Routine consecutive-interval residual

Meaning: a bounded comparison between two accepted calendar-consecutive
monthly observations using eligible recorded routine top-ups.

Natural grain:

```text
target HF + product + previous business month + current business month
+ derivation-rule version
```

Formula:

```text
signed routine residual
= previous accepted closing balance
  + eligible routine top-ups with effective date in
    (previous month-end, current month-end]
  - current accepted closing balance
```

It is not actual consumption or a complete between-campaign ledger.

Keep separate:

- exact signed residual;
- positive/zero/negative sign status;
- nonnegative apparent-consumption quantity, which is `NULL` for negative
  unresolved rows; and
- unexplained-increase magnitude for negative rows.

Negative rows do not reduce apparent-consumption aggregates and never become
zero consumption by capping.

### 7. Nonconsecutive observation gap

Interval grain:

```text
target HF + product + previous accepted month + next accepted month
+ rule version
```

Intervening-state grain:

```text
gap interval + intervening business month + evidence as-of watermark
```

Gap evidence distinguishes:

- no HF submission as of;
- HF submission received but product not observed;
- timing-ineligible product evidence;
- competing different quantities; and
- within-submission ambiguity.

A gap creates no monthly inference. Never fill zero, carry forward, divide, or
pretend endpoints are consecutive. A multi-period endpoint comparison is
investigation-only and cannot enter monthly totals/trends.

### 8. Analytical issue candidate

Meaning: a deterministic classification of accepted evidence requiring review,
such as unexplained increase, ambiguous observation, or gap state.

Natural grain:

```text
affected observation/residual/gap key + issue class + rule version
```

It is not an operational case. Case ownership, contact, explanation,
correction, reconciliation, and closure belong to Sequence 8.

## Time Roles

| time role | supported meaning |
| --- | --- |
| business month | Selected closing-balance month. |
| stocktake raw selected date | Preserved source value; current first-of-month storage is a month key. |
| physical stocktake time | Unsupported. |
| receipt movement-effective date | Submitted recorded movement date for the exact routine receipt pair. |
| submission created/modified time | Server-recorded source timing/latency; originating timezone remains unconfirmed. |
| Airbyte time | Replica/sync metadata only. |
| transformed event time | Transformation replay/backfill metadata, not domain chronology. |
| calendar state | Future, in-progress, or elapsed only. |
| finality | Unsupported until due/close/correction/refresh policy is accepted. |
| historical as-of source state | Unsupported without retained immutable revisions/snapshots. |

## Supported Claims

Current accepted evidence can support these bounded claims when the relevant
quality/status conditions are carried:

1. DataRun recorded a named routine source submission/event.
2. A target HF reported a selected-month closing-balance candidate for a named
   product and raw/submitted unit.
3. A defensible accepted monthly observation exists under a named rule version.
4. An MU warehouse recorded an exceptional top-up movement to a target HF on a
   submitted effective date.
5. A target HF is in the declared HF/month reporting population.
6. A submission was or was not received as of a named watermark.
7. A received submission did or did not supply a time/quality-eligible monthly
   observation as of that watermark.
8. A signed routine residual exists between consecutive accepted observations.
9. A negative residual is an unexplained stock increase under bounded routine
   evidence.
10. A nonconsecutive interval and its intervening evidence states exist.

## Unsupported Or Separately Gated Claims

The routine handoff cannot currently claim:

- actual consumption;
- a complete receipt stream, movement ledger, or stock ledger;
- an official campaign opening/reset balance;
- physical stocktake time;
- independent HF acknowledgment of receipt;
- a correction/supersession truth or recovery of overwritten same-UID content;
- true historical source state at an arbitrary cutoff;
- missing, late, overdue, or final reporting;
- HF/product/month completeness or product inapplicability;
- selected-period stock as a single current/latest/as-of position;
- stockout, near-stockout, coverage horizon, or demand forecast;
- replenishment need, recommended delivery, or approved quantity;
- causal attribution of unexplained increases; or
- operational case status, ownership, correction, reconciliation, or closure.

Each unresolved claim has a named later gate in the decision register or is an
explicit missing-source limitation.

## Required Trace And Status

Every accepted observation, movement effect, reporting state, residual, and
gap must retain or link to:

1. source activity/template and submission UID;
2. all contributing detail event IDs;
3. assignment/team/user source lineage;
4. accepted holder/product identities and mapping status;
5. raw values and source labels;
6. submitted/effective/business and server timing roles;
7. candidate, warning, review, exclusion, and effect status;
8. selection/derivation/roster rule versions; and
9. source, reference, and build/as-of watermarks.

Non-selected, ambiguous, excluded, unmatched, deleted, and historical evidence
must remain available through trace or companion surfaces.

## Contract Invariants For Later Logical/Physical Design

1. Source submissions/events are never overwritten by analytical selection or
   correction overlays.
2. Activity/template scope is exact and prevents campaign leakage.
3. Holder and expected-scope identity comes from accepted reference authority,
   not observed participation.
4. No unit-dependent effect uses an unresolved conversion.
5. At most one accepted stable observation exists for one HF/product/month and
   rule version; all candidates remain traceable.
6. A stock observation never receives a movement sign.
7. A finalized receipt effect excludes unresolved, repeated-line, and
   collision-like review candidates unless a later accepted resolution exists.
8. Receipt allocation uses movement-effective date, not submission or sync
   time.
9. Monthly residuals require consecutive accepted observations.
10. Negative residuals remain signed and cannot reduce apparent-consumption
    totals.
11. Missing evidence never becomes zero.
12. Population, submission participation, analytical eligibility, due state,
    and finality remain separate.
13. Every quantity is aggregation-safe only within its product/base-unit grain.
14. Rebuilds are deterministic and expose source/reference/rule watermarks.

## Entry Into Later Sequences

If accepted through RTN-009, this document is the bounded routine-domain input
to:

- Sequence 2 independent AMDD reassessment;
- Sequence 3 shared observation/movement/adjustment/decision fact modeling;
- Sequence 4 shared time, population, applicability, and current/latest/as-of
  semantics; and
- Sequence 5 logical contracts.

It is not permission to patch the current routine implementation. Physical
change begins only after later contracts and thin-slice acceptance.
