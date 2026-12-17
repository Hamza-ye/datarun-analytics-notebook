-- The ITN fact checks as one view (roadmap A4, A6): one row per check with its severity and failing count.
-- The build check (33_check_itn_facts.sql) and the refresh procedure (itn_refresh) both read it, so they can never
-- disagree. Integrity checks gate a build or a refresh; quality checks only list rows (contract, Checks).
-- They read the source directly, not through step 15, so they also check that boundary.
-- Psql variables: src, tgt, activity_uid.

\set ON_ERROR_STOP on
BEGIN;
SET LOCAL statement_timeout = '5min';

CREATE OR REPLACE VIEW :"tgt".itn_fact_check AS
WITH sub AS (
    SELECT ds.uid AS submission_uid, ds.form_data
    FROM :"src".data_submission ds
    WHERE ds.activity_uid = :'activity_uid' AND ds.template_uid = 'Tcf3Ks9ZRpB'
      AND NOT coalesce(ds.deleted, false) AND ds.deleted_at IS NULL
),
cur AS MATERIALIZED (  -- household rows still in each current document, expanded once
    SELECT s.submission_uid, r ->> '_id' AS household_row_id,
           r ->> 'population' AS document_people, r ->> 'itns' AS document_nets,
           EXISTS (SELECT 1 FROM jsonb_each_text(r) k WHERE k.key !~ '^_' AND k.value <> '') AS document_has_values
    FROM sub s
    CROSS JOIN LATERAL (SELECT s.form_data::jsonb #> '{households_information,householdnames}' AS rows) x
    CROSS JOIN LATERAL jsonb_array_elements(CASE WHEN jsonb_typeof(x.rows) = 'array' THEN x.rows ELSE '[]' END) r
),
counts AS (
    SELECT (SELECT count(*) FROM sub) AS submissions,
           (SELECT count(*) FROM :"tgt".itn_visit_fact) AS visits,
           (SELECT count(*) FROM :"src".events ev
            JOIN cur ON cur.submission_uid = ev.submission_uid AND cur.household_row_id = ev.event_id
            WHERE ev.parent_event_id IS NOT NULL AND ev.deleted_at IS NULL) AS repeat_events,
           (SELECT count(*) FROM :"tgt".itn_household_fact) AS household_rows
)
SELECT 'visits equal active distribution submissions'::text AS check_name, 'integrity'::text AS severity,
       abs(submissions - visits) AS failing, format('submissions %s, visits %s', submissions, visits) AS sample
FROM counts
UNION ALL
SELECT 'household rows equal active repeat events still in the payload', 'integrity',
       abs(repeat_events - household_rows), format('events %s, household rows %s', repeat_events, household_rows)
FROM counts
UNION ALL
-- The tables sync one by one, so a household can arrive before its values. The refresh then keeps the previous data
-- rather than show it with zeros. A row whose values an edit cleared has none in its document either, and passes.
SELECT 'household rows have the values their document holds', 'integrity', count(*), string_agg(h.submission_uid, ', ')
FROM cur
JOIN :"tgt".itn_household_fact h
  ON h.submission_uid = cur.submission_uid AND h.household_row_id = cur.household_row_id
WHERE cur.document_has_values
  AND num_nonnulls(h.population, h.male_population, h.female_population, h.children_male, h.children_female,
                   h.pregnant_women, h.displaced, h.nets, h.card_number, h.entry_uid) = 0
UNION ALL
SELECT 'household rows whose people or nets differ from their document', 'quality', count(*),
       string_agg(h.submission_uid, ', ')
FROM cur
JOIN :"tgt".itn_household_fact h
  ON h.submission_uid = cur.submission_uid AND h.household_row_id = cur.household_row_id
WHERE (cur.document_people ~ '^\d+(\.\d+)?$' AND round(cur.document_people::numeric) IS DISTINCT FROM h.population)
   OR (cur.document_nets ~ '^\d+(\.\d+)?$' AND round(cur.document_nets::numeric) IS DISTINCT FROM h.nets)
UNION ALL
SELECT 'report households add up to the household rows', 'integrity',
       abs((SELECT coalesce(sum(report_households), 0) FROM :"tgt".itn_visit_fact)
           - (SELECT count(*) FROM :"tgt".itn_household_fact)),
       format('reports %s, household rows %s', (SELECT coalesce(sum(report_households), 0) FROM :"tgt".itn_visit_fact),
              (SELECT count(*) FROM :"tgt".itn_household_fact))
UNION ALL
SELECT 'household rows belong to visits in the visit fact', 'integrity', count(*), string_agg(DISTINCT h.submission_uid, ', ')
FROM :"tgt".itn_household_fact h
WHERE NOT EXISTS (SELECT 1 FROM :"tgt".itn_visit_fact v WHERE v.submission_uid = h.submission_uid)
UNION ALL
SELECT 'visits with an unmapped status', 'quality', count(*), string_agg(DISTINCT coalesce(status, '(none)'), ', ')
FROM :"tgt".itn_visit_fact WHERE coverage_state = 'unmapped'
UNION ALL
SELECT 'visits on a form version the contract does not map', 'quality', count(*),
       string_agg(DISTINCT template_version_no::text, ', ')
FROM :"tgt".itn_visit_fact WHERE NOT version_mapped
UNION ALL
SELECT 'visits without a locality share', 'quality', count(*), string_agg(submission_uid, ', ')
FROM :"tgt".itn_visit_fact WHERE share_assignment_uid IS NULL
UNION ALL
SELECT 'household rows whose instance and repeat ids differ', 'quality', count(*), string_agg(household_row_id, ', ')
FROM :"tgt".itn_household_fact WHERE instance_mismatch
UNION ALL
SELECT 'household rows whose list entry is unknown', 'quality', count(*), string_agg(DISTINCT entry_uid, ', ')
FROM :"tgt".itn_household_fact WHERE list_status = 'unknown entry'
UNION ALL
SELECT 'household rows whose list entry belongs to another locality', 'quality', count(*),
       string_agg(DISTINCT locality_code, ', ')
FROM :"tgt".itn_household_fact WHERE entry_locality_uid IS NOT NULL AND entry_locality_uid <> locality_uid
UNION ALL
-- An admin released uploads early, or the synced go-live rules lag behind DataRun (a deleted rule can linger):
-- either way the lateness of these shares is held back until the rules agree.
SELECT 'counted visits where the go-live rule says uploads are not open', 'quality', count(*),
       string_agg(DISTINCT c.locality_code, ', ')
FROM :"tgt".itn_visit_fact v
JOIN :"tgt".itn_assignment_context c ON c.assignment_uid = v.share_assignment_uid
WHERE NOT v.before_start AND NOT c.uploads_open;

COMMENT ON VIEW :"tgt".itn_fact_check IS
  'ITN fact checks, one row per check (severity integrity or quality, failing count, sample). Read by the build check '
  'and by itn_refresh, which rolls a refresh back when an integrity check fails.';

COMMIT;
