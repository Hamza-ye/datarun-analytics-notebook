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
