-- Malaria units and the team -> MU map used by this report.
-- A team's MU is its user's MU staff group, matched to the MU org-unit group with
-- the normalisation of upstream/04_build_ref_core_minimal_spine.sql. A team whose
-- user has no MU group takes the MU of its sibling teams (same two-digit code
-- prefix) when they agree on one MU.

BEGIN TRANSACTION READ ONLY;

COPY (
WITH mu_group AS (
    SELECT
        g.id AS group_id,
        g.code AS mu_group_code,
        g.name AS mu_name_en,
        COALESCE(
            (SELECT t ->> 'value'
             FROM jsonb_array_elements(NULLIF(g.translations, '')::jsonb) t
             WHERE t ->> 'locale' = 'ar' AND t ->> 'property' = 'name'
             LIMIT 1),
            g.name
        ) AS mu_name_ar,
        regexp_replace(lower(g.code), '^(oug_mu_)|(_staff$)|(_unit$)|[^a-z0-9]+', '', 'g') AS norm_code,
        regexp_replace(lower(g.name), '(malaria|unit|staff|[^a-z0-9]+)', '', 'g') AS norm_name
    FROM public.org_unit_group g
    WHERE g.code LIKE 'oug_mu_%'
      AND g.properties_map IS NOT NULL
      AND g.properties_map <> '{}'
),
mu_user_group AS (
    SELECT DISTINCT ON (ug.id)
        ug.id AS user_group_id,
        m.group_id
    FROM public.user_group ug
    JOIN mu_group m
        ON regexp_replace(lower(ug.code), '^(ug_mu_)|(_staff$)|(_unit$)|[^a-z0-9]+', '', 'g') = m.norm_code
        OR regexp_replace(lower(ug.name), '(malaria|unit|staff|[^a-z0-9]+)', '', 'g') = m.norm_name
    WHERE ug.code LIKE 'ug_mu_%'
    ORDER BY
        ug.id,
        (regexp_replace(lower(ug.code), '^(ug_mu_)|(_staff$)|(_unit$)|[^a-z0-9]+', '', 'g') = m.norm_code) DESC,
        m.mu_group_code
),
team_user_mu AS (
    SELECT
        t.uid AS team_uid,
        t.code AS team_code,
        min(mug.group_id) AS group_id,
        count(DISTINCT mug.group_id) AS mu_count
    FROM public.team t
    JOIN public.activity a
        ON a.id = t.activity_id
       AND a.uid = 'OKP7MWeEEZe'
    LEFT JOIN junction_relations.junction_team_user tu
        ON tu.team_id = t.id
    LEFT JOIN public.user_group_users ugu
        ON ugu.user_id = tu.user_id
    LEFT JOIN mu_user_group mug
        ON mug.user_group_id = ugu.user_group_id
    GROUP BY t.uid, t.code
),
team_mu AS (
    SELECT
        tm.team_uid,
        tm.team_code,
        CASE WHEN tm.mu_count = 1 THEN tm.group_id ELSE sib.group_id END AS group_id,
        CASE
            WHEN tm.mu_count = 1 THEN 'team user MU group'
            WHEN sib.group_id IS NOT NULL THEN 'sibling team ' || sib.team_codes
            WHEN tm.mu_count > 1 THEN 'ambiguous: user in several MU groups'
            ELSE 'unresolved'
        END AS mu_method
    FROM team_user_mu tm
    LEFT JOIN LATERAL (
        SELECT min(s.group_id) AS group_id, string_agg(s.team_code, ',' ORDER BY s.team_code) AS team_codes
        FROM team_user_mu s
        WHERE left(s.team_code, 2) = left(tm.team_code, 2)
          AND s.team_code <> tm.team_code
          AND s.mu_count = 1
        HAVING count(DISTINCT s.group_id) = 1
    ) sib ON tm.mu_count <> 1
)
SELECT
    m.mu_group_code,
    m.mu_name_en,
    m.mu_name_ar,
    tm.team_uid,
    tm.team_code,
    tm.mu_method
FROM mu_group m
FULL JOIN team_mu tm
    ON tm.group_id = m.group_id
ORDER BY m.mu_group_code, tm.team_code
) TO STDOUT WITH (FORMAT csv, HEADER);

ROLLBACK;
