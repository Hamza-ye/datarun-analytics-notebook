# Supply Lane Work Area

Date started: 2026-06-29

This folder is the working place for supply, stock, receipt, return, and
campaign-related source understanding and future analytics surface work.

The first pass uses pivot facts for profiling and current-system `public` tables
for the preferred build path. It does not try to model every campaign movement
path upfront.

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
- [task2_regular_commodity_uom_2026-06-29.md](/home/hamza/datarun_analytics/scripts/supply/task2_regular_commodity_uom_2026-06-29.md)
  locks the regular-lane commodity mapping and RDT pack conversion convention.
- [task1a_public_payload_path_2026-06-29.md](/home/hamza/datarun_analytics/scripts/supply/task1a_public_payload_path_2026-06-29.md)
  records the source-priority addendum after public payload profiling.
- [task1_regular_lane_contracts_2026-06-29.md](/home/hamza/datarun_analytics/scripts/supply/task1_regular_lane_contracts_2026-06-29.md)
  locks the current regular-lane surface contracts.
- [task0_source_profile_2026-06-29.md](/home/hamza/datarun_analytics/scripts/supply/task0_source_profile_2026-06-29.md)
  records the first profile results.

## Current Source Stance

- Regular health facility supply facts should be built from `public.events`
  joined to active `public.data_submission` rows and selected current
  `form_data` fields.
- The regular pivot facts remain profiling/reconciliation references:
  - `pivot.fact_hf_receipt_902`
  - `pivot.fact_wh_stocktake_hf_901`
- The same or related form families are also used in campaign settings.
- Campaign, old, invoice, and temporary-team/store forms should be profiled and
  classified before they are merged into a durable surface.
- `public` system tables provide activity, team, assignment, org-unit,
  submission, event identity, and current submission payload values. Pivot facts
  help verify counts and understand previously pivoted business columns.

No supply database objects have been created yet.
