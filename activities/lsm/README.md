# Larval Source Management Analytics

This activity contains downstream analytical work for Larval Source Management
(LSM).

## Authority

Shared DataRun source and reference semantics are governed by
[upstream](../../upstream/README.md), especially the
[platform source contract](../../upstream/PLATFORM_CANONICAL_SOURCE_CONTRACT.md)
and [reference layering contract](../../upstream/REFERENCE_LIST_LAYERING_CONTRACT.md).
Use the [activity topology playbook](../../upstream/ACTIVITY_OPERATIONAL_TOPOLOGY_DISCOVERY_PLAYBOOK.md)
when reassessing LSM configuration.

## Start Here

- [LSM 2026 operational analytics work sequence](LSM_2026_OPERATIONAL_ANALYTICS_WORK_SEQUENCE.md):
  active sequence from metric investigation and selection through contracts,
  database surfaces, target deployment, Superset, and Day-1 validation.
- [LSM 2026 brief](lsm2026.md): activity-specific operational context and
  reporting roles.
- [Step 0 topology profile](../../upstream/LSM_20260124_ACTIVITY_OPERATIONAL_TOPOLOGY_PROFILE_2026-07-15.md):
  dated source and configuration evidence for the current activity.
- [Topology profiling SQL](scripts/00_profile_lsm_2026_operational_topology.sql):
  reproducible queries supporting the Step 0 profile.
