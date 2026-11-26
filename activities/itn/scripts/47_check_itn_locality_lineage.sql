-- Checks of itn_locality_lineage (roadmap D3): its key, how each 2026 list traces to its source and base campaign,
-- and the past localities the 2026 route left out. Quality rows are listed; none stops the build. Read-only.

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
SELECT 'DataRun lists equal their source after exclusions and repeats', 'quality', count(*) FILTER (WHERE list_gap <> 0),
       format('%s of %s localities; %s households fewer, %s more in DataRun',
              count(*) FILTER (WHERE list_gap <> 0), count(*),
              coalesce(-sum(list_gap) FILTER (WHERE list_gap < 0), 0), coalesce(sum(list_gap) FILTER (WHERE list_gap > 0), 0))
FROM lineage WHERE campaign = '2026' AND list_gap IS NOT NULL;

INSERT INTO itn_check
SELECT '2026 list sources on the route', 'quality', count(*),
       format('%s list-source localities with %s households after exclusions are not ITNS2026 localities',
              count(*), coalesce(sum(source_households - excluded_households - duplicate_households), 0))
FROM lineage WHERE campaign = '2026' AND route_status <> 'on route';

INSERT INTO itn_check
SELECT 'route localities planning nets have a list', 'quality', count(*),
       format('%s localities plan %s nets with no DataRun list', count(*), coalesce(sum(planned_nets), 0))
FROM lineage WHERE campaign = '2026' AND route_status = 'on route' AND planned_nets > 0
  AND coalesce(listed_households, 0) = 0;

INSERT INTO itn_check
SELECT 'households the past review removed stay off the 2026 lists', 'quality', coalesce(sum(n), 0),
       string_agg(format('%s: %s', list_source, n), ', ' ORDER BY list_source)
FROM (SELECT list_source, sum(base_removed_households) AS n
      FROM lineage WHERE campaign = '2026' AND route_status = 'on route' AND base_removed_households > 0
      GROUP BY list_source) x;

INSERT INTO itn_check
SELECT 'past localities with kept households are on the 2026 route', 'quality', count(DISTINCT locality_code),
       format('%s localities in the route''s districts hold %s kept households; %s of those households reached a 2026 '
              'list under another code', count(DISTINCT locality_code), sum(kept_households), sum(carried_households))
FROM lineage
WHERE campaign <> '2026' AND kept_households > 0 AND route_status NOT IN ('on route', 'outside the route''s districts');

SELECT check_name, severity, failing, coalesce(left(sample, 200), '') AS sample FROM itn_check ORDER BY severity, check_name;

\echo 'The 2026 lists by source: households in the source, excluded and repeated, the rest traced to the base campaign'
SELECT list_source, list_base_campaign AS base, count(*) AS localities, sum(source_households) AS households,
       sum(excluded_households) AS excluded, sum(duplicate_households) AS repeated,
       sum(source_households - excluded_households - duplicate_households) AS loaded,
       sum(base_kept_households) AS base_kept, sum(base_removed_households) AS base_removed,
       sum(source_households - excluded_households - duplicate_households - base_kept_households
           - base_removed_households) AS not_found,
       sum(listed_households) AS datarun_list, count(*) FILTER (WHERE list_gap <> 0) AS localities_with_gap
FROM lineage WHERE campaign = '2026' AND list_source IS NOT NULL
GROUP BY GROUPING SETS ((list_source, list_base_campaign), ()) ORDER BY list_source NULLS LAST;

\echo 'Exclusions by 2026 phase and list source'
SELECT route_phase, list_source, count(*) FILTER (WHERE excluded_households > 0) AS localities_with_exclusions,
       sum(excluded_households) AS excluded, sum(excluded_people) AS people_excluded, sum(excluded_nets) AS nets_excluded
FROM lineage WHERE campaign = '2026' AND route_status = 'on route' AND list_source IS NOT NULL
GROUP BY ROLLUP (route_phase, list_source) ORDER BY route_phase NULLS LAST, list_source NULLS LAST;

\echo 'Past campaigns: plan, households recorded and kept, and what reached the 2026 lists'
SELECT campaign, phase, count(*) FILTER (WHERE planned_nets IS NOT NULL) AS planned_localities,
       sum(planned_people) AS planned_people, sum(planned_nets) AS planned_nets,
       count(*) FILTER (WHERE kept_households > 0) AS localities_kept, sum(recorded_households) AS recorded,
       sum(kept_households) AS kept, sum(kept_nets) AS kept_nets, sum(carried_households) AS on_2026_list,
       sum(planner_excluded_households) AS planner_excluded, sum(carried_removed_households) AS removed_on_list
FROM lineage WHERE campaign <> '2026'
GROUP BY campaign, phase ORDER BY campaign, phase;

\echo 'Past localities the 2026 route left out, in its districts (localities with kept households)'
SELECT governorate, district, route_status, count(DISTINCT locality_code) AS localities, sum(kept_households) AS kept,
       sum(carried_households) AS on_2026_list_elsewhere, string_agg(DISTINCT campaign, ' ') AS campaigns
FROM lineage
WHERE campaign <> '2026' AND kept_households > 0 AND route_status NOT IN ('on route', 'outside the route''s districts')
GROUP BY governorate, district, route_status ORDER BY sum(kept_households) DESC
LIMIT 30;

\echo 'The localities with the largest cuts'
SELECT route_phase, district, locality_code, locality_name, list_source, source_households, excluded_households,
       round(excluded_households::numeric / nullif(source_households, 0), 3) AS excluded_share, excluded_codes,
       listed_households, list_gap
FROM lineage
WHERE campaign = '2026' AND excluded_households > 0
ORDER BY excluded_households DESC, locality_code
LIMIT 20;

ROLLBACK;
