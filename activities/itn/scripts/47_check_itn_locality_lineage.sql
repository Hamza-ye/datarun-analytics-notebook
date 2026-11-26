-- Checks of itn_locality_lineage (roadmap D3): its key, the 2026 baseline against DataRun's lists, and the past
-- localities the route left out. Quality rows are listed; none stops the build. Read-only.

\set ON_ERROR_STOP on
BEGIN;
SET LOCAL statement_timeout = '5min';
CREATE TEMP TABLE itn_check (check_name text, severity text, failing bigint, sample text) ON COMMIT DROP;
CREATE TEMP TABLE lineage ON COMMIT DROP AS SELECT * FROM :"tgt".itn_locality_lineage;

INSERT INTO itn_check
SELECT 'one row per campaign, phase and locality', 'integrity',
       count(*) - count(DISTINCT (campaign, phase, locality_code)), NULL
FROM lineage;

INSERT INTO itn_check
SELECT 'DataRun lists equal the baseline selection', 'quality', count(*) FILTER (WHERE list_gap <> 0),
       format('%s of %s route localities; %s households fewer, %s more in DataRun',
              count(*) FILTER (WHERE list_gap <> 0), count(*),
              coalesce(-sum(list_gap) FILTER (WHERE list_gap < 0), 0), coalesce(sum(list_gap) FILTER (WHERE list_gap > 0), 0))
FROM lineage WHERE campaign = '2026' AND route_status = 'on route' AND list_gap IS NOT NULL;

INSERT INTO itn_check
SELECT 'route localities planning nets have a past record', 'quality', count(*),
       format('%s localities plan %s nets with no baseline household', count(*), coalesce(sum(planned_nets), 0))
FROM lineage WHERE campaign = '2026' AND route_status = 'on route' AND planned_nets > 0
  AND coalesce(baseline_households, 0) = 0;

INSERT INTO itn_check
SELECT 'baseline localities are assigned in DataRun', 'quality', count(*),
       format('%s route-edition localities with %s baseline households have no DataRun assignment', count(*),
              coalesce(sum(baseline_households), 0))
FROM lineage WHERE campaign = '2026' AND route_status = 'route edition only, not assigned in DataRun';

INSERT INTO itn_check
SELECT 'DataRun lists only selected households', 'quality', count(*),
       format('%s DataRun entries sit on baseline households outside the default selection', count(*))
FROM :"tgt".itn_list_household
WHERE datarun_uid IS NOT NULL AND NOT default_selection
  AND route_version = (SELECT max(route_version::int)::text FROM :"tgt".itn_list_household);

SELECT check_name, severity, failing, coalesce(left(sample, 200), '') AS sample FROM itn_check ORDER BY severity, check_name;

\echo 'The 2026 baseline by base campaign: households, removed by the review, planner exclusions, selection, DataRun'
SELECT route_phase, list_base_campaign AS base, count(*) AS localities, sum(baseline_households) AS households,
       sum(removed_households) AS removed, sum(planner_excluded_households) AS planner_excluded,
       sum(selected_households) AS selected, sum(on_datarun_households) AS on_datarun, sum(listed_households) AS datarun_list
FROM lineage WHERE campaign = '2026'
GROUP BY ROLLUP (route_phase, list_base_campaign) ORDER BY route_phase NULLS LAST, list_base_campaign NULLS LAST;

\echo 'Past campaigns: plan, households recorded and kept, and where they went in the 2026 baseline'
SELECT campaign, phase, count(*) FILTER (WHERE planned_nets IS NOT NULL) AS planned_localities,
       sum(planned_nets) AS planned_nets, sum(recorded_households) AS recorded, sum(kept_households) AS kept,
       sum(selected_households) AS selected_2026, sum(planner_excluded_households) AS planner_excluded,
       sum(on_datarun_households) AS on_datarun
FROM lineage WHERE campaign <> '2026'
GROUP BY campaign, phase ORDER BY campaign, phase;

\echo 'Past localities the route left out, in its districts (kept households not in the baseline)'
SELECT governorate, district, route_status, count(DISTINCT locality_code) AS localities, sum(kept_households) AS kept,
       string_agg(DISTINCT campaign, ' ') AS campaigns
FROM lineage
WHERE campaign <> '2026' AND kept_households > 0 AND coalesce(baseline_households, 0) = 0
  AND route_status NOT IN ('on route', 'outside the route''s districts')
GROUP BY governorate, district, route_status ORDER BY sum(kept_households) DESC
LIMIT 25;

\echo 'The localities with the largest planner exclusions'
SELECT route_phase, district, locality_code, locality_name, list_base_campaign, baseline_households,
       planner_excluded_households, round(planner_excluded_households::numeric / nullif(baseline_households, 0), 3) AS share,
       selected_households, listed_households, list_gap
FROM lineage
WHERE campaign = '2026' AND planner_excluded_households > 0
ORDER BY planner_excluded_households DESC, locality_code
LIMIT 20;

ROLLBACK;
