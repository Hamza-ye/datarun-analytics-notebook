# itn018: the Oct 2022 Hajjah and Amran campaign, lineage and system of record (2026-11-26)

Roadmap A8 needs this campaign before step L3. It is the base of the Amran and Hajjah 2026 planning file, which lists
3,310 route localities.

- **Method:** [itn004](itn004_household_history_plan_and_dec2024_lineage_2026-11-21.md)'s stages.
- **Source:** `.review/legacy/ملف متابعة حملة الناموسيات حجة، وعمران، اكتوبر 2022.xlsx`, identified by the owner on
  2026-11-26 and registered in [itn003](itn003_legacy_sources_2026-11-20.md).
- **Personal data:** all counts were measured on the extracts, and no names are given.

## Stage 1: extracted

The drive's extractor (`extracted/xlsx/_scripts/xlsx_extract_legacy.py`) wrote nine sheets with row lineage under
manifest campaign `Oct 2022 Hajjah and Amran`:

| Sheet | Rows | What it holds |
| --- | --- | --- |
| `على مستوى المنزل` | 63,522 | Households: Kobo rows with the review's columns |
| `تقرير القرى` | 3,743 | Village reports from the team leaders |
| The locality facts sheet, named after a reviewer | 3,831 | Plan and results per locality |
| `خلاصة التغطية على مستوى المحلة` | 4,034 | Coverage summary per locality |
| Warehouse reports, matching, balances, campaign, review split | 794, 143, 39, 3, 143 | As in the 2021–22 monitoring workbooks |

It skipped six sheets, each for a measured reason:

- two template leftovers from other campaigns: one with district codes 11xx and 20xx, one with six rows from a Dhamar
  district;
- two pivot summaries;
- a pasted count;
- four bare numbers.

## Stage 2: lineage

- **Households link to village reports by submission** (`_submission__uuid` = `_uuid`): 62,564 of 63,522 households.
  - 949 of the others are households the review removed, whose reports are no longer in the sheet; it keeps only kept
    reports.
  - The last 9 rows have no household key and no submission.
- **The village reports carry the reviewed households.** Of the 3,658 reports with households, the kept households
  equal the report's houses on 3,653, its nets on 3,643 and its people on 3,652.
- **The review is flags and corrected columns in the same sheet.**
  - `excluded = 1` marks 1,654 households. 949 sit under removed reports, and 699 are one copy of the 735 household
    keys recorded twice; the rest were removed one by one.
  - A corrected team is filled on 62,620 rows and differs from the recorded team on 1,581.
  - A flag on 2,354 rows marks reports whose totals did not equal the village totals.
- **Plan against kept households:**

  | | Localities | Houses or households | People | Nets |
  | --- | --- | --- | --- | --- |
  | Plan: locality facts sheet, `target type` = 1 | 3,631 | 47,161 houses | 516,145 | 258,551 |
  | Kept households | 3,467, of which 3,458 planned | 61,868 households | 560,758 | 269,271 |

## Stage 3: system of record

Set by the owner's rule of 2026-11-26: `excluded = 1` is the reviewer's flag in every file other than the planners'
copies.

- **Households:** the household sheet, 63,522 rows, with `excluded = 1` as `removed_by_review`.
- **Visits:** the 3,743 village reports, plus a visit without a report for each submission of the removed households.
- **Evidence only:** the Amran and Hajjah 2026 planning file. It copies the household sheet, but its exclusion columns
  differ from the review ([itn017](itn017_household_lists_as_built_2026-11-26.md), leads).

## Next

- **Stage 4:** set the corrected team and day against the recorded values.
- **Stage 5:** conform into `history/oct2022/` (`households.tsv`, `visits.tsv`), following the
  [history schema](../HOUSEHOLD_HISTORY_SCHEMA.md).
- **Stage 6:** validate against the plan and DataRun's org units.
