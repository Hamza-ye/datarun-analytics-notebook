-- Historical check for the legacy JSON-backed routine ledger join trial.
--
-- This is not an active MVP validation script. Use
-- 25_check_supply_routine_ledger_join_trial_canonical.sql for current
-- canonical-backed validation.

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
FROM supply_work.supply_routine_ledger_join_trial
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
FROM supply_work.supply_routine_ledger_join_trial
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
FROM supply_work.supply_routine_ledger_join_trial
GROUP BY movement_type, target_hf_match_method
ORDER BY movement_type, rows DESC;

\echo '4) Quantity-eligible detail rows'
SELECT
    movement_type,
    authority_status,
    quantity_metric_eligible_flag,
    count(*) AS rows,
    sum(quantity_convention_units) AS quantity_convention_units
FROM supply_work.supply_routine_ledger_join_trial
GROUP BY
    movement_type,
    authority_status,
    quantity_metric_eligible_flag
ORDER BY
    movement_type,
    authority_status,
    quantity_metric_eligible_flag;

\echo '5) Unresolved samples'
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
FROM supply_work.supply_routine_ledger_join_trial
WHERE authority_status = 'unresolved'
ORDER BY
    movement_type,
    actor_team_code,
    stock_org_unit_code
LIMIT 100;
