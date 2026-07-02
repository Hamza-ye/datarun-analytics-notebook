-- Check the canonical-backed routine ledger join trial.

\pset null 'NULL'

\echo '1) Grain and movement counts'
SELECT
    movement_type,
    count(*) AS rows,
    count(DISTINCT ledger_trial_key) AS distinct_keys,
    count(DISTINCT submission_uid) AS submissions,
    count(DISTINCT assignment_uid) AS assignments,
    count(DISTINCT target_hf_code) AS target_hfs,
    count(DISTINCT commodity_key) AS commodities
FROM supply_work.supply_routine_ledger_join_trial_canonical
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
FROM supply_work.supply_routine_ledger_join_trial_canonical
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
FROM supply_work.supply_routine_ledger_join_trial_canonical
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
FROM supply_work.supply_routine_ledger_join_trial_canonical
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
FROM supply_work.supply_routine_ledger_join_trial_canonical
WHERE movement_type = 'receipt';

\echo '6) Quantity-eligible detail rows'
SELECT
    movement_type,
    authority_status,
    quantity_metric_eligible_flag,
    count(*) AS rows,
    sum(quantity_convention_units) AS quantity_convention_units
FROM supply_work.supply_routine_ledger_join_trial_canonical
GROUP BY
    movement_type,
    authority_status,
    quantity_metric_eligible_flag
ORDER BY
    movement_type,
    authority_status,
    quantity_metric_eligible_flag;

\echo '7) Receipt parity against routine MU authority input'
SELECT
    count(*) AS receipt_rows,
    count(*) FILTER (WHERE l.source_mu_relationship_key IS NULL)
        AS missing_source_mu_relationship_rows,
    count(*) FILTER (
        WHERE l.source_mu_org_unit_uid IS DISTINCT FROM a.mu_org_unit_uid
    ) AS source_mu_uid_mismatches,
    count(*) FILTER (
        WHERE l.source_mu_org_unit_code IS DISTINCT FROM a.mu_org_unit_code
    ) AS source_mu_code_mismatches,
    count(*) FILTER (
        WHERE l.source_mu_org_unit_name IS DISTINCT FROM a.mu_org_unit_name
    ) AS source_mu_name_mismatches,
    count(*) FILTER (
        WHERE l.source_mu_context_status IS DISTINCT FROM a.mu_context_status
    ) AS source_mu_context_status_mismatches,
    count(*) FILTER (
        WHERE l.target_hf_code IS DISTINCT FROM a.target_hf_code
    ) AS target_hf_code_mismatches,
    count(*) FILTER (
        WHERE l.target_hf_name IS DISTINCT FROM a.target_hf_name
    ) AS target_hf_name_mismatches,
    count(*) FILTER (
        WHERE l.target_hf_match_method IS DISTINCT FROM a.target_hf_match_method
    ) AS target_hf_method_mismatches,
    count(*) FILTER (
        WHERE l.target_hf_status IS DISTINCT FROM a.target_hf_status
    ) AS target_hf_status_mismatches,
    count(*) FILTER (
        WHERE l.authority_status IS DISTINCT FROM a.authority_status
    ) AS authority_status_mismatches
FROM supply_work.supply_routine_ledger_join_trial_canonical l
LEFT JOIN supply_work.supply_routine_mu_authority_input a
    ON a.assignment_uid = l.assignment_uid
WHERE l.movement_type = 'receipt';

\echo '8) Unresolved samples'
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
FROM supply_work.supply_routine_ledger_join_trial_canonical
WHERE authority_status = 'unresolved'
ORDER BY
    movement_type,
    actor_team_code,
    stock_org_unit_code
LIMIT 100;
