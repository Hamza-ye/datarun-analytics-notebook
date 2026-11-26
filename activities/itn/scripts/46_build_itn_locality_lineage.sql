-- ITN locality lineage (roadmap D3; input to the historical insights pass, D4): one row per campaign, phase and
-- locality, past campaigns and 2026 alike, in the order each campaign ran: its plan, the list it started from (2026),
-- the households recorded, and those its review kept.
-- Sources:
--   past campaigns       the tracked input itn_past_locality (scripts/legacy/locality_lineage.py; itn016, itn018)
--   the 2026 lists       the baseline itn_list_household (roadmap A8, itn020), grouped by route locality on 2026 rows
--                        and by past locality on past rows, which shows where each past household went
--   the 2026 plan        itn_assignment_context: plan and DataRun's lists
--   the 2026 execution   itn_household_fact, so far
-- Places come from DataRun's org units for any locality code they hold, so a past locality the route left out keeps
-- its names. Every DataRun locality code starts with its district's four digits, which places an unknown code.
-- Column labels and descriptions: inputs/itn_column_descriptions.csv, set as comments by step 48.
-- Psql variables: src, tgt.

\set ON_ERROR_STOP on
BEGIN;
SET LOCAL statement_timeout = '5min';

DROP VIEW IF EXISTS :"tgt".itn_locality_lineage;
CREATE VIEW :"tgt".itn_locality_lineage AS
WITH route AS (  -- DataRun's assignments per locality: phase, plan and DataRun list
    SELECT locality_code::text AS locality_code, min(phase) AS phase, round(sum(planned_people))::bigint AS planned_people,
           round(sum(planned_nets))::bigint AS planned_nets, sum(listed_households) AS listed_households
    FROM :"tgt".itn_assignment_context
    GROUP BY locality_code
),
route_subdistrict AS (SELECT DISTINCT subdistrict_code::text AS code FROM :"tgt".itn_assignment_context),
route_district AS (SELECT DISTINCT left(locality_code, 4) AS code FROM :"tgt".itn_assignment_context),
baseline AS (  -- the latest route edition's baseline
    SELECT * FROM :"tgt".itn_list_household
    WHERE route_version = (SELECT max(route_version::int)::text FROM :"tgt".itn_list_household)
),
by_route_locality AS (
    SELECT route_locality_code AS locality_code, min(route_phase) AS phase, min(base_campaign) AS base_campaign,
           count(*) AS households, sum(population) AS people, sum(nets) AS nets,
           count(*) FILTER (WHERE removed_by_review) AS removed,
           count(*) FILTER (WHERE NOT removed_by_review AND planner_marks IS NOT NULL) AS marked,
           sum(population) FILTER (WHERE NOT removed_by_review AND planner_marks IS NOT NULL) AS marked_people,
           sum(nets) FILTER (WHERE NOT removed_by_review AND planner_marks IS NOT NULL) AS marked_nets,
           count(*) FILTER (WHERE default_selection) AS selected, count(datarun_uid) AS on_datarun
    FROM baseline GROUP BY route_locality_code
),
by_past_locality AS (
    SELECT base_campaign AS campaign, coalesce(history_phase, '') AS phase, past_code AS locality_code,
           count(*) AS households, sum(population) AS people, sum(nets) AS nets,
           count(*) FILTER (WHERE removed_by_review) AS removed,
           count(*) FILTER (WHERE NOT removed_by_review AND planner_marks IS NOT NULL) AS marked,
           sum(population) FILTER (WHERE NOT removed_by_review AND planner_marks IS NOT NULL) AS marked_people,
           sum(nets) FILTER (WHERE NOT removed_by_review AND planner_marks IS NOT NULL) AS marked_nets,
           count(*) FILTER (WHERE default_selection) AS selected, count(datarun_uid) AS on_datarun
    FROM baseline GROUP BY base_campaign, coalesce(history_phase, ''), past_code
),
recorded AS (  -- the 2026 households recorded so far
    SELECT locality_code::text AS locality_code, count(*) AS households, sum(population) AS people, sum(nets) AS nets,
           count(*) FILTER (WHERE list_status = 'listed') AS from_list
    FROM :"tgt".itn_household_fact
    GROUP BY locality_code
),
lineage AS (
    SELECT p.campaign, nullif(p.phase, '') AS phase, p.locality_code, p.planned_households, p.planned_people,
           p.planned_nets, NULL::text AS list_base_campaign, b.households AS baseline_households,
           b.people AS baseline_people, b.nets AS baseline_nets, b.removed AS removed_households,
           b.marked AS planner_excluded_households, b.marked_people AS planner_excluded_people,
           b.marked_nets AS planner_excluded_nets, b.selected AS selected_households,
           b.on_datarun AS on_datarun_households, NULL::bigint AS listed_households,
           p.recorded_households, p.recorded_people, p.recorded_nets, p.kept_households, p.kept_people, p.kept_nets,
           p.from_list_households
    FROM :"tgt".itn_past_locality p
    LEFT JOIN by_past_locality b USING (campaign, phase, locality_code)
    UNION ALL
    SELECT '2026', coalesce(r.phase, b.phase)::text, coalesce(r.locality_code, b.locality_code), NULL, r.planned_people,
           r.planned_nets, b.base_campaign, b.households, b.people, b.nets, b.removed, b.marked, b.marked_people,
           b.marked_nets, b.selected, b.on_datarun, r.listed_households,
           -- recorded so far on DataRun's assigned localities; kept stays empty until the 2026 review
           CASE WHEN r.locality_code IS NOT NULL THEN coalesce(e.households, 0) END,
           CASE WHEN r.locality_code IS NOT NULL THEN coalesce(e.people, 0) END,
           CASE WHEN r.locality_code IS NOT NULL THEN coalesce(e.nets, 0) END, NULL, NULL, NULL,
           CASE WHEN r.locality_code IS NOT NULL THEN coalesce(e.from_list, 0) END
    FROM route r
    FULL JOIN by_route_locality b ON b.locality_code = r.locality_code
    LEFT JOIN recorded e ON e.locality_code = coalesce(r.locality_code, b.locality_code)
)
SELECT
    l.campaign,
    l.phase,
    l.locality_code,
    CASE WHEN r.locality_code IS NOT NULL THEN 'on route'
         WHEN l.campaign = '2026' THEN 'route edition only, not assigned in DataRun'
         WHEN ou.id IS NOT NULL AND rs.code IS NOT NULL THEN 'off route, subdistrict on route'
         WHEN ou.id IS NOT NULL AND rd.code IS NOT NULL THEN 'off route, district on route'
         WHEN rd.code IS NOT NULL THEN 'unknown code, district on route'
         ELSE 'outside the route''s districts' END AS route_status,
    r.phase AS route_phase,
    g.name AS governorate,
    d.name AS district,
    sd.name AS subdistrict,
    ou.name AS locality_name,
    ou.uid AS locality_uid,
    l.planned_households,
    l.planned_people,
    l.planned_nets,
    l.list_base_campaign,
    l.baseline_households,
    l.baseline_people,
    l.baseline_nets,
    l.removed_households,
    l.planner_excluded_households,
    l.planner_excluded_people,
    l.planner_excluded_nets,
    l.selected_households,
    l.on_datarun_households,
    l.listed_households,
    l.listed_households - l.selected_households AS list_gap,
    l.recorded_households,
    l.recorded_people,
    l.recorded_nets,
    l.kept_households,
    l.kept_people,
    l.kept_nets,
    l.from_list_households
FROM lineage l
LEFT JOIN route r ON r.locality_code = l.locality_code
LEFT JOIN :"src".org_unit ou ON ou.code = l.locality_code AND ou.level = 5
LEFT JOIN :"src".org_unit sd ON sd.id = ou.parent_id
LEFT JOIN :"src".org_unit d ON d.code = left(l.locality_code, 4) AND d.level = 3
LEFT JOIN :"src".org_unit g ON g.id = d.parent_id
LEFT JOIN route_subdistrict rs ON rs.code = sd.code
LEFT JOIN route_district rd ON rd.code = left(l.locality_code, 4);

COMMENT ON VIEW :"tgt".itn_locality_lineage IS
  'ITN locality lineage (roadmap D3), one row per campaign, phase and locality: each past campaign''s plan, recorded '
  'and kept households, and where they went in the 2026 baseline; for 2026 the plan, the baseline (base campaign, '
  'review removals, planner exclusions, default selection), DataRun''s list and the households recorded so far.';

COMMIT;
