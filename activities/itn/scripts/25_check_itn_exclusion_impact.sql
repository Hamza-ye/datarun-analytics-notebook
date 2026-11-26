-- Checks of itn_exclusion_impact (roadmap D3), and the localities with the largest cuts. Quality rows are listed;
-- none stops the build. Read-only.

\set ON_ERROR_STOP on
BEGIN;
SET LOCAL statement_timeout = '5min';
CREATE TEMP TABLE itn_check (check_name text, severity text, failing bigint, sample text) ON COMMIT DROP;

INSERT INTO itn_check
SELECT 'DataRun lists equal the planning households after exclusions', 'quality', count(*) FILTER (WHERE list_gap <> 0),
       format('%s of %s localities; %s households fewer, %s more in DataRun',
              count(*) FILTER (WHERE list_gap <> 0), count(*),
              coalesce(-sum(list_gap) FILTER (WHERE list_gap < 0), 0), coalesce(sum(list_gap) FILTER (WHERE list_gap > 0), 0))
FROM :"tgt".itn_exclusion_impact;

INSERT INTO itn_check
SELECT 'planning localities on the 2026 route', 'quality', count(*),
       format('%s planning localities are not ITNS2026 localities', count(*))
FROM :"tgt".itn_planning_exclusion e
WHERE NOT EXISTS (SELECT 1 FROM :"tgt".itn_exclusion_impact i WHERE i.locality_code = e.locality_code);

SELECT check_name, severity, failing, coalesce(left(sample, 200), '') AS sample FROM itn_check ORDER BY severity, check_name;

\echo 'Exclusions by phase and planning file'
SELECT phase, source, count(*) AS localities, count(*) FILTER (WHERE excluded_households > 0) AS with_exclusions,
       sum(planning_households) AS households, sum(excluded_households) AS excluded, sum(excluded_people) AS people_excluded,
       sum(excluded_nets) AS nets_excluded
FROM :"tgt".itn_exclusion_impact GROUP BY ROLLUP (phase, source) ORDER BY phase NULLS LAST, source NULLS LAST;

\echo 'The localities with the largest cuts'
SELECT phase, district, locality_code, locality_name, planning_households, excluded_households, excluded_share,
       excluded_people, excluded_codes, listed_households, list_gap
FROM :"tgt".itn_exclusion_impact
WHERE excluded_households > 0
ORDER BY excluded_households DESC, excluded_share DESC
LIMIT 20;

ROLLBACK;
