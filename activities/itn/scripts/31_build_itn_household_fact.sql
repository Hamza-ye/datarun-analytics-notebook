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
),
base AS (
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
        v.org_unit_uid
    FROM hh
    JOIN current_rows cr ON cr.submission_uid = hh.submission_uid AND cr.household_row_id = hh.household_row_id
    JOIN :"tgt".itn_visit_fact v ON v.submission_uid = hh.submission_uid
    LEFT JOIN :"src".reference_entry re ON re.uid = hh.entry_uid
    LEFT JOIN :"src".org_unit eu ON eu.id = re.org_unit_id
    CROSS JOIN act
),
named AS (  -- name tokens, for the father–son pattern
    SELECT base.*, string_to_array(normalised_name, ' ') AS tok, cardinality(string_to_array(normalised_name, ' ')) AS ntok
    FROM base
),
par AS (  -- thresholds (contract, Thresholds; proposed values are marked in inputs/itn_parameter.csv)
    SELECT max(value::numeric) FILTER (WHERE parameter = 'household_size_large') AS size_large,
           max(value::numeric) FILTER (WHERE parameter = 'under5_share_high') AS under5_high,
           max(value::numeric) FILTER (WHERE parameter = 'pregnant_share_high') AS pregnant_high,
           max(value::numeric) FILTER (WHERE parameter = 'female_check_min_people') AS female_min,
           max(value::numeric) FILTER (WHERE parameter = 'identical_min_people') AS identical_min_people,
           max(value::numeric) FILTER (WHERE parameter = 'identical_group_min') AS identical_group_min,
           max(value::numeric) FILTER (WHERE parameter = 'name_reuse_min_rows') AS name_reuse_min
    FROM :"tgt".itn_parameter
),
listed_name AS (  -- normalised names on each locality's list: "a new household whose name is already listed"
    SELECT ou.uid AS locality_uid, :"tgt".itn_normalise_name(re.display_name) AS normalised_name, min(re.uid) AS entry_uid
    FROM :"src".reference_entry re
    JOIN :"src".org_unit ou ON ou.id = re.org_unit_id
    WHERE re.first_registered_activity_id IS NULL
      AND ou.uid IN (SELECT locality_uid FROM base WHERE list_status = 'new')
    GROUP BY 1, 2
),
team_card_name AS (  -- reviewers' tier 4: the same card number, name and team in more than one locality
    SELECT team_code, card_number, normalised_name
    FROM base
    WHERE card_number IS NOT NULL AND normalised_name IS NOT NULL
    GROUP BY 1, 2, 3
    HAVING count(DISTINCT locality_uid) > 1
),
team_name AS (  -- one name reused by a team (itn001, nonsense names)
    SELECT team_code, normalised_name, count(*) AS name_rows, count(DISTINCT locality_uid) AS localities
    FROM base
    WHERE normalised_name IS NOT NULL
    GROUP BY 1, 2
),
family AS (  -- one family split (itn001): the son's 2nd and 3rd names are the father's 1st and 2nd, same family name.
             -- It fires whether the son's household is new or listed, with which one kept visible (son_new): not every
             -- pre-loaded list had the planners' exclusion pass, and the split rule is new in 2026, so it is a metric
             -- in any campaign (owner, 2026-11-25)
    SELECT s.household_row_id AS son_row, f.household_row_id AS father_row, (s.list_status = 'new') AS son_new
    FROM named s
    JOIN named f
      ON f.locality_uid = s.locality_uid AND f.household_row_id <> s.household_row_id
     AND s.tok[2] = f.tok[1] AND s.tok[3] = f.tok[2] AND s.tok[s.ntok] = f.tok[f.ntok]
    WHERE s.ntok >= 4 AND f.ntok >= 4
),
family_row AS (  -- one row per household: a middle generation can be both a son and a father
    SELECT household_row_id, min(family_group) AS family_group, bool_or(son_new) AS son_new
    FROM (SELECT son_row AS household_row_id, father_row AS family_group, son_new FROM family
          UNION ALL
          SELECT father_row, father_row, son_new FROM family) x
    GROUP BY household_row_id
)
SELECT
    n.household_row_id, n.submission_uid, n.phase, n.governorate, n.district, n.subdistrict, n.locality_code,
    n.locality_name, n.locality_uid, n.planned_team_code, n.planned_day, n.team_code, n.supervisor_team,
    n.officer_code, n.warehouse, n.workday, n.visit_status, n.visit_coverage_state, n.before_start, n.received_date,
    n.population, n.male_population, n.female_population, n.children_male, n.children_female, n.pregnant_women,
    n.displaced, n.nets, n.card_number, n.entry_uid, n.household_name, n.normalised_name, n.list_status,
    n.entry_locality_uid, n.instance_mismatch,
    -- B4 plausibility (contract, Plausibility flags)
    (coalesce(n.population, 0) = 0 OR coalesce(n.nets, 0) = 0) AS flag_zero,
    (n.population = 1) AS flag_one_person,
    coalesce(n.population > p.size_large, false) AS flag_large,
    (n.population > 0
     AND n.nets IS DISTINCT FROM CASE WHEN n.population = 3 THEN 2 ELSE greatest(1, n.population / 2) END)
        AS flag_nets_rule,
    coalesce(n.population > 0 AND (coalesce(n.children_male, 0) + coalesce(n.children_female, 0))::numeric
             / n.population > p.under5_high, false) AS flag_under5_high,
    coalesce(n.population > 0 AND coalesce(n.pregnant_women, 0)::numeric / n.population > p.pregnant_high, false)
        AS flag_pregnant_high,
    coalesce(n.population >= p.female_min AND coalesce(n.female_population, 0) = 0, false) AS flag_no_female,
    coalesce(n.population >= p.female_min AND n.female_population = n.population, false) AS flag_all_female,
    coalesce(n.population >= p.identical_min_people AND count(*) OVER identical >= p.identical_group_min, false)
        AS flag_identical,
    -- B5 household candidates, within ITNS2026 only (contract, Household candidate flags)
    (n.entry_uid IS NOT NULL AND count(*) OVER (PARTITION BY n.entry_uid) >= 2) AS flag_entry_repeated,
    (n.card_number IS NOT NULL AND n.normalised_name IS NOT NULL
     AND count(*) OVER (PARTITION BY n.locality_uid, n.card_number, n.normalised_name) >= 2) AS flag_card_name_tier1,
    (n.card_number IS NOT NULL AND count(*) OVER (PARTITION BY n.locality_uid, n.card_number) >= 2) AS flag_card_tier2,
    (n.normalised_name IS NOT NULL AND count(*) OVER (PARTITION BY n.locality_uid, n.normalised_name) >= 2)
        AS flag_name_tier3,
    -- the strong reading of the same name: also the same people and nets (precision measured in itn014)
    (n.normalised_name IS NOT NULL AND n.population IS NOT NULL AND n.nets IS NOT NULL
     AND count(*) OVER (PARTITION BY n.locality_uid, n.normalised_name, n.population, n.nets) >= 2)
        AS flag_name_and_counts,
    (t4.team_code IS NOT NULL) AS flag_team_card_name_tier4,
    (n.list_status = 'new' AND ln.entry_uid IS NOT NULL) AS flag_new_name_listed,
    (fr.household_row_id IS NOT NULL) AS flag_family_split,
    coalesce(fr.son_new, false) AS flag_family_split_son_new,
    (n.list_status IN ('listed', 'new', 'other activity')
     AND (n.normalised_name IS NULL OR n.normalised_name ~ '[0-9A-Za-z]' OR n.normalised_name ~ '(.)\1\1'
          OR n.ntok < 2 OR n.normalised_name ~ '(^| )(\S+) \2 \2( |$)')) AS flag_nonsense_name,
    coalesce(tn.name_rows >= p.name_reuse_min AND tn.localities >= 2, false) AS flag_name_reused_by_team,
    -- group keys, so each candidate's group can be listed together
    CASE WHEN n.card_number IS NOT NULL THEN n.locality_uid || '|' || n.card_number END AS card_group,
    CASE WHEN n.normalised_name IS NOT NULL THEN n.locality_uid || '|' || n.normalised_name END AS name_group,
    ln.entry_uid AS listed_name_entry_uid,
    fr.family_group,
    n.submission_uid || '|' || concat_ws(',', n.population, n.male_population, n.female_population, n.children_male,
                                         n.children_female, n.pregnant_women, n.displaced, n.nets) AS identical_group,
    n.template_version_uid, n.template_version_no, n.activity_uid, n.team_uid, n.assignment_uid, n.org_unit_uid,
    :'src'::text AS source_schema,
    now() AS built_at
FROM named n
CROSS JOIN par p
LEFT JOIN team_card_name t4
       ON t4.team_code = n.team_code AND t4.card_number = n.card_number AND t4.normalised_name = n.normalised_name
LEFT JOIN listed_name ln
       ON n.list_status = 'new' AND ln.locality_uid = n.locality_uid AND ln.normalised_name = n.normalised_name
LEFT JOIN team_name tn ON tn.team_code = n.team_code AND tn.normalised_name = n.normalised_name
LEFT JOIN family_row fr ON fr.household_row_id = n.household_row_id
WINDOW identical AS (PARTITION BY n.submission_uid, n.population, n.male_population, n.female_population,
                     n.children_male, n.children_female, n.pregnant_women, n.displaced, n.nets);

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
COMMENT ON COLUMN :"tgt".itn_household_fact.flag_nets_rule IS
  'Nets differ from the 2026 rule: half the people rounded down, at least one, and 2 for 3 people, as the 2026 '
  'target list gives them (itn002; Mar 2024 did the same, itn012).';
COMMENT ON COLUMN :"tgt".itn_household_fact.flag_name_and_counts IS
  'Same normalised name, people and nets as another row of the locality: the strong reading of flag_name_tier3.';
COMMENT ON COLUMN :"tgt".itn_household_fact.flag_family_split IS
  'Father–son name pattern within a locality (itn001), whether the son''s household is new or listed: a candidate '
  'for one family split into households, not proof.';
COMMENT ON COLUMN :"tgt".itn_household_fact.flag_family_split_son_new IS
  'In a father–son pair whose son''s household is new (registered during the campaign), on both rows of the pair.';
COMMENT ON COLUMN :"tgt".itn_household_fact.entry_locality_uid IS
  'The list entry''s own locality, to check entries recorded under another locality (contract check).';

-- A plain view over the materialized view, for Excel's Power Query: its PostgreSQL navigation may list only
-- tables and views. Filters on the view still run in the database. Dropped and recreated with the view above.
CREATE VIEW :"tgt".itn_household_fact_v AS SELECT * FROM :"tgt".itn_household_fact;
COMMENT ON VIEW :"tgt".itn_household_fact_v IS
  'The rows of itn_household_fact (one per household row), as a plain view for Excel''s Power Query (roadmap B8).';

COMMIT;
