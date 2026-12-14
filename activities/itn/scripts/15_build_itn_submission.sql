-- Submitted data as it stands now: the one place where ITN reads DataRun's submissions, rows and values.
-- Contract: activities/itn/ITN_OPERATIONAL_ANALYTICS_CONTRACT.md (Accepted source path). Everything downstream reads
-- these three views, so a change of source (for example to DataRun's submission journal) is made here and nowhere else:
--   itn_submission        one row per active submission of the ITN forms (key submission_uid);
--   itn_submission_row    one row per repeat row still in its submission (key submission_uid, row_id);
--   itn_submission_value  one row per value still in its submission (key submission_uid, row_id, field).
-- Psql variables: src, tgt, activity_uid.
--
-- Values come from tall_canonical through active events (platform contract's active value join). DataRun's transform
-- only adds and updates there: a repeat row removed by an edit, and a value cleared by one, both stay behind
-- (itn001 section 3, itn023). The submission's current document decides what still exists:
--   a repeat row counts only while its _id is in the document;
--   in a submission changed after its first save (lock_version above 0), a value counts only while the document still
--   holds one at its path. An unchanged submission cannot hold a stale value, so it is not compared.

\set ON_ERROR_STOP on
BEGIN;
SET LOCAL statement_timeout = '5min';

CREATE OR REPLACE VIEW :"tgt".itn_submission AS
SELECT ds.uid AS submission_uid, ds.template_uid, ds.template_version_uid, ds.template_version_no, ds.activity_uid,
       ds.assignment_uid, ds.team_uid, ds.team_code, ds.org_unit_uid,
       ds.start_entry_time AS entered_at, ds.finished_entry_time AS finished_at,
       ds.created_date AS saved_at,
       -- a released upload is saved again at its release; its arrival stays on the held row (contract, Timings)
       h.held_received_at, h.released_at
FROM :"src".data_submission ds
LEFT JOIN (SELECT uid, min(received_at AT TIME ZONE 'UTC') AS held_received_at,
                  min(decided_at AT TIME ZONE 'UTC') AS released_at
           FROM :"src".held_submission
           WHERE activity_uid = :'activity_uid' AND state = 'RELEASED'
           GROUP BY uid) h ON h.uid = ds.uid
WHERE ds.activity_uid = :'activity_uid'
  AND ds.template_uid IN ('Tcf3Ks9ZRpB', 'oHpNiSgUOT4', 'A3Ao5Dsxyac', 'pBLU5LcKCVF')
  AND NOT coalesce(ds.deleted, false)
  AND ds.deleted_at IS NULL;

COMMENT ON VIEW :"tgt".itn_submission IS
  'ITN source boundary: one row per active submission of the ITN forms (key submission_uid), with its save time and, '
  'for a released upload, its arrival and release. Build step 15; nothing downstream reads data_submission.';

CREATE OR REPLACE VIEW :"tgt".itn_submission_row AS
SELECT ds.uid AS submission_uid, ds.template_uid, r.item ->> '_id' AS row_id,
       cardinality(f.repeat_path) AS path_length,
       CASE WHEN ds.lock_version > 0 THEN r.item END AS changed_document  -- for the values' comparison below
FROM :"src".data_submission ds
JOIN (VALUES ('Tcf3Ks9ZRpB', '{households_information,householdnames}'::text[]), ('oHpNiSgUOT4', '{transactions}'),
             ('A3Ao5Dsxyac', '{dtsitnsledger}'), ('pBLU5LcKCVF', '{dataReview}')) AS f(template_uid, repeat_path)
  ON f.template_uid = ds.template_uid
CROSS JOIN LATERAL (SELECT ds.form_data::jsonb #> f.repeat_path AS items) x
CROSS JOIN LATERAL jsonb_array_elements(CASE WHEN jsonb_typeof(x.items) = 'array' THEN x.items ELSE '[]' END) AS r(item)
JOIN :"src".events e
  ON e.event_id = r.item ->> '_id' AND e.submission_uid = ds.uid
 AND e.deleted_at IS NULL AND e.parent_event_id IS NOT NULL
WHERE ds.activity_uid = :'activity_uid'
  AND NOT coalesce(ds.deleted, false)
  AND ds.deleted_at IS NULL;

COMMENT ON VIEW :"tgt".itn_submission_row IS
  'ITN source boundary: one row per repeat row still in its active submission (key submission_uid, row_id): '
  'households, stock lines and matching rows. Rows removed by an edit are left out. Build step 15.';

CREATE OR REPLACE VIEW :"tgt".itn_submission_value AS
SELECT tc.submission_uid, tc.template_uid, tc.instance_key AS row_id, (e.parent_event_id IS NOT NULL) AS in_repeat,
       ce.canonical_path AS field, tc.value_text, tc.value_number, tc.value_ref_uid, tc.repeat_instance_id
FROM :"src".tall_canonical tc
JOIN :"src".canonical_element ce ON ce.id = tc.canonical_element_id AND ce.template_uid = tc.template_uid
JOIN :"src".events e
  ON e.event_id = tc.instance_key AND e.submission_uid = tc.submission_uid AND e.deleted_at IS NULL
JOIN (SELECT uid, template_uid, CASE WHEN lock_version > 0 THEN form_data::jsonb END AS changed_document
      FROM :"src".data_submission
      WHERE activity_uid = :'activity_uid' AND NOT coalesce(deleted, false) AND deleted_at IS NULL) ds
  ON ds.uid = tc.submission_uid AND ds.template_uid = tc.template_uid
LEFT JOIN :"tgt".itn_submission_row r
  ON r.submission_uid = tc.submission_uid AND r.row_id = tc.instance_key AND r.template_uid = tc.template_uid
CROSS JOIN LATERAL (SELECT string_to_array(ce.json_data_paths::jsonb ->> 0, '.') AS path) p
WHERE tc.activity_uid = :'activity_uid'
  AND tc.template_uid IN ('Tcf3Ks9ZRpB', 'oHpNiSgUOT4', 'A3Ao5Dsxyac', 'pBLU5LcKCVF')
  AND (e.parent_event_id IS NULL OR r.row_id IS NOT NULL)
  AND (ds.changed_document IS NULL
       OR coalesce(CASE WHEN e.parent_event_id IS NULL THEN ds.changed_document #>> p.path
                        ELSE r.changed_document #>> p.path[r.path_length + 1:] END, '') NOT IN ('', '[]', '{}'));

COMMENT ON VIEW :"tgt".itn_submission_value IS
  'ITN source boundary: one row per value still in its active submission (key submission_uid, row_id, field): field is '
  'the canonical path, in_repeat tells a repeat row''s value from the form''s own. Values cleared by an edit are left '
  'out, as are those of removed rows. Build step 15; nothing downstream reads tall_canonical or events.';

COMMIT;
