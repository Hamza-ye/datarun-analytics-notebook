# Supply MVP Work Area

Date started: 2026-06-29

This folder contains the current supply MVP candidate scripts and notes.
Pre-contract and JSON-backed work under
[archive/2026-07-02_legacy_json_path/](/home/hamza/datarun_analytics/scripts/supply/archive/2026-07-02_legacy_json_path)
is removal-bound for the current path.

The current authority is upstream:

- [../upstream/PLATFORM_CANONICAL_SOURCE_CONTRACT.md](/home/hamza/datarun_analytics/scripts/upstream/PLATFORM_CANONICAL_SOURCE_CONTRACT.md)
- [../upstream/REFERENCE_LIST_LAYERING_CONTRACT.md](/home/hamza/datarun_analytics/scripts/upstream/REFERENCE_LIST_LAYERING_CONTRACT.md)
- [../upstream/WORK_SCHEMA_DISPOSITION_AUDIT.md](/home/hamza/datarun_analytics/scripts/upstream/WORK_SCHEMA_DISPOSITION_AUDIT.md)

Active supply MVP work must keep identity, planned scope, and observed work
separate. Observed submitted values come from metadata + `public.events` +
`public.tall_canonical`, not `public.data_submission.form_data`.

Work-schema objects have only two dispositions:

- `candidate`: current candidate for the durable upstream/reference path.
- `removal_bound`: not a candidate and not allowed as input to new work.

There is no standing evidence-only or superseded category. If new supply work
still needs a `removal_bound` object, stop and fix the candidate path instead
of carrying the old surface forward.

## Active Scripts

Observed work:

- [22_build_supply_regular_stock_event_fact_canonical_trial.sql](/home/hamza/datarun_analytics/scripts/supply/22_build_supply_regular_stock_event_fact_canonical_trial.sql)
- [23_check_supply_regular_stock_event_fact_canonical_trial.sql](/home/hamza/datarun_analytics/scripts/supply/23_check_supply_regular_stock_event_fact_canonical_trial.sql)

Planned assignment/scope and authority:

- [05_build_supply_regular_assignment_roster.sql](/home/hamza/datarun_analytics/scripts/supply/05_build_supply_regular_assignment_roster.sql)
- [06_check_supply_regular_assignment_roster.sql](/home/hamza/datarun_analytics/scripts/supply/06_check_supply_regular_assignment_roster.sql)
- [14_build_supply_routine_mu_authority_input.sql](/home/hamza/datarun_analytics/scripts/supply/14_build_supply_routine_mu_authority_input.sql)
- [15_check_supply_routine_mu_authority_input.sql](/home/hamza/datarun_analytics/scripts/supply/15_check_supply_routine_mu_authority_input.sql)
- [16_create_supply_routine_authority_exceptions.sql](/home/hamza/datarun_analytics/scripts/supply/16_create_supply_routine_authority_exceptions.sql)
- [17_check_supply_routine_authority_exceptions.sql](/home/hamza/datarun_analytics/scripts/supply/17_check_supply_routine_authority_exceptions.sql)
- [18_build_supply_routine_hf_bridge_review.sql](/home/hamza/datarun_analytics/scripts/supply/18_build_supply_routine_hf_bridge_review.sql)
- [19_check_supply_routine_hf_bridge_review.sql](/home/hamza/datarun_analytics/scripts/supply/19_check_supply_routine_hf_bridge_review.sql)

Canonical MVP join surface:

- [24_build_supply_routine_ledger_join_trial_canonical.sql](/home/hamza/datarun_analytics/scripts/supply/24_build_supply_routine_ledger_join_trial_canonical.sql)
- [25_check_supply_routine_ledger_join_trial_canonical.sql](/home/hamza/datarun_analytics/scripts/supply/25_check_supply_routine_ledger_join_trial_canonical.sql)

Receipt target-HF identity in this join now comes from `ref_core.target_list`
with `source_authority_key = 'supply_routine_receipt_scope'`. Receipt source-MU
context now comes from `ref_core.relationship` with
`relationship_type = 'team_position_source_mu_context'`. The
`supply_routine_mu_authority_input` table remains a candidate only for receipt
route/catchment context until that relationship is promoted separately.

Canonical downstream marts already rebuilt from observed work:

- [09_build_supply_facility_commodity_period_fact.sql](/home/hamza/datarun_analytics/scripts/supply/09_build_supply_facility_commodity_period_fact.sql)
- [10_check_supply_facility_commodity_period_fact.sql](/home/hamza/datarun_analytics/scripts/supply/10_check_supply_facility_commodity_period_fact.sql)
- [12_build_supply_stocktake_completeness_fact.sql](/home/hamza/datarun_analytics/scripts/supply/12_build_supply_stocktake_completeness_fact.sql)
- [13_check_supply_stocktake_completeness_fact.sql](/home/hamza/datarun_analytics/scripts/supply/13_check_supply_stocktake_completeness_fact.sql)

HF reporting completeness denominator MVP:

- [27_profile_supply_hf_reporting_completeness_slice.sql](/home/hamza/datarun_analytics/scripts/supply/27_profile_supply_hf_reporting_completeness_slice.sql)
- [28_build_supply_hf_reporting_completeness_mvp.sql](/home/hamza/datarun_analytics/scripts/supply/28_build_supply_hf_reporting_completeness_mvp.sql)
- [29_check_supply_hf_reporting_completeness_mvp.sql](/home/hamza/datarun_analytics/scripts/supply/29_check_supply_hf_reporting_completeness_mvp.sql)

The HF stocktake reporting denominator now comes from
`ref_core.target_list` with `source_authority_key =
'supply_hf_stocktake_reporting_scope'`. The old
`supply_work.supply_hf_reporting_scope_input` table is removal-bound and is
dropped by the build.

Removal-bound legacy cleanup gate:

- [26_check_supply_legacy_removal_dependencies.sql](/home/hamza/datarun_analytics/scripts/supply/26_check_supply_legacy_removal_dependencies.sql)

## Current Notes

- [task16_hf_reporting_completeness_mvp_2026-07-02.md](/home/hamza/datarun_analytics/scripts/supply/task16_hf_reporting_completeness_mvp_2026-07-02.md)
- [task15_mvp_gates_and_legacy_cleanup_2026-07-02.md](/home/hamza/datarun_analytics/scripts/supply/task15_mvp_gates_and_legacy_cleanup_2026-07-02.md)
- [task14_close_legacy_json_path_2026-07-02.md](/home/hamza/datarun_analytics/scripts/supply/task14_close_legacy_json_path_2026-07-02.md)
- [task13_routine_ledger_join_trial_canonical_2026-07-02.md](/home/hamza/datarun_analytics/scripts/supply/task13_routine_ledger_join_trial_canonical_2026-07-02.md)
- [task12_regular_stock_event_fact_canonical_trial_2026-07-02.md](/home/hamza/datarun_analytics/scripts/supply/task12_regular_stock_event_fact_canonical_trial_2026-07-02.md)
- [task9_routine_hf_bridge_review_2026-07-02.md](/home/hamza/datarun_analytics/scripts/supply/task9_routine_hf_bridge_review_2026-07-02.md)
- [task8_routine_authority_exceptions_2026-07-02.md](/home/hamza/datarun_analytics/scripts/supply/task8_routine_authority_exceptions_2026-07-02.md)
- [task7_routine_mu_authority_input_2026-07-01.md](/home/hamza/datarun_analytics/scripts/supply/task7_routine_mu_authority_input_2026-07-01.md)
- [task3_regular_assignment_roster_2026-06-29.md](/home/hamza/datarun_analytics/scripts/supply/task3_regular_assignment_roster_2026-06-29.md)

## Object Disposition

Candidate:

- `supply_work.supply_regular_assignment_roster`
- `supply_work.supply_regular_stock_canonical_value_projection`
- `supply_work.supply_regular_stock_event_fact_canonical_trial`
- `supply_work.supply_routine_mu_authority_input`
- `supply_work.supply_routine_authority_exception`
- `supply_work.supply_routine_authority_exception_active`
- `supply_work.supply_routine_ledger_join_trial_canonical`
- `supply_work.supply_hf_reporting_observed_overlay`
- `supply_work.supply_hf_reporting_completeness_month_mvp`

Removal-bound:

- `supply_work.supply_regular_stock_event_fact`
- `supply_work.supply_routine_ledger_join_trial`
- `supply_work.supply_routine_hf_bridge_review`
- `supply_work.supply_hf_reporting_scope_input`
- `supply_work.supply_facility_commodity_period_fact`
- `supply_work.supply_stocktake_completeness_fact`

Do not re-open the JSON-backed path for validation, comparison, or downstream
input. Archived files are not candidates for the current path.
