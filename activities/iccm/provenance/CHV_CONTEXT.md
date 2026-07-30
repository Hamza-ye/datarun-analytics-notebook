# ICCM / CHV Context For ETL

Date: 2026-06-29

This document captures the background needed for CHV/ICCM ETL and merge work so
future sessions do not need the original explanation repeated.

The scan used the current-system tables in `public`, the pivot facts in
`pivot`, and the legacy pre-2026 tables in `iccm`. It did not create database
objects.

## Operating Rules

- The canonical grain source is CHV-submitted work.
- CHV-submitted work currently comes from:
  - `pivot.fact_iccm_awarness_sessions`
  - `pivot.fact_iccm_cases_register`
  - `pivot.fact_iccm_stock_consumption`
- Supporting work must remain separate unless an explicit downstream output
  requires it:
  - `pivot.fact_iccm_supervision_502`
  - `pivot.fact_iccm_supporting_supervision_501`
  - `pivot.fact_chv_monthly_data_tfc`
- CHVs without submissions are a completeness issue. Do not manufacture fact
  rows in the canonical CHV-submitted work surface unless a later completeness
  report explicitly needs a roster/date spine.
- The current system entities are the source for current identity and
  assignment state. Legacy `iccm` tables provide historical context and
  possible enrichment, but they are not the current source of truth.
- Avoid unnecessary intermediate tables. Build only the final canonical surface
  and the minimum support surfaces actually required by downstream use.

## Source Role Summary

| source | role | current use |
| --- | --- | --- |
| `public.events` | system event rows exploded from `public.data_submission` | Fresh source for event/submission identity and sync recency checks. |
| `public.data_submission` | submission header and form payload | Confirms submission/team/org-unit/assignment/template identity. |
| `public.project` | project anchor | Scope to project `H3aZm36ZGMF`. |
| `public.activity` | activity/workflow | Routes CHV reports, supervision visits, and district monthly reports. |
| `public.data_template` | form/template identity | Routes each pivot fact to its form. |
| `public.team` | work team | For CHV-submitted work, `team.code` is the current CHV code. |
| `junction_relations.junction_team_user` + `public.app_user` | users assigned to teams | Enrichment and history context, not canonical CHV grain. |
| `public.assignment` | team-to-org-unit work assignment | Connects CHV team to catchment or supervisor team to target CHV org unit. |
| `public.org_unit` | geography, catchments, and CHV-as-target workaround | Catchments in CHV work; target CHV org units in supervision/monthly support. |
| `pivot.*` facts | pivoted business columns | Current analytical input, but check freshness against `public.events`. |
| `iccm.chv_malaria_data` | 2018-2025 monthly CHV history | Historical continuity and enrichment. |
| `iccm.dim_chv_list` | small legacy CHV directory | Optional enrichment only; incomplete for current work. |

## Project And Activities

Project:

- `public.project.uid = H3aZm36ZGMF`
- `public.project.id = 01JYF3WWHDJTBZSN9X0M4T37ZN`

Project activities:

| activity_uid | code | role | active | teams | assignments |
| --- | --- | --- | --- | ---: | ---: |
| `ukOZze4TzAU` | `chvsreports` | CHV-submitted daily work | yes | 2,048 | 2,670 |
| `XOfojOXGhhn` | `chvs_monthly_reports_tfc` | district/coordinator monthly TFC support report | yes | 71 | 1,710 |
| `RXcOzWO4HhD` | `iccm_supervision_nov_2025` | CHV supervision/supporting supervision visits | disabled now | 20 | 530 |
| `oBne891mA9n` | `CHV` | old/routine CHV input activity | disabled now | 1 | 2 |

## Relationship Chart

```mermaid
flowchart LR
  P[public.project<br/>uid H3aZm36ZGMF] --> A[public.activity]
  A --> DT[public.data_template]
  A --> T[public.team]
  T --> TU[junction_relations.junction_team_user]
  TU --> U[public.app_user]
  A --> ASG[public.assignment]
  T --> ASG
  ASG --> OU[public.org_unit]

  DS[public.data_submission] --> E[public.events]
  A --> DS
  DT --> DS
  T --> DS
  ASG --> DS
  OU --> DS

  E --> PIVOT[pivot fact tables]
```

The destination database does not carry FK constraints for these `public` and
`pivot` tables, but the observed values are internally consistent:

- Every scanned pivot row resolves to `public.activity`, `public.data_template`,
  `public.team`, `public.assignment`, `public.org_unit`, `public.events`, and
  `public.data_submission`.
- For every scanned pivot row, `assigned_assignment_uid` resolves to the same
  `team.uid` and `org_unit.uid` carried on the pivot row.
- All 16,061 project `public.events` rows resolve to `public.data_submission`,
  and team/org-unit/assignment/activity/template values match.

## Lane Chart

```mermaid
flowchart TB
  subgraph Current_System["current system"]
    CHV_TEAM["CHV team<br/>team.code = CHV code"] --> CHV_ASSIGN["assignment"]
    CHV_ASSIGN --> CATCHMENT["catchment org_unit<br/>level 5"]
    CHV_TEAM --> CHV_WORK["CHV-submitted work<br/>awareness, cases, stock"]

    SUP_TEAM["supervision team"] --> SUP_ASSIGN["assignment"]
    SUP_ASSIGN --> CHV_TARGET["CHV as org_unit<br/>code chv_######"]
    SUP_TEAM --> SUP_VISIT["supervision visit support facts"]

    DIST_TEAM["district/coordinator team"] --> DIST_ASSIGN["assignment"]
    DIST_ASSIGN --> MONTHLY_TARGET["CHV target org_unit<br/>often 9 + CHV code"]
    DIST_TEAM --> DIST_MONTHLY["monthly TFC support report"]
  end

  subgraph Legacy["legacy 2018-2025"]
    LEGACY_MONTHLY["iccm.chv_malaria_data<br/>monthly CHV code history"]
    LEGACY_DIM["iccm.dim_chv_list<br/>small directory"]
  end

  LEGACY_MONTHLY -. enrich/compare by normalized code .-> CHV_WORK
  LEGACY_DIM -. optional enrichment only .-> CHV_WORK
```

## CHV-Submitted Work Lane

Activity: `ukOZze4TzAU`

This is the canonical source lane. Use source rows/events from the CHV-submitted
pivot facts, preserve `source_table`, `event_id`, `submission_uid`, `template_uid`,
`assigned_team_uid`, `assigned_team_code`, `assigned_assignment_uid`, and
`assigned_org_unit_uid`.

CHV identity for current submitted work:

- Primary current actor: `assigned_team_uid`.
- Current CHV code: `assigned_team_code` / `public.team.code`.
- Codes are numeric six-digit values in this activity and do not need the
  supervision/monthly `chv_` or leading-9 rule.
- Keep user assignment only as enrichment because CHVs can come/go and teams can
  temporarily have multiple users.

Catchment:

- Relationship: `CHV team -> assignment -> org_unit`.
- Submitted CHV work uses level-5 org units as catchments.
- One CHV team can have one or more assigned catchments.

Current CHV activity configuration and completeness:

| metric | value |
| --- | ---: |
| configured CHV teams | 2,048 |
| configured teams with active catchment assignment | 2,019 |
| configured teams without active assignment | 29 |
| active assignment links | 2,666 |
| active assigned catchments | 2,403 |
| teams with any current-system public submission | 237 |
| assigned teams without current-system public submission | 1,782 |
| active catchments with any current-system public submission | 247 |
| active catchments without current-system public submission | 2,156 |

The non-submitting assigned teams/catchments are completeness gaps. They should
be reported through QA/completeness checks, not silently converted into zero
facts in the canonical submitted-work table.

CHV-submitted work profile, project-scoped pivot rows:

| work type | pivot rows | events | submissions | submitted CHVs | catchments | date range | grain note |
| --- | ---: | ---: | ---: | ---: | ---: | --- | --- |
| awareness sessions | 1,207 | 1,207 | 1,207 | 156 | 168 | 2025-11-28 to 2026-06-21 | one row per event/submission |
| case register | 4,041 | 4,041 | 4,041 | 225 | 234 | 2025-11-26 to 2026-06-21 | one row per event/submission |
| stock consumption | 1,406 | 1,406 | 326 | 115 | 119 | 2025-11-28 to 2026-03-30 | line/detail rows under submission; median 6 rows/submission, max 23 |

## Supervision Visit Support Lane

Activity: `RXcOzWO4HhD`

Tables:

- `pivot.fact_iccm_supervision_502`
- `pivot.fact_iccm_supporting_supervision_501`

Role semantics:

- `assigned_team_uid` / `assigned_team_code` is the supervision team.
- `assigned_org_unit_uid` / `assigned_org_unit_code` is the target CHV.
- Target CHVs were modeled as org units, with codes like `chv_150419`.
- Normalize target CHV code by extracting the numeric part from
  `assigned_org_unit_code`.

Visit counting:

- Count a visit as a distinct `submission_uid` for a target CHV.
- Each supervision submission targets exactly one CHV in the observed data.
- Do not count pivot rows as visits; those are detailed rows within a visit.

Profile:

| table | pivot rows | submissions/visits | target CHV org units | repeat-target max visits | date range |
| --- | ---: | ---: | ---: | ---: | --- |
| `fact_iccm_supervision_502` | 6,729 | 228 | 222 | 2 | 2025-11-26 to 2025-12-09 |
| `fact_iccm_supporting_supervision_501` | 811 | 245 | 241 | 4 | 2025-11-25 to 2025-12-26 |

## District Monthly TFC Support Lane

Activity: `XOfojOXGhhn`

Table:

- `pivot.fact_chv_monthly_data_tfc`

Role semantics:

- `assigned_team_uid` / `assigned_team_code` is the district/coordinator team.
- `assigned_org_unit_uid` / `assigned_org_unit_code` is the target CHV.
- Target org-unit codes are numeric and start with `9`; normalize by stripping
  one leading `9` where present.
- This is a support/reconciliation lane, not the canonical source of CHV daily
  submitted work.

Profile:

| metric | value |
| --- | ---: |
| project-scoped pivot rows/submissions | 1,209 |
| coordinator teams | 17 |
| target CHV org units | 332 |
| median monthly rows per target CHV | 4 |
| max monthly rows per target CHV | 7 |
| date range | 2026-02-21 to 2026-06-20 |

## Pivot Freshness

`public` sync is currently fresher than some `pivot` facts. Before final ETL,
either refresh the source pivot/sync or explicitly decide how to handle events
present in `public.events` but not yet in `pivot`.

Project-scoped comparison by `event_id`:

| pivot fact | pivot event IDs | public event IDs | public events missing from pivot | pivot max start | public max start |
| --- | ---: | ---: | ---: | --- | --- |
| `fact_iccm_awarness_sessions` | 1,207 | 1,227 | 20 | 2026-06-21 | 2026-06-27 |
| `fact_iccm_cases_register` | 4,041 | 4,125 | 84 | 2026-06-21 | 2026-06-28 |
| `fact_iccm_stock_consumption` | 1,406 | 1,929 | 523 | 2026-03-30 | 2026-06-27 |
| `fact_iccm_supervision_502` | 6,729 | 6,729 | 0 | 2025-12-09 | 2025-12-09 |
| `fact_iccm_supporting_supervision_501` | 811 | 811 | 0 | 2025-12-26 | 2025-12-26 |
| `fact_chv_monthly_data_tfc` | 1,209 | 1,240 | 31 | 2026-06-20 | 2026-06-26 |

## Legacy ICCM Context

`iccm` schema tables are pre-2026/pre-current-system history:

| table | rows | distinct CHV codes | year range | date range |
| --- | ---: | ---: | --- | --- |
| `iccm.chv_malaria_data` | 105,056 | 2,450 | 2018-2025 | 2018-05-01 to 2025-10-01 |
| `iccm.dim_chv_list` | 200 | 200 | 2018-2026 | directory only |

Important:

- `iccm.chv_malaria_data` has unique grain
  `(chv_code, year, month)`.
- `iccm.dim_chv_list` is too small to be the current CHV master.
- Current CHV entities are system teams/users/assignments/org units.
- CHV codes can be reused when a CHV leaves and another takes the same code.
  Keep team UID, event/submission identity, dates, and user enrichment so this
  remains auditable.

Observed code overlap:

| code set | distinct codes | overlap with daily submitted | overlap with supervision targets | overlap with district monthly targets | overlap with legacy monthly |
| --- | ---: | ---: | ---: | ---: | ---: |
| daily submitted CHV team codes | 237 | 237 | 37 | 72 | 228 |
| supervision target org-unit codes | 241 | 37 | 241 | 75 | 241 |
| district monthly target org-unit codes | 332 | 72 | 75 | 332 | 300 |
| legacy monthly CHV codes | 2,450 | 228 | 241 | 300 | 2,450 |
| legacy directory CHV codes | 200 | 10 | 12 | 4 | 198 |

## ETL Direction

### Canonical CHV-Submitted Work Surface

Start with one final canonical submitted-work surface at source-row/event grain.
Recommended required fields:

- `source_table`
- `work_type`
- `event_id`
- `submission_uid`
- `source_event_time`
- `event_date`
- `event_month`
- `template_uid`
- `activity_uid`
- `assigned_team_uid`
- `assigned_team_code`
- `chv_code_current`
- `assigned_assignment_uid`
- `assigned_org_unit_uid`
- `catchment_code`
- `catchment_name`
- selected business metrics/attributes from the three CHV-submitted tables
- optional `source_payload` only if the downstream build needs raw traceability

Do not collapse stock detail rows too early. If a monthly CHV aggregate is
needed, build it from the canonical source-row surface or from a query over it.

### Support Surfaces

Build only if they are needed by an output:

- Supervision visit support surface:
  - visit grain should be `submission_uid + target_chv_org_unit_uid`, with
    detailed rows aggregated or kept separately depending on the metric.
- District monthly TFC support surface:
  - support report grain should keep coordinator team and target CHV org unit
    explicit.
- Completeness QA:
  - compare active configured CHV assignments against submissions by period.
  - keep this as a QA query or final completeness report, not as an audit table
    by default.

### Quality Checks To Keep

- Pivot freshness against `public.events`.
- Pivot-to-public identity coverage.
- Assignment consistency: pivot team/org-unit equals team/org-unit resolved
  through `assigned_assignment_uid`.
- Current CHV configured-but-not-submitted completeness.
- Duplicate current `team.code` or normalized code in activity `ukOZze4TzAU`.
- Team-user cardinality as enrichment risk, not a blocker for CHV code grain.
- Supervision visit count by target CHV using distinct `submission_uid`.

