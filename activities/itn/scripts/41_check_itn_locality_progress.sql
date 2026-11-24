-- Checks of itn_locality_progress (roadmap B1). Integrity rows stop the build; the rest is listed. Read-only.

\set ON_ERROR_STOP on
BEGIN;
SET LOCAL statement_timeout = '15min';
SET LOCAL enable_nestloop = off;
CREATE TEMP TABLE itn_check (check_name text, severity text, failing bigint, sample text) ON COMMIT DROP;
CREATE TEMP TABLE prog ON COMMIT DROP AS SELECT * FROM :"tgt".itn_locality_progress;

INSERT INTO itn_check
SELECT 'share key is unique', 'integrity', count(*), string_agg(share_key, ', ')
FROM (SELECT share_key FROM prog GROUP BY 1 HAVING count(*) > 1) x;

INSERT INTO itn_check
SELECT 'one row per share', 'integrity', abs(expected - got), format('expected %s, rows %s', expected, got)
FROM (SELECT (SELECT count(*) FILTER (WHERE has_plan)
                     + count(DISTINCT locality_uid) FILTER (WHERE NOT has_plan AND locality_uid NOT IN (
                           SELECT locality_uid FROM :"tgt".itn_assignment_context WHERE has_plan))
              FROM :"tgt".itn_assignment_context) AS expected,
             (SELECT count(*) FROM prog) AS got) x;

INSERT INTO itn_check
SELECT 'households add up across grains', 'integrity', abs(fact - progress), format('fact %s, progress %s', fact, progress)
FROM (SELECT (SELECT count(*) FROM :"tgt".itn_household_fact h
              JOIN :"tgt".itn_visit_fact v ON v.submission_uid = h.submission_uid
              WHERE NOT v.before_start AND v.share_assignment_uid IN (SELECT share_key FROM prog)) AS fact,
             (SELECT coalesce(sum(households), 0) FROM prog) AS progress) x;

INSERT INTO itn_check
SELECT 'counted visits outside every share', 'quality', count(*), string_agg(submission_uid, ', ')
FROM :"tgt".itn_visit_fact v
WHERE NOT v.before_start AND (v.share_assignment_uid IS NULL
      OR v.share_assignment_uid NOT IN (SELECT share_key FROM prog));

SELECT check_name, severity, failing, coalesce(left(sample, 200), '') AS sample FROM itn_check ORDER BY severity, check_name;

\echo 'Shares by phase and state'
SELECT phase, coverage_state, count(*) AS shares, count(*) FILTER (WHERE late_start) AS late_start,
       count(*) FILTER (WHERE overrunning) AS overrunning, count(*) FILTER (WHERE left_behind) AS left_behind,
       sum(households) AS households, sum(nets_given) AS nets_given, sum(remaining_nets) AS remaining_nets
FROM prog GROUP BY phase, coverage_state ORDER BY phase, coverage_state;

DO $$ BEGIN
    IF EXISTS (SELECT 1 FROM itn_check WHERE severity = 'integrity' AND failing > 0) THEN
        RAISE EXCEPTION 'itn_locality_progress checks failed: see the integrity rows above';
    END IF;
END $$;
ROLLBACK;
