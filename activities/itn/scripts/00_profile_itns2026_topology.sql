-- ITNS2026 synced configuration profile (roadmap A1). Read-only; replayable.
-- Run against postgresql.lab / datarun_meta, for example:
--   ssh nmcp@postgresql.lab "sudo -u postgres psql -d datarun_meta -X -q" < activities/itn/scripts/00_profile_itns2026_topology.sql
-- Counts reflect the last Airbyte sync of each table; a missing row is not proof of absence.

SET default_transaction_read_only = on;
\pset footer off
\set activity_uid 'xuWrotiHywD'

\echo '1) Activity dates and properties'
SELECT uid, code, start_date, end_date,
       NULLIF(properties_map::text, '') IS NOT NULL AND properties_map::text NOT IN ('{}', 'null') AS has_properties
FROM public.activity WHERE uid = :'activity_uid';

\echo '2) Teams: all | supervisor teams (manage others) | managed teams | teams with users | teams with properties'
WITH t AS (SELECT team.* FROM public.team team JOIN public.activity a ON a.id = team.activity_id WHERE a.uid = :'activity_uid')
SELECT count(*) AS teams,
       count(*) FILTER (WHERE EXISTS (SELECT 1 FROM public.team_managed_teams m WHERE m.team_id = t.id)) AS supervisor_teams,
       (SELECT count(DISTINCT m.managed_team_id) FROM public.team_managed_teams m JOIN t t2 ON t2.id = m.team_id) AS managed_teams,
       count(*) FILTER (WHERE EXISTS (SELECT 1 FROM junction_relations.junction_team_user u WHERE u.team_id = t.id)) AS teams_with_users,
       count(*) FILTER (WHERE NULLIF(properties_map::text, '') IS NOT NULL AND properties_map::text NOT IN ('{}', 'null')) AS teams_with_properties
FROM t;

\echo '3) Assignments by org-unit level and forms: level | forms | assignments | teams | org units | with properties_map | with allocated_resources | planned day range'
WITH t AS (SELECT team.id FROM public.team team JOIN public.activity a ON a.id = team.activity_id WHERE a.uid = :'activity_uid'),
     s AS (SELECT asg.*, ou.level AS ou_level FROM public.assignment asg JOIN t ON t.id = asg.team_id JOIN public.org_unit ou ON ou.id = asg.org_unit_id
           WHERE NOT COALESCE(asg.deleted, false) AND asg.deleted_at IS NULL)
SELECT ou_level, COALESCE(NULLIF(forms, ''), '[]') AS forms, count(*), count(DISTINCT team_id), count(DISTINCT org_unit_id),
       count(*) FILTER (WHERE NULLIF(properties_map::text, '') IS NOT NULL AND properties_map::text NOT IN ('{}', 'null')),
       count(*) FILTER (WHERE NULLIF(allocated_resources::text, '') IS NOT NULL AND allocated_resources::text NOT IN ('{}', 'null', '[]')),
       min(start_day), max(start_day)
FROM s GROUP BY 1, 2 ORDER BY 1, 3 DESC;

\echo '4) Plan fields in properties_map on locality assignments: key | assignments | numeric total'
WITH t AS (SELECT team.id FROM public.team team JOIN public.activity a ON a.id = team.activity_id WHERE a.uid = :'activity_uid'),
     s AS (SELECT asg.* FROM public.assignment asg JOIN t ON t.id = asg.team_id JOIN public.org_unit ou ON ou.id = asg.org_unit_id
           WHERE NOT COALESCE(asg.deleted, false) AND asg.deleted_at IS NULL AND ou.level = 5)
SELECT k.key, count(*), sum(CASE WHEN k.value ~ '^[0-9]+(\.[0-9]+)?$' AND k.key IN ('itns', 'population') THEN k.value::numeric END)
FROM s CROSS JOIN LATERAL jsonb_each_text(NULLIF(s.properties_map, '')::jsonb) k GROUP BY 1 ORDER BY 1;

\echo '5) Locality assignments by phase (properties_map): phase | assignments | localities | teams | planned nets | planned people'
WITH t AS (SELECT team.id FROM public.team team JOIN public.activity a ON a.id = team.activity_id WHERE a.uid = :'activity_uid'),
     s AS (SELECT asg.*, NULLIF(asg.properties_map, '')::jsonb AS p FROM public.assignment asg JOIN t ON t.id = asg.team_id JOIN public.org_unit ou ON ou.id = asg.org_unit_id
           WHERE NOT COALESCE(asg.deleted, false) AND asg.deleted_at IS NULL AND ou.level = 5)
SELECT p ->> 'phase' AS phase, count(*), count(DISTINCT org_unit_id), count(DISTINCT team_id),
       sum(CASE WHEN p ->> 'itns' ~ '^[0-9]+$' THEN (p ->> 'itns')::int END), sum(CASE WHEN p ->> 'population' ~ '^[0-9]+$' THEN (p ->> 'population')::int END)
FROM s GROUP BY 1 ORDER BY 1;

\echo '6) Templates reachable by the activity: template | name | latest version | assignment-form rows | teams permitted | teams with EDIT_SUBMISSIONS'
WITH t AS (SELECT team.* FROM public.team team JOIN public.activity a ON a.id = team.activity_id WHERE a.uid = :'activity_uid'),
     af AS (SELECT asg.uid, f.template_uid FROM public.assignment asg JOIN t ON t.id = asg.team_id
            CROSS JOIN LATERAL jsonb_array_elements_text(COALESCE(NULLIF(asg.forms, '')::jsonb, '[]'::jsonb)) f(template_uid)
            WHERE NOT COALESCE(asg.deleted, false) AND asg.deleted_at IS NULL),
     tp AS (SELECT t.id AS team_id, p ->> 'form' AS template_uid, (p -> 'permissions') ? 'EDIT_SUBMISSIONS' AS can_edit
            FROM t CROSS JOIN LATERAL jsonb_array_elements(COALESCE(NULLIF(t.form_permissions, '')::jsonb, '[]'::jsonb)) p),
     u AS (SELECT template_uid FROM af UNION SELECT template_uid FROM tp)
SELECT u.template_uid, dt.name,
       (SELECT max(v.version_number) FROM public.data_template_version v WHERE v.template_uid = u.template_uid) AS latest_version,
       (SELECT count(*) FROM af WHERE af.template_uid = u.template_uid) AS assignment_form_rows,
       (SELECT count(DISTINCT team_id) FROM tp WHERE tp.template_uid = u.template_uid) AS teams_permitted,
       (SELECT count(DISTINCT team_id) FROM tp WHERE tp.template_uid = u.template_uid AND can_edit) AS teams_can_edit
FROM u LEFT JOIN public.data_template dt ON dt.uid = u.template_uid ORDER BY 4 DESC, 5 DESC;

\echo '7) Household names on locality assignments by governorate: governorate | localities | with names | entries'
WITH t AS (SELECT team.id FROM public.team team JOIN public.activity a ON a.id = team.activity_id WHERE a.uid = :'activity_uid'),
     loc AS (SELECT DISTINCT asg.org_unit_id FROM public.assignment asg JOIN t ON t.id = asg.team_id JOIN public.org_unit ou ON ou.id = asg.org_unit_id
             WHERE NOT COALESCE(asg.deleted, false) AND asg.deleted_at IS NULL AND ou.level = 5),
     names AS (SELECT org_unit_id, count(*) AS n FROM public.reference_entry WHERE org_unit_id IN (SELECT org_unit_id FROM loc) GROUP BY 1)
SELECT gov.name, count(*), count(names.org_unit_id), sum(names.n)
FROM loc JOIN public.org_unit ou ON ou.id = loc.org_unit_id
LEFT JOIN public.org_unit gov ON gov.level = 2 AND ou.path LIKE '%' || gov.uid || '%'
LEFT JOIN names ON names.org_unit_id = loc.org_unit_id
GROUP BY 1 ORDER BY 2 DESC;

\echo '8) Submissions for the activity by template: template | active | deleted | first | last'
SELECT template_uid, count(*) FILTER (WHERE NOT COALESCE(deleted, false) AND deleted_at IS NULL),
       count(*) FILTER (WHERE COALESCE(deleted, false) OR deleted_at IS NOT NULL), min(created_date), max(created_date)
FROM public.data_submission WHERE activity_uid = :'activity_uid' GROUP BY 1 ORDER BY 2 DESC;

\echo '9) Fields per template (canonical elements): template | root paths | paths inside a repeat'
SELECT ce.template_uid,
       array_agg(ce.canonical_path ORDER BY ce.canonical_path) FILTER (WHERE ce.parent_repeat_id IS NULL) AS root_paths,
       array_agg(ce.canonical_path ORDER BY ce.canonical_path) FILTER (WHERE ce.parent_repeat_id IS NOT NULL) AS repeat_paths
FROM public.canonical_element ce
WHERE ce.template_uid IN ('Tcf3Ks9ZRpB', 'oHpNiSgUOT4', 'pBLU5LcKCVF', 'A3Ao5Dsxyac', 'Y1JQCmqCz33', 'Tfc3K9sZRpB', 'RtnmK39VXTY', 'X1xjDJwNDx4')
GROUP BY 1 ORDER BY 1;

\echo '10) Fields of the version in use per template (the field authority; canonical elements keep every version)'
WITH latest AS (
    SELECT DISTINCT ON (template_uid) template_uid, version_number, created_date, fields
    FROM public.data_template_version
    WHERE template_uid IN ('Tcf3Ks9ZRpB', 'oHpNiSgUOT4', 'pBLU5LcKCVF', 'A3Ao5Dsxyac', 'Y1JQCmqCz33', 'Tfc3K9sZRpB', 'RtnmK39VXTY', 'X1xjDJwNDx4')
    ORDER BY template_uid, version_number DESC
)
SELECT l.template_uid, l.version_number, left(l.created_date::text, 10) AS created,
       string_agg((f ->> 'name') || ':' || (f ->> 'type')
                  || CASE WHEN f ->> 'optionSet' IS NOT NULL THEN '[' || (f ->> 'optionSet') || ']' ELSE '' END,
                  ', ' ORDER BY f ->> 'path') AS fields
FROM latest l CROSS JOIN LATERAL jsonb_array_elements(NULLIF(l.fields, '')::jsonb) f
WHERE coalesce(f ->> 'type', '') NOT IN ('Section', 'Repeat')
GROUP BY 1, 2, 3 ORDER BY 1;
