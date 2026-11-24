-- Checks of itn_team_progress (roadmap B3). Integrity rows stop the build; the rest is listed. Read-only.

\set ON_ERROR_STOP on
BEGIN;
SET LOCAL statement_timeout = '15min';
CREATE TEMP TABLE itn_check (check_name text, severity text, failing bigint, sample text) ON COMMIT DROP;
CREATE TEMP TABLE team ON COMMIT DROP AS SELECT * FROM :"tgt".itn_team_progress;

INSERT INTO itn_check
SELECT 'team key is unique', 'integrity', count(*), string_agg(team_uid, ', ')
FROM (SELECT team_uid FROM team GROUP BY 1 HAVING count(*) > 1) x;

INSERT INTO itn_check
SELECT 'one row per team with a plan share', 'integrity', abs(expected - got), format('expected %s, rows %s', expected, got)
FROM (SELECT (SELECT count(DISTINCT c.team_uid) FROM :"tgt".itn_locality_progress p
              JOIN :"tgt".itn_assignment_context c ON c.assignment_uid = p.share_key WHERE p.has_plan) AS expected,
             (SELECT count(*) FROM team) AS got) x;

INSERT INTO itn_check
SELECT 'planned nets add up to the plan shares', 'integrity', abs(shares - teams), format('shares %s, teams %s', shares, teams)
FROM (SELECT (SELECT coalesce(sum(planned_nets), 0) FROM :"tgt".itn_locality_progress WHERE has_plan) AS shares,
             (SELECT coalesce(sum(planned_nets), 0) FROM team) AS teams) x;

INSERT INTO itn_check  -- every counted household row belongs to a team with a share, or to a team without one
SELECT 'people reached add up to the counted household rows', 'integrity', abs(fact - teams - others),
       format('fact %s, teams %s, teams without a plan share %s', fact, teams, others)
FROM (SELECT (SELECT coalesce(sum(population), 0) FROM :"tgt".itn_household_fact WHERE NOT before_start) AS fact,
             (SELECT coalesce(sum(people_reached), 0) FROM team) AS teams,
             (SELECT coalesce(sum(population), 0) FROM :"tgt".itn_household_fact
              WHERE NOT before_start AND team_uid NOT IN (SELECT team_uid FROM team)) AS others) x;

INSERT INTO itn_check
SELECT 'teams without a pace (no own rows and no past pace)', 'quality', count(*), string_agg(team_code, ', ')
FROM team WHERE pace_source IS NULL AND remaining_people > 0;

SELECT check_name, severity, failing, coalesce(left(sample, 200), '') AS sample FROM itn_check ORDER BY severity, check_name;

\echo 'Teams by phase: short of days by people, nets and households'
SELECT phase, count(*) AS teams, count(*) FILTER (WHERE pace_source = 'so far') AS with_own_pace,
       count(*) FILTER (WHERE short_people) AS short_people, count(*) FILTER (WHERE short_nets) AS short_nets,
       count(*) FILTER (WHERE short_households) AS short_households, round(avg(days_left), 1) AS avg_days_left,
       sum(remaining_people) AS remaining_people
FROM team GROUP BY phase ORDER BY phase;

DO $$ BEGIN
    IF EXISTS (SELECT 1 FROM itn_check WHERE severity = 'integrity' AND failing > 0) THEN
        RAISE EXCEPTION 'itn_team_progress checks failed: see the integrity rows above';
    END IF;
END $$;
ROLLBACK;
