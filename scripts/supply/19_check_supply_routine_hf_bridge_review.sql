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
    review_status,
    count(*) AS target_org_units,
    sum(assignment_rows) AS assignment_rows,
    sum(unresolved_rows) AS unresolved_rows
FROM supply_work.supply_routine_hf_bridge_review
GROUP BY review_status
ORDER BY target_org_units DESC;

\echo '3) Target org units needing HF patch or bridge review'
SELECT
    target_org_unit_code,
    target_org_unit_name,
    proposed_hf_code,
    proposed_hf_name,
    target_mu_group_codes,
    assignment_rows,
    teams,
    unresolved_rows,
    review_status
FROM supply_work.supply_routine_hf_bridge_review
ORDER BY
    target_org_unit_code;
