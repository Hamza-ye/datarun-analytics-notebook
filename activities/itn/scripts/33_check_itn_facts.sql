-- Checks of itn_visit_fact and itn_household_fact (roadmap A4), read from the itn_fact_check view.
-- Integrity rows stop the build; quality rows are listed. Read-only.

\set ON_ERROR_STOP on
BEGIN;
SET LOCAL statement_timeout = '15min';
SET LOCAL enable_nestloop = off;
CREATE TEMP TABLE itn_check ON COMMIT DROP AS SELECT * FROM :"tgt".itn_fact_check;

SELECT check_name, severity, failing, coalesce(left(sample, 200), '') AS sample FROM itn_check ORDER BY severity, check_name;

\echo 'Visits and households by phase'
SELECT v.phase, count(DISTINCT v.submission_uid) AS visits, count(h.household_row_id) AS household_rows,
       sum(h.nets) AS nets, sum(h.population) AS people,
       count(DISTINCT v.submission_uid) FILTER (WHERE v.before_start) AS visits_before_start
FROM :"tgt".itn_visit_fact v
LEFT JOIN :"tgt".itn_household_fact h ON h.submission_uid = v.submission_uid
GROUP BY ROLLUP (v.phase) ORDER BY v.phase NULLS LAST;

DO $$ BEGIN
    IF EXISTS (SELECT 1 FROM itn_check WHERE severity = 'integrity' AND failing > 0) THEN
        RAISE EXCEPTION 'ITN fact checks failed: see the integrity rows above';
    END IF;
END $$;
ROLLBACK;
