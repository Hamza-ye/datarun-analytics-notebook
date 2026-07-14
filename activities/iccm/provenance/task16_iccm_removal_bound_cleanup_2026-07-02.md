# Task 16 ICCM Removal-Bound Cleanup

Date: 2026-07-02

## Purpose

Close the old ICCM `chv_*` work path so it cannot be reused as an active input
for the upstream reference-layer MVP.

The cleanup keeps the current four ICCM candidates separate:

| question | current candidate |
| --- | --- |
| CHV identity and assignment/catchment scope | `iccm_work.iccm_chv_scope_input` |
| TFC target responsibility | `iccm_work.iccm_tfc_chv_authority_input` |
| CHV admin district | `iccm_work.iccm_chv_admin_district_input` |
| observed submitted work | `iccm_work.iccm_observed_work_overlay` |

## Actions

- Added a read-only dependency gate:
  [37_check_iccm_legacy_removal_dependencies.sql](/home/hamza/datarun_analytics/activities/iccm/scripts/37_check_iccm_legacy_removal_dependencies.sql)
- Added a non-cascading drop script:
  [38_drop_iccm_removal_bound_objects.sql](/home/hamza/datarun_analytics/activities/iccm/scripts/38_drop_iccm_removal_bound_objects.sql)
- Moved old pre-contract build scripts and old dashboard/lineage guides to:
  [archive/2026-07-02_pre_upstream_contract_work/](/home/hamza/datarun_analytics/activities/iccm/archive/2026-07-02_pre_upstream_contract_work)
- Replaced the old comparison section in
  [26_profile_iccm_tfc_chv_reference_slice.sql](/home/hamza/datarun_analytics/activities/iccm/scripts/26_profile_iccm_tfc_chv_reference_slice.sql)
  with a removal-bound absence gate.

## Remote DB Result

Before drop:

| check | result |
| --- | ---: |
| removal-bound ICCM tables | 9 |
| view/materialized view/function references | 0 |
| PostgreSQL rewrite dependencies | 0 |

After drop:

| live `iccm_work` object | disposition |
| --- | --- |
| `iccm_chv_admin_district_input` | candidate |
| `iccm_chv_scope_input` | candidate |
| `iccm_observed_work_overlay` | candidate |
| `iccm_tfc_chv_authority_input` | candidate |

The global work-schema disposition check now reports:

| check | result |
| --- | ---: |
| unclassified live work-schema objects | 0 |
| candidate objects | 10 |
| live removal-bound objects | 0 |
| database dependencies on removal-bound objects | 0 |

## Boundary

The old `chv_*` surfaces are historical context only. They are not active source
authority, active observed work, target-list authority, BI datasets, or
comparison inputs for new work.

Future ICCM downstream outputs must be rebuilt from accepted candidate surfaces
or from a newly declared slice. If a future task requires recreating a dropped
`chv_*` object to proceed, the current candidate path is incomplete and should
be fixed before downstream work continues.

## Questions for Hamza

None for this task.
