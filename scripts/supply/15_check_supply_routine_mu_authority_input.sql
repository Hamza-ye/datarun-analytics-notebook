-- Check the MVP routine MU -> HF authority input after running
-- 14_build_supply_routine_mu_authority_input.sql.

\pset null 'NULL'

\echo '1) Grain and row counts'
SELECT
    count(*) AS rows,
    count(DISTINCT authority_input_key) AS distinct_keys,
    count(DISTINCT template_uid) AS templates,
    count(DISTINCT assignment_uid) AS assignments,
    count(DISTINCT team_uid) AS teams,
    count(DISTINCT mu_org_unit_uid) AS mu_org_units,
    count(DISTINCT target_hf_code) AS target_hfs
FROM supply_work.supply_routine_mu_authority_input;

\echo '2) Authority status'
SELECT
    authority_status,
    mu_context_status,
    target_hf_status,
    route_context_status,
    count(*) AS rows,
    count(DISTINCT assignment_uid) AS assignments,
    count(DISTINCT team_uid) AS teams,
    count(DISTINCT target_hf_code) AS target_hfs
FROM supply_work.supply_routine_mu_authority_input
GROUP BY
    authority_status,
    mu_context_status,
    target_hf_status,
    route_context_status
ORDER BY rows DESC;

\echo '3) Form scope'
SELECT
    template_uid,
    template_code,
    count(*) AS rows,
    count(DISTINCT assignment_uid) AS assignments,
    count(DISTINCT team_uid) AS teams
FROM supply_work.supply_routine_mu_authority_input
GROUP BY template_uid, template_code
ORDER BY rows DESC;

\echo '4) Team MU context summary'
SELECT
    team_code,
    mu_user_group_code,
    mu_org_unit_code,
    mu_org_unit_name,
    mu_context_status,
    count(*) AS assignment_rows,
    count(DISTINCT target_hf_code) AS target_hfs,
    count(*) FILTER (WHERE route_context_status = 'cross_mu_route')
        AS cross_mu_route_rows
FROM supply_work.supply_routine_mu_authority_input
GROUP BY
    team_code,
    mu_user_group_code,
    mu_org_unit_code,
    mu_org_unit_name,
    mu_context_status
ORDER BY team_code;

\echo '5) Unresolved rows needing source-authority review'
SELECT
    template_code,
    team_code,
    app_user_login,
    mu_user_group_code,
    mu_org_unit_code,
    target_org_unit_code,
    target_org_unit_name,
    target_hf_code,
    target_hf_match_method,
    target_mu_org_unit_group_code,
    mu_context_status,
    target_hf_status,
    route_context_status,
    authority_status
FROM supply_work.supply_routine_mu_authority_input
WHERE authority_status = 'unresolved'
ORDER BY
    mu_context_status,
    target_hf_status,
    route_context_status,
    team_code,
    target_org_unit_code
LIMIT 200;
