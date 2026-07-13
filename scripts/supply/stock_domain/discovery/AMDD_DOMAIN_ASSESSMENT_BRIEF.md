# AMDD Domain Assessment Brief

Date: 2026-07-13

Status: active Sequence 2 read-only assessment instructions. This brief
authorizes no implementation and accepts no existing AMDD interpretation merely
because it appears in an accepted contract or checked object.

## Objective

Determine what AMDD source and reference evidence can support as a durable,
provenance-preserving input to the intended stock domain.

The assessor must answer:

> If the current AMDD contracts, SQL layers, accountability candidates, mixed
> routine interface, and dashboard did not exist, what observations,
> movements, holders, counterparties, boundaries, accountability comparisons,
> and limitations would the source/reference evidence and confirmed
> operational meanings justify?

Only after constructing that independent answer should the assessor compare it
with current AMDD work.

## Evidence Roles

| evidence family | role in Sequence 2 | caution |
| --- | --- | --- |
| Platform canonical source contract | Defines how source metadata and observed submissions are read. | DataRun mechanics do not supply AMDD business meaning by themselves. |
| Assignment forms and team permissions | Planned form eligibility against an assigned org unit. | Eligibility is not custody, ownership, stock effect, or proof of submission. |
| Assignment target and declared relationships | Candidate target-holder, store-point, and team context. | Properties and managed-team links need role-specific interpretation. |
| Active `data_submission` plus canonical observed values | Shows what was submitted and against which configured context. | Observed participation cannot create planned scope or holder authority. |
| `events` and `tall_canonical` | Transformed access to observed values and source lineage. | Their creation/update times may be replay or backfill times and are not business chronology. |
| `_airbyte_*` columns | Technical sync metadata only. | Never evidence activity, movement, observation, correction, or business time. |
| Business and inventory-staff explanations | Supplies operational meaning where mechanics cannot. | Record as dated decisions; do not rewrite source facts. |
| Existing AMDD contracts and checked objects | Historical claims, implemented behavior, counts, and invariants to test. | They are subjects of review, not the target specification. |
| AMDD/routine interfaces and Dashboard 190 | Evidence of downstream assumptions and consumer pressure. | Must not dictate AMDD facts or pull Sequence 2 into dashboard repair. |

## Two-Pass Method

### Pass A: independent AMDD reconstruction

Proceed in these bounded gates:

1. activity/template source authority and lane map;
2. target-holder, store-point, distribution-team, and counterparty identity;
3. product identity, raw quantities, units, and readiness;
4. observation grain, competing submissions, stocktake selection, and
   corrections;
5. movement sides, effective time, and source coverage;
6. store-point, distribution-team, and target-holder accountability components;
7. campaign boundary, cleanup/opening meaning, reconciliation, and missing
   middle-chain facts; and
8. technology-neutral AMDD handoff plus divergence review.

## Sequence 2 Exit Lock

As of 2026-07-14, items 1 through 5 above are closed through ADR-010 to
ADR-014. Only these three existing responsibilities remain:

1. `AMDD-008`: accountability components and comparability;
2. `AMDD-009`: campaign boundary and missing middle-chain treatment; and
3. `AMDD-010`: technology-neutral AMDD handoff and current-work divergence
   consolidation.

No additional Sequence 2 discovery gate may be introduced. An adjacent
finding must be classified under an existing later gate, retained as an
explicit missing/unresolved status, or included in one of these three owned
responsibilities. It blocks exit only when the AMDD handoff cannot represent
the fact or limitation honestly without a business decision.

AMDD-010 closes Sequence 2. The next work is Sequence 3 shared conceptual
modeling, not another AMDD reassessment pass.

For every candidate fact, declare whether it is observed, referenced, derived,
policy-calculated, user-decided, or unsupported.

### Pass B: divergence review

After Pass A is understandable without current object names, compare it with:

```text
activity/template semantic reference
-> observed detail and submission status
-> product/unit bridge consumption
-> inventory/accountability handoff
-> stocktake selection
-> reconciliation/accountability candidate
-> AMDD/routine boundary interface
-> reporting and dashboard presentation
```

Classify every difference under the program's `F0` through `F5` scheme. A
passing technical check proves conformance to the current rule, not that the
rule is the correct domain meaning.

## Drift Controls

Sequence 2 does not:

- repair Dashboard 190 or certify any consumer metric;
- copy routine monthly rules into AMDD;
- create the shared physical stock model;
- infer planned holders or applicable products from observed submissions;
- treat selectable-team access as custody or ownership;
- treat a candidate store-point property as a universal identity override;
- guess missing movement sides, units, returns, transfers, or corrections;
- accept a complete ledger when the middle chain is incomplete;
- define stockout, replenishment, operational-case, due/finality, or current
  stock policy; or
- mutate SQL objects, contracts, source data, or Superset assets during a
  read-only gate.

Adjacent findings are registered at their owning later gate and do not block a
safe AMDD pass when source-visible issue statuses can preserve them.

## Sequence 2 Exit Standard

Sequence 2 is complete only when a reviewer can see:

- exact current and historical AMDD source scope;
- independently supported holder and counterparty meanings;
- natural grains and time roles for observations and movements;
- supported product/unit and stock-effect boundaries;
- which accountability components are observed, comparable, or missing;
- what the campaign cleanup boundary can and cannot establish;
- how competing, unmatched, no-detail, late, and corrective evidence survives;
- which existing choices survive independent review and why; and
- a technology-neutral AMDD handoff that can meet the routine handoff in
  Sequence 3 without inheriting accidental physical structure.

No target SQL, target table family, migration, or dashboard revision is
required for this exit.
