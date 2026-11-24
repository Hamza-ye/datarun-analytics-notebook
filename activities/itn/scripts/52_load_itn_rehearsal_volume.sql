-- Full-volume rehearsal data (roadmap A5): for the refresh speed test (A6), the Excel load test (B8.0) and the
-- dashboard review data (B7). Generated inside the database so millions of rows never cross ssh. Run with src=public
-- and tgt a freshly built rehearsal source schema (50_build_itn_rehearsal_source.sql): by `itn.py rehearsal --volume`
-- after the named cases are loaded, and by `itn.py review-data`.
--
-- Psql variables, with their defaults: day1_p1, day1_p2, day1_p3 (2026-11-28, 2026-12-12, 2026-12-26), each phase's
-- first distribution day; as_of (infinity), a UTC time after which no upload has arrived yet, so a phase can stop
-- partway; variety (false).
--
-- Every plan-carrying share gets one visit per day from its start day to its expected end day: IN_PROGRESS, then
-- DONE with FULL on the last day. Households number planned people / 6.5, split across the visits, with 3-10 people
-- each; they take the locality's listed entries in order while the list lasts. Visits finish between 09:00 and 18:00
-- Yemen time and arrive an hour later.
-- With variety, shares behave as a field week does, chosen by a hash of their assignment uid: 4% never start, 4% run a
-- day over and stay IN_PROGRESS, 2% are RESCHEDULED, 1% CANCELLED, 0.5% MERGED and 3% end DONE with PARTIAL. Their
-- households number 80-120% of the plan's; 3% of uploads arrive 30 hours late; a few households are very large, of
-- one person, without nets, or repeat the previous household's card or name; households beyond the list are new
-- entries, as teams register them.

\set ON_ERROR_STOP on
\if :{?day1_p1}
\else
\set day1_p1 2026-11-28
\endif
\if :{?day1_p2}
\else
\set day1_p2 2026-12-12
\endif
\if :{?day1_p3}
\else
\set day1_p3 2026-12-26
\endif
\if :{?as_of}
\else
\set as_of infinity
\endif
\if :{?variety}
\else
\set variety false
\endif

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
       greatest(1, round(c.planned_people / 6.5 * x.factor))::int AS households, x.profile
FROM itn_work.itn_assignment_context c
CROSS JOIN LATERAL (SELECT abs(hashtext(c.assignment_uid)) % 1000 AS h,
                           abs(hashtext(c.assignment_uid || ':q')) % 41 AS q) hv
CROSS JOIN LATERAL (
    SELECT CASE WHEN NOT :variety THEN 'normal'
                WHEN hv.h < 40 THEN 'not started'
                WHEN hv.h < 80 THEN 'slow'
                WHEN hv.h < 100 THEN 'rescheduled'
                WHEN hv.h < 110 THEN 'cancelled'
                WHEN hv.h < 115 THEN 'merged'
                WHEN hv.h < 145 THEN 'partial'
                ELSE 'normal' END AS profile,
           CASE WHEN :variety THEN 0.80 + hv.q / 100.0 ELSE 1 END AS factor
) x
WHERE c.has_plan AND c.planned_day IS NOT NULL AND c.planned_people IS NOT NULL;

CREATE TEMP TABLE vol_visit ON COMMIT DROP AS
WITH s AS (
    SELECT s.*,
           CASE WHEN s.profile = 'slow' THEN least(s.end_day + 1, 6)
                WHEN s.profile IN ('rescheduled', 'cancelled', 'merged') THEN s.planned_day
                ELSE s.end_day END AS stop_day
    FROM vol_share s
    WHERE s.profile <> 'not started'
),
v AS (
    SELECT 'V' || substr(md5(s.assignment_uid || ':' || d), 1, 10) AS uid, s.*, d AS workday, (d = s.stop_day) AS last_day,
           CASE WHEN s.profile IN ('rescheduled', 'cancelled', 'merged') THEN 0
                WHEN d = s.stop_day
                THEN s.households - (s.households / (s.stop_day - s.planned_day + 1)) * (s.stop_day - s.planned_day)
                ELSE s.households / (s.stop_day - s.planned_day + 1) END AS n_households,
           (cal.day1 + (d - 1)) + time '06:00'
               + make_interval(mins => abs(hashtext(s.assignment_uid || ':' || d || ':t')) % 540) AS finished_utc
    FROM s
    JOIN (VALUES (1, :'day1_p1'::date), (2, :'day1_p2'::date), (3, :'day1_p3'::date)) AS cal(phase, day1)
      ON cal.phase = s.phase
    CROSS JOIN LATERAL generate_series(s.planned_day::int, s.stop_day::int) AS d
),
w AS (
    SELECT v.*,
           v.finished_utc + CASE WHEN :variety AND abs(hashtext(v.uid || ':late')) % 100 < 3 THEN interval '30 hours'
                                 ELSE interval '1 hour' END AS created_utc,
           CASE WHEN v.profile = 'rescheduled' THEN 'RESCHEDULED'
                WHEN v.profile = 'cancelled' THEN 'CANCELLED'
                WHEN v.profile = 'merged' THEN 'MERGED'
                WHEN v.last_day AND v.profile <> 'slow' THEN 'DONE'
                ELSE 'IN_PROGRESS' END AS status
    FROM v
)
SELECT w.*, sum(w.n_households) OVER (PARTITION BY w.assignment_uid ORDER BY w.workday) - w.n_households AS hh_offset
FROM w
WHERE w.created_utc <= :'as_of'::timestamp;

CREATE TEMP TABLE vol_entry ON COMMIT DROP AS
SELECT ou.uid AS locality_uid, re.uid AS entry_uid,
       row_number() OVER (PARTITION BY re.org_unit_id ORDER BY re.uid) AS k
FROM :"src".reference_entry re
JOIN :"src".org_unit ou ON ou.id = re.org_unit_id
WHERE re.first_registered_activity_id IS NULL
  AND ou.uid IN (SELECT locality_uid FROM vol_share);
CREATE INDEX ON vol_entry (locality_uid, k);

CREATE TEMP TABLE vol_hh ON COMMIT DROP AS
WITH h AS (
    SELECT v.uid AS submission_uid, v.uid || 'H' || lpad(i::text, 4, '0') AS hid, i - 1 AS idx,
           v.locality_uid, v.team_uid, v.assignment_uid, v.finished_utc, v.created_utc,
           CASE WHEN :variety AND hx.h < 10 THEN 31 + hx.h
                WHEN :variety AND hx.h < 15 THEN 1
                ELSE 3 + (abs(hashtext(v.uid || i)) % 8) END AS people,
           (:variety AND hx.h BETWEEN 15 AND 17) AS no_nets,
           (:variety AND hx.h BETWEEN 20 AND 24) AS repeat_card,
           (:variety AND hx.h BETWEEN 25 AND 34) AS repeat_name,
           e.entry_uid AS listed_entry_uid,
           100000000 + row_number() OVER (ORDER BY v.uid, i) AS serial
    FROM vol_visit v
    CROSS JOIN LATERAL generate_series(1, v.n_households) AS i
    CROSS JOIN LATERAL (SELECT abs(hashtext(v.uid || ':h' || i)) % 1000 AS h) hx
    LEFT JOIN vol_entry e ON e.locality_uid = v.locality_uid AND e.k = v.hh_offset + i
)
SELECT h.*,
       (CASE WHEN h.repeat_card AND h.idx > 0 THEN h.serial - 1 ELSE h.serial END)::text AS card,
       coalesce(h.listed_entry_uid, CASE WHEN :variety THEN h.hid || 'N' END) AS entry_uid,
       (h.listed_entry_uid IS NULL AND :variety) AS new_entry
FROM h;

INSERT INTO :"tgt".reference_entry_extra
    (id, uid, org_unit_id, display_name, first_registered_activity_id, created_date, created_by)
SELECT h.entry_uid, h.entry_uid, ou.id,
       'أسرة تجريبية ' || CASE WHEN h.repeat_name AND h.idx > 0 THEN h.serial - 1 ELSE h.serial END, a.id,
       h.created_utc, 'rehearsal'
FROM vol_hh h
JOIN :"src".org_unit ou ON ou.uid = h.locality_uid
CROSS JOIN (SELECT id FROM :"src".activity WHERE uid = :'activity_uid') a
WHERE h.new_entry;

INSERT INTO :"tgt".data_submission
    (uid, id, template_uid, template_version_uid, template_version_no, activity_uid, assignment_uid, team_uid,
     team_code, org_unit_uid, org_unit_code, start_entry_time, finished_entry_time, created_date, last_modified_date,
     deleted, form_data, submission_version)
SELECT v.uid, v.uid, 'Tcf3Ks9ZRpB', (SELECT uid FROM vol_version), 32, :'activity_uid', v.assignment_uid, v.team_uid,
       v.team_code, v.locality_uid, v.locality_code, v.finished_utc - interval '30 minutes', v.finished_utc,
       v.created_utc, v.created_utc, false,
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
       'root', v.created_utc
FROM vol_visit v
UNION ALL
SELECT h.hid, h.submission_uid, h.submission_uid, h.submission_uid || 'R', 'Tcf3Ks9ZRpB', :'activity_uid',
       h.locality_uid, h.team_uid, h.assignment_uid, 'repeat', h.created_utc
FROM vol_hh h;

INSERT INTO :"tgt".tall_canonical
    (tall_id, submission_uid, submission_id, instance_key, canonical_element_id, template_uid, template_version_uid,
     activity_uid, org_unit_uid, team_uid, assignment_uid, element_path, value_text, value_number, created_at)
SELECT nextval('vol_tall'), v.uid, v.uid, v.uid || 'R', ce.id, 'Tcf3Ks9ZRpB', (SELECT uid FROM vol_version),
       :'activity_uid', v.locality_uid, v.team_uid, v.assignment_uid, f.path, f.txt, f.num, v.created_utc
FROM vol_visit v
CROSS JOIN LATERAL (VALUES
    ('status', v.status, NULL::numeric),
    ('workday', v.workday::text, NULL),
    ('settlement', 'resident', NULL),
    ('completionstatus', CASE WHEN v.status = 'DONE' THEN CASE WHEN v.profile = 'partial' THEN 'PARTIAL' ELSE 'FULL' END
                         END, NULL),
    ('completionpercentage', CASE WHEN v.status = 'DONE' THEN CASE WHEN v.profile = 'partial' THEN '80' ELSE '100' END
                             END,
                             CASE WHEN v.status = 'DONE' THEN CASE WHEN v.profile = 'partial' THEN 80 ELSE 100 END END),
    ('rescheduledto', CASE WHEN v.status = 'RESCHEDULED' THEN least(v.workday + 2, 6)::text END, NULL),
    ('notargetingreasons', CASE WHEN v.status = 'CANCELLED' THEN 'DESERTED' END, NULL),
    ('mergedwithothervillage', CASE WHEN v.status = 'MERGED' THEN 'قرية مجاورة' END, NULL)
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
       h.submission_uid || 'R', f.num::text, f.num, h.created_utc
FROM vol_hh h
CROSS JOIN LATERAL (VALUES
    ('householdnames.population', h.people::numeric),
    ('householdnames.malepopulation', (h.people / 2)::numeric),
    ('householdnames.femalepopulation', (h.people - h.people / 2)::numeric),
    ('householdnames.childrenmalecount', CASE WHEN h.people >= 3 THEN 1 ELSE 0 END::numeric),
    ('householdnames.childrenfemalecount', CASE WHEN h.people >= 4 THEN 1 ELSE 0 END::numeric),
    ('householdnames.pregnantwomen', CASE WHEN abs(hashtext(h.hid)) % 10 = 0 THEN 1 ELSE 0 END::numeric),
    ('householdnames.displacedresidentscount', 0::numeric),
    ('householdnames.itns', CASE WHEN h.no_nets THEN 0 WHEN h.people = 3 THEN 2 ELSE greatest(1, h.people / 2) END::numeric),
    ('householdnames.householdheadserialnumber', h.card::numeric)
) AS f(path, num)
JOIN vol_ce ce ON ce.canonical_path = f.path
UNION ALL
SELECT nextval('vol_tall'), h.submission_uid, h.submission_uid, h.hid, ce.id, 'Tcf3Ks9ZRpB', (SELECT uid FROM vol_version),
       :'activity_uid', h.locality_uid, h.team_uid, h.assignment_uid,
       'households_information.householdnames[' || h.idx || '].householdreference', h.idx, h.hid,
       h.submission_uid || 'R', h.entry_uid, NULL, h.created_utc
FROM vol_hh h
JOIN vol_ce ce ON ce.canonical_path = 'householdnames.householdreference'
WHERE h.entry_uid IS NOT NULL;

SELECT format('volume: %s visits, %s households (%s new entries); shares by profile: %s',
              (SELECT count(*) FROM vol_visit), (SELECT count(*) FROM vol_hh),
              (SELECT count(*) FROM vol_hh WHERE new_entry),
              (SELECT string_agg(profile || ' ' || n, ', ' ORDER BY n DESC)
               FROM (SELECT profile, count(*) AS n FROM vol_share GROUP BY 1) p));
COMMIT;
