-- Past stock replayed for phase C testing (itn015): turns the rows that itn_review.upload_stock staged
-- (replay_stock_submission, replay_stock_value) into contract-shaped submissions of the team receipt (oHpNiSgUOT4),
-- warehouse ledger (A3Ao5Dsxyac) and supervisor matching (pBLU5LcKCVF), as the phone would send them, in the 2026 form
-- versions. Run with src = tgt = the replay source:
-- - `itn.py validate-dec2024`: Dec 2024 phase 3 on its own configuration (itn_dec2024_src);
-- - `itn.py review-data`: Mar 2024's warehouse ledger on the 2026 route (itn_review_src).
-- Rerunnable: it first removes earlier stock rows.

\set ON_ERROR_STOP on
BEGIN;
SET LOCAL statement_timeout = '30min';

DELETE FROM :"tgt".tall_canonical WHERE template_uid IN ('oHpNiSgUOT4', 'A3Ao5Dsxyac', 'pBLU5LcKCVF');
DELETE FROM :"tgt".events WHERE template_uid IN ('oHpNiSgUOT4', 'A3Ao5Dsxyac', 'pBLU5LcKCVF');
DELETE FROM :"tgt".data_submission WHERE template_uid IN ('oHpNiSgUOT4', 'A3Ao5Dsxyac', 'pBLU5LcKCVF');

CREATE TEMP SEQUENCE rs_tall START 800000000000;
CREATE TEMP TABLE rs_ce ON COMMIT DROP AS
SELECT template_uid, canonical_path, id FROM :"src".canonical_element
WHERE template_uid IN ('oHpNiSgUOT4', 'A3Ao5Dsxyac', 'pBLU5LcKCVF');
CREATE TEMP TABLE rs_version ON COMMIT DROP AS  -- the 2026 versions of the three forms
SELECT template_uid, uid, version_number FROM :"src".data_template_version
WHERE (template_uid, version_number) IN (('oHpNiSgUOT4', 3), ('A3Ao5Dsxyac', 3), ('pBLU5LcKCVF', 2));
UPDATE :"tgt".replay_stock_submission s  -- the matching form records no org unit: its assignment's
SET org_unit_uid = ou.uid
FROM :"src".assignment a JOIN :"src".org_unit ou ON ou.id = a.org_unit_id
WHERE coalesce(s.org_unit_uid, '') = '' AND a.uid = s.assignment_uid;

CREATE TEMP TABLE rs_line ON COMMIT DROP AS  -- one row per repeat line
SELECT DISTINCT submission_uid, line_id, idx::int AS idx FROM :"tgt".replay_stock_value WHERE line_id <> '';

INSERT INTO :"tgt".data_submission
    (uid, id, template_uid, template_version_uid, template_version_no, activity_uid, assignment_uid, team_uid,
     team_code, org_unit_uid, org_unit_code, start_entry_time, finished_entry_time, created_date, last_modified_date,
     deleted, form_data, submission_version)
SELECT s.uid, s.uid, s.template_uid, v.uid, v.version_number, :'activity_uid', nullif(s.assignment_uid, ''), s.team_uid,
       t.code, s.org_unit_uid, ou.code, s.finished_utc - interval '10 minutes', s.finished_utc, s.created_utc,
       s.created_utc, false,
       jsonb_build_object('mainSection', jsonb_build_object('workday', w.value_text),
                          s.repeat_path, coalesce(l.rows, '[]'::jsonb))::text, 1
FROM :"tgt".replay_stock_submission s
JOIN rs_version v ON v.template_uid = s.template_uid
LEFT JOIN :"src".team t ON t.uid = s.team_uid
LEFT JOIN :"src".org_unit ou ON ou.uid = s.org_unit_uid
LEFT JOIN :"tgt".replay_stock_value w ON w.submission_uid = s.uid AND w.line_id = '' AND w.path = 'workday'
LEFT JOIN (SELECT submission_uid,
                  jsonb_agg(jsonb_build_object('_id', line_id, '_index', idx, '_parentId', submission_uid || 'R')
                            ORDER BY idx) AS rows
           FROM rs_line GROUP BY submission_uid) l ON l.submission_uid = s.uid;

INSERT INTO :"tgt".events
    (event_id, submission_uid, submission_id, parent_event_id, template_uid, activity_uid, org_unit_uid, team_uid,
     assignment_uid, event_type, created_at)
SELECT s.uid || 'R', s.uid, s.uid, NULL, s.template_uid, :'activity_uid', s.org_unit_uid, s.team_uid,
       nullif(s.assignment_uid, ''), 'root', s.created_utc
FROM :"tgt".replay_stock_submission s
UNION ALL
SELECT l.line_id, l.submission_uid, l.submission_uid, l.submission_uid || 'R', s.template_uid, :'activity_uid',
       s.org_unit_uid, s.team_uid, nullif(s.assignment_uid, ''), 'repeat', s.created_utc
FROM rs_line l JOIN :"tgt".replay_stock_submission s ON s.uid = l.submission_uid;

INSERT INTO :"tgt".tall_canonical
    (tall_id, submission_uid, submission_id, instance_key, canonical_element_id, template_uid, template_version_uid,
     activity_uid, org_unit_uid, team_uid, assignment_uid, element_path, repeat_index, repeat_instance_id,
     parent_instance_id, value_text, value_number, value_ref_uid, value_ref_type, created_at)
SELECT nextval('rs_tall'), x.submission_uid, x.submission_uid,
       CASE WHEN x.line_id = '' THEN x.submission_uid || 'R' ELSE x.line_id END,
       ce.id, s.template_uid, v.uid, :'activity_uid', s.org_unit_uid, s.team_uid, nullif(s.assignment_uid, ''),
       CASE WHEN x.line_id = '' THEN 'mainSection.' || x.path
            ELSE s.repeat_path || '[' || x.idx || '].' || split_part(x.path, '.', 2) END,
       CASE WHEN x.line_id <> '' THEN x.idx::int END,
       nullif(x.line_id, ''),
       CASE WHEN x.line_id <> '' THEN x.submission_uid || 'R' END,
       x.value_text, CASE WHEN x.value_number ~ '^-?\d+(\.\d+)?$' THEN x.value_number::numeric END,
       nullif(x.ref_uid, ''), CASE WHEN x.ref_uid <> '' THEN 'Team' END, s.created_utc
FROM :"tgt".replay_stock_value x
JOIN :"tgt".replay_stock_submission s ON s.uid = x.submission_uid
JOIN rs_version v ON v.template_uid = s.template_uid
JOIN rs_ce ce ON ce.template_uid = s.template_uid AND ce.canonical_path = x.path;

COMMENT ON TABLE :"tgt".replay_stock_submission IS
  'Dec 2024 phase 3 stock submissions (team receipt, warehouse ledger, supervisor matching) uploaded by '
  'itn_validation.py for the phase C tests (itn015): team, warehouse, assignment and times; codes and quantities only.';
COMMENT ON TABLE :"tgt".replay_stock_value IS
  'Their values in long form, by 2026 canonical path: the root workday (empty line_id) and each repeat line''s fields.';

SELECT format('stock replay: %s submissions (%s), %s lines, %s values',
              (SELECT count(*) FROM :"tgt".replay_stock_submission),
              (SELECT string_agg(template_uid || ' ' || n, ', ' ORDER BY template_uid)
               FROM (SELECT template_uid, count(*) AS n FROM :"tgt".replay_stock_submission GROUP BY 1) c),
              (SELECT count(*) FROM rs_line), (SELECT count(*) FROM :"tgt".tall_canonical
                                               WHERE template_uid IN ('oHpNiSgUOT4', 'A3Ao5Dsxyac', 'pBLU5LcKCVF')));
COMMIT;
