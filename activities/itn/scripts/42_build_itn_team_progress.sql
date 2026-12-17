-- ITN team progress and forecast (roadmap B3): one row per field team with a plan share. It holds the team's pace
-- so far, its days left in the phase, and the days its remaining planned people, nets and households need at that
-- pace. Before the team has a pace of its own, people use the district's past pace. So the operation room sees which
-- teams will not finish, and where teams with spare days can cover others (grouped by supervisor, warehouse and
-- district).
-- Contract: activities/itn/ITN_OPERATIONAL_ANALYTICS_CONTRACT.md (Metric catalogue: team daily target, forecast, spare
-- or short days, pace against past pace). A table rather than query-time metrics, because the forecast aggregates per
-- team first and per group second, and the dashboard, workbooks and briefing need the same numbers. Materialized and
-- refreshed with itn_locality_progress on every refresh run, so days left move with the clock.
-- Psql variables: tgt.
-- Column labels and descriptions: inputs/itn_column_descriptions.csv, set as comments by step 48.

\set ON_ERROR_STOP on
BEGIN;
SET LOCAL statement_timeout = '15min';

DROP MATERIALIZED VIEW IF EXISTS :"tgt".itn_team_progress CASCADE;
CREATE MATERIALIZED VIEW :"tgt".itn_team_progress AS
WITH share AS (  -- the team's own plan shares, with their progress
    SELECT p.*, c.team_uid
    FROM :"tgt".itn_locality_progress p
    JOIN :"tgt".itn_assignment_context c ON c.assignment_uid = p.share_key
    WHERE p.has_plan
),
plan AS (
    SELECT team_uid, min(team_code) AS team_code, min(team_name) AS team_name, min(phase) AS phase,
           min(supervisor_team) AS supervisor_team, min(officer_code) AS officer_code, min(warehouse) AS warehouse,
           min(team_user_names) AS team_user_names, min(supervisor_user_names) AS supervisor_user_names,
           mode() WITHIN GROUP (ORDER BY governorate) AS governorate,
           mode() WITHIN GROUP (ORDER BY district) AS district,
           count(*) AS shares,
           count(*) FILTER (WHERE coverage_state <> 'no report') AS shares_reported,
           count(*) FILTER (WHERE finished) AS shares_finished,
           sum(planned_nets) AS planned_nets, sum(planned_people) AS planned_people,
           sum(listed_households) AS listed_households, sum(listed_served) AS listed_served,
           min(planned_day) AS first_day, max(expected_end_day) AS last_day,
           sum(days_at_past_pace) AS days_at_past_pace,
           sum(remaining_nets) AS remaining_nets,
           sum(CASE WHEN finished THEN 0 ELSE greatest(coalesce(planned_people, 0) - people_reached, 0) END)
               AS remaining_people,
           sum(CASE WHEN finished THEN 0 ELSE greatest(listed_households - households, 0) END) AS remaining_households,
           min(start_date - (planned_day - 1)) AS day1_date,  -- the team's day 1, after any go-live shift
           min(team_reached_of_plan) AS reached_of_plan, min(team_expected_of_plan) AS expected_of_plan,
           bool_or(team_behind) AS behind,
           bool_or(uploads_open) AS uploads_open
    FROM share
    GROUP BY team_uid
),
own AS (  -- what the team itself reported, wherever: counted household rows only
    SELECT team_uid, count(DISTINCT workday) AS workdays, max(workday) AS last_workday, count(*) AS households,
           sum(population) AS people, sum(nets) AS nets,
           count(*) FILTER (WHERE list_status = 'new') AS households_new,
           count(*) FILTER (WHERE to_check) AS households_to_check,
           count(*) FILTER (WHERE flag_family_split) AS family_split_households
    FROM :"tgt".itn_household_fact
    WHERE NOT before_start
    GROUP BY team_uid
),
team_pairs AS (  -- duplicate pairs whose first household the team recorded
    SELECT h.team_uid, count(DISTINCT p.pair_key) FILTER (WHERE p.likely_duplicate) AS likely_pairs,
           count(DISTINCT p.pair_key) FILTER (WHERE p.possible_duplicate) AS possible_pairs
    FROM :"tgt".itn_household_pair p
    JOIN :"tgt".itn_household_fact h ON h.household_row_id = p.household_row_id_a
    GROUP BY h.team_uid
),
t AS (
    SELECT p.*, coalesce(o.workdays, 0) AS workdays, o.last_workday, coalesce(o.households, 0) AS households,
           coalesce(o.people, 0) AS people_reached, coalesce(o.nets, 0) AS nets_given,
           coalesce(o.households_new, 0) AS households_new, coalesce(o.households_to_check, 0) AS households_to_check,
           coalesce(o.family_split_households, 0) AS family_split_households,
           coalesce(tp.likely_pairs, 0) AS likely_pairs, coalesce(tp.possible_pairs, 0) AS possible_pairs,
           p.planned_people / nullif(p.days_at_past_pace, 0) AS past_pace_people,
           CASE WHEN p.day1_date IS NOT NULL
                THEN 6 - least(greatest((now() AT TIME ZONE 'Asia/Aden')::date - p.day1_date, 0), 6)
                ELSE 6 - least(coalesce(o.last_workday, 0), 6) END AS days_left,
           o.people::numeric / nullif(o.workdays, 0) AS pace_people,
           o.nets::numeric / nullif(o.workdays, 0) AS pace_nets,
           o.households::numeric / nullif(o.workdays, 0) AS pace_households
    FROM plan p
    LEFT JOIN own o ON o.team_uid = p.team_uid
    LEFT JOIN team_pairs tp ON tp.team_uid = p.team_uid
)
SELECT
    team_uid, team_code, team_name, team_user_names, phase, governorate, district, warehouse, supervisor_team,
    supervisor_user_names, officer_code,
    shares, shares_reported, shares_finished,
    planned_nets, planned_people, listed_households, listed_served,
    first_day, last_day, (last_day - first_day + 1) AS route_days,
    round(days_at_past_pace, 1) AS days_at_past_pace,
    round(planned_nets / nullif(last_day - first_day + 1, 0)) AS daily_target_nets,
    round(planned_people / nullif(last_day - first_day + 1, 0)) AS daily_target_people,
    uploads_open, day1_date, days_left, reached_of_plan, expected_of_plan, behind,
    workdays, last_workday, households, people_reached, nets_given,
    households_new, round(households_new::numeric / nullif(households, 0), 3) AS new_of_households,
    round(listed_served::numeric / nullif(listed_households, 0), 3) AS listed_served_of_list,
    households_to_check, round(households_to_check::numeric / nullif(households, 0), 3) AS to_check_of_households,
    family_split_households, likely_pairs, possible_pairs,
    remaining_nets, remaining_people, remaining_households,
    round(pace_people, 1) AS pace_people, round(pace_nets, 1) AS pace_nets, round(pace_households, 1) AS pace_households,
    round(past_pace_people, 1) AS past_pace_people,
    CASE WHEN pace_people IS NOT NULL THEN 'so far' WHEN past_pace_people IS NOT NULL THEN 'past' END AS pace_source,
    round(pace_people / nullif(past_pace_people, 0), 2) AS pace_against_past,
    round(remaining_people / nullif(coalesce(pace_people, past_pace_people), 0), 1) AS days_needed_people,
    round(remaining_nets / nullif(pace_nets, 0), 1) AS days_needed_nets,
    round(remaining_households / nullif(pace_households, 0), 1) AS days_needed_households,
    round(days_left - remaining_people / nullif(coalesce(pace_people, past_pace_people), 0), 1) AS spare_days,
    coalesce(remaining_people / nullif(coalesce(pace_people, past_pace_people), 0) > days_left, false) AS short_people,
    coalesce(remaining_nets / nullif(pace_nets, 0) > days_left, false) AS short_nets,
    coalesce(remaining_households / nullif(pace_households, 0) > days_left, false) AS short_households
FROM t;

CREATE UNIQUE INDEX itn_team_progress_team_uid ON :"tgt".itn_team_progress (team_uid);
CREATE INDEX itn_team_progress_supervisor_idx ON :"tgt".itn_team_progress (supervisor_team);
CREATE INDEX itn_team_progress_officer_idx ON :"tgt".itn_team_progress (officer_code);

COMMENT ON MATERIALIZED VIEW :"tgt".itn_team_progress IS
  'ITN team progress and forecast, one row per field team with a plan share (key team_uid): plan and route days, pace '
  'so far (people, nets and households per reported workday, counted rows only), days left in the phase, the days the '
  'remaining plan needs at that pace, and spare or short days. Refreshed with itn_locality_progress on every run.';

-- A plain view over the materialized view, for Excel's Power Query: its PostgreSQL navigation may list only
-- tables and views. Filters on the view still run in the database. Dropped and recreated with the view above.
CREATE VIEW :"tgt".itn_team_progress_v AS SELECT * FROM :"tgt".itn_team_progress;
COMMENT ON VIEW :"tgt".itn_team_progress_v IS
  'The rows of itn_team_progress (one per field team), as a plain view for Excel''s Power Query (roadmap B8).';

COMMIT;
