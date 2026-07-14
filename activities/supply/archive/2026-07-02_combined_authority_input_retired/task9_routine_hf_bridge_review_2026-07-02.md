# Task 9 Routine HF Bridge Review

Date: 2026-07-02

Created object:

- `supply_work.supply_routine_hf_bridge_review`

Scripts:

- [18_build_supply_routine_hf_bridge_review.sql](/home/hamza/datarun_analytics/scripts/supply/18_build_supply_routine_hf_bridge_review.sql)
- [19_check_supply_routine_hf_bridge_review.sql](/home/hamza/datarun_analytics/scripts/supply/19_check_supply_routine_hf_bridge_review.sql)

## Purpose

Extract the routine target org units that are temporarily bridged by platform
`org_unit.code` instead of `dims.dim_health_facilities`.

This is a generated review gate, not a manual exception table and not a patch
to `dims`. It should route each row to one of two paths:

- if `dims.dim_health_facilities` now contains the code, rebuild generated
  authority surfaces so the platform-code bridge disappears.
- if `dims.dim_health_facilities` still misses the code, decide later whether
  to patch the facility dimension or approve an explicit `target_hf_bridge`
  exception.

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
| `current_dim_hf_code/name` | current dim lookup result at review-build time |
| `dim_hf_current_status` | whether the code is now present or still missing from `dims.dim_health_facilities` |
| `target_mu_group_codes` | route/catchment evidence for review |
| `assignment_rows`, `teams`, `unresolved_rows` | review impact |
| `decision_gate`, `review_status` | next route; no automatic patch |

## Result

| measure | count |
| --- | ---: |
| target org units needing review | 36 |
| assignment rows covered | 84 |
| unresolved rows among them | 10 |

All rows currently have:

```text
dim_hf_current_status = missing_from_dim_health_facilities
decision_gate = decide_dim_patch_or_target_hf_bridge
review_status = pending_dim_hf_patch_or_target_hf_bridge_decision
```

The list includes health units, health points, and health centers that are valid
platform assignment targets but are not currently present in
`dims.dim_health_facilities`.

Ten review rows overlap with unresolved team `1202` assignment rows. That does
not make them source-MU decisions. It only means the same target org units are
also affected by the separate unresolved team-MU context gate.

## Questions for Hamza

None yet. The next pass should inspect the 36 rows only when the HF bridge gate
is triggered, and decide whether each row belongs in `dims.dim_health_facilities`
or in a reviewed `target_hf_bridge` exception.
