-- Dec 2024 replayed on its own configuration (validation of the analytics against a finished campaign): builds the
-- platform-shaped tables of itn_dec2024_src from Dec 2024's DataRun configuration and the loaded extracts, so the
-- same build SQL can run on it. Run by `itn.py validate-dec2024` with src=public, tgt=itn_dec2024_src and
-- activity_uid set to the replay activity, after itn_validation.py loaded dec_plan (the per-village targets and the
-- operation room's recorded outcomes, target_ppd_level) and dec_list (the pre-loaded household lists).
--
-- The three team distribution activities (phases 1-3) become one replay activity, as ITNS2026 holds its phases in one.
-- Every assignment carries its phase in properties_map; the first assignment of each targeted village (earliest start
-- day) also carries the village's target nets and people. Tables are copies, not views over public, so a sync that
-- recreates a source table cannot drop them.

\set ON_ERROR_STOP on
BEGIN;
SET LOCAL statement_timeout = '15min';

CREATE TEMP TABLE dec_phase_activity (phase smallint, activity_uid text) ON COMMIT DROP;
INSERT INTO dec_phase_activity VALUES (1, 'lNfYSY0wNFA'), (2, 'RHl5bdmYXVr'), (3, 'fKKNnWExj5l');

CREATE TABLE :"tgt".activity AS SELECT * FROM :"src".activity WHERE uid = 'lNfYSY0wNFA';
UPDATE :"tgt".activity SET uid = :'activity_uid', name = 'ITN Dec 2024 replay (validation)';

CREATE TABLE :"tgt".team AS
SELECT t.* FROM :"src".team t JOIN :"src".activity a ON a.id = t.activity_id
WHERE a.uid IN (SELECT activity_uid FROM dec_phase_activity);
UPDATE :"tgt".team SET activity_id = (SELECT id FROM :"tgt".activity);

CREATE TABLE :"tgt".team_managed_teams AS
SELECT l.* FROM :"src".team_managed_teams l WHERE l.managed_team_id IN (SELECT id FROM :"tgt".team);

CREATE TABLE :"tgt".team_user AS
SELECT tu.team_id, tu.user_id FROM :"src".team_user tu WHERE tu.team_id IN (SELECT id FROM :"tgt".team);
CREATE TABLE :"tgt".app_user AS
SELECT u.id, u.uid, u.first_name, u.activated FROM :"src".app_user u WHERE u.id IN (SELECT user_id FROM :"tgt".team_user);

CREATE TABLE :"tgt".org_unit AS SELECT * FROM :"src".org_unit;
-- the distribution form, and the stock forms its phase 3 recorded in their 2026 shape (itn015)
CREATE TABLE :"tgt".canonical_element AS SELECT * FROM :"src".canonical_element
WHERE template_uid IN ('Tcf3Ks9ZRpB', 'oHpNiSgUOT4', 'A3Ao5Dsxyac', 'pBLU5LcKCVF');
CREATE TABLE :"tgt".data_template_version AS
SELECT * FROM :"src".data_template_version WHERE template_uid IN ('Tcf3Ks9ZRpB', 'oHpNiSgUOT4', 'A3Ao5Dsxyac', 'pBLU5LcKCVF');

CREATE TABLE :"tgt".assignment AS
SELECT s.*, pa.phase AS replay_phase
FROM :"src".assignment s
JOIN :"src".activity a ON a.id = s.activity_id
JOIN dec_phase_activity pa ON pa.activity_uid = a.uid
WHERE NOT coalesce(s.deleted, false) AND s.deleted_at IS NULL;
UPDATE :"tgt".assignment SET activity_id = (SELECT id FROM :"tgt".activity);
WITH first_share AS (  -- the village's first assignment in its phase carries the target
    SELECT DISTINCT ON (s.org_unit_id, s.replay_phase) s.uid, p.itns, p.population
    FROM :"tgt".assignment s
    JOIN :"tgt".org_unit ou ON ou.id = s.org_unit_id
    JOIN :"tgt".dec_plan p ON p.org_unit_uid = ou.uid AND p.phase = s.replay_phase
    ORDER BY s.org_unit_id, s.replay_phase, s.start_day NULLS LAST, s.uid
)
UPDATE :"tgt".assignment s
SET properties_map = (jsonb_build_object('phase', s.replay_phase)
                      || CASE WHEN f.uid IS NOT NULL
                              THEN jsonb_strip_nulls(jsonb_build_object('itns', f.itns, 'population', f.population))
                              ELSE '{}'::jsonb END)::text
FROM :"tgt".assignment s2
LEFT JOIN first_share f ON f.uid = s2.uid
WHERE s2.uid = s.uid;
ALTER TABLE :"tgt".assignment DROP COLUMN replay_phase;

CREATE TABLE :"tgt".reference_entry_list AS  -- the pre-loaded lists, as entries that existed before the campaign
SELECT d.entry_uid AS id, d.entry_uid AS uid, 'preloaded'::text AS created_by, ou.id AS org_unit_id,
       now()::timestamp AS created_date, d.display_name, NULL::text AS last_modified_by,
       NULL::timestamp AS last_modified_date, NULL::text AS first_registered_activity_id,
       now() AS _airbyte_extracted_at  -- read by itn_refresh for the source sync time
FROM :"tgt".dec_list d
JOIN :"tgt".org_unit ou ON ou.uid = d.org_unit_uid;
CREATE TABLE :"tgt".reference_entry_extra AS SELECT * FROM :"tgt".reference_entry_list WITH NO DATA;
CREATE VIEW :"tgt".reference_entry AS
    SELECT * FROM :"tgt".reference_entry_list UNION ALL SELECT * FROM :"tgt".reference_entry_extra;

CREATE TABLE :"tgt".data_submission AS SELECT * FROM :"src".data_submission WITH NO DATA;
CREATE TABLE :"tgt".events AS SELECT * FROM :"src".events WITH NO DATA;
CREATE TABLE :"tgt".tall_canonical AS SELECT * FROM :"src".tall_canonical WITH NO DATA;
CREATE TABLE :"tgt".held_submission AS SELECT * FROM :"src".held_submission WITH NO DATA;
CREATE TABLE :"tgt".go_live_rule AS SELECT * FROM :"src".go_live_rule WITH NO DATA;

SELECT format('dec2024 source: %s teams, %s assignments (%s with a target), %s list entries on %s villages',
              (SELECT count(*) FROM :"tgt".team), (SELECT count(*) FROM :"tgt".assignment),
              (SELECT count(*) FROM :"tgt".assignment WHERE properties_map LIKE '%itns%'),
              (SELECT count(*) FROM :"tgt".reference_entry_list),
              (SELECT count(DISTINCT org_unit_id) FROM :"tgt".reference_entry_list));
COMMIT;
