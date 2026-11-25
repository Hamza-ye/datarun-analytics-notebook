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

## B1: progress per route share

`itn_locality_progress` (`40_build_itn_locality_progress.sql`) is a view with one row per route share: each
plan-carrying assignment, plus one row for each assigned locality that has none. Each row carries:

- **Plan:** plan, listed households, past pace, and nets and people expected by each day.
- **Quantities:** what was given and to whom: households, listed and new households, nets, people.
- **Status:** the current status from each team's latest report; a REASSIGNED or MERGED never overrides another
  team's report.
- **Finished:** done, not targeted, or MERGED (owner, 2026-11-24).
- **Lateness:** late start, overrunning, and left behind.
- **Remaining need:** planned nets minus nets given, for shares not finished.
- **Legacy columns:** the first reported workday and the number of days reported.

Training uploads and declared tests are left out. A visit on a locality with no plan-carrying assignment maps to its
first assignment, the same row B1 uses, so every counted visit lands in exactly one row.

**Live:** 13,862 shares (13,860 plan-carrying, plus the 2 localities without plan values). All read "no report",
and each phase's remaining nets equal its planned nets.

**Rehearsal:** 44 cases with 114 expectations, all met. They include:

- cover between teams in both report orders: the locality ends done either way;
- the split locality: one share done, the other in progress;
- a team leaving a locality in progress for another one: left behind;
- finished and overrunning states for every status;
- training and test uploads leaving a share at "no report".

Households add up across grains.

**Legacy cross-check.** The operation-room Facts sheets of 2021–22 (phases 1 and 2) and Mar 2024 kept the same
notion:

- "Is finished (Last Answer)" was taken from the latest report. It was 1 only for "Covered entirely": 4,005 of 4,460
  and 3,529 of 4,073 localities in 2021–22 phases 1 and 2.
- "Covered partially" meant the team would return, and was not finished.
- The estimated remaining need was 0 when finished, and planned minus distributed when partly covered. Localities
  not yet reached were left blank, where B1 shows their full plan.
- The sheets also kept the actual start day and the number of days covered, which B1 now carries.

## B4 and B5: plausibility and candidate flags

The flags are columns, with group keys, on `itn_household_fact`. They use identifiers only within ITNS2026.

- **Plausibility (B4):**
  - zero quantities, one person, very large;
  - nets that differ from the nets rule;
  - under-5 and pregnant shares too high, no female, all female;
  - identical numbers within a visit.
- **Candidates (B5):**
  - one entry in several rows;
  - the reviewers' tiers: card and name in a locality, card in a locality, name in a locality, and card, name and
    team in another locality;
  - a new household whose name is already listed;
  - the father–son pattern (itn001);
  - nonsense names;
  - a name reused by a team.
- **Village level (B4)** on `itn_locality_progress`, for shares reported DONE:
  - nets and people outside the plan bands;
  - people per net outside its bands;
  - DONE with no households;
  - no under-5 or no female in a village of 5 or more households.

**Thresholds** are read from `itn_parameter` at refresh time. Size and share thresholds come from the tails of
1,018,094 kept legacy households:

- household size: median 7, 99th percentile 28, 99.9th 45;
- under-5 share: 99th percentile 0.5. Zero under-5 in households of 4 or more is common (34.5%), so that check is
  made only per village;
- pregnant share: 99th percentile 0.33, 99.9th 0.5;
- no female in households of 3 or more: 0.11%; all female: 0.55%.

The owner confirmed the size and share thresholds on 2026-11-24. The other settings are marked as proposed.

**Rehearsal:** 48 cases with 134 expectations, all met. Each flag has a case that raises it, and a normal case
shows that the nets rule is not raised when it should not be.

**Fixes found at full volume.**

- **Family flag:** real list names include three generations, so one household could be both a son and a father and
  get two rows, and the unique index refused the build. The flag now keeps one row per household. Following itn001's
  "small sizes, extra nets", it also counts a pair only when one household is new or has 3 people or fewer.
- **Identical numbers:** on legacy visits, the first proposal (4+ people, groups of 3+) would flag 10.08% of kept
  households. The other settings tried:

  | People | Group | Households flagged |
  | --- | --- | --- |
  | 4+ | 5+ | 3.76% |
  | 6+ | 3+ | 5.52% |
  | 6+ | 5+ | 1.78% |

  The proposal is now 6+ people in groups of 5+.
- **Flag counts at volume** are not evidence. The synthetic households repeat list entries and use formula-made
  numbers, so 70% of them tripped the first identical-numbers rule.

## B8.0 (load part): full-volume timings and the progress decision

Measured on the full-volume rehearsal (14,446 visits, 461,329 household rows), with all flags:

- **Builds:** the household fact builds in 73 s. A forced refresh of both facts with their checks takes 102 s, and
  refreshing progress adds 5 s, all within the 5-minute target.
- **Workbook queries,** server time with progress as a plain view:

  | Query | Server time |
  | --- | --- |
  | An officer's shares (229 rows) | 2.7 s |
  | All 13,862 shares | 2.4 s |
  | An officer's household candidates | 0.27 s |
  | An officer's team by day | 0.22 s |

- **Concurrency:** 20 officers at once on the 2-core server took about 12 s each.

Under the roadmap rule ("those measurements decide whether `itn_locality_progress` is materialized"), progress is now a
materialized view. It is refreshed on every refresh run, including runs without new rows, so its date comparisons move
with the clock.

After the change, the same 20 officers at once finished in 0.8 s, about 0.74 s each, mostly connection start-up. The
connection routes and Excel's own refresh still need the owner's and IT's test on an operation-room machine.

## Owner's go (2026-11-24): timer, read-only login, dashboard draft

The owner gave the go for every waiting step not blocked by an open question.

- **Refresh timer:** `datarun-itn-refresh.timer` is installed on postgresql.lab and runs every 10 minutes. Its first run
  logged `no_change` and refreshed progress.
- **Read-only login `itn_reader`:**
  - Settings: read-only sessions, 60-second statement timeout, 60 connections.
  - Its password is random. It sits in a private file on the server
    (`/home/nmcp/.config/datarun-analytics/itn_reader.password`, mode 600) and was set as a SCRAM hash only.
  - Tested over TCP: it reads `itn_work`, a write is refused, and `public` is refused.
  - The server's existing `pg_hba` rules already allow password logins from the WireGuard range and the LAN, so no
    rule was added.
- **Superset dashboard draft:** dashboard 209, unpublished, built with Python in the Superset app context, as the
  owner asked (not the MCP). It has 4 datasets with 60 metrics, all of which run, 13 charts and 8 bilingual filters;
  see [dashboards/](../dashboards/README.md).

## Unknown dates and officers (2026-11-24, evening)

The owner reported that management does not expect the campaign to start next week, because of the security
situation, so the go-live time is unknown. The phase 2 and 3 dates and the officer list are unknown too, and the
dashboard cannot be reviewed without data. Their request: everything should follow once the date is set on the
activity, and anything that would be harder later should be handled now.

- **Go-live followed as DataRun applies it** ([contract, Calendar](../ITN_OPERATIONAL_ANALYTICS_CONTRACT.md#calendar)):
  - `itn_assignment_context` gains `go_live_at`, `go_live_scope` and `uploads_open`;
  - a share's dates never start before uploads open for its area;
  - lateness counts only while uploads are open;
  - training and tests still follow the calendar alone;
  - a new quality check lists counted visits where the rules say uploads are closed.

  On live after the rebuild, phase 1's dates moved from 29 November–4 December (the start date) to 1–6 January 2027
  (the go-live placeholder). Every share is closed and none is late. Phases 2 and 3 have no dates.
- **Phase dates:** one `phase_start` row per phase replaces six date rows. Phase 1 still follows `activity.start_date`.
- **Rehearsal:**
  - all 49 cases (141 expectations) and the 13 fixtures met;
  - calendar and go-live tests passed on seven groups of shares:
    - a rule for the form beats an every-form rule at the same level, and keeps its locality closed;
    - a rule for another form is ignored;
    - a subdistrict opening two days late moved its 191 shares by two days;
    - a phase-2 district without dates took its first day from its own rule (449 shares, closed);
    - phase 3 followed its `phase_start` row;
  - the new check counted the one early release;
  - refresh tests passed.
- **Officer list:** `itn.py officer-list` wrote 148 supervisor rows (phase 1: 50, phase 2: 58, phase 3: 40), and every
  team has a supervisor. A loader test on a copy expanded three supervisors to their 14 teams and refused a
  supervisor placed under two officers.
- **Review data:** `itn.py review-data` built `itn_review` with phase 1 on its fourth day (day 1 = 21 November,
  uploads until 20:14 UTC). It has 2,174 visits and 121,682 households, 33,229 of them new entries.
  - Phase 1 shares: 1,640 done, 143 in progress, 49 rescheduled, 24 not targeted, 9 closed elsewhere and 941 with no
    report.
  - Lateness: 54 late to start, 115 overrunning and 55 left behind.
- **Dashboards:**
  - Dashboard 210 (`itn-2026-operations-review`, unpublished) shows the review data and validates with 14 charts and
    61 metrics.
  - Dashboard 209 gained the uploads-open panel and the dates in the behind-plan list, and validates the same way.
  - The validator runs every metric and parses every chart; it does not render them.

## A recreated source table dropped the live surface (2026-11-25)

- **Timeline (UTC):**
  - A sync landed between 00:00 and 00:10; the 00:10 run logged `settling`.
  - From 00:20 every run failed with `relation "itn_visit_fact" does not exist`.
- **Cause:** DataRun's events table lost five ledger columns (`ledger_claimed_by`, `ledger_claimed_at`,
  `ledger_failures_count`, `last_ledger_failure`, `processed_to_ledger`), so the sync recreated `public.events`.
  None of the ITN SQL reads those columns; only the rehearsal's staging fixtures carried them, and its loader now
  leaves out columns the source no longer has.
  The new table's id (80,214,275) is far above every other source table's (76.6 million and below). The cascade
  dropped every relation built on it: the visit and household facts, the check
  view, and both progress views. The configuration view survived. The other activities' materialized views (one in
  `dengue_work`, one in `lsm_work`) survived.
- **Repair:**
  - At 01:39 `itn.py build` restored the surface, and a forced refresh succeeded.
  - At 01:41 the timer's wrapper gained a self-repair step, deployed with the build files it needs
    ([operations](../operations/README.md)).
- **Test:** the visit fact was dropped with CASCADE on live. The next service run rebuilt all four materialized views
  and the check view in 9 seconds, logged a `rebuilt` row naming them, refreshed (`succeeded`), and `itn_reader` kept
  its read access through the default privileges.
- **Effect:** live had no uploads yet, so only the draft dashboard was empty for 80 minutes.

## B8 workbooks and the Excel route (2026-11-25)

- **Route:** tested from this Linux machine over WireGuard (`10.50.0.2`) to `192.168.1.210:5432`, as `itn_reader`,
  the same route and login the operation room will use. The session ran on TLS 1.3, read-only, with a one-minute
  statement timeout; a write was refused.
- **Query timings:** one supervisor's 74 villages took 0.47 s, its 6 teams 0.09 s, and the 43-district overview
  0.09 s.
- **Workbooks:** `itn.py workbook` writes them in the structure of the operation room's Mar 2024 monitoring workbook,
  which used Power Query over an Access file.
  - Checks: every XML part is well-formed, every relationship resolves, every part has a content type, the query
    package decodes as the Excel-made one does, and openpyxl loads the file.
  - Not checked: no file has been opened in Excel yet.
- **Views for Excel:** Power Query's PostgreSQL navigation may not list materialized views, so the queries read
  plain `*_v` views over them. They are built with their materialized views, the self-repair rebuilds them, and
  `itn_reader` reads them through the schema's default privileges.

## Parked (2026 analytics)

- **Merged localities:** pair a merged locality with the village whose code the team typed, and compare their plans
  together (stage B2 or D2). Merging is becoming rare and the code is typed by hand, so wait for real data.
- **List completeness:** the owner's ratio for localities without a list, or with incomplete ones. A7 already shows
  planned people per listed household (stage A7 or B2).
- **Pace calibration:** after phase 1, compare its measured pace with the past pace in the same kind of district, and
  scale the past pace for phases 2 and 3 if they differ (stage B3).
- **Found while describing the columns (2026-11-25), against the SQL:**
  - **Training rows in the household checks (B5, before day 1):** the flags of step 31 count training and test
    uploads, which the pairs, workbooks and dashboard leave out. A training upload that used a real list entry or
    card flags the counted row while its partner stays hidden. Compute the flag windows over counted rows only.
  - **Pairs follow household A (B5):** a pair takes its supervisor, officer and warehouse from household A, so an
    officer filter hides it from household B's officer when their teams differ.
  - **Contract and SQL disagree (A2):** the share key of a village without a plan (contract: its locality uid; SQL:
    its first assignment); the tier-2 card flag (contract: different names; SQL: any name); the refresh log's
    candidate counts (promised, never written); the "as of" source time (contract: latest `received_at`; SQL: latest
    `created_date`, a released upload at its release); a new form version (contract: mapped before use; SQL: used
    and listed).
  - **Team forecast (B3):** `day1_date` and `days_left` assume consecutive days, though the calendar allows skipped
    dates; the team's latest workday has two definitions (progress: any counted visit; team: its own household rows).
  - **Review data:** the replay writes the old campaigns' settlement codes (`residents`, `idpscamp`), not the form's
    (`resident`, `camp`).
- **Outside ITN (observed, not acted on):** the one existing pg_cron job, an iccm refresh, fails every run.
  `upstream/03_check_work_schema_disposition.sql` lists 44 unclassified objects in other activities' schemas.

## Owner settings seen at 2026-11-24 06:00 UTC

- **Start date:** `activity.start_date` was set to 2026-11-28 21:00 UTC, which is 00:00 on 29 November in Yemen. So
  phase 1 day 1 reads as Sunday 29 November.
- **Go-live:** the rule still holds uploads until 2026-12-31 21:00 UTC.
- **Both are placeholders:** the owner said that evening that the start is not expected next week.
