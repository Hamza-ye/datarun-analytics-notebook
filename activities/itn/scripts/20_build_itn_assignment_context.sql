-- The ITN input interface (roadmap A3): the calendar and one row per active locality assignment of ITNS2026.
-- Contract: activities/itn/ITN_OPERATIONAL_ANALYTICS_CONTRACT.md (Inputs, Calendar). Every plan input reaches the
-- analytics through itn_assignment_context; its sources may change behind it, its columns and key do not.
-- Psql variables: src (source schema: public, or itn_rehearsal_src), tgt (target schema), activity_uid.

\set ON_ERROR_STOP on
BEGIN;
SET LOCAL statement_timeout = '5min';

-- Each phase's distribution-day dates. Rows of itn_parameter win. With no phase-1 rows, phase 1 runs on
-- consecutive days from activity.start_date, which is stored in UTC and dated in Yemen time (UTC+3).
CREATE OR REPLACE VIEW :"tgt".itn_distribution_day AS
SELECT p.phase, p.day, p.value::date AS distribution_date, 'itn_parameter'::text AS date_source
FROM :"tgt".itn_parameter p
WHERE p.parameter = 'distribution_date'
UNION ALL
SELECT 1::smallint, d::smallint, ((a.start_date AT TIME ZONE 'UTC') AT TIME ZONE 'Asia/Aden')::date + (d - 1),
       'activity.start_date'
FROM :"src".activity a
CROSS JOIN generate_series(1, 6) AS d
WHERE a.uid = :'activity_uid'
  AND a.start_date IS NOT NULL
  AND NOT EXISTS (SELECT 1 FROM :"tgt".itn_parameter p WHERE p.parameter = 'distribution_date' AND p.phase = 1);

COMMENT ON VIEW :"tgt".itn_distribution_day IS
  'ITN calendar: one row per phase and distribution day with its date. Rows of itn_parameter (distribution_date) '
  'win; otherwise phase 1 runs on consecutive days from activity.start_date (contract, Calendar).';

CREATE OR REPLACE VIEW :"tgt".itn_assignment_context AS
WITH act AS (
    SELECT a.id AS activity_id, a.uid AS activity_uid
    FROM :"src".activity a
    WHERE a.uid = :'activity_uid'
),
asg AS (  -- active assignments of the activity, at any level
    SELECT s.uid AS assignment_uid, s.team_id, s.org_unit_id, s.start_day::smallint AS start_day, s.forms,
           s.created_date,
           CASE WHEN s.properties_map ~ '^\s*\{.*\S.*\}\s*$' THEN s.properties_map::jsonb END AS pm,
           ou.level, ou.uid AS org_unit_uid, ou.code AS org_unit_code, ou.name AS org_unit_name, ou.parent_id,
           act.activity_uid
    FROM :"src".assignment s
    JOIN act ON act.activity_id = s.activity_id
    JOIN :"src".org_unit ou ON ou.id = s.org_unit_id
    WHERE NOT coalesce(s.deleted, false)
      AND s.deleted_at IS NULL
),
loc AS (  -- locality assignments with their plan values
    SELECT asg.*,
           CASE WHEN pm ->> 'itns' ~ '^\d+(\.\d+)?$' THEN (pm ->> 'itns')::numeric END AS planned_nets,
           CASE WHEN pm ->> 'population' ~ '^\d+(\.\d+)?$' THEN (pm ->> 'population')::numeric END AS planned_people,
           CASE WHEN pm ->> 'phase' ~ '^[1-3]$' THEN (pm ->> 'phase')::smallint END AS plan_phase,
           CASE WHEN pm ->> 'latitude' ~ '^-?\d+(\.\d+)?$' THEN (pm ->> 'latitude')::numeric END AS latitude,
           CASE WHEN pm ->> 'longitude' ~ '^-?\d+(\.\d+)?$' THEN (pm ->> 'longitude')::numeric END AS longitude
    FROM asg
    WHERE level = 5
),
plan AS (
    SELECT loc.*, (planned_nets IS NOT NULL OR planned_people IS NOT NULL) AS has_plan
    FROM loc
),
ranked AS (  -- the locality's first share carries locality-grain measures (the household list) exactly once
    SELECT plan.*,
           row_number() OVER (PARTITION BY org_unit_id
                              ORDER BY has_plan DESC, start_day NULLS LAST, created_date, assignment_uid) = 1
               AS first_share
    FROM plan
),
team_phase AS (  -- each team works in one phase (itn010); it dates an assignment that lacks plan values
    SELECT team_id, min(plan_phase) AS phase FROM plan WHERE has_plan GROUP BY team_id
),
team_start AS (  -- route spacing uses plan-carrying assignments only
    SELECT DISTINCT team_id, start_day FROM plan WHERE has_plan AND start_day IS NOT NULL
),
team_next AS (  -- each plan start day with the team's next one
    SELECT team_id, start_day, lead(start_day) OVER (PARTITION BY team_id ORDER BY start_day) AS next_start
    FROM team_start
),
supervisor AS (
    SELECT DISTINCT ON (l.managed_team_id)
           l.managed_team_id AS team_id, m.code AS supervisor_team, m.name AS supervisor_name
    FROM :"src".team_managed_teams l
    JOIN :"src".team m ON m.id = l.team_id AND NOT coalesce(m.disabled, false)
    JOIN act ON act.activity_id = m.activity_id
    ORDER BY l.managed_team_id, m.code
),
warehouse AS (  -- the warehouse of the team's receipt-form assignment
    SELECT DISTINCT ON (team_id) team_id, org_unit_code AS warehouse, org_unit_name AS warehouse_name
    FROM asg
    WHERE level = 4 AND forms LIKE '%oHpNiSgUOT4%'
    ORDER BY team_id, org_unit_code
),
listed AS (  -- list entries that existed before the campaign: imported, with no first activity
    SELECT re.org_unit_id, count(*) AS listed_households
    FROM :"src".reference_entry re
    WHERE re.first_registered_activity_id IS NULL
      AND re.org_unit_id IN (SELECT org_unit_id FROM loc)
    GROUP BY re.org_unit_id
),
pace AS (
    SELECT scope AS district_code, value::numeric AS past_pace_people
    FROM :"tgt".itn_parameter
    WHERE parameter = 'past_pace_people'
)
SELECT
    p.assignment_uid,
    p.activity_uid,
    p.org_unit_uid AS locality_uid,
    p.org_unit_code AS locality_code,
    p.org_unit_name AS locality_name,
    sd.code AS subdistrict_code,
    sd.name AS subdistrict,
    d.code AS district_code,
    d.name AS district,
    g.code AS governorate_code,
    g.name AS governorate,
    coalesce(p.plan_phase, tp.phase) AS phase,
    CASE WHEN p.plan_phase IS NOT NULL THEN 'properties_map' WHEN tp.phase IS NOT NULL THEN 'team' END AS phase_source,
    t.uid AS team_uid,
    t.code AS team_code,
    t.name AS team_name,
    sv.supervisor_team,
    sv.supervisor_name,
    coalesce(o.officer_code, sv.supervisor_team) AS officer_code,
    wh.warehouse,
    wh.warehouse_name,
    p.start_day AS planned_day,
    ee.expected_end_day,
    'route spacing'::text AS end_day_source,
    sdd.distribution_date AS start_date,
    eed.distribution_date AS expected_end_date,
    p.has_plan,
    CASE WHEN p.has_plan THEN 'properties_map' END AS plan_source,
    p.planned_nets,
    p.planned_people,
    p.latitude,
    p.longitude,
    CASE WHEN p.first_share THEN coalesce(ls.listed_households, 0) ELSE 0 END AS listed_households,
    pc.past_pace_people,
    round(p.planned_people / nullif(pc.past_pace_people, 0), 2) AS days_at_past_pace,
    p.created_date AS assignment_created_at
FROM ranked p
JOIN :"src".team t ON t.id = p.team_id
LEFT JOIN :"src".org_unit sd ON sd.id = p.parent_id
LEFT JOIN :"src".org_unit d ON d.id = sd.parent_id
LEFT JOIN :"src".org_unit g ON g.id = d.parent_id
LEFT JOIN team_phase tp ON tp.team_id = p.team_id
LEFT JOIN supervisor sv ON sv.team_id = p.team_id
LEFT JOIN warehouse wh ON wh.team_id = p.team_id
LEFT JOIN :"tgt".itn_officer_team o ON o.team_uid = t.uid
LEFT JOIN listed ls ON ls.org_unit_id = p.org_unit_id
LEFT JOIN pace pc ON pc.district_code = d.code
LEFT JOIN team_next tn ON tn.team_id = p.team_id AND tn.start_day = p.start_day
LEFT JOIN LATERAL (  -- the day before the team's next start; the team's last start runs to day 6
    SELECT CASE
               WHEN p.start_day IS NULL THEN NULL
               WHEN tn.team_id IS NOT NULL THEN (coalesce(tn.next_start - 1, 6))::smallint
               ELSE (SELECT (coalesce(min(ts.start_day) - 1, 6))::smallint  -- a start day that is not a plan start
                     FROM team_start ts WHERE ts.team_id = p.team_id AND ts.start_day > p.start_day)
           END AS expected_end_day
) ee ON true
LEFT JOIN :"tgt".itn_distribution_day sdd
       ON sdd.phase = coalesce(p.plan_phase, tp.phase) AND sdd.day = p.start_day
LEFT JOIN :"tgt".itn_distribution_day eed
       ON eed.phase = coalesce(p.plan_phase, tp.phase) AND eed.day = ee.expected_end_day;

COMMENT ON VIEW :"tgt".itn_assignment_context IS
  'ITN input interface: one row per active locality assignment of ITNS2026 (key assignment_uid). Plan values come '
  'from assignment.properties_map (plan_source); supervisor from team_managed_teams; warehouse from the team''s '
  'receipt-form assignment; expected end from route spacing; past pace and officers from the tracked inputs.';
COMMENT ON COLUMN :"tgt".itn_assignment_context.phase_source IS
  'properties_map, or team when the assignment has no plan values and its team''s phase is used.';
COMMENT ON COLUMN :"tgt".itn_assignment_context.listed_households IS
  'List entries on the locality that existed before the campaign (reference_entry with no first activity), counted '
  'once per locality: on its first share (earliest plan-carrying start), and 0 on any other assignment there.';
COMMENT ON COLUMN :"tgt".itn_assignment_context.days_at_past_pace IS
  'Planned people divided by the district''s past pace in people per team-day (contract, Past pace).';

COMMIT;
