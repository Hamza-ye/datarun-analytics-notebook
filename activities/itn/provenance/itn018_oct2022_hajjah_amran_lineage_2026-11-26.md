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

## Stages 4 to 6: linked, conformed and validated

- **Stage 4, links.** There is no separate raw copy. The review's edits sit in the same sheet:
  - the corrected team differs from the recorded one on 679 rows;
  - the corrected day is the recorded day, written as an ordinal.
- **Stage 5, conformed.** [conform_oct2022.py](../scripts/legacy/conform_oct2022.py) writes `history/oct2022/` on the
  drive.

  | | Rows | Kept | Removed | Kept people | Kept nets |
  | --- | --- | --- | --- | --- | --- |
  | Households | 63,522 | 61,868 | 1,654 | 560,758 | 269,271 |

  | Visit source and status | Visits | Kept households |
  | --- | --- | --- |
  | Village report, DONE (`full`) | 3,508 | 57,409 |
  | Village report, IN_PROGRESS (`partial`) | 151 | 4,450 |
  | Village report, REASSIGNED (covered by another team) | 42 | 0 |
  | Village report, CANCELLED (displaced) | 42 | 0 |
  | Households only: the reports the review removed, and one keyless visit for the 9 rows without a submission | 32 | 9 |

- **Stage 6, validated** by [validate_oct2022.py](../scripts/legacy/validate_oct2022.py).
  - **Reports:** they equal their kept households on 3,653 of 3,658 reports by houses, 3,643 by nets and 3,652 by
    people.
  - **Plan:** kept nets are 104% of the planned 258,551. 3,458 planned localities have kept households, and 9 localities
    with kept households are not planned.
  - **Locality codes:**

    | Kept households' localities | Localities | Kept households |
    | --- | --- | --- |
    | DataRun localities on route edition 7 | 3,308 | 58,197 |
    | DataRun localities off the route | 150 | 3,250 |
    | Codes DataRun does not hold | 9 | 421 |

    Codes other than 11 digits: 12 digits on 8 localities, 8 digits on 4, 9 digits on 5, 13 digits on 3.
  - **Household keys on two rows:** 735. In 699 the review removed one copy, in 16 it kept both, and in 20 it removed
    both.
  - **Against the 2026 planning copy:** every removed row carries the planning copy's mark, and 3,585 kept households
    carry a planner mark. The copies of a household key pair by review flag first, so a removed copy meets the row
    that carries its removal.

## Where this lands

- **Roadmap A8, L3:** Oct 2022 is the reviewed base of the 3,310 route localities that the Amran and Hajjah file covers.
- **The D3 locality lineage:** [`locality_lineage.py`](../scripts/legacy/locality_lineage.py) gains campaign 2022-10, with A8's L6.
