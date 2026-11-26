# ITN household history: method and Dec 2024 lineage (2026-11-21)

The goal is one household-level history per campaign. It will feed analytics,
and later a migration into DataRun. This checkpoint records:

- the working method;
- the Dec 2024 lineage, measured;
- the activity owner's decisions so far;
- the proposed system of record for Dec 2024.

Source inventory and extraction are in
[itn003](itn003_legacy_sources_2026-11-20.md).

## Method

**Rules.**

- **One system of record per campaign or phase.** Every other copy is evidence only, never merged in.
- **Row links, no overwriting.** Raw and reviewed rows are linked row to row; neither overwrites the other.
- **Keys, not names.** Copies are identified by key overlaps, not by file or table names.
- **The owner decides meanings.** Statuses, review flags and exclusions are decided by the owner and recorded below.

**Stages.** A campaign moves to the next stage only after the current one is closed for it.

| # | Stage | Output |
| --- | --- | --- |
| 1 | Freeze and inventory | Originals unchanged; cleaned extracts with row lineage |
| 2 | Lineage per campaign | Which tables are the same data at which point (raw, copy, subset, reviewed, snapshot) |
| 3 | System of record | One chosen dataset per campaign or phase, with the reason and owner sign-off |
| 4 | Reconcile raw against reviewed | A row link table: unchanged, edited, added in review, removed in review, moved locality |
| 5 | Conform | One household schema, a column mapping per campaign and the owner's status mapping; raw values kept alongside |
| 6 | Validate | Counts, codes, duplicates and rules, with an issues list for owner decisions |
| 7 | Publish | Analytics history (repository SQL into a work schema) and a DataRun migration package (staging dry run first) |
| 8 | Close out | Superseded copies marked in the manifest |

- **Order:** Dec 2024, Mar 2024, Dec 2023, then 2021–22.
- **Context only:** the campaigns from 2018 to Aug 2021, which hold village reports only.
- **Out of scope:** IRS, malaria and CHV data, the DataRun development databases, pivots, and the monitoring summaries. The summaries serve only to cross-check totals.

## Parked notes

These are owner notes kept for the stage they belong to. They don't change the work in progress.

- **Stage 7 and the 2026 references:**
  - The planners' exclusion strategy feeds the migration into the reference lists DataRun will use. It is in tension with the upstream design, which has few controls for flagging, detecting and excluding households.
  - Planning exclusions are a grey area until confirmed; a wrong exclusion makes teams add the household as new.
- **Stage 7:** households the review re-coded to a subdistrict attach to the assignment's locality, with a flag (default in [itn005](itn005_dec2024_validation_2026-11-21.md)).
- **2026 operation-room metrics:** the reviewers' duplicate tiers, recorded in [ITN_OPERATIONAL_CONTEXT](../ITN_OPERATIONAL_CONTEXT.md), apply to the 2026 duplicate checks too.
- **Stages 1 and 8 (source preservation):** the Excel extracts' lineage points to workbooks under the repository's `.review/legacy/`, not beside the extracts on the drive. The owner will raise whether copies should be kept there.

## Dec 2024 sources

| Source | What it holds |
| --- | --- |
| `/home/hamza/datarun/datarun-v1-data-exports/exports-after-itns-campaign/` | MongoDB exports from DataRun v1, written 2025-02-17 to 2025-02-19. The folder README warns that the data may have been changed manually, and no other Mongo source exists. `data_form_submission_full` holds 36,622 documents across all forms, as stored, with entries 2024-11-19 to 2025-02-11. The three per-phase files are reshaped copies of it (see below). The folder also holds the v1 pre-loaded household lists and template versions. Extracted to `extracted/datarun_v1_mongo/` from the full export only. |
| Review files `datarun_v1_review_data_phase{1,2,3}_final.xlsx` | Post-review data, expanded from the Mongo JSON: 103,221 / 128,493 / 179,348 rows. Never imported anywhere. |
| `ITNSDEC2024.accdb` | An earlier snapshot of phases 1–2, with entries up to 2024-12-13 and 2024-12-17 |
| `datarun_config_dec2024/` (extracts) | The DataRun assignments and org units of the Dec 2024 activities |

## Dec 2024 lineage

**The full export and the phase files.**

- The phase files contain the same documents, with the same versions and modification times, as the full export.
- Phases 1 and 2 have their household arrays renamed to the newer template paths (`distributionData.householdDataOld` → `households_information.householdnames`). Phase 1's fields are renamed too (`totalPopulation` → `population`, `mosquitoNetsReceived` → `itns`), with `inputmethod` added.
- Values of the fields both copies share are identical. Phase 3 is identical in both.
- The full export has 535 more distribution-form documents (22,735) and 2,959 more household items (407,285) than the phase files.

**Review rows against the raw data.** The link table is `extracted/relations/dec2024_review_to_raw_links.tsv`, built by [link_dec2024_households.py](../scripts/legacy/link_dec2024_households.py). It applies four rules in order:

1. The household item id matches.
2. Same submission and same card number, among items not already linked, when exactly one item matches.
3. Same submission, household name, population and nets, when exactly one item matches each way.
4. The id matches only the Access snapshot.

| | Phase 1 | Phase 2 | Phase 3 |
| --- | --- | --- | --- |
| Review rows | 103,221 | 128,493 | 179,348 |
| Linked by item id | 88,621 | 126,871 | 176,305 |
| Linked by submission and card number (ids regenerated) | 12,618 | 0 | 0 |
| Linked by submission, name and counts | 229 | 0 | 0 |
| Linked to Access only | 95 | 0 | 0 |
| Rows without a household | 253 | 237 | 0 |
| Unlinked | 1,405 | 1,385 | 3,043 |
| Unlinked, submission not in the export | 1,262 | 675 | 3,043 |
| Mongo items not in the review file (`dec2024_mongo_items_not_in_review.tsv`) | 2,784 | 301 | 395 |

What the unlinked rows are:

- **Phase 1.** 181 are `Lost_and_found` rows. 143 sit in exported submissions where the name or counts are ambiguous or differ.
- **Phase 2.** 921 are `new_sent_to_server` rows, 721 of them removed by the review. The 1,715 rows without an assignment all link by id.
- **Phase 3.** All 3,043 are the late batches (`source` 3 and 4).

**Column drift.** In phase 1, the review file's `householdHeadSerialNumber` is Mongo's `householdNumber`, which is Access's `HouseholdNumber`.

- **Statuses.**
  - The Mongo top-level `status` is not the visit status.
  - The visit status sits in the form, and its vocabulary changed between phases:

    | Phase | Form status values |
    | --- | --- |
    | 1 | DONE, IN_PROGRESS, `notargeting` |
    | 2 | `full`, `inprogress`, `notargeting` |
    | 3 | Progress values |

  - The review files map `notargeting` to CANCELLED, REASSIGNED or MERGED.
- **Value differences on id-matched rows (review against Mongo).**

  | Phase | Population | Nets | Card number |
  | --- | --- | --- | --- |
  | 1 | 57 | 131 | — |
  | 2 | 303 | 731 | 8,501 |
  | 3 | 335 | 1,138 | 245 |

- **The full export.** Its phase 1–2 documents carry no household items under the paths the phase files use.

## Owner decisions (2026-11-21)

- **`deleted` = 1:** removed by the review. These rows are evidence only.
- **Other removal marks remove too:** phase 2's per-reviewer delete column and `suggested_removal`, and phase 3's reviewer-named delete flag.
- **Duplicate flags (`duplicate`, `DupFlag`, `Count`, the `dup` criteria columns):** the output of a Power BI matching algorithm. They never removed rows. The algorithm misses cases and can be improved.
- **`Lost_and_found` (phase 1):** rows recovered later from the server.
- **Phase 2 re-sent rows:** the 1,715 rows without an assignment and the 929 `new_sent_to_server` rows are real households, to be included.
- **Phase 3 `source` 3–4:** late uploads, to be included. Sources 0, 1 and 2 are the Al Jawf, Al Hudaydah and Taizz batches.
- **No other Mongo source exists.** The exports are the raw baseline, despite the README caveat.
- **Linking needs care:** the review files were expanded from Mongo JSON. Assignment uids are sometimes missing, and repeat ids and statuses may have drifted from Mongo. The review concentrated on quantities, duplicates and unsent reports.

## Dec 2024 system of record (stage 3, agreed 2026-11-21)

**Where Dec 2024 stands.**

- Stages 1–3 are closed.
- Stage 4 has its link table.
- Stage 4 leaves 143 phase 1 rows in exported submissions unlinked; they stay as evidence.
- Stage 5 is done; see the section below.
- Stage 6 is done: [itn005](itn005_dec2024_validation_2026-11-21.md).

| Phase | System of record | Household rows kept | Rows without a household (locality-level status only) | Evidence |
| --- | --- | --- | --- | --- |
| 1 | `data_phase1` | 101,768 (1,251 removed) | 202 | Mongo phase 1 export; Access later and earlier exports |
| 2 | `data_phase2` | 124,295 (3,969 removed) | 229 | Mongo phase 2 export; Access (998 village submissions) |
| 3 | `phase3_data` | 176,128 (3,220 removed) | 0 | Mongo phase 3 export |

Superseded copies, for evidence only: the hidden `data_phase1 (2)` and phase 2's two per-reviewer subset sheets.

## Dec 2024 conformed (stage 5)

The conformed history follows the draft [household history schema](../HOUSEHOLD_HISTORY_SCHEMA.md). It is built by [conform_dec2024.py](../scripts/legacy/conform_dec2024.py) into `<drive>/itns-campaign-legacy-dbs/history/dec2024/` (`households.tsv` and `visits.tsv`).

| | Phase 1 | Phase 2 | Phase 3 |
| --- | --- | --- | --- |
| Household rows | 102,968 | 128,256 | 179,348 |
| Kept (not removed by the review) | 101,768 | 124,295 | 176,128 |
| Nets on kept rows | 399,530 | 480,995 | 721,247 |
| People on kept rows | 772,483 | 921,693 | 1,387,154 |
| Visits | 7,927 | 7,823 | 5,947 |
| Visits DONE / IN_PROGRESS | 7,454 / 289 | 7,489 / 123 | 5,082 / 843 |
| Visits CANCELLED / REASSIGNED / MERGED / RESCHEDULED | 148 / 25 / 11 / 0 | 123 / 63 / 25 / 0 | 0 / 7 / 1 / 13 |

**What the data settled.**

- **Raw status values.** The full export holds `full`, `inprogress` and `notargeting` for phases 1–2; the phase files had renamed them. The review's statuses map onto these one-to-one, except for 3 visits (DONE where the raw value is `inprogress` or `notargeting`).
- **Status is consistent within each visit:** no visit has two statuses.
- **Every household row has a locality code and a workday.** The 1,715 re-sent phase 2 rows take their workday from the raw submission.
- **Submission ids.** 8,973 phase 2 review rows carry no submission id.
  - 8,509 of them take it from their linked raw Mongo item, which gives 363 submissions.
  - The other 464 share one visit row that has no key.
  - `visit_key_source` records where each row's id came from.

**Recorded as is:**

- 3 visits whose households carry two localities.
- Phase 1's completion percentage, which is 100 on every PARTIAL visit.
- One phase 3 visit with no status (50 households).
- IN_PROGRESS visits that hold households: 3,467, 5,628 and 38,988 by phase.

## Mar 2024 lineage and system of record (stages 2–3, 2026-11-21)

**Sources.**

| Source | What it holds |
| --- | --- |
| System database, 2024-07-30 (`nmcpsysdb_2024-07-30/`) | Kobo API import. 230,288 households (`c_itns_kobo_houses_team_staging`) and 6,948 village reports (`c_itns_kobo_main_team_staging`, campaign `202403`). |
| Access `ITNSMarch2024` | Kobo export layout. 230,271 households (`teamhouses`) and 6,943 village reports (`teammain`). |
| System database review tables | `_r_itns_kobo_main_team_staging_review_all` links 6,920 reports to plan targets. The household review tables are copies of staging. |
| System database processed tables | Staging minus import errors (187 households), with names re-spaced and re-lettered |
| Monitoring workbook, Mar 2024 | A day-1 snapshot; its rows are all in Access |
| 2026 planning workbook built from Mar 2024 (`teamhouses`) | Planning copy for 2026, evidence only. Access layout, plus planning columns (`exclude`, `exclude2`, `reviewed`). |

**Measured links.**

- **Access and the system database are the same raw data.** Every one of the 230,271 shared households has identical name, population, nets, card number and locality. The system database has 17 more households, none of them deleted.
- **The review removed rows by flag, not in a separate copy.** The same 1,502 households carry `exclude` = 1 in Access and `deleted` = t in the system database. 399 village reports carry `deleted` = t.
- **Every household attaches to a Mar 2024 village report** (`parent_report_uid` = `report_uid`).
- **The processed tables** differ from staging only by spacing and Arabic letter variants in 36,142 names.
- **The 2026 planning copy** holds 228,683 of the Access households plus the 17 system-database-only ones. It differs in 8 names, 2 population counts and 66 net counts.

**System of record (by the agreed rule: reviewed data where it exists).** The Mar 2024 review is a set of flags on the raw records, so the record is:

- **Households:** the system database's 230,288 households, with its `deleted` flag (= Access `exclude`) as `removed_by_review`.
- **Visits:** the 6,948 village reports, with their `deleted` flag and the review's target links.
- **Evidence only:** Access, the processed and review copies, the monitoring snapshot and the 2026 planning copy.

## Mar 2024 linked and conformed (stages 4–5)

The links and the conformed history are built by [conform_mar2024.py](../scripts/legacy/conform_mar2024.py) into `<drive>/itns-campaign-legacy-dbs/history/mar2024/` (`households.tsv`, `visits.tsv`). The Kobo status mapping is in the [schema](../HOUSEHOLD_HISTORY_SCHEMA.md).

| | Phase 2 | Phase 3 |
| --- | --- | --- |
| Households / kept (not removed by the review) | 139,230 / 138,174 | 91,058 / 90,612 |
| Nets on kept rows | 542,729 | 376,288 |
| People on kept rows | 1,115,336 | 769,656 |
| Households also in Access | 139,215 | 91,056 |
| In the 2026 planning copy | 138,097 | 90,603 |
| In the 2026 target list | 60,886 | 46,116 |
| Village reports, actual (not removed) | 4,109 | 2,440 |
| Visits DONE / IN_PROGRESS (not removed) | 3,521 / 463 | 2,058 / 313 |
| Visits CANCELLED / MERGED / REASSIGNED (not removed) | 97 / 22 / 6 | 53 / 8 / 8 |

What the links show:

- **Review removals cascade from reports to households.** Of the 1,502 households the review removed, 1,397 sit under the 399 removed village reports (369 of those reports are test reports). The other 105 were removed one by one.
- **The 2026 target list traces back to Mar 2024.** Its 107,002 households all match a Mar 2024 household, through the planning copy (`house_uuid`) and locality code plus card number.
- **Other links.** 6,920 visits carry the review's plan-target link, 6,942 are in Access, and 683 are in the day-1 monitoring snapshot.
- **Gaps.** No visit lacks a status, and no household lacks a locality, workday or visit. 6 visits hold households from two localities.

**Stage 6 is done:** [itn006](itn006_mar2024_validation_2026-11-21.md).

## Dec 2023 lineage and system of record (stages 2–3, 2026-11-21)

Measured by [lineage_dec2023.py](../scripts/legacy/lineage_dec2023.py). Each report and household is counted once; a report counts as excluded only when every copy of it is.

**Sources.**

| Source | What it holds |
| --- | --- |
| Access `ITNSHajjaDec2023` | Kobo export layout: 7,240 village-report rows (`mainhouse`, 7,222 reports) and 120,781 household rows (`houses`, 120,348 households), submitted 2023-12-03 to 2023-12-25. Both tables carry `excluded`. It is the only household source. |
| System database, 2024-07-30 | 6,375 village reports (`c_itns_kobo_main_team_staging`, campaign `202312`), submitted 2023-12-05 to 2023-12-10, with no households and no review fields. Its campaign days 1–11 run from 2023-12-05 to 2023-12-16. |
| Monitoring workbook, Dec 2023 | Campaign-time raw sheets: 6,863 village reports and 1,270 household rows |
| 2026 Hajjah planning workbook built from Dec 2023 (`على مستوى المنزل`) | Planning copy for 2026, evidence only: 119,160 household rows with planning columns (`exclude` codes, `TARGETED`, resident and displaced counts) |

**Measured links.**

- **Double imports.** 18 reports appear twice in Access, together with their 433 households; the copies' values are identical. In 17 of these reports (431 households) the review excluded one copy. In the other report (2 households) it excluded both.
- **The review removed rows by flag.** 355 of the 7,222 reports and 1,163 of the 120,348 households are excluded.
  - All 289 reports submitted before campaign day 1 (2023-12-05) are excluded. Of the 6,933 later reports, 66 are.
  - 1,046 of the 1,047 household rows under excluded reports are excluded.
  - Under kept reports, 119 households were excluded one by one, besides the 431 second copies.
- **Every household attaches to an Access report.** A report's house count equals its number of households on 6,974 of the 7,026 reports that have households.
- **The system database holds a subset.** All 6,375 of its reports are in Access. They are the reports submitted 2023-12-05 to 2023-12-10, except 17 that it lacks (14 of them excluded). On shared reports, the locality code differs on 13, houses on 50, nets on 53 and status on 14.
- **The monitoring sheets are subsets of Access.** 6,862 of the 6,863 reports are in Access; the other was submitted on 2024-01-02. The 1,270 household rows match Access in name, population, nets, card number and locality.
- **The 2026 planning copy** holds 119,152 of the 119,185 kept households, 1 excluded household, and 7 households that are not in Access.
  - It differs from Access in 56 names, 195 net counts, 50 card numbers and 241 locality codes.
  - Its population differs on 4,164 households. On each of them, it equals the sheet's resident plus displaced columns.
- **Vocabulary.** Reports have a type (`targeting` or `not_targeting`) and a status:

  | Status | Reports |
  | --- | --- |
  | `full` | 6,798 |
  | `untargeted` | 208 |
  | `partial` | 183 |
  | `deserted` | 13 |
  | `stockout` | 7 |
  | `otherteam` | 7 |
  | `nosuchname` | 3 |
  | `merged` | 1 |
  | none | 2 |

  There is no in-progress status. The mapping to DataRun statuses is set at stage 5.

**System of record (by the agreed rule: reviewed data where it exists).** As in Mar 2024, the review is a set of flags on the raw records, here `excluded` on the Access copies. The record is:

- **Households:** Access `houses`, one row per household (120,348), with `excluded` as `removed_by_review`.
- **Visits:** Access `mainhouse`, one row per report (7,222), removed when every copy is excluded.
- **Evidence only:** the system database's reports, the monitoring sheets and the 2026 planning copy.

**Defaults carried until the owner says otherwise:**

- `excluded` means removed by the review, as `exclude` does in the Mar 2024 Access file.
- `sent` = 0 marks 19 reports, all with Kobo ids and 1 of them excluded. Its meaning is unknown, so it is carried as recorded.
- The one kept household under an excluded report keeps its own flag.

## Dec 2023 linked and conformed (stages 4–5)

The links and the conformed history are built by [conform_dec2023.py](../scripts/legacy/conform_dec2023.py) into `<drive>/itns-campaign-legacy-dbs/history/dec2023/` (`households.tsv`, `visits.tsv`). The status mapping is in the [schema](../HOUSEHOLD_HISTORY_SCHEMA.md).

| | Dec 2023 |
| --- | --- |
| Households / kept (not removed by the review) | 120,348 / 119,185 |
| Nets on kept rows | 512,874 |
| People on kept rows | 1,026,624 |
| Households imported twice (kept once) | 433 |
| In the 2026 planning copy (kept / removed) | 119,152 / 1 |
| Village reports / kept | 7,222 / 6,867 |
| Visits DONE / IN_PROGRESS (kept) | 6,474 / 175 |
| Visits CANCELLED / REASSIGNED / MERGED (kept) | 210 / 7 / 1 |
| Visits in the system database / in the monitoring snapshot | 6,375 / 6,862 |

What the data settled:

- **`partial` maps to IN_PROGRESS.** The form had no in-progress option. 150 of the 175 kept `partial` reports are followed by a later report from the same team for the same locality, 148 of them by a `full` report. 165 record houses remaining. The reasons given include nets running out, a village too large for one day, and nightfall.
- **The non-covering statuses have no kept households.** These are `untargeted`, `deserted`, `stockout`, `nosuchname`, `otherteam` and `merged`.
  - 6 of the 7 `stockout` reports are followed by the same team reporting the locality `untargeted`, with nets running out as the reason. So `stockout` maps to CANCELLED, with reason OTHER.
- **A household's locality is `ucode`.** It equals the report's code on 120,669 of 120,781 household rows.
  - On the other 112 rows (6 reports), the households' two codes agree with each other. For 101 of them (5 reports), they equal the report's code in the system database, so the Access report code was changed after that import.
  - `ppcc` differs from the report on 962 rows, 354 of which carry a district code on excluded rows. It is kept as `ppcc_raw`.

Recorded as is:

- 6 visits whose households carry another code than the report (the 112 rows above).
- 1 kept household under a removed report.
- 196 visits without a workday.
- Free-text reasons under OTHER. Several of them say that nets ran out, or that another team covered the locality.

**Stage 6 is done:** [itn007](itn007_dec2023_validation_2026-11-21.md).

## 2021–22 lineage and system of record (stages 2–3, 2026-11-21)

Measured by [lineage_2021_22.py](../scripts/legacy/lineage_2021_22.py). The campaign ran in two phases:

- **Phase 1:** Hudaydah and Mahwit. System-database campaign `202103`; village reports submitted 2021-12-28 to 2022-01-06.
- **Phase 2:** Hudaydah and Taizz. Campaign `202201`; village reports submitted 2022-01-11 to 2022-01-28.

**Sources.**

| Source | What it holds |
| --- | --- |
| Access `ITNSDEC2024`, `houses_2021_reviewed` | Phase 1 households with review columns: reviewer, `coverage_status`, `targeted` and a code-problem flag. 119,277 rows. It has no `house_uuid`; rows are keyed by parent submission and repeat position. |
| Phase 2 monitoring workbook, household sheet | Phase 2 households with review columns: the review team and `exclude`. 151,129 rows (149,560 households), entered in Jan 2022. |
| Access `ITNSDEC2024`, `houses_new_hamza` | Both phases (268,323 rows), with 2024 planning columns (`ppc2024`, `ppc2024target`). `exclude` is 0 on every row. |
| The two 2021 monitoring workbooks, village report sheets | Raw Kobo village reports: 4,690 for phase 1 and 4,472 for phase 2 |
| System database `c_itns_data_old` | Village-level reports: 4,462 for phase 1 and 4,244 for phase 2 |

**Measured links.**

- **The system database's reports are aggregates of the household copies.**
  - Phase 1: their nets (438,709) equal the reviewed households' nets. Per locality, they match the reviewed households grouped by `ppcc` in all 4,106 localities.
  - Phase 2: their nets (615,989) equal the phase 2 sheet's nets over all its rows, including the 2,474 rows the sheet marks `exclude` = 1. Per locality, they match in 3,610 of 3,621 localities.
- **`houses_new_hamza` is a later working copy of both phases.**
  - Its phase 1 part has 117,117 rows, with no `house_uuid` and no entry times. It holds 116,265 of the reviewed rows. On shared rows, the card number differs on 15,267, the locality codes on about 2,400 and the nets on 476.
  - Its phase 2 part has 151,206 rows. It holds 148,593 of the sheet's kept rows and 1,472 of its excluded rows, with `exclude` reset to 0. On shared households, the nets differ on 601, the population on 243 and the name on 187.
- **Households link to village reports by parent submission.** Kobo's `_submission__uuid` equals the report's `_uuid` on 111,134 of the 119,277 phase 1 rows and 148,852 of the 151,129 phase 2 rows.
  - The phase 1 village sheet is a snapshot that ends at 2022-01-06 23:31.
  - 6,036 reviewed households belong to submissions missing from it (household submissions 2022-01-06 to 2022-02-22). Another 2,107 have no parent submission id.
- **The workbooks' locality summaries are derived.** Phase 1's Facts sheet equals the raw village reports' totals: 113,191 houses and 415,685 nets.
- **Review columns.**
  - The reviewed phase 1 table has no removal flag: `exclude` is 0 on every row. `coverage_status`, `targeted` and the code-problem flag annotate rows.
  - The phase 2 sheet marks 2,474 rows `exclude` = 1.
- **Other campaigns in the new files.** The two 2020 workbooks hold village-level data only (campaigns `202001` and `202101`). They belong with the 2018–2022 village reports, which are context only.

**System of record (by the agreed rule: reviewed data where it exists).**

- **Phase 1 households:** `houses_2021_reviewed`, with every row kept.
- **Phase 2 households:** the monitoring workbook's household sheet, with `exclude` as `removed_by_review`.
- **Visits:** the monitoring workbooks' village reports. Submissions that households reference but the phase 1 snapshot lacks become visits without a report, carrying household totals only.
- **Evidence only:** `houses_new_hamza`, the system database's village reports, and the Facts and other monitoring summaries.

**Defaults carried until the owner says otherwise:**

- `exclude` = 1 in the phase 2 sheet means removed by the review, as in Dec 2023 and Mar 2024.
- Phase 1 has no removal flag, so every reviewed row is kept. `targeted` and the code-problem flag are carried as recorded.
- The value differences in `houses_new_hamza` are not applied, including its other card numbers for phase 1.

## 2021–22 linked and conformed (stages 4–5)

The links and the conformed history are built by [conform_dec2021.py](../scripts/legacy/conform_dec2021.py) into `<drive>/itns-campaign-legacy-dbs/history/dec2021/` (`households.tsv`, `visits.tsv`). The campaign code is `2021-12`. The status mapping is in the [schema](../HOUSEHOLD_HISTORY_SCHEMA.md).

| | Phase 1 | Phase 2 |
| --- | --- | --- |
| Households / kept | 119,277 / 119,277 | 151,129 / 148,655 |
| Nets on kept rows | 438,709 | 606,600 |
| People on kept rows | 863,624 | 1,233,604 |
| Village reports | 4,690 | 4,445 (the sheet repeats 24 of them) |
| Visits DONE / IN_PROGRESS | 4,267 / 345 | 3,873 / 416 |
| Visits CANCELLED / REASSIGNED | 57 / 20 | 115 / 41 |
| Visits without a village report | 139, with 8,143 households | 223, with 1,678 kept households |
| Households linked to the 2024 working copy | 116,262 | 149,491 |

What the data settled:

- **`partial` maps to IN_PROGRESS.** The form offered only `full` and `partial`.
  - Phase 1: 311 of 345 `partial` reports are followed by a later report from the same team for the same locality, 281 of them by a `full` report; 273 record houses remaining.
  - Phase 2: 378 of 416 are followed by such a report, 355 of them by a `full` report; 334 record houses remaining.
- **Not-targeting reasons.** Displaced maps to CANCELLED with DISPLACED, and war zone to CANCELLED with OTHER. Covered by another team maps to REASSIGNED.
- **A household's locality is `ucode`.**
  - Among households with a village report, it equals the report's code on 110,985 of 111,134 in phase 1 and 148,660 of 148,852 in phase 2. `ppcc` equals it on 110,949 and 145,455.
  - The 2,288 phase 1 households with no `ucode` take `ppcc`.
- **Repeated phase 2 household ids.** 2,759 rows share a `house_uuid`. In 1,136 households the review excluded the identical extra copies. The other repeats differ in their values and are kept as recorded.
- **Visits without a village report.**
  - 138 phase 1 and 222 phase 2 submissions are referenced by households but missing from the village sheets.
  - The 2,107 phase 1 and 72 phase 2 households with no parent submission share one key-less visit per phase.

Recorded as is:

- The village sheets carry no review flag, so `visit_removed_by_review` is blank.
- 11 phase 2 households have no locality code.
- 10 visits whose households carry several codes, and 12 reports whose households carry a code other than the report's.
- 1 phase 1 report with no type or status.

**Stage 6 is done:** [itn008](itn008_dec2021_validation_2026-11-21.md).

**Where the household histories stand.** Stages 1–6 are done for Dec 2024, Mar 2024, Dec 2023 and 2021–22. A fifth campaign with household data, Oct 2022 Hajjah and Amran, was found on 2026-11-26 ([itn003](itn003_legacy_sources_2026-11-20.md)); stages 1–3 are done ([itn018](itn018_oct2022_hajjah_amran_lineage_2026-11-26.md)) and 4–6 are next; roadmap A8 needs it before L3. The earlier campaigns hold village reports only. **Next:** stage 7 (publish), whose decisions include the parked notes above.
