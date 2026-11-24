-- ITN household fact (roadmap A4): one row per active household row of an ITNS2026 distribution submission
-- (key household_row_id, the repeat row's _id). A row counts only while its _id is still in the submission's current
-- form_data (households_information.householdnames[]._id): the analytics transform leaves removed rows in events and
-- tall_canonical (itn001 section 3).
-- "fact" in the limited meaning of upstream/REFERENCE_LIST_LAYERING_CONTRACT.md: observed source-grain rows. Visit,
-- place and plan columns are labels from itn_visit_fact, never measures.
-- Psql variables: src, tgt, activity_uid. Depends on itn_visit_fact, which is refreshed first.
-- Counts are integers: the source stores every number with nine decimals.

\set ON_ERROR_STOP on
BEGIN;
SET LOCAL statement_timeout = '15min';
-- Hash joins suit these batch aggregations over millions of rows; the planner misjudges the small field lists and
-- would otherwise nest loops over the value rows (measured on the full-volume rehearsal).
SET LOCAL enable_nestloop = off;

DROP MATERIALIZED VIEW IF EXISTS :"tgt".itn_household_fact CASCADE;
CREATE MATERIALIZED VIEW :"tgt".itn_household_fact AS
WITH sub AS (
    SELECT ds.uid AS submission_uid, ds.form_data
    FROM :"src".data_submission ds
    WHERE ds.activity_uid = :'activity_uid'
      AND ds.template_uid = 'Tcf3Ks9ZRpB'
      AND NOT coalesce(ds.deleted, false)
      AND ds.deleted_at IS NULL
),
current_rows AS MATERIALIZED (  -- household rows still in each current payload, expanded once
    SELECT sub.submission_uid, r ->> '_id' AS household_row_id
    FROM sub
    CROSS JOIN LATERAL (SELECT sub.form_data::jsonb #> '{households_information,householdnames}' AS rows) x
    CROSS JOIN LATERAL jsonb_array_elements(CASE WHEN jsonb_typeof(x.rows) = 'array' THEN x.rows ELSE '[]' END) r
),
hh_field AS (  -- household fields by exact canonical path: equality keeps the planner's row estimates sound
    SELECT ce.id, ce.canonical_path
    FROM :"src".canonical_element ce
    JOIN (VALUES ('householdnames.population'), ('householdnames.malepopulation'),
                 ('householdnames.femalepopulation'), ('householdnames.childrenmalecount'),
                 ('householdnames.childrenfemalecount'), ('householdnames.pregnantwomen'),
                 ('householdnames.displacedresidentscount'), ('householdnames.itns'),
                 ('householdnames.householdheadserialnumber'), ('householdnames.householdreference')) AS p(path)
      ON ce.canonical_path = p.path
    WHERE ce.template_uid = 'Tcf3Ks9ZRpB'
),
hh AS (  -- household values from active detail events
    SELECT tc.submission_uid,
           tc.instance_key AS household_row_id,
           min(tc.repeat_instance_id) AS repeat_instance_id,
           round(max(tc.value_number) FILTER (WHERE f.canonical_path = 'householdnames.population'))::int AS population,
           round(max(tc.value_number) FILTER (WHERE f.canonical_path = 'householdnames.malepopulation'))::int AS male_population,
           round(max(tc.value_number) FILTER (WHERE f.canonical_path = 'householdnames.femalepopulation'))::int AS female_population,
           round(max(tc.value_number) FILTER (WHERE f.canonical_path = 'householdnames.childrenmalecount'))::int AS children_male,
           round(max(tc.value_number) FILTER (WHERE f.canonical_path = 'householdnames.childrenfemalecount'))::int AS children_female,
           round(max(tc.value_number) FILTER (WHERE f.canonical_path = 'householdnames.pregnantwomen'))::int AS pregnant_women,
           round(max(tc.value_number) FILTER (WHERE f.canonical_path = 'householdnames.displacedresidentscount'))::int AS displaced,
           round(max(tc.value_number) FILTER (WHERE f.canonical_path = 'householdnames.itns'))::int AS nets,
           max(tc.value_text) FILTER (WHERE f.canonical_path = 'householdnames.householdheadserialnumber') AS card_number,
           max(tc.value_text) FILTER (WHERE f.canonical_path = 'householdnames.householdreference') AS entry_uid
    FROM :"src".tall_canonical tc
    JOIN hh_field f ON f.id = tc.canonical_element_id
    JOIN :"src".events e
      ON e.event_id = tc.instance_key AND e.submission_uid = tc.submission_uid
     AND e.deleted_at IS NULL AND e.parent_event_id IS NOT NULL
    WHERE tc.template_uid = 'Tcf3Ks9ZRpB'
      AND tc.activity_uid = :'activity_uid'
      AND tc.submission_uid IN (SELECT submission_uid FROM sub)
    GROUP BY tc.submission_uid, tc.instance_key
),
act AS (
    SELECT id FROM :"src".activity WHERE uid = :'activity_uid'
)
SELECT
    hh.household_row_id,
    hh.submission_uid,
    v.phase,
    v.governorate,
    v.district,
    v.subdistrict,
    v.locality_code,
    v.locality_name,
    v.locality_uid,
    v.planned_team_code,
    v.planned_day,
    v.team_code,
    v.supervisor_team,
    v.officer_code,
    v.warehouse,
    v.workday,
    v.status AS visit_status,
    v.coverage_state AS visit_coverage_state,
    v.before_start,
    v.received_date,
    hh.population,
    hh.male_population,
    hh.female_population,
    hh.children_male,
    hh.children_female,
    hh.pregnant_women,
    hh.displaced,
    hh.nets,
    hh.card_number,
    hh.entry_uid,
    re.display_name AS household_name,
    :"tgt".itn_normalise_name(re.display_name) AS normalised_name,
    CASE
        WHEN hh.entry_uid IS NULL THEN 'no entry'
        WHEN re.uid IS NULL THEN 'unknown entry'
        WHEN re.first_registered_activity_id IS NULL THEN 'listed'
        WHEN re.first_registered_activity_id = act.id THEN 'new'
        ELSE 'other activity'
    END AS list_status,
    eu.uid AS entry_locality_uid,
    (hh.repeat_instance_id IS DISTINCT FROM hh.household_row_id) AS instance_mismatch,
    v.template_version_uid,
    v.template_version_no,
    v.activity_uid,
    v.team_uid,
    v.assignment_uid,
    v.org_unit_uid,
    :'src'::text AS source_schema,
    now() AS built_at
FROM hh
JOIN current_rows cr ON cr.submission_uid = hh.submission_uid AND cr.household_row_id = hh.household_row_id
JOIN :"tgt".itn_visit_fact v ON v.submission_uid = hh.submission_uid
LEFT JOIN :"src".reference_entry re ON re.uid = hh.entry_uid
LEFT JOIN :"src".org_unit eu ON eu.id = re.org_unit_id
CROSS JOIN act;

CREATE UNIQUE INDEX itn_household_fact_row_key ON :"tgt".itn_household_fact (household_row_id);
CREATE INDEX itn_household_fact_submission_idx ON :"tgt".itn_household_fact (submission_uid);
CREATE INDEX itn_household_fact_locality_idx ON :"tgt".itn_household_fact (locality_uid);

COMMENT ON MATERIALIZED VIEW :"tgt".itn_household_fact IS
  'ITN household fact: one row per active household row still in its submission (key household_row_id). "Fact" '
  'means observed source-grain rows. Visit, place and plan columns are labels from itn_visit_fact, never measures. '
  'Identifiers (card number, entry uid) are used only within ITNS2026.';
COMMENT ON COLUMN :"tgt".itn_household_fact.list_status IS
  'listed: the entry existed before the campaign (no first activity); new: created during ITNS2026; '
  'no entry / unknown entry / other activity otherwise.';
COMMENT ON COLUMN :"tgt".itn_household_fact.entry_locality_uid IS
  'The list entry''s own locality, to check entries recorded under another locality (contract check).';

COMMIT;
