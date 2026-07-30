SELECT DISTINCT
    v_ns.nspname AS mv_schema,
    v_cl.relname AS materialized_view_name,
    t_ns.nspname AS referenced_table_schema,
    t_cl.relname AS referenced_table_name
FROM pg_depend d
-- 1. Identify the source rule/rewrite structure of the view
JOIN pg_rewrite r ON r.oid = d.objid
-- 2. Link to the View's class (table metadata)
JOIN pg_class v_cl ON v_cl.oid = r.ev_class
-- 3. Link to the View's schema namespace
JOIN pg_namespace v_ns ON v_ns.oid = v_cl.relnamespace
-- 4. Link to the Source Table's class
JOIN pg_class t_cl ON t_cl.oid = d.refobjid
-- 5. Link to the Source Table's schema namespace
JOIN pg_namespace t_ns ON t_ns.oid = t_cl.relnamespace
WHERE 
    -- Filter strictly for Materialized Views ('m')
    v_cl.relkind = 'm' 
    -- Focus strictly on your 3 target source tables in the public schema
    -- AND t_ns.nspname = 'public'
    AND t_cl.relname IN ('team_user', 'team_managed_teams', 'user_group_users')
    -- AND t_cl.relname IN ('activity_team_template', 'dim_assignment', 'dim_activity')
ORDER BY mv_schema, materialized_view_name;

-- SELECT pg_get_viewdef('analytics.dim_activity_team_template');
-- SELECT pg_get_viewdef('dims.dim_activity_team_template');
-- SELECT pg_get_viewdef('dims.dim_assignment');