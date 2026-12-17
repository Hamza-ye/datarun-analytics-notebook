# itn016: locality lineage, from past campaigns to the 2026 lists (2026-11-26)

Roadmap D3, and the input to the historical insights pass (D4). There is one chain per campaign: its plan, the
households its teams recorded, and those its review kept. Each 2026 list is then traced to the campaign and review
level it was built from, through the exclusions on it, to DataRun's list and the 2026 execution.

- **Built by** [locality_lineage.py](../scripts/legacy/locality_lineage.py), whose header gives how each step links.
- **Outputs:** two tracked inputs, read by the view `itn_locality_lineage`
  ([46](../scripts/46_build_itn_locality_lineage.sql); checks in [47](../scripts/47_check_itn_locality_lineage.sql)).
- **Rules:** the input rules are in the [contract](../ITN_OPERATIONAL_ANALYTICS_CONTRACT.md) (Inputs).
- **Measured** on the live surface on 2026-11-26.

**Rerunning it** takes about four minutes from the drive:

```bash
uv run --with openpyxl python scripts/legacy/locality_lineage.py <drive>/itns-campaign-legacy-dbs <route codes> inputs
```

`<route codes>` is the read-only export named in the header.

## Past campaigns: plan, execution, review

The execution and review are the conformed histories ([itn004](itn004_household_history_plan_and_dec2024_lineage_2026-11-21.md)
to [itn008](itn008_dec2021_validation_2026-11-21.md)). The plans are the ones the validations used. "On a 2026 list" counts the kept households that reached the
DataRun list of a 2026 route locality.

| Campaign | Phase | Planned localities | Planned nets | Localities with kept households | Recorded | Kept | Kept nets | On a 2026 list | Excluded by the 2026 planners |
| --- | --- | --- | --- | --- | --- | --- | --- | --- | --- |
| 2021-12 | 1 | 4,275 | 420,709 | 4,101 | 119,277 | 119,277 | 438,709 | 0 | 0 |
| 2021-12 | 2 | 3,848 | 586,424 | 3,621 | 151,129 | 148,655 | 606,600 | 49,044 | 0 |
| 2023-12 | – | 6,609 | 512,516 | 6,398 | 120,348 | 119,185 | 512,874 | 107,801 | 4,769 |
| 2024-03 | 2 | 3,505 | 560,450 | 3,408 | 139,230 | 138,174 | 542,729 | 65,772 | 13 |
| 2024-03 | 3 | 2,033 | 406,500 | 1,990 | 91,058 | 90,612 | 376,288 | 46,285 | 8 |
| 2024-12 | 1–3 | 20,104 | 1,618,500 | 19,473 | 410,572 | 402,191 | 1,601,772 | none on the 2026 route | – |

## The 2026 list sources, matched by counts

Superseded for the lineage by roadmap A8: its 2026 side now reads the baseline
([itn020](itn020_household_list_baseline_2026-11-26.md)), traced row by row
([itn017](itn017_household_lists_as_built_2026-11-26.md)). This section stays as the count-based evidence of 2026-11-26.

This section matches DataRun's lists to candidate files by locality counts.

- **The 2026-11-18 load:** it is the two planning files (`plan_hajjah_2023`, `plan_amran_hajjah`), and the extractor
  rule below reproduces it.
- **The 2026-11-23 load:** built by the data-run-api agent from teamhouses (`ppcupdated` codes) and the reviewed Jan 2022
  and Dec 2023 histories (`data-run-api/.review/itn-2026/`, 2026-11-23). So the `plan_mar2024` and `cand_` rows describe
  candidate files, not what DataRun holds, and their review counts say nothing about the lists.
- **Row-level attribution** is roadmap A8, step L1.

| Source | Built from | Localities | Households | Excluded | Repeated | Rest: kept / removed / not found in the base | DataRun list | Localities differing |
| --- | --- | --- | --- | --- | --- | --- | --- | --- |
| `plan_hajjah_2023` | Dec 2023 | 6,398 | 119,160 | 4,771 | 0 | 114,383 / 1 / 5 | 107,777 | 0 |
| `plan_amran_hajjah` | not found | 3,469 | 63,522 | 5,239 | 3 | – / – / 58,280 | 55,050 | 2 |
| `plan_mar2024` | Mar 2024 | 2,918 | 107,002 | 21 | 0 | 106,953 / 2 / 26 | 106,687 | 7 |
| `cand_mar2024_teamhouses` | Mar 2024 | 236 | 5,398 | 0 | 0 | 5,398 / 0 / 0 | 5,398 | 0 |
| `cand_hodeidah_2022` | Jan 2022 | 904 | 50,437 | 0 | 729 | 48,797 / 231 / 680 | 49,062 | 64 |
| `cand_hajjah_2023_raw` | Dec 2023 | 44 | 71 | 42 | 0 | 29 / 0 / 0 | 3 | 2 |

The DataRun list column covers route localities only. For example, the Hajjah file's other 6,612 households sit on 411
localities that are off the route.

- **The exclusion DataRun applied** is the rule of the extractor that loaded the lists: a mark in any column whose
  header contains "exclu". It reproduces DataRun's lists on all 5,987 Hajjah route localities, 3,308 of 3,310 Amran and
  Hajjah localities, and 2,906 of 2,913 Mar 2024 localities.
  - The Amran and Hajjah file has three such columns (`exclude`, `excluded = 1`, `excludefinal`), so 5,239 households
    are excluded, not the 3,542 that `exclude` alone marks.
  - That earlier reading left 1,691 households as "removals outside the codes".
- **The base level is the reviewed record.** The Hajjah file holds 114,383 kept Dec 2023 households and one removed;
  the Mar 2024 target sheet holds 106,953 kept and two removed.
- **The planners' exclusions are a layer of their own.** None of the 4,771 Hajjah exclusions repeats a review removal.
- **The Jan 2022 candidate file holds 231 review-removed households** (`houses_new_hamza`, where the review's `exclude`
  was reset to 0). That file was not loaded: the data-run-api agent loaded the reviewed history, without the 233
  households the review removed in scope.
- **The Dec 2023 raw candidates' exclusion column is that review's flag.** All 42 of their excluded rows are review
  removals.
- **Codes.**
  - 217 Hajjah rows carried the cut code `1710000000000` with their full code in `ucode`; they now join their
    localities, 1706210010101 to 105.
  - 194 rows of `1720000000000` carry `ucode` codes (1722270010101 to 104) that are not on the route.
  - 42 Amran rows had cut 8-digit codes.
- **Not traced.**
  - The Amran and Hajjah file matches no extracted campaign ([itn003](itn003_legacy_sources_2026-11-20.md)).
  - 680 Jan 2022 candidates have no history row.
  - 26 Mar 2024 rows repeat a coupon on a locality with equal people and nets.

## Against the 2026 route

- **List sources off the route:** 575 list-source localities, holding 10,127 households after exclusions, are not
  ITNS2026 localities.
- **Lists differing from their count-matched source:** 75 of 13,394 localities differ, with 956 fewer and 275 more
  households in DataRun. 64 of them are Jan 2022 localities, loaded from the reviewed history rather than the candidate
  file.
- **Lists missing or untraced:**
  - 328 route localities plan 25,402 nets with no list.
  - 13 route localities hold a list of 564 households that no count-matched file explains (A8 L1).
- **Past localities the route left out, within its districts:** 460 localities hold 50,624 kept households, and none of
  those households reached a 2026 list under another code.

  | Route status | Localities | Kept households |
  | --- | --- | --- |
  | Off the route, in a subdistrict the route covers | 336 | 32,324 |
  | Off the route, in a subdistrict it does not cover | 87 | 12,217 |
  | Code not a DataRun locality | 37 | 6,083 |

  Most sit in districts whose 2026 lists hold far fewer households than the plan implies, at about 4 nets per
  household in every past campaign:

  | District | Last campaign | Past localities on / off the route | Kept households on / off | 2026: localities, planned nets, listed households |
  | --- | --- | --- | --- | --- |
  | Bayt Al Faqiah | 2021-12 | 236 / 329 | 12,567 / 30,692 | 242, 76,960, 12,588 |
  | Al Garrahi | 2021-12 | 264 / 9 | 12,287 / 5,054 | 296, 66,726, 12,282 |
  | Maqbanah | 2024-03 | 930 / 68 | 28,320 / 4,407 | 945, 105,513, 28,306 |
  | Al Mansuriyah | 2021-12 | 141 / 3 | 8,208 / 3,126 | 146, 37,631, 8,208 |
  | Ad Dahi | 2024-03 | 261 / 7 | 7,835 / 2,347 | 262, 33,177, 7,835 |

## Open items

They move into roadmap A8 and are settled there:

- the past localities off the route (L2, crosswalk);
- the localities with no list (L2 and L3);
- the Ku'aydinah rows of `1720000000000`, a town missing from the route according to the data-run-api agent's 2026-11-24
  scan (L2);
- where the Amran and Hajjah file's households come from (L3; owner).
