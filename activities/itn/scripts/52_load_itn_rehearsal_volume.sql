-- Full-volume rehearsal data (roadmap A5), for the refresh speed test (A6) and the Excel load test (B8.0).
-- Generated inside the database so millions of rows never cross ssh. Run by `itn.py rehearsal --volume` with
-- src=public and tgt=itn_rehearsal_src, after the named cases are loaded.
--
-- Every plan-carrying share gets one visit per day from its start day to its expected end day: IN_PROGRESS, then
-- DONE with FULL on the last day. Households number planned people / 6.5, split across the visits, with 3-10 people
-- each; they take the locality's listed entries in order while the list lasts. Dates follow the rehearsal calendar
-- of itn_rehearsal.py (phase day 1: 2026-11-28, 2026-12-12, 2026-12-26), at 15:00 Yemen time.

\set ON_ERROR_STOP on
BEGIN;
SET LOCAL statement_timeout = '60min';
SET LOCAL work_mem = '256MB';

CREATE TEMP SEQUENCE vol_tall START 800000000000;
CREATE TEMP TABLE vol_ce ON COMMIT DROP AS
SELECT canonical_path, id FROM :"src".canonical_element WHERE template_uid = 'Tcf3Ks9ZRpB';
CREATE TEMP TABLE vol_version ON COMMIT DROP AS
SELECT uid FROM :"src".data_template_version WHERE template_uid = 'Tcf3Ks9ZRpB' AND version_number = 32;

CREATE TEMP TABLE vol_share ON COMMIT DROP AS
SELECT c.assignment_uid, c.locality_uid, c.locality_code, c.team_uid, c.team_code, c.phase, c.planned_day,
       greatest(coalesce(c.expected_end_day, c.planned_day), c.planned_day) AS end_day,
       greatest(1, round(c.planned_people / 6.5))::int AS households
FROM itn_work.itn_assignment_context c
WHERE c.has_plan AND c.planned_day IS NOT NULL AND c.planned_people IS NOT NULL;

CREATE TEMP TABLE vol_visit ON COMMIT DROP AS
WITH v AS (
    SELECT 'V' || substr(md5(s.assignment_uid || ':' || d), 1, 10) AS uid, s.*, d AS workday, (d = s.end_day) AS last_day,
           CASE WHEN d = s.end_day
                THEN s.households - (s.households / (s.end_day - s.planned_day + 1)) * (s.end_day - s.planned_day)
                ELSE s.households / (s.end_day - s.planned_day + 1) END AS n_households,
           ((cal.day1 + (d - 1)) + time '12:00') AS finished_utc
    FROM vol_share s
    JOIN (VALUES (1, date '2026-11-28'), (2, date '2026-12-12'), (3, date '2026-12-26')) AS cal(phase, day1)
      ON cal.phase = s.phase
    CROSS JOIN LATERAL generate_series(s.planned_day::int, s.end_day::int) AS d
)
SELECT v.*, sum(v.n_households) OVER (PARTITION BY v.assignment_uid ORDER BY v.workday) - v.n_households AS hh_offset
FROM v;

CREATE TEMP TABLE vol_entry ON COMMIT DROP AS
SELECT ou.uid AS locality_uid, re.uid AS entry_uid,
       row_number() OVER (PARTITION BY re.org_unit_id ORDER BY re.uid) AS k
FROM :"src".reference_entry re
JOIN :"src".org_unit ou ON ou.id = re.org_unit_id
WHERE re.first_registered_activity_id IS NULL
  AND ou.uid IN (SELECT locality_uid FROM vol_share);
CREATE INDEX ON vol_entry (locality_uid, k);

CREATE TEMP TABLE vol_hh ON COMMIT DROP AS
SELECT v.uid AS submission_uid, v.uid || 'H' || lpad(i::text, 4, '0') AS hid, i - 1 AS idx,
       v.locality_uid, v.team_uid, v.assignment_uid, v.finished_utc,
       3 + (abs(hashtext(v.uid || i)) % 8) AS people, e.entry_uid,
       (100000000 + row_number() OVER ())::text AS card
FROM vol_visit v
CROSS JOIN LATERAL generate_series(1, v.n_households) AS i
LEFT JOIN vol_entry e ON e.locality_uid = v.locality_uid AND e.k = v.hh_offset + i;

INSERT INTO :"tgt".data_submission
    (uid, id, template_uid, template_version_uid, template_version_no, activity_uid, assignment_uid, team_uid,
     team_code, org_unit_uid, org_unit_code, start_entry_time, finished_entry_time, created_date, last_modified_date,
     deleted, form_data, submission_version)
SELECT v.uid, v.uid, 'Tcf3Ks9ZRpB', (SELECT uid FROM vol_version), 32, :'activity_uid', v.assignment_uid, v.team_uid,
       v.team_code, v.locality_uid, v.locality_code, v.finished_utc - interval '30 minutes', v.finished_utc,
       v.finished_utc + interval '1 hour', v.finished_utc + interval '1 hour', false,
       jsonb_build_object('households_information',
           jsonb_build_object('householdnames', coalesce(h.rows, '[]'::jsonb)))::text, 1
FROM vol_visit v
LEFT JOIN (SELECT submission_uid,
                  jsonb_agg(jsonb_build_object('_id', hid, '_index', idx, '_parentId', submission_uid || 'R',
                                               'householdreference', entry_uid, 'householdheadserialnumber', card)
                            ORDER BY idx) AS rows
           FROM vol_hh GROUP BY submission_uid) h ON h.submission_uid = v.uid;

INSERT INTO :"tgt".events
    (event_id, submission_uid, submission_id, parent_event_id, template_uid, activity_uid, org_unit_uid, team_uid,
     assignment_uid, event_type, created_at)
SELECT v.uid || 'R', v.uid, v.uid, NULL, 'Tcf3Ks9ZRpB', :'activity_uid', v.locality_uid, v.team_uid, v.assignment_uid,
       'root', v.finished_utc + interval '1 hour'
FROM vol_visit v
UNION ALL
SELECT h.hid, h.submission_uid, h.submission_uid, h.submission_uid || 'R', 'Tcf3Ks9ZRpB', :'activity_uid',
       h.locality_uid, h.team_uid, h.assignment_uid, 'repeat', h.finished_utc + interval '1 hour'
FROM vol_hh h;

INSERT INTO :"tgt".tall_canonical
    (tall_id, submission_uid, submission_id, instance_key, canonical_element_id, template_uid, template_version_uid,
     activity_uid, org_unit_uid, team_uid, assignment_uid, element_path, value_text, value_number, created_at)
SELECT nextval('vol_tall'), v.uid, v.uid, v.uid || 'R', ce.id, 'Tcf3Ks9ZRpB', (SELECT uid FROM vol_version),
       :'activity_uid', v.locality_uid, v.team_uid, v.assignment_uid, f.path, f.txt, f.num,
       v.finished_utc + interval '1 hour'
FROM vol_visit v
CROSS JOIN LATERAL (VALUES
    ('status', CASE WHEN v.last_day THEN 'DONE' ELSE 'IN_PROGRESS' END, NULL::numeric),
    ('workday', v.workday::text, NULL),
    ('settlement', 'resident', NULL),
    ('completionstatus', CASE WHEN v.last_day THEN 'FULL' END, NULL),
    ('completionpercentage', CASE WHEN v.last_day THEN '100' END, CASE WHEN v.last_day THEN 100 END)
) AS f(path, txt, num)
JOIN vol_ce ce ON ce.canonical_path = f.path
WHERE f.txt IS NOT NULL;

INSERT INTO :"tgt".tall_canonical
    (tall_id, submission_uid, submission_id, instance_key, canonical_element_id, template_uid, template_version_uid,
     activity_uid, org_unit_uid, team_uid, assignment_uid, element_path, repeat_index, repeat_instance_id,
     parent_instance_id, value_text, value_number, created_at)
SELECT nextval('vol_tall'), h.submission_uid, h.submission_uid, h.hid, ce.id, 'Tcf3Ks9ZRpB', (SELECT uid FROM vol_version),
       :'activity_uid', h.locality_uid, h.team_uid, h.assignment_uid,
       'households_information.householdnames[' || h.idx || '].' || split_part(f.path, '.', 2), h.idx, h.hid,
       h.submission_uid || 'R', f.num::text, f.num, h.finished_utc + interval '1 hour'
FROM vol_hh h
CROSS JOIN LATERAL (VALUES
    ('householdnames.population', h.people::numeric),
    ('householdnames.malepopulation', (h.people / 2)::numeric),
    ('householdnames.femalepopulation', (h.people - h.people / 2)::numeric),
    ('householdnames.childrenmalecount', CASE WHEN h.people >= 3 THEN 1 ELSE 0 END::numeric),
    ('householdnames.childrenfemalecount', CASE WHEN h.people >= 4 THEN 1 ELSE 0 END::numeric),
    ('householdnames.pregnantwomen', CASE WHEN abs(hashtext(h.hid)) % 10 = 0 THEN 1 ELSE 0 END::numeric),
    ('householdnames.displacedresidentscount', 0::numeric),
    ('householdnames.itns', greatest(1, h.people / 2)::numeric),
    ('householdnames.householdheadserialnumber', h.card::numeric)
) AS f(path, num)
JOIN vol_ce ce ON ce.canonical_path = f.path
UNION ALL
SELECT nextval('vol_tall'), h.submission_uid, h.submission_uid, h.hid, ce.id, 'Tcf3Ks9ZRpB', (SELECT uid FROM vol_version),
       :'activity_uid', h.locality_uid, h.team_uid, h.assignment_uid,
       'households_information.householdnames[' || h.idx || '].householdreference', h.idx, h.hid,
       h.submission_uid || 'R', h.entry_uid, NULL, h.finished_utc + interval '1 hour'
FROM vol_hh h
JOIN vol_ce ce ON ce.canonical_path = 'householdnames.householdreference'
WHERE h.entry_uid IS NOT NULL;

SELECT format('volume: %s visits, %s households', (SELECT count(*) FROM vol_visit), (SELECT count(*) FROM vol_hh));
COMMIT;
