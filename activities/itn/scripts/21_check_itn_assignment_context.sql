-- Checks of itn_assignment_context (roadmap A3). Integrity rows stop the build; quality rows are listed.
-- Read-only: the transaction is rolled back.

\set ON_ERROR_STOP on
BEGIN;
SET LOCAL statement_timeout = '5min';
CREATE TEMP TABLE itn_check (check_name text, severity text, failing bigint, sample text) ON COMMIT DROP;
CREATE TEMP TABLE ctx ON COMMIT DROP AS SELECT * FROM :"tgt".itn_assignment_context;

INSERT INTO itn_check
SELECT 'assignment uid is unique', 'integrity', count(*), string_agg(assignment_uid, ', ')
FROM (SELECT assignment_uid FROM ctx GROUP BY 1 HAVING count(*) > 1) x;

INSERT INTO itn_check
SELECT 'one row per active locality assignment', 'integrity', abs(source_rows - context_rows),
       format('source %s, context %s', source_rows, context_rows)
FROM (SELECT (SELECT count(*)
              FROM :"src".assignment s
              JOIN :"src".activity a ON a.id = s.activity_id
              JOIN :"src".org_unit ou ON ou.id = s.org_unit_id
              WHERE a.uid = :'activity_uid' AND ou.level = 5
                AND NOT coalesce(s.deleted, false) AND s.deleted_at IS NULL) AS source_rows,
             (SELECT count(*) FROM ctx) AS context_rows) x;

INSERT INTO itn_check
SELECT 'every row has a phase', 'integrity', count(*), string_agg(assignment_uid, ', ')
FROM ctx WHERE phase IS NULL;

INSERT INTO itn_check
SELECT 'assignments without plan values', 'quality', count(*),
       string_agg(format('%s team %s day %s', locality_code, team_code, planned_day), '; ')
FROM ctx WHERE NOT has_plan;

INSERT INTO itn_check
SELECT 'teams without exactly one enabled supervisor', 'quality', count(*), string_agg(team_code, ', ')
FROM (SELECT c.team_code
      FROM (SELECT DISTINCT team_uid, team_code FROM ctx) c
      JOIN :"src".team t ON t.uid = c.team_uid
      LEFT JOIN :"src".team_managed_teams l ON l.managed_team_id = t.id
      LEFT JOIN :"src".team m ON m.id = l.team_id AND NOT coalesce(m.disabled, false)
      GROUP BY c.team_code
      HAVING count(m.id) <> 1) x;

INSERT INTO itn_check
SELECT 'teams without a warehouse', 'quality', count(DISTINCT team_code), string_agg(DISTINCT team_code, ', ')
FROM ctx WHERE warehouse IS NULL;

INSERT INTO itn_check
SELECT 'teams without a linked user' || CASE kind WHEN 'f' THEN ' (field)' ELSE ' (supervisor)' END, 'quality',
       count(*) FILTER (WHERE names IS NULL), format('of %s teams', count(*))
FROM (SELECT DISTINCT 'f' AS kind, team_uid AS team, team_user_names AS names FROM ctx
      UNION ALL
      SELECT DISTINCT 's', supervisor_team, supervisor_user_names FROM ctx WHERE supervisor_team IS NOT NULL) x
GROUP BY kind;

INSERT INTO itn_check
SELECT 'plan rows without a past pace', 'quality', count(*), string_agg(DISTINCT district_code, ', ')
FROM ctx WHERE has_plan AND past_pace_people IS NULL;

INSERT INTO itn_check
SELECT 'rows without a start date', 'quality', count(*), string_agg(DISTINCT 'phase ' || phase, ', ')
FROM ctx WHERE start_date IS NULL;

SELECT check_name, severity, failing, coalesce(left(sample, 200), '') AS sample FROM itn_check ORDER BY severity, check_name;

\echo 'Plan by phase'
SELECT phase, count(*) AS assignments, count(*) FILTER (WHERE has_plan) AS with_plan, count(DISTINCT team_code) AS teams,
       sum(planned_nets) AS nets, sum(planned_people) AS people, sum(listed_households) AS listed_households,
       round(avg(days_at_past_pace), 2) AS avg_days_at_past_pace_per_assignment
FROM ctx GROUP BY ROLLUP (phase) ORDER BY phase NULLS LAST;

\echo 'Expected end against start day (plan-carrying assignments)'
SELECT expected_end_day - planned_day AS extra_days, count(*) AS assignments
FROM ctx WHERE has_plan GROUP BY 1 ORDER BY 1;

\echo 'Distribution dates in use'
SELECT phase, day, distribution_date, date_source FROM :"tgt".itn_distribution_day ORDER BY phase, day;

DO $$ BEGIN
    IF EXISTS (SELECT 1 FROM itn_check WHERE severity = 'integrity' AND failing > 0) THEN
        RAISE EXCEPTION 'itn_assignment_context checks failed: see the integrity rows above';
    END IF;
END $$;
ROLLBACK;
