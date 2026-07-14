# Task 11 ICCM CHV/TFC Authority Inputs

Date: 2026-07-02

Created objects:

- `iccm_work.iccm_chv_scope_input`
- `iccm_work.iccm_tfc_chv_authority_input`

Scripts:

- [../27_build_iccm_chv_scope_input.sql](/home/hamza/datarun_analytics/activities/iccm/scripts/27_build_iccm_chv_scope_input.sql)
- [../28_check_iccm_chv_scope_input.sql](/home/hamza/datarun_analytics/activities/iccm/scripts/28_check_iccm_chv_scope_input.sql)
- [../29_build_iccm_tfc_chv_authority_input.sql](/home/hamza/datarun_analytics/activities/iccm/scripts/29_build_iccm_tfc_chv_authority_input.sql)
- [../30_check_iccm_tfc_chv_authority_input.sql](/home/hamza/datarun_analytics/activities/iccm/scripts/30_check_iccm_tfc_chv_authority_input.sql)

## Purpose

Create the first generated ICCM second-slice MVP inputs under the upstream
reference-list strategy.

These inputs keep separate:

- CHV identity/persona.
- CHV work-area catchment assignment scope.
- current TFC target responsibility evidence.
- bridge quality between TFC target org units and CHV team-position identity.
- observed reporting, which is not built in this task.

They do not define a final CHV master list, final admin district, final TFC
territory, or observed work facts.

## CHV Scope Input

Object:

- `iccm_work.iccm_chv_scope_input`

Grain:

- one active CHV catchment assignment row.
- plus one unresolved row for each enabled CHV team-position with no active
  catchment assignment.

Build result:

| measure | count |
| --- | ---: |
| rows | 2,695 |
| CHV teams | 2,048 |
| active assignments | 2,666 |
| catchments | 2,403 |
| assignment districts | 75 |

Quality status:

| status | rows | CHV teams |
| --- | ---: | ---: |
| `valid` | 2,629 | 1,992 |
| `unresolved_no_active_assignment` | 29 | 29 |
| `valid_with_warning_code_prefix_district_mismatch` | 19 | 18 |
| `valid_with_warning_multiple_assignment_districts` | 18 | 9 |

Checks:

- duplicate input keys: `0`
- duplicate assignment UIDs: `0`
- enabled CHV teams without any scope row: `0`

Interpretation:

- CHV code and team-position identity are carried from `public.team`.
- Catchment/work-area scope is carried from active `public.assignment`.
- Assignment-derived district is evidence, not final admin truth.
- The 29 unassigned CHV teams stay visible, but they are not active catchment
  rows.

## TFC CHV Authority Input

Object:

- `iccm_work.iccm_tfc_chv_authority_input`

Grain:

- one active TFC assignment target row eligible for `chv_monthly_data_tfc`.

Build result:

| measure | count |
| --- | ---: |
| rows | 1,699 |
| TFC assignments | 1,699 |
| TFC teams | 71 |
| target CHV org units | 1,699 |
| target CHV codes | 1,699 |
| matched CHV teams | 1,680 |

Authority status:

| authority status | bridge status | rows |
| --- | --- | ---: |
| `valid` | `valid` | 1,665 |
| `unresolved` | `unresolved_no_chv_team_code_match` | 19 |
| `valid_with_warning` | `valid_with_warning_chv_multiple_assignment_districts` | 9 |
| `valid_with_warning` | `valid_with_warning_target_vs_chv_assignment_district_mismatch` | 6 |

Checks:

- duplicate input keys: `0`
- duplicate TFC assignment UIDs: `0`
- active eligible TFC assignments missing from input: `0`

Interpretation:

- The TFC input represents current TFC target responsibility evidence only.
- It does not imply every CHV is under a current TFC assignment.
- It does not override CHV district/admin identity.
- It bridges target CHV org units to CHV team-position identity by stripping one
  leading `9` from target `org_unit.code` and matching CHV `team.code`.

## Fit Against The Generic Reference Contract

This second slice supports the same reusable pattern as the supply MVP:

| layer question | ICCM/TFC/CHV MVP input |
| --- | --- |
| identity | CHV and TFC team-position from `public.team` |
| planned scope | CHV catchment assignment and TFC target assignment from `public.assignment` |
| bridge | target CHV org-unit code to CHV team code |
| relationship | `tfc_chv_target`, `chv_catchment`, future `chv_admin_district` |
| quality state | `valid`, `valid_with_warning`, `unresolved`, future manual exception |
| observed work | deferred; use active `events` / `tall_canonical`, not pivots |

The shared strategy should not promote `team` directly to a hard domain role.
The role is declared by relationship type and source authority.

## Questions for Hamza

1. Confirm the MVP behavior for 29 CHVs without active assignment: keep them as
   unresolved CHV registry/scope rows, not active catchment rows.
2. Confirm normalized TFC target bridge: strip one leading `9` from target
   `org_unit.code`, then match to CHV `team.code`.
3. Confirm warning policy: district mismatch and multi-district CHVs remain
   `valid_with_warning`; only no CHV team match is `unresolved`.
4. Should we build the manual exception skeleton next, or first inspect the 19
   unresolved TFC target codes against legacy `iccm.chv_malaria_data` and any
   external/admin list you trust?
