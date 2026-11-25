-- Past campaigns replayed on the 2026 route (review data, roadmap B7): turns the rows that itn_review.py mapped and
-- uploaded (replay_visit, replay_household) into contract-shaped submissions, as the phone would send them.
-- Run by `itn.py review-data` with src=public, tgt=itn_review_src and fn=itn_review (the schema holding
-- itn_normalise_name), after 50_build_itn_rehearsal_source.sql and the upload.
--
-- A household takes the list entry of its locality whose normalised name equals its list_name, the name the team
-- picked from the list: the k-th household with a name takes the k-th entry with it. An empty list_name, or a name
-- the list lacks, makes a new entry under the household's name, as a team registers it. replay_household keeps each
-- row's past campaign, row id and review marks, so the flags can be set against the past reviewers' decisions.

\set ON_ERROR_STOP on
BEGIN;
SET LOCAL statement_timeout = '60min';
SET LOCAL work_mem = '256MB';

CREATE INDEX ON :"tgt".replay_household (submission_uid);

CREATE TEMP SEQUENCE rp_tall START 700000000000;
CREATE TEMP TABLE rp_ce ON COMMIT DROP AS
SELECT canonical_path, id FROM :"src".canonical_element WHERE template_uid = 'Tcf3Ks9ZRpB';
CREATE TEMP TABLE rp_version ON COMMIT DROP AS
SELECT uid FROM :"src".data_template_version WHERE template_uid = 'Tcf3Ks9ZRpB' AND version_number = 32;

CREATE TEMP TABLE rp_list ON COMMIT DROP AS  -- the replayed localities' 2026 list entries, by normalised name
SELECT ou.uid AS locality_uid, re.uid AS entry_uid, x.nname,
       row_number() OVER (PARTITION BY ou.uid, x.nname ORDER BY re.uid) AS k
FROM :"src".reference_entry re
JOIN :"src".org_unit ou ON ou.id = re.org_unit_id
CROSS JOIN LATERAL (SELECT :"fn".itn_normalise_name(re.display_name) AS nname) x
WHERE re.first_registered_activity_id IS NULL
  AND ou.uid IN (SELECT DISTINCT locality_uid FROM :"tgt".replay_household);
CREATE INDEX ON rp_list (locality_uid, nname, k);

CREATE TEMP TABLE rp_hh ON COMMIT DROP AS
WITH h AS (
    SELECT h.*, v.created_utc, v.team_uid, v.assignment_uid, x.nname,
           row_number() OVER (PARTITION BY h.locality_uid, x.nname ORDER BY v.finished_utc, h.idx) AS k
    FROM :"tgt".replay_household h
    JOIN :"tgt".replay_visit v ON v.uid = h.submission_uid
    CROSS JOIN LATERAL (SELECT :"fn".itn_normalise_name(nullif(h.list_name, '')) AS nname) x
)
SELECT h.*, coalesce(l.entry_uid, h.hid || 'N') AS entry_uid, (l.entry_uid IS NULL) AS new_entry
FROM h
LEFT JOIN rp_list l ON l.locality_uid = h.locality_uid AND l.nname = h.nname AND l.k = h.k;

INSERT INTO :"tgt".reference_entry_extra
    (id, uid, org_unit_id, display_name, first_registered_activity_id, created_date, created_by)
SELECT h.entry_uid, h.entry_uid, ou.id, h.household_name, a.id, h.created_utc, 'replay'
FROM rp_hh h
JOIN :"src".org_unit ou ON ou.uid = h.locality_uid
CROSS JOIN (SELECT id FROM :"src".activity WHERE uid = :'activity_uid') a
WHERE h.new_entry;

INSERT INTO :"tgt".data_submission
    (uid, id, template_uid, template_version_uid, template_version_no, activity_uid, assignment_uid, team_uid,
     team_code, org_unit_uid, org_unit_code, start_entry_time, finished_entry_time, created_date, last_modified_date,
     deleted, form_data, submission_version)
SELECT v.uid, v.uid, 'Tcf3Ks9ZRpB', (SELECT uid FROM rp_version), 32, :'activity_uid', v.assignment_uid, v.team_uid,
       v.team_code, v.locality_uid, v.locality_code, v.finished_utc - interval '30 minutes', v.finished_utc,
       v.created_utc, v.created_utc, false,
       jsonb_build_object('households_information',
           jsonb_build_object('householdnames', coalesce(h.rows, '[]'::jsonb)))::text, 1
FROM :"tgt".replay_visit v
LEFT JOIN (SELECT submission_uid,
                  jsonb_agg(jsonb_build_object('_id', hid, '_index', idx, '_parentId', submission_uid || 'R',
                                               'householdreference', entry_uid, 'householdheadserialnumber', card)
                            ORDER BY idx) AS rows
           FROM rp_hh GROUP BY submission_uid) h ON h.submission_uid = v.uid;

INSERT INTO :"tgt".events
    (event_id, submission_uid, submission_id, parent_event_id, template_uid, activity_uid, org_unit_uid, team_uid,
     assignment_uid, event_type, created_at)
SELECT v.uid || 'R', v.uid, v.uid, NULL, 'Tcf3Ks9ZRpB', :'activity_uid', v.locality_uid, v.team_uid, v.assignment_uid,
       'root', v.created_utc
FROM :"tgt".replay_visit v
UNION ALL
SELECT h.hid, h.submission_uid, h.submission_uid, h.submission_uid || 'R', 'Tcf3Ks9ZRpB', :'activity_uid',
       h.locality_uid, h.team_uid, h.assignment_uid, 'repeat', h.created_utc
FROM rp_hh h;

INSERT INTO :"tgt".tall_canonical
    (tall_id, submission_uid, submission_id, instance_key, canonical_element_id, template_uid, template_version_uid,
     activity_uid, org_unit_uid, team_uid, assignment_uid, element_path, value_text, value_number, created_at)
SELECT nextval('rp_tall'), v.uid, v.uid, v.uid || 'R', ce.id, 'Tcf3Ks9ZRpB', (SELECT uid FROM rp_version),
       :'activity_uid', v.locality_uid, v.team_uid, v.assignment_uid, f.path, f.txt, f.num, v.created_utc
FROM :"tgt".replay_visit v
CROSS JOIN LATERAL (VALUES
    ('status', v.status, NULL::numeric),
    ('workday', v.workday::text, NULL),
    ('settlement', v.settlement, NULL),
    ('completionstatus', v.completion, NULL),
    ('completionpercentage', round(v.percentage)::text, round(v.percentage)),
    ('rescheduledto', v.rescheduled_to, NULL),
    ('notargetingreasons', v.reason, NULL),
    ('otherreasonfornotargeting', v.reason_other, NULL),
    ('mergedwithothervillage', v.merged_with, NULL),
    ('targetedbyotherteamnum', v.other_team, NULL),
    ('targetedbyotherteamname', v.other_team_name, NULL)
) AS f(path, txt, num)
JOIN rp_ce ce ON ce.canonical_path = f.path
WHERE f.txt IS NOT NULL;

INSERT INTO :"tgt".tall_canonical
    (tall_id, submission_uid, submission_id, instance_key, canonical_element_id, template_uid, template_version_uid,
     activity_uid, org_unit_uid, team_uid, assignment_uid, element_path, repeat_index, repeat_instance_id,
     parent_instance_id, value_text, value_number, created_at)
SELECT nextval('rp_tall'), h.submission_uid, h.submission_uid, h.hid, ce.id, 'Tcf3Ks9ZRpB', (SELECT uid FROM rp_version),
       :'activity_uid', h.locality_uid, h.team_uid, h.assignment_uid,
       'households_information.householdnames[' || h.idx || '].' || split_part(f.path, '.', 2), h.idx, h.hid,
       h.submission_uid || 'R', f.txt, f.num, h.created_utc
FROM rp_hh h
CROSS JOIN LATERAL (VALUES
    ('householdnames.population', h.population::text, h.population),
    ('householdnames.malepopulation', h.male::text, h.male),
    ('householdnames.femalepopulation', h.female::text, h.female),
    ('householdnames.childrenmalecount', h.children_male::text, h.children_male),
    ('householdnames.childrenfemalecount', h.children_female::text, h.children_female),
    ('householdnames.pregnantwomen', h.pregnant::text, h.pregnant),
    ('householdnames.displacedresidentscount', h.displaced::text, h.displaced),
    ('householdnames.itns', h.nets::text, h.nets),
    ('householdnames.householdheadserialnumber', h.card, CASE WHEN h.card ~ '^\d{1,15}$' THEN h.card::numeric END),
    ('householdnames.householdreference', h.entry_uid, NULL)
) AS f(path, txt, num)
JOIN rp_ce ce ON ce.canonical_path = f.path
WHERE f.txt IS NOT NULL;

COMMENT ON TABLE :"tgt".replay_visit IS
  'Review data: past visits mapped onto the 2026 route by itn_review.py (2026 share, team and workday; past status '
  'and details; campaign and past visit key as lineage).';
COMMENT ON TABLE :"tgt".replay_household IS
  'Review data: past household rows mapped onto the replayed visits (hid is the household row id in the facts), with '
  'their past campaign, row id and review marks.';

SELECT format('replay: %s visits, %s households (%s took a list entry, %s became new entries); by campaign: %s',
              (SELECT count(*) FROM :"tgt".replay_visit), (SELECT count(*) FROM rp_hh),
              (SELECT count(*) FROM rp_hh WHERE NOT new_entry), (SELECT count(*) FROM rp_hh WHERE new_entry),
              (SELECT string_agg(campaign || ' ' || n, ', ' ORDER BY campaign)
               FROM (SELECT campaign, count(*) AS n FROM :"tgt".replay_visit GROUP BY 1) c));
COMMIT;
