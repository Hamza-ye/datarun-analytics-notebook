-- ITN listed households (roadmap W2): one row per household on a campaign village's pre-campaign list (key entry_uid),
-- with whether the campaign has a record of it. In a village reported done, a listed household with no record and no
-- similar new name is "without record": the operation room's list of households possibly missed (itn024).
-- A list entry is a reference_entry that existed before the campaign (no first activity), as listed_households counts
-- them. Served: a counted household row picked it from the list. Similar new: a household registered new in the same
-- village under the same normalised name, or one of at most two letters apart that shares the first name, so the
-- household may have been recorded again under another spelling.
-- Place, team and officer columns are the labels of the village's first share. Built after itn_locality_progress,
-- whose shares say whether the village is done. Psql variables: src, tgt, activity_uid.
-- Needs the fuzzystrmatch extension (operations/install_matching_extensions.sql).
-- Column labels and descriptions: inputs/itn_column_descriptions.csv, set as comments by step 48.

\set ON_ERROR_STOP on
BEGIN;
SET LOCAL statement_timeout = '15min';
SET LOCAL enable_nestloop = off;

DROP MATERIALIZED VIEW IF EXISTS :"tgt".itn_list_entry CASCADE;
CREATE MATERIALIZED VIEW :"tgt".itn_list_entry AS
WITH village AS (  -- each campaign village: the labels of its first share, and whether all its shares are done
    SELECT locality_uid,
           min(share_key) FILTER (WHERE listed_households > 0) AS first_share,
           bool_and(coverage_state = 'done') AS done
    FROM :"tgt".itn_locality_progress
    GROUP BY locality_uid
),
entry AS (
    SELECT re.uid AS entry_uid, re.display_name AS household_name, :"tgt".itn_normalise_name(re.display_name) AS nm,
           ou.uid AS locality_uid
    FROM :"src".reference_entry re
    JOIN :"src".org_unit ou ON ou.id = re.org_unit_id
    WHERE re.first_registered_activity_id IS NULL
      AND ou.uid IN (SELECT locality_uid FROM village)
),
served AS (  -- counted household rows that picked the entry, wherever they were recorded
    SELECT entry_uid, count(*) AS household_rows, min(household_row_id) AS household_row_id, min(workday) AS workday,
           string_agg(DISTINCT team_code, ', ') AS team_codes
    FROM :"tgt".itn_household_fact
    WHERE NOT before_start AND list_status = 'listed'
    GROUP BY entry_uid
),
new_household AS (
    SELECT household_row_id, locality_uid, household_name, normalised_name AS nm
    FROM :"tgt".itn_household_fact
    WHERE NOT before_start AND list_status = 'new' AND normalised_name IS NOT NULL
),
similar_new AS (  -- the closest new household of the same village for each listed household not served
    SELECT DISTINCT ON (e.entry_uid) e.entry_uid, n.household_row_id, n.household_name,
           CASE WHEN n.nm = e.nm THEN 'same name' ELSE 'near name' END AS kind
    FROM entry e
    JOIN new_household n ON n.locality_uid = e.locality_uid
     AND (n.nm = e.nm
          OR (split_part(n.nm, ' ', 1) = split_part(e.nm, ' ', 1) AND length(e.nm) > 8
              AND abs(length(n.nm) - length(e.nm)) <= 2 AND extensions.levenshtein(n.nm, e.nm) <= 2))
    WHERE e.entry_uid NOT IN (SELECT entry_uid FROM served)
    ORDER BY e.entry_uid, (n.nm = e.nm) DESC, extensions.levenshtein(n.nm, e.nm), n.household_row_id
)
SELECT
    e.entry_uid,
    e.household_name,
    e.nm AS normalised_name,
    p.phase,
    p.governorate,
    p.district,
    p.subdistrict,
    p.locality_code,
    p.locality_name,
    e.locality_uid,
    p.warehouse,
    p.supervisor_team,
    p.supervisor_user_names,
    p.team_code,
    p.team_user_names,
    p.officer_code,
    p.planned_day,
    coalesce(v.done, false) AS village_done,
    (s.entry_uid IS NOT NULL) AS served,
    coalesce(s.household_rows, 0) AS household_rows,
    s.household_row_id,
    s.workday AS served_workday,
    s.team_codes AS served_by_team,
    m.household_row_id AS similar_new_row_id,
    m.household_name AS similar_new_name,
    m.kind AS similar_kind,
    (coalesce(v.done, false) AND s.entry_uid IS NULL AND m.entry_uid IS NULL) AS without_record,
    :'src'::text AS source_schema,
    now() AS built_at
FROM entry e
JOIN village v ON v.locality_uid = e.locality_uid
LEFT JOIN :"tgt".itn_locality_progress p ON p.share_key = v.first_share
LEFT JOIN served s ON s.entry_uid = e.entry_uid
LEFT JOIN similar_new m ON m.entry_uid = e.entry_uid;

CREATE UNIQUE INDEX itn_list_entry_key ON :"tgt".itn_list_entry (entry_uid);
CREATE INDEX itn_list_entry_locality_idx ON :"tgt".itn_list_entry (locality_uid);
CREATE INDEX itn_list_entry_officer_idx ON :"tgt".itn_list_entry (officer_code);

COMMENT ON MATERIALIZED VIEW :"tgt".itn_list_entry IS
  'ITN listed households: one row per household on a campaign village''s pre-campaign list (key entry_uid): served from '
  'the list, a similar new name in the village, and "without record" when the village is done and neither exists. '
  'Labels from the village''s first share. Refreshed after the progress views.';

-- A plain view over the materialized view, for Excel's Power Query (as for the other materialized views).
CREATE VIEW :"tgt".itn_list_entry_v AS SELECT * FROM :"tgt".itn_list_entry;
COMMENT ON VIEW :"tgt".itn_list_entry_v IS
  'The rows of itn_list_entry (one per listed household), as a plain view for Excel''s Power Query (roadmap B8).';

COMMIT;
