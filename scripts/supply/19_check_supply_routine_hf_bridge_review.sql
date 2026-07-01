-- Check the MVP health-facility bridge review list.

\pset null 'NULL'

\echo '1) Review list counts'
SELECT
    count(*) AS rows,
    count(DISTINCT target_org_unit_uid) AS target_org_units,
    sum(assignment_rows) AS assignment_rows,
    sum(unresolved_rows) AS unresolved_rows
FROM supply_work.supply_routine_hf_bridge_review;

\echo '2) Review status'
SELECT
    dim_hf_current_status,
    decision_gate,
    review_status,
    count(*) AS target_org_units,
    sum(assignment_rows) AS assignment_rows,
    sum(unresolved_rows) AS unresolved_rows
FROM supply_work.supply_routine_hf_bridge_review
GROUP BY
    dim_hf_current_status,
    decision_gate,
    review_status
ORDER BY target_org_units DESC;

\echo '3) Target org units gated for HF patch, explicit bridge, or rebuild'
SELECT
    target_org_unit_code,
    target_org_unit_name,
    proposed_hf_code,
    proposed_hf_name,
    current_dim_hf_code,
    current_dim_hf_name,
    dim_hf_current_status,
    target_mu_group_codes,
    assignment_rows,
    teams,
    unresolved_rows,
    decision_gate,
    review_status
FROM supply_work.supply_routine_hf_bridge_review
ORDER BY
    decision_gate,
    target_org_unit_code;
