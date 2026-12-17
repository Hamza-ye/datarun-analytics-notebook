# Task 3 CHV Assignment Roster Build

Date: 2026-06-29

Database object created:

- `iccm_work.chv_assignment_roster`

Scripts:

- [03_build_chv_assignment_roster.sql](../archive/2026-07-02_pre_upstream_contract_work/03_build_chv_assignment_roster.sql)
- [04_check_chv_assignment_roster.sql](../archive/2026-07-02_pre_upstream_contract_work/04_check_chv_assignment_roster.sql)

## Build Decision

The roster uses an assignment-scope grain:

- `assignment` rows: one row per CHV activity assignment.
- `team_without_assignment` rows: one explicit row for configured CHV teams
  with no assignment.

This is needed for completeness reporting because configured CHVs without
submissions and configured CHVs without assignments are data-completeness
conditions. These rows are not submitted work and must not be used as zero work
facts.

Submitted-work facts should join only assignment rows:

```sql
... JOIN iccm_work.chv_assignment_roster r
  ON r.assignment_uid = fact.assigned_assignment_uid
 AND r.assignment_scope_type = 'assignment'
```

Completeness can use `assignment_scope_key` for both assigned and unassigned
CHV teams.

## Reconciliation

| metric | count |
| --- | ---: |
| source CHV teams | 2,048 |
| source assignment rows | 2,670 |
| source active assignment rows | 2,666 |
| source deleted assignment rows | 4 |
| source teams without any assignment | 29 |
| roster rows | 2,699 |
| roster assignment rows | 2,670 |
| roster active assignment rows | 2,666 |
| roster deleted assignment rows | 4 |
| roster team-without-assignment rows | 29 |
| roster distinct teams | 2,048 |
| roster distinct catchments | 2,406 |
| roster distinct districts | 75 |

The row count reconciles as:

```text
2,670 assignment rows + 29 team_without_assignment rows = 2,699 roster rows
```

## Integrity Checks

Clean checks:

| check | count |
| --- | ---: |
| duplicate `assignment_scope_key` | 0 |
| duplicate `assignment_uid` | 0 |
| assignment rows missing catchment | 0 |
| assignment rows missing district | 0 |
| assignment rows missing governorate | 0 |
| teams with duplicate CHV code | 0 |

Org-unit hierarchy for all assignment rows:

| catchment level | parent level | district level | rows |
| ---: | ---: | ---: | ---: |
| 5 | 4 | 3 | 2,670 |

Governorate rollup is level 2 for all assignment rows.

## Quality Flags To Carry Forward

These are real source conditions, not build failures:

| condition | count |
| --- | ---: |
| teams without user | 1 |
| teams with many users | 31 |
| rows on teams with many users | 39 |
| teams with many active assignments | 622 |
| rows on teams with many active assignments | 1,269 |
| catchments with many active CHV assignments | 226 |
| rows on catchments with many active CHV assignments | 489 |
| disabled teams | 0 |

The one team without a user is:

| chv_team_code | chv_team_name | assignment_scope_type |
| --- | --- | --- |
| `290832` | `chv_290832` | `assignment` |

The 29 `team_without_assignment` rows are all enabled teams and each has one
user.

## Downstream Rules

- `chv_submitted_work_fact` should enrich from roster by `assignment_uid` only.
- `chv_completeness_fact` should use `assignment_scope_key` so unassigned CHV
  teams can appear as completeness issues.
- Multiple assignments per CHV team are preserved because one CHV team may have
  one or more catchments.
- Multiple CHVs per catchment are flagged but not collapsed.
- Roster rows must not be interpreted as submitted work activity.

## Task 3 Completion

Task 3 is complete.

Next task:

- Task 4: build `iccm_work.chv_submitted_work_fact`.

Task 4 remains gated by the Task 0 pivot freshness finding unless the pivot is
refreshed or an explicit freshness exception strategy is accepted.
