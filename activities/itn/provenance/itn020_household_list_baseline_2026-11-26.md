# itn020: the baseline of the 2026 household lists (2026-11-26)

Roadmap A8, step L3. [list_baseline.py](../scripts/legacy/list_baseline.py) builds every household each targeted
locality of route edition 7 should list, with every exclusion kept as an attribute.

- **Inputs:** the route, the crosswalk ([itn019](itn019_route_and_locality_crosswalk_2026-11-26.md)), the documented
  decisions, the conformed histories, the planning copies and the as-built match
  ([itn017](itn017_household_lists_as_built_2026-11-26.md)).
- **Output:** `lists_2026/baseline_households.tsv` on the drive. It holds household names.
- **Loaded** into `itn_work.itn_list_household` by `itn.py load-baseline` on 2026-11-26, with the same counts:
  335,432 households, 324,597 of them in the default selection and 324,261 with a DataRun entry.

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

## Results

335,432 households on 13,359 of the 13,854 route localities. The other 495 have no past record.

| Phase | Base campaign | Households | Default selection |
| --- | --- | --- | --- |
| 1 | Jan 2022 | 49,472 | 49,239 |
| 1 | Mar 2024 | 87,037 | 86,722 |
| 2 | Oct 2022 | 54,508 | 50,490 |
| 2 | Dec 2023 | 33,355 | 32,787 |
| 2 | Mar 2024 | 25,845 | 25,790 |
| 3 | Oct 2022 | 5,342 | 4,221 |
| 3 | Dec 2023 | 79,873 | 75,000 |

- **Flags:** 2,943 removed by the review, and 9,545 with a planner mark.
- **Planner moves:** 491 households take a planning file's locality that differs from their history code.
- **Against DataRun.** L3's closing condition holds: all 324,261 DataRun entries on route localities that trace to a
  reviewed household are in the baseline, on the same locality.

## Differences for L4

[list_review.py](../scripts/legacy/list_review.py) writes them, with names, to `lists_2026/l4_review.xlsx` on the
drive. Its sheets are a summary per phase and district, the households to add, the entries to review and the places
awaiting GIS staff. L4 closes when the owner has decided each item.

| Difference | Entries or households |
| --- | --- |
| Default-selection households DataRun does not list | 342. They include 109 from the three exact name matches; the rest are Dec 2023 112, Mar 2024 95, Jan 2022 17, Oct 2022 9 |
| DataRun entries on households the 2026 target sheet marks excluded (loaded from teamhouses) | 6 |
| DataRun entries on 8 DataRun localities that route 7 does not target | 275 |
| DataRun entries with no reviewed record: Hajjah planning rows only | 5 |
| Places awaiting GIS staff (itn019), off the lists until answered | 954 |
| Route localities with no past record, where teams add every household as new | 495 |

## Decisions

- **The 8 DataRun localities outside route edition 7 stay assigned.** The owner briefly decided to delete them, then
  withdrew it the same day (2026-11-26).
  - All 8 are in operations' final route of 2026-11-21 (`itns_target.xlsx`), which came after edition 7.
  - DataRun production was set from that final route on the owner's go (data-run-api `.review/itn-2026/README.md`,
    "Final route from operations").
  - So the baseline is to follow the final route, not edition 7 ([itn019](itn019_route_and_locality_crosswalk_2026-11-26.md)).
