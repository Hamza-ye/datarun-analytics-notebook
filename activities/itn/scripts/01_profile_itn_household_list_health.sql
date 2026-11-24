-- Household list health per locality, for each phase before its field work (roadmap A7). Read-only; no object.
-- Run by `itn.py list-health`, which writes the sections to an Excel file outside the repository: the
-- repeated-names section carries household names (owner, 2026-11-24). Repository documents carry counts only.
-- Psql variables: src, tgt (for itn_assignment_context and itn_normalise_name), phase (0 = every phase).
-- "Listed" entries are reference_entry rows with no first activity, as in the contract.

\set ON_ERROR_STOP on
SET default_transaction_read_only = on;
\pset footer off

\echo '@@as_of'
SELECT max(_airbyte_extracted_at) AS list_synced_at FROM :"src".reference_entry;

\echo '@@localities'
WITH ctx AS (
    SELECT * FROM :"tgt".itn_assignment_context WHERE :phase = 0 OR phase = :phase
),
loc AS (  -- one row per locality; a split locality's shares are summed
    SELECT locality_uid, min(phase) AS phase, min(governorate) AS governorate, min(district) AS district,
           min(subdistrict) AS subdistrict, min(locality_code) AS locality_code, min(locality_name) AS locality_name,
           string_agg(DISTINCT team_code, ', ') AS teams, string_agg(DISTINCT supervisor_team, ', ') AS supervisors,
           sum(planned_people) AS planned_people, sum(planned_nets) AS planned_nets,
           sum(listed_households) AS listed_households
    FROM ctx
    GROUP BY locality_uid
),
ent AS (
    SELECT ou.uid AS locality_uid, :"tgt".itn_normalise_name(re.display_name) AS normalised_name
    FROM :"src".reference_entry re
    JOIN :"src".org_unit ou ON ou.id = re.org_unit_id
    WHERE re.first_registered_activity_id IS NULL
      AND ou.uid IN (SELECT locality_uid FROM loc)
),
rep AS (
    SELECT locality_uid, count(*) AS groups, sum(n) AS entries
    FROM (SELECT locality_uid, normalised_name, count(*) AS n
          FROM ent WHERE normalised_name IS NOT NULL
          GROUP BY 1, 2 HAVING count(*) > 1) g
    GROUP BY locality_uid
)
SELECT l.phase, l.governorate, l.district, l.subdistrict, l.locality_code, l.locality_name, l.teams, l.supervisors,
       l.planned_people, l.planned_nets, l.listed_households,
       CASE WHEN l.listed_households = 0 THEN 'yes' ELSE '' END AS no_list,
       round(l.planned_people / nullif(l.listed_households, 0), 1) AS planned_people_per_listed_household,
       coalesce(rep.groups, 0) AS repeated_name_groups,
       coalesce(rep.entries, 0) AS entries_in_repeated_groups
FROM loc l
LEFT JOIN rep USING (locality_uid)
ORDER BY l.phase, l.district, l.locality_code;

\echo '@@repeated_names'
WITH loc AS (
    SELECT DISTINCT locality_uid, phase, district, locality_code, locality_name
    FROM :"tgt".itn_assignment_context WHERE :phase = 0 OR phase = :phase
),
ent AS (
    SELECT l.phase, l.district, l.locality_code, l.locality_name, re.uid AS entry_uid, re.display_name,
           :"tgt".itn_normalise_name(re.display_name) AS normalised_name
    FROM :"src".reference_entry re
    JOIN :"src".org_unit ou ON ou.id = re.org_unit_id
    JOIN loc l ON l.locality_uid = ou.uid
    WHERE re.first_registered_activity_id IS NULL
)
SELECT phase, district, locality_code, locality_name, normalised_name, count(*) AS entries,
       string_agg(DISTINCT display_name, ' | ') AS names_as_listed,
       string_agg(entry_uid, ', ' ORDER BY entry_uid) AS entry_uids
FROM ent
WHERE normalised_name IS NOT NULL
GROUP BY phase, district, locality_code, locality_name, normalised_name
HAVING count(*) > 1
ORDER BY phase, district, locality_code, entries DESC, normalised_name;

\echo '@@outside_2026_units'
SELECT ou.code AS org_unit_code, ou.name AS org_unit_name, ou.level, substr(ou.code, 1, 4) AS district_code,
       d.name AS district, count(*) AS entries
FROM :"src".reference_entry re
JOIN :"src".org_unit ou ON ou.id = re.org_unit_id
LEFT JOIN :"src".org_unit d ON d.code = substr(ou.code, 1, 4) AND d.level = 3
WHERE re.first_registered_activity_id IS NULL
  AND NOT EXISTS (SELECT 1 FROM :"tgt".itn_assignment_context c WHERE c.locality_uid = ou.uid)
GROUP BY ou.code, ou.name, ou.level, d.name
ORDER BY entries DESC, ou.code;
