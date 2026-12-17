# itn012: past campaigns replayed on the 2026 route (2026-11-25)

The owner asked that anything blocked by missing real data be unblocked with previous campaigns' data where a clean
mapping exists, so that reviews are realistic and real findings come before the start (roadmap guardrail "Test and
review data"). This checkpoint records the replay built for the dashboard review, and what it found.

## Sources

- **Conformed household histories** on the external drive (`itns-campaign-legacy-dbs/history/<campaign>/`,
  `households.tsv` and `visits.tsv`; method in [itn004](itn004_household_history_plan_and_dec2024_lineage_2026-11-21.md),
  validations [itn005](itn005_dec2024_validation_2026-11-21.md)–[itn008](itn008_dec2021_validation_2026-11-21.md)). Household rows keep their review marks.
- **DataRun** holds only configuration for earlier campaigns (owner, and checked read-only):
  - the Dec 2024 activities have 39–338 teams each and up to 7,526 assignments;
  - none of them has plan values or synced submissions;
  - the 2023 and Mar 2024 activities are empty.
- **Locality codes** of the histories match DataRun locality codes exactly. Each 2026 locality replays its latest
  campaign with household rows:

  | 2026 phase | Localities with a past record | From | Past people ÷ 2026 planned people |
  | --- | --- | --- | --- |
  | 1 | 2,687 of 2,803 (96%) | Mar 2024 1,780; 2021-22 907 | 0.97; 0.88 |
  | 2 | 2,976 of 6,254 (48%) | Dec 2023 1,608; Mar 2024 1,368 | 0.96; 0.94 |
  | 3 | 4,383 of 4,802 (91%) | Dec 2023 | 1.02 |

  Dec 2024 shares no locality with 2026.

## Method

[itn_review.py](../scripts/itn_review.py) maps the records and
[53_load_itn_review_replay.sql](../scripts/53_load_itn_review_replay.sql) writes them as the phone would. Run by
`itn.py review-data` into `itn_review_src` and `itn_review`.

- **Route:** each locality's 2026 team reports it from its 2026 planned day. Later past visits keep their spacing in
  days, capped at day 6.
- **Statuses:** as conformed. A visit with households and no status (2021-22) counts as IN_PROGRESS.
- **Times:** the histories' clocks disagree on time zones, so visits get daytime hours in their past order, and
  uploads arrive an hour later.
- **Households:** every row is replayed, including the rows the past review removed. `replay_household` keeps each
  row's campaign, row id and review marks.
- **List entries:** a household takes the 2026 list entry with its normalised name in its locality, the k-th
  household the k-th entry; otherwise it becomes a new entry.
- **Limits:**
  - `flag_entry_repeated` cannot fire, since no two households take one entry.
  - Localities without a past record show no report.

## Complete replay: every phase, every upload (`review-data --complete`)

11,190 visits and 275,209 households; 268,776 (97.7%) took a 2026 list entry and 6,433 became new entries.

**Quantities on villages reported done, against the 2026 plan:**

| Phase | Nets given | Planned | Ratio |
| --- | --- | --- | --- |
| 1 | 545,995 | 609,837 | 89.5% |
| 2 | 235,954 | 263,940 | 89.4% |
| 3 | 343,599 | 354,999 | 96.8% |

Phases 1 and 2 fall just under the 90% band in aggregate: the 2026 plan holds about 10% more nets than these villages
received before.

**Household flags against the past reviewers' removals.** Reviewers removed 1,332 rows and kept 273,877.

| Flag | Removed rows flagged | Kept rows flagged |
| --- | --- | --- |
| Any flag | 1,173 (88%) | 81,709 (29.8%) |
| Same card number | 824 | 1,197 |
| Same name | 531 | 2,925 |
| Same card and name | 417 | 433 |
| New name already on the list | 262 | 275 |
| Same team, card and name | 61 | 88 |
| Father–son split (rule then in force) | 285 | 25,078 |
| Nets off the rule (rule then in force) | 320 | 45,357 |

A removed duplicate leaves its kept twin flagged too, so the card and name checks are close to exact. Two checks were
too noisy for the operation room, and were changed:

- **Nets rule.** 84% of the kept rows it flagged were odd-sized households given one net more than half rounded down.
  The past campaigns gave 3 people 2 nets in 77–82% of households. For 5, 7 and 9 people, Mar 2024 rounded down
  95–97% of the time, while Dec 2023 rounded up 52–62%. The rule is now "half rounded down, at least one, and 2 for 3
  people", which is also how the 2026 target list gives nets (households of three get 2 in 78%,
  [itn002](itn002_planning_documents_vs_datarun_2026-11-19.md)); Dec 2024 mostly rounded odd sizes up
  ([itn005](itn005_dec2024_validation_2026-11-21.md)). Kept rows off the rule fall from 45,357 to 36,200; Mar
  2024's from 8,252 (7.4%) to 4,256 (3.8%). Dec 2023's 25,970 reflect that campaign's rounding.
- **Father–son split.** The name pattern alone matched 64,704 rows (24%), and the rule then in force ("one of the pair
  new or of 3 people or fewer") matched 25,363 rows, catching 285 removals.

  | Variant | Rows | Removed rows caught |
  | --- | --- | --- |
  | Both of 3 people or fewer | 2,189 | 3 |
  | The son's household new | 5,217 | 240 |
  | The son's household new and either of 3 people or fewer | 934 | 65 |

  The rule became "the son's household is new": 79% fewer rows, with 84% of those removals still caught. The same
  day it was tightened to "new beside a father on the list", after Dec 2024 showed the looser rule flagging every
  name pattern where all households are new ([itn013](itn013_dec2024_replay_validation_2026-11-25.md)).
  The owner then set the flag to fire on the pattern whether the son's household is new or listed, with a son
  registered new shown apart: not every pre-loaded list had the planners' exclusion pass, and the split rule is new
  in 2026, so it is a metric in any campaign (contract, Household candidate flags).

## Team forecast before uploads (live, after the B3 build)

At their district's past pace, 209 of 604 teams have more planned people than six days hold:

| Phase | Teams short | Of |
| --- | --- | --- |
| 1 | 94 | 235 |
| 2 | 54 | 215 |
| 3 | 61 | 154 |

The past pace is a median, and the median team needs about 5.5 days at it ([itn010](itn010_configuration_time_basis_and_past_pace_2026-11-24.md)), so this is a guide. Once a team
reports, its own pace replaces the median.

## Phase-1 snapshot for the review (`review-data`)

Phase 1 day 1 was set to 22 November, with uploads until 23:20 UTC on 24 November, the end of day 3.

- **Data:** 1,804 visits and 73,939 households; 73,681 took a 2026 list entry and 258 became new entries.
- **Phase 1 shares:**
  - 1,352 done: nets on them are 84.7% of the 2026 plan;
  - 84 in progress: 46 overrunning, 22 left behind;
  - 1,370 with no report, most planned for days 4–6. The 54 late starts are localities without a past record.
- **Team forecast:** 234 of 235 teams have a pace of their own. At that pace, with 3 days left, 103 teams are short of
  days by people, 116 by nets and 64 by households.
- **Dashboard 210** (`itn-2026-operations-review`, unpublished) reads it, and validates with 17 charts and 68 metrics.
- **Build time:** the complete replay took about 25 minutes, mostly the upload of 275,209 rows at about 100 KB/s over
  the tunnel. Uploads are now compressed; the snapshot took 4.5 minutes in all.

## Briefing deck (B9)

`itn.py briefing` wrote a six-slide deck for the review data and one for live, to the drive's
`itns-2026-outputs/briefing`. The slides are title, coverage, behind plan, quantities against plan, team pace and
forecast, and household checks.

- **Checks:** the text and tables were read back from the files.
  - A first version took its "newest upload" from older refresh rows. The review build now clears its refresh log, and
    the deck reads the latest good run.
  - Two tables reached the footer and are now capped at 12 rows.
- **Not checked:** the decks were not rendered, since no renderer is installed here.
