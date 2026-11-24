-- Checks of itn_visit_fact and itn_household_fact (roadmap A4). Integrity rows stop the build or the refresh;
-- quality rows are listed. Read-only: the transaction is rolled back.

\set ON_ERROR_STOP on
BEGIN;
SET LOCAL statement_timeout = '15min';
CREATE TEMP TABLE itn_check (check_name text, severity text, failing bigint, sample text) ON COMMIT DROP;
CREATE TEMP TABLE sub ON COMMIT DROP AS
SELECT ds.uid AS submission_uid, ds.form_data
FROM :"src".data_submission ds
WHERE ds.activity_uid = :'activity_uid' AND ds.template_uid = 'Tcf3Ks9ZRpB'
  AND NOT coalesce(ds.deleted, false) AND ds.deleted_at IS NULL;
CREATE TEMP TABLE cur ON COMMIT DROP AS  -- household row ids still in each current payload
SELECT s.submission_uid, r ->> '_id' AS household_row_id
FROM sub s
CROSS JOIN LATERAL (SELECT s.form_data::jsonb #> '{households_information,householdnames}' AS rows) x
CROSS JOIN LATERAL jsonb_array_elements(CASE WHEN jsonb_typeof(x.rows) = 'array' THEN x.rows ELSE '[]' END) r;

INSERT INTO itn_check
SELECT 'visits equal active distribution submissions', 'integrity', abs(s - v), format('submissions %s, visits %s', s, v)
FROM (SELECT (SELECT count(*) FROM sub) AS s, (SELECT count(*) FROM :"tgt".itn_visit_fact) AS v) x;

INSERT INTO itn_check
SELECT 'household rows equal active repeat events still in the payload', 'integrity', abs(e - h),
       format('events %s, household rows %s', e, h)
FROM (SELECT (SELECT count(*)
              FROM :"src".events ev
              JOIN cur ON cur.submission_uid = ev.submission_uid AND cur.household_row_id = ev.event_id
              WHERE ev.parent_event_id IS NOT NULL AND ev.deleted_at IS NULL) AS e,
             (SELECT count(*) FROM :"tgt".itn_household_fact) AS h) x;

INSERT INTO itn_check
SELECT 'household rows in visits that are in the visit fact', 'integrity', count(*), string_agg(h.submission_uid, ', ')
FROM :"tgt".itn_household_fact h
WHERE NOT EXISTS (SELECT 1 FROM :"tgt".itn_visit_fact v WHERE v.submission_uid = h.submission_uid);

INSERT INTO itn_check
SELECT 'visits with an unmapped status', 'quality', count(*), string_agg(DISTINCT coalesce(status, '(none)'), ', ')
FROM :"tgt".itn_visit_fact WHERE coverage_state = 'unmapped';

INSERT INTO itn_check
SELECT 'visits on a form version the contract does not map', 'quality', count(*),
       string_agg(DISTINCT template_version_no::text, ', ')
FROM :"tgt".itn_visit_fact WHERE NOT version_mapped;

INSERT INTO itn_check
SELECT 'visits without a locality share', 'quality', count(*), string_agg(submission_uid, ', ')
FROM :"tgt".itn_visit_fact WHERE share_assignment_uid IS NULL;

INSERT INTO itn_check
SELECT 'household rows whose instance and repeat ids differ', 'quality', count(*), string_agg(household_row_id, ', ')
FROM :"tgt".itn_household_fact WHERE instance_mismatch;

INSERT INTO itn_check
SELECT 'household rows whose list entry is unknown', 'quality', count(*), string_agg(DISTINCT entry_uid, ', ')
FROM :"tgt".itn_household_fact WHERE list_status = 'unknown entry';

INSERT INTO itn_check
SELECT 'household rows whose list entry belongs to another locality', 'quality', count(*),
       string_agg(DISTINCT locality_code, ', ')
FROM :"tgt".itn_household_fact WHERE entry_locality_uid IS NOT NULL AND entry_locality_uid <> locality_uid;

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
