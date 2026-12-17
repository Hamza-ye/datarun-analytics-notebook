# Stock Domain Agent Working Protocol

Date: 2026-07-12

Status: accepted on 2026-07-12 as the stock-domain operating protocol. This
controls how an agent works through the program; it does not authorize a
particular implementation task.

## Stage And Commit Standard

Use a version-control checkpoint when a bounded unit is complete and locally
validated. A normal commit should contain one coherent unit such as:

- an accepted decision/control checkpoint;
- one completed assessment finding set;
- one accepted contract or deliberate contract patch;
- one implementation slice with its checks and provenance; or
- one bounded documentation reconciliation.

Before committing:

1. inspect the worktree and preserve unrelated user changes;
2. review the complete scoped diff;
3. run the checks appropriate to the change;
4. update provenance, gates, and affected indexes;
5. stage explicit scoped paths rather than relying on broad accidental scope;
6. inspect the staged diff; and
7. commit with an outcome-oriented message.

Do not combine unrelated assessment, contract, database, and dashboard work in
one commit. Do not create ceremony-only commits that record no durable outcome.
Do not amend or rewrite earlier checkpoints unless the program owner requests
it.

## Objective

Make each task bounded, reviewable, reproducible, and safe against accidental
semantic promotion. The protocol separates investigation, decision, contract,
implementation, verification, and consumer acceptance.

## Default Task Loop

```text
1. orient to authority and current repository state
2. declare the task-owned question, inputs, outputs, and exit condition
3. inspect existing evidence before proposing changes
4. profile only the bounded question
5. separate fact from inference and unknowns
6. classify every material finding
7. register decisions that evidence cannot settle
8. propose the narrowest next contract or action
9. obtain acceptance when business meaning changes
10. implement only the accepted bounded contract
11. verify invariants, lineage, and replay behavior
12. reconcile documentation and stop at the next gate
```

Investigation and documentation may finish without implementation. That is a
successful outcome when the evidence exposes an unresolved gate or missing
source fact.

## Assessment Mode Versus Implementation Mode

Do not use one contract posture for both activities.

In **assessment mode**:

- current contracts, SQL, checks, and outputs are subjects of review;
- historical `accepted` status does not protect a rule from challenge;
- reconstruct the domain independently before comparing the current design;
- current “do not” clauses describe either durable safety rules or the original
  task boundary; identify which kind each clause is;
- recommend any `F0` through `F5` outcome supported by evidence; and
- make no implementation or contract mutation.

In **implementation mode**:

- an explicitly reviewed decision and accepted contract govern the build;
- current operational behavior is changed only within the authorized scope;
- affected checks and downstream dependencies must be replayed; and
- assessment findings not included in the authorization remain registered,
  not opportunistically implemented.

For the routine reassessment, follow the two-pass method in
[ROUTINE_DOMAIN_ASSESSMENT_BRIEF.md](../discovery/ROUTINE_DOMAIN_ASSESSMENT_BRIEF.md).

## Before Starting Any Task

The agent must:

1. read this protocol, the charter, current decision gates, the applicable
   assessment brief, and relevant current contracts/provenance with their
   evidence roles understood;
2. inspect `git status` and preserve unrelated user changes;
3. state the task objective, authorized mutations, owned outputs, and exit gate;
4. identify the authority order for the evidence being used;
5. identify whether database or Superset evidence must be refreshed;
6. state which existing outputs are evidence rather than authority; and
7. create or update a bounded task plan.

Before any Superset dashboard, chart, SQL Lab, or dataset activity, also read:

- [`superset-lab/START_HERE.md`](../../../../superset-lab/START_HERE.md);
- [`superset-lab/MCP_ENABLEMENT_STATUS.md`](../../../../superset-lab/MCP_ENABLEMENT_STATUS.md); and
- [`superset-lab/USER_MCP_PLAYBOOK.md`](../../../../superset-lab/USER_MCP_PLAYBOOK.md).

Use the repository's local Superset MCP flow. Do not substitute the previously
discussed public API host.

Database work uses the isolated local mirror first while remote connectivity is
unreliable. Follow [LOCAL_MIRROR_WORKFLOW.md](LOCAL_MIRROR_WORKFLOW.md) and keep
local validation status separate from remote application/replay status.

## Task Boundary Record

Every material task should create one dated provenance note using this shape:

```markdown
# Task N: <bounded title>

Date:
Status: investigation | decision_pending | accepted_for_build | built_checked |
        reviewed_accepted | blocked

## Objective
## Why This Task Exists
## Authorized Changes
## Owned Boundary
## Authority And Inputs
## Evidence/Profile Method
## Findings
## Finding Classifications
## Decisions And Open Gates
## Proposed Contract Or Narrow Change
## Implementation (only when authorized)
## Verification And Reconciliation
## Files/Objects Affected
## Limitations
## Exit Gate And Next Bounded Task
```

Status wording must not collapse technical and business review states. For
example, use `built_checked; consumer review not done` when both are true.

## Single-Owner Boundary Rule

Each task owns one bounded question and records only the evidence, findings,
decisions, and outputs needed to close that question. Describe that boundary
positively through its accepted inputs, produced outputs, and exit condition.

When another gate is a direct dependency, cite its gate or accepted contract by
identifier and consume only its declared output. Do not reproduce its narrative,
restate its unresolved alternatives, or add precautionary commentary about
unowned future work. A rule is explained in its owning document; downstream
tasks cite it.

Evidence that belongs to another grain or gate remains separately named and
status-bearing. Its presence in a source row does not make it an input to the
current task's classification.

## Evidence Discipline

For every important claim, record:

- authoritative input;
- natural/source key;
- source and business time fields;
- profile query or reproducible check;
- row count and exception count;
- whether the result is observed, referenced, derived, policy-calculated, or
  user-decided;
- technical verification state;
- business/consumer review state; and
- limitation or alternative interpretation.

Database evidence must state the host, database, date/time, and whether the
result was freshly run or copied from a prior checked replay.

Do not describe last-replay counts as current without a fresh check.

## Finding Classification

Assign one primary classification from the charter:

| code | required next behavior |
| --- | --- |
| `F0` No change required | Record evidence and retain the contract. |
| `F1` Documentation or naming correction | Patch only the misleading/stale documentation in a bounded task. |
| `F2` Narrow defect correction | Prove the defect, assess impact, patch narrowly, and replay affected checks. |
| `F3` Missing companion surface | Preserve existing facts; specify the new population/QA/trace/lifecycle/semantic surface independently. |
| `F4` Missing source fact | Stop unsupported calculation; document the missing source or explicit limitation. |
| `F5` Unresolved business-policy decision | Add/update a decision gate with alternatives and a safe default. |

Never choose `F2` merely because a current result is inconvenient for a
dashboard. Never choose `F4` before checking whether the fact exists under a
different accepted source lane.

## Decision Discipline

When evidence cannot settle a material business choice, the agent must provide:

1. the exact question;
2. evidence already known;
3. viable alternatives;
4. consequences for grain, history, calculations, and consumers;
5. the safe default while open;
6. the trigger that makes the decision necessary;
7. affected contracts and surfaces; and
8. the required owner/reviewer.

The agent may recommend an option, but must label the recommendation as such.
It must not encode that option before acceptance.

Accepted material decisions receive a dated ADR or contract patch. The
decision-gate register links to the durable record and marks the gate closed.

## Contract-First Change Discipline

Before implementation, the accepted contract must state:

- business purpose and non-goals;
- exact grain and uniqueness key;
- accepted inputs and prohibited dependencies;
- identity and reference authority;
- quantity and unit semantics;
- observation, business, submission, and effective-time meaning;
- inclusion, exclusion, selection, and precedence rules;
- null, missing, warning, unmatched, competing, and superseded behavior;
- immutability/correction behavior;
- source-trace requirements;
- required invariants and reconciliation checks;
- consumer-safe aggregation rules; and
- stop points for future extensions.

The contract should be understandable without reading implementation SQL.

## Implementation Discipline

When a build is authorized:

1. implement the narrowest accepted layer;
2. keep observed source values separate from reference enrichment and derived
   calculations;
3. preserve routine/campaign provenance;
4. do not overwrite source facts or remove exceptional evidence;
5. use explicit, responsibility-bearing names rather than `canonical`,
   `final`, `truth`, `trial`, or `mvp` unless the documented lifecycle requires
   one;
6. avoid copying logic into several downstream views; keep each rule in its
   owning contract/layer;
7. make builds idempotent and dependency order explicit;
8. add source trace at the same time as the derived value, not afterward; and
9. do not extend task scope to fix adjacent findings—register them separately.

Existing accepted contracts are referenced in place. They are patched only
when a proven change in durable meaning or a bounded defect requires it.

## Minimum Verification

Every implemented fact or projection must check, as applicable:

- grain/key uniqueness;
- row conservation from eligible input to output and explicit exception paths;
- deterministic snapshot/precedence selection;
- product and UOM eligibility;
- no unsupported conversion or sign;
- no identity or target scope inferred from observations;
- missing/unmatched/warning/competing evidence visibility;
- formula equality at row level;
- quantity conservation for comparisons where the input facts support it;
- source-trace referential integrity and component count reconciliation;
- isolation from parked, stale pivot, removal-bound, or prohibited inputs;
- stable behavior on repeated rebuild; and
- consumer aggregation safety at declared grains.

A check proves implementation conformance to the accepted contract. It does
not prove that the contract's business meaning has been accepted by users.

## Thin-Slice Rule

Before broad implementation of the shared model, prove a bounded vertical slice
that includes at least:

- a normal matched holder/product;
- a stockout candidate;
- multiple routine receipts/top-ups;
- competing stocktakes;
- a missing report;
- a negative discrepancy;
- an unmatched AMDD holder;
- a product/UOM issue; and
- a later correction or explicit synthetic correction scenario.

The slice must trace:

```text
source record
-> reference identity
-> domain fact
-> derived state
-> issue/case linkage
-> consumer value
```

Synthetic correction evidence may validate model behavior, but it must be
clearly labeled and must not be presented as an observed production correction.

## Documentation And Change Reconciliation

At task completion:

1. update the provenance note with actual results;
2. patch affected contracts only if their durable rules changed;
3. update the assertion register for changed claims;
4. close or add decision gates;
5. update the glossary only when controlled meaning changed;
6. update README/index status without turning it into a detailed progress log;
7. update object disposition when database objects are created, replaced,
   parked, or removed;
8. record row-count evidence as dated, not permanent thresholds;
9. inspect the complete repository diff; and
10. stop at the declared exit gate.

Do not mix documentation reconciliation, model redesign, database builds, and
dashboard changes in one task unless the accepted task boundary explicitly
requires the whole vertical slice.

## Mandatory Stop Conditions

Stop and request review when work would:

- establish or change official opening/reset/current stock meaning;
- change holder, custodian, source, destination, target population, or identity
  authority;
- introduce a product/UOM rule or movement sign;
- hide, collapse, overwrite, or discard source/exception evidence;
- infer missing movements, missing reporting, or nonconsecutive periods;
- define stockout, near-stockout, replenishment, accountability, or case
  lifecycle policy;
- change correction precedence or effective-time behavior;
- promote a candidate comparison into a certified balance or reconciliation;
- add case/surveillance correlation;
- change an accepted contract outside a proven narrow correction; or
- create/materially revise management-facing Superset assets.

## Sequence 1 Start Protocol

After Sequence 0 review, begin with a read-only routine authority assessment.
Perform independent reconstruction before current-state comparison:

```text
RTN-001 activity/template authority
-> RTN-002 holder/source meaning
-> RTN-003 product applicability/UOM
-> RTN-004 snapshot policy
-> RTN-005 time/period semantics
-> RTN-006 receipt coverage/allocation
-> RTN-007 expected population/completeness
-> RTN-008 negative/gap interpretation
```

Sequence 1 should produce findings and classifications before proposing any
routine SQL or contract change. A finding may legitimately conclude `F0` and
retain the existing implementation.
