# Supply Lane Work Area

Date started: 2026-06-29

This folder is the working place for supply, stock, receipt, return, and
campaign-related source understanding and future analytics surface work.

This folder contains both current MVP work and older pre-upstream-contract work.
Treat older supply notes and surfaces as evidence and context, not as authority
for roles, source precedence, or durable extraction strategy.

The upstream contracts in [../upstream/](/home/hamza/datarun_analytics/scripts/upstream)
are the current authority for platform source precedence and reusable
reference-layer strategy. In particular, durable downstream value extraction
should follow metadata + `public.tall_canonical` + `public.events`; raw
`public.data_submission.form_data` parsing is legacy, audit/debug, or a
documented exception.

## Start Here

- [SUPPLY_CONTEXT.md](/home/hamza/datarun_analytics/scripts/supply/SUPPLY_CONTEXT.md)
  captures the reusable source context, relationships, lane split, profile
  findings, and modeling rules.
- [WORK_STRATEGY_AND_PLAN.md](/home/hamza/datarun_analytics/scripts/supply/WORK_STRATEGY_AND_PLAN.md)
  stamps the agreed strategy and breaks the remaining work into ordered tasks.
- [01_profile_supply_context.sql](/home/hamza/datarun_analytics/scripts/supply/01_profile_supply_context.sql)
  is the read-only profiling script for refreshing source counts and
  relationship checks.
- [03_profile_supply_public_payload_path.sql](/home/hamza/datarun_analytics/scripts/supply/03_profile_supply_public_payload_path.sql)
  validates the regular-lane path through `public.events`,
  `public.data_submission.form_data`, and canonical element metadata.
- [04_profile_supply_commodity_uom.sql](/home/hamza/datarun_analytics/scripts/supply/04_profile_supply_commodity_uom.sql)
  profiles regular-lane commodity and UOM behavior from the current public
  payload.
- [05_build_supply_regular_assignment_roster.sql](/home/hamza/datarun_analytics/scripts/supply/05_build_supply_regular_assignment_roster.sql)
  builds the regular assignment/org-unit roster.
- [07_build_supply_regular_stock_event_fact.sql](/home/hamza/datarun_analytics/scripts/supply/07_build_supply_regular_stock_event_fact.sql)
  builds the legacy JSON-backed regular receipt/stocktake event fact retained
  only as removal-bound reconciliation evidence.
- [09_build_supply_facility_commodity_period_fact.sql](/home/hamza/datarun_analytics/scripts/supply/09_build_supply_facility_commodity_period_fact.sql)
  builds the monthly facility-commodity mart.
- [11_profile_supply_inferred_consumption_path.sql](/home/hamza/datarun_analytics/scripts/supply/11_profile_supply_inferred_consumption_path.sql)
  profiles whether stocktake + receipt can support inferred consumption.
- [12_build_supply_stocktake_completeness_fact.sql](/home/hamza/datarun_analytics/scripts/supply/12_build_supply_stocktake_completeness_fact.sql)
  builds the monthly HF stocktake completeness surface.
- [13_check_supply_stocktake_completeness_fact.sql](/home/hamza/datarun_analytics/scripts/supply/13_check_supply_stocktake_completeness_fact.sql)
  validates the monthly HF stocktake completeness surface.
- [14_build_supply_routine_mu_authority_input.sql](/home/hamza/datarun_analytics/scripts/supply/14_build_supply_routine_mu_authority_input.sql)
  builds the MVP routine MU -> HF authority input.
- [15_check_supply_routine_mu_authority_input.sql](/home/hamza/datarun_analytics/scripts/supply/15_check_supply_routine_mu_authority_input.sql)
  validates the MVP routine MU -> HF authority input.
- [16_create_supply_routine_authority_exceptions.sql](/home/hamza/datarun_analytics/scripts/supply/16_create_supply_routine_authority_exceptions.sql)
  creates the minimal manual exception layer for the routine authority MVP.
- [17_check_supply_routine_authority_exceptions.sql](/home/hamza/datarun_analytics/scripts/supply/17_check_supply_routine_authority_exceptions.sql)
  validates the manual exception layer for the routine authority MVP.
- [18_build_supply_routine_hf_bridge_review.sql](/home/hamza/datarun_analytics/scripts/supply/18_build_supply_routine_hf_bridge_review.sql)
  builds the generated review list for routine target org units missing from
  `dims.dim_health_facilities`.
- [19_check_supply_routine_hf_bridge_review.sql](/home/hamza/datarun_analytics/scripts/supply/19_check_supply_routine_hf_bridge_review.sql)
  validates the routine HF bridge review list.
- [20_build_supply_routine_ledger_join_trial.sql](/home/hamza/datarun_analytics/scripts/supply/20_build_supply_routine_ledger_join_trial.sql)
  builds the legacy JSON-backed routine stock-event to authority join trial,
  retained only as comparison evidence.
- [21_check_supply_routine_ledger_join_trial.sql](/home/hamza/datarun_analytics/scripts/supply/21_check_supply_routine_ledger_join_trial.sql)
  validates the routine ledger join trial.
- [22_build_supply_regular_stock_event_fact_canonical_trial.sql](/home/hamza/datarun_analytics/scripts/supply/22_build_supply_regular_stock_event_fact_canonical_trial.sql)
  builds the canonical-source trial version of the regular stock event fact.
- [23_check_supply_regular_stock_event_fact_canonical_trial.sql](/home/hamza/datarun_analytics/scripts/supply/23_check_supply_regular_stock_event_fact_canonical_trial.sql)
  validates the canonical-source regular stock event fact trial.
- [24_build_supply_routine_ledger_join_trial_canonical.sql](/home/hamza/datarun_analytics/scripts/supply/24_build_supply_routine_ledger_join_trial_canonical.sql)
  builds the canonical-backed routine ledger join trial.
- [25_check_supply_routine_ledger_join_trial_canonical.sql](/home/hamza/datarun_analytics/scripts/supply/25_check_supply_routine_ledger_join_trial_canonical.sql)
  validates the canonical-backed routine ledger join trial against the old
  JSON-backed trial.
- [task13_routine_ledger_join_trial_canonical_2026-07-02.md](/home/hamza/datarun_analytics/scripts/supply/task13_routine_ledger_join_trial_canonical_2026-07-02.md)
  records the canonical-backed routine ledger join trial.
- [task12_regular_stock_event_fact_canonical_trial_2026-07-02.md](/home/hamza/datarun_analytics/scripts/supply/task12_regular_stock_event_fact_canonical_trial_2026-07-02.md)
  records the canonical-source regular stock event fact trial.
- [task10_routine_ledger_join_trial_2026-07-02.md](/home/hamza/datarun_analytics/scripts/supply/task10_routine_ledger_join_trial_2026-07-02.md)
  records the routine ledger join trial.
- [task11_regular_stock_event_fact_contract_audit_2026-07-02.md](/home/hamza/datarun_analytics/scripts/supply/task11_regular_stock_event_fact_contract_audit_2026-07-02.md)
  audits whether the current regular stock event fact respects the upstream
  canonical source contract.
- [task9_routine_hf_bridge_review_2026-07-02.md](/home/hamza/datarun_analytics/scripts/supply/task9_routine_hf_bridge_review_2026-07-02.md)
  records the routine HF bridge review list.
- [task8_routine_authority_exceptions_2026-07-02.md](/home/hamza/datarun_analytics/scripts/supply/task8_routine_authority_exceptions_2026-07-02.md)
  records the routine authority exception skeleton.
- [task7_routine_mu_authority_input_2026-07-01.md](/home/hamza/datarun_analytics/scripts/supply/task7_routine_mu_authority_input_2026-07-01.md)
  records the routine MU authority input build.
- [task6_stocktake_completeness_fact_2026-06-29.md](/home/hamza/datarun_analytics/scripts/supply/task6_stocktake_completeness_fact_2026-06-29.md)
  records the stocktake completeness build and denominator.
- [task3_regular_assignment_roster_2026-06-29.md](/home/hamza/datarun_analytics/scripts/supply/task3_regular_assignment_roster_2026-06-29.md)
  records the regular assignment roster build.
- [task4_regular_stock_event_fact_2026-06-29.md](/home/hamza/datarun_analytics/scripts/supply/task4_regular_stock_event_fact_2026-06-29.md)
  records the atomic regular stock event fact build.
- [task5_facility_commodity_period_fact_2026-06-29.md](/home/hamza/datarun_analytics/scripts/supply/task5_facility_commodity_period_fact_2026-06-29.md)
  records the monthly facility-commodity period mart build.
- [task5a_inferred_consumption_path_2026-06-29.md](/home/hamza/datarun_analytics/scripts/supply/task5a_inferred_consumption_path_2026-06-29.md)
  records the inferred consumption feasibility profile.
- [task2_regular_commodity_uom_2026-06-29.md](/home/hamza/datarun_analytics/scripts/supply/task2_regular_commodity_uom_2026-06-29.md)
  locks the regular-lane commodity mapping and RDT pack conversion convention.
- [task1a_public_payload_path_2026-06-29.md](/home/hamza/datarun_analytics/scripts/supply/task1a_public_payload_path_2026-06-29.md)
  records the source-priority addendum after public payload profiling.
- [task1_regular_lane_contracts_2026-06-29.md](/home/hamza/datarun_analytics/scripts/supply/task1_regular_lane_contracts_2026-06-29.md)
  locks the current regular-lane surface contracts.
- [task0_source_profile_2026-06-29.md](/home/hamza/datarun_analytics/scripts/supply/task0_source_profile_2026-06-29.md)
  records the first profile results.

## Historical Source Stance

The older regular supply facts were built from `public.events` joined to active
`public.data_submission` rows and selected current `form_data` fields. That
path remains useful evidence for comparison, but it is not the durable
upstream-compliant extraction pattern.
- The regular pivot facts remain profiling/reconciliation references:
  - `pivot.fact_hf_receipt_902`
  - `pivot.fact_wh_stocktake_hf_901`
- The same or related form families are also used in campaign settings.
- Campaign, old, invoice, and temporary-team/store forms should be profiled and
  classified before they are merged into a durable surface.
- `public` system tables provided activity, team, assignment, org-unit,
  submission, event identity, and current submission payload values for older
  work. Pivot facts helped verify counts and understand previously pivoted
  business columns.

Current regular-lane database objects:

- `supply_work.supply_regular_assignment_roster`
- `supply_work.supply_regular_stock_event_fact`
- `supply_work.supply_facility_commodity_period_fact`
- `supply_work.supply_stocktake_completeness_fact`
- `supply_work.supply_routine_mu_authority_input`
- `supply_work.supply_routine_authority_exception`
- `supply_work.supply_routine_authority_exception_active`
- `supply_work.supply_routine_hf_bridge_review`
- `supply_work.supply_routine_ledger_join_trial`
- `supply_work.supply_regular_stock_canonical_value_projection`
- `supply_work.supply_regular_stock_event_fact_canonical_trial`
- `supply_work.supply_routine_ledger_join_trial_canonical`

## Current MVP Source Disposition

- Candidate observed-work surface:
  `supply_work.supply_regular_stock_event_fact_canonical_trial`.
- Candidate routine join trial:
  `supply_work.supply_routine_ledger_join_trial_canonical`.
- Removal-bound legacy evidence:
  `supply_work.supply_regular_stock_event_fact`, because it is JSON-backed.
- Comparison-only legacy evidence:
  `supply_work.supply_routine_ledger_join_trial`, because it depends on the
  JSON-backed fact.

New MVP work should continue from the canonical-backed surfaces unless a
documented upstream-contract exception is approved.
