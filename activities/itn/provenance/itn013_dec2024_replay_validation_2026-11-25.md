# itn013: Dec 2024 replayed on its own configuration, against the operation room's outcomes (2026-11-25)

This checks the analytics against a finished campaign whose operation room recorded its own outcomes. Dec 2024 was
replayed on its own DataRun configuration, the same build SQL as live ran on it, and the result was set against the
operation room's summary, village by village. Run by `itn.py validate-dec2024`
([itn_validation.py](../scripts/itn_validation.py),
[54_build_itn_dec2024_source.sql](../scripts/54_build_itn_dec2024_source.sql)); schemas `itn_dec2024_src` and
`itn_dec2024`.

## Inputs (owner, 2026-11-25)

- **Configuration:** DataRun's synced Dec 2024 teams and assignments. The three team distribution activities
  (`lNfYSY0wNFA`, `RHl5bdmYXVr`, `fKKNnWExj5l`, one per phase) were merged into one replay activity: 745 teams and
  20,780 assignments. DataRun holds no Dec 2024 submissions or plan values.
- **Plan and outcomes:** `extracted/ITNSDEC2024/target_ppd_level.tsv`. It has one row per village and phase, keyed
  by the DataRun org unit uid (19,992 of 20,144 match): targets beside the operation room's recorded reports,
  households, people, nets, last status and completed flag.
  - The outcomes are complete for phase 1 only: 402,387 nets recorded against 409,850 planned.
  - The file was saved early in phase 2, with 14,171 nets recorded, and holds nothing for phase 3.
- **List:** the DataRun v1 pre-loaded household lists, 147,740 households on 5,410 villages. Phase 1 had none: every
  phase-1 household was added new, the first time those villages were recorded house by house (owner). In phases 2
  and 3, the history's list references match neither the pre-loaded uids nor their internal ids, so households
  there are matched by name.
- **Uploads:** the conformed Dec 2024 history, 21,622 visits and 408,859 households, each visit on its own
  assignment, team and workday. Review removals are included. 75 phase-2 visits without an assignment were left out.
- **Overlap with 2026:** no Dec 2024 village of any phase is a 2026 locality, and no list entries sit on Dec 2024's
  phase-1 villages today.

## Phase 1 result

| | Operation room | Analytics | Agreement |
| --- | --- | --- | --- |
| Villages completed / finished | 7,301 | 7,267 | 7,217 both; 84 the room's only, 50 ours only |
| Nets given | 402,387 | 403,219 | +0.2%; 398,607 (−0.9%) without the rows the later review removed |
| Households | 102,516 | 102,702 | +0.2% |
| People | 778,105 | 779,496 | +0.2% |
| Villages with nets within one of the room's | | | 6,815 of 7,301 (93%) |

**Last status against our current state** (phase 1):

| Room | Ours | Villages |
| --- | --- | --- |
| full | done | 7,054 |
| full | in progress | 50 |
| full | no report | 11 |
| notargeting | not targeted | 133 |
| notargeting | closed elsewhere | 26 |
| notargeting | done | 14 |
| (none) | done | 50 |
| (none) | no report | 20 |
| inprogress | in progress | 8 |
| inprogress | done | 5 |

- **The 50 "full" villages that stay "in progress"** have no DONE visit anywhere in the reviewed history. The room's
  "full" came from a report the history does not hold, so the gap is in the sources, not the rules.
- **"notargeting" covers our REASSIGNED and MERGED** ("closed elsewhere"), as the history's status mapping does
  ([schema](../HOUSEHOLD_HISTORY_SCHEMA.md)).
- **The 50 "done" villages without a room status** fit reports that arrived after the room's summary was saved.

Phases 2 and 3 replay in full (7,254 of 7,345 and 4,414 of 5,413 villages finished), but the room's outcomes for them
are partial or missing, so there is nothing to compare.

**Conclusion:** the contract's status and finished rules, its quantities and the build reproduce the operation room's
own phase-1 summary within about 1%. The remaining differences trace to the sources.

**Run time:** the full run takes about 20 minutes, mostly the upload. `--from-build` rebuilds the analytics alone in 4.
