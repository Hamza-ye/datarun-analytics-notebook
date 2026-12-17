-- ITN progress per route share (roadmap B1): one row per plan-carrying assignment, and one per assigned locality that
-- has none (its first assignment stands for it). A share is a locality, except where the route splits one between
-- teams; each team's DONE then covers its own share.
-- Contract: activities/itn/ITN_OPERATIONAL_ANALYTICS_CONTRACT.md (One current status per route share, Metric
-- catalogue). Materialized because B8.0 measured it slow as a view under concurrent Excel load (itn011).
-- itn_refresh() refreshes it on every run, including runs without new source rows, so its date comparisons (late
-- start, overrunning, left behind) are made at refresh time and move with the clock.
-- Psql variables: tgt.
-- Column labels and descriptions: inputs/itn_column_descriptions.csv, set as comments by step 48.

\set ON_ERROR_STOP on
BEGIN;
SET LOCAL statement_timeout = '15min';
SET LOCAL enable_nestloop = off;

-- It was first built as a plain view; drop whichever form exists before creating the materialized view.
SELECT format('DROP %s IF EXISTS %I.itn_locality_progress CASCADE',
              CASE c.relkind WHEN 'm' THEN 'MATERIALIZED VIEW' ELSE 'VIEW' END, n.nspname)
FROM pg_class c JOIN pg_namespace n ON n.oid = c.relnamespace
WHERE n.nspname = :'tgt' AND c.relname = 'itn_locality_progress' \gexec

CREATE MATERIALIZED VIEW :"tgt".itn_locality_progress AS
WITH ctx AS (
    SELECT c.*,
           count(*) FILTER (WHERE c.has_plan) OVER (PARTITION BY c.locality_uid) AS plan_shares,
           row_number() OVER (PARTITION BY c.locality_uid
                              ORDER BY c.planned_day NULLS LAST, c.assignment_created_at, c.assignment_uid) AS rank_any
    FROM :"tgt".itn_assignment_context c
),
share AS (
    SELECT * FROM ctx WHERE has_plan OR (plan_shares = 0 AND rank_any = 1)
),
v AS (  -- visits that count: training uploads and declared tests are left out (contract, Training and tests)
    SELECT * FROM :"tgt".itn_visit_fact WHERE NOT before_start
),
share_visit AS (  -- on a split locality only the share's own team sets its status
    SELECT s.assignment_uid AS share_key, v.team_uid, v.status, v.coverage_state, v.finished_at, v.received_at,
           v.submission_uid, v.workday
    FROM share s
    JOIN v ON v.share_assignment_uid = s.assignment_uid
    WHERE s.plan_shares <= 1 OR v.team_uid = s.team_uid
),
team_latest AS (  -- each team's latest report on the share
    SELECT DISTINCT ON (share_key, team_uid) *
    FROM share_visit
    ORDER BY share_key, team_uid, finished_at DESC NULLS LAST, received_at DESC NULLS LAST, submission_uid DESC
),
latest AS (  -- the latest team report; a REASSIGNED or MERGED counts only while no other team's has another status
    SELECT DISTINCT ON (share_key) share_key, status, coverage_state, finished_at AS last_report_at,
           workday AS last_workday
    FROM team_latest
    ORDER BY share_key, (upper(coalesce(status, '')) IN ('REASSIGNED', 'MERGED')), finished_at DESC NULLS LAST,
             received_at DESC NULLS LAST, submission_uid DESC
),
reporting AS (
    SELECT share_key, count(*) AS visits, count(DISTINCT team_uid) AS reporting_teams,
           min(workday) AS first_workday, count(DISTINCT workday) AS days_reported  -- as the legacy Facts sheets kept them
    FROM share_visit
    GROUP BY share_key
),
qty AS (  -- quantities of every counted visit mapped to the share, whichever team submitted it
    SELECT v.share_assignment_uid AS share_key, count(h.household_row_id) AS households, sum(h.nets) AS nets_given,
           sum(h.population) AS people_reached,
           count(*) FILTER (WHERE h.list_status = 'listed') AS households_listed,
           count(*) FILTER (WHERE h.list_status = 'new') AS households_new,
           count(*) FILTER (WHERE h.to_check) AS households_to_check,
           count(*) FILTER (WHERE h.flag_family_split) AS family_split_households,
           count(*) FILTER (WHERE h.flag_family_split_son_new) AS son_new_households,
           sum(coalesce(h.children_male, 0) + coalesce(h.children_female, 0)) AS children,
           sum(h.female_population) AS females
    FROM v
    JOIN :"tgt".itn_household_fact h ON h.submission_uid = v.submission_uid
    GROUP BY v.share_assignment_uid
),
pairs AS (  -- duplicate pairs, counted on the share of the pair's first household
    SELECT v.share_assignment_uid AS share_key,
           count(DISTINCT p.pair_key) FILTER (WHERE p.likely_duplicate) AS likely_pairs,
           count(DISTINCT p.pair_key) FILTER (WHERE p.possible_duplicate) AS possible_pairs
    FROM :"tgt".itn_household_pair p
    JOIN v ON v.submission_uid = p.submission_uid_a
    GROUP BY v.share_assignment_uid
),
village AS (  -- the village as a whole, for its list: households recorded on any of its shares, and whether all are done
    SELECT s.locality_uid, sum(coalesce(q.households, 0)) AS households, bool_and(l.coverage_state = 'done') AS done,
           coalesce(min(ls.listed_served), 0) AS listed_served
    FROM share s
    LEFT JOIN qty q ON q.share_key = s.assignment_uid
    LEFT JOIN latest l ON l.share_key = s.assignment_uid
    LEFT JOIN (SELECT entry_locality_uid AS locality_uid, count(DISTINCT entry_uid) AS listed_served
               FROM :"tgt".itn_household_fact
               WHERE NOT before_start AND list_status = 'listed'
               GROUP BY 1) ls ON ls.locality_uid = s.locality_uid
    GROUP BY s.locality_uid
),
team_last AS (  -- each team's latest counted report anywhere: "left behind" and the workday fallback before dates
    SELECT team_uid, max(finished_at) AS last_report_at, max(workday) AS last_workday
    FROM v
    GROUP BY team_uid
),
par AS (  -- thresholds (contract, Thresholds)
    SELECT max(value::numeric) FILTER (WHERE parameter = 'plan_ratio_low') AS ratio_low,
           max(value::numeric) FILTER (WHERE parameter = 'plan_ratio_high') AS ratio_high,
           max(value::numeric) FILTER (WHERE parameter = 'plan_ratio_wide_low') AS wide_low,
           max(value::numeric) FILTER (WHERE parameter = 'plan_ratio_wide_high') AS wide_high,
           max(value::numeric) FILTER (WHERE parameter = 'people_per_net_low') AS ppn_low,
           max(value::numeric) FILTER (WHERE parameter = 'people_per_net_high') AS ppn_high,
           max(value::numeric) FILTER (WHERE parameter = 'people_per_net_strong_low') AS ppn_strong_low,
           max(value::numeric) FILTER (WHERE parameter = 'people_per_net_strong_high') AS ppn_strong_high,
           max(value::numeric) FILTER (WHERE parameter = 'village_check_min_households') AS village_min,
           max(value::numeric) FILTER (WHERE parameter = 'team_behind_points') AS behind_points
    FROM :"tgt".itn_parameter
),
team_route AS (  -- each team's route as a whole: its plan, people reached on its shares, and days gone by
    SELECT s.team_uid, sum(s.planned_people) AS plan_people, sum(coalesce(q.people_reached, 0)) AS reached_people,
           min(s.planned_day) AS first_day, max(s.expected_end_day) AS last_day,
           min(s.start_date - (s.planned_day - 1)) AS day1_date
    FROM share s
    LEFT JOIN qty q ON q.share_key = s.assignment_uid
    WHERE s.has_plan
    GROUP BY s.team_uid
),
team_run AS (  -- the running total against an even split of the route over its days (itn025): by the evening of a
               -- day, that many sixths of the plan. Before dates exist, the team's latest reported workday counts.
    SELECT r.team_uid, r.reached_people / nullif(r.plan_people, 0) AS reached_of_plan,
           least(e.days_gone::numeric / nullif(r.last_day - r.first_day + 1, 0), 1) AS expected_of_plan,
           e.days_gone, (r.last_day - r.first_day + 1) AS route_days
    FROM team_route r
    LEFT JOIN team_last tl ON tl.team_uid = r.team_uid
    CROSS JOIN LATERAL (
        SELECT CASE WHEN r.day1_date IS NOT NULL
                    THEN least(greatest((now() AT TIME ZONE 'Asia/Aden')::date - r.day1_date, 0), 6)
                    ELSE least(coalesce(tl.last_workday, 0), 6) END AS days_gone
    ) e
)
SELECT
    s.assignment_uid AS share_key,
    s.locality_uid,
    s.locality_code,
    s.locality_name,
    s.phase,
    s.governorate,
    s.district,
    s.subdistrict,
    s.warehouse,
    s.supervisor_team,
    s.supervisor_user_names,
    s.team_code,
    s.team_name,
    s.team_user_names,
    s.officer_code,
    s.planned_day,
    s.expected_end_day,
    s.start_date,
    s.expected_end_date,
    s.go_live_at,
    s.uploads_open,
    s.has_plan,
    (s.plan_shares > 1) AS split,
    s.planned_nets,
    s.planned_people,
    s.listed_households,
    s.past_pace_people,
    s.days_at_past_pace,
    coalesce(r.visits, 0) AS visits,
    coalesce(r.reporting_teams, 0) AS reporting_teams,
    r.first_workday,
    coalesce(r.days_reported, 0) AS days_reported,
    coalesce(q.households, 0) AS households,
    coalesce(q.nets_given, 0) AS nets_given,
    coalesce(q.people_reached, 0) AS people_reached,
    coalesce(q.households_listed, 0) AS households_listed,
    coalesce(q.households_new, 0) AS households_new,
    round(q.households_new::numeric / nullif(q.households, 0), 3) AS new_of_households,
    coalesce(q.households_to_check, 0) AS households_to_check,
    coalesce(q.family_split_households, 0) AS family_split_households,
    coalesce(q.son_new_households, 0) AS son_new_households,
    coalesce(pr.likely_pairs, 0) AS likely_pairs,
    coalesce(pr.possible_pairs, 0) AS possible_pairs,
    round(q.nets_given / nullif(s.planned_nets, 0), 3) AS nets_of_plan,
    round(q.people_reached / nullif(s.planned_people, 0), 3) AS people_of_plan,
    round(q.people_reached::numeric / nullif(q.nets_given, 0), 2) AS people_per_net,
    -- the village's list, on its first share only, as listed_households (itn024)
    CASE WHEN s.listed_households > 0 THEN vl.listed_served ELSE 0 END AS listed_served,
    CASE WHEN s.listed_households > 0 AND vl.done THEN greatest(s.listed_households - vl.households, 0) ELSE 0 END
        AS households_short,
    CASE WHEN s.listed_households > 0 THEN round(vl.listed_served::numeric / s.listed_households, 3) END
        AS listed_served_of_list,
    round(tr.reached_of_plan, 3) AS team_reached_of_plan,
    round(tr.expected_of_plan, 3) AS team_expected_of_plan,
    tb.team_behind,
    -- a reason in words that holds for the village itself (itn025). Lateness belongs to the team (team_behind): before
    -- the route is over, a village not yet reached is mostly the team's order of work.
    CASE WHEN coalesce(s.uploads_open AND upper(l.status) = 'IN_PROGRESS' AND st.end_passed
                       AND tl.last_report_at > l.last_report_at, false) THEN 'left unfinished'
         WHEN dn.done AND coalesce(q.households, 0) = 0 THEN 'done without households'
         WHEN s.uploads_open AND NOT st.finished AND tb.route_over THEN 'not reached, route over'
    END AS attention,
    l.status,
    coalesce(l.coverage_state, 'no report') AS coverage_state,
    st.finished,
    l.last_report_at,
    l.last_workday,
    -- lateness counts only while uploads are open for the share's area (go-live rule)
    coalesce(s.uploads_open AND l.share_key IS NULL AND st.start_passed, false) AS late_start,
    coalesce(s.uploads_open AND NOT st.finished AND st.end_passed, false) AS overrunning,
    coalesce(s.uploads_open AND upper(l.status) = 'IN_PROGRESS' AND st.end_passed
             AND tl.last_report_at > l.last_report_at, false) AS left_behind,
    CASE WHEN st.finished THEN 0 ELSE greatest(coalesce(s.planned_nets, 0) - coalesce(q.nets_given, 0), 0) END
        AS remaining_nets,
    round(s.planned_nets * least(greatest((1 - s.planned_day + 1) / sp.span, 0), 1)) AS expected_nets_d1,
    round(s.planned_nets * least(greatest((2 - s.planned_day + 1) / sp.span, 0), 1)) AS expected_nets_d2,
    round(s.planned_nets * least(greatest((3 - s.planned_day + 1) / sp.span, 0), 1)) AS expected_nets_d3,
    round(s.planned_nets * least(greatest((4 - s.planned_day + 1) / sp.span, 0), 1)) AS expected_nets_d4,
    round(s.planned_nets * least(greatest((5 - s.planned_day + 1) / sp.span, 0), 1)) AS expected_nets_d5,
    round(s.planned_nets * least(greatest((6 - s.planned_day + 1) / sp.span, 0), 1)) AS expected_nets_d6,
    round(s.planned_people * least(greatest((1 - s.planned_day + 1) / sp.span, 0), 1)) AS expected_people_d1,
    round(s.planned_people * least(greatest((2 - s.planned_day + 1) / sp.span, 0), 1)) AS expected_people_d2,
    round(s.planned_people * least(greatest((3 - s.planned_day + 1) / sp.span, 0), 1)) AS expected_people_d3,
    round(s.planned_people * least(greatest((4 - s.planned_day + 1) / sp.span, 0), 1)) AS expected_people_d4,
    round(s.planned_people * least(greatest((5 - s.planned_day + 1) / sp.span, 0), 1)) AS expected_people_d5,
    round(s.planned_people * least(greatest((6 - s.planned_day + 1) / sp.span, 0), 1)) AS expected_people_d6,
    -- B4 village-level plausibility, on shares reported DONE (contract, Plausibility flags)
    coalesce(dn.done AND s.planned_nets > 0
             AND (q.nets_given / s.planned_nets < p.ratio_low OR q.nets_given / s.planned_nets > p.ratio_high), false)
        AS flag_nets_outside_band,
    coalesce(dn.done AND s.planned_nets > 0
             AND (q.nets_given / s.planned_nets < p.wide_low OR q.nets_given / s.planned_nets > p.wide_high), false)
        AS flag_nets_outside_wide_band,
    coalesce(dn.done AND s.planned_people > 0
             AND (q.people_reached / s.planned_people < p.ratio_low OR q.people_reached / s.planned_people > p.ratio_high), false)
        AS flag_people_outside_band,
    coalesce(dn.done AND s.planned_people > 0
             AND (q.people_reached / s.planned_people < p.wide_low OR q.people_reached / s.planned_people > p.wide_high), false)
        AS flag_people_outside_wide_band,
    coalesce(dn.done AND q.nets_given > 0
             AND (q.people_reached::numeric / q.nets_given < p.ppn_low OR q.people_reached::numeric / q.nets_given > p.ppn_high), false)
        AS flag_people_per_net,
    coalesce(dn.done AND q.nets_given > 0
             AND (q.people_reached::numeric / q.nets_given < p.ppn_strong_low
                  OR q.people_reached::numeric / q.nets_given > p.ppn_strong_high), false)
        AS flag_people_per_net_strong,
    (dn.done AND coalesce(q.households, 0) = 0) AS flag_done_empty,
    coalesce(dn.done AND q.households >= p.village_min AND coalesce(q.children, 0) = 0, false) AS flag_no_under5,
    coalesce(dn.done AND q.households >= p.village_min AND coalesce(q.females, 0) = 0, false) AS flag_no_female
FROM share s
LEFT JOIN latest l ON l.share_key = s.assignment_uid
LEFT JOIN reporting r ON r.share_key = s.assignment_uid
LEFT JOIN qty q ON q.share_key = s.assignment_uid
LEFT JOIN team_last tl ON tl.team_uid = s.team_uid
LEFT JOIN village vl ON vl.locality_uid = s.locality_uid
LEFT JOIN pairs pr ON pr.share_key = s.assignment_uid
LEFT JOIN team_run tr ON tr.team_uid = s.team_uid
CROSS JOIN LATERAL (
    SELECT coalesce(s.uploads_open AND tr.days_gone >= 1
                    AND tr.reached_of_plan < tr.expected_of_plan - (SELECT behind_points FROM par), false) AS team_behind,
           coalesce(tr.days_gone >= tr.route_days, false) AS route_over
) tb
CROSS JOIN par p
CROSS JOIN LATERAL (SELECT nullif(s.expected_end_day - s.planned_day + 1, 0)::numeric AS span) sp
CROSS JOIN LATERAL (SELECT coalesce(l.coverage_state = 'done', false) AS done) dn
CROSS JOIN LATERAL (
    SELECT coalesce(l.coverage_state IN ('done', 'not targeted') OR upper(l.status) = 'MERGED', false) AS finished,
           CASE WHEN s.start_date IS NOT NULL THEN s.start_date < (now() AT TIME ZONE 'Asia/Aden')::date
                ELSE tl.last_workday > s.planned_day END AS start_passed,
           CASE WHEN s.expected_end_date IS NOT NULL THEN s.expected_end_date < (now() AT TIME ZONE 'Asia/Aden')::date
                ELSE tl.last_workday > s.expected_end_day END AS end_passed
) st;

CREATE UNIQUE INDEX itn_locality_progress_share_key ON :"tgt".itn_locality_progress (share_key);
CREATE INDEX itn_locality_progress_supervisor_idx ON :"tgt".itn_locality_progress (supervisor_team);
CREATE INDEX itn_locality_progress_officer_idx ON :"tgt".itn_locality_progress (officer_code);
CREATE INDEX itn_locality_progress_team_idx ON :"tgt".itn_locality_progress (team_code);

COMMENT ON MATERIALIZED VIEW :"tgt".itn_locality_progress IS
  'ITN progress, one row per route share (key share_key, the share''s assignment uid): plan, quantities given, the '
  'current status from each team''s latest report, late start, overrunning, left behind, remaining need and nets and '
  'people expected by each day. Training uploads and declared tests are left out. Finished: done, not targeted or '
  'MERGED. Dates are compared in Yemen time at refresh time (every refresh run); before dates exist, the team''s '
  'latest reported workday is used. Lateness counts only while uploads are open for the share''s area.';

-- A plain view over the materialized view, for Excel's Power Query: its PostgreSQL navigation may list only
-- tables and views. Filters on the view still run in the database. Dropped and recreated with the view above.
CREATE VIEW :"tgt".itn_locality_progress_v AS SELECT * FROM :"tgt".itn_locality_progress;
COMMENT ON VIEW :"tgt".itn_locality_progress_v IS
  'The rows of itn_locality_progress (one per route share), as a plain view for Excel''s Power Query (roadmap B8).';

COMMIT;
