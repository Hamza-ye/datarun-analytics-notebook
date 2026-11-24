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

## Datasets

Each dataset is a bare `SELECT *`, so filters and drill-down reach the rows. Each metric lives once, on its dataset.

| Dataset | SQL | Grain |
| --- | --- | --- |
| ITN progress | `SELECT * FROM itn_work.itn_locality_progress` | route share |
| ITN visits | `SELECT * FROM itn_work.itn_visit_fact` | visit |
| ITN households | `SELECT * FROM itn_work.itn_household_fact` | household row |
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
   - with a warning when the newest sync is older than 2 hours.
2. **Coverage:** shares by state, per phase and district (stacked bars), with drill-down to the shares.
3. **Behind plan:** the shares that are late starting, overrunning or left behind.
   - Columns: team, supervisor, locality, start and expected end, last report, remaining nets.
   - This is the officer's working list.
4. **Nets against expected:** expected nets by day against nets given by workday, per phase (B3).
5. **Quantities against plan:** by district, warehouse, supervisor and team.
   - Ratios are highlighted by the 90–105% and 80–120% bands from `itn_parameter`.
6. **Team pace and forecast:**
   - nets, households and people per team per workday;
   - days left against days needed at the pace so far (or at past pace), grouped by supervisor and warehouse (B3).
7. **Household checks:** candidate and plausibility counts by flag, built on the households dataset so Drill to
   Detail reaches the rows. Group keys list each group together.

## Assets

| Asset | Superset id | Created | Notes |
| --- | --- | --- | --- |
| Dashboard `itn-2026-operations` | 209 | 2026-11-24 | Unpublished draft for review |
| Dataset `itn_locality_progress` | 218 | 2026-11-24 | 28 metrics |
| Dataset `itn_visit_fact` | 219 | 2026-11-24 | 5 metrics |
| Dataset `itn_household_fact` | 220 | 2026-11-24 | 26 metrics: 8 named, plus one count per flag column |
| Dataset `itn_refresh_log` | 221 | 2026-11-24 | 1 metric |
| Charts | 880–892 | 2026-11-24 | As of, four KPIs, coverage, behind plan, quantities, expected and given by day, team pace, household checks and detail |

The validator found all 60 metrics running and all 13 charts attached. The household facts are still empty, so most
charts show the plan only until uploads arrive.
