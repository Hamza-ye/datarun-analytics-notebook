# RTN-009 Routine Handoff And Divergence Consolidation

Date: 2026-07-13

Status: read-only consolidation completed and both Sequence 1 exit conclusions
accepted by the program owner on 2026-07-13 through ADR-009. No source record,
persistent database object, existing contract, or Superset asset was changed.

## Purpose

Close the routine reassessment without allowing current object structure or
historical contract wording to become the target model.

RTN-009 consolidates:

- the independent routine evidence picture accepted in ADR-001 through
  ADR-008;
- a technology-neutral routine fact handoff;
- supported and unsupported claim boundaries;
- current implementation standing and downstream impact; and
- a Pass A versus current-work divergence matrix with explicit dispositions.

## Deliverables

- [Proposed routine domain fact handoff](../models/ROUTINE_DOMAIN_FACT_HANDOFF.md)
- [Reproducible current-implementation divergence profile](../discovery/sql/14_profile_rtn_009_current_implementation_divergence.sql)
- this assessment and divergence matrix

## Evidence And Watermarks

The current-implementation profile ran read-only against the isolated local
mirror on 2026-07-13 using a transaction/rollback. It used exact routine source
pairs and did not use Airbyte or transformed-event time as domain chronology.

Current exact-pair source standing:

| source role | active submissions | latest server-created submission |
| --- | ---: | --- |
| routine receipt | 76 | 2026-06-30 08:03:38.436324 |
| routine stocktake | 6,467 | 2026-07-11 23:07:33.421870 |

Current stored object standing:

| object role | rows | distinct carried source submissions | built at |
| --- | ---: | ---: | --- |
| product quantity projection | 36,680 | 5,642 | 2026-07-03 16:57 UTC |
| stocktake snapshot selection | 28,364 | 4,702 selected UIDs | 2026-07-03 20:04 UTC |
| inventory movement handoff | 28,546 | 4,778 | 2026-07-03 20:15 UTC |
| inventory period inference | 19,308 | n/a | 2026-07-03 20:23 UTC |
| HF reporting completeness MVP | 10,584 | n/a | 2026-07-04 00:11 UTC |

The product projection carries 5,642 distinct submission UIDs while the exact
current source contains 6,543 active receipt/stocktake submissions. These
grains are not directly row-equivalent, but the timestamps and submission
coverage prove the stored pipeline predates current source standing. This is
expected source growth and reinforces `OPS-001`; object names do not imply
freshness.

## Pass A Routine Picture

The accepted independent picture is:

1. Exact activity/template identity defines routine evidence and prevents AMDD
   leakage.
2. Target HF is stocktake holder and routine-receipt destination; submitting
   MU warehouse is the accountable receipt source.
3. Stocktake is a selected-month closing observation, not a movement or a
   physical-count timestamp.
4. Routine receipt is a nonperiodic exceptional top-up movement, not a complete
   inbound stream or reporting obligation.
5. Product effects use accepted physical units, including routine primaquine
   receipt strip ×10 to tablet and stocktake tablet ×1.
6. Source candidates, monitoring presentation, and finalized analytical
   eligibility are separate.
7. Time, participation, analytical eligibility, due state, and finality are
   separate.
8. One reporting obligation exists per eligible target HF/month under the
   declared January-2026 roster baseline; no product denominator exists.
9. Consecutive accepted observations support a bounded signed residual, not
   actual consumption or a complete ledger.
10. Negative residual and nonconsecutive gap evidence remain explicit without
    capping, interpolation, or causal claims.

The full grains, trace, invariants, and claim boundary are in the proposed
[routine handoff](../models/ROUTINE_DOMAIN_FACT_HANDOFF.md).

## What Current Work Gets Right

Current work is not discarded wholesale.

- Observed extraction and reference/authority projection are separated.
- The active calculation path uses the exact routine receipt/stocktake pairs,
  so AMDD rows do not leak into routine inputs.
- Target HF holder and routine receipt direction are broadly aligned with
  ADR-002.
- Source submission/event lineage is retained through lower layers.
- Product mapping for RDT, ACT, and artesunate is numerically aligned with the
  accepted multipliers, apart from ACT naming.
- Routine receipt absence is retained as a row status rather than proof of no
  supply.
- Period inference uses consecutive selected months and keeps nonconsecutive
  intervals out of monthly inference.
- The algebraic previous + recorded top-up - current structure is correct.
- Signed negative values are not silently dropped.
- The parked completeness object is not an input to routine period inference.

These are reusable design/evidence elements. Their existing physical rows are
still stale and cannot be certified under the new meanings without replay.

## Quantified Current Divergence Pressure

### Unit and product effect

- 6,311 current product-projection rows are primaquine under the placeholder
  base unit; receipt rows retain multiplier `1` instead of accepted ×10.
- 2,983 legacy inference rows consume that incompatible primaquine comparison
  and are therefore uncertified.
- 22,770 ACT product rows use the placeholder base unit
  `current_convention_unit`; numeric multiplier 1 is accepted, but the unit
  name is not durable domain meaning.

### Snapshot selection

The July 3 selected snapshot object contains:

| current selector cohort | rows |
| --- | ---: |
| selected HF/product/month rows | 28,364 |
| selected rows that summed repeated product rows | 1,615 |
| selected rows from groups with multiple submission UIDs | 3,609 |
| modified-order versus created-order disagreement | 12 |
| current/future rows labeled `open` | 82 |

The central problem is not the 12 observed ordering disagreements. Latest
modified time lacks correction authority even when it happens to select the
same row. Summing repeated balances and accepting differing candidate UIDs are
also incompatible with ADR-004.

### Time and residual arithmetic

The legacy inference contains 19,308 rows, including 1,488 negative rows and
2,983 primaquine rows. Strict ADR-003 through ADR-008 reconstruction instead
produces 17,184 defensible consecutive windows and 787 negative residuals at
the current source watermark.

The count difference combines source freshness with changed eligibility,
duplicate/competition treatment, corrected primaquine conversion, receipt review status,
and timing rules. It must not be interpreted as a narrow refresh delta.

### Receipt state

The current movement handoff retains 182 receipt detail movements, including
four zero-quantity rows and the repeated ACT40 line candidate. Its downstream
status only distinguishes receipt rows/no rows and general warnings. ADR-006
requires positive, zero-effect, review-required, unresolved holder/unit, and
absent evidence states, and excludes repeated/collision-like candidates from
finalized effect.

### Population and completeness

The parked July 4 object generates 1,512 assignment rows for every January-July
month and labels elapsed absence `missing_report`. It also creates 1,501 July
`pending_current_period` rows. These meanings conflict with ADR-007:

- durable obligation grain is HF/month, not assignment/month;
- `no_submission_as_of` is not missing/late without `POL-003`;
- current month is not an ordinary finalized previous-month expectation;
- submission participation and observation eligibility are separate; and
- finality cannot be inferred from elapsed calendar state.

The object's current roster/identity attributes remain evidence, but its
completeness statuses are uncertified and should not be repaired by relabeling
alone.

### Downstream impact

Two stored downstream routine/AMDD surfaces each copy all 19,308 legacy
inference rows and 1,488 legacy negative flags:

- `supply_amdd_routine_campaign_boundary_interface`; and
- `supply_amdd_routine_boundary_reporting_projection`.

They remain investigative evidence. A future routine contract/build change
requires explicit versioned downstream migration and reconciliation; RTN-009
does not mutate or delete them.

## Pass A Versus Current-Work Divergence Matrix

Each row has one primary finding classification. Secondary impacts are stated
in the disposition.

| topic/surface | accepted Pass A meaning | current standing | primary class | disposition |
| --- | --- | --- | --- | --- |
| Exact routine source pairs | Activity/template pair is part of fact identity; no campaign leakage. | Current core path uses the correct two pairs. | `F0` | Reuse the scope boundary and keep surrounding templates explicitly classified. |
| Observed versus reference layering | Source event/value extraction is separate from holder/scope authority. | Current observed detail and authority projection implement this split. | `F0` | Reuse the layer principle and trace, subject to fresh replay. |
| Receipt holder direction | MU warehouse to target HF, issuer-entered on HF's behalf. | Current handoff sign/destination and source-MU context are directionally aligned. | `F0` | Preserve with clearer issuer-entered wording and unresolved-holder status. |
| Logical HF identity/grain | Use stable target-HF identity; assignment/code are lineage/attributes. | Current keys/grains rely primarily on `target_hf_code`. | `F2` | Later logical contract must use stable HF key and retain code/name; reconcile key migration. |
| ACT unit naming | Strip/blister/course ×1. | `current_convention_unit` placeholder on 22,770 rows. | `F1` | Correct the semantic unit name without numeric conversion change. |
| Primaquine effect | Tablet base unit; receipt strip ×10 and stocktake ×1. | All 6,311 product rows use the placeholder unit; receipt multiplier is `1`, and 2,983 inference rows consume the incompatible comparison. | `F2` | Correct the unit/multiplier in later contract/build and reconcile every downstream affected row. |
| Repeated stocktake product rows | Identical: one value with warning; different: exclude/review. | Current selector sums repeats; 1,615 selected rows carry repeat flag. | `F2` | Replace aggregation logic; retain every detail event and explicit reason. |
| Multiple stocktake UIDs | Same value may be stable with warning; different values excluded from finalized use. | Current selector chooses one latest-modified UID across 3,609 competing groups. | `F2` | Replace finalized selection; keep deterministic latest-created only for provisional display. |
| Correction precedence | No correction truth without immutable revision or explicit replacement link. | Latest modified time is used as selection precedence; old contract describes current platform state. | `F1` | Supersede the authority wording; do not call current selection corrected/reconciled. |
| Transformed-event tie-breaker | Transformed event time has no domain chronology role. | Root-event created time is a secondary selector; current profile showed zero selection impact but it can break ties. | `F2` | Remove from target ordering even though current measured impact is zero. |
| Stocktake time eligibility | Final-day warning/post-period eligible; earlier timing excluded/reviewed; finality separate. | Current `open/closed` calendar flag is the main period gate. | `F2` | Replace with separate calendar, timing, analytical-eligibility, latency, and finality statuses. |
| Routine receipt allocation | Exact effective date in `(previous month-end, current month-end]`. | Current month-bucket window is equivalent for observed consecutive windows. | `F0` | Specify exact-date rule in target contract; no current count defect was observed. |
| Receipt collision/repeat effect | Preserve candidates; review-required rows do not automatically affect finalized arithmetic. | Repeated receipt line is included as movement effect. | `F2` | Exclude review candidates from finalized effect; add synthetic collision/multiple-top-up tests. |
| Receipt evidence status | Positive, zero, review, unresolved, and absent are distinct. | Current downstream status is mainly has/no receipt rows plus generic warning. | `F3` | Add a companion status/trace surface or fields under later logical contract. |
| Consecutive residual algebra | Previous accepted closing + eligible top-ups - current accepted closing. | Current algebra and consecutive-month requirement are structurally aligned. | `F0` | Reuse formula shape only after accepted inputs/units/statuses are rebuilt. |
| Negative residual consumption field | Signed residual preserved; negative is unexplained increase; apparent consumption is `NULL` and magnitude separate. | One signed `inferred_consumption` field includes negatives and can be aggregated. | `F3` | Add split quantities/sign status and aggregation contract; do not cap to zero. |
| Nonconsecutive gaps | No monthly inference; preserve interval and intervening reason states. | Current inference excludes gaps but has no durable gap state/trace product. | `F3` | Retain exclusion and add gap interval/month evidence companion surface. |
| HF/month reporting obligation | One obligation per target HF/month under declared roster version. | Parked object happens to be 1:1 assignment/HF today but keys obligation by assignment. | `F2` | Replace with versioned HF/month population contract; preserve assignment as lineage. |
| Participation versus usability | Submission received, timing/quality eligibility, due, and finality are separate. | Parked object uses one reported flag and calls elapsed absence missing. | `F2` | Replace status model; do not certify or merely relabel current MVP. |
| HF/product applicability | No denominator until effective-dated authority accepted. | No product completeness is in core routine inference; observed product presence remains available. | `F0` | Keep excluded; validate candidate AMDD targeting later under `REF-001`. |
| Source correction history | Immutable revisions/predecessor links required. | Prior same-UID content and explicit replacement lineage are absent. | `F4` | Cannot repair retrospectively; require future source/process capability under `COR-002`. |
| Physical observation time | Unknown unless explicitly recorded later. | No accepted physical count time exists. | `F4` | Continue to state unsupported; never derive it from selected date or event time. |
| Complete ledger/actual consumption | Unsupported because movement coverage is incomplete. | Historical naming includes inventory/ledger and inferred consumption, but facts remain partial. | `F1` | Keep bounded residual terminology and prevent ledger/actual claims. |
| Due/late/finality | Requires business deadline, timezone, grace, close/reopen policy. | Parked MVP infers complete/missing from calendar elapsed. | `F5` | `POL-003` remains the only closure route; no current implementation authority. |
| Current/latest/as-of stock | Separate consumer products require accepted time/population semantics. | Downstream views can aggregate monthly current-side values as if current stock. | `F5` | Keep `POS-001` open and prohibit unqualified current-stock aggregation. |
| Campaign opening/reset | Operational intent confirmed; equation/effective time/coverage/correction remain open. | Existing AMDD boundary copies legacy routine inference and candidate boundary values. | `F5` | Preserve context only; close `POS-002` during later AMDD/shared modeling. |
| Freshness/readiness | Every result carries source/build watermark and accepted refresh/failure behavior. | Stored routine objects are July 3-4 snapshots while source grew through July 11. | `F2` | Do not certify current/latest use; close `OPS-001` before production publication. |
| Legacy downstream routine/AMDD copies | Versioned consumers must use accepted routine contract. | Two stored surfaces copy 19,308 legacy rows/1,488 negatives. | `F3` | Record change impact and migrate/reconcile only after later target contracts/builds. |

## Finding Summary

| primary class | meaning in RTN-009 | outcome |
| --- | --- | --- |
| `F0` | Existing bounded structure survives independent review. | Reuse principle/shape, not stale rows. |
| `F1` | Documentation, naming, or authority wording is misleading. | Supersede deliberately in later contract reconciliation. |
| `F2` | Current behavior conflicts with an accepted rule. | Correct or replace only after target contract/thin-slice authorization. |
| `F3` | Valid core evidence lacks a needed status, trace, gap, population, or consumer surface. | Add companion semantics rather than overloading core facts. |
| `F4` | Required source fact does not exist. | Keep unsupported; introduce future upstream capability if needed. |
| `F5` | More than one policy meaning remains possible. | Keep named decision gate; technical convenience cannot close it. |

## Current Contract Disposition

[`SUPPLY_ROUTINE_INVENTORY_LEDGER_HANDOFF_CONTRACT.md`](../../contracts/SUPPLY_ROUTINE_INVENTORY_LEDGER_HANDOFF_CONTRACT.md) remains historical
accepted evidence for the July 3 implementation. It is not the Sequence 1 exit
handoff because its duplicate aggregation, latest-modified selection,
primaquine unit conversion, open/closed treatment, and negative interpretation are
partly superseded by ADR-003 through ADR-008.

Recommended disposition:

- do not edit it piecemeal during RTN-009;
- do not delete its SQL or stored outputs;
- mark its target replacement/version only when Sequence 5 accepts logical
  contracts;
- migrate current objects through a tested thin slice and explicit downstream
  reconciliation; and
- preserve before/after counts and source trace.

This avoids both extremes: treating historical acceptance as permanent truth
or destroying useful checked evidence before a replacement exists.

## Sequence 1 Exit Assessment

The routine reassessment now satisfies the accepted exit standard:

- source/reference authority and exact current scope are visible;
- holder/source/destination meaning is accepted;
- natural grains for observation, movement, population, reporting state,
  residual, gap, and issue candidate are documented;
- product/UOM, time, selection, correction, and receipt boundaries are explicit;
- supported and unsupported claims are enumerated;
- current implementation choices are independently classified;
- every parked concern has a named later gate or missing-source limitation; and
- the routine result can enter shared modeling without inheriting current
  physical structure.

Due/finality, HF/product applicability, refresh readiness,
current/latest/as-of meaning, campaign opening/reset, correction history,
stockout, replenishment, and operational cases remain explicitly open. None is
required to understand or accept the bounded routine fact handoff.

## Accepted Decision

The program owner accepted these two RTN-009 conclusions on 2026-07-13:

1. Accept [ROUTINE_DOMAIN_FACT_HANDOFF.md](../models/ROUTINE_DOMAIN_FACT_HANDOFF.md)
   as the technology-neutral, bounded routine input to later stock-domain
   modeling, with all named exclusions/gates retained.
2. Accept the divergence matrix dispositions: reuse surviving layer/trace/formula
   principles; leave current objects investigative; and defer correction,
   replacement, migration, and deprecation to later contract/thin-slice work.

RTN-009 and Sequence 1 are closed. The next program step is Sequence 2:
independent AMDD-domain reassessment. No routine SQL/database/Superset mutation
is authorized by that acceptance. See
[ADR-009](../decisions/ADR-009-ROUTINE-DOMAIN-HANDOFF-AND-SEQUENCE-1-EXIT.md).
