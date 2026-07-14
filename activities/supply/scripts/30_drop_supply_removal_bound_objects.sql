-- Drop supply_work objects that are explicitly removal-bound.
--
-- This intentionally uses plain DROP TABLE without CASCADE. If any database
-- dependency remains, the command must fail instead of silently removing
-- dependent objects.

BEGIN;

DROP TABLE IF EXISTS
    supply_work.supply_routine_stock_event_fact_canonical,
    supply_work.routine_stock_canonical_value_projection_stage,
    supply_work.supply_regular_assignment_roster,
    supply_work.supply_regular_stock_canonical_value_projection,
    supply_work.supply_regular_stock_event_fact_canonical_trial,
    supply_work.supply_regular_stock_event_fact,
    supply_work.supply_routine_mu_authority_input,
    supply_work.supply_routine_ledger_join_trial_canonical,
    supply_work.supply_routine_ledger_join_trial,
    supply_work.supply_routine_hf_bridge_review,
    supply_work.supply_hf_reporting_scope_input,
    supply_work.supply_facility_commodity_period_fact,
    supply_work.supply_stocktake_completeness_fact;

COMMIT;
