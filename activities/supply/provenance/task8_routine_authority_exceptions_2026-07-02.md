# Task 8 Routine Authority Exceptions

Date: 2026-07-02

Created objects:

- `supply_work.supply_routine_authority_exception`
- `supply_work.supply_routine_authority_exception_active`

Scripts:

- [16_create_supply_routine_authority_exceptions.sql](/home/hamza/datarun_analytics/activities/supply/scripts/16_create_supply_routine_authority_exceptions.sql)
- [17_check_supply_routine_authority_exceptions.sql](/home/hamza/datarun_analytics/activities/supply/scripts/17_check_supply_routine_authority_exceptions.sql)

## Purpose

Create the smallest manual decision layer for the routine MU -> HF authority
path.

This layer is for reviewed exceptions only. It must not duplicate generated
evidence from `ref_core.target_list` or `ref_core.relationship`.

Allowed decision scopes:

| decision scope | use |
| --- | --- |
| `team_mu_context` | approve a source MU for a team-position when platform evidence is missing or corrected |
| `target_hf_bridge` | bridge a platform target org unit to a health facility key |
| `route_mu_hf` | approve or override a known MU-to-HF route decision |
| `exclude_from_routine` | exclude a source row from the routine receipt slice |

## Current State

The table is intentionally empty at creation.

Known rows that may later need review:

| case | current state |
| --- | --- |
| team `1202` source MU | unresolved because the team user has no MU user-group membership |
| 36 target org units | temporarily bridged by platform org-unit code because they are missing from `dims.dim_health_facilities` |
| cross-MU route rows | kept as `valid_with_warning`, not overridden |

## Questions for Hamza

None for this skeleton. Add rows only when a manual decision is actually
approved.
