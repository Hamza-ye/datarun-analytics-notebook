CREATE Or Replace VIEW dims.dim_team AS
SELECT
    pr.id               AS project_id,
    pr.uid             AS project_uid,
    pr.code            AS project_code,
     TRIM(COALESCE(analytics.translation_value(COALESCE(pr.translations::jsonb, '[]'::jsonb), 'en', 'name'), pr.name)) AS project_name,
    TRIM(COALESCE(analytics.translation_value(COALESCE(pr.translations::jsonb, '[]'::jsonb), 'ar', 'name'), pr.name)) AS project_name_ar,
    
    act.id AS activity_id,
    act.uid AS activity_uid,
    act.code AS activity_code,
     TRIM(COALESCE(analytics.translation_value(COALESCE(act.translations::jsonb, '[]'::jsonb), 'en', 'name'), act.name)) AS activity_name,
    TRIM(COALESCE(analytics.translation_value(COALESCE(act.translations::jsonb, '[]'::jsonb), 'ar', 'name'), act.name)) AS activity_name_ar,
    act.disabled AS disabled_activity,
    t.id AS team_id,
    t.uid AS team_uid,
    t.code AS team_code,
    t.name AS team_name,
    t.description AS team_description,
    t.properties_map::jsonb AS team_properties,
    t.disabled AS disabled_team,
    string_agg(u.first_name, ' & ') AS assigned_users,
    COALESCE(t.form_permissions::jsonb, '[]'::jsonb) AS template_permissions_jsonb,
    t.last_modified_date AS source_last_modified_at
FROM public.team t
         LEFT JOIN public.activity act ON act.id = t.activity_id
         LEFT JOIN "public".project pr ON pr.id = act.project_id
         LEFT JOIN public.team_user tu ON tu.team_id = t.id
         LEFT JOIN public.app_user u ON u.id = tu.user_id
GROUP BY t.id, t.uid, t.code, t.name, t.description, t.properties_map, t.activity_id, t.disabled, t.form_permissions, t.last_modified_by, t.last_modified_date, t.created_date, act.uid, act.code, act.name, pr.id, pr.uid,
    pr.code,
    act.id,
    t.disabled,
    act.disabled,
    pr.translations,
    act.translations,
    pr.name;


-- CREATE UNIQUE INDEX CONCURRENTLY IF NOT EXISTS idx_analytics_dim_team_uid_uniq
--     ON dims.dim_teams (team_uid);
    
-- 
-- CREATE INDEX CONCURRENTLY ON dims.dim_teams (assigned_users);
-- CREATE INDEX CONCURRENTLY ON dims.dim_teams (team_code);
-- CREATE INDEX CONCURRENTLY ON dims.dim_teams (activity_name);
-- CREATE INDEX CONCURRENTLY ON dims.dim_teams (project_name);