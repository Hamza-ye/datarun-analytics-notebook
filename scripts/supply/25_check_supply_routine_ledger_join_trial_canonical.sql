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

\echo '4) Quantity-eligible detail rows'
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

\echo '5) Old ledger trial versus canonical-backed trial'
WITH compared AS (
    SELECT
        COALESCE(o.movement_type, n.movement_type) AS movement_type,
        o.ledger_trial_key AS old_key,
        n.ledger_trial_key AS canonical_key,
        o.authority_status AS old_authority_status,
        n.authority_status AS canonical_authority_status,
        o.authority_source AS old_authority_source,
        n.authority_source AS canonical_authority_source,
        o.target_hf_code AS old_target_hf_code,
        n.target_hf_code AS canonical_target_hf_code,
        o.target_hf_status AS old_target_hf_status,
        n.target_hf_status AS canonical_target_hf_status,
        o.route_context_status AS old_route_context_status,
        n.route_context_status AS canonical_route_context_status,
        o.quantity_metric_eligible_flag AS old_quantity_metric_eligible_flag,
        n.quantity_metric_eligible_flag AS canonical_quantity_metric_eligible_flag,
        o.quantity_convention_units AS old_quantity_convention_units,
        n.quantity_convention_units AS canonical_quantity_convention_units
    FROM supply_work.supply_routine_ledger_join_trial o
    FULL OUTER JOIN supply_work.supply_routine_ledger_join_trial_canonical n
        ON n.ledger_trial_key = o.ledger_trial_key
)
SELECT
    movement_type,
    count(*) AS compared_rows,
    count(*) FILTER (WHERE old_key IS NULL) AS canonical_only_rows,
    count(*) FILTER (WHERE canonical_key IS NULL) AS old_only_rows,
    count(*) FILTER (WHERE old_authority_status IS DISTINCT FROM canonical_authority_status)
        AS authority_status_mismatch_rows,
    count(*) FILTER (WHERE old_authority_source IS DISTINCT FROM canonical_authority_source)
        AS authority_source_mismatch_rows,
    count(*) FILTER (WHERE old_target_hf_code IS DISTINCT FROM canonical_target_hf_code)
        AS target_hf_code_mismatch_rows,
    count(*) FILTER (WHERE old_target_hf_status IS DISTINCT FROM canonical_target_hf_status)
        AS target_hf_status_mismatch_rows,
    count(*) FILTER (WHERE old_route_context_status IS DISTINCT FROM canonical_route_context_status)
        AS route_context_mismatch_rows,
    count(*) FILTER (WHERE old_quantity_metric_eligible_flag IS DISTINCT FROM canonical_quantity_metric_eligible_flag)
        AS metric_eligibility_mismatch_rows,
    count(*) FILTER (WHERE old_quantity_convention_units IS DISTINCT FROM canonical_quantity_convention_units)
        AS quantity_convention_mismatch_rows
FROM compared
GROUP BY movement_type
ORDER BY movement_type;

\echo '6) Unresolved samples'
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
