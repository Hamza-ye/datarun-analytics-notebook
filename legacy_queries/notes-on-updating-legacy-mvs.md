# The Dependency Query

Run this query inside your database. It looks at the internal rewrite rules (pg_rewrite) and object dependencies (pg_depend) to list only the Materialized Views (relkind = 'm') referencing your source tables. [6, 7]

```sql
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
    AND t_ns.nspname = 'public'
    AND t_cl.relname IN ('team_user', 'team_managed_teams', 'user_group_users')
ORDER BY mv_schema, materialized_view_name;
```

```zsh
❯ ssh nmcp@postgresql.lab  "sudo -u postgres psql -X -d datarun_meta -v ON_ERROR_STOP=1"  < legacy_queries/03-profile-dependent-mvs.sql
```

mv_schema |   materialized_view_name   | referenced_table_schema | referenced_table_name
-----------|----------------------------|-------------------------|-----------------------
analytics | dim_activity_team_template | public                  | team_user
dims      | dim_activity_team_template | public                  | team_user
dims      | dim_assignment             | public                  | team_user

(3 rows)

## What to do with the results

   1. Run the query above to get a precise checklist of names.
   2. For each Materialized View found, inspect its query statement by running SELECT pg_get_viewdef('mv_schema.materialized_view_name');.
   3. Copy its query definition, drop the view, and rewrite the statement to point to junction_relations.junction_... instead of public.....
   4. Recreate the view. [8, 9]

Once you have identified and updated these specific views, let me know if you want me to append the REFRESH MATERIALIZED VIEW syntax inside the automation script functions created earlier. [10]
