# itn017: the 2026 household lists as built in DataRun (2026-11-26)

Roadmap A8, step L1: match every DataRun list entry to the load-file row it came from, and that row to its reviewed past
household. The A8 steps and where each lands are in the [roadmap](../ITN_ANALYTICS_ROADMAP.md) (A8 steps).

## What DataRun holds (synced copy, 2026-11-26)

- **Entries:** 324,541 pre-campaign entries on ITNS2026 localities in the synced copy (synced 2026-11-24 05:48 UTC),
  from three loads.
  - The data-run-api agent counted 324,537 in production after its 2026-11-24 load.
  - The 4 entries it had removed from the first load are still in the synced copy.

  | Load | Entries | Localities | What it loaded |
  | --- | --- | --- | --- |
  | 2026-11-18 | 162,610 | 9,287 | The Hajjah and the Amran and Hajjah planning workbooks |
  | 2026-11-23 | 161,907 | 4,069 | Four files the data-run-api agent built (Mar 2024 teamhouses with its `ppcupdated` codes, the reviewed Jan 2022 and Dec 2023 histories, and the owner's two re-codes), plus the recovered rounded codes of four Mustaba localities |
  | 2026-11-24 | 24 | 1 | Recovered rounded-code households on 1706210010105 |

- **How each load was built:** the data-run-api agent's notes in `data-run-api/.review/itn-2026/`, dated 2026-11-23
  (load files: build, review) and 2026-11-24 (rounded-codes scan).
- **Users:** no user was linked to an ITNS2026 team in the synced copy, so entries can still be removed.
- **The owner marked no exclusions** in the localities he completed; he chose to load the reviewed households.

## The loaded files are gone; their uids are not

- **What was lost:** `data-run-api/target/` was rebuilt on 2026-11-25 at 03:08. That removed `target/reference/`, with
  the load files and the kept copy of the 2026-11-24 file. The loader also deletes its upload from the server after
  each run.
- **Why it can be recovered:** the loader derives each entry's uid from its row's source key (`stable_uid`), so the uids
  can be rebuilt from the sources. A regenerated file differs only in its `id` column, and the undo matches on uid.

## Method

[list_as_built.py](../scripts/legacy/list_as_built.py) computes, with the loader's own `stable_uid`, the uid of every row
of every source the loads used:

- for the three planning workbooks, from `house_uuid`;
- for the four conformed histories, from `_src_file|_src_object|_src_row`.

It then matches DataRun's entries to those rows. It writes one row per entry, with keys and no names, to the drive under
`itns-campaign-legacy-dbs/lists_2026/`.

## Results (L1 closed 2026-11-26)

The match covers all 324,541 entries. The row table, with keys and no names, is
`itns-campaign-legacy-dbs/lists_2026/as_built_entries.tsv` on the drive.

| Load | Source row | Entries |
| --- | --- | --- |
| 2026-11-18 | Amran and Hajjah workbook | 55,050 |
| 2026-11-18 | Hajjah workbook | 107,560 |
| 2026-11-23 | Reviewed Jan 2022 history | 49,213 |
| 2026-11-23 | Mar 2024 teamhouses | 112,473 |
| 2026-11-23 | Reviewed Dec 2023 history | 196 |
| 2026-11-23 | Hajjah workbook, the owner's re-codes | 25 |
| 2026-11-24 | Hajjah workbook, recovered rounded codes | 24 |

- **Every entry matches a known source row.** No entry is unexplained.
- **No entry traces to a household its campaign's review removed.**
  - 5 come from Hajjah planning rows with no past household: households the Dec 2023 record lacks ([itn004](itn004_household_history_plan_and_dec2024_lineage_2026-11-21.md)).
  - 659 Amran and Hajjah entries are households recorded twice in the source. DataRun holds each once, and the Oct 2022
    review kept one copy.
- **49 entries sit on a locality other than their source row's,** each a documented re-code:
  - 24 Jan 2022 rows moved from 18172421200 to 18172410500, the data-run-api agent's name match;
  - 25 Hajjah rows under the owner's two re-codes.

## Leads, resolved

- **The 561 rows.** The Oct 2022 review removed them and the planning copy left them unmarked. They are the removed
  second copies of households recorded twice, so DataRun holds each household once, through its kept copy.
- **The 161 rows.** The review kept them, but the planning copy marks them `excluded = 1`, so they are not on the lists.
  That mark is not the reviewer's (owner); the baseline carries it as a planner mark for L3 and L4.
