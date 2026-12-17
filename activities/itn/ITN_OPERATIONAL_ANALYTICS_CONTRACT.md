# ITN 2026 operational analytics contract

This contract fixes the grains, inputs, rules and metric definitions of the
ITNS2026 (`xuWrotiHywD`) analytics, so that every output computes the same
numbers from the same rows. It is roadmap item A2 in the
[ITN analytics roadmap](ITN_ANALYTICS_ROADMAP.md).

- **Status:** accepted by the activity owner, 2026-11-24. Change it by editing this contract, not by adding notes beside it.
- **Authority order:** the [platform source contract](../../upstream/PLATFORM_CANONICAL_SOURCE_CONTRACT.md),
  then the [reference layering contract](../../upstream/REFERENCE_LIST_LAYERING_CONTRACT.md),
  then this contract, then the roadmap.
- **Measured facts:** behind it are [itn009](provenance/itn009_itns2026_synced_configuration_2026-11-24.md),
  [itn010](provenance/itn010_configuration_time_basis_and_past_pace_2026-11-24.md) and the staging fixtures (form
  version 30, whose fields equal version 32's).

## Goal

Give the operation room, while teams are in the field, and the activity owner
after each phase:

- one current state per locality;
- quantities against plan at every level;
- team pace;
- household-level checks.

All of them are drawn from the same few relations, traceable to each submitted
row.

## Accepted source path

Metadata first, then values, as the platform contract requires. All of it
happens in one place, [step 15](scripts/15_build_itn_submission.sql): the views
`itn_submission`, `itn_submission_row` and `itn_submission_value`. Nothing after
them reads DataRun's submissions, events or values, so the source can change
there without touching a metric.

- **Fields:** selected by `canonical_element.canonical_path` within each
  template, never by pivot names.
- **Values:** from `tall_canonical`, joined to `events` and `data_submission`.
- **Active rows:**
  - `COALESCE(data_submission.deleted, false) = false`;
  - `data_submission.deleted_at IS NULL`;
  - `events.deleted_at IS NULL`.
- **Household rows still in the submission.** A row counts only while its
  `_id` is still in the submission's current `form_data`
  (`households_information.householdnames[]._id`). The analytics transform
  leaves the rows of a removed household in `events` and `tall_canonical`
  ([itn001](provenance/itn001_orientation_checkpoint_2026-11-18.md) section 3).
- **Values still in the submission.** In a submission changed after its first
  save (`lock_version` above 0), a value counts only while the current
  `form_data` still holds one at its path: a cleared value stays in
  `tall_canonical` too ([itn023](provenance/itn023_submission_journal_feasibility_2026-12-14.md)).
  A household whose values were all cleared stays a household row, without
  values.
- **Values still on their way.** The tables sync one by one. When a household's
  document holds values and none has arrived, the refresh keeps the previous
  data.
- **Reference values:** a household's list entry arrives in
  `tall_canonical.value_text`, not in `value_ref_uid`.
- **Lineage:** every fact row keeps the lineage columns the platform contract
  lists: submission, event, template and version, activity, team, assignment,
  org unit, and the build time.

## Templates and fields

**Fields come from the template version in use** (`data_template_version.fields`).
`canonical_element` keeps the fields of every version, so it can list fields
the campaign's forms no longer have. Each submission keeps the version it
recorded, as the platform contract requires.

| Template (version in use) | Role | Fields used (canonical paths) |
| --- | --- | --- |
| `Tcf3Ks9ZRpB` (32) | Distribution, one submission per locality visit | Root: `status`, `workday`, `completionstatus`, `completionpercentage`, `notargetingreasons`, `otherreasonfornotargeting`, `rescheduledto`, `mergedwithothervillage`, `targetedbyotherteamnum`, `targetedbyotherteamname`, `settlement`. Repeat `householdnames`: `population`, `malepopulation`, `femalepopulation`, `childrenmalecount`, `childrenfemalecount`, `pregnantwomen`, `displacedresidentscount`, `itns`, `householdheadserialnumber`, `householdreference` |
| `oHpNiSgUOT4` (3) | Team warehouse receipt, from the team's side (stock, phase C) | `workday`; repeat `transactions`: `barcode`, `transactiontype` (`receive` = received from the warehouse; `return` = returned to the warehouse at the end of the campaign), `uom` (`pale50itns` = 50 nets, `itn` = 1 net) |
| `A3Ao5Dsxyac` (3, from 2026-11-20) | Warehouse nets ledger, from the warehouse's side (stock, phase C) | `workday`; repeat `dtsitnsledger`: `transaction` (`opening` = opening count, `IN` = into the warehouse, `OUT` = out of the warehouse, `closing` = closing count), `from_to` (`team`/`other`), `team`, `othersideinfo`, `itns_wh_quantity` (single nets). Versions 1–2 had `transactiondate`, `itns` and receive/return codes; they are not expected in this campaign. |
| `pBLU5LcKCVF` (2) | Supervisor's daily quantity matching (phase C) | `workday`; repeat `dataReview`: `teamnumber`, `itns_dispensed`, `itns_distributed`, `itns_remainingrecords`, `itns_remainingactual`, `itns_differences`, `instructionscompliance`, `recordscleanliness` |

**Option codes.**

- `workday` and `rescheduledto` are the day numbers `1`–`6`.
- `completionstatus` is `FULL` or `PARTIAL`.
- `notargetingreasons` is `DISPLACED`, `DESERTED`, `DOESNOTEXIST` or `OTHER`.
- `settlement` is `resident` or `camp`.

Fields from versions before 30 (`householdname`, `inputmethod`) are not used.

**Other forms.**

- **Supervision forms:** technical follow-up (`Tfc3K9sZRpB`, version 2) and
  field supervision (`RtnmK39VXTY`, version 2) join this table with roadmap C3.
- **Warehouse forms not approved for 2026:**
  - `X1xjDJwNDx4` (version 1) records the same movements as `A3Ao5Dsxyac`, in
    its 2025 shape: receive or return, a typed team number, bales or single
    nets, and a date.
  - `Y1JQCmqCz33` (version 1) is a daily balance: opening, received,
    delivered, returned and closing.

  Neither has ever held a submission. The stock layer is built on
  `A3Ao5Dsxyac`. If either form carries data, it is mapped into the same stock
  lines: `X1xjDJwNDx4` as movements, `Y1JQCmqCz33` as daily counts compared
  with the ledger's balance ([itn010](provenance/itn010_configuration_time_basis_and_past_pace_2026-11-24.md)).

## Grains and keys

| Grain | Key | Where it lives |
| --- | --- | --- |
| Locality assignment (team × locality × planned day) | `assignment_uid` | `itn_assignment_context` |
| Route share: an assigned locality, or one team's share of a locality the route splits | the plan-carrying assignment's uid; for a locality without plan, its first assignment's uid | `itn_locality_progress` |
| Visit: one active distribution submission | `submission_uid` | `itn_visit_fact` |
| Household row: one active `householdnames` row | `household_row_id` (the repeat `_id`) | `itn_household_fact` |
| Stock movement line (phase C) | the repeat row's event id | `itn_stock_movement_fact` |
| Team stock day (phase C): a field team on a workday | `team_uid`, `workday` | `itn_stock_team_day` |
| Warehouse pile day (phase C): one supervisor's pile of a warehouse on a workday | `warehouse_uid`, `supervisor_team`, `workday` | `itn_stock_warehouse_day` |
| Ledger line with another party (phase C), with its pair | `line_id` | `itn_stock_transfer` |
| Team, for the officer list | `team_uid` | `itn_officer_team` |

**Modelling rules:**

- **One grain each.** Each relation declares its grain and has a unique key.
  Materialized relations carry a unique index on it.
- **Measures stay at their grain.** A finer row may carry a coarser level's
  labels, such as team, district or visit status, but never its measures.
  Planned nets never appear on visit or household rows.
- **Divide sums.** Ratios are computed as sum ÷ sum at the level shown.
- **Rebuild per level.** Statuses and distinct counts are rebuilt at each level
  rather than added up.
- **Shared filter names.** Filter columns have the same name in every relation:
  `phase`, `governorate`, `district`, `subdistrict`, `locality_code`,
  `warehouse`, `supervisor_team`, `team_code`, `officer_code`, `planned_day`.
- **One home per metric:** a column in a relation, or a Superset dataset metric,
  never both.

## Inputs

**The input interface.** All plan inputs reach analytics through
`itn_assignment_context`, one row per active locality assignment. Its sources
can be replaced behind it; its columns, key and types stay fixed.

| Column | Source today |
| --- | --- |
| `phase`, `planned_nets`, `planned_people`, `latitude`, `longitude` | `assignment.properties_map` keys `phase`, `itns`, `population`, `latitude`, `longitude` |
| `plan_source` | The literal `properties_map` while that is the source |
| `team_uid`, `team_code` | The assignment's team. Its code is the route's team number. |
| `supervisor_team` | The team that manages it (`team_managed_teams`). Its code is `S`, the phase digit and the route's supervisor number. Its name (`مشرف 125`) carries the number the field uses, so labels show the name. |
| `warehouse` | The org unit of the team's level-4 assignment (receipt form) |
| `governorate` … `locality_code`, `planned_day` | The assignment's org unit path and `start_day`, which is the day the locality starts |
| `expected_end_day`, `end_day_source` | Derived from the route's spacing: the day before the team's next start day. With no gap it equals the start day, and the team's last start runs to day 6. Source: `route spacing`. An operations-provided duration replaces it behind the same column. |
| `past_pace_people`, `days_at_past_pace` | The district's past pace in people per team-day (`itn_parameter`), and planned people ÷ that pace |
| `listed_households` | Count of the locality's `reference_entry` rows that existed before the campaign (no first activity), counted once per locality: on its first share, 0 on any other assignment there |
| `officer_code` | `itn_officer_team`, falling back to `supervisor_team` until the list exists |
| `team_user_names`, `supervisor_user_names` | First names (`app_user.first_name`) of the active users linked to the field team and to its supervisor team (`team_user`), comma-separated where there are several; empty while none is linked. Labels only, at management's request (2026-12-14): never a key, never in documents |
| `start_date`, `expected_end_date` | The planned and expected end days dated by the [calendar](#calendar), moved later when uploads open later for the area |
| `go_live_at`, `go_live_scope`, `uploads_open` | DataRun's go-live rule for the locality (`go_live_rule`), chosen as the platform chooses it (see [Calendar](#calendar)) |

DataRun holds no planned houses. Households are measured against
`listed_households`.

**The plan-carrying assignment.**

- **Which assignment carries the plan.** The one whose `properties_map` holds
  plan values. The locality's plan, planned team, start day and expected end
  day come from it.
- **Added assignments.** An assignment added during the campaign without plan
  values, for example for a helper team, adds a team but not a second plan.
  Route spacing for `expected_end_day` uses plan-carrying assignments only.
- **Several plan-carrying assignments on one locality.** The route splits a
  large locality between teams, each with its own share. The final route has
  one such locality: `180121030100`, teams 60 and 64. For such a locality:
  - each share is its own row of `itn_locality_progress`, with its own plan,
    start day and expected end;
  - a team's DONE covers its own share, not the whole locality (owner), so
    the locality is done when every share is done;
  - a visit by a team that holds a share counts for that share and takes its
    labels. Any other team's visit takes the earliest-starting share's labels,
    but sets no share's status.

  The check lists such localities, so a plan copied onto a helper's assignment
  stands out.

**Tracked inputs.** These are small tables loaded from CSV files in
[inputs/](inputs/README.md) by `scripts/itn.py load-inputs`, which validates
them before writing anything. They hold no personal data.

| Table | One row per | Columns |
| --- | --- | --- |
| `itn_parameter` | parameter, optionally per phase, day or scope | `parameter`, `phase`, `day`, `scope` (a district code or a submission uid), `value`. It holds the highlight thresholds, each phase's first day or distribution-day dates, any submissions the owner declares as tests, and each district's past pace. |
| `itn_column_description` | output column, optionally per relation | `column_name`, `relation`, labels and plain descriptions in English and Arabic: what each output shows for the column (header, hover text, Excel note, column comment). Descriptions cite thresholds as `{parameter}`. |
| `itn_past_locality` | past campaign, phase and locality | The campaign's plan, the households recorded and those its review kept. Generated from the extracts and the conformed histories ([itn016](provenance/itn016_locality_lineage_2026-11-26.md), [itn018](provenance/itn018_oct2022_hajjah_amran_lineage_2026-11-26.md)); where the households went in 2026 is read from the baseline `itn_list_household`. |
| `itn_officer_team` | team | `team_uid`, `officer_code`. The file lists every supervisor, written from DataRun by `itn.py officer-list`; the operation room types an officer code next to each, and the load expands it to the supervisor's teams. A row may also name a team or warehouse. Rows still empty keep the supervisor as officer. A team with two officers fails the check. |

**Past pace.** Each district's median people served per team per reported day
in earlier campaigns, computed by
[scripts/legacy/district_pace.py](scripts/legacy/district_pace.py).

- **People, not nets,** because the nets-per-person rule changed between
  campaigns.
- **Per reported day** (`workday`), because that is the unit of the 2026 plan
  and of team pace.
- **Sources:** the first with at least 20 team-days is used:
  1. the district's household records (2021–2024);
  2. its village reports (2018–2021);
  3. its governorate's household records;
  4. its governorate's village reports;
  5. all household records.

Every 2026 district has a pace ([itn010](provenance/itn010_configuration_time_basis_and_past_pace_2026-11-24.md)).

## Calendar

- **Days are counted within a phase.** The planned day (`assignment.start_day`,
  1–6) counts within its phase, and one activity holds all three phases. So one
  start date cannot date every phase.
- **A phase's dates come from the first of these that exists**
  (`itn_distribution_day`):
  1. a date for each of its days (`distribution_date` rows of
     `itn_parameter`), for when distribution days are not consecutive;
  2. its first day (a `phase_start` row), followed by consecutive days;
  3. the day its first counted upload came in, counting a held upload from
     its release and leaving declared tests aside. So each phase starts itself
     when its data arrives, in whatever order the phases run. The activity's
     own start date is not used: it has held placeholders, and the phase order
     may change (owner, 2026-12-14).
- **No date blocks the data.** Until a phase has a date, none of its uploads
  counts as before its start, and nothing is flagged behind plan.
- **Tests before go-live stay out of the counts.** Operations test accounts
  before the campaign, and DataRun holds those uploads (owner, 2026-12-14).
  A released upload keeps its arrival time, and a phase's day 1 is no earlier
  than the release. So an upload that arrived before go-live counts as before
  its start: it stays visible, flagged, and outside every count. Only a test
  made after go-live needs declaring.
- **Go-live.** DataRun holds uploads until the go-live rule that applies to
  the locality. Analytics reads the same rules and picks one as `GoLivePolicy`
  does: the nearest area in the locality's org-unit path first, the
  campaign-wide rule last, and at one level a rule for the distribution form
  before a rule for every form.
  - **A share never starts before uploads open for its area.** Its dates move
    later by the gap. So a postponement set only through the go-live, or a
    district opened later by its own rule, moves those shares' dates with it.
  - **A phase without dates** takes its first day from an area rule that
    covers the share. It never takes it from the campaign-wide rule, which
    dates phase 1.
  - **Lateness counts only while uploads are open** (One current status, below).
  - **Training and tests follow the calendar alone.** The go-live never marks
    a visit as training, so a stale rule can delay lateness but never hide an
    upload. Rules are deleted outright in DataRun, so a deleted rule may linger
    in the synced copy; a counted visit in an area the rules still close is
    listed by a check.
- **Until dates are set,** analytics works in planned days, and "behind plan"
  compares planned day with reported workday.
- **Time basis.** Stored times are UTC: the phone sends UTC and the server
  stores UTC ([itn010](provenance/itn010_configuration_time_basis_and_past_pace_2026-11-24.md)). Dates and calendar days are compared in Yemen time
  (UTC+3).

## Observed rules

**Visit columns** (`itn_visit_fact`):

- **Status and its details:** status, completion and its percentage, reason and
  other reason, rescheduled-to day, merged-with, and the other team.
- **Workday:** the reported day number.
- **Timings:**
  - `entered_at` is `start_entry_time`;
  - `finished_at` is `finished_entry_time`;
  - `received_at` is `data_submission.created_date`, the server time. An
    upload that arrives before the go-live date is held, and reaches the data
    only when it is released. Release saves it again, so its `created_date` is
    the release time. For such an upload, `received_at` is
    `held_submission.received_at` (same uid).
- **`late_hours`:** `received_at` − `finished_at`. Phone clocks can be wrong,
  so negative values are kept and flagged.
- **`different_day`:** the reported workday differs from the planned day.
- **`before_start`:** the visit was received before its phase's first
  distribution day, or the owner declared it a test. These are training and
  test submissions; in Dec 2023 every report sent before day 1 was later
  excluded. Dashboards and workbooks leave them out by default.
- **Context:** the submitting team comes from the submission. The plan labels
  (phase, planned team, start day) come from the locality's plan-carrying
  assignment, so a helper's visit still carries them.

**Household columns** (`itn_household_fact`):

- **Counts:** people by sex, children, pregnant women, displaced, and nets.
- **Identity:** `card_number` (`householdheadserialnumber`) and `entry_uid`
  (`householdreference`).
- **Listed or new:**
  - `listed` means the entry existed before the campaign: imported, with no
    first activity.
  - `new` means it was created during ITNS2026: first activity set.
- **Normalised name:** `itn_normalise_name(display_name)`.
- **Flags:** the check flags listed under the metric catalogue, with their
  group keys.

**One current status per route share** (`itn_locality_progress`). There is one
row per share: a locality, except where the route splits one between teams.
In the rules below, "locality" means the share on a split locality.

- **Which visit counts.** Take each team's latest active visit on the
  locality, ordered by `finished_at`, then `received_at`, then
  `submission_uid`. The current status is the latest of these. On a split
  locality, each share uses only its own team's visits.
  - A team's REASSIGNED or MERGED covers only that team's part. It counts only
    while no other team's latest visit has another status.
  - So when teams cover for each other, the order of their reports does not
    change the status.
  - No visit means `no report`.
- **Credit follows the record.** Visits and households count for the team that
  submitted them. The locality's planned team is a separate label. If a
  helper's records were submitted by the planned team, the planned team is
  credited, because that is what was recorded.
- **REASSIGNED and MERGED are recorded states only.** They show the other
  team's number and name as typed. No calculation uses the team they name,
  because the process of cover between teams is not settled (operational
  context).
- **Coverage states.**

  | State | Rule |
  | --- | --- |
  | `done` | DONE, with FULL or PARTIAL |
  | `in progress` | IN_PROGRESS; the team will return |
  | `rescheduled` | RESCHEDULED, to the day given |
  | `closed elsewhere` | MERGED or REASSIGNED |
  | `not targeted` | CANCELLED, with its reason |
  | `no report` | No visit |
  | `unmapped` | Any other status value, such as `EXPIRED`, which a known app issue makes selectable |
- **Late start.** The start day's date has passed and the locality has no
  report.
- **Overrunning.** The expected end day's date has passed and the locality is
  not finished.
  - **Finished** means done, not targeted (CANCELLED), or MERGED, because a
    merged locality was covered and its quantities were reported with the
    village named (owner, 2026-11-24).
  - REASSIGNED stays unfinished until a team reports DONE, so a gap in cover
    stays visible.
- **Left behind.** The current status is IN_PROGRESS, the expected end day has
  passed, and the team has reported on another locality since.
- **Before dates are set,** each date comparison above uses the team's latest
  reported workday instead.
- **Only while uploads are open.** Late start, overrunning and left behind
  count only once the share's go-live has passed, so a postponed start shows
  no lateness.
- **Why the end is derived.** The planned day is a start day, and large
  localities are planned to take several days ([operational context](ITN_OPERATIONAL_CONTEXT.md)).
  The route encodes their length only by spacing, so the derived end has two
  limits:
  - after a gap that follows several localities, the end belongs to the group,
    not to one locality;
  - a long locality that overlaps the team's next starts leaves no gap.
- **Remaining need.** For localities not finished: planned nets minus nets
  given, never below zero.
- **Training and tests.** Visits flagged `before_start` set no status and add
  no quantities in `itn_locality_progress`.

## Metric catalogue

Every metric is computed at the level shown in the dashboard or workbook from
the relation named. Ratios divide sums.

| Metric | Definition | From | Home |
| --- | --- | --- | --- |
| Localities planned, reported, done, in progress, no report, late start, overrunning, left behind | Counts of shares by state. A share is a locality, except on the route's split localities. | `itn_locality_progress` | Superset metric (count with filter) |
| Nets and people expected by a day | Each share's planned nets and people, spread evenly over its days from start day to expected end day, summed up to that day | `itn_locality_progress` (one expected-by-day column per day 1–6) | Columns; ratios as Superset metrics |
| Share done | done ÷ planned | `itn_locality_progress` | Superset metric |
| Nets given, people reached | sum of household `itns`, `population` | `itn_household_fact` | Superset metric |
| Households reached; from the list; new | count of household rows; by `listed` / `new` | `itn_household_fact` | Superset metric |
| Nets, people against plan | sum given ÷ sum planned | `itn_locality_progress` (household sums and plan on one locality row) | Superset metric |
| Households against list | households reached ÷ `listed_households`; new households count too, so it can reach 100% while listed ones were missed | `itn_locality_progress` | Superset metric |
| Listed households served; without record | per listed household: served when a counted row picked it; without record when its village is reported done and neither a record nor a similar new name exists (same normalised name, or two letters apart sharing the first name). Without record is the most that can have been missed; households fewer than listed, per done village, is the least ([itn024](provenance/itn024_household_metrics_questions_2026-12-15.md)) | `itn_list_entry`; `listed_served` and `households_short` on `itn_locality_progress` | Superset metric |
| Nets above and below the rule | per household, nets given minus nets by the rule, split into above and below, summed | `itn_household_fact` | Superset metric |
| Households to check | households raising one of: same list entry twice, zero people or nets, nonsense name, same team card and name elsewhere, same card and name, same name and numbers, same name, name reused by the team ([itn024](provenance/itn024_household_metrics_questions_2026-12-15.md#L38)) | `itn_household_fact` (`to_check`, `check_reasons`) | Superset metric |
| Remaining need | planned nets − nets given, localities not done | `itn_locality_progress` | Column |
| Team pace | Localities done, households, people and nets per team per workday | `itn_visit_fact`, `itn_household_fact` | Query time (group by team, workday) |
| Forecast | People, nets and households still expected on the team's unfinished shares, divided by its pace so far, against days left in the phase; a team short of days is flagged by each unit | `itn_team_progress` | Columns |
| Team daily target | The team's planned nets, and people, divided by its planned days (from its own assignments) | `itn_team_progress` | Columns |
| Spare or short days | Per team, days left in the phase minus the days its remaining planned people need at its pace so far (people per workday), or at its district's past pace before it has a pace of its own. Grouped by supervisor, warehouse and district. | `itn_team_progress` | Column; group sums as Superset metrics |
| Days at past pace | Planned people ÷ the district's past pace, per assignment and per team, shown beside the route's days | `itn_assignment_context`, `itn_team_progress` | Column |
| Pace against past pace | A team's people reached per workday so far ÷ its district's past pace | `itn_team_progress` | Column |
| Team behind | A team's people reached on its route so far ÷ its route's planned people, against an even split of the route over its days by that evening; behind when more than `team_behind_points` below ([itn025](provenance/itn025_plan_against_execution_2026-12-18.md)) | `itn_locality_progress` (`team_reached_of_plan`, `team_expected_of_plan`, `team_behind`); `itn_team_progress` (`reached_of_plan`, `expected_of_plan`, `behind`) | Columns |
| Village needs attention | In words, a reason that holds for the village itself: left unfinished while its team moved on, done without households, not reached when its team's route is over. Lateness before that is the team's | `itn_locality_progress` (`attention`) | Column |
| Village against plan and list | Nets and people ÷ the village's plan, people per net, listed households served ÷ listed; ratios of one row, never added or averaged. Groups divide sums | `itn_locality_progress` | Columns; Superset metrics for groups |
| Report and running total | Each report's own households, people and nets, its order among the village's counted reports, and the village's running total after it | `itn_visit_fact` | Columns |
| Warehouse pile against need | Per supervisor's pile in a warehouse: planned nets left in its teams' unfinished shares, against its latest book balance plus nets with its teams; below zero, the pile runs short unless nets come in ([itn025](provenance/itn025_plan_against_execution_2026-12-18.md)) | `itn_stock_pile` | Columns; Superset metrics |
| Household measures by level | New households and their share of households, households to check, father and son households, likely and possible duplicate pairs, per share and per team, next to the list measures | `itn_locality_progress`, `itn_team_progress` | Columns; groups divide sums |
| People per net; household size; under-5, pregnant, female shares | sum ÷ sum; distribution of `population` | `itn_household_fact` | Superset metric |
| Late reports; different day | `late_hours`, `different_day` | `itn_visit_fact` | Columns |
| Plausibility flags | listed after this table | `itn_household_fact`, `itn_locality_progress` | Columns |
| Household candidate flags | listed after this table | `itn_household_fact` | Columns, with group keys |
| Duplicate pairs | candidate pairs with their agreement, score, and likely or possible flags | `itn_household_pair` | Rows; counts as Superset metrics |
| Candidate counts | sum of each flag | `itn_household_fact` | Superset metric; logged per refresh |
| Stock received, issued, given; handover gap; team stock | sums and running sums per team and workday, as Stock lines define them | `itn_stock_team_day` | Columns; sums as Superset metrics |
| Supervisor report gaps | reported issued, distributed and remaining against the computed figures | `itn_stock_team_day` | Columns |
| Warehouse book balance and count gap | the latest opening count plus movements since, against the closing count | `itn_stock_warehouse_day` | Columns |

**Plausibility flags:**

- people per net outside the thresholds, per locality; per household, nets that
  differ from the nets rule (half the people rounded down, at least one, and 2
  for 3 people);
- one-person and very large households;
- under-5, pregnant or female share too high or zero;
- zero quantities;
- several households with identical numbers.

**Household candidate checks.** They point officers to rows worth a look; none
is proof, and nothing is removed. Identifiers are used only within ITNS2026,
never across campaigns.

- **How names are compared.** Every name check uses `itn_normalise_name()`:
  short vowels, superscript alef, tatweel and invisible direction marks removed;
  أ إ آ ٱ → ا, ى → ي, ة → ه, ؤ → و, ئ → ي and the Persian-keyboard ی ک → ي ك;
  the standalone hamza dropped; Arabic-Indic digits made Western; punctuation
  made spaces; the particles بن, ابن and بنت dropped; عبد and ابو joined to the
  next part; spaces collapsed. Names then match exactly, or within two letters
  for duplicate pairs (below).
- **Where.** Within one locality. Only two checks look across localities, and
  both require the same team, since a name alone repeats across villages.
- **Which rows.** Counted rows are compared only with counted rows; training
  and test rows (`before_start`) only with each other. A training upload never
  flags a counted row, whose partner the outputs would hide.
- **The flags** (household rows), with their strength measured against the
  past reviews ([itn014](provenance/itn014_household_matching_2026-11-25.md)):
  - the same list entry in two or more rows;
  - the same card number and name in a locality (reviewers' tier 1): strong;
  - the same name, people and nets in a locality (`flag_name_and_counts`):
    strong;
  - the same card number in a locality, whatever the name (tier 2): mostly
    mistyped card numbers, which are typed by hand ([operational
    context](ITN_OPERATIONAL_CONTEXT.md)), so a data-quality flag more than a
    duplicate one;
  - the same name in a locality (tier 3): weak alone, since namesakes are real;
  - the same card number, name and team in another locality (tier 4);
  - a new household whose name matches a listed name in the locality;
  - father–son split candidates, whether the son's household is new or listed,
    with a son registered new shown apart (`flag_family_split_son_new`). Not
    every pre-loaded list had the planners' exclusion pass, and the split rule
    is new in 2026, so the count matters in any campaign (owner, 2026-11-25);
  - nonsense-name candidates;
  - a name used by one team in several localities.
- **Duplicate pairs** (`itn_household_pair`). Record-linkage style:
  - **Candidates:** two counted rows of one locality that share a card number
    or a list entry, or whose names are within two letters (edit distance),
    compared only inside blocks that share the name's first or last part.
  - **Agreement:** name (exact, one letter, two letters, different), card
    (equal, different, missing), people, nets, team, workday, visit and list
    entry.
  - **Who follows a pair:** the officer, supervisor and warehouse of household
    A's team, and of household B's team when they differ (a second row, side
    B), so each side's filters find it (owner, 2026-11-25). Counts count each
    pair once.
  - **Score:** the sum of each agreement's weight, the log2 of how much likelier
    it is among pairs the past reviews took for one household recorded twice
    than among the others (Fellegi–Sunter). The weights and the two thresholds
    are `itn_parameter` rows written by `itn.py calibrate-duplicates`.
  - **Thresholds:** **likely** starts at the lowest score that reaches 90%
    precision on the reviewed past campaigns, **possible** at the lowest that
    reaches 50%. Recalibrate after each phase's review. itn014 holds the
    measurements.

**Thresholds.** Every check compares against a named threshold in
`itn_parameter`. Its value, origin and confirmation are recorded once, in
[inputs/itn_parameter.csv](inputs/itn_parameter.csv):

- nets and people against plan: outside `plan_ratio_low`–`plan_ratio_high`, or
  the wider `plan_ratio_wide_low`–`plan_ratio_wide_high` (the legacy workbook
  bands);
- people per net: outside `people_per_net_low`–`people_per_net_high`, stronger
  outside `people_per_net_strong_low`–`people_per_net_strong_high`;
- very large household: more than `household_size_large` people;
- under-5 and pregnant shares: above `under5_share_high` and
  `pregnant_share_high`;
- no-female and all-female: households of `female_check_min_people` or more;
- identical numbers: households of `identical_min_people` or more, when
  `identical_group_min` or more rows of one visit match;
- village checks (no under-5, no female): shares of
  `village_check_min_households` or more households;
- name reuse: one team's name in two or more localities, in
  `name_reuse_min_rows` or more rows.

## Checks

Checks are queries that return failing rows. Every refresh runs them and logs
the result.

- **Keys:** every key is unique in its relation.
- **Visits:** they equal the active distribution submissions of ITNS2026.
- **Household rows:** they equal the active `householdnames` events whose `_id`
  is in the current `form_data`.
- **Assignments:** every active locality assignment appears once in
  `itn_assignment_context`.
- **Shares:** every plan-carrying assignment, and every assigned locality
  without one, appears once in `itn_locality_progress`.
- **Plan-carrying assignments:** localities with more than one are listed. The
  route's split localities are expected among them.
- **Totals across grains:** nets and people summed from households equal the
  locality sums at campaign, phase and team level.
- **Officer list:** no team has two officers.
- **Go-live:** counted visits on shares whose go-live rule says uploads are
  not open are listed: an early release, or synced rules behind DataRun.
- **Form versions:** active submissions on a template version this contract
  does not map are listed.
- **Statuses:** statuses outside the six known values are listed.
- **List entries:** entries whose locality differs from their visit's locality
  are listed.
- **Plan coverage:** assignments without plan fields are listed.
- **Stock (phase C):** every stock line has a known line type, a quantity and a
  workday; bale lines carry a barcode; ledger lines to or from a team name it.
  Bales received twice, scans that name no bale, returns before the team's
  last day, handover mismatches, team
  stock below zero (on a side that recorded the team's stock), supervisor
  reports that differ from the computed figures, and closing counts that miss
  the book balance are listed.

## As of

Every output shows two times:

- the **newest source time** seen: the newest server save time
  (`created_date`) among ITNS2026 distribution uploads, a held upload counting
  from its release;
- the **refresh finish time.**

Both are read from `itn_refresh_log`. A stalled sync shows as an old source time
next to a recent refresh time.

## Physical surface and refresh

| Object | Kind | One row per |
| --- | --- | --- |
| `itn_submission`, `itn_submission_row`, `itn_submission_value` | views: the one place the source's submissions are read | active submission; repeat row still in it; value still in it |
| `itn_assignment_context` | view | locality assignment |
| `itn_visit_fact` | materialized view, unique index on `submission_uid` | visit |
| `itn_household_fact` | materialized view, unique index on `household_row_id` | household row |
| `itn_team_progress` | materialized view, unique index on `team_uid`. The forecast aggregates per team before any grouping, so it is a relation rather than query-time metrics; refreshed with progress on every run. | field team with a plan share |
| `itn_locality_progress` | materialized view, unique index on `share_key`. As a view it measured slow under concurrent Excel load (B8.0, [itn011](provenance/itn011_itn_work_build_2026-11-24.md)). Every refresh run refreshes it, so dates are compared at refresh time. | route share |
| `itn_list_entry` | materialized view, unique index on `entry_uid`; refreshed after the progress views, whose shares say whether a village is done | household on a campaign village's pre-campaign list |
| `itn_stock_pile` | materialized view, unique index on `warehouse` and `supervisor_team`; refreshed after the progress views | warehouse pile |
| `itn_household_pair` | materialized view, unique index on `pair_key` and `side`; refreshed with the facts | candidate pair of household rows, per follow-up side |
| `itn_visit_fact_v`, `itn_household_fact_v`, `itn_locality_progress_v`, `itn_team_progress_v`, `itn_household_pair_v`, `itn_list_entry_v`, `itn_stock_pile_v` | views over the materialized views, so Excel's Power Query reaches them by navigation and its filters run in the database | as their materialized views |
| `itn_parameter`, `itn_officer_team`, `itn_column_description`, `itn_past_locality` | tables, tracked inputs | parameter; team; output column; past campaign, phase and locality |
| `itn_list_household` (A8) | table: the baseline of the 2026 household lists, loaded only by `itn.py load-baseline` from the drive ([itn020](provenance/itn020_household_list_baseline_2026-11-26.md)). It holds household names. | route edition, history and history row |
| `itn_locality_lineage` (D3) | view: past campaigns and 2026 alike, the plan, the households recorded and kept, the 2026 baseline grouped by route locality (2026 rows) or past locality (past rows), DataRun's list, and how the locality stands against the route | campaign, phase and locality |
| `itn_column_text` | view: each output column's label and description, thresholds filled in; published as column comments | output column |
| `itn_distribution_day` | view | phase and distribution day |
| `itn_refresh_log` | table | refresh run |
| `itn_fact_check` | view: the fact checks, read by the build check and by the refresh | check |
| `itn_refresh()` | procedure: the observation refresh | — |
| `itn_normalise_name()` | function, ported once from the validation scripts | — |
| `itn_stock_movement_fact` (phase C) | materialized view, unique index on `line_id`: holder (team or warehouse), team, other party, line type, nets (a bale is 50 nets) and signed nets | movement or count line |
| `itn_stock_team_day`, `itn_stock_warehouse_day`, `itn_stock_transfer` (phase C) | materialized views, unique on their keys. Each side of a stock comparison is summed to the same grain before it is set beside the other, so they are relations rather than query-time metrics; refreshed with the facts | team stock day; warehouse pile day; ledger line with another party |

**Not built:**

- views per question;
- roll-up or team-by-day tables, other than the stock days above;
- candidate tables;
- Excel-only views;
- copied plan tables.

**The observation refresh** (`itn_refresh()`) runs after each source sync. It:

1. takes an advisory lock, so overlapping runs skip; without `force`, it ends early when no source row is newer
   than the last refresh, or while a sync from the last 10 minutes may still be landing;
2. refreshes the materialized views concurrently, so readers keep the previous
   data until it finishes;
3. runs the checks;
4. writes the log row: source time, finish time, check results and candidate
   counts.

A failed integrity check rolls the refresh back, so the previous data stays
readable, and marks the run as failed. Quality checks are logged and never block.
A sync that recreates a source table drops the views built on it; the scheduled run rebuilds any missing relation
from the deployed build files before it refreshes ([operations](operations/README.md)).

**The input refresh** runs when a tracked input file changes. It reloads the
tracked inputs, checks them, publishes the column texts, then runs the
observation refresh.

**Stock lines** (phase C):

- **Direction.** Lines that bring nets to their holder add: the team's
  `receive`, the warehouse's `IN`. Lines that take nets away subtract: `return`,
  `OUT`.
- **Counts.** `opening` and `closing` are stock counts, kept apart from
  movements. The warehouse balance check is opening + IN − OUT against closing.
- **One handover, two sides.** A warehouse `OUT` to a team and that team's
  `receive` describe the same handover from two sides. They are compared, never
  added together.
- **Issues and returns.** A team draws on one issue until it runs out, then
  is issued another; a team far from its warehouse may be issued its whole
  target on day 1. Nets come back to the warehouse on the team's last day, not
  daily; an earlier return is a possible exception, listed for a look (owner,
  2026-11-25).
- **Team days** (`itn_stock_team_day`). Per field team and workday:
  - the team side: nets received and returned (its receipts); the warehouse
    side: nets issued to the team (`OUT`) and taken back from it (`IN`);
  - the handover gap: received − issued, when both sides recorded the day;
  - nets given: the team's own counted household rows that day;
  - running stock with the team by each side: received − returned − given,
    and issued − taken back − given, through the day; below zero is a lead.
- **Supervisor matching** (`pBLU5LcKCVF`). Its figures sit beside the team day
  they describe; the latest report per team and workday counts. As Dec 2024
  used them ([itn015](provenance/itn015_past_stock_records_2026-11-25.md)), reported issued is set against the warehouse's issue,
  distributed against nets given, and remaining by records against the stock
  by issue; the counted remaining is set against the remaining by records.
- **Warehouse days** (`itn_stock_warehouse_day`). Per supervisor's pile and
  workday: opening, `IN` and `OUT` (from or to teams and other parties) and
  closing. The book balance is the latest opening count plus the movements
  since; a closing count is set against it, and an opening count against the
  previous closing.
- **Other parties.** The ledger's team list offers the supervisor's own teams,
  so a transfer from or to another warehouse, and outside replenishment, is
  an `IN` or `OUT` with `from_to` = other and typed details. It counts in the
  pile's balance. An `OUT` to other at one pile and an `IN` from other at
  another, with equal nets in the same phase at most a day apart, pair as a
  transfer between the campaign's warehouses (`itn_stock_transfer`), each line
  taking its closest partner; pairing uses the numbers, since names are typed.
  What stays unpaired is a flow with the outside, such as replenishment from a
  main warehouse, or a counterpart that was not recorded.
- **Which lines count.** Stock lines carry the distribution workday they are
  for, so no date marks them as training; only submissions the owner declares
  as tests are left out.
- **Gaps are leads.** Either side of a gap can be the wrong one; none is
  corrected or removed.
- **Bales.** A bale is named by its GS1 code: its SSCC, or its product code with
  a serial. A bale received twice is listed: a re-scan, a re-sent form, or a
  mislabelled bale. A scan of product and batch alone names no
  single bale and is listed too ([itn015](provenance/itn015_past_stock_records_2026-11-25.md)).

The build scripts install or migrate objects. Refreshes never drop or recreate a
relation that Superset or Excel reads, and replacing a view keeps its column
names, order and types.

## Vague points, with how they are framed

Each point is settled enough to build on. Each has one place to change if
operations settle it differently.

- **Cover between teams.** Recorded as it happens; see the observed rules. The
  owner proposes that operations add an assignment for the helper team and that
  the planned team reports REASSIGNED. Analytics relies on two parts of it:
  - the helper's assignment carries no plan values, so the plan counts once;
  - each team submits only the households it served.

  Whether, when or how REASSIGNED is reported changes no number.
- **Expected end of multi-day localities.** Derived from the route's spacing
  until operations supply planned days, because the route is the plan the
  operation room follows. Days at past pace are shown beside it, so a
  locality or team planned too short shows before it overruns.
- **Households outside the route.** DataRun shows a team only its assigned
  localities, so such households arrive in one of two ways:
  - under an assignment added without plan values, which appears as a locality
    without a plan;
  - under a nearby assigned locality, which shows only as a high ratio against
    plan or list.

  Every earlier campaign had them: Dec 2024 had 42 to 158 non-target localities
  per phase, and 2021–22 had placeholder codes.
- **Form changes during the campaign.** Field paths and codes are fixed per
  version. Uploads on any version count, read by canonical field path; the
  form-version check lists uploads on a version this contract has not mapped,
  so it is reviewed and mapped here.

## Open items, with defaults

| Item | Default |
| --- | --- |
| Nets per household in 2026 | Half the people rounded down, at least one, and 2 for 3 people: the planners' 2026 target list ([itn024](provenance/itn024_household_metrics_questions_2026-12-15.md#L26)) |
| Scope of the card-number check | Within a locality (reviewers' tiers) |
| "Children" fields | Reported as recorded |
| Name matching | `itn_normalise_name()` as Household candidate checks describe it, exact or within two letters for duplicate pairs |
| Officer split | By supervisor until the operation room types officer codes into the supervisor list |
| Thresholds | The legacy values above |
| Phases 2 and 3 dates | A `phase_start` row each when known, or an area go-live rule in DataRun; until then planned days only |
