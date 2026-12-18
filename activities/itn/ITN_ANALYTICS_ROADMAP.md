# ITN 2026 analytics roadmap

This roadmap sequences the analytics work for the ITN 2026 campaign (`ITNS2026`,
activity `xuWrotiHywD`). It covers what to build, in what order, what each piece
depends on, and how to know it is done. It covers analytics only: dashboards,
live Excel reports, presentations and the tools behind them.

**Status, 2026-12-14.** The base (phases A to C) is built and passed a full run on past campaigns' data
([itn021](provenance/itn021_readiness_run_2026-12-14.md)). No real submission has been counted yet, and the start date
is not known. Neither holds the work: the [current work](#current-work) below is designed, built and judged on past
campaigns, and each phase starts itself from its first counted upload.

- **Who it is for:** agents building ITN analytics in this repository, and the
  activity owner reviewing scope.
- **How it relates to other documents:** durable rules belong in the activity
  contract (A2), not here. Measured progress goes into dated checkpoints under
  [provenance/](provenance/). When a deliverable is done, update this file in
  place; do not append to it.
- **Sources of the needs:**
  - the question catalogue and operation-room needs in [itn001](provenance/itn001_orientation_checkpoint_2026-11-18.md), sections 5, 7 and 8;
  - the open questions in [itn002](provenance/itn002_planning_documents_vs_datarun_2026-11-19.md);
  - [ITN_OPERATIONAL_CONTEXT](ITN_OPERATIONAL_CONTEXT.md);
  - the owner's design principles below.

## Problem statement

The campaign runs in three phases across thousands of locality assignments,
hundreds of field teams and their supervisor teams and warehouses
([itn009](provenance/itn009_itns2026_synced_configuration_2026-11-24.md) counts
them). The operation room has to see while teams are still in the field:

- which localities are left behind;
- which teams are falling behind;
- where quantities are off plan;
- which household records look doubtful.

**The legacy way.** An ETL tool (Pentaho) loaded wide tables into a local
database, and Excel workbooks connected to it were refreshed by hand; before
that, Kobo exports were pasted into raw sheets. The highlight rules broke
(`#REF!`), and problems such as nonsense names surfaced only after the campaign.

**What is ready.** Production configuration is synced:

- the plan inputs (`phase`, `itns`, `population`) in `assignment.properties_map`;
- the supervisor links;
- the stock and supervision forms;
- household names for all four governorates.

The analytics built on it are listed in the roadmap tables below.

## Goals

1. **Same-day visibility.** Every synced distribution report appears in the
   dashboard and the Excel workbooks within 30 minutes of its sync, at every
   level from household to campaign.
2. **Action during the campaign.** On every distribution day, each operation-room
   officer gets their list of:
   - localities not started or behind plan;
   - teams off pace;
   - household candidates (repeats, doubtful names, split families).
3. **Numbers people can trust.** Every figure reconciles to active DataRun rows
   and to the plan, keeps its lineage, and shows the time it reflects.
4. **One source behind every output.** Superset, Excel and presentations read the
   same few `itn_work` relations, so they agree.
5. **Rehearsed before real data,** on synthetic and staging data, so the first
   real submissions only confirm what was already tested.

## Design principles

These are the owner's principles. Each is supported by standard practice; the
caveat under each is the point that matters most when applying it.

1. **The lowest level where a value makes sense is its source of truth:**
   - the household row for people, nets, card number and list entry;
   - the visit for status, workday and timings;
   - the assignment for the plan and the locality's current state.

   Higher levels are summed when asked, not stored
   ([Kimball, grain](https://www.kimballgroup.com/data-warehouse-business-intelligence-resources/kimball-techniques/dimensional-modeling-techniques/grain/)).
   *Caveat:* ratios, current status and distinct counts do not add up. Rebuild
   them at each level: divide sums, and keep one status per locality
   ([Kimball, additive facts](https://www.kimballgroup.com/data-warehouse-business-intelligence-resources/kimball-techniques/dimensional-modeling-techniques/additive-semi-additive-non-additive-fact/)).
2. **Few, wide tables, and nothing stored that a sibling can compute.**
   - Checks are columns on the rows they judge.
   - Roll-ups are metrics, not tables.
   - Start with views, and materialize only what is measured to be slow
     ([dbt, marts](https://docs.getdbt.com/best-practices/how-we-structure/4-marts)).

   *Caveat (fan-out):* a row may carry labels from a coarser level (district,
   team, visit status) but never its measures. Planned nets copied onto
   household rows get counted again by every sum
   ([Looker, symmetric aggregates](https://docs.cloud.google.com/looker/docs/best-practices/understanding-symmetric-aggregates)).
3. **Traceable and drillable.**
   - Every figure opens to its source rows: submission, row id, team, locality
     and day.
   - It can be filtered at every level.
   - It can be exported to its lowest meaningful level
     ([Kimball, degenerate dimension](https://www.kimballgroup.com/data-warehouse-business-intelligence-resources/kimball-techniques/dimensional-modeling-techniques/degenerate-dimension/)).

   *Caveat:* Superset's Drill to Detail returns only rows of the chart's own
   dataset, so household charts must be built on the household dataset. Bulk
   exports go through Excel or SQL, because Superset caps chart rows
   ([drill to detail](https://preset.io/blog/drill-down-and-drill-by/)).
4. **Inputs enter through thin interfaces.** Phase, target nets, target
   population, phase dates and the officer split each enter through one small
   relation. Its source can be replaced behind it without changing anything
   downstream
   ([dbt, staging](https://docs.getdbt.com/best-practices/how-we-structure/2-staging),
   [seeds](https://docs.getdbt.com/docs/build/seeds)).
   *Caveat:* the interface must keep a fixed key, column names and types
   ([PostgreSQL, CREATE VIEW](https://www.postgresql.org/docs/current/sql-createview.html)),
   and it must record its source. A change of source is one reconciled switch.
5. **Simple, readable, and not blocked by design.**
   - A person can read the object list below and know what each object holds.
   - One command refreshes everything.
   - No logic is hidden in spreadsheets.
   - Excel connects directly, as in the legacy setup, with proper settings.
   - There are no access restrictions for now.

   *Caveat:* even unrestricted, the database login is read-only. Saved
   workbooks hold household names, so the files stay within the operation room.

**Modelling rules** (grain and key per object, measures only at their grain,
ratios as sum ÷ sum, shared filter-column names, one home per metric) are fixed
in the [ITN analytics contract](ITN_OPERATIONAL_ANALYTICS_CONTRACT.md#grains-and-keys).

## The analytics surface

The whole of `itn_work` is a handful of relations, defined in the contract's
[physical surface](ITN_OPERATIONAL_ANALYTICS_CONTRACT.md#physical-surface-and-refresh):

- one input-interface view (`itn_assignment_context`);
- two materialized facts, at the visit and household grains;
- one locality progress view;
- two tracked inputs (parameters and the officer list);
- a refresh log;
- one name-normalisation function;
- a stock movement fact in phase C.

Roll-ups, ratios, pace and candidate counts are computed at query time in
Superset and Excel, and checks are flag columns. No view is built per question,
and nothing is stored that a sibling relation can compute.

## Non-goals

- **No production changes or migration.**
  - No writes to DataRun or its synced `public` tables: no form, assignment,
    team, user or data changes, and no imports.
  - A8 prepares the 2026 household lists. The data-run-api agent loads them
    into DataRun (owner, 2026-11-26).
  - The legacy household migration package is paused. Analytics follows
    DataRun.
- **No formal triage categories or rules.** Reports show measures and
  candidates, and the operation room decides what needs action now and what
  waits for the review pass.
- **No automatic corrections.** Checks flag; nothing is removed or edited.
- **No real-time streaming.** "Live" means as of the last sync plus the refresh
  cycle.
- **No write-back from Excel.** The review workbook's import path stays future
  work in [`upstream/data_submission_review/`](../../upstream/data_submission_review/).
- **No platform bug fixes.** Mobile and server issues go to the platform agents.

## Users and user stories

Ordered by priority within each persona.

### Operation-room officer

Follows a group of teams; the split changes every campaign.

- As an officer, I want the localities of my teams that have no report on their
  planned day, so that I can call the team or its supervisor the same day.
- As an officer, I want each team's pace in localities, households and nets, so
  that I can see who will not finish in six days, whatever the size of their
  villages.
- As an officer, I want household candidates for my teams (a list entry served
  twice, a repeated card number, a new name already on the list), so that the
  team can check before it leaves the area.
- As an officer, I want my Excel workbook to refresh by itself with the same
  highlights, so that I work from current data without rebuilding anything.

### Operation-room head

- As the head, I want a phase overview by governorate, district, warehouse,
  supervisor and team, so that I can move attention to where coverage lags.
- As the head, I want a short daily briefing in Arabic and English, so that I can
  report progress without assembling numbers by hand.

### Reviewer

Works the post-phase review pass.

- As a reviewer, I want every flagged visit and household with its source
  lineage, so that I can review them in Excel after the phase.

### Activity owner and programme management

- As the owner, I want plan against achieved, coverage and a quality summary per
  phase and for the campaign, so that I can report results and trust them.

### Analytics agent

- As an agent, I want one contract and one small object list, so that every
  output computes the same numbers from the same rows.

### Edge cases the design must survive

- **Repeat visits.** A locality can have several reports (IN_PROGRESS then
  DONE). Because no team can edit after sync ([itn009](provenance/itn009_itns2026_synced_configuration_2026-11-24.md)), a later visit arrives as
  a new submission.
- **Other statuses.** REASSIGNED to another team, MERGED, CANCELLED with a
  reason, RESCHEDULED.
- **Timing.** Late uploads, workdays that differ from the plan, wrong phone
  clocks.
- **Deletions and edits.** Submissions can be deleted. Household rows removed by
  an edit stay in `events` and `tall_canonical`, so they must be filtered out.
- **Households.** Picked from the list or added new.
- **Missing plan data.** 2 assignments have no plan fields; some localities have
  no names.
- **Teams.** One team works in two governorates, and some teams have fewer than
  six planned days.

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
  - A household's list entry arrives in `tall_canonical.value_text`.
- **Where things run.**
  - Objects live in `itn_work` on `datarun_meta`, built from repository SQL that
    passes the source and target schemas as psql variables, so the same SQL
    builds a rehearsal copy.
  - Profiling is read-only.
  - The local mirror is a disposable lab. Do not refresh it or check its
    freshness unless asked.
- **Identifiers.** House code, coupon number and `house_uuid` belong to one
  campaign and never link campaigns ([operational context](ITN_OPERATIONAL_CONTEXT.md)).
  In 2026 a household is its `reference_entry` uid within ITNS2026.
- **Personal data.**
  - There are no access restrictions for now (owner, 2026-11-24), and one
    read-only login serves everyone.
  - Household names never go into presentations or repository documents.
  - Report links (W6) hold no household names and need no login. Detail that holds them opens in Superset, behind
    its login; files that hold them stay with the operation room (owner, 2026-12-18).
  - Officers appear as codes, not staff names. Field and supervisor teams carry
    their users' first names in the database and its outputs, as management asked
    (owner, 2026-12-14); never in repository documents.
- **Test and review data.** Before real uploads arrive, test and review on past
  campaigns' records replayed on the 2026 configuration (owner, 2026-11-25), so
  that findings are realistic and come before the start.
  - **Source:** the conformed household histories and extracted reviewed data on
    the external drive. Past campaigns' configuration in DataRun has no
    submissions.
  - **Generated data** is used only where no past record fits.
  - **Names** in replayed data stay on the analytics server. Past identifiers
    stay inside the replay and never link households across campaigns.
- **Column and metric descriptions.** Every column and metric an output shows
  has a label and a plain description in English and Arabic, shown when
  hovering its header (owner, 2026-11-25).
  - Column texts live only in
    [inputs/itn_column_descriptions.csv](inputs/README.md). The build publishes
    them as column comments and `itn_column_text`, which the dashboard,
    workbooks and deck read.
  - Metric texts live with their metric, in the dashboard apply script.
  - A threshold is cited as `{parameter}`, never copied.
  - The build check (step 49) fails on a column without texts, and the
    dashboard validator on a missing or out-of-date description.
- **Superset.**
  - Follow [superset-lab/START_HERE.md](../../superset-lab/START_HERE.md) and the
    dataset metadata workflow. Build with Python scripts in the Superset app
    context, not the MCP (owner, 2026-11-24; [dashboards/](dashboards/README.md)).
  - Preview before saving.
  - This repository owns the data sources; dashboards are owned in Superset once
    they exist ([rule](../../superset-lab/START_HERE.md#dashboards-superset-owns-them)).
    Once the campaign starts, the work here is mostly the data sources and the
    database side (owner, 2026-12-14).
- **Model and presentation.** The model (the `itn_work` relations, their
  checks and column texts) is the one place metrics are defined; dashboards,
  workbooks and the deck only read it (owner, 2026-11-26).
  - The current dashboards are provisional working drafts for learning how the
    information is used. Their layouts follow the legacy campaign reports and
    set no design direction (owner, 2026-11-25). The deck's slide design is
    provisional too; the workbooks keep the operation room's Excel format.
  - Until the design pass (W4), changes from here only keep the data sources
    right as the model changes: datasets, metrics and descriptions.
  - New insights, past campaigns' included, enter the model first; the design
    pass decides whether and how they are shown. Findings that belong to the
    design are noted in [dashboards/DESIGN_NOTES.md](dashboards/DESIGN_NOTES.md)
    when they turn up.
- **Process.** Measure before asserting, record facts in dated checkpoints, and
  keep side notes in a parked list.

## Roadmap

Priority follows need, not the calendar:

- **P0:** used while teams are in the field.
- **P1:** used after each phase.
- **P2:** later.

Dependencies, not dates, set the order of work. Values in square brackets are
proposed defaults for the owner or the operation room to confirm.

### Current work

Eight pieces of work (owner, 2026-12-14), to be ready and tested on past campaigns before the campaign starts. Phases A
to D below stay the record of what was built and its acceptance criteria.

| # | Work | State | Needs first | Next step |
| --- | --- | --- | --- | --- |
| W1 | **Repair after a sync, for every activity** | Built, and used on 2026-12-14 to restore the LSM and dengue facts: [repair_surfaces.sh](../../upstream/operations/repair_surfaces.sh), with lists for the shared reference layer, LSM and dengue ([itn021](provenance/itn021_readiness_run_2026-12-14.md)) | — | Nothing scheduled: dashboards on the LSM and dengue facts are hardly opened ([itn021](provenance/itn021_readiness_run_2026-12-14.md)), so run it by hand when one is needed, or before relying on them. ITN repairs itself |
| W2 | **Household metrics,** a focused pass | Questions ranked from past campaigns ([itn024](provenance/itn024_household_metrics_questions_2026-12-15.md)). Built 2026-12-17: listed households served or without record (`itn_list_entry`), households fewer than listed, nets above and below the rule, one mark for households to check | — | Try them on the review copy and Dec 2024 with the operation room; then W3 |
| W3 | **Metrics for each level:** warehouse, district, governorate, team, village, household | Done 2026-12-18; inputs: household measures ([itn024](provenance/itn024_household_metrics_questions_2026-12-15.md)) and plans against execution ([itn025](provenance/itn025_plan_against_execution_2026-12-18.md)) | W2 | First, what itn025 calls for: a route behind on its running total, which then drives village lateness; the officers' sheets in numbers (percentages, days behind) instead of true or false, done 2026-12-18; each warehouse's nets still to give against its stock. Then one table of metrics per level, each with how it adds up from the level below |
| W4 | **Management reporting** that opens from the important figures down to the detail (takes over B10). What lasts from here is the data sources it needs; the first version built on them is then edited in Superset | Needs design | W3, and W6 for the form it takes | Sketch the separate but connected views: campaign progress, warehouses, teams by day and village, team and warehouse metrics, households; levels as sections or tabs, each filtering the others; maps where villages have coordinates; the detail views the report links open (W6) |
| W5 | **Team and supervisor assessment** | Feasible, measured on Dec 2024 ([itn022](provenance/itn022_team_supervisor_assessment_2026-12-14.md)). Users' first names on teams and supervisors: done 2026-12-14 | W2 for data quality; C3 for two of the supervisor forms | Design the team card and the supervisor's own duties, after Q15 |
| W6 | **Ways to deliver reports** beside live Excel and the generated deck | Investigated 2026-12-18 ([itn026](provenance/itn026_delivery_options_2026-12-18.md)). Step 1 built 2026-12-18 and tried on the review copy: [report links](operations/README.md#report-links-w6) to the deck and to workbooks per district, warehouse, supervisor and team, without household names | The owner's go to install it on the analytics server | Install it; then phone pages at the same links; then a link from each row to its detail in Superset, filtered to that village, team or warehouse, behind Superset's login (owner, 2026-12-18). Those links point at the datasets, whose names the repository keeps, until W4 settles the detail views. Public through IT's nginx when readers start using the links |
| W7 | **Edits and DataRun's submission journal** | Cleared values handled 2026-12-15, with the rows edits removed. The journal is a moving pilot ([itn023](provenance/itn023_submission_journal_feasibility_2026-12-14.md)) | Q17 to Q19 for the history view | The edit-history view. No migration |
| W8 | **A switchable source of submitted values** | Done 2026-12-15: [step 15](scripts/15_build_itn_submission.sql) is the only place the source is read; every fact is unchanged on both test campaigns ([itn023](provenance/itn023_submission_journal_feasibility_2026-12-14.md)) | — | When DataRun stops filling `data_submission`, rewrite that step on the source that replaces it |
| W10 | **Polish during the campaign** | Ongoing | Real submissions | Where a question has several paths, check on phase 1 which was right and keep one (finishing a route: running total or pace; nets still needed: plan left or plan corrected); set the tolerances again; add nets short or surplus per team, beside each warehouse pile's |
| W9 | **Our own 2026 list replaces the uploaded one** (backlog) | Not started. Starts from the baseline (A8, `itn_list_household`), not the planners' files | The planners' exclusion criteria, read from their marks in the planning files | Mark exclusions by those criteria. On this list only, two rules from management: exclude a son's household where the father's is listed in the same village, and mark names repeated within a team. Then the data-run-api agent replaces DataRun's list with it. Users are already linked, so entries may be on phones: how to retire them is that agent's design (owner, 2026-12-17). Two conditions keep the measures consistent: the son exclusion uses the same name pattern as the household check (contract, Household candidate checks), and the list measures count only entries the phones serve, following the retire flag that design brings |

**Order.** The main line is W2, W3, W4. W6 runs beside it and has to answer before W4 is built, because the tool
shapes the design. W5's card follows W2.

**Ready means,** for each piece:

- it gives right answers on the two test campaigns: Dec 2024 on its own configuration, whose outcome is known, and the
  review copy, past campaigns on the 2026 route;
- the people who will use it have tried it there;
- moving to the campaign changes the schema it reads (`itn_review` to `itn_work`) and the inputs, nothing else.

### Phase A: foundations

| ID | Deliverable | Status | Depends on | Acceptance criteria |
| --- | --- | --- | --- | --- |
| A1 | **Synced configuration profile:** [00_profile_itns2026_topology.sql](scripts/00_profile_itns2026_topology.sql) and [itn009](provenance/itn009_itns2026_synced_configuration_2026-11-24.md) | Done for configuration | — | Re-run after the owner's production fixes and once day 1 is set. When submissions arrive, add the grain counts: assignments per locality, visits per assignment, household rows per visit. |
| A2 | **ITN analytics contract,** [ITN_OPERATIONAL_ANALYTICS_CONTRACT.md](ITN_OPERATIONAL_ANALYTICS_CONTRACT.md) | Done: accepted 2026-11-24 | A1 | It fixes the points listed after this table. |
| A3 | **Input interface and context,** `itn_assignment_context` | Done: built 2026-11-24 ([itn011](provenance/itn011_itn_work_build_2026-11-24.md)) | A2 | One row per active locality assignment, unique on the assignment uid. Phase, planned nets and planned people come from `properties_map`. Per-phase totals match [itn009](provenance/itn009_itns2026_synced_configuration_2026-11-24.md). The 2 assignments without plan fields are listed. Supervisor comes through `team_managed_teams` and warehouse through the level-4 assignments. Officer code and phase dates come from the tracked inputs. `plan_source` is recorded. |
| A4 | **Two facts:** `itn_visit_fact` and `itn_household_fact` | Done 2026-11-24: passes A5 ([itn011](provenance/itn011_itn_work_build_2026-11-24.md)) | A2, A3 | See the A4 conditions after this table. |
| A5 | **Rehearsal set:** a generator that writes contract-shaped rows into a rehearsal schema, never `public`, plus the 13 staging fixtures | Built 2026-11-24 (`itn.py rehearsal`); B-level cases added with B1. Past campaigns replayed on the 2026 route since 2026-11-25 ([itn012](provenance/itn012_past_campaign_replay_2026-11-25.md)); Dec 2024 replayed on its own configuration is compared with the operation room's summaries ([itn013](provenance/itn013_dec2024_replay_validation_2026-11-25.md)) | A2 | The cases are listed after this table. Every metric has at least one case with a known answer. A cross-grain check confirms that campaign, locality and household sums agree. An officer list with a duplicated team must fail its check. |
| A6 | **One refresh command and its schedule** | Done 2026-11-24: `itn_refresh()`, timer installed on postgresql.lab, every 10 minutes ([itn011](provenance/itn011_itn_work_build_2026-11-24.md)) | A4 | See the A6 conditions after this table. |
| A7 | **Household list health:** a tracked read-only query per locality: names on the list, localities without names, repeated names after normalisation, names on units that are not 2026 assignments | Built 2026-11-24 ([itn011](provenance/itn011_itn_work_build_2026-11-24.md)); run per phase before its field work | A3 | Exported to Excel with a short summary for the owner, and run for each phase before its field work. No stored object. |
| A8 | **The 2026 household lists:** a general, updated baseline of the households each route locality should list, built from the route and the past campaigns' reviewed records. It is complete, with exclusions as attributes, so the analytics reads the full lists and the data-run-api agent loads DataRun from the non-excluded selection | P0. In progress since 2026-11-26: the lists in DataRun are not fully reviewed, so the baseline comes first and DataRun follows from it (owner). L1 done ([itn017](provenance/itn017_household_lists_as_built_2026-11-26.md)), L2 done ([itn019](provenance/itn019_route_and_locality_crosswalk_2026-11-26.md); 12 places await GIS staff), L3 done: the baseline is `itn_list_household`, on operations' final route of 2026-11-21 as route edition 8 ([itn020](provenance/itn020_household_list_baseline_2026-11-26.md)); L4 decided 2026-12-14 (additions ready on the drive; 12 places await GIS staff); L6 done; L5 is parked in the data-run-api agent's order of work (`data-run-api/.review/data-chain/01-plan.md`, Parked) and acts after L4; steps below. | A3; D3's past-campaign lineage; route edition 7 | Every list entry on the phones traces to its baseline row and source. Every route locality has a list or a stated reason. Every correction is a recorded decision. |

**A8 steps.** One step closes before the next opens; L1 and L2 can run side by side. L1 to L3 cover every phase, and L4
and L5 then run phase by phase in start order, phase 1 first.

- **Where things stand (2026-11-26).** DataRun holds 324,537 pre-campaign entries on 13,356 ITNS2026 localities, from
  three loads:
  - 2026-11-18: the Hajjah and the Amran and Hajjah planning files;
  - 2026-11-23: four files the data-run-api agent built (Mar 2024 teamhouses with its `ppcupdated` codes, the reviewed
    Jan 2022 and Dec 2023 histories, and the owner's two re-codes), plus the recovered rounded codes of four Mustaba
    localities;
  - 2026-11-24: 24 more recovered households.

  The build notes are in `data-run-api/.review/itn-2026/` (2026-11-23 and 2026-11-24). No user was linked to an
  ITNS2026 team at the last sync, so entries can still be removed: the loader's undo works only until phones sync.
- **L1, as built.** Match every DataRun entry to the load-file row it came from (the loader derives each uid from the
  row's source key), and that row to its reviewed past household.
  - Closes when every entry is matched or listed as unmatched, with counts per load.
  - Lands in: a provenance checkpoint; the row table, with keys and no names, on the drive.
- **L2, route and code crosswalk.** Route edition 7 becomes a versioned, name-free input. A crosswalk maps past locality
  codes to route localities, with the rule and evidence for each (same code, rounded code recovered, `ppcupdated`,
  owner re-code, subdistrict-level code, name match, unresolved), starting from the data-run-api agent's findings.
  - Closes when every route locality has a status: past record found (which campaign), no past record, or unresolved
    for the owner.
  - Lands in: tracked inputs; the contract (Inputs) once accepted.
- **L3, the baseline.**
  - **Which households:** for each route locality, those of the latest campaign that covered it (an earlier one when
    the latest did not), from its reviewed record. The Amran and Hajjah file's households trace to the Oct 2022 Hajjah
    and Amran campaign, conformed on 2026-11-26 ([itn018](provenance/itn018_oct2022_hajjah_amran_lineage_2026-11-26.md)).
  - **What each household carries:** its source and key, its DataRun entry uid when loaded, its review flag, any
    planner marks (file, column, code), any exclusion decided later (with its reason, kept apart from the planners'),
    and its crosswalk rule.
  - **Exclusions stay attributes,** never deletions, so any later selection stays possible.
  - Closes when the baseline covers every route locality and reproduces DataRun's entries wherever the load was right.
  - Lands in: the contract (rules); the checkpoint (results); the baseline in `itn_work` on the analytics server, where
    names already are.
- **L4, review.** The differences between the baseline and DataRun become fixes per locality: missing, extra, wrong
  locality, wrong review level. Each comes as a name-free summary in `itn_work` and a per-locality workbook with names
  on the drive.
  - Closes when the owner has decided each fix.
  - Lands in: the checkpoint (decisions); inputs where a decision is data.
- **L5, handover.** The data-run-api agent gets, per phase, the non-excluded selection in its loader's file format, the
  differences from DataRun, and the findings. That agent does the loading: staging, the owner's test, then production on
  the owner's go.
  - The default selection is today's intended state: reviewed households, with the planners' marks applied where a
    planning file covers the locality.
  - A household keeps its existing uid, so phones never get it twice.
  - Removals are possible only before users are linked.
  - Closes per phase when the handover is complete. DataRun matching the selection is checked from the next sync.
- **L6, analytics.** The locality lineage (D3) reads the baseline for its 2026 side and gains Oct 2022 on its past side.
  - Closes when the D3 view reads the baseline. Done on 2026-11-26.

**Suggested, not in A8 until the owner opens them:**

- a different exclusion policy (publishing planner-excluded households, or excluding more): a selection on the
  baseline, decided after L4;
- route versions feeding the other analytics;
- the baseline in the household checks, for example a new household that matches an excluded list household.

**A5 cases:**

- every status and reason;
- multi-day localities;
- reassigned and merged localities;
- late uploads and wrong workdays;
- edits that remove household rows;
- repeated list entries and card numbers;
- listed and new households;
- an outlier for each plausibility measure;
- teams ahead of and behind plan.

**What A2 must fix:**

- the grain and key of each object;
- the input interface;
- each phase's day-1 date: from `itn_parameter`, else the day of its first counted upload;
- the rule that sets a locality's current status;
- the filter for household rows removed by edits;
- the metric catalogue for the [itn001](provenance/itn001_orientation_checkpoint_2026-11-18.md) section 8 questions kept, with one home
  per metric;
- pace in localities, households and nets side by side;
- the definition of "as of";
- open items with their defaults.

**A4 conditions:**

- **Counts reconcile exactly.** Visits equal active distribution submissions.
  Household rows equal active household-repeat events minus rows removed by
  edits.
- **Keys are tested.** A unique index sits on each key, as a grain test and for
  concurrent refresh
  ([PostgreSQL](https://www.postgresql.org/docs/current/sql-refreshmaterializedview.html)).
- **Context columns** come from A3 under identical names.
- **No coarser measures** sit on household rows.
- **Lineage** follows the platform contract.
- **Tests:** both facts pass on A5.

**A6 conditions:**

- **One command:** an advisory lock skips a run while another is going (dengue
  precedent).
- **In place:** the facts refresh concurrently, so readers keep the previous
  data.
- **Checks** are queries that return failing rows
  ([dbt, data tests](https://docs.getdbt.com/docs/build/data-tests)).
- **The log row** records the newest source time seen, the finish time, the
  check results and the candidate counts.
- **Failure:** a failed run keeps the previous data and is logged.
- **Schedule:** after each source sync on campaign days. The Superset cache
  timeout is no longer than the refresh interval
  ([cache](https://superset.apache.org/admin-docs/configuration/cache)).
- **Speed:** it finishes within [5] minutes at full volume.

### Phase B: campaign-day operations

| ID | Deliverable | Status | Depends on | Acceptance criteria |
| --- | --- | --- | --- | --- |
| B1 | **Locality progress:** the view `itn_locality_progress` | Built 2026-11-24 ([itn011](provenance/itn011_itn_work_build_2026-11-24.md)); passes the rehearsal | A3, A4 | Every assigned locality appears once with its current status from any team's latest visit, including "no report yet". The view itself is listed after this table. Counts reconcile to the visit fact. |
| B2 | **Quantities against plan** | Metrics built 2026-11-24 on the dashboard datasets; the quantities table does not yet colour by band | B1 | Nets, people and households given against plan and list are Superset dataset metrics of the form SUM ÷ SUM, at every level. Remaining need is a locality column. Thresholds come from `itn_parameter` (the legacy workbook bands). |
| B3 | **Team pace and forecast** | Built 2026-11-25: `itn_team_progress` and the forecast charts of dashboard 209 ([itn012](provenance/itn012_past_campaign_replay_2026-11-25.md)) | B1 | No object. Daily pace groups the facts by team and workday. The forecast divides sums from `itn_locality_progress` by phase days elapsed and left. All three units are shown side by side, and teams that will not finish are flagged by each unit. Spare or short days per team, grouped by supervisor, warehouse and district, show where teams that finish early can cover others. |
| B4 | **Plausibility flags:** columns on `itn_household_fact` and `itn_locality_progress` | Built 2026-11-24 ([itn011](provenance/itn011_itn_work_build_2026-11-24.md)) | A4 | Covers people per net, household size, under-5, pregnant and female shares, zeros, and identical numbers. Thresholds are parameters [people per net 1.8–2.3, stronger below 1.5 or above 3, as the legacy workbooks used in the field]. |
| B5 | **Household candidate flags:** columns and group keys on `itn_household_fact` | Built 2026-11-24 ([itn011](provenance/itn011_itn_work_build_2026-11-24.md)); matching strengthened and duplicate pairs scored 2026-11-25 ([itn014](provenance/itn014_household_matching_2026-11-25.md)) | A4, A7 | Listed after this table. The candidates are simply the flagged rows, each carrying its lineage. Identifiers are used only within ITNS2026. PostgreSQL has no `COUNT(DISTINCT …) OVER`, so group keys come from grouped subqueries. |
| B6 | **Officer list:** `itn_officer_team` | Ready 2026-11-24: the supervisor list waits for officer codes ([inputs](inputs/README.md)) | A6 | One row per team uid with an officer code. A supervisor or warehouse list is expanded to its teams on load. A team with two officers fails the check. Until the operation room provides the list, grouping falls back to supervisor. |
| B7 | **Superset data sources and a first dashboard draft** | Built 2026-11-24: the datasets and their metrics, and first drafts, dashboard 209 and its review copy 210 on past campaigns replayed on the 2026 route ([dashboards/](dashboards/README.md)). Used to learn how the information is used; hover descriptions approved by the owner 2026-11-25. Not the design (W4) | B1–B3, B5, B6 | Listed after this table. |
| B8.0 | **Excel connection and load test** | Load part measured 2026-11-24; the WireGuard route and the read-only login tested from Linux 2026-11-25 ([itn011](provenance/itn011_itn_work_build_2026-11-24.md)). The Windows driver and the nginx route wait for the owner and IT | Owner and IT for the routes; A4 and A5 for the load part | Two routes are tested: the direct IP over WireGuard for the operation room, and nginx access limited to Yemeni IPs for the head's file. On one operation-room machine it confirms the PostgreSQL driver (Npgsql 4.0.x, which Microsoft's connector requires, or ODBC), the SSL prompt and the right to install the driver ([Power Query PostgreSQL](https://learn.microsoft.com/en-us/power-query/connectors/postgresql)). On rehearsal data at full volume it measures one workbook's refresh time, its file size and opening time, and the database load when every officer refreshes at once. Those measurements set the refresh interval and decide whether `itn_locality_progress` is materialized. If a route fails, choose another mechanism then; don't hold the rest. |
| B8 | **Live Excel workbooks:** officer follow-up (localities, teams by day, candidates) and phase overview | Built 2026-11-25: `itn.py workbook` ([workbooks/](workbooks/README.md)); structure checked on Linux, waits for a first open in Excel on Windows | B1–B3, B5, B6, B8.0 | Listed after this table. |
| B9 | **Daily briefing deck,** Arabic and English: coverage, behind plan, pace, quantities, candidate counts | Built 2026-11-25: `itn.py briefing` writes PowerPoint (PDF where LibreOffice is installed); tried on the review data; slide design provisional (B10) | B1–B3, B5 | Built from the same relations by a tracked script or template. No household names. Shows the "as of" time, and its numbers match the dashboard. |
| B10 | **Dashboard design** | Now W4 in [current work](#current-work) | — | The stakeholders, management included, accept it before it replaces the drafts: in other activities, management rejected the first designs. It starts from the operational needs, not from the drafts' layouts, and from [dashboards/DESIGN_NOTES.md](dashboards/DESIGN_NOTES.md). |

**B1, the view `itn_locality_progress`:**

- **Status rule:** one status per locality from the A2 rule.
- **Lateness:** late start, overrunning and left behind, measured against the
  start day and the expected end day as the contract defines them. The planned
  day is a start day, and large localities take several days.
- **Visit columns:** late reports and work on a different day are columns on
  the visit fact.

**B5 flags:**

- the same list entry in two or more household rows;
- the reviewers' duplicate tiers within ITNS2026, starting with the same card
  number in a locality;
- a new name matching a listed name in the locality;
- father–son split candidates;
- nonsense-name candidates.

**B7 conditions:**

- **Datasets:** three datasets (locality, visit, household) plus the refresh
  log, each a bare `SELECT *` over its relation, with column descriptions and
  metrics
  ([virtual datasets](https://preset.io/blog/unlocking-the-power-of-virtual-datasets-in-apache-superset/)).
- **Household charts** are built on the household dataset, so Drill to Detail
  reaches the rows.
- **Filters:** native filters for phase, governorate, district, warehouse,
  supervisor, team, planned day and officer, over identical column names, with
  Arabic and English labels.
- **"As of" chart** from the refresh log.
- **After the first draft,** the datasets, metrics and descriptions are kept from
  here; the dashboard itself is edited in Superset.

**B8 conditions:**

- **Loading:** relations are loaded as Excel tables from the navigator, so
  filters run in the database
  ([query folding](https://learn.microsoft.com/en-us/power-query/query-folding-basics)).
- **Officer filter:** an officer parameter filters in the database.
- **Pivots:** team by day and the phase overview are pivots.
- **Highlights:** conditional formatting keys on the flag columns, not
  formulas.
- **Layout:** no cells sit beside a refreshing range
  ([external data ranges](https://support.microsoft.com/en-us/office/manage-external-data-ranges-and-their-properties-0091ae04-dfcb-44fc-ad47-3b16844e8173)).
- **Refresh** on open and every [10] minutes.
- **Login:** one read-only login with a statement timeout, and no password
  saved in the file
  ([connection properties](https://support.microsoft.com/en-us/office/connection-properties-9d3599a9-e9b3-461d-99b2-c5505ddae6e0)).
- **Display:** Arabic reads right to left, and an "as of" cell is visible.

### Phase C: stock and supervision (once the forms carry data)

The forms are configured ([itn009](provenance/itn009_itns2026_synced_configuration_2026-11-24.md)). Team nets by day and warehouse balances were
followed in the field in earlier campaigns ([itn001](provenance/itn001_orientation_checkpoint_2026-11-18.md) section 5), so C1 and C2 are
used while teams are in the field. Until data arrives in the forms, they are
built and tested on earlier campaigns' stock and supervision records replayed
on the 2026 configuration, as the test-data guardrail sets out (owner,
2026-11-25).

| ID | Deliverable | Status | Depends on | Acceptance criteria |
| --- | --- | --- | --- | --- |
| C1 | **Stock movements:** one fact, `itn_stock_movement_fact`, with signed nets per line. Lines come from team warehouse receipts (barcode lines, converted to nets through their `uom` and `transactiontype` options) and the version 3 warehouse ledger (opening and closing counts, IN and OUT lines). | P0. Built 2026-11-25 and on the live surface, empty until the forms carry data: `itn_stock_movement_fact`, `itn_stock_team_day`, `itn_stock_warehouse_day`. Tested on Dec 2024 phase 3 replayed on its own configuration, and Mar 2024's ledger replayed on the 2026 route in the review copy ([itn015](provenance/itn015_past_stock_records_2026-11-25.md)). The owner accepted the stock rules (contract, Stock lines) on 2026-11-26; the 2026 warehouse configuration is not final (owner, 2026-11-25) | A2 extended; data in the forms | Team and warehouse balances are running sums at query time. Each warehouse's opening + IN − OUT is set against its closing count. Each warehouse's OUT to a team is set against that team's receipts. Team balances are compared with household nets after aggregating each side to team and day ([drilling across](https://www.kimballgroup.com/data-warehouse-business-intelligence-resources/kimball-techniques/dimensional-modeling-techniques/drilling-across/)). |
| C2 | **Supervisor quantity matching:** the daily `pBLU5LcKCVF` review against C1 and household nets | P0. Built with C1: the supervisor's report sits on `itn_stock_team_day` beside the computed figures ([itn015](provenance/itn015_past_stock_records_2026-11-25.md)) | C1 | Per team and day, reported issued, distributed and remaining figures sit beside the computed ones, with differences listed. |
| C3 | **Supervision forms:** technical follow-up and field spot checks against team facts | P2 | A4 | Each supervisor figure is set against its team-fact counterpart. |

### Phase D: after each phase and after the campaign

| ID | Deliverable | Status | Depends on | Acceptance criteria |
| --- | --- | --- | --- | --- |
| D1 | **Review pass support:** flagged rows filtered from the facts, plus a review workbook via [data_submission_review](../../upstream/data_submission_review/README.md) | P1 | B4, B5 | Every flagged row is included with its lineage. There is no write-back. |
| D2 | **Phase and campaign reports:** a bilingual deck and a dashboard page | P1 | B1–B5 | Plan against achieved, coverage and a quality summary. Late uploads keep changing the numbers, so each report is frozen with its "as of" time. Delivered within [7] days of each phase's end and [14] days of the campaign's. |
| D3 | **Locality lineage and exclusion impact:** each past campaign's plan, households recorded and kept, how the 2026 lists trace to them, the exclusions' impact, and the past localities the 2026 route left out | P1. Built 2026-11-26: `itn_locality_lineage` on the live surface, from the extracts, the conformed histories and the candidate lists ([itn016](provenance/itn016_locality_lineage_2026-11-26.md)). Since A8 L6 its 2026 side reads the baseline `itn_list_household`, and the past side includes Oct 2022 | A3; the extracts ([itn003](provenance/itn003_legacy_sources_2026-11-20.md)) and conformed histories ([itn004](provenance/itn004_household_history_plan_and_dec2024_lineage_2026-11-21.md)–[itn008](provenance/itn008_dec2021_validation_2026-11-21.md)) | Each 2026 list traces to its source and base campaign; the localities with the largest cuts, and the past localities left off the route by district, are listed. A 2026 list row is traced to the past row it was copied from by that row's key; outputs stay aggregates by locality. |
| D4 | **Historical insights pass:** past campaigns' own metrics, as a focused pass of its own: history per locality, pace, name and list-matching issues, data-entry patterns by user (as codes). Read from the conformed histories ([itn004](provenance/itn004_household_history_plan_and_dec2024_lineage_2026-11-21.md)–[itn008](provenance/itn008_dec2021_validation_2026-11-21.md)) on each campaign's own structure, starting from the locality lineage (D3); the replays mapped onto the 2026 route are test data, not this model. Presentation follows in the design pass (owner, 2026-11-26) | P2 | Owner go-ahead | Comparisons by locality code and aggregate only, never by household key across campaigns. |

**Definition of done for P0:** real submissions reach the dashboard, the
workbooks and the briefing within the latency target, every check passes, and
every displayed total drills to its rows.

## Success metrics

The targets are proposals for the owner to confirm.

| Kind | Metric | Target | How measured |
| --- | --- | --- | --- |
| Leading | Time from a source sync to what a user sees: the refresh commit plus the cache expiry or the Excel timer | ≤ 30 minutes | `itn_refresh_log` against the latest source time, plus the configured cache and timer |
| Leading | Refreshes that pass every check | 100% on campaign days | `itn_refresh_log` |
| Leading | Officers working from their workbook | Every officer on at least 5 of the 6 days | Ask the operation room (one shared login can't tell users apart) |
| Leading | Localities with no report on their planned day that get a report or a status by the next day | Measured from day 1; target set after phase 1 | `itn_locality_progress` |
| Lagging | Household problems found during the campaign rather than in the review pass | Most of them | Candidate counts per refresh in `itn_refresh_log`, against D1 |
| Lagging | Reports on time | Phase ≤ 7 days, campaign ≤ 14 days after the end | Delivery dates |
| Lagging | Reconciliation accepted without manual rework | Owner sign-off on each phase report | D2 |

## Open questions

| ID | Question | Who | Status or default |
| --- | --- | --- | --- |
| Q1 | Where do plan quantities live? | Owner | **Answered:** `assignment.properties_map` (`phase`, `itns`, `population`), read only through `itn_assignment_context` |
| Q2 | Each phase's day-1 date | Owner | **Not blocking.** Not known yet: first execution possibly 18 or 20 Dec, and phase 2 may run before phase 1 (owner, 2026-12-14). Each phase starts itself from its first counted upload unless a `phase_start` row is entered (contract, Calendar) |
| Q3 | Which stock and supervision forms are used? | Owner | **Answered:** configured ([itn009](provenance/itn009_itns2026_synced_configuration_2026-11-24.md)). The owner is checking the permissions on the warehouse movement form. |
| Q4 | How many nets for odd household sizes of five and more? | Owner | **Answered:** the planners' rule ([contract](ITN_OPERATIONAL_ANALYTICS_CONTRACT.md#open-items-with-defaults)) |
| Q5 | Are coupon serials unique campaign-wide or per booklet? | Owner | **Answered:** campaign-wide on paper, but typed by hand with many errors, so a repeat is a lead, never proof ([operational context](ITN_OPERATIONAL_CONTEXT.md)). The card checks stay within a locality, plus the same team, card and name across localities |
| Q6 | Do the "children" fields mean under 5? | Owner | **Answered:** yes, under five (owner, 2026-11-25) |
| Q7 | How strict should name matching be? | Owner, operation room | **Answered:** the strengthened normalisation and the duplicate-pair score, on the owner's go (2026-11-25; contract, Household candidate checks; [itn014](provenance/itn014_household_matching_2026-11-25.md)) |
| Q8 | How does the operation room split teams? | Operation room | Default: by supervisor |
| Q9 | Which highlight thresholds? | Operation room, owner | **Answered:** confirmed by the owner on 2026-11-24 and 2026-11-25; values in [inputs/itn_parameter.csv](inputs/itn_parameter.csv) |
| Q10 | Can operation-room machines reach the database? | Owner, IT | **Answered:** the operation room uses the direct IP over WireGuard, and the head's file uses nginx access limited to Yemeni IPs. B8.0 confirms both. |
| Q11 | How often do ITNS2026 tables sync during the campaign? | Engineering | **Answered:** submissions, events and tall rows every hour, perhaps every 50 minutes during the campaign; activity, teams, forms, assignments and the other reference tables every 6 hours, rarely changing then (owner, 2026-11-25). An upload reaches the outputs within its sync interval plus the latency target (Success metrics) |
| Q12 | Who may see household names? | Owner | **Answered:** no restrictions for now, with one read-only login |
| Q13 | What format should presentations take? | Owner | Default: PowerPoint and PDF, bilingual |

**For the current work.** Open on purpose; none stops the step before it.

| ID | Question | Who | Needed by | Default meanwhile |
| --- | --- | --- | --- | --- |
| Q14 | Who in management reads the report, on what (phone, laptop, printed), in which language, and what do they decide from it? | Owner, management | W4, W6 | None: it shapes the design |
| Q15 | What is the assessment for: help during the campaign, an end-of-campaign evaluation, or choosing teams next time? Who sees it, and do supervisors see their own? | Owner | W5's card | Help during the campaign, seen by the operation room only |
| Q16 | Which household questions does the operation room act on the same day, and which wait for the review? | Operation room | W2 | Same day: listed households without a record in finished villages, and the strong duplicate checks. Review: the rest ([itn024](provenance/itn024_household_metrics_questions_2026-12-15.md)) |
| Q17 | Which DataRun version with editing screens is expected? The server repository shows none yet ([itn023](provenance/itn023_submission_journal_feasibility_2026-12-14.md)) | Owner | W7 | Plan the campaign without them |
| Q18 | Does the journal's sync stay, and who may see who edited what? | Owner | W7's history view | It stays; readers get a derived view, not the documents |
| Q19 | Where does staff record that a flagged household was checked and is fine? | Owner, operation room | W2, W7 | The officer's workbook |
| Q20 | Where may a report service run (the Superset cluster or a VM), with what login (per officer or one per room), and can IT route it through nginx? | Owner, IT | W6 | **Answered:** no login; links without household names are public (owner, 2026-12-18). It runs on the analytics server ([operations](operations/README.md#report-links-w6)); IT routes it when it goes public |

## Timeline considerations

- **Day 1.** Not known (Q2). It marks when real data starts to arrive and does not cut scope. Each phase has six
  distribution days plus training, coordination and travel days.
- **Effort is not measured,** so deliverables carry no dates. Measure the time
  each build takes as it happens, and record it in checkpoints.
- **External dependencies:**
  - the tunnel to `datarun_meta`;
  - the Airbyte sync cadence;
  - the owner's review of A2;
  - the operation room's officer list and thresholds;
  - the stock forms receiving data, for Phase C.
- **No effort estimates.** The order of work and the acceptance criteria are the
  plan.
