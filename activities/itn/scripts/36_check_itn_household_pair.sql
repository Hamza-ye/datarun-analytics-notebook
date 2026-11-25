-- Checks of itn_household_pair (roadmap B5). Integrity rows stop the build; the rest is listed. Read-only.

\set ON_ERROR_STOP on
BEGIN;
SET LOCAL statement_timeout = '15min';
CREATE TEMP TABLE itn_check (check_name text, severity text, failing bigint, sample text) ON COMMIT DROP;

INSERT INTO itn_check
SELECT 'pair key and side are unique', 'integrity', count(*), string_agg(pair_key, ', ')
FROM (SELECT pair_key FROM :"tgt".itn_household_pair GROUP BY pair_key, side HAVING count(*) > 1) x;

INSERT INTO itn_check
SELECT 'every pair has its side A row', 'integrity', count(DISTINCT pair_key), string_agg(DISTINCT pair_key, ', ')
FROM :"tgt".itn_household_pair p
WHERE NOT EXISTS (SELECT 1 FROM :"tgt".itn_household_pair a WHERE a.pair_key = p.pair_key AND a.side = 'A');

INSERT INTO itn_check
SELECT 'both rows of a pair are counted household rows', 'integrity', count(*), string_agg(p.pair_key, ', ')
FROM :"tgt".itn_household_pair p
WHERE NOT EXISTS (SELECT 1 FROM :"tgt".itn_household_fact h
                  WHERE h.household_row_id = p.household_row_id_a AND NOT h.before_start)
   OR NOT EXISTS (SELECT 1 FROM :"tgt".itn_household_fact h
                  WHERE h.household_row_id = p.household_row_id_b AND NOT h.before_start);

INSERT INTO itn_check
SELECT 'duplicate-score weights present', 'integrity', count(*), string_agg(e.name, ', ')
FROM (VALUES ('dup_w_name_exact'), ('dup_w_name_one_edit'), ('dup_w_name_two_edits'), ('dup_w_name_different'),
             ('dup_w_card_equal'), ('dup_w_card_different'), ('dup_w_card_missing'), ('dup_w_people_equal'),
             ('dup_w_people_different'), ('dup_w_nets_equal'), ('dup_w_nets_different'), ('dup_w_team_same'),
             ('dup_w_team_different'), ('dup_w_day_same'), ('dup_w_day_different'), ('dup_w_visit_same'),
             ('dup_w_visit_different'), ('dup_w_entry_same'), ('dup_w_entry_different'), ('dup_score_likely'),
             ('dup_score_possible')) AS e(name)
WHERE NOT EXISTS (SELECT 1 FROM :"tgt".itn_parameter p WHERE p.parameter = e.name);

SELECT check_name, severity, failing, coalesce(left(sample, 200), '') AS sample FROM itn_check ORDER BY severity, check_name;

\echo 'Candidate pairs by name agreement and card agreement, with the likely and possible duplicates'
SELECT name_level, card_level, count(*) AS pairs, count(*) FILTER (WHERE likely_duplicate) AS likely,
       count(*) FILTER (WHERE possible_duplicate) AS possible
FROM :"tgt".itn_household_pair WHERE side = 'A' GROUP BY 1, 2 ORDER BY 1, 2;

\echo 'Pairs followed up on two sides (their teams have different officers, supervisors or warehouses)'
SELECT count(*) AS pairs_with_side_b, count(*) FILTER (WHERE likely_duplicate) AS likely
FROM :"tgt".itn_household_pair WHERE side = 'B';

DO $$ BEGIN
    IF EXISTS (SELECT 1 FROM itn_check WHERE severity = 'integrity' AND failing > 0) THEN
        RAISE EXCEPTION 'itn_household_pair checks failed: see the integrity rows above';
    END IF;
END $$;
ROLLBACK;
