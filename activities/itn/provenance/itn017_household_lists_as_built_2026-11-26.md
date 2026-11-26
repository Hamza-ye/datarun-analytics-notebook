# itn017: the 2026 household lists as built in DataRun (2026-11-26)

Roadmap A8, step L1: match every DataRun list entry to the load-file row it came from, and that row to its reviewed past
household. The A8 steps and where each lands are in the [roadmap](../ITN_ANALYTICS_ROADMAP.md) (A8 steps).

## What DataRun holds (synced copy, 2026-11-26)

- **Entries:** 324,537 pre-campaign entries on 13,356 ITNS2026 localities, from three loads:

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

## Results

- **Test:** the first 14,488 entries of the 2026-11-18 load all match. The export was cut short by a network drop.
  - 14,485 match Amran and Hajjah workbook rows, 182 of them on a `house_uuid` the workbook repeats.
  - 3 match Hajjah workbook rows.
  - Every entry sits on the locality code its row gives.
- **Full match:** pending. It needs the full export, once the lab is reachable again.

## Leads for the full match

- **The Amran and Hajjah workbook.** It is a copy of the Oct 2022 campaign's reviewed household sheet (itn003), but its
  exclusion columns differ from that review's flag. The comparison is row by row on `house_uuid`:

  | Oct 2022 review | Planning copy | Rows |
  | --- | --- | --- |
  | Removed | No exclusion column marked, so the 2026-11-18 load took them | 561 |
  | Removed | Excluded by a planner code anyway | 39 |
  | Removed | `excluded = 1` | 1,555 |
  | Kept | `excluded = 1`, though the review kept them | 161 |

  The full match tells how many of the 561 are on route localities, and so on the phones.
