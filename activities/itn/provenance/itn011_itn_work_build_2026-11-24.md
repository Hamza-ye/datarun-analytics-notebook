# itn_work build checkpoint (2026-11-24)

Built on `datarun_meta` (postgresql.lab) from repository SQL with
[scripts/itn.py](../scripts/itn.py), following the approved build plan and the
[analytics contract](../ITN_OPERATIONAL_ANALYTICS_CONTRACT.md). The source was `public`, as synced at 2026-11-24
03:00 UTC.

## A3: input interface

**Objects in `itn_work`:**

- tables `itn_parameter`, `itn_officer_team` and `itn_refresh_log`;
- function `itn_normalise_name()`;
- views `itn_distribution_day` and `itn_assignment_context`.

All five are registered as candidates in `upstream/03_check_work_schema_disposition.sql`.

**Inputs** come from [inputs/](../inputs/README.md):

- 8 thresholds;
- 43 district paces (`itn_district_pace.csv`, from `scripts/legacy/district_pace.py`);
- no declared tests and no officer list yet.

The loader validates before writing anything. On test files it refused each of these and wrote nothing:

- a malformed date;
- an unknown parameter;
- an unknown code;
- a team placed under two officers, through a supervisor code and a team code, or through a supervisor and a
  warehouse that share teams.

Reloading unchanged files changed no row.

**Checks (`21_check_itn_assignment_context.sql`).**

- **Integrity, all passed:**
  - the assignment uid is unique;
  - there is one row per active locality assignment (13,862 = 13,862);
  - every row has a phase.
- **Quality:**
  - 2 assignments have no plan values: `18152210904` (team 123, day 6) and `18262610109` (team 1, day 4). Their phase
    comes from their team.
  - Every team has exactly one enabled supervisor and a warehouse.
  - Every plan row has a past pace.
  - 11,056 rows have no start date: phases 2 and 3 have no dates yet.

**Plan by phase.**

| Phase | Assignments | With plan | Teams | Nets | People | Listed households |
| --- | --- | --- | --- | --- | --- | --- |
| 1 | 2,806 | 2,804 | 235 | 642,069 | 1,244,220 | 135,896 |
| 2 | 6,254 | 6,254 | 215 | 540,010 | 1,025,782 | 109,404 |
| 3 | 4,802 | 4,802 | 154 | 382,437 | 726,357 | 79,217 |
| All | 13,862 | 13,860 | 604 | 1,564,516 | 2,996,359 | 324,517 |

- **Listed households** equal all 324,517 list entries. The split locality `180121030100` counts its 1,826 entries
  once, on its first share. The first build counted them on both shares, 1,826 too many.
- **Expected end:**
  - 13,514 plan-carrying assignments end on their start day;
  - 260 run 1 extra day, 29 run 2, 31 run 3, 16 run 4 and 10 run 5.
- **Dates:** phase 1 takes consecutive days from `activity.start_date`, which still holds 2026-11-08, so day 1 shows
  as 2026-11-08. Phase 1's dates are right once the activity's start date is set to the real day 1, or once
  `distribution_date` rows are added to `inputs/itn_parameter.csv`.
- **Speed:** the view's first version took 49 s to compute, because the expected-end lookup scanned the team's start
  days for every row. A window function brought it to 0.36 s, with identical results.

## A7: household list health

`itn.py list-health` runs `01_profile_itn_household_list_health.sql`, a read-only query. It writes an Excel file with
names, as the owner chose, to the external drive (`itns-2026-outputs/list_health/`), never to the repository. The
first run covered all phases, on lists synced by 2026-11-24.

| Phase | Localities | With a list | Without a list | Listed entries | Repeated-name groups | Entries in them |
| --- | --- | --- | --- | --- | --- | --- |
| 1 | 2,805 | 2,689 | 116 | 135,896 | 679 | 1,377 |
| 2 | 6,254 | 5,994 | 260 | 109,404 | 299 | 604 |
| 3 | 4,802 | 4,673 | 129 | 79,217 | 250 | 503 |
| All | 13,861 | 13,356 | 505 | 324,517 | 1,228 | 2,484 |

- **Outside the route:** no list entry sits on a unit outside the 2026 assignments.
- **Without a list:** expected for villages new to campaigns that recorded names (owner).
- **Repeated names:** two or more entries in one locality share a normalised name. They are for checking, not
  removal: two households can share a head's name.
- **Check ratio:** each locality's row also carries planned people per listed household, for the ratio the owner
  may use to judge list completeness.

## A4: visit and household facts (built; to be tested on A5)

`itn_visit_fact` and `itn_household_fact` are materialized views with unique indexes on `submission_uid` and
`household_row_id`. Both are registered in the disposition check as observed candidates.

- **Source join:** the platform contract's active value join. Visit fields are the root canonical paths; household
  fields are the `householdnames.*` paths.
- **Removed rows:** a household row counts only while its `_id` is still in the current payload.
- **Labels:**
  - Team columns are the submitting team's.
  - Place and plan columns come from the locality's share: the submitting team's own share, else the first one.
  - A released upload takes its arrival time from `held_submission`.

On the live source both facts are empty, because the go-live guard still holds every upload. All their checks pass
(0 submissions, 0 visits, 0 household rows). Counts are stored as integers, because the source keeps every number
with nine decimals.

## A5: rehearsal set

`itn.py rehearsal` writes synthetic observations into `itn_rehearsal_src`, then builds `itn_rehearsal` with the same
SQL files and checks every expected answer.

- **Source:** `itn_rehearsal_src` holds views over the real configuration, plus helper assignments and new list
  entries.
- **Cases:** 42, from [inputs/rehearsal_cases.csv](../inputs/rehearsal_cases.csv), on real phase-1 localities:
  - every status and reason, a status outside the six, and multi-day localities;
  - cover between teams in both report orders, and the split locality;
  - late uploads, a phone clock ahead, a wrong workday, and rows removed by an edit;
  - repeated entries and card numbers, and listed, new, unknown and other-locality entries;
  - a training upload, a declared test, a released held upload, and form versions 30 and 29;
  - one outlier for each plausibility measure.
- **Fixtures:** the 13 staging submissions are added too. Their expected states are computed independently from the
  fixture files.

**Result (2026-11-24):** all 78 expectations met, and all fixture expectations met.

- **Counts:** 55 submissions and 74 household rows reconcile. The 2 rows removed by an edit are excluded.
- **Quality rows,** matching the planted cases:
  - 4 unmapped statuses (`EXPIRED`, and the 3 early fixtures with no status);
  - 1 unknown entry;
  - 1 entry from another locality;
  - 1 unmapped form version (29).

## A6: one refresh command

`itn_refresh()` (`60_build_itn_refresh.sql`) reads the `itn_fact_check` view, which the build check reads too. It is
run by `itn.py refresh`, or by the server timer in [operations/](../operations/README.md), which waits for the
owner's go.

Tests on the rehearsal:

- **Forced refresh:** succeeded in 1.0 s.
- **Run with no newer source rows:** `no_change`.
- **Run while another session held the lock:** `skipped`.
- **Run after one household's values were deleted from the source:** `failed`. The household fact kept its previous
  rows.

On the live surface, the first forced refresh succeeded in 0.2 s, with empty facts.

**Full-volume speed test.** `itn.py rehearsal --volume` generated a whole campaign inside the database: 14,385 visits,
one per share and day from the start day to the expected end, and 461,248 households from planned people.

| Phase | Visits | Household rows | Nets | People |
| --- | --- | --- | --- | --- |
| 1 | 3,267 | 191,507 | 575,079 | 1,245,828 |
| 2 | 6,332 | 157,930 | 473,542 | 1,026,056 |
| 3 | 4,841 | 111,885 | 335,747 | 727,479 |

The table includes the 55 case and fixture submissions.

- **First attempt:** the household fact passed its 15-minute timeout. Matching the field list by path pattern, the
  planner estimated one field and nested loops over about 4.5 million value rows. The live source would have met the
  same plan once real data arrives.
- **Fix:**
  - fields are selected by exact path;
  - values are filtered by template and activity, both indexed in public;
  - each payload is expanded once;
  - the fact builds and `itn_refresh()` use hash joins only (`enable_nestloop = off`);
  - the rehearsal source gets public's indexes and fresh statistics (`51_index_itn_rehearsal_source.sql`), so its
    timings stand for the live build.
- **After the fix:**
  - the visit fact builds in 23 s and the household fact in 48 s;
  - a forced refresh of both, checks included, takes 72 s, within the 5-minute target;
  - visits equal submissions (14,440), and household rows equal repeat events still in the payload (461,322).
- **Re-run with the rewritten SQL,** after a network blip cut one run short: all 78 case expectations and all four
  refresh tests passed (`succeeded`, `no_change`, `skipped`, `failed` keeping the previous rows).

## Owner settings seen at 2026-11-24 06:00 UTC

- **Start date:** `activity.start_date` was set to 2026-11-28 21:00 UTC, which is 00:00 on 29 November in Yemen. So
  phase 1 day 1 reads as Sunday 29 November.
- **Go-live:** the rule still holds uploads until 2026-12-31 21:00 UTC.
