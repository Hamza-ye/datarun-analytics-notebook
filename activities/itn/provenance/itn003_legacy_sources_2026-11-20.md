# Legacy ITN sources: what they hold and how they relate (2026-11-20)

This inventory covers the legacy ITN campaign sources (2018 to Dec 2024) and the
2026 planning workbooks. Each source has been extracted once into cleaned TSVs
so it does not need to be inspected or reread. The document records only what
each source contains and how the sources relate. Whether a source is a valid or
useful analytics input, whether its coverage was full or partial, and how it
maps to 2026 statuses are deferred to a later step with its own plan.

All counts below were measured on the extracts. Nothing here names a person.

## Where things are

- **Originals (unchanged).**
  - The external drive: `/media/hamza/69BF-4A2F/windows-d-files/recovered/nmcp-files-snt-and-db/` (here `<drive>`).
  - The workbooks in `.review/legacy/` in this repository (git-ignored).
- **Extracts.** `<drive>/itns-campaign-legacy-dbs/extracted/` holds:
  - [`README.md`](../README.md) with the file conventions and lineage columns;
  - `manifest_db.tsv` and `manifest_xlsx.tsv`, with one row per extracted file;
  - `inventory_xlsx.tsv`, listing every workbook sheet with the decision to extract or skip it;
  - `relations/review_rows_links.tsv`.

  The extracts contain names and phone numbers, so they stay on the drive.
- **Scripts.**
  - [scripts/legacy/](../scripts/legacy/) holds [`extract_db_access.py`](../scripts/legacy/extract_db_access.py), [`relate_review_rows.py`](../scripts/legacy/relate_review_rows.py), the shared writer [`legacy_tsv.py`](../scripts/legacy/legacy_tsv.py) and [`Dockerfile.legacy-tools`](../scripts/legacy/Dockerfile.legacy-tools) (mdbtools and unar). Postgres dumps are read with the `postgres:16-alpine` image.
  - The workbook extraction scripts are in `extracted/xlsx/_scripts/` on the drive, with a README giving the run order. They stay with the data because they refer to source sheets whose names include people's names.

## Sources

Paths are relative to `<drive>`.

| Source | What it is | Snapshot | ITN content | Extracted |
| --- | --- | --- | --- | --- |
| `backup-latest/nmcpsysdb.sql` | Legacy NMCP system database, binary pg_dump | 2024-07-30 | 2018–2022 village reports with campaign ids; Dec 2023 and Mar 2024 Kobo imports; supervisor and warehouse data; targets; review tables | 35 tables → `nmcpsysdb_2024-07-30/` |
| `itns-campaign-legacy-dbs/nmcp-db-backup/nmcpsysdb_bu00.rar` | Same database, binary pg_dump inside rar | 2024-05-02 | Same tables, fewer rows. The archive is about 4 KB short at the end; all 75 tables' data read | No (older snapshot) |
| `itns-campaign-legacy-dbs/nmcp-db-backup/pg_all_databases.sql.gz` | pg_dumpall | 2026-01-11 | `nmcpdb_staging` (2018–2022 village reports); `nmcpdb_staging2` (a copy matching the May 2024 counts, with the household review table empty); DataRun development databases (non-ITN) | `nmcpdb_staging`: 2 tables → `nmcpdb_staging/` |
| `itns-campaign-legacy-dbs/nmcp-db-backup/postgres_dump.sql` | pg_dumpall | 2025-12-07 | DataRun development databases only | No |
| `nmcp-postgis-db/nmcpdb_staging.zip` | pg_dump of `nmcpdb_staging` | 2023-07-19 | Same row counts as the 2026 copy | No |
| `backup-latest/nmcpdb_backup.sql`, `backup-latest/dataRunApi.sql` | Early DataRun-shaped databases | 2024-07-30 | A copy of Mar 2024: `itns_village` 6,781 and `itns_village_houses_detail` 229,295 | No (copies) |
| `nmcpsysdb_backup.dump` | pg_dump | 2024-12-05 | Two non-ITN tables only | No |
| `itns-campaign-legacy-dbs/ITNSHajjaDec2023.accdb` | Access, operation-room database | file date 2024-02-18 | Dec 2023 Hajjah (Kobo) | 13 tables |
| `itns-campaign-legacy-dbs/ITNSMarch2024.accdb` | Access, operation-room database | file date 2024-09-05 | Mar 2024 phases 2–3 (Kobo) | 29 tables |
| `itns-campaign-legacy-dbs/ITNSDEC2024.accdb` | Access, operation-room database | file date 2024-12-17 | Dec 2024 phases 1–2 DataRun v1 exports; plans and household lists; 2021–22 Kobo households | 35 tables |
| `ITNSDEC2024.accdb` (parent folder) | Access | file date 2024-12-21 | Same tables and row counts as the 2024-12-17 copy | No |
| `itns-reviwe-data-base.accdb` | Access | 2024-09-05 | No tables | No |
| Analytics database `datarun_meta` | DataRun configuration of the Dec 2024 activities | fetched 2026-11-19/20 | 33,541 assignments and the 20,432 org units they use | → `datarun_config_dec2024/` |

`ITNSDEC2024.rar` (parent folder) was not inspected.

The DataRun v1 MongoDB exports in `/home/hamza/datarun/datarun-v1-data-exports/` are the raw base of the Dec 2024 review files. The full export is extracted to `extracted/datarun_v1_mongo/` by [extract_mongo_exports.py](../scripts/legacy/extract_mongo_exports.py): per form, a submissions table and a repeat-items table, plus the v1 pre-loaded household lists and template fields. See [itn004](itn004_household_history_plan_and_dec2024_lineage_2026-11-21.md).

| Workbook (`.review/legacy/`) | Role | Extracted sheets |
| --- | --- | --- |
| `datarun_v1_review_data_phase1_final.xlsx` | Post-review Dec 2024 phase 1 data | `data_phase1` (103,221 rows). The hidden `data_phase1 (2)` (100,981) is an earlier subset: 100,727 of its 100,728 row ids are in `data_phase1`. |
| `datarun_v1_review_data_phase2_final.xlsx` | Post-review Dec 2024 phase 2 data | `data_phase2` (128,493), `teams` (205), `wh` (44), and two per-reviewer sheets (8,533 and 8,973) whose row ids are all in `data_phase2` |
| `datarun_v1_review_data_phase3_final.xlsx` | Post-review Dec 2024 phase 3 data, the only available copy of phase 3 | `phase3_data` (179,348) |
| `legacy-manual-summarize-ملف متابعة الناموسيات حجة ديسمبر 2023.xlsx` | Operation-room monitoring workbook (used during the campaign) | 10 sheets: raw village reports (6,863), household raw details (1,270), warehouse raw (1,230), locality summary (7,024), targets, planned-locations summary, team–warehouse matching, balances, operation-room split |
| `legacy-manual-summarize-ملف متابعة الناموسيات مارس 2024.xlsx` | Operation-room monitoring workbook, saved at the end of day 1 | 14 sheets: team (683) and supervisor (488) village reports, warehouse reports (311), Facts and coverage summary (3,786 each), Target (6,032), team daily targets, matching, balances, operation-room split, not-reported localities, lookups |
| `2026/*الفنية وموازنة التوزيع*.xlsx` (3 files) | Approved technical plan, one per phase | 8 field-distribution and warehouse sheets. Each gives a `__grid.tsv` with every non-empty cell row and a `.tsv` holding only the per-warehouse table. |
| `2026/خط السير للثلاث المراحل 2026 اخير4.xlsx` | 2026 route, all three phases (edition 4) | `خط السير المعتمد` (13,876) and the Maqbanah exclusions (9) |
| `2026/خط السير للثلاث المراحل 2026 اخير 7.xlsx` | 2026 route, all three phases (edition 7, the latest; file date 2026-11-20) | `Sheet3` (13,870): phase, warehouse, supervisor (`super_number`, `super_code`), `team_number`, `work_day`, `PPC`, population, nets, `exclude`, `sort_order`. No names or phone numbers. |
| `2026/itns-2026-names/` planning file built from Mar 2024 | Household planning for Hajjah, Hudaydah and Taizz | 2026 target households (107,002), Mar 2024 households (228,700), supervisor villages (5,619), locality–warehouse map, annotated results, not reached |
| `2026/itns-2026-names/` Amran and Hajjah 2026 file | Household planning for Amran and Hajjah | Household rows (63,522), household list with coupon ids (58,400), locality planning table (17,236), locality outcome with statuses (3,831) |
| `2026/itns-2026-names/` Hajjah 2026 file from 2023 data | Household planning for Hajjah | Household rows (119,160), locality table (13,733), planned-locations sheet (6,613), team–village aggregate (1,880) |
| `new-pre-2022-campains-data/`, the two 2020 files | Post-review village-level data: Sep 2020 (campaign `202001`) and the 2020 campaign run in Feb 2021 (`202101`) | Village reports (2,461 and 6,742), team and district-supervisor stock reports, last-day returns, matching, warehouse balances, review split, route (6,419) |
| `new-pre-2022-campains-data/`, the two 2021 monitoring workbooks | Operation-room monitoring of the 2021–22 campaign: phase 1 (Hudaydah, Mahwit) and phase 2 (Hudaydah, Taizz) | Village reports (4,690 and 4,472); phase 2's household sheet (151,129, with review columns); coverage summaries; warehouse reports; matching; balances; locality facts (phase 2's sheet is named after a reviewer); operation-room split |
| `ملف متابعة حملة الناموسيات حجة، وعمران، اكتوبر 2022.xlsx` | Operation-room monitoring of the Oct 2022 Hajjah and Amran campaign, with review columns (found 2026-11-26; not extracted yet) | Household sheet `على مستوى المنزل` (63,522 rows; header on row 2), with the review's `excluded = 1`, `coverage_status`, a code-problem flag, and team and day fixed in review; village reports (3,744); locality coverage summary; warehouse reports, movements and balances; matching; operation-room split |

All 143 sheets are listed in `inventory_xlsx.tsv`. 87 were extracted into 95 files. The other 56 were skipped with a measured reason:

- pivot outputs and pasted pivot aggregates;
- budget and printing tables;
- template leftovers from 2021 campaigns;
- empty sheets and chart sheets;
- sheets identical to another sheet.

## Campaigns and where each is held

| Campaign | Dates in the data | Governorates | Records held |
| --- | --- | --- | --- |
| 11 ITN campaigns, 2018-03 to 2022-01 | Per `m_campaign` | Hudaydah, Taizz, Amran, Hajjah, Mahwit, Raymah, Jawf, Sanaa, Ibb, Dhamar | Village reports: `nmcpdb_staging.itns_data` (50,735) and `nmcpsysdb.c_itns_data_old` (50,639, with campaign ids). The 2020 post-review workbooks hold the same number of village reports as campaigns `202001` and `202101`. |
| 2021–22 campaign | Phase 1: 2021-12-28 to 2022-01-06 (campaign `202103`). Phase 2: 2022-01-11 to 2022-01-28 (`202201`). | Phase 1: Hudaydah, Mahwit. Phase 2: Hudaydah, Taizz | Households in `houses_2021_reviewed` (phase 1, 119,277 rows), the phase 2 monitoring household sheet (151,129) and `houses_new_hamza` (both phases, 268,323). Raw village reports are in the two monitoring workbooks. Lineage: [itn004](itn004_household_history_plan_and_dec2024_lineage_2026-11-21.md). |
| Oct 2022 Hajjah and Amran | Household entries dated 2022-10 (63,311 of 63,522; the rest are device-clock errors) | Hajjah, Amran | The monitoring workbook's household sheet with review columns, and its village reports. The base of the Amran and Hajjah 2026 planning file. |
| Dec 2023 Hajjah (Kobo) | Village reports dated up to 2023-12-26 | Hajjah | Access `mainhouse` (7,240 village reports) and `houses` (120,781 households). Also warehouse reports, inventory and targets. The system database holds 6,375 of the village reports and daily targets (campaign id 1). |
| Mar 2024 phases 2–3 (Kobo) | 2024-03-12 to 2024-04-03 | Phase 2: Hudaydah, Hajjah, Marib. Phase 3: Hudaydah, Taizz | Access `teammain` (6,943) and `teamhouses` (230,271). Also supervisor reports (1,544), supervisor village lines (5,693), team assignments, movements (2,789) and many target tables. The system database copies these and adds the review tables and daily targets (campaign id 16). |
| Dec 2024 phase 1 (DataRun v1) | Access entries 2024-11-19 to 2024-12-13 | Dhamar, Raymah, Sanaa | Access exports (7,980 village submissions), plus post-review file phase 1 |
| Dec 2024 phase 2 (DataRun v1) | Access entries 2024-12-11 to 2024-12-17 | Ibb, Mahwit | Access (998 village submissions), plus post-review file phase 2 |
| Dec 2024 phase 3 (DataRun v1) | DataRun activity starts 2025-01-08; entries 2025-01-06 to 2025-08-13 | Jawf, Hudaydah, Taizz | Post-review file phase 3 only. The raw submissions are in a MongoDB database that cannot be reached. |
| 2026 | Planning | Taizz, Hudaydah, Hajjah, Amran | Technical plans, route and household lists. See [itn002](itn002_planning_documents_vs_datarun_2026-11-19.md) for how these compare with DataRun. |

The Dec 2024 Access file holds every DataRun v1 form type:

| Form | Rows |
| --- | --- |
| Team village submissions | 8,978 |
| Household rows | 109,090 |
| Supervisor submissions | 199 |
| Supervisor team detail | 742 |
| Supervisor quantity review | 122 |
| Warehouse submissions | 473 |
| Warehouse ledger rows | 1,140 |
| Team warehouse receipts | 1,551 |
| Receipt barcode rows | 8,472 |

`phase_activities` maps each phase to its DataRun v1 activity uids. These are the activities in the analytics database: `ITNs_2024_PHASE_1` = `lNfYSY0wNFA`, `ITNs_2024_PHASE_2` = `RHl5bdmYXVr`, `ITNs_2024_PHASE_3` = `fKKNnWExj5l`. The supervisor and movement activities appear there too.

## How the sources relate

**Locality code.** The 11-digit locality code has the same form from 2018 to 2026. Matching it to the 13,860 ITNS2026 localities:

| 2026 governorate | Localities | In any legacy source | In a household-level source |
| --- | --- | --- | --- |
| Hajjah | 9,072 | 9,012 | 7,568 |
| Al Hudaydah | 1,859 | 1,846 | 1,756 |
| Taizz | 945 | 945 | 945 |
| Amran | 1,984 | 1,736 (Sep 2018 village reports) | 0, counted before the Oct 2022 workbook was found |

None of the Dec 2024 target localities are ITNS2026 localities.

**Snapshots of the legacy system database.** Row counts:

| Table | 2024-05-02 | 2024-07-30 (extracted) | 2026-01-11 copy |
| --- | --- | --- | --- |
| Village reports (Dec 2023 + Mar 2024), `c_itns_kobo_main_team_staging` | 13,295 | 13,323 | 13,295 |
| Households (Mar 2024), `c_itns_kobo_houses_team_staging` | 229,482 | 230,288 | 229,482 |
| Supervisor reports, `c_kobo_itns_region_main_staging` | 1,540 | 1,544 | 1,540 |
| Warehouse movements, `c_itns_kobo_region_wh_movement_staging` | 2,771 | 2,789 | 2,771 |
| Import errors | 139 | 144 | 139 |
| Household review table | 229,482 | 229,482 | 0 |

**Copies that were not extracted.**

- **Processed tables.** `c_kobo_itns_team_main` and `c_kobo_itns_team_houses` are the staging tables minus rows: 144 village reports (the import errors) and 187 households.
- **Region tables.** The processed and staging tables have identical key sets.
- **Per-reviewer copies.** The five per-reviewer review copies are identical to the review-all tables.
- **Union table.** `c_itns_kobo_main_team_staging_with_old_data` is `c_itns_data_old` plus the 6,375 Dec 2023 reports.
- **Early DataRun-shaped databases.** They repeat Mar 2024.

**Village history.** `nmcpdb_staging.itns_data` contains every `c_itns_data_old` id, plus 96 more rows.

**Access versus the system database.**

| Comparison | Key | Measured |
| --- | --- | --- |
| Mar 2024 team reports | `_uuid` | 6,942 of the 6,943 Access reports are in the system database |
| Mar 2024 households | `house_uuid` | All 230,271 Access households are in the system database, which has 17 more |
| Mar 2024 supervisor reports | report uuid | Identical key sets in both |
| Mar 2024 movements | `imovuid` | Identical key sets in both |
| Dec 2023 village reports | `_uuid` | 6,375 of the 7,222 distinct Access reports are in the system database |

Dec 2023 households exist only in Access.

**Monitoring workbooks versus Access.** The workbooks' raw sheets are subsets of the Access tables:

- **Dec 2023.** 6,862 of the 6,863 raw village reports and all 1,270 household rows are in Access.
- **Mar 2024.** The workbook was saved early in the campaign; its coverage sheet reaches only day 1. All 683 team reports, 488 supervisor lines and 311 warehouse reports are in Access.

**Dec 2024 in Access.**

- **Two exports of phase 1.** The later one (`SubmissionTeamVillage` and `SubmissionTeamHouseData`) and the earlier one (`SubmissionTeamVillage_0ld` and `SubmissionTeamHouseData2`, entries 2024-11-19 to 2024-12-07) have different generated ids. `FormId`, the MongoDB submission id, is shared: all 2,310 `FormId` of the earlier export are in the later one.
- **Village submissions.** `Village` holds the org unit uid and `Team` the team uid.
- **Household rows.** A household row points to its village submission through `ParentUniqueUid`.

**Post-review files versus DataRun and Access.** `relations/review_rows_links.tsv` gives one row per review row: its assignment, the assignment's org unit, the row's own org unit, and the Access household row with the same row id (review `_id` = Access `id`).

| | Phase 1 | Phase 2 | Phase 3 |
| --- | --- | --- | --- |
| Review rows | 103,221 | 128,493 | 179,348 |
| Rows whose assignment is found in DataRun | 103,221 | 126,778 (1,715 have no assignment) | 179,348 |
| Row org unit differs from the assignment's | 934 | 2,499 | 342 (compared by name; no code column) |
| Rows with an Access household counterpart | 88,716 | 4,749 | 0 |
| Differing rows with an Access counterpart | 514 | 251 | 0 |

In every differing row that has an Access counterpart, the Access village submission was against the assignment's own org unit.

Within each review file, every assignment carries a single org unit code, with one exception in phase 1. A differing row therefore shows up only against the DataRun assignment, not inside the file.

Submission-level keys also link to Access:

- Phase 1: `uid` matches `SubmissionTeamVillage.Uid2` for 7,751 of 7,928 submissions, and `orgUnit` matches `Village` for 7,306 of 7,355.
- Phase 2: `uid` matches `SubmissionTeamVillage.SubmissionUid` for 719 of 7,464.
- Phase 3: matches no Access key.

**Route edition 7 versus edition 4 and DataRun.** Edition 7 has 13,856 distinct localities; 11 codes appear on more than one row.

| Compared with | Localities in both | Measured |
| --- | --- | --- |
| Edition 4 | 13,854 (11 only in edition 4, 3 only in edition 7) | Same phase for every shared locality; a different planned day for 8. Only 797 localities keep their edition 4 team serial. |
| ITNS2026 assignments, 2026-11-19 snapshot | 13,854 (3 only in edition 7, 6 only in DataRun) | Same planned day for all 13,854. `team_number` equals the DataRun team code for 13,852. 601 of the 604 teams map one-to-one. |

Edition 7 also gives the supervisor structure:

- 148 supervisors (`super_code`), each over 1 to 6 teams (median 4).
- Every team has a single supervisor and a single warehouse.
- Warehouses per phase: 26 in phase 1, 53 in phase 2, 28 in phase 3.

**2026 household lists versus legacy households.**

| 2026 planning sheet | Measured link |
| --- | --- |
| File built from Mar 2024, households (228,700) | 228,683 `house_uuid` are in Access Mar 2024 `teamhouses` |
| Same file, 2026 target households (107,002) | All 106,874 distinct (locality code, coupon id) pairs are in its households sheet |
| Hajjah 2026 file from 2023 data, household rows (119,160) | 119,153 `house_uuid` are in Access Dec 2023 `houses` |
| Amran and Hajjah 2026 file, household rows (63,522; Amran 35,476, Hajjah 28,046) | A copy of the Oct 2022 workbook's household sheet: all 62,778 `house_uuid` are there, and the sheet holds no other key; the 9 rows without a key match. None is in the Dec 2023 or Mar 2024 households. Its coupon list (58,400 rows) is entirely within these household rows. |

## 2026 household names: coverage and candidates

Measured on 2026-11-20 against the analytics database.

- **Already in DataRun.** DataRun holds 162,610 imported names on 9,287 ITNS2026 localities. They come from two of the three planning workbooks: the Amran and Hajjah 2026 file, and the Hajjah file from 2023 data.
- **The third workbook.** This is the one built from Mar 2024.
  - Its 2026 target sheet has no `house_uuid` column, which the server's `extract-households.py` requires, alongside `ppcc`, `hname` and an `exclu…` column.
  - Its `teamhouses` sheet has `house_uuid`, `exclude`, `exclude2` and `reviewed`. Its household-level keys (locality code, coupon id) cover every row of the target sheet.
  - The target sheet leaves out 236 localities that are in `teamhouses`: Najrah, As Salif, and some Maqbanah and Ash Shaghadirah localities.
- **Not in any of the three workbooks.**
  - 904 localities in five Hudaydah districts (Ad Durayhimi, Al Garrahi, Al Mansuriyah, At Tuhayat, Bayt Al Faqiah). Their only household source is the Jan 2022 campaign (`houses_new_hamza`, with review columns): 50,437 rows, or 49,708 households once the server extractor drops repeated rows.
  - 44 Hajjah localities with Dec 2023 households, all planned with 0 houses in the route.
  - 470 localities with no household source, 460 of them planned with 0 houses.
- **Where the planning workbooks come from (owner).** Planning staff produced them, and their household sheets are probably drawn from the Access and database files.
  - Measured: the Mar 2024-based `teamhouses` sheet holds 228,683 of the Access households, plus exactly the 17 households only the system database has. Its values differ from Access in 8 names, 2 population counts and 66 net counts.
  - The staff excluded households in a small set of 2026 localities, where they doubted that teams had split families into separate households. They did not finish, and the owner completed the remaining localities the same way. This lowered the nets target, which was limited by the nets available.
  - The criteria are not fully known and remain a grey area until that work is confirmed. If an exclusion is wrong, field teams will add the household as new instead of picking it from the list.
- **Candidate lists.** These are in `<drive>/itns-campaign-legacy-dbs/candidates_2026_names/`, built by [build_name_candidates.py](../scripts/legacy/build_name_candidates.py). The workbook there can be read by the server's extractor.

## Data qualifications (from the activity owner)

These apply mainly to the post-review workbooks, not to all sources.

- **Raw versus reviewed.** The database and Access data are mostly raw. The phase 1–3 workbooks are post-review data, not original submissions. Review happened after each campaign.
- **Status meanings changed between campaigns.**
  - In one campaign the statuses include all outcomes, full and partial among them.
  - In another, "done" means the team will not return, and the locality may have been covered fully or partially.
  - The phase 1–2 review files' status labels may be inconsistent, and schema changes left several status columns. Raw statuses, where a raw source exists, are more consistent than the reviewed ones.
- **Earlier reviews focused on quantities.** Merges, removals and transformations may have left non-quantity columns defective or meaningless.
- **Org unit code links the review files.** In the review files, the org unit code is the most reliable link.
  - Newly entered households recorded against the wrong org unit were moved during review by changing their code, while the assignment uid stayed the same.
  - Where possible, these rows are matched to their Access or database counterparts (see the table above). Otherwise they remain evidence of the original data, with repeated entries kept as separate rows.
- **Dec 2024 phase 3.** The submissions remain in an inaccessible MongoDB database. The phase 3 review file is the closest copy of the raw data.
- **Monitoring workbooks.** They were used during the campaign and refreshed from the Access and database files. They were mostly not updated from the review files.
- **Location lists.** The legacy system database's location tables (`nmaster.m_villages_locations`, `public.villages_locations`) were never updated; the schema name does not make them a master. The maintained location master is DataRun's org units, extracted to `extracted/datarun_org_unit_2026-11-21/` by [fetch_datarun_org_units.py](../scripts/legacy/fetch_datarun_org_units.py).

## Measured quirks to know

- **One Access table exported short.** mdbtools counts 20,151 rows in `ITNSDEC2024.target_ppd_level` but exports 20,144. The other 113 database and Access extracts match their source counts.
- **Device clocks.** Device-recorded dates include clock errors, such as 1970 and 2008 dates in Kobo data.
- **Unconverted Excel dates.** Some review date columns are still Excel serial numbers: phase 2's created, modified and entry times, and phase 3's created and modified times. The manifest notes list them.
- **Scientific notation.** Some large Kobo ids were stored by Excel in scientific notation.
- **Household row ids in the review files.**

  | | Rows without a row id | Ids appearing twice |
  | --- | --- | --- |
  | Phase 1 | 253 | 19 |
  | Phase 2 | 237 | 839 |
  | Phase 3 | 0 | 0 |

  Phase 3 carries a `Count` column (1 to 30) next to `duplicate_criteria`.
- **The review files differ in structure.**
  - **Phase 1.** It has two status columns that disagree: `status` (DONE 98,274, IN_PROGRESS 4,482) and `formData.mainSection.status` (DONE 99,536, IN_PROGRESS 3,499). Completion is FULL on 102,122 rows and PARTIAL on 37, and the percentage is always 100. The no-targeting reasons include the older codes `targetedByOtherTeam` and `MERGED`. Org unit codes are 11, 13 or 9 digits long.
  - **Phase 2.** It has the same two disagreeing status columns, and 1,715 rows have no form status. Completion is always FULL. 8,897 rows have no submission uid. Org unit codes are 11, 12 or 13 digits long.
  - **Phase 3.** It has one status column (DONE 139,129, IN_PROGRESS 39,755, RESCHEDULED 367). Completion is FULL on 139,743 rows, PARTIAL on 5,906 and empty on 33,699; the percentage is filled on 309 rows. It has no org unit code or uid column, only the locality name and the assignment.
  - **Review flags.** Each file adds its own review columns: duplicate, deleted, need-check, suggested-removal and newly-added flags, and a data-source marker. Their meanings are not documented in the files.

## Not established yet

- **Household list versions.** How `houses_new_old`, `houses_new`, `household` and `targetdec2024houses` relate to each other.
- **Values on shared keys.** Whether Access and the system database hold the same values for the keys they share.
- **Phase 1 export.** Whether the later Access export contains every phase 1 submission.
- **Phase 2.** Why phase 2 has so few Access household rows.
- **Hidden phase 1 copy.** Whether the cells of `data_phase1 (2)` match `data_phase1`, beyond the row ids.
