# ITN operations dashboards (roadmap B7): provisional drafts and asset registry

The Superset dashboards here are provisional working drafts, used to learn how the information is used while teams
are in the field. Their layouts and charts follow the legacy campaign reports and are not the design, which is a later
task of its own (roadmap guardrail "Model and presentation", B10). What carries forward is the analytical layer under them:
the datasets, metrics, descriptions and filters, whose rules come from the
[contract](../ITN_OPERATIONAL_ANALYTICS_CONTRACT.md). Findings for the design pass are collected in
[DESIGN_NOTES.md](DESIGN_NOTES.md).

**Status:** unpublished drafts, created on 2026-11-24 by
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

## Metrics and descriptions

Each metric lives once, on its dataset, in `DATASETS` of the apply script: its expression and its description in
English and Arabic. Ratios divide sums. A count of a flag takes its description from the flag column, so a rule and
its thresholds are not written twice.

Column headers and the text shown when hovering a header come from `itn_column_text`, published from
[inputs/itn_column_descriptions.csv](../inputs/README.md) (roadmap guardrail "Column and metric descriptions"). After
the texts change, rerun the apply script; the validator reports any column whose description is out of date.

## Native filters

The filters use the same column names on every dataset: phase, governorate, district, warehouse, supervisor_team,
team_code, planned_day and officer_code. Their names and descriptions are the columns' texts, in English and Arabic.

Training uploads and declared tests are left out by default: `before_start = false` on visits and households.
Progress already leaves them out.

## Charts in the drafts

What the provisional layout shows today; not a design.


1. **As of:** the newest submission time and the refresh finish time, from the refresh log, so a stalled sync shows
   as an old submission time beside a recent refresh (contract, As of). Beside it, **uploads open:** the go-live per
   phase as DataRun applies it. Until it passes, nothing counts as late.
2. **Coverage:** shares by state, per phase and district (stacked bars), with drill-down to the shares.
3. **Behind plan:** the shares that are late starting, overrunning or left behind.
   - Columns: team, supervisor, officer, locality, start and expected end (day and date), last report, remaining
     nets.
   - This is the officer's working list.
4. **Nets against expected:** expected nets by day against nets given by workday, per phase (B3).
5. **Quantities against plan:** by district, warehouse, supervisor and team.
   - Ratios are highlighted by the plan bands in `itn_parameter`.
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
| Dataset `itn_locality_progress` | 218 | 2026-11-24 | Progress per route share |
| Dataset `itn_visit_fact` | 219 | 2026-11-24 | Visits |
| Dataset `itn_household_fact` | 220 | 2026-11-24 | Household rows and their checks |
| Dataset `itn_team_progress` | 226 | 2026-11-25 | Team pace and forecast |
| Dataset `itn_household_pair` | 229 | 2026-11-25 | Candidate duplicate pairs |
| Dataset `itn_refresh_log` | 221 | 2026-11-24 | Refresh runs ("as of") |
| Charts | 880–893, 908–910, 916–917 | 2026-11-24, 2026-11-25 | As of, uploads open, four KPIs, coverage, behind plan, quantities, expected and given by day, teams short of days, forecast by supervisor and by team, team pace, household checks, likely pairs, pairs to check, household candidates detail |
| Review copy `itn-2026-operations-review` | 210 | 2026-11-24 | Unpublished; datasets 222–225, 227 and 228 on `itn_review`; charts 894–907 and 911–915 |

The live facts stay empty until uploads open, so the live draft shows the plan only; the review copy shows a phase in
progress.
