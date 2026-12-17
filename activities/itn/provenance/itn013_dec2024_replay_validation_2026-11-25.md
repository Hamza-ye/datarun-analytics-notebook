# itn013: Dec 2024 replayed on its own configuration, against the operation room's outcomes (2026-11-25)

This checks the analytics against a finished campaign. Dec 2024 was replayed on its own DataRun configuration, the
same build SQL as live ran on it, and the result was set against the operation room's numbers, village by village.
Run by `itn.py validate-dec2024` ([itn_validation.py](../scripts/itn_validation.py),
[54_build_itn_dec2024_source.sql](../scripts/54_build_itn_dec2024_source.sql)); schemas `itn_dec2024_src` and
`itn_dec2024`.

## What is compared with what

The Dec 2024 lineage is in [itn004](itn004_household_history_plan_and_dec2024_lineage_2026-11-21.md) and
[itn005](itn005_dec2024_validation_2026-11-21.md). Two different moments are compared:

- **The reviewed record (replayed).** The conformed history is Dec 2024's system of record: the review files,
  reviewed and approved after the campaign, linked row by row to the raw Mongo export. Review removals are marked, not
  deleted, and the replay keeps them, so it can show the figures both with and without them.
- **The operation room's numbers (compared against).** `extracted/ITNSDEC2024/target_ppd_level.tsv` is the Access
  snapshot's per-village table: targets beside the reports, households, people, nets, last status and completed flag
  recorded at campaign time from the raw data. Its entries run to 2024-12-13 for phase 1 and 2024-12-17 for phase 2.
  - Phase 1 is complete in it: 402,387 nets on phase-1 rows, plus 922 on 15 rows without a phase. That makes the
    403,309 itn005 read from the snapshot.
  - Phase 2 had just started (14,171 nets), and phase 3 is absent.

So the comparison is the campaign-time raw view against the reviewed record. It is meaningful for phase 1 only.

## Inputs and how they were joined

- **Configuration:** DataRun's synced Dec 2024 teams and assignments. The three team distribution activities
  (`lNfYSY0wNFA`, `RHl5bdmYXVr`, `fKKNnWExj5l`) were merged into one replay activity: 745 teams and 20,780
  assignments. DataRun holds no Dec 2024 submissions or plan values (owner, and checked).
- **Targets:** `target_ppd_level` rows join DataRun org units by uid (19,992 of 20,144). Each village's first
  assignment in its phase carries the target nets and people.
- **Lists:** the DataRun v1 pre-loaded household lists, 147,740 households on 5,410 villages.
  - Phase 1 had none: every phase-1 household was added new, the first time those villages were recorded house by
    house (owner).
  - In phases 2 and 3, a household picked from the list carries the picked name in `household_reference`; an empty
    reference means it was registered new (owner). 108,206 of the 108,270 references equal a pre-loaded name, while
    the row's own `household_name` (the submission's spelling) rarely does (7,332).
  - The replay links on the picked name within the village: 105,684 households took a list entry and 304,888 are new.
- **Uploads:** every visit of the record on its own assignment, team and workday, review removals included: 21,697
  visits and 410,572 households. The 75 phase-2 visits that lost their assignment, the re-sent households the owner
  ruled real, attach to their village's first assignment in the phase.
- **Overlap with 2026:** no Dec 2024 village of any phase is a 2026 locality, and no list entries sit on Dec 2024's
  phase-1 villages today.

## The replay carries the record exactly

| Phase | Households | Kept | Kept nets | Kept people |
| --- | --- | --- | --- | --- |
| 1 | 102,968 | 101,768 | 399,530 | 772,483 |
| 2 | 128,256 | 124,295 | 480,995 | 921,693 |
| 3 | 179,348 | 176,128 | 721,247 | 1,387,154 |

Every figure equals [itn004](itn004_household_history_plan_and_dec2024_lineage_2026-11-21.md)'s conformed totals.

## Phase 1 against the operation room

| | Operation room (raw, campaign time) | Analytics (reviewed record) |
| --- | --- | --- |
| Villages completed / finished | 7,301 | 7,267; 7,217 both, 84 the room's only, 50 ours only |
| Nets on target villages | 402,387 | 403,219 with removed rows (+0.2%); 398,607 kept (−0.9%) |
| Households | 102,516 | 102,702 (+0.2%) |
| People | 778,105 | 779,496 (+0.2%) |
| Villages with nets within one of the room's | | 6,815 of 7,301 (93%) |

The kept nets on target villages (398,607) plus the 923 kept nets on household localities that are not targets (42
of them, [itn005](itn005_dec2024_validation_2026-11-21.md)) give the record's 399,530.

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

- **The 50 "full" villages that stay "in progress"** have no DONE visit anywhere in the reviewed record. The
  snapshot's "full" came from a report the record does not hold. The review concentrated on quantities, duplicates and
  unsent reports, not statuses ([itn004](itn004_household_history_plan_and_dec2024_lineage_2026-11-21.md)).
- **"notargeting" covers our REASSIGNED and MERGED** ("closed elsewhere"), as the record's status mapping does.
- **The 50 "done" villages without a room status** fit reports that arrived after the snapshot.

**Conclusion:** the contract's status and finished rules and its quantities reproduce the operation room's
campaign-time phase-1 view within about 1%. The differences trace to the review (removed and recovered rows) and to
the snapshot's timing, not to the rules.

## Household flags against the Dec 2024 review

Measured with the family rule then in force (the son's household new beside a father on the list):

| Phase | Households | Removed by the review | Removed rows flagged | Kept rows flagged |
| --- | --- | --- | --- | --- |
| 1 | 102,968 | 1,200 | 452 (38%) | 2,302 (2.3%) |
| 2 | 128,256 | 3,961 | 2,904 (73%) | 8,333 (6.7%) |
| 3 | 179,348 | 3,220 | 2,783 (86%) | 12,773 (7.3%) |

Candidate flags only, without the plausibility flags. The card and name checks carry the catch, as the Dec 2024
review's own flags followed card numbers ([itn005](itn005_dec2024_validation_2026-11-21.md)).

- **Family split, tightened.** On the first run, "the son's household new" flagged 15,019 phase-1 households (15%),
  because every phase-1 household was new. "The son's household new beside a father on the list" names the split the
  check is for:

  | Phase | Rows before | Rows after | Removed rows caught before | After |
  | --- | --- | --- | --- | --- |
  | 1 | 15,019 | 0 | 170 | 0 |
  | 2 | 12,439 | 2,870 | 209 | 48 |
  | 3 | 11,935 | 1,668 | 176 | 20 |

  The removals it no longer catches are duplicates the card and name checks catch.

  The owner then decided the flag fires on the pattern in both cases, new or listed, with a son registered new
  shown apart (`flag_family_split_son_new`). Not every pre-loaded list had the planners' exclusion pass, and the
  split rule is new in 2026, so the count is a metric in any campaign (contract, Household candidate flags). The
  counts above remain as evidence of how many rows each reading flags.
- **Nets rule:** Dec 2024 mostly rounded odd sizes up ([itn005](itn005_dec2024_validation_2026-11-21.md)). The 2026 rule follows the 2026 target list ([itn002](itn002_planning_documents_vs_datarun_2026-11-19.md)).

**Run time:** about 18 minutes, mostly the upload. `--from-build` rebuilds the analytics alone in about 4.
