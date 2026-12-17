-- ITN household fact (roadmap A4): one row per active household row of an ITNS2026 distribution submission
-- (key household_row_id, the repeat row's _id). Rows removed and values cleared by an edit are already left out by
-- step 15, the only place the source is read.
-- "fact" in the limited meaning of upstream/REFERENCE_LIST_LAYERING_CONTRACT.md: observed source-grain rows. Visit,
-- place and plan columns are labels from itn_visit_fact, never measures.
-- Psql variables: src, tgt, activity_uid. Depends on itn_visit_fact, which is refreshed first.
-- Counts are integers: the source stores every number with nine decimals.
-- Column labels and descriptions: inputs/itn_column_descriptions.csv, set as comments by step 48.

\set ON_ERROR_STOP on
BEGIN;
SET LOCAL statement_timeout = '15min';
-- Hash joins suit these batch aggregations over millions of rows; the planner misjudges the small field lists and
-- would otherwise nest loops over the value rows (measured on the full-volume rehearsal).
SET LOCAL enable_nestloop = off;

DROP MATERIALIZED VIEW IF EXISTS :"tgt".itn_household_fact CASCADE;
CREATE MATERIALIZED VIEW :"tgt".itn_household_fact AS
WITH hh AS (  -- every household row still in its submission, with its values; a row left without values stays a row
    SELECT r.submission_uid,
           r.row_id AS household_row_id,
           min(v.repeat_instance_id) AS repeat_instance_id,
           round(max(v.value_number) FILTER (WHERE v.field = 'householdnames.population'))::int AS population,
           round(max(v.value_number) FILTER (WHERE v.field = 'householdnames.malepopulation'))::int AS male_population,
           round(max(v.value_number) FILTER (WHERE v.field = 'householdnames.femalepopulation'))::int AS female_population,
           round(max(v.value_number) FILTER (WHERE v.field = 'householdnames.childrenmalecount'))::int AS children_male,
           round(max(v.value_number) FILTER (WHERE v.field = 'householdnames.childrenfemalecount'))::int AS children_female,
           round(max(v.value_number) FILTER (WHERE v.field = 'householdnames.pregnantwomen'))::int AS pregnant_women,
           round(max(v.value_number) FILTER (WHERE v.field = 'householdnames.displacedresidentscount'))::int AS displaced,
           round(max(v.value_number) FILTER (WHERE v.field = 'householdnames.itns'))::int AS nets,
           max(v.value_text) FILTER (WHERE v.field = 'householdnames.householdheadserialnumber') AS card_number,
           max(v.value_text) FILTER (WHERE v.field = 'householdnames.householdreference') AS entry_uid
    FROM :"tgt".itn_submission_row r
    LEFT JOIN :"tgt".itn_submission_value v
      ON v.submission_uid = r.submission_uid AND v.row_id = r.row_id AND v.template_uid = 'Tcf3Ks9ZRpB'
     AND v.field IN ('householdnames.population', 'householdnames.malepopulation', 'householdnames.femalepopulation',
                     'householdnames.childrenmalecount', 'householdnames.childrenfemalecount',
                     'householdnames.pregnantwomen', 'householdnames.displacedresidentscount', 'householdnames.itns',
                     'householdnames.householdheadserialnumber', 'householdnames.householdreference')
    WHERE r.template_uid = 'Tcf3Ks9ZRpB'
    GROUP BY r.submission_uid, r.row_id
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
        v.team_user_names,
        v.supervisor_team,
        v.supervisor_user_names,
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
    SELECT before_start, team_code, card_number, normalised_name
    FROM base
    WHERE card_number IS NOT NULL AND normalised_name IS NOT NULL
    GROUP BY 1, 2, 3, 4
    HAVING count(DISTINCT locality_uid) > 1
),
team_name AS (  -- one name reused by a team (itn001, nonsense names)
    SELECT before_start, team_code, normalised_name, count(*) AS name_rows, count(DISTINCT locality_uid) AS localities
    FROM base
    WHERE normalised_name IS NOT NULL
    GROUP BY 1, 2, 3
),
family AS (  -- one family split (itn001): the son's 2nd and 3rd names are the father's 1st and 2nd, same family name.
             -- It fires whether the son's household is new or listed, with which one kept visible (son_new): not every
             -- pre-loaded list had the planners' exclusion pass, and the split rule is new in 2026, so it is a metric
             -- in any campaign (owner, 2026-11-25)
    SELECT s.household_row_id AS son_row, f.household_row_id AS father_row, (s.list_status = 'new') AS son_new
    FROM named s
    JOIN named f
      ON f.locality_uid = s.locality_uid AND f.household_row_id <> s.household_row_id AND f.before_start = s.before_start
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
SELECT x.*,
       -- nets against the rule, in nets, so they add up at every level
       CASE WHEN x.population > 0 THEN CASE WHEN x.population = 3 THEN 2 ELSE greatest(1, x.population / 2) END END AS nets_by_rule,
       CASE WHEN x.population > 0 THEN greatest(x.nets - CASE WHEN x.population = 3 THEN 2 ELSE greatest(1, x.population / 2) END, 0) END AS nets_above_rule,
       CASE WHEN x.population > 0 THEN greatest(CASE WHEN x.population = 3 THEN 2 ELSE greatest(1, x.population / 2) END - x.nets, 0) END AS nets_below_rule,
       -- one mark from the checks listed in the contract (Households to check)
       (cardinality(r.reasons) > 0) AS to_check,
       array_to_string(r.reasons, ', ') AS check_reasons,
       nullif(array_to_string(r.others, ', '), '') AS other_checks
FROM (
SELECT
        n.household_row_id, n.submission_uid, n.phase, n.governorate, n.district, n.subdistrict, n.locality_code,
    n.locality_name, n.locality_uid, n.planned_team_code, n.planned_day, n.team_code,
    n.team_user_names, n.supervisor_team, n.supervisor_user_names, n.officer_code, n.warehouse, n.workday, n.visit_status, n.visit_coverage_state, n.before_start, n.received_date,
    n.population, n.male_population, n.female_population, n.children_male, n.children_female, n.pregnant_women,
    n.displaced, n.nets, n.card_number, n.entry_uid, n.household_name, n.normalised_name, n.list_status,
    n.entry_locality_uid, n.instance_mismatch,
    -- B4 plausibility (contract, Plausibility flags)
    (coalesce(n.population, 0) = 0 OR coalesce(n.nets, 0) = 0) AS flag_zero,
    (n.population = 1) AS flag_one_person,
    coalesce(n.population > p.size_large, false) AS flag_large,
    -- the nets rule (contract, Nets per household in 2026)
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
    -- Rows are compared only with rows of their own kind: counted with counted, training and tests with each other
    -- (contract, before_start), so a training upload never flags a counted row whose partner the outputs hide.
    (n.entry_uid IS NOT NULL AND count(*) OVER (PARTITION BY n.before_start, n.entry_uid) >= 2) AS flag_entry_repeated,
    (n.card_number IS NOT NULL AND n.normalised_name IS NOT NULL
     AND count(*) OVER (PARTITION BY n.before_start, n.locality_uid, n.card_number, n.normalised_name) >= 2)
        AS flag_card_name_tier1,
    (n.card_number IS NOT NULL AND count(*) OVER (PARTITION BY n.before_start, n.locality_uid, n.card_number) >= 2)
        AS flag_card_tier2,
    (n.normalised_name IS NOT NULL AND count(*) OVER (PARTITION BY n.before_start, n.locality_uid, n.normalised_name) >= 2)
        AS flag_name_tier3,
    -- the strong reading of the same name: also the same people and nets (precision measured in itn014)
    (n.normalised_name IS NOT NULL AND n.population IS NOT NULL AND n.nets IS NOT NULL
     AND count(*) OVER (PARTITION BY n.before_start, n.locality_uid, n.normalised_name, n.population, n.nets) >= 2)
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
       ON t4.before_start = n.before_start AND t4.team_code = n.team_code AND t4.card_number = n.card_number
      AND t4.normalised_name = n.normalised_name
LEFT JOIN listed_name ln
       ON n.list_status = 'new' AND ln.locality_uid = n.locality_uid AND ln.normalised_name = n.normalised_name
LEFT JOIN team_name tn
       ON tn.before_start = n.before_start AND tn.team_code = n.team_code AND tn.normalised_name = n.normalised_name
LEFT JOIN family_row fr ON fr.household_row_id = n.household_row_id
WINDOW identical AS (PARTITION BY n.submission_uid, n.population, n.male_population, n.female_population,
                     n.children_male, n.children_female, n.pregnant_women, n.displaced, n.nets)
) x
CROSS JOIN LATERAL (
    SELECT array_remove(ARRAY[
               CASE WHEN x.flag_entry_repeated THEN 'same list entry twice' END,
               CASE WHEN x.flag_zero THEN 'zero people or nets' END,
               CASE WHEN x.flag_nonsense_name THEN 'nonsense name' END,
               CASE WHEN x.flag_team_card_name_tier4 THEN 'same team, card and name elsewhere' END,
               CASE WHEN x.flag_card_name_tier1 THEN 'same card and name' END,
               CASE WHEN x.flag_name_and_counts THEN 'same name and numbers' END,
               CASE WHEN x.flag_name_tier3 THEN 'same name' END,
               CASE WHEN x.flag_name_reused_by_team THEN 'name reused by the team' END], NULL) AS reasons,
           -- the other household candidates, kept as checks of their own (contract, Household candidate checks)
           array_remove(ARRAY[
               CASE WHEN x.flag_card_tier2 AND NOT x.flag_card_name_tier1 THEN 'same card' END,
               CASE WHEN x.flag_new_name_listed THEN 'new, name on the list' END,
               CASE WHEN x.flag_family_split_son_new THEN 'father and son, son new'
                    WHEN x.flag_family_split THEN 'father and son' END], NULL) AS others
) r;

CREATE UNIQUE INDEX itn_household_fact_row_key ON :"tgt".itn_household_fact (household_row_id);
CREATE INDEX itn_household_fact_submission_idx ON :"tgt".itn_household_fact (submission_uid);
CREATE INDEX itn_household_fact_locality_idx ON :"tgt".itn_household_fact (locality_uid);

-- fresh statistics, so the builds that read it next plan with real row counts
ANALYZE :"tgt".itn_household_fact;

COMMENT ON MATERIALIZED VIEW :"tgt".itn_household_fact IS
  'ITN household fact: one row per active household row still in its submission (key household_row_id). "Fact" '
  'means observed source-grain rows. Visit, place and plan columns are labels from itn_visit_fact, never measures. '
  'Identifiers (card number, entry uid) are used only within ITNS2026.';

-- A plain view over the materialized view, for Excel's Power Query: its PostgreSQL navigation may list only
-- tables and views. Filters on the view still run in the database. Dropped and recreated with the view above.
CREATE VIEW :"tgt".itn_household_fact_v AS SELECT * FROM :"tgt".itn_household_fact;
COMMENT ON VIEW :"tgt".itn_household_fact_v IS
  'The rows of itn_household_fact (one per household row), as a plain view for Excel''s Power Query (roadmap B8).';

COMMIT;
