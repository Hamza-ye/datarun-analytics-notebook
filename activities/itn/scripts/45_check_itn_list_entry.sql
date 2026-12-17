-- Checks of itn_list_entry (roadmap W2): its key, its entries against the villages' list counts, its served entries
-- against the household rows. Integrity rows stop the build; quality rows are listed. Read-only.

\set ON_ERROR_STOP on
BEGIN;
SET LOCAL statement_timeout = '5min';
CREATE TEMP TABLE itn_check (check_name text, severity text, failing bigint, sample text) ON COMMIT DROP;

INSERT INTO itn_check
SELECT 'entry key is unique', 'integrity', count(*) - count(DISTINCT entry_uid), NULL FROM :"tgt".itn_list_entry;

INSERT INTO itn_check
SELECT 'entries equal the villages'' listed households', 'integrity', abs(e.n - p.n), format('entries %s, listed %s', e.n, p.n)
FROM (SELECT count(*) AS n FROM :"tgt".itn_list_entry) e, (SELECT sum(listed_households) AS n FROM :"tgt".itn_locality_progress) p;

INSERT INTO itn_check
SELECT 'served entries equal the listed entries picked by counted rows', 'integrity', abs(e.n - h.n),
       format('served %s, picked %s', e.n, h.n)
FROM (SELECT count(*) FILTER (WHERE served) AS n FROM :"tgt".itn_list_entry) e,
     (SELECT count(DISTINCT h.entry_uid) AS n FROM :"tgt".itn_household_fact h
      JOIN :"tgt".itn_list_entry l ON l.entry_uid = h.entry_uid
      WHERE NOT h.before_start AND h.list_status = 'listed') h;

INSERT INTO itn_check
SELECT 'listed households served by another village''s record', 'quality', count(*), string_agg(DISTINCT l.locality_code, ', ')
FROM :"tgt".itn_list_entry l
JOIN :"tgt".itn_household_fact h ON h.entry_uid = l.entry_uid AND NOT h.before_start
WHERE h.locality_uid <> l.locality_uid;

SELECT check_name, severity, failing, coalesce(left(sample, 200), '') AS sample FROM itn_check ORDER BY severity, check_name;

\echo 'Listed households by phase'
SELECT phase, count(*) AS listed, count(*) FILTER (WHERE village_done) AS in_done_villages,
       count(*) FILTER (WHERE served) AS served, count(*) FILTER (WHERE similar_new_row_id IS NOT NULL) AS similar_new,
       count(*) FILTER (WHERE without_record) AS without_record,
       count(DISTINCT locality_uid) FILTER (WHERE without_record) AS villages_with_any
FROM :"tgt".itn_list_entry GROUP BY ROLLUP (phase) ORDER BY phase NULLS LAST;

DO $$ BEGIN
    IF EXISTS (SELECT 1 FROM itn_check WHERE severity = 'integrity' AND failing > 0) THEN
        RAISE EXCEPTION 'itn_list_entry checks failed: see the integrity rows above';
    END IF;
END $$;
ROLLBACK;
