-- ITN exclusion impact (roadmap D3): per 2026 locality, the planning file's households before and after the planners'
-- exclusions, beside the list DataRun holds and the route's plan.
-- The planners left households out of the 2026 lists, mostly where they doubted that one family had been split into
-- several households; their codes are kept as written (itn003, itn016). The planning counts come from the tracked input
-- itn_planning_exclusion (scripts/legacy/planning_exclusions.py). A list gap other than 0 means DataRun's list differs
-- from the planning file after its exclusions, for example households removed outside the planners' codes.
-- Column labels and descriptions: inputs/itn_column_descriptions.csv, set as comments by step 44.
-- Psql variables: tgt.

\set ON_ERROR_STOP on
BEGIN;
SET LOCAL statement_timeout = '5min';

DROP VIEW IF EXISTS :"tgt".itn_exclusion_impact;
CREATE VIEW :"tgt".itn_exclusion_impact AS
WITH plan AS (  -- the route plan and the DataRun list per locality, from the input interface
    SELECT locality_uid, min(locality_code) AS locality_code, min(locality_name) AS locality_name, min(phase) AS phase,
           min(governorate) AS governorate, min(district) AS district, min(subdistrict) AS subdistrict,
           sum(planned_people) AS planned_people, sum(planned_nets) AS planned_nets,
           sum(listed_households) AS listed_households
    FROM :"tgt".itn_assignment_context
    GROUP BY locality_uid
)
SELECT
    p.phase,
    p.governorate,
    p.district,
    p.subdistrict,
    p.locality_code,
    p.locality_name,
    p.locality_uid,
    e.source,
    e.households AS planning_households,
    e.excluded_households,
    e.households - e.excluded_households AS households_after,
    round(e.excluded_households::numeric / nullif(e.households, 0), 3) AS excluded_share,
    e.people AS planning_people,
    e.excluded_people,
    e.nets AS planning_nets,
    e.excluded_nets,
    e.excluded_codes,
    p.listed_households,
    p.listed_households - (e.households - e.excluded_households) AS list_gap,
    p.planned_people,
    p.planned_nets
FROM :"tgt".itn_planning_exclusion e
JOIN plan p ON p.locality_code = e.locality_code;

COMMENT ON VIEW :"tgt".itn_exclusion_impact IS
  'ITN exclusion impact (roadmap D3), one row per 2026 locality and planning file: households, people and nets before '
  'and after the planners'' exclusions, their codes, and DataRun''s list and the route plan beside them.';

COMMIT;
