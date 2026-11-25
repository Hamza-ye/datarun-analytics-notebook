# ITN operations dashboard (roadmap B7): specification and asset registry

This is the specification for the Superset dashboard the operation room uses while teams are in the field. Its
rules come from the [contract](../ITN_OPERATIONAL_ANALYTICS_CONTRACT.md) and the [roadmap](../ITN_ANALYTICS_ROADMAP.md)
(B2, B3, B7).

**Status:** an unpublished review draft, created on 2026-11-24 by
[apply_itn_operations_dashboard.py](apply_itn_operations_dashboard.py) and checked by
[validate_itn_operations_dashboard.py](validate_itn_operations_dashboard.py).

- **How it was built:** Python inside the Superset app context, like the other activities' dashboards. The owner
  ruled out the Superset MCP, whose capabilities are incomplete.
- **How to run it:**

  ```bash
  ssh nmcp@k8s-api.lab "kubectl -n superset exec -i deploy/superset -- python -" < activities/itn/dashboards/apply_itn_operations_dashboard.py
  ssh nmcp@k8s-api.lab "kubectl -n superset exec -i deploy/superset -- python -" < activities/itn/dashboards/validate_itn_operations_dashboard.py
  ```

- **Publication:** the dashboard stays unpublished until the owner approves it. Changes go through the scripts,
  which are idempotent.
- **Review copy:** the same dashboard on past campaigns replayed on the 2026 route, so it can be reviewed before real
  uploads exist (roadmap guardrail "Test and review data").
  - `itn.py review-data` builds the `itn_review` schema from the conformed household histories on the external drive.
    Each 2026 village replays its latest past campaign (Mar 2024, Dec 2023 or 2021-22): its 2026 team reports it from
    its 2026 planned day, with the past statuses, days and households, including rows the past review removed.
    Phase 1 shows on its fourth day. Villages without a past record show no report. How it maps:
    [itn_review.py](../scripts/itn_review.py).
  - The data is frozen when it is built; rerun it to move it to a new day. `--complete` keeps every upload (all phases
    as if finished); `--generated` builds hash-generated uploads when the drive is absent.
  - `--review` after `python -` makes both scripts work on that copy: its own datasets on `itn_review`, charts marked
    `[review data]`, and the slug `itn-2026-operations-review`. Changes to the specification are applied to both.

## Datasets

Each dataset is a bare `SELECT *`, so filters and drill-down reach the rows. Each metric lives once, on its dataset.

| Dataset | SQL | Grain |
| --- | --- | --- |
| ITN progress | `SELECT * FROM itn_work.itn_locality_progress` | route share |
| ITN visits | `SELECT * FROM itn_work.itn_visit_fact` | visit |
| ITN households | `SELECT * FROM itn_work.itn_household_fact` | household row |
| ITN teams | `SELECT * FROM itn_work.itn_team_progress` | field team with a plan share |
| ITN duplicate pairs | `SELECT * FROM itn_work.itn_household_pair` | candidate pair of household rows |
| ITN refresh log | `SELECT * FROM itn_work.itn_refresh_log` | refresh run |

**Cache timeout:** 600 s, no longer than the refresh interval.

## Metrics

Ratios divide sums.

**ITN progress**

- **Counts:**
  - shares: `COUNT(*)`;
  - each state: `SUM(CASE WHEN coverage_state = 'done' THEN 1 ELSE 0 END)`, and likewise for the others;
  - late start, overrunning and left behind: `SUM(CASE WHEN late_start THEN 1 ELSE 0 END)`, and so on.
- **Share done:** done shares ÷ `COUNT(*)`.
- **Nets against plan:** `SUM(nets_given) / NULLIF(SUM(planned_nets), 0)`; people likewise.
- **Households against list:** `SUM(households) / NULLIF(SUM(listed_households), 0)`.
- **Remaining need:** `SUM(remaining_nets)`.
- **Expected by day:** `SUM(expected_nets_d1)` … `SUM(expected_nets_d6)`, and likewise for people.
- **Days at past pace:** `SUM(planned_people) / NULLIF(SUM(planned_people / days_at_past_pace), 0)`, per team.

**ITN households**

- **Totals:** households `COUNT(*)`, nets `SUM(nets)`, people `SUM(population)`.
- **People per net:** `SUM(population) / NULLIF(SUM(nets), 0)`.
- **Shares of people:**
  - under-5: `SUM(children_male + children_female) / NULLIF(SUM(population), 0)`;
  - pregnant women and females likewise.
- **New households:** `SUM(CASE WHEN list_status = 'new' THEN 1 ELSE 0 END) / COUNT(*)`.
- **Candidate counts:** one `SUM(CASE WHEN flag_… THEN 1 ELSE 0 END)` per flag column.

**ITN teams**

- **Counts:** teams `COUNT(*)`; short of days by people `SUM(CASE WHEN short_people THEN 1 ELSE 0 END)`, and by nets.
- **Spare and short days:** `SUM(GREATEST(spare_days, 0))` and `SUM(LEAST(spare_days, 0))`.
- **Remaining people:** `SUM(remaining_people)`; pace per team-workday `SUM(people_reached) / NULLIF(SUM(workdays), 0)`.

**ITN visits**

- **Counts:** visits `COUNT(*)`.
- **Late reports:** `SUM(CASE WHEN late_hours > 24 THEN 1 ELSE 0 END)`.
- **Different day:** `SUM(CASE WHEN different_day THEN 1 ELSE 0 END)`.
- **Training and tests:** `SUM(CASE WHEN before_start THEN 1 ELSE 0 END)`.

## Native filters

The filters use the same column names on every dataset: phase, governorate, district, warehouse, supervisor_team,
team_code, planned_day and officer_code. Labels are in Arabic and English.

Training uploads and declared tests are left out by default: `before_start = false` on visits and households.
Progress already leaves them out.

## Charts (P0)

1. **As of:**
   - the newest submission time and the last successful refresh, from the refresh log;
   - with a warning when the newest sync is older than 2 hours;
   - beside it, **uploads open:** the go-live per phase as DataRun applies it. Until it passes, nothing counts as
     late.
2. **Coverage:** shares by state, per phase and district (stacked bars), with drill-down to the shares.
3. **Behind plan:** the shares that are late starting, overrunning or left behind.
   - Columns: team, supervisor, officer, locality, start and expected end (day and date), last report, remaining
     nets.
   - This is the officer's working list.
4. **Nets against expected:** expected nets by day against nets given by workday, per phase (B3).
5. **Quantities against plan:** by district, warehouse, supervisor and team.
   - Ratios are highlighted by the 90–105% and 80–120% bands from `itn_parameter`.
6. **Team pace and forecast (B3):**
   - nets, households and people per team per workday;
   - teams short of days, and spare and short days per supervisor and warehouse, from `itn_team_progress`;
   - per team: days left against the days its remaining people, nets and households need at its pace so far (people
     use the district's past pace before the team has one), shortest first.
7. **Household checks:** candidate and plausibility counts by flag, built on the households dataset so Drill to
   Detail reaches the rows. Group keys list each group together.

## Assets

| Asset | Superset id | Created | Notes |
| --- | --- | --- | --- |
| Dashboard `itn-2026-operations` | 209 | 2026-11-24 | Unpublished draft for review |
| Dataset `itn_locality_progress` | 218 | 2026-11-24 | 29 metrics |
| Dataset `itn_visit_fact` | 219 | 2026-11-24 | 5 metrics |
| Dataset `itn_household_fact` | 220 | 2026-11-24 | 27 metrics: 8 named, plus one count per flag column |
| Dataset `itn_team_progress` | 226 | 2026-11-25 | 7 metrics |
| Dataset `itn_refresh_log` | 221 | 2026-11-24 | 1 metric |
| Charts | 880–893, 908–910 | 2026-11-24, 2026-11-25 | As of, uploads open, four KPIs, coverage, behind plan, quantities, expected and given by day, teams short of days, forecast by supervisor and by team, team pace, household checks and detail |
| Review copy `itn-2026-operations-review` | 210 | 2026-11-24 | Unpublished; datasets 222–225 and 227 on `itn_review`; charts 894–907 and 911–913 |

The live facts stay empty until uploads open, so the live draft shows the plan only; the review copy shows a phase in
progress.
