# itn020: the baseline of the 2026 household lists (2026-11-26)

Roadmap A8, step L3. [list_baseline.py](../scripts/legacy/list_baseline.py) builds every household each targeted
locality of the route should list, on route edition 8 (operations' final route of 2026-11-21), with every exclusion kept as an attribute.

- **Inputs:** the route, the crosswalk ([itn019](itn019_route_and_locality_crosswalk_2026-11-26.md)), the documented
  decisions, the conformed histories, the planning copies and the as-built match
  ([itn017](itn017_household_lists_as_built_2026-11-26.md)).
- **Output:** `lists_2026/baseline_households.tsv` on the drive. It holds household names.
- **Loaded** into `itn_work.itn_list_household` by `itn.py load-baseline`. It was rebuilt on edition 8 on
  2026-11-26: 335,733 households, 324,872 of them in the default selection and 324,536 with a DataRun entry.
  - The first edition-8 load hit its 10-minute statement limit while the rows were still streaming in, and rolled
    back. The loader now allows 30 minutes.

## Rules

- **Base campaign:** for each route locality, the latest campaign that reaches it. No locality is reached by two.
- **Households:** all of the base campaign's reviewed-record rows that reach the locality.
- **A household's locality:**
  - its planning file's locality when that is a route locality (the planners' assignment; the codes are tried as
    `ppcupdated`, `ppcc`, `ucode`);
  - else a household-level decision;
  - else its history code through the crosswalk.
- **What stays in, flagged:** households the review removed, and the planners' marks (file and code: the Hajjah and the
  Amran and Hajjah files, Mar 2024 teamhouses, the 2026 target sheet).
- **Our own exclusions:** empty columns for now.
- **`default_selection`:** a kept household with no planner mark and no exclusion of ours. That is today's intended
  state, the selection the data-run-api agent loads.

## Results (edition 8)

335,733 households on 13,367 of the route's 13,862 localities. The other 495 have no past record.

| Phase | Base campaign | Households | Default selection |
| --- | --- | --- | --- |
| 1 | Jan 2022 | 49,572 | 49,339 |
| 1 | Mar 2024 | 87,087 | 86,772 |
| 2 | Oct 2022 | 54,508 | 50,827 |
| 2 | Dec 2023 | 33,355 | 32,787 |
| 2 | Mar 2024 | 25,845 | 25,790 |
| 3 | Oct 2022 | 5,342 | 4,232 |
| 3 | Dec 2023 | 80,024 | 75,125 |

- **Flags:** 2,943 removed by the review, and 9,571 with a planner mark.
- **Planner moves:** 491 households take a planning file's locality.
- **Against DataRun.** All 324,536 DataRun entries that trace to a reviewed household are in the baseline, on the same
  locality.

## Differences for L4

[list_review.py](../scripts/legacy/list_review.py) writes them, with names, to `lists_2026/l4_review.xlsx` on the
drive. Its sheets are a summary per phase and district, the households to add, the entries to review and the places
awaiting GIS staff. L4 closes when the owner has decided each item.

| Difference | Entries or households |
| --- | --- |
| Default-selection households DataRun does not list | 342. They include 109 from the three exact name matches |
| DataRun entries on households the 2026 target sheet marks excluded (loaded from teamhouses) | 6 |
| DataRun entries with no reviewed record: Hajjah planning rows only | 5 |
| A route locality DataRun has not assigned (18152210905, held by operations), with baseline households | 45 |
| Places awaiting GIS staff ([itn019](itn019_route_and_locality_crosswalk_2026-11-26.md)), off the lists until answered | 954 |
| Route localities with no past record, where teams add every household as new | 495 |

## Decisions

- **The 8 DataRun localities outside route edition 7 stay assigned.** The owner briefly decided to delete them, then
  withdrew it the same day (2026-11-26).
  - All 8 are in operations' final route of 2026-11-21 (`itns_target.xlsx`), which came after edition 7.
  - DataRun production was set from that final route on the owner's go (data-run-api `.review/itn-2026/README.md`,
    "Final route from operations").
  - So the baseline is to follow the final route, not edition 7 ([itn019](itn019_route_and_locality_crosswalk_2026-11-26.md)).
- **The 342 households missing from DataRun are to be added (owner, 2026-12-14).**
  - [list_additions.py](../scripts/legacy/list_additions.py) writes 297 of them on 41 localities to
    `lists_2026/additions_2026-12-14.csv` on the drive, in the reference loader's format, with uids no DataRun entry
    holds.
  - The other 45 are on 18152210905, which DataRun does not assign. The work follows the assignments, and route
    differences are for operations (owner, 2026-12-14).
  - Each addition is recorded, without names, in [`inputs/itn_list_additions.csv`](../inputs/itn_list_additions.csv), with whether the planners worked its
    district and its locality:

    | Planners worked | Households |
    | --- | --- |
    | Neither the district nor the locality (Jan 2022, Hudaydah) | 126 |
    | The district, not the locality (Dec 2023) | 26 |
    | Both (Oct 2022: 9; Dec 2023: 86; Mar 2024: 50) | 145 |
- **The other L4 items (owner, 2026-12-14).** 235 users are now linked to ITNS2026 teams, so phones may hold the lists
  and entries can no longer be removed safely.
  - The 6 entries the 2026 target sheet excludes stay on DataRun, flagged in the baseline.
  - The 5 entries with no reviewed record stay.
  - The additions are loaded later by the data-run-api agent, with the parked L5 item. L4 is closed except the 12 GIS
    places.
