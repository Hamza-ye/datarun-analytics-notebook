-- Check the manual exception layer for the routine MU -> HF authority path.

\pset null 'NULL'

\echo '1) Exception counts by scope and status'
SELECT
    decision_scope,
    decision_status,
    quality_status,
    count(*) AS rows
FROM supply_work.supply_routine_authority_exception
GROUP BY
    decision_scope,
    decision_status,
    quality_status
ORDER BY
    decision_scope,
    decision_status,
    quality_status;

\echo '2) Active approved exceptions'
SELECT
    decision_scope,
    activity_uid,
    template_uid,
    source_entity_type,
    source_entity_key,
    approved_entity_type,
    approved_entity_key,
    quality_status,
    review_note
FROM supply_work.supply_routine_authority_exception_active
ORDER BY
    decision_scope,
    source_entity_type,
    source_entity_key;

\echo '3) Conflicting active approved exceptions'
SELECT
    decision_scope,
    activity_uid,
    template_uid,
    source_entity_type,
    source_entity_key,
    count(*) AS active_decisions
FROM supply_work.supply_routine_authority_exception_active
GROUP BY
    decision_scope,
    activity_uid,
    template_uid,
    source_entity_type,
    source_entity_key
HAVING count(*) > 1
ORDER BY active_decisions DESC;
