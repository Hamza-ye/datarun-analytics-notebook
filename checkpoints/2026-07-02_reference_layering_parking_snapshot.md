# 2026-07-02 Reference Layering Parking Snapshot

This is a dated progress snapshot. It is not a contract and should not be used
to override contract language in `scripts/upstream/`.

## Git State

Local `main` and `origin/main` are reconciled and clean at:

```text
ead1b23 Merge origin/main preserving local reconciliation
```

The push issue was caused by a branch divergence:

- local `main` had 41 commits that were not on `origin/main`;
- `origin/main` had one commit that was not local: `b76505b add first names`;
- local also had a related commit, `0f70514 add first names`, from the same
  base but with corrected/broader content.

The remote-only commit touched three ICCM files and conflicted with the local
state. Its changes were an older/partial variant of local work. The
reconciliation used a non-forcing merge:

```text
git merge -s ours --no-ff origin/main
git push origin main
```

No force push was used. The remote-only commit is preserved as a merge parent.

## Current Standing Point

The current upstream/reference work is coherent enough to review as an MVP
checkpoint.

Current source contract:

- platform metadata defines template and canonical field identity;
- `public.events` gives event/root/detail lineage;
- `public.tall_canonical` gives typed canonical submitted values;
- pivots are stale-prone compatibility/provenance artifacts, not source
  contracts.

Current reference-layer strategy:

- keep identity, planned scope, source authority, observed work, and quality
  status separate;
- use `ref_core.target_list` and `ref_core.relationship` only where slices have
  proven a reusable pattern;
- keep old `supply_work` and `iccm_work` surfaces either `candidate` or
  `removal_bound`, with no permanent evidence-only category.

Current supply state:

- active observed source: `supply_work.supply_routine_stock_event_fact_canonical`;
- active authority join candidate:
  `supply_work.supply_routine_ledger_join_trial_canonical`;
- all registered supply removal-bound objects have been dropped from
  `datarun_meta` without `CASCADE`;
- active supply work should not use archived JSON-backed facts, old assignment
  roster tables, old combined authority input, or retired downstream marts.

Current live `supply_work` candidate objects:

- `supply_hf_reporting_completeness_month_mvp`
- `supply_hf_reporting_observed_overlay`
- `supply_routine_authority_exception`
- `supply_routine_authority_exception_active`
- `supply_routine_ledger_join_trial_canonical`
- `supply_routine_stock_event_fact_canonical`

## Ledger Recommendation

Do not promote the current supply object as a final inventory ledger yet.

Cleaner durable path:

- keep `supply_routine_stock_event_fact_canonical` as the canonical observed
  source for routine stock events;
- keep planned scope and authority context in reference layers:
  `ref_core.target_list`, `ref_core.relationship`, and bridges;
- reframe `supply_routine_ledger_join_trial_canonical` as an
  authority-annotated routine stock movement projection if accepted;
- defer balance math, stock-position chronology, consumption reconciliation,
  and campaign custody logic to downstream/future work.

The word `ledger` currently overpromises if it implies inventory balance or
custody accounting.

## Boundary

Reference-layering work owns:

- source contracts;
- domain identity boundaries;
- source-authority declarations;
- identifier bridges;
- relationship rules;
- planned target-list membership;
- observed canonical overlays;
- quality/status states.

Downstream/future work owns:

- inventory balance calculations;
- consumption logic;
- reporting marts;
- dashboard datasets;
- campaign custody and temporary store policy;
- final business metrics.

Reference layers answer what an entity or relationship is and why it is trusted.
Downstream layers answer what business result is calculated from those trusted
inputs.

## Parking Assessment

This is a reasonable parking point for Git reconciliation and the supply
routine cleanup.

Reasons:

- repository state is pushed and clean;
- supply old-path tables were removed from the database;
- current supply candidate objects are narrow and inspectable;
- upstream contracts still define source and reference-layer boundaries;
- open assumptions are documented as MVP/worksheet decisions, not hidden in
  old scripts.

This is not a final parking point for the whole platform strategy.

Reasons:

- ICCM removal-bound objects still exist and need the same cleanup decision;
- `supply_routine_ledger_join_trial_canonical` still has trial/ledger naming;
- final inventory ledger semantics are intentionally not decided;
- campaign custody and temporary store mechanics are not modeled yet;
- generic `ref_core` promotion should wait until more slices survive review.

## Decisions To Pause

Pause these before implementation:

- final stock ledger/balance model;
- consumption calculation strategy;
- campaign custody and temporary-store authority model;
- health-facility dimension patching versus explicit bridge exceptions;
- generic `ref_core` promotion beyond proven slice patterns;
- any naming that implies a stronger contract than the MVP has proven.

## Next Viable Actionable Work

1. Decide whether `supply_routine_ledger_join_trial_canonical` should be
   accepted as an authority-annotated routine stock movement projection.
2. If yes, rename/reframe it away from `ledger` and `trial` before downstream
   work depends on it.
3. Run the same non-cascading disposition/drop decision for ICCM
   removal-bound objects.
4. Review whether the remaining supply candidates should collapse into
   accepted `ref_core`/observed-overlay surfaces or stay as MVP candidates.
5. Only after that, update `REFERENCE_LIST_LAYERING_CONTRACT.md` if the proven
   reusable pattern needs sharper contract language.
