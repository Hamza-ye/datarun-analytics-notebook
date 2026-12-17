# Sequence 0: Stock Domain Control Framework

Date: 2026-07-12

Status: documentation drafted, locally checked, and accepted by the program
owner on 2026-07-12. No implementation authorized or performed.

## Objective

Establish a controlled, evidence-first program boundary before reassessing
routine supply or designing a shared routine/AMDD stock model.

## Authorized Changes

- Add a new documentation-only `scripts/supply/stock_domain/` work area.
- Reference existing accepted contracts and provenance in place.
- Add a routing link from the supply README.

## Explicit Non-Goals

- No SQL change.
- No database query, rebuild, or object change.
- No Superset query or asset change.
- No patch to existing source, reference, supply, or dashboard contracts.
- No acceptance of campaign boundary as opening/reset truth.
- No target physical model, table design, or implementation sequence beyond
  the stage-gated program roadmap.
- No Sequence 1 routine assessment.

## Authority And Inputs Reviewed

Repository state:

- branch `main`;
- HEAD `9c5f46a Close AMDD stocktake UOM gate`;
- worktree clean before Sequence 0 edits; and
- local branch ahead of `origin/main` by 10 commits.

Primary documents reviewed:

- upstream README and authority order;
- platform canonical source contract;
- reference list layering contract;
- minimal reference spine;
- upstream decision-gate register;
- work-schema disposition audit;
- AMDD source-authority worksheet;
- supply README;
- current routine and AMDD supply contracts;
- routine consumer-contract exploration; and
- Task31, Task36, Task37, Task39, and Task40 standing/provenance.

The session handoff supplied the current database/dashboard operational notes
and the instruction to reopen routine supply under the reference-first
discipline.

## Findings Carried Into The Framework

1. Existing lower layers contain substantial checked work and should not be
   discarded merely because their consumer meaning needs reassessment.
2. Technical check state, business-decision state, assertion class, and
   consumer-review state must be tracked separately.
3. Routine supply is bounded by an accepted lower-layer handoff but is not an
   accepted complete routine stock or consumer model.
4. The AMDD/routine boundary is traceable investigative evidence, not official
   opening/reset or complete multi-period ledger truth.
5. Expected reporting population, corrective-action lifecycle, replenishment
   policy, and complete store-point closeout remain outside the current
   boundary.
6. Consumer contexts share facts but require different population, time,
   aggregation, workflow, and presentation contracts.
7. Existing documentation contains known status inconsistencies that are
   classified as separate `F1` reconciliation work; they were not patched as
   part of Sequence 0.
8. The routine assessor must not be anchored by historical `accepted` labels,
   task boundaries, object names, or prohibitions. Sequence 1 therefore uses an
   independent reconstruction followed by a current-state divergence review.

## Outputs

- [Program README](../README.md)
- [Modeling charter](../charter/STOCK_DOMAIN_MODELING_CHARTER.md)
- [Scope and consumers](../charter/STOCK_DOMAIN_SCOPE_AND_CONSUMERS.md)
- [Current-state baseline](../discovery/STOCK_DOMAIN_BASELINE_2026_07.md)
- [Routine assessment brief](../discovery/ROUTINE_DOMAIN_ASSESSMENT_BRIEF.md)
- [Domain glossary](../glossary/STOCK_DOMAIN_GLOSSARY.md)
- [Assertion register](../glossary/STOCK_ASSERTION_REGISTER.md)
- [Decision-gate register](../decisions/STOCK_DOMAIN_DECISION_GATE_REGISTER.md)
- [Agent working protocol](../runbooks/AGENT_WORKING_PROTOCOL.md)

The main supply README now routes readers to this program.

## Verification

- `git diff --check` passed.
- All relative Markdown links inside `scripts/supply/stock_domain` resolved to
  existing local paths.
- Recorded materialized counts were cross-checked against Task31, Task35,
  Task36, Task37, Task39, Task40, and the supply README.
- Boundary/opening/reset, missing-receipt, nonconsecutive-period,
  corrective-action, and consumer-review limitations were cross-checked against
  the current contracts.
- No database or Superset validation was claimed.

## Files Affected

Added under `scripts/supply/stock_domain/`:

- [`README.md`](../../README.md);
- `charter/STOCK_DOMAIN_MODELING_CHARTER.md`;
- `charter/STOCK_DOMAIN_SCOPE_AND_CONSUMERS.md`;
- `discovery/STOCK_DOMAIN_BASELINE_2026_07.md`;
- `glossary/STOCK_DOMAIN_GLOSSARY.md`;
- `glossary/STOCK_ASSERTION_REGISTER.md`;
- `decisions/STOCK_DOMAIN_DECISION_GATE_REGISTER.md`;
- `runbooks/AGENT_WORKING_PROTOCOL.md`; and
- this provenance note.

Patched:

- [`activities/supply/README.md`](../../README.md) with a routing link only.

## Exit Gate

The Sequence 0 gate is closed:

```text
SDM-000-sequence-0-control-framework = closed_2026_07_12
```

The acceptance is recorded in
[ADR-000](../decisions/ADR-000-SEQUENCE-0-CONTROL-FRAMEWORK.md). It accepts the
control framework, not unresolved stock definitions or policies. The next
bounded task is a read-only Sequence 1 assessment of
`RTN-001-activity-template-authority`.
