# ITN 2026 analytics roadmap

This roadmap sequences the analytics work for the ITN 2026 campaign (`ITNS2026`,
activity `xuWrotiHywD`). It covers what to build, in what order, what each piece
depends on, and how to know it is done. It covers analytics only: dashboards,
live Excel reports, presentations and the tools behind them.

- **Who it is for:** agents building ITN analytics in this repository, and the
  activity owner reviewing scope.
- **How it relates to other documents:** durable rules belong in the activity
  contract (deliverable A2), not here. Measured progress goes into dated
  checkpoints under [provenance/](provenance/). When a deliverable is done,
  update this file in place; do not append to it.
- **Sources of the needs:** the question catalogue and operation-room needs in
  [itn001](provenance/itn001_orientation_checkpoint_2026-11-18.md) (sections 5,
  7 and 8), the open questions in
  [itn002](provenance/itn002_planning_documents_vs_datarun_2026-11-19.md), and
  [ITN_OPERATIONAL_CONTEXT](ITN_OPERATIONAL_CONTEXT.md).

## Problem statement

The campaign runs in three phases across about 13,860 localities and 604 teams;
these are the counts documented on 2026-11-19, and A1 re-measures them. The
operation room has to see while teams are still in the field:

- which localities are left behind;
- which teams are falling behind;
- where quantities are off plan;
- which household records look doubtful.

In earlier campaigns this depended on hand-built Excel workbooks whose
highlight rules broke (`#REF!`). Problems such as nonsense names surfaced only
after the campaign. No ITN contract, SQL, dashboard or report exists yet.
Production configuration (teams, templates, assignments) is now synced, so the
foundations can be built and rehearsed before the first real submissions.

## Goals

1. **Same-day visibility.** Every synced distribution report appears in the
   operation room's views within 30 minutes of its sync, at every level from
   household to campaign.
2. **Action during the campaign.** On every distribution day, each operation-room
   officer gets their list of:
   - localities not started or behind plan;
   - teams off pace;
   - household candidates (duplicates, doubtful names, split families).
3. **Numbers people can trust.** Every figure reconciles to active DataRun rows
   and to the plan, keeps its lineage, and shows the time it reflects.
4. **One source behind every output.** Superset dashboards, Excel workbooks and
   presentations read the same `itn_work` relations, so they agree with each
   other.
5. **Ready before phase 1 day 1,** rehearsed on synthetic and staging data first.

## Non-goals

- **No production changes or migration.**
  - No writes to DataRun or its synced `public` tables: no form, assignment,
    team, user or data changes, and no imports.
  - The legacy household migration package is paused.
  - Operations own DataRun; analytics follows it.
- **No formal triage categories or rules.** The owner does not want issues
  sorted into categories. Reports show measures and candidates, and the
  operation room decides what needs action now and what waits for the review
  pass.
- **No automatic corrections.** Duplicate and name checks list candidates.
  Nothing is removed or edited by analytics.
- **No real-time streaming.** "Live" means as of the last sync plus the refresh
  cycle (goal 1).
- **No write-back from Excel.** The review workbook's import path stays future
  work in `upstream/data_submission_review/`.
- **No platform bug fixes.** Mobile and server issues, such as the Expired
  option offered on the progress field, go to the platform agents.

## Users and user stories

Ordered by priority within each persona.

### Operation-room officer

Follows a group of teams; the split changes every campaign.

- As an officer, I want the localities of my teams that have no report on their
  planned day, so that I can call the team or its supervisor the same day.
- As an officer, I want each team's pace in localities, households and nets, so
  that I can see who will not finish in six days, whatever the size of their
  villages.
- As an officer, I want household candidates for my teams (the same household
  served twice, a repeated card number, a new name that is already on the list,
  doubtful names), so that I can ask the team to check before it leaves the area.
- As an officer, I want my Excel workbook to refresh by itself with the same
  highlights each time, so that I work from current data without rebuilding
  formulas.

### Operation-room head

- As the head, I want a phase overview by governorate, district, warehouse,
  supervisor and team, so that I can move attention to where coverage lags.
- As the head, I want a short daily briefing in Arabic and English, so that I can
  report progress without assembling numbers by hand.

### Reviewer

Works the post-campaign review pass.

- As a reviewer, I want every flagged visit and household with its source
  lineage, so that I can review them in Excel after the phase.

### Activity owner and programme management

- As the owner, I want plan against achieved, coverage and a quality summary per
  phase and for the campaign, so that I can report results and trust them.
- As the owner, I want to see before day 1 where the household lists are thin or
  repeated, so that names can be fixed before teams depend on them.

### Analytics agent

Builds the analytics.

- As an agent, I want one contract that fixes grains, statuses and metric
  definitions, so that every output computes the same numbers.
- As an agent, I want a rehearsal dataset with known answers, so that I can
  prove each view before real data arrives.

### Edge cases the stories must survive

- **Repeat visits.** A locality can have several reports: IN_PROGRESS then DONE,
  or a later visit arriving as a new submission. On 2026-11-19 teams could not
  edit a submission after sync; A1 re-checks this.
- **Other statuses.** Localities can be REASSIGNED to another team, MERGED,
  CANCELLED with a reason, or RESCHEDULED.
- **Timing.** Uploads can be late, workdays can differ from the plan, and phone
  clocks can be wrong.
- **Deletions and edits.** Submissions can be deleted. Household rows removed by
  an edit stay in `events` and `tall_canonical`, so they must be filtered out.
- **Households.** Some are picked from the list, others are added new.
- **Missing plan data.** Localities can have no names yet, and plan quantities
  can be missing.
- **Teams.** One team works in two governorates, some teams span districts, and
  some teams have fewer than six planned days.

## Guardrails for every deliverable

- **Authority.**
  - Follow [upstream/README.md](../../upstream/README.md): the platform source
    contract and the reference layering contract come first, then the ITN
    contract (A2), then this roadmap.
  - Contracts beat checkpoints.
- **Source path.**
  - Build metadata first, then values: `canonical_element` and template
    versions, then active rows of `tall_canonical`, `events` and
    `data_submission`, filtered by the platform contract.
  - Never use pivots as a source.
  - A household's reference uid arrives in `tall_canonical.value_text`.
- **Where objects live.**
  - Analytics objects go only in the `itn_work` schema, built from repository
    SQL so they can be replayed.
  - Profile with read-only queries.
  - The local mirror is a disposable lab. Do not refresh it or check its
    freshness unless asked.
- **Identifiers.** House code, coupon number and `house_uuid` belong to one
  campaign and never link campaigns ([operational context](ITN_OPERATIONAL_CONTEXT.md)).
  In 2026 a household is its `reference_entry` uid within ITNS2026.
- **Personal data.**
  - Household names appear only where the operation room needs them, behind
    agreed access.
  - Never put names in presentations or repository documents. Staff names and
    phone numbers are not analytics inputs.
- **Superset.**
  - Follow [superset-lab/START_HERE.md](../../superset-lab/START_HERE.md), the
    MCP playbook and the dataset metadata workflow.
  - Preview before saving.
  - Dashboards stay unpublished until the owner decides, and are user-managed
    after creation (as with the dengue dashboard).
- **Process.** Measure before asserting, record facts in dated checkpoints, and
  keep side notes in a parked list, not in scope.

## Roadmap

Priority: **P0** must be ready before phase 1 day 1, **P1** follows during or
between phases, and **P2** is later. Thresholds in square brackets are proposed
defaults for the owner to confirm (see the open questions).

### Phase A: foundations (start now)

| ID | Deliverable | Priority | Depends on | Acceptance criteria |
| --- | --- | --- | --- | --- |
| A1 | **Synced configuration profile.** Replayable read-only SQL `scripts/00_profile_itns2026_topology.sql` that follows the [topology playbook](../../upstream/ACTIVITY_OPERATIONAL_TOPOLOGY_DISCOVERY_PLAYBOOK.md), plus a dated checkpoint | P0 | Database access | The checkpoint gives, as of the sync: field and supervisor teams; team–user and supervisor–team links; warehouse assignments; templates, versions and the fields in use; assignments by phase, governorate and planned day, with plan-quantity coverage in `properties_map` and `allocated_resources`; reference entries per governorate and locality; activity dates; any submissions, test or real. Every difference from itn002 is listed. |
| A2 | **ITN operational analytics contract**, `ITN_OPERATIONAL_ANALYTICS_CONTRACT.md`, modelled on the [dengue contract](../dengue%20campaign/DENGUE_OPERATIONAL_ANALYTICS_CONTRACT.md) | P0 | A1 | It fixes: the source path; template selectors by canonical path; the calendar; the plan surface; the observed surface; the metric catalogue; the refresh paths; and open items with their defaults. Details are listed after this table. The owner has reviewed it. |
| A3 | **Plan surface**, `itn_work.itn_target_plan`: one row per locality with phase, governorate, district, subdistrict, warehouse, supervisor number, team (DataRun uid and route number), planned day, people, nets and houses | P0 | A1, A2 | Taken from `assignment.properties_map` where populated, otherwise from the latest route edition as a tracked input. The loader can be re-run safely. The check confirms every active assignment has exactly one plan row or appears on an "unplanned" list. Totals per phase and governorate reconcile to the route, and to the technical plans within the differences documented in itn002. |
| A4 | **Atomic facts:** `itn_work.itn_visit_fact` (one row per active distribution submission) and `itn_work.itn_household_fact` (one row per active household row). Regular views supply team, supervisor, warehouse, assignment and reference context. | P0 | A2 | Visits equal the active ITNS2026 distribution submissions exactly. Household rows equal the active household-repeat events minus the rows a later edit removed, under the rule written in A2. Every row carries the lineage columns the platform contract requires. Both facts pass on the 13 staging fixtures (every status) and on A5. |
| A5 | **Rehearsal dataset:** a generator that writes contract-shaped rows (`data_submission`, `events`, `tall_canonical`) for ITNS2026 into a scratch schema on the local mirror, never into production or staging. Scope and checks are listed after this table. | P0 | A1, A2 | Every case listed below is covered. Every A2 metric has at least one case with a known answer, and a check script compares outputs with the expected answers. |
| A6 | **Refresh paths and schedule.** The observation refresh refreshes the facts concurrently, runs the checks and records an "as of" row. The reference refresh reloads plan, org units, reference entries and the officer list (B6). | P0 | A4 | No refresh drops or recreates a relation that Superset or Excel reads. A failed refresh leaves the previous data in place and is logged. Refreshes are scheduled after each source sync on campaign days. A refresh finishes within [5] minutes at full campaign volume, measured on A5 scaled up. |
| A7 | **Household list health** (before the campaign): per locality, names on the list against planned houses; localities without names; repeated names after Arabic letter normalisation; names on units that are not 2026 assignments | P0 | A1, A3 | Delivered as an Excel table and a short summary for the owner. Re-run when the Al Hudaydah and Taizz names are loaded. |

**What A2 must fix:**

- **Source path:** as in the guardrails.
- **Template selectors:** by canonical path, for the distribution form and any
  stock or supervision forms that A1 finds.
- **Calendar:**
  - The date of a planned day is `activity.start_date` plus the planned day
    minus 1, once the start date is set. Until then, work in planned days.
  - The phase follows from the district.
- **Plan surface:** what A3 holds.
- **Observed surface:**
  - The visit and household grains.
  - The rule for which report sets a locality's current state.
  - Multi-day localities.
  - The filter for rows removed by edits.
  - The reference uid, taken from `value_text`.
- **Metric catalogue:** numerator, denominator, grain, time window and levels
  for every itn001 section 8 question the owner keeps. Pace is reported in
  localities, households and nets side by side, without choosing one unit.
- **Refresh paths:** the two refresh paths in A6.
- **Open items:** each with its default.

**What the A5 rehearsal dataset covers:**

- every status and reason;
- multi-day localities;
- reassigned and merged localities;
- late uploads;
- wrong workdays;
- edits that remove household rows;
- each duplicate tier;
- listed and new households;
- an outlier for each plausibility measure;
- teams ahead of and behind plan.

### Phase B: campaign-day operations (ready by phase 1 day 1)

| ID | Deliverable | Priority | Depends on | Acceptance criteria |
| --- | --- | --- | --- | --- |
| B1 | **Locality progress** | P0 | A3, A4 | Every active assignment appears once, with its current state from the A2 rule, including "no report yet". Rules and roll-ups are listed after this table. Counts reconcile to the visit fact. |
| B2 | **Quantities against plan:** nets, people and households (picked from the list or added new) against plan; remaining need for localities not done | P0 | A3, A4 | Covers every level from locality to campaign. Ratio thresholds are stored parameters [90–105% and 80–120%, as in legacy workbooks], not code. Totals reconcile to the facts and the plan. |
| B3 | **Team pace and forecast:** per team per day, localities, households and nets done; days needed at the current pace against days left | P0 | A3, A4 | All three units are shown side by side. Teams that will not finish are flagged by each unit separately. It handles teams with fewer than six planned days, and localities worked over several days. |
| B4 | **Plausibility measures:** people per net; household size spread (share of one-person and very large households); under-5, pregnant and female shares; zero quantities; rows with identical numbers | P1 | A4 | Measured by household, locality, team and day. Thresholds are parameters [people per net 1.8–2.3, stronger below 1.5 or above 3, as in legacy workbooks]. Every flagged row links to its submission. |
| B5 | **Household candidates** (lists only, never removals) | P0 | A4, A7 | The six checks are listed after this table. Identifiers are used only within ITNS2026. Every candidate carries submission, row id, team, locality and day. |
| B6 | **Officer list:** a small list kept by the operation room mapping teams, supervisors or warehouses to officers. It is loaded through the reference refresh. | P0 | A6 | Teams not on the list are listed. Until the operation room provides it, grouping falls back to supervisor links from DataRun. |
| B7 | **Superset operations dashboard:** the four views listed after this table | P0 | B1–B3, B5, B6, A6 | Datasets come from tracked SQL, with column descriptions and metrics. The specification and saved-asset registry live under `activities/itn/dashboards/`. The other conditions are listed after this table. |
| B8 | **Live Excel workbooks:** an officer follow-up workbook (localities needing attention, teams by day, household candidates) and a phase overview, each filtered by officer through B6 | P0 | B1–B3, B5, B6, A6, B8.0 | The conditions are listed after this table. |
| B8.0 | **Excel delivery spike:** choose how workbooks stay live | P0 | Network and credential answers (Q10, Q12) | A one-page decision with a working sample workbook, tested on an operation-room machine. Default: Excel Power Query reading `itn_work` views through a read-only database login, refreshing on open and every [10] minutes. Fallback where direct database access is impossible: a workbook regenerated after each observation refresh into a shared folder. |
| B9 | **Daily briefing deck,** in Arabic and English, a few slides: coverage, behind plan, pace, quantities and candidate counts | P1 | B1–B3, B5 | It is built from the same views by a tracked script or template and reproduced on demand. It contains no household names and shows its "as of" time. Every number matches the dashboard. |

**B1 rules and roll-ups:**

- **Behind plan:** the planned day's date has passed and the locality is not
  done. Until `start_date` is set, compare the planned day with the reported
  workday.
- **Kept apart:**
  - a locality reported but not done, and a locality with no report;
  - an IN_PROGRESS report with no later report from the same team ("left
    behind");
  - late reports, in hours from entry finished to server receipt;
  - work done on a different day than planned.
- **Roll-ups:** team, supervisor, warehouse, district, governorate and phase.

**B5 checks:**

- the same reference entry in two or more household rows, across submissions,
  teams or days;
- the reviewers' duplicate tiers within ITNS2026 (operational context);
- a new name that matches a listed name in the same locality;
- the share of new households per locality and team;
- father–son split candidates;
- nonsense-name candidates.

**B7 views:**

- campaign and phase overview;
- team and supervisor drill-down;
- locality list;
- household candidates, restricted to the agreed roles.

**B7 conditions:**

- **Filters:** native filters for phase, governorate, district, warehouse,
  supervisor, team, planned day and officer, with Arabic and English labels.
- **Consistency:** totals match the B1–B5 views, and the "as of" time is visible.
- **Publication:** the dashboard is unpublished until the owner approves, and
  user-managed after creation.

**B8 conditions:**

- Conditional formatting comes from the A2 parameters. It survives refresh, and
  rows being added or removed.
- No formula reference breaks.
- Arabic reads right to left.
- The "as of" time is visible.
- Each user has their own read-only credentials, limited to the views the
  workbook uses.

### Phase C: stock and supervision (once the forms are configured and used)

| ID | Deliverable | Priority | Depends on | Acceptance criteria |
| --- | --- | --- | --- | --- |
| C1 | **Team stock balance by day:** received − given − returned, against household nets | P1 | A1 shows the team movement form in use; A2 extended | Per team and day, the balance is listed against household nets, with gaps flagged. It reconciles to the movement facts. |
| C2 | **Warehouse balance:** opening stock, issues, returns, transfers, physical counts, and stock still with teams | P1 | A1 shows the warehouse forms in use | Per warehouse, book balance against count, with "missing" stock listed. |
| C3 | **Supervisor reports:** what supervisors report, set against team facts | P2 | A1 shows the supervisor forms in use | Each supervisor figure has its team-fact counterpart, and differences are listed. |

### Phase D: after each phase and after the campaign

| ID | Deliverable | Priority | Depends on | Acceptance criteria |
| --- | --- | --- | --- | --- |
| D1 | **Review pass support:** a per-phase review workbook (export via [data_submission_review](../../upstream/data_submission_review/README.md)) plus the B4 and B5 candidates | P1 | B4, B5 | Every flagged row is in the workbook with its lineage. There is no write-back. |
| D2 | **Phase and campaign reports:** a bilingual deck and a dashboard page covering plan against achieved, coverage and a quality summary | P1 | B1–B5 | Delivered within [7] days of each phase's end and [14] days of the campaign's. Numbers match the views. |
| D3 | **Exclusion impact:** per locality, households and people before and after the planners' exclusions, by reason | P1 | A3, the owner-held planning files | The localities with the largest cuts are listed, with their totals. |
| D4 | **Historical context:** the validated legacy household histories (itn004–itn008) published as analytics tables | P2 | Owner go-ahead | Comparisons are by locality code and aggregate only, never by household key across campaigns. |

### Critical path

```text
A1 profile -> A2 contract (owner review) -> A3 plan, A4 facts, A5 rehearsal (in parallel) -> A6 refresh
          -> B1-B3, B5 -> B7 dashboard, B8 Excel (after the B8.0 spike), B6 officer list
          -> training-day dry run -> phase 1 day 1
A7 list health runs beside A3-A6, and again when the remaining names load.
```

**Definition of done for P0:** in the training-day dry run, real test
submissions reach the dashboard and the Excel workbooks within the latency
target, and every check passes.

## Success metrics

The targets are proposals for the owner to confirm.

| Kind | Metric | Target | How measured |
| --- | --- | --- | --- |
| Leading | Time from a source sync to visibility in the dashboard and Excel | ≤ 30 minutes; stretch ≤ 15 | The A6 "as of" record against the latest source change |
| Leading | Refreshes that pass every check | 100% on campaign days | Refresh log |
| Leading | Officers working from their workbook | Every officer on at least 5 of the 6 distribution days | Database connection log for the read-only logins, or the operation room's confirmation |
| Leading | Localities with no report on their planned day that get a report or a status by the next day | Measured from day 1; target set after phase 1 | Visit fact |
| Lagging | Household problems found during the campaign rather than in the review pass | Most of them, which reverses the legacy pattern | When each candidate was listed (B5) against the review pass (D1) |
| Lagging | Reports delivered on time | Phase report ≤ 7 days, campaign report ≤ 14 days after the end | Delivery dates |
| Lagging | Reconciliation accepted without manual rework | Owner sign-off on each phase report | D2 sign-off |

## Open questions

Each question carries a default, so none of them blocks Phase A.

| ID | Question | Who answers | Blocking? | Default until answered |
| --- | --- | --- | --- | --- |
| Q1 | Where do plan quantities live: `properties_map` or the route file? | Owner | No | The latest route edition as a tracked input, switching to `properties_map` when it is populated |
| Q2 | When is day 1? | Owner, through DataRun | No | Planned days until `activity.start_date` is set |
| Q3 | Which stock, supervision and warehouse forms does ITNS2026 use? | Owner | Blocks Phase C only | A1 reports what is configured |
| Q4 | Is the 2026 nets-per-household rule one net per two people, rounded down, minimum one? | Owner | No | The observed rule (itn002) |
| Q5 | Are coupon serials unique across the campaign, or only within a team's booklet? | Owner | No | Check repeats within a locality (the reviewers' tiers) |
| Q6 | Do the "children" fields mean under 5? | Owner | No | Report them as recorded |
| Q7 | How strict should name matching be? | Owner, operation room | No | The Arabic normalisation already used in the validations |
| Q8 | How does the operation room split teams this campaign? | Operation room | No | By supervisor, from DataRun links |
| Q9 | Which thresholds should drive highlights? | Operation room, owner | No | The legacy values shown in square brackets |
| Q10 | Can operation-room machines reach the analytics database, and from which network? | Engineering, IT | Blocks the B8.0 choice | The fallback: a regenerated workbook in a shared folder |
| Q11 | How often are ITNS2026 tables synced to `datarun_meta` during the campaign? | Engineering | No | It sets the latency target |
| Q12 | Who may see household names in Superset and Excel? | Owner, engineering | Blocks releasing B5, B7 and B8 to users | Only the operation room |
| Q13 | What format should presentations take: PowerPoint, PDF or a dashboard slideshow? | Owner | No | PowerPoint and PDF, bilingual |

## Timeline considerations

- **Hard date.** Phase 1's training day brings the first real submissions, and
  its date is not set yet (Q2). Every P0 item must pass before phase 1 day 1,
  and the training day serves as the live dry run.
- **Phase rhythm.** Phases run in sequence. Each has six distribution days plus
  training, coordination and travel days, and the time between phases is the
  window for P1 items and fixes.
- **External dependencies.**
  - database access (the remote analytics database can be unreachable without
    VPN);
  - the Airbyte sync cadence;
  - the operation room's officer list and thresholds;
  - the owner's review of A2;
  - the forms going live for Phase C.
- **No effort estimates.** The sequence and the acceptance criteria are the plan.
