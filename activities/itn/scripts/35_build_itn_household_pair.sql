-- Candidate duplicate pairs within a locality, with one combined score (roadmap B5; contract, Household checks).
-- One row per pair of counted household rows in one locality that share a card number or a list entry, or whose
-- normalised names are within two edits (levenshtein). Names are compared only inside blocks that share the name's
-- first or last part, with lengths within two characters, so large villages stay cheap (record-linkage blocking).
-- Each pair carries its agreement on name, card, people, nets, team, workday, visit and list entry, and a score: the
-- sum of each agreement's weight, the log2 of how much likelier that agreement is among pairs the past reviews took
-- for one household recorded twice than among the others (Fellegi-Sunter). Weights and the two thresholds are
-- itn_parameter rows written by `itn.py calibrate-duplicates` from the reviewed past campaigns (itn014).
-- Each side follows up its own pair: a pair whose household B was recorded by a team with another officer, supervisor
-- or warehouse than household A's gets a second row (side B) with B's labels, so filters by officer, supervisor or
-- warehouse find it on both sides (owner, 2026-11-25). Count pairs as distinct pair_key, or side A rows.
-- Needs the fuzzystrmatch extension (operations/install_matching_extensions.sql). Psql variables: tgt.
-- Column labels and descriptions: inputs/itn_column_descriptions.csv, set as comments by step 48.

\set ON_ERROR_STOP on
BEGIN;
SET LOCAL statement_timeout = '30min';
SET LOCAL work_mem = '256MB';
SET LOCAL enable_nestloop = off;  -- as the fact builds and the refresh: the name blocks need hash or merge joins

DROP MATERIALIZED VIEW IF EXISTS :"tgt".itn_household_pair CASCADE;
CREATE MATERIALIZED VIEW :"tgt".itn_household_pair AS
WITH h AS MATERIALIZED (  -- counted household rows
    SELECT household_row_id AS id, submission_uid, locality_uid, locality_code, locality_name, district, phase,
           team_uid, team_code, supervisor_team, officer_code, warehouse, workday, household_name,
           normalised_name AS n, card_number AS card, population, nets, entry_uid, list_status,
           split_part(normalised_name, ' ', 1) AS first_part, split_part(normalised_name, ' ', -1) AS last_part,
           length(normalised_name) AS len
    FROM :"tgt".itn_household_fact
    WHERE NOT before_start
),
cand AS (  -- the blocks: the same card, the same list entry, or a name within two edits sharing its first or last part
    SELECT a.id AS id_a, b.id AS id_b FROM h a JOIN h b
      ON b.locality_uid = a.locality_uid AND b.id > a.id AND b.card = a.card
    UNION
    SELECT a.id, b.id FROM h a JOIN h b
      ON b.locality_uid = a.locality_uid AND b.id > a.id AND b.entry_uid = a.entry_uid
    UNION
    SELECT a.id, b.id FROM h a JOIN h b
      ON b.locality_uid = a.locality_uid AND b.id > a.id AND b.last_part = a.last_part AND abs(a.len - b.len) <= 2
    WHERE extensions.levenshtein(a.n, b.n) <= 2
    UNION
    SELECT a.id, b.id FROM h a JOIN h b
      ON b.locality_uid = a.locality_uid AND b.id > a.id AND b.first_part = a.first_part AND abs(a.len - b.len) <= 2
    WHERE extensions.levenshtein(a.n, b.n) <= 2
),
w AS (  -- the calibrated weights and thresholds (itn_parameter)
    SELECT max(value::numeric) FILTER (WHERE parameter = 'dup_w_name_exact') AS w_name_exact,
           max(value::numeric) FILTER (WHERE parameter = 'dup_w_name_one_edit') AS w_name_one_edit,
           max(value::numeric) FILTER (WHERE parameter = 'dup_w_name_two_edits') AS w_name_two_edits,
           max(value::numeric) FILTER (WHERE parameter = 'dup_w_name_different') AS w_name_different,
           max(value::numeric) FILTER (WHERE parameter = 'dup_w_card_equal') AS w_card_equal,
           max(value::numeric) FILTER (WHERE parameter = 'dup_w_card_different') AS w_card_different,
           max(value::numeric) FILTER (WHERE parameter = 'dup_w_card_missing') AS w_card_missing,
           max(value::numeric) FILTER (WHERE parameter = 'dup_w_people_equal') AS w_people_equal,
           max(value::numeric) FILTER (WHERE parameter = 'dup_w_people_different') AS w_people_different,
           max(value::numeric) FILTER (WHERE parameter = 'dup_w_nets_equal') AS w_nets_equal,
           max(value::numeric) FILTER (WHERE parameter = 'dup_w_nets_different') AS w_nets_different,
           max(value::numeric) FILTER (WHERE parameter = 'dup_w_team_same') AS w_team_same,
           max(value::numeric) FILTER (WHERE parameter = 'dup_w_team_different') AS w_team_different,
           max(value::numeric) FILTER (WHERE parameter = 'dup_w_day_same') AS w_day_same,
           max(value::numeric) FILTER (WHERE parameter = 'dup_w_day_different') AS w_day_different,
           max(value::numeric) FILTER (WHERE parameter = 'dup_w_visit_same') AS w_visit_same,
           max(value::numeric) FILTER (WHERE parameter = 'dup_w_visit_different') AS w_visit_different,
           max(value::numeric) FILTER (WHERE parameter = 'dup_w_entry_same') AS w_entry_same,
           max(value::numeric) FILTER (WHERE parameter = 'dup_w_entry_different') AS w_entry_different,
           max(value::numeric) FILTER (WHERE parameter = 'dup_score_likely') AS w_likely,
           max(value::numeric) FILTER (WHERE parameter = 'dup_score_possible') AS w_possible
    FROM :"tgt".itn_parameter
),
f AS (  -- each pair's agreement
    SELECT c.id_a, c.id_b, a.locality_uid, a.locality_code, a.locality_name, a.district, a.phase,
           a.officer_code, a.supervisor_team, a.warehouse,
           b.officer_code AS officer_code_b, b.supervisor_team AS supervisor_team_b, b.warehouse AS warehouse_b,
           a.team_code AS team_code_a, b.team_code AS team_code_b, a.workday AS workday_a, b.workday AS workday_b,
           a.household_name AS household_name_a, b.household_name AS household_name_b,
           a.card AS card_a, b.card AS card_b, a.population AS people_a, b.population AS people_b,
           a.nets AS nets_a, b.nets AS nets_b, a.list_status AS list_status_a, b.list_status AS list_status_b,
           a.submission_uid AS submission_uid_a, b.submission_uid AS submission_uid_b,
           extensions.levenshtein(a.n, b.n) AS name_distance,
           CASE WHEN a.card IS NULL OR b.card IS NULL THEN 'missing' WHEN a.card = b.card THEN 'equal'
                ELSE 'different' END AS card_level,
           coalesce(a.population = b.population, false) AS people_equal,
           coalesce(a.nets = b.nets, false) AS nets_equal,
           (a.team_uid = b.team_uid) AS same_team,
           coalesce(a.workday = b.workday, false) AS same_day,
           (a.submission_uid = b.submission_uid) AS same_visit,
           coalesce(a.entry_uid = b.entry_uid, false) AS same_entry
    FROM cand c JOIN h a ON a.id = c.id_a JOIN h b ON b.id = c.id_b
),
s AS (
    SELECT f.*,
           CASE WHEN name_distance = 0 THEN 'exact' WHEN name_distance = 1 THEN 'one edit'
                WHEN name_distance = 2 THEN 'two edits' ELSE 'different' END AS name_level,
           round(CASE WHEN name_distance = 0 THEN w.w_name_exact WHEN name_distance = 1 THEN w.w_name_one_edit
                      WHEN name_distance = 2 THEN w.w_name_two_edits ELSE w.w_name_different END
                 + CASE card_level WHEN 'equal' THEN w.w_card_equal WHEN 'different' THEN w.w_card_different
                                   ELSE w.w_card_missing END
                 + CASE WHEN people_equal THEN w.w_people_equal ELSE w.w_people_different END
                 + CASE WHEN nets_equal THEN w.w_nets_equal ELSE w.w_nets_different END
                 + CASE WHEN same_team THEN w.w_team_same ELSE w.w_team_different END
                 + CASE WHEN same_day THEN w.w_day_same ELSE w.w_day_different END
                 + CASE WHEN same_visit THEN w.w_visit_same ELSE w.w_visit_different END
                 + CASE WHEN same_entry THEN w.w_entry_same ELSE w.w_entry_different END, 2) AS score,
           w.w_likely AS likely, w.w_possible AS possible
    FROM f CROSS JOIN w
)
SELECT
    id_a || '|' || id_b AS pair_key,
    sd.side,
    locality_uid, locality_code, locality_name, district, phase,
    sd.follow_officer AS officer_code, sd.follow_supervisor AS supervisor_team, sd.follow_warehouse AS warehouse,
    id_a AS household_row_id_a, id_b AS household_row_id_b, submission_uid_a, submission_uid_b,
    team_code_a, team_code_b, workday_a, workday_b, household_name_a, household_name_b, card_a, card_b,
    people_a, people_b, nets_a, nets_b, list_status_a, list_status_b,
    name_distance, name_level, card_level, people_equal, nets_equal, same_team, same_day, same_visit, same_entry,
    score,
    coalesce(score >= likely, false) AS likely_duplicate,
    coalesce(score >= possible AND score < likely, false) AS possible_duplicate,
    concat_ws(', ', CASE name_level WHEN 'exact' THEN 'same name' WHEN 'one edit' THEN 'name one letter apart'
                                    WHEN 'two edits' THEN 'name two letters apart' END,
              CASE WHEN card_level = 'equal' THEN 'same card' END, CASE WHEN people_equal THEN 'same people' END,
              CASE WHEN nets_equal THEN 'same nets' END, CASE WHEN same_entry THEN 'same list entry' END,
              CASE WHEN same_visit THEN 'same visit' END) AS agreement
FROM s
CROSS JOIN LATERAL (VALUES ('A', s.officer_code, s.supervisor_team, s.warehouse),
                           ('B', s.officer_code_b, s.supervisor_team_b, s.warehouse_b))
     AS sd(side, follow_officer, follow_supervisor, follow_warehouse)
WHERE sd.side = 'A'
   OR (s.officer_code_b, s.supervisor_team_b, s.warehouse_b) IS DISTINCT FROM (s.officer_code, s.supervisor_team, s.warehouse);

CREATE UNIQUE INDEX itn_household_pair_key ON :"tgt".itn_household_pair (pair_key, side);
CREATE INDEX itn_household_pair_row_a_idx ON :"tgt".itn_household_pair (household_row_id_a);
CREATE INDEX itn_household_pair_row_b_idx ON :"tgt".itn_household_pair (household_row_id_b);
CREATE INDEX itn_household_pair_officer_idx ON :"tgt".itn_household_pair (officer_code);

COMMENT ON MATERIALIZED VIEW :"tgt".itn_household_pair IS
  'ITN candidate duplicate pairs: one row per pair of counted household rows in one locality sharing a card, a list '
  'entry or a name within two edits, and a second (side B) when household B''s team has another officer, supervisor '
  'or warehouse (key pair_key, side; count pairs as distinct pair_key). Agreement on name, card, people, nets, team, workday, visit and '
  'list entry, a combined score with weights calibrated on the reviewed past campaigns, and likely or possible flags '
  '(contract, Household checks; itn014). Candidates for follow-up, not proof.';

-- A plain view over the materialized view, for Excel's Power Query: its PostgreSQL navigation may list only tables
-- and views. Dropped and recreated with the view above.
CREATE VIEW :"tgt".itn_household_pair_v AS SELECT * FROM :"tgt".itn_household_pair;
COMMENT ON VIEW :"tgt".itn_household_pair_v IS
  'The rows of itn_household_pair (one per pair and follow-up side), as a plain view for Excel''s Power Query (B8).';

COMMIT;
