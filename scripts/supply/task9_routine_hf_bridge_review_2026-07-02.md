# Task 9 Routine HF Bridge Review

Date: 2026-07-02

Created object:

- `supply_work.supply_routine_hf_bridge_review`

Scripts:

- [18_build_supply_routine_hf_bridge_review.sql](/home/hamza/datarun_analytics/scripts/supply/18_build_supply_routine_hf_bridge_review.sql)
- [19_check_supply_routine_hf_bridge_review.sql](/home/hamza/datarun_analytics/scripts/supply/19_check_supply_routine_hf_bridge_review.sql)

## Purpose

Extract the routine target org units that are currently missing from
`dims.dim_health_facilities` and are temporarily bridged by platform
`org_unit.code`.

This is a generated review list, not a manual exception table. It should help
decide whether to patch `dims.dim_health_facilities` or create explicit reviewed
HF bridge exceptions.

## Grain

One target platform org unit from `supply_work.supply_routine_mu_authority_input`
where:

```text
target_hf_match_method = platform_org_unit_code_mvp_bridge
```

## Minimal Output

| field | purpose |
| --- | --- |
| `target_org_unit_uid/code/name` | source platform target |
| `proposed_hf_code/name` | provisional HF key/name from platform org unit |
| `target_mu_group_codes` | route/catchment evidence for review |
| `assignment_rows`, `teams`, `unresolved_rows` | review impact |
| `review_status` | current action needed |

## Result

| measure | count |
| --- | ---: |
| target org units needing review | 36 |
| assignment rows covered | 84 |
| unresolved rows among them | 10 |

All rows currently have:

```text
review_status = needs_dim_hf_patch_or_bridge_review
```

The list includes health units, health points, and health centers that are valid
platform assignment targets but are not currently present in
`dims.dim_health_facilities`.

## Questions for Hamza

None yet. The next pass should inspect the 36 rows and decide whether they are
health facilities to patch into `dims.dim_health_facilities`, or non-HF targets
that need explicit bridge/exclusion decisions.
