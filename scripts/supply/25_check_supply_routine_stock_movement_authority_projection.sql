-- Check the canonical-backed routine stock movement authority projection.

\pset null 'NULL'

\echo '1) Grain and movement counts'
SELECT
    movement_type,
    count(*) AS rows,
    count(DISTINCT movement_projection_key) AS distinct_keys,
    count(DISTINCT submission_uid) AS submissions,
    count(DISTINCT assignment_uid) AS assignments,
    count(DISTINCT target_hf_code) AS target_hfs
FROM supply_work.supply_routine_stock_movement_authority_projection
GROUP BY movement_type
ORDER BY movement_type;

\echo '2) Authority status by movement'
SELECT
    movement_type,
    authority_status,
    source_mu_context_status,
    target_hf_status,
    route_context_status,
    count(*) AS rows,
    count(DISTINCT assignment_uid) AS assignments,
    count(DISTINCT target_hf_code) AS target_hfs
FROM supply_work.supply_routine_stock_movement_authority_projection
GROUP BY
    movement_type,
    authority_status,
    source_mu_context_status,
    target_hf_status,
    route_context_status
ORDER BY
    movement_type,
    rows DESC;

\echo '3) Target HF bridge methods'
SELECT
    movement_type,
    target_hf_match_method,
    count(*) AS rows,
    count(DISTINCT target_hf_code) AS target_hfs
FROM supply_work.supply_routine_stock_movement_authority_projection
GROUP BY movement_type, target_hf_match_method
ORDER BY movement_type, rows DESC;

\echo '4) Receipt target-list coverage'
SELECT
    count(*) AS receipt_rows,
    count(*) FILTER (WHERE target_list_key IS NOT NULL)
        AS rows_with_target_list_key,
    count(DISTINCT target_list_key) AS target_list_keys,
    count(*) FILTER (
        WHERE target_list_source_authority_key = 'supply_routine_receipt_scope'
    ) AS rows_with_expected_source_authority,
    count(*) FILTER (WHERE target_list_key IS NULL)
        AS rows_missing_target_list_key
FROM supply_work.supply_routine_stock_movement_authority_projection
WHERE movement_type = 'receipt';

\echo '5) Receipt source-MU relationship coverage'
SELECT
    count(*) AS receipt_rows,
    count(*) FILTER (WHERE source_mu_relationship_key IS NOT NULL)
        AS rows_with_source_mu_relationship_key,
    count(DISTINCT source_mu_relationship_key) AS source_mu_relationship_keys,
    count(*) FILTER (
        WHERE source_mu_source_authority_key
            = 'supply_routine_receipt_source_mu_context'
    ) AS rows_with_expected_source_authority,
    count(*) FILTER (WHERE source_mu_relationship_key IS NULL)
        AS rows_missing_source_mu_relationship_key
FROM supply_work.supply_routine_stock_movement_authority_projection
WHERE movement_type = 'receipt';

\echo '6) Observed quantity eligibility by authority'
SELECT
    movement_type,
    authority_status,
    quantity_metric_eligible_flag,
    count(*) AS rows
FROM supply_work.supply_routine_stock_movement_authority_projection
GROUP BY
    movement_type,
    authority_status,
    quantity_metric_eligible_flag
ORDER BY
    movement_type,
    authority_status,
    quantity_metric_eligible_flag;

\echo '7) Receipt route/group relationship coverage'
SELECT
    count(*) AS receipt_rows,
    count(*) FILTER (WHERE route_group_relationship_key IS NOT NULL)
        AS rows_with_route_group_relationship_key,
    count(DISTINCT route_group_relationship_key)
        AS route_group_relationship_keys,
    count(*) FILTER (
        WHERE route_group_source_authority_key
            = 'supply_routine_receipt_target_mu_route_group'
    ) AS rows_with_expected_route_group_source_authority,
    count(*) FILTER (
        WHERE route_group_relationship_key IS NULL
          AND route_context_status NOT IN (
              'no_target_mu_route_group',
              'ambiguous_target_mu_route_group'
          )
    ) AS unexpected_missing_route_group_relationship_rows,
    count(*) FILTER (WHERE route_context_status = 'same_mu')
        AS same_mu_rows,
    count(*) FILTER (WHERE route_context_status = 'cross_mu_route')
        AS cross_mu_route_rows,
    count(*) FILTER (WHERE route_context_status = 'no_target_mu_route_group')
        AS no_target_mu_route_group_rows,
    count(*) FILTER (
        WHERE route_context_status = 'ambiguous_target_mu_route_group'
    ) AS ambiguous_target_mu_route_group_rows
FROM supply_work.supply_routine_stock_movement_authority_projection
WHERE movement_type = 'receipt';

\echo '8) Receipt lineage completeness'
SELECT
    count(*) AS receipt_rows,
    count(*) FILTER (WHERE target_list_key IS NULL)
        AS missing_target_list_rows,
    count(*) FILTER (WHERE source_mu_relationship_key IS NULL)
        AS missing_source_mu_relationship_rows,
    count(*) FILTER (
        WHERE route_context_status IS NULL
    ) AS missing_route_context_status_rows,
    count(*) FILTER (WHERE authority_status = 'unresolved')
        AS unresolved_authority_rows
FROM supply_work.supply_routine_stock_movement_authority_projection
WHERE movement_type = 'receipt';

\echo '9) Assignment-scope context coverage'
SELECT
    movement_type,
    count(*) AS rows,
    count(*) FILTER (WHERE actor_team_code IS NOT NULL)
        AS rows_with_actor_team_code,
    count(*) FILTER (WHERE stock_org_unit_code IS NOT NULL)
        AS rows_with_stock_org_unit_code,
    count(*) FILTER (
        WHERE actor_team_code IS NULL OR stock_org_unit_code IS NULL
    ) AS rows_missing_assignment_scope_context
FROM supply_work.supply_routine_stock_movement_authority_projection
GROUP BY movement_type
ORDER BY movement_type;

\echo '10) Unresolved samples'
SELECT
    movement_type,
    event_id,
    submission_uid,
    assignment_uid,
    actor_team_code,
    stock_org_unit_code,
    stock_org_unit_name,
    target_hf_code,
    target_hf_match_method,
    source_mu_context_status,
    target_hf_status,
    route_context_status,
    authority_status
FROM supply_work.supply_routine_stock_movement_authority_projection
WHERE authority_status = 'unresolved'
ORDER BY
    movement_type,
    actor_team_code,
    stock_org_unit_code
LIMIT 100;
